if not SUITE_LOADER then return dofile("tests/run.lua") end

local tests = {}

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
