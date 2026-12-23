local _, Bufferino = ...
if not Bufferino.provider then return end
local read = Bufferino.read
local settings = {"nameplateShowFriends","nameplateShowFriendlyPlayers"}

local function setting(key)
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    if get then return read(get(key)) end
end

function Bufferino.platesOff()
    for _,key in ipairs(settings) do
        local ok,value = pcall(setting,key)
        if ok and (value == "0" or value == 0) then return true end
    end
    return false
end

function Bufferino.enablePlates()
    if InCombatLockdown() then return Bufferino.say("Enable friendly plates outside combat") end
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    for _,key in ipairs(settings) do
        local ok,value = pcall(setting,key)
        if ok and (value == "0" or value == 0) then pcall(set,key,"1") end
    end
    if Bufferino.platesOff() then Bufferino.say("Still off. Check your nameplate addon settings.") end
end

-- Keep tokens only. Their GUIDs and eligibility can change between presses.
local active = {}
local events = CreateFrame("Frame")
events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
events:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
events:RegisterEvent("PLAYER_LEAVING_WORLD")
events:SetScript("OnEvent",function(_,event,unit)
    if event == "PLAYER_LEAVING_WORLD" then active = {} return end
    if issecretvalue and issecretvalue(unit) then return end
    if type(unit)=="string" and unit:match("^nameplate%d+$") then
        active[unit] = event == "NAME_PLATE_UNIT_ADDED" or nil
    end
end)

local fallback = {}
for i=1,40 do fallback[i]="nameplate"..i end

local function addPlate(tokens,plate)
    local token = read(read(plate).namePlateUnitToken) or read(plate.unitToken)
    if token and token:match("^nameplate%d+$") then tokens[token] = true end
end

local function enumerate(tokens)
    for _,plate in ipairs(read(C_NamePlate.GetNamePlates())) do
        pcall(addPlate,tokens,plate)
    end
end

local function group(units)
    local raid = IsInRaid()
    local prefix = raid and "raid" or "party"
    local count = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
    for i=1,count do units[#units+1] = prefix .. i end
end

-- Brief retry delay only. This never marks a player as successfully buffed.
local retryAfter = {}
local retryUnit, retryGUID, retryUntil
function Bufferino.retryRank(unit,guid)
    retryAfter[guid] = nil
    retryUnit,retryGUID,retryUntil = unit,guid,GetTime()+8
end

function Bufferino.endRetry()
    retryUnit,retryGUID,retryUntil = nil,nil,nil
end
function Bufferino.deferPlayer(guid)
    local now = GetTime()
    for key,expires in pairs(retryAfter) do
        if expires <= now then retryAfter[key] = nil end
    end
    retryAfter[guid] = now + 8
end

local function candidate(unit,seen)
    local guid = read(UnitGUID(unit))
    if not guid or seen[guid] or not read(UnitIsPlayer(unit))
        or not read(UnitCanAssist("player",unit)) or read(UnitIsUnit(unit,"player"))
        or read(UnitIsDeadOrGhost(unit)) then return end
    if retryAfter[guid] and retryAfter[guid] > GetTime() then
        return nil,"Retry delayed",guid
    end
    local id,reason,current = Bufferino.check(unit)
    if id and current == guid then
        local name,realm = UnitName(unit)
        name = read(name)
        if unit:match("^nameplate") then
            realm = read(realm)
            if not name or name == "" or name == UNKNOWNOBJECT then return nil,"Name unavailable",guid end
            if realm and realm ~= "" then
                local home = GetNormalizedRealmName and read(GetNormalizedRealmName())
                if realm ~= home then name = name .. "-" .. realm end
            end
            -- Only a game-supplied character name may enter /targetexact.
            if name:find("[%c%s%[%];/]") then return nil,"Invalid player name",guid end
        end
        name = name or unit
        if read(UnitGUID(unit)) == guid then return id,reason,guid,name end
    end
    return nil,reason,guid
end

function Bufferino.findNext(report)
    if InCombatLockdown() then return nil,"Combat restricted" end
    if retryGUID and not report then
        local ok,id,reason,guid,name = pcall(candidate,retryUnit,{})
        if ok and guid == retryGUID and GetTime() < retryUntil then
            if id then return id,reason,guid,retryUnit,name end
            if reason == "Waiting for cooldown" or reason == "Low mana" then return nil,reason end
        end
        Bufferino.endRetry()
    end
    local units,seen,tokens = {"target"},{},{}
    pcall(group,units)
    local before = #units
    for token in pairs(active) do tokens[token] = true end
    local enumerated = pcall(enumerate,tokens)
    for token in pairs(tokens) do units[#units+1] = token end
    -- A partial frame list must not suppress the other nameplate tokens.
    for _,token in ipairs(fallback) do
        if not tokens[token] then units[#units+1] = token end
    end
    local first,players,plates,blocked = nil,0,0,0
    for i,unit in ipairs(units) do
        local ok,id,reason,guid,name = pcall(candidate,unit,seen)
        if not ok then
            blocked = blocked+1
        elseif guid then
            if id and not report then return id,reason,guid,unit,name end
            if i>before then plates=plates+1 end
            players=players+1
            if report and players<=12 then
                Bufferino.say(unit .. " - " .. (id and "Ready: " or "") .. reason)
            end
            -- A group or target token may expose different data from its plate.
            if i>before then seen[guid]=true end
            first=first or reason
        end
    end
    if report then
        for _,key in ipairs(settings) do
            local ok,value=pcall(setting,key)
            Bufferino.say(key.."="..(ok and Bufferino.show(value) or "restricted"))
        end
        Bufferino.say("Friendly player plates="..plates.." frame list="..tostring(enumerated).." token errors="..blocked)
    end
    if plates==0 and Bufferino.platesOff() then return nil,"Friendly player plates are off" end
    return nil,first or "No visible friendly players"
end

function Bufferino.scan() Bufferino.findNext(true) end
