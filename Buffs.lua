local _, Bufferino = ...
local read, provider = Bufferino.read, Bufferino.provider
if not provider then return end

Bufferino.priorities = {}
function Bufferino.loadOrders(saved)
    for _, class in ipairs(Bufferino.targetClasses) do
        local order, seen = {}, {}
        local savedPriorities = type(saved) == "table" and saved[class]
        local hasSaved = type(savedPriorities) == "table"
        local priorities = hasSaved and savedPriorities or provider.defaults[class] or provider.fallback
        for _, name in ipairs(priorities) do
            for _, valid in ipairs(provider.options) do
                if name == valid and not seen[name] then
                    order[#order+1], seen[name] = name, true
                end
            end
        end
        if hasSaved and provider.extendLegacyOrder and not saved.fullDefaults then
            provider.extendLegacyOrder(class, order, seen)
        end
        Bufferino.priorities[class] = order
    end
end

function Bufferino.restoreOrders()
    if type(BufferinoClassOrders) ~= "table" then BufferinoClassOrders = {} end
    local saved = BufferinoClassOrders[Bufferino.playerClass]
    if Bufferino.playerClass == "PALADIN" and type(BufferinoOrders) == "table" then
        saved = saved or BufferinoOrders
        BufferinoOrders = nil
    end
    Bufferino.loadOrders(saved)
    -- Keep migration metadata out of the class rows printed by /bufferino priorities.
    local stored = {fullDefaults=true}
    for class,order in pairs(Bufferino.priorities) do stored[class] = order end
    BufferinoClassOrders[Bufferino.playerClass] = stored
end

local families, names, known
function Bufferino.invalidate() known = nil end
local function discover()
    Bufferino.resetRanks()
    local idsByFamily, lookup, learned = {}, {}, {}
    for family, ids in pairs(provider.ranks) do
        local variant = provider.variants and provider.variants[family]
        if variant then
            idsByFamily[variant] = family
            local name = read(C_Spell.GetSpellName(variant))
            if name then lookup[name] = family end
        end
        local normal = read(C_Spell.GetSpellName(ids[1]))
        if normal then lookup[normal] = family end
        for index, id in ipairs(ids) do
            idsByFamily[id] = family
            if read(C_SpellBook.IsSpellKnown(id)) and read(C_Spell.IsSpellHelpful(id)) then
                learned[family] = id
                Bufferino.recordRank(family,id,index)
            end
        end
    end
    families, names, known = idsByFamily, lookup, learned
end

-- Only families with the same non-nil slot can replace one another.
-- A different caster fills a family but leaves our slot available.
function Bufferino.choose(order, learned, buffs, slots)
    if not buffs then return nil, "Auras unavailable" end
    local blocked, reason = {}, nil
    for family, source in pairs(buffs) do
        local slot = slots and slots[family]
        if slot and source ~= "other" then
            blocked[slot] = source == "mine" and ("Your " .. family .. " is active")
                or ("Unknown caster: " .. family)
        end
    end
    for _, family in ipairs(order) do
        local slot = slots and slots[family]
        if learned[family] and not buffs[family] and not blocked[slot] then
            return learned[family], family
        end
        reason = reason or blocked[slot]
    end
    return nil, reason or "No missing learned buff"
end

local function owner(a)
    local mine = read(a.isFromPlayerOrPlayerPet)
    if mine then return "mine" end
    local source = read(a.sourceUnit)
    if source == "player" or (source and read(UnitIsUnit(source,"player"))) then return "mine" end
    -- The caster may have left or have no unit token outside the group.
    -- Only an explicit false distinguishes another caster from missing data.
    if mine == false then return "other" end
    return "unknown"
end

local function inspect(unit)
    if InCombatLockdown() then return nil, "Combat restricted" end
    local guid = read(UnitGUID(unit))
    if not guid or not read(UnitIsPlayer(unit)) or not read(UnitCanAssist("player",unit))
        or read(UnitIsDeadOrGhost(unit)) or read(UnitIsUnit(unit,"player")) then
        return nil, "Select another friendly player"
    end
    local _, class = UnitClass(unit)
    local order = Bufferino.priorities[read(class)]
    if not order then return nil, "Class unavailable" end
    if not known then discover() end
    local rows = read(C_UnitAuras.GetUnitAuras(unit,"HELPFUL"))
    if not rows or #rows == 0 then return nil, "No visible auras - paused" end
    local buffs = {}
    for _, row in ipairs(rows) do
        local name = read(read(row).name)
        if not name then return nil, "Aura unavailable" end
        local family = families[read(row.spellId)] or names[name]
        if family then
            local who = owner(row)
            if not buffs[family] or buffs[family] == "other" then buffs[family] = who end
        end
    end
    local id, reason = Bufferino.choose(order,Bufferino.allowedRanks(unit,guid,known),buffs,provider.slots)
    if not id then return nil, reason end
    local usable, low = C_Spell.IsSpellUsable(id)
    if not read(usable) then return nil, read(low) and "Low mana" or "Unavailable" end
    local cd = read(C_Spell.GetSpellCooldown(id))
    if not cd or read(cd.duration) ~= 0 then return nil, "Waiting for cooldown" end
    local range = read(C_Spell.IsSpellInRange(id,unit))
    if range == false then return nil, "Out of range" end
    if range ~= true then return nil, "Range unconfirmed" end
    if read(UnitGUID(unit)) ~= guid then return nil, "Target changed" end
    return id, reason, guid
end

function Bufferino.check(unit)
    local ok, id, label, guid = pcall(inspect,unit or "target")
    if not ok then return nil, "Data restricted or unavailable" end
    return id, label, guid
end
