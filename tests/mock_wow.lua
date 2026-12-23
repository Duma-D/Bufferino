-- The runner loads this file and the addon in a fresh Lua 5.1 environment per case.
-- Fixtures are independent of the addon's catalog so a wrong ID fails the test.
WISDOM_R1, WISDOM_R2, WISDOM_R3 = 19742, 19850, 19852
GREATER_WISDOM_R1, MIGHT_R1, KINGS = 25894, 19740, 20217
local ACCOUNT_BINDINGS = 1
MOCK_ERROR_TYPE = 1 -- The mock identifies the error by its localized text.
CAST_TIMEOUT_SECONDS = 2
PLAYER_RETRY_SECONDS = 8
RANK_REJECTION_SECONDS = 60

-- Fortitude occupies the first aura position in the target fixtures.
PRIMARY_BLESSING, ADDITIONAL_BLESSING = 2, 3
PRIMARY_PLATE, SECOND_PLATE = "nameplate5", "nameplate30"
UNRELATED_PLATE = "nameplate3"
EVENT_ONLY_PLATE = "nameplate72" -- Beyond the scanner's numbered fallback.

-- Mock WoW frames and APIs.
Bufferino, frames, combat, guid, auras = {}, {}, false, "A", {}
local function noop() end
local methods = {}
local listeners = {}
function methods:RegisterEvent(event) listeners[event] = self end
local function widget()
    return setmetatable({scripts={},attrs={}}, {__index=function(_,k) return methods[k] or noop end})
end
function CreateFrame(_,name)
    local f=widget()
    frames[#frames+1]=f
    if name then frames[name]=f end
    return f
end
methods.CreateTexture=widget
methods.CreateFontString=widget
function methods:SetScript(k,v) self.scripts[k]=v end
function methods:SetAttribute(k,v) assert(not combat) self.attrs[k]=v end
function methods:GetAttribute(k) return self.attrs[k] end
function methods:SetText(v) self.caption=v lastText=v end
bindings = {W="MOVEFORWARD"}
saved = 0
function GetBindingKey(action)
    for k,v in pairs(bindings) do if v==action then return k end end
end
function GetBindingAction(key) return bindings[key] or "" end
function SetBinding(k,v) bindings[k]=v return true end
function GetCurrentBindingSet() return ACCOUNT_BINDINGS end
function SaveBindings(set) assert(set==ACCOUNT_BINDINGS) saved=saved+1 end
IsAltKeyDown=noop
IsControlKeyDown=noop
IsShiftKeyDown=noop
function methods:IsShown() return self.visible==true end
function methods:Show() self.visible=true end
function methods:Hide() self.visible=false end
RegisterStateDriver=noop
SlashCmdList={}
C_Timer={NewTicker=widget,After=function(_,fn) timeout=fn end}
function InCombatLockdown() return combat end
plates, group, nearby = {}, 0, {}
function UnitGUID(u)
    if u=="target" then return guid end
    if u:match("^nameplate") then return nearby[u] end
    return nearby[u] or u
end
local now=0
function advance(seconds) now = now + seconds end
function waitPastPlayerRetry() advance(PLAYER_RETRY_SECONDS + 1) end
function GetTime() return now end
plateName="Alice"
function GetNormalizedRealmName() return "LocalRealm" end
function UnitName(u)
    if u==PRIMARY_PLATE then return plateName,"LocalRealm" end
    return u
end
function IsInRaid() return false end
function GetNumSubgroupMembers() return group end
C_NamePlate={GetNamePlates=function() return plates end}
function UnitIsPlayer() return true end
UnitCanAssist=UnitIsPlayer
function UnitIsDeadOrGhost() return false end
function UnitIsUnit(a,b) return a==b end
playerClass = "PALADIN"
function UnitClass(unit)
    if unit == "player" then return playerClass, playerClass end
    return "Mage","MAGE"
end
C_UnitAuras={GetUnitAuras=function() return auras end}
C_SpellBook={IsSpellKnown=function(id) return id==WISDOM_R1 or id==KINGS end}
C_Spell={GetSpellName=function(id) return "Spell "..id end,IsSpellHelpful=UnitIsPlayer,IsSpellUsable=UnitIsPlayer,
    GetSpellCooldown=function() return {duration=0} end,IsSpellInRange=UnitIsPlayer}
local function loadAddon(ns)
    for line in io.lines("Bufferino.toc") do
        local file = line:match("^([^#]+%.lua)%s*$")
        if file then
            local path = file:gsub("\\","/")
            setfenv(assert(loadfile(path)), _G)("Bufferino", ns)
        end
    end
end
function start(class)
    playerClass = class or "PALADIN"
    loadAddon(Bufferino)
    if not Bufferino.provider then return end
    events = assert(listeners.ADDON_LOADED)
    plateEvents = assert(listeners.NAME_PLATE_UNIT_ADDED)
    cast = frames.BufferinoCast
    event("ADDON_LOADED")
end

function event(name)
    events.scripts.OnEvent(events, name, "Bufferino")
end

function readyTarget()
    auras = {{name="Fortitude"}}
    bindings.G = "CLICK BufferinoCast:LeftButton"
    start()
    event("PLAYER_TARGET_CHANGED")
end

function nearbyPlayer()
    guid = nil
    nearby[PRIMARY_PLATE] = "different"
    readyTarget()
end

-- Inspect the prepared secure action without executing it.
function active()
    if not cast.attrs.type then assert(not cast.attrs.macrotext) return nil end
    assert(cast.attrs.type=="macro")
    local body=assert(cast.attrs.macrotext:match("^(.*)\n/bufferino _done$"))
    local token,id=body:match("^/cast %[@(%w+),help,nodead,nocombat%] Spell (%d+)$")
    if not id then
        local prefix = "/stopmacro [combat]\n/cleartarget\n/targetexact Alice\n/cast [@target,exists,help,nodead,nocombat] Spell "
        assert(body:sub(1,#prefix)==prefix)
        token,id=PRIMARY_PLATE,body:sub(#prefix+1):match("^(%d+)\n/bufferino _picked\n/targetfriendplayer %[noexists%]$")
    end
    assert(token and id)
    return tonumber(id),token
end
function nextUnit()
    local _,_,_,unit = Bufferino.findNext()
    return unit
end
function expectAction(expectedSpell, expectedUnit)
    local id,unit = active()
    assert(id == expectedSpell, "Expected spell "..expectedSpell..", got "..tostring(id))
    assert(unit == expectedUnit, "Expected "..expectedUnit..", got "..tostring(unit))
end
function sendLowLevelError(message)
    events.scripts.OnEvent(events,"UI_ERROR_MESSAGE",MOCK_ERROR_TYPE,message)
end
function refreshBindings() event("UPDATE_BINDINGS") end

function keyDown()
    cast.scripts.PreClick(cast, "LeftButton", true)
end

function afterClick()
    cast.scripts.PostClick(cast, "LeftButton", true)
end
