if not SUITE_LOADER then return dofile("tests/run.lua") end

local function rankedMage()
    guid="lowMage"
    local levels = {
        [WISDOM_R1] = 14,
        [WISDOM_R2] = 24,
        [WISDOM_R3] = 34,
        [KINGS] = 20,
    }
    local LEVEL_ALLOWANCE = 10
    local MAGE_LEVEL_FOR_WISDOM_R2 = 18
    MIN_LEVEL_FOR_RANK_3 = levels[WISDOM_R3] - LEVEL_ALLOWANCE
    BELOW_FIRST_RANK = levels[WISDOM_R1] - LEVEL_ALLOWANCE - 1
    UNKNOWN_LEVEL = -1
    level = MAGE_LEVEL_FOR_WISDOM_R2
    function UnitLevel() return level end
    C_SpellBook.IsSpellKnown=function(id) return levels[id]~=nil end
    C_Spell.GetSpellLevelLearned=function(id) return levels[id] end
    C_Spell.GetSpellSubtext=function(id)
        return ({[WISDOM_R1]="Rank 1",[WISDOM_R2]="Rank 2",[WISDOM_R3]="Rank 3"})[id]
    end
    C_Spell.GetSpellName=function(id)
        if levels[id] and id~=KINGS then return "Blessing of Wisdom" end
        return "Spell "..id
    end
    SPELL_FAILED_LOWLEVEL="Recipient below minimum"
    readyTarget()
    event("SPELLS_CHANGED")
end

local tests = {}

function tests.level_boundaries()
    rankedMage()
    assert(Bufferino.check("target")==WISDOM_R2)
    assert(cast.attrs.macrotext:find("Blessing of Wisdom(Rank 2)",1,true))
    level = MIN_LEVEL_FOR_RANK_3
    assert(Bufferino.check("target")==WISDOM_R3)
    level = BELOW_FIRST_RANK
    assert(not Bufferino.check("target"))
    level = UNKNOWN_LEVEL
    assert(Bufferino.check("target")==WISDOM_R3)
end

function tests.retry_lower_rank()
    rankedMage()
    keyDown()
    afterClick()
    events.scripts.OnEvent(events,"UNIT_SPELLCAST_FAILED","player","cast3",WISDOM_R2)
    local delayed=timeout
    sendLowLevelError(SPELL_FAILED_LOWLEVEL)
    delayed()
    assert(Bufferino.check("target")==WISDOM_R1)
    assert(cast.attrs.macrotext:find("Blessing of Wisdom(Rank 1)",1,true))
    assert(lastText=="Next press: Wisdom (Rank 1)")
    guid="otherMage"
    assert(Bufferino.check("target")==WISDOM_R2)
    guid="lowMage"
    auras[PRIMARY_BLESSING]={name="Wisdom",spellId=WISDOM_R1,sourceUnit="player"}
    assert(not Bufferino.check("target"))
    auras[PRIMARY_BLESSING]=nil
end

function tests.exhaustion_and_expiry()
    rankedMage()
    keyDown()
    afterClick()
    events.scripts.OnEvent(events,"UNIT_SPELLCAST_FAILED","player","cast3",WISDOM_R2)
    local delayed=timeout
    sendLowLevelError(SPELL_FAILED_LOWLEVEL)
    delayed()
    assert(Bufferino.check("target")==WISDOM_R1)
    keyDown()
    sendLowLevelError("Target is too low level")
    afterClick()
    assert(Bufferino.check("target")==KINGS)
    advance(RANK_REJECTION_SECONDS + 1)
    assert(Bufferino.check("target")==WISDOM_R2)
end

function tests.changed_recipient()
    rankedMage()
    event("PLAYER_TARGET_CHANGED")
    keyDown()
    afterClick()
    guid="otherMage"
    sendLowLevelError(SPELL_FAILED_LOWLEVEL)
    guid="lowMage"
    assert(Bufferino.check("target")==WISDOM_R2)
end

function tests.missing_rank_metadata()
    rankedMage()
    -- If the client omits rank text, never substitute the rejected high rank.
    C_Spell.GetSpellSubtext=nil
    event("SPELLS_CHANGED")
    assert(Bufferino.check("target")==KINGS)
    assert(not cast.attrs.macrotext:find("Blessing of Wisdom",1,true))
    C_Spell.GetSpellLevelLearned=nil
    event("SPELLS_CHANGED")
    assert(Bufferino.check("target")==WISDOM_R3)
    assert(Bufferino.rejectRank(guid,WISDOM_R3))
    assert(Bufferino.check("target")==KINGS)
end

return tests
