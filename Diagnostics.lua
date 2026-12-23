local _, Bufferino = ...

function Bufferino.say(message)
    print("|cff80dfffBufferino|r " .. message)
end

-- Stop before comparing, indexing or formatting protected results.
function Bufferino.read(value)
    if issecretvalue and issecretvalue(value) then error("restricted") end
    return value
end

local read, say = Bufferino.read, Bufferino.say
function Bufferino.show(value)
    if issecretvalue and issecretvalue(value) then return "<secret>" end
    if value == nil then return "?" end
    return tostring(value)
end
local show = Bufferino.show

function Bufferino.build()
    local version, build, _, toc = GetBuildInfo()
    say(version .. "." .. build .. " interface=" .. show(toc) ..
        " lockdown=" .. show(InCombatLockdown()) .. " secret check=" .. type(issecretvalue))
    for _, key in ipairs({"C_NamePlate", "C_UnitAuras", "C_SpellBook", "C_Spell",
                          "RegisterStateDriver", "TargetNearestFriendPlayer"}) do
        say(key .. " " .. type(_G[key]))
    end
    say("macro alias=" .. show(SLASH_TARGETFRIENDPLAYER1))
end

function Bufferino.unit(u)
    local _, class = UnitClass(u)
    say(u .. " exists=" .. show(UnitExists(u)) .. " guid=" .. show(UnitGUID(u)) ..
        " class=" .. show(class) .. " level=" .. show(UnitLevel(u)) ..
        " player=" .. show(UnitIsPlayer(u)) .. " assist=" .. show(UnitCanAssist("player", u)) ..
        " dead=" .. show(UnitIsDeadOrGhost(u)))
end

local function rank(id)
    local ok, result = pcall(function() return C_Spell.GetSpellSubtext(read(id)) end)
    if ok then return show(result) end
    return "?"
end

function Bufferino.auras(u)
    local guid = read(UnitGUID(u))
    if not guid then return say("No readable GUID") end
    for i = 1, 40 do
        local a = read(C_UnitAuras.GetAuraDataByIndex(u, i, "HELPFUL"))
        if read(UnitGUID(u)) ~= guid then return say("Unit changed, discard results") end
        if not a then
            return say(u .. " returned " .. (i-1) .. " rows. Missing buffs remain unknown.")
        end
        say(show(a.name) .. " id=" .. show(a.spellId) .. " rank=" .. rank(a.spellId) ..
            " source=" .. show(a.sourceUnit) .. " mine/pet=" .. show(a.isFromPlayerOrPlayerPet))
    end
    say("Stopped at 40 rows")
end

function Bufferino.book(filter)
    local book, bank = C_SpellBook, Enum.SpellBookSpellBank.Player
    local matches = 0
    for i = 1, read(book.GetNumSpellBookSkillLines()) do
        local line = read(book.GetSpellBookSkillLineInfo(i))
        for j = 1, read(line.numSpellBookItems) do
            local slot = read(line.itemIndexOffset) + j
            local item = read(book.GetSpellBookItemInfo(slot, bank))
            if item and read(item.itemType) == Enum.SpellBookItemType.Spell then
                local name, sub = book.GetSpellBookItemName(slot, bank)
                if read(name) and name:lower():find(filter:lower(), 1, true) then
                    matches = matches + 1
                    say(slot .. " " .. name .. " " .. show(sub) .. " id=" .. show(item.spellID)
                        .. " action=" .. show(item.actionID))
                end
            end
        end
    end
    say("Matching spell slots=" .. matches)
end

function Bufferino.spell(id, u)
    local s = C_Spell
    local info = read(s.GetSpellInfo(id))
    if not info then return say("Unknown spell ID") end
    say(show(info.name) .. " " .. rank(id) .. " known=" .. show(C_SpellBook.IsSpellKnown(id))
        .. " helpful=" .. show(s.IsSpellHelpful(id)) .. " in range (" .. u .. ")=" .. show(s.IsSpellInRange(id, u)))
    local usable, low = s.IsSpellUsable(id)
    say("usable=" .. show(usable) .. " low power=" .. show(low) .. " mana=" .. show(UnitPower("player", 0)))
    local cd = read(s.GetSpellCooldown(id))
    if cd then say("cooldown start=" .. show(cd.startTime) .. " duration=" .. show(cd.duration)
        .. " GCD=" .. show(cd.isOnGCD)) else say("Cooldown unknown") end
    local costs = read(s.GetSpellPowerCost(id))
    if not costs then return say("Costs unknown") end
    for _, cost in ipairs(costs) do
        say("power type=" .. show(read(cost).type) .. " cost=" .. show(cost.cost))
    end
end
