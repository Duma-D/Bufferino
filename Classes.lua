local _, Bufferino = ...
-- The player selects the spell provider. The target selects a priority row.
local _, class = UnitClass("player")
Bufferino.playerClass = class
Bufferino.targetClasses = {"WARRIOR","ROGUE","HUNTER","MAGE","WARLOCK","PRIEST","PALADIN","DRUID","SHAMAN"}
