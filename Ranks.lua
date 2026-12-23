local _, Bufferino = ...
if not Bufferino.provider then return end

-- Rank metadata changes with the spellbook, not with every scanned unit.
local ranks, byID, limits = {}, {}, {}
local function optional(fn, arg)
    if not fn then return end
    local ok,value = pcall(fn,arg)
    if ok and not (issecretvalue and issecretvalue(value)) then return value end
end

function Bufferino.resetRanks()
    ranks, byID = {}, {}
end

function Bufferino.recordRank(family,id,index)
    local level = optional(C_Spell.GetSpellLevelLearned,id)
    if type(level) ~= "number" or level <= 0 then level = nil end
    local label = optional(C_Spell.GetSpellSubtext,id)
    if type(label) ~= "string" or label == "" or label:find("[%c;()]") then label = nil end
    local entry = {family=family,id=id,index=index,level=level,label=label}
    ranks[family] = ranks[family] or {}
    table.insert(ranks[family],entry)
    byID[id] = entry
end

-- Preserve the working unranked command for the highest learned rank.
-- Never send an unranked command when a lower rank was requested.
function Bufferino.rankLabel(id)
    local entry = byID[id]
    if not entry then return end
    local list = ranks[entry.family]
    if entry ~= list[#list] then return entry.label end
end

function Bufferino.allowedRanks(unit,guid,known)
    local level = optional(UnitLevel,unit)
    local allowance = Bufferino.provider.levelAllowance
    local ceiling
    if allowance and type(level) == "number" and level > 0 then ceiling = level + allowance end
    local rejected = limits[guid]
    if rejected and rejected.expires <= GetTime() then
        limits[guid],rejected = nil,nil
    end
    if not ceiling and not rejected then return known end
    local allowed = {}
    for family,list in pairs(ranks) do
        local limit = rejected and rejected[family]
        for i=#list,1,-1 do
            local rank = list[i]
            if (not limit or rank.index < limit)
                and (not ceiling or not rank.level or rank.level <= ceiling)
                and (i == #list or rank.label) then
                allowed[family] = rank.id
                break
            end
        end
    end
    return allowed
end

-- Remember only the failed rank and higher ranks, for this recipient.
function Bufferino.rejectRank(guid,id)
    local rank = byID[id]
    if not rank or not guid then return end
    local now = GetTime()
    for key,entry in pairs(limits) do
        if entry.expires <= now then limits[key] = nil end
    end
    local entry = limits[guid] or {}
    entry[rank.family] = math.min(entry[rank.family] or rank.index,rank.index)
    entry.expires = now + 60
    limits[guid] = entry
    return true
end
