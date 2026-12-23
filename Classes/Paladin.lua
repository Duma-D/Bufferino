local _, Bufferino = ...
if Bufferino.playerClass ~= "PALADIN" then return end

local options = {"Might","Wisdom","Kings","Sanctuary","Light"}
local defaults = {
    WARRIOR={"Might","Kings"}, ROGUE={"Might","Kings"},
    PALADIN={"Kings","Wisdom","Might"}, DRUID={"Kings","Wisdom","Might"},
    SHAMAN={"Wisdom","Kings","Might"},
}
local caster = {"Wisdom","Kings"}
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
    fallback = caster,
    ranks = ranks,
    variants = greater,
    slots = slots,
}
