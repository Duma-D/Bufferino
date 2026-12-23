if not SUITE_LOADER then return dofile("tests/run.lua") end

local tests = {}

function tests.complete_class_priorities()
    start()
    local options = Bufferino.provider.options
    for _,class in ipairs(Bufferino.targetClasses) do
        local order = Bufferino.priorities[class]
        assert(#order == #options, class)
        local seen = {}
        for _,name in ipairs(order) do seen[name] = true end
        for _,name in ipairs(options) do assert(seen[name], class.." missing "..name) end
    end
    assert(Bufferino.priorities.WARRIOR ~= Bufferino.priorities.ROGUE)
end

function tests.migrate_once_and_keep_disabled_choices()
    BufferinoClassOrders = {PALADIN={MAGE={"Kings"}, HUNTER={"Wisdom","Kings"}}}
    start()
    assert(table.concat(Bufferino.priorities.MAGE,",")=="Kings,Sanctuary,Light,Might")
    local hunter = Bufferino.priorities.HUNTER
    assert(table.concat(hunter,",")=="Wisdom,Kings,Might,Sanctuary,Light")
    table.remove(hunter)
    Bufferino.restoreOrders()
    assert(table.concat(Bufferino.priorities.HUNTER,",")=="Wisdom,Kings,Might,Sanctuary")
end

function tests.third_blessing_after_two_other_paladins()
    readyTarget()
    C_SpellBook.IsSpellKnown = function(id)
        return id == MIGHT_R1 or id == WISDOM_R1 or id == KINGS
    end
    auras[PRIMARY_BLESSING]={name="Wisdom",spellId=WISDOM_R1,isFromPlayerOrPlayerPet=false}
    auras[ADDITIONAL_BLESSING]={name="Kings",spellId=KINGS,isFromPlayerOrPlayerPet=false}
    event("SPELLS_CHANGED")
    assert(active()==MIGHT_R1)
    auras[PRIMARY_BLESSING].isFromPlayerOrPlayerPet=true
    event("PLAYER_TARGET_CHANGED")
    assert(not active())
end

function tests.greater_wisdom_from_another_paladin()
    readyTarget()
    auras[PRIMARY_BLESSING]={name="Greater Wisdom",spellId=GREATER_WISDOM_R1,sourceUnit="party1",isFromPlayerOrPlayerPet=false}
    event("PLAYER_TARGET_CHANGED")
    assert(active()==KINGS)
    auras[ADDITIONAL_BLESSING]={name="Kings",spellId=KINGS,sourceUnit="player"}
    event("PLAYER_TARGET_CHANGED")
    assert(not active())
end

function tests.disabled_blessing_from_self()
    readyTarget()
    assert(table.remove(Bufferino.priorities.MAGE)=="Might")
    auras[PRIMARY_BLESSING]={name="Greater Wisdom",spellId=GREATER_WISDOM_R1,sourceUnit="party1",isFromPlayerOrPlayerPet=false}
    auras[ADDITIONAL_BLESSING]={name="Might",spellId=MIGHT_R1,isFromPlayerOrPlayerPet=true}
    event("PLAYER_TARGET_CHANGED")
    assert(not active())
end

function tests.missing_caster_token()
    readyTarget()
    auras[PRIMARY_BLESSING]={name="Greater Wisdom",spellId=GREATER_WISDOM_R1,sourceUnit="party1",isFromPlayerOrPlayerPet=false}
    auras[PRIMARY_BLESSING].sourceUnit=nil
    event("PLAYER_TARGET_CHANGED")
    assert(active()==KINGS)
    auras[PRIMARY_BLESSING].isFromPlayerOrPlayerPet=nil
    event("PLAYER_TARGET_CHANGED")
    assert(not active())
end

function tests.nameplate_ownership()
    nearbyPlayer()
    plates={{namePlateUnitToken=PRIMARY_PLATE}}
    auras[PRIMARY_BLESSING]={name="Wisdom",spellId=WISDOM_R1,isFromPlayerOrPlayerPet=false}
    assert(Bufferino.check(PRIMARY_PLATE)==KINGS)
    auras[PRIMARY_BLESSING].isFromPlayerOrPlayerPet=true
    assert(not Bufferino.check(PRIMARY_PLATE))
    auras[PRIMARY_BLESSING].isFromPlayerOrPlayerPet=nil
    assert(not Bufferino.check(PRIMARY_PLATE))
end

function tests.own_wisdom_blocks_cast()
    nearbyPlayer()
    auras[PRIMARY_BLESSING]={name="Wisdom",spellId=WISDOM_R1,sourceUnit="player"}
    event("PLAYER_TARGET_CHANGED")
    keyDown()
    assert(not active())
end

return tests
