local _, Bufferino = ...
if Bufferino.playerClass ~= "PALADIN" then return end

local options = {"Might","Wisdom","Kings","Sanctuary","Light"}
-- Highest priority first. Wisdom comes last for classes without mana.
local melee = {"Might","Kings","Sanctuary","Light","Wisdom"}
local caster = {"Wisdom","Kings","Sanctuary","Light","Might"}
local hybrid = {"Kings","Wisdom","Might","Sanctuary","Light"}
local manaAttacker = {"Wisdom","Kings","Might","Sanctuary","Light"}
local defaults = {
    WARRIOR=melee, ROGUE=melee,
    HUNTER=manaAttacker, SHAMAN=manaAttacker,
    MAGE=caster, WARLOCK=caster, PRIEST=caster,
    PALADIN=hybrid, DRUID=hybrid,
}

-- Before 0.1.11 only the first two or three choices were enabled by
-- default. Missing choices within that prefix were explicitly disabled.
local function extendLegacyOrder(class,order,seen)
    if #order == 0 then return end
    local oldCount = (class=="PALADIN" or class=="DRUID" or class=="SHAMAN") and 3 or 2
    local ranked = defaults[class] or caster
    for i=oldCount+1,#ranked do
        if not seen[ranked[i]] then order[#order+1] = ranked[i] end
    end
end
-- Normal blessings only for casting. Greater variants and Salvation also
-- occupy the caster's slot. Match localized aura names across ranks.
local ranks = {
    Might={19740,19834,19835,19836,19837,19838,25291},
    Wisdom={19742,19850,19852,19853,19854,25290},
    Kings={20217}, Sanctuary={20911,20912,20913,20914}, Light={19977,19978,19979},
    Salvation={1038},
}
local greater = {Might=25782,Wisdom=25894,Kings=25898,Sanctuary=25899,Light=25890,Salvation=25895}

-- All of our blessings share one slot per recipient, even disabled ones.
local slots = {}
for family in pairs(ranks) do slots[family] = "blessing" end

Bufferino.provider = {
    -- Estimated recipient threshold. A server rejection takes precedence.
    levelAllowance = 10,
    options = options,
    defaults = defaults,
    extendLegacyOrder = extendLegacyOrder,
    fallback = caster,
    ranks = ranks,
    variants = greater,
    slots = slots,
}
