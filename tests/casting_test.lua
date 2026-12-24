if not SUITE_LOADER then return dofile("tests/run.lua") end

local tests = {}

function tests.revalidate_before_click()
    nearbyPlayer()
    assert(cast.attrs.useOnKeyDown==true)
    SlashCmdList.BUFFERINO("toggle")
    expectAction(WISDOM_R1, PRIMARY_PLATE)
    keyDown()
    assert(active()==WISDOM_R1)
    afterClick()
    waitPastPlayerRetry()
    assert(not active())
    auras[PRIMARY_BLESSING]={name="Wisdom",spellId=WISDOM_R1,sourceUnit="party1",isFromPlayerOrPlayerPet=false}
    SlashCmdList.BUFFERINO("toggle")
    assert(active()==KINGS)
    nearby[PRIMARY_PLATE]="replacement"
    keyDown()
    assert(not active())
end

function tests.match_cast_guid()
    nearbyPlayer()
    keyDown()
    expectAction(WISDOM_R1, PRIMARY_PLATE)
    afterClick()
    waitPastPlayerRetry()
    assert(not active())
    events.scripts.OnEvent(events,"UNIT_SPELLCAST_SENT","player","Mage","cast1",WISDOM_R1)
    assert(lastText=="Cast sent")
    events.scripts.OnEvent(events,"UNIT_SPELLCAST_SUCCEEDED","player","cast2",WISDOM_R1)
    assert(lastText=="Cast sent")
    events.scripts.OnEvent(events,"UNIT_SPELLCAST_SUCCEEDED","player","cast1",WISDOM_R1)
    assert(lastText=="WoW confirmed the cast")
    timeout()
    assert(lastText=="WoW confirmed the cast")
end

function tests.cycle_then_cast()
    nearbyPlayer()
    keyDown()
    SlashCmdList.BUFFERINO("_done")
    afterClick()
    timeout()
    assert(lastText=="Press again to cycle friendly players")
    keyDown()
    assert(cast.attrs.macrotext=="/targetfriendplayer [nocombat]\n/bufferino _done")
    guid="another"
    event("PLAYER_TARGET_CHANGED")
    SlashCmdList.BUFFERINO("_done")
    afterClick()
    timeout()
    assert(lastText=="Press again to cast on this player")
    auras[PRIMARY_BLESSING]={name="Wisdom",spellId=WISDOM_R1,isFromPlayerOrPlayerPet=false}
    keyDown()
    expectAction(KINGS, "target")
    afterClick()
    auras[PRIMARY_BLESSING]=nil
    guid=nil
    event("PLAYER_ENTERING_WORLD")
end

function tests.remember_target_during_click()
    nearbyPlayer()
    keyDown()
    guid=nearby[PRIMARY_PLATE]
    event("PLAYER_TARGET_CHANGED")
    assert(active()==WISDOM_R1)
    SlashCmdList.BUFFERINO("_done")
    afterClick()
    guid=nil
    timeout()
    assert(lastText=="Target acquired, no cast event")
end

function tests.blocked_action()
    nearbyPlayer()
    keyDown()
    afterClick()
    waitPastPlayerRetry()
    events.scripts.OnEvent(events,"ADDON_ACTION_BLOCKED","Bufferino","RunMacroText")
    timeout()
    assert(lastText=="WoW blocked RunMacroText")
end

function tests.restricted_event()
    nearbyPlayer()
    keyDown()
    afterClick()
    waitPastPlayerRetry()
    issecretvalue=function(value) return value=="hidden" end
    events.scripts.OnEvent(events,"UNIT_SPELLCAST_SENT","player","Mage","hidden",WISDOM_R1)
    timeout()
    assert(lastText=="Event data unavailable: UNIT_SPELLCAST_SENT")
end

function tests.combat_lockdown()
    start()
    combat=true
    keyDown()
    assert(not active())
end

function tests.line_of_sight_moves_on_then_expires()
    readyTarget()
    nearby[PRIMARY_PLATE] = "nextMage"
    keyDown()
    SPELL_FAILED_LINE_OF_SIGHT = "Localized sight error"
    events.scripts.OnEvent(events,"UI_ERROR_MESSAGE",MOCK_ERROR_TYPE,SPELL_FAILED_LINE_OF_SIGHT)
    afterClick()
    expectAction(WISDOM_R1, PRIMARY_PLATE)
    assert(nextUnit()==PRIMARY_PLATE)
    waitPastPlayerRetry()
    assert(nextUnit()=="target")
end

function tests.late_line_of_sight_error_defers_original_player()
    readyTarget()
    nearby[PRIMARY_PLATE] = guid
    keyDown()
    afterClick()
    guid="newTarget"
    events.scripts.OnEvent(events,"UI_ERROR_MESSAGE",MOCK_ERROR_TYPE,"Target not in line of sight")
    expectAction(WISDOM_R1,"target")
    guid=nil
    assert(not nextUnit())
    waitPastPlayerRetry()
    assert(nextUnit()==PRIMARY_PLATE)
end

return tests
