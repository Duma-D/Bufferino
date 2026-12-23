if not SUITE_LOADER then return dofile("tests/run.lua") end

local tests = {}

function tests.plate_settings()
    start()
    local cvars={nameplateShowFriends="0",nameplateShowFriendlyPlayers="0"}
    C_CVar={GetCVar=function(k) return cvars[k] end,SetCVar=function(k,v) cvars[k]=v end}
    assert(Bufferino.platesOff())
    combat=true
    Bufferino.enablePlates()
    assert(Bufferino.platesOff())
    combat=false
    Bufferino.enablePlates()
    assert(not Bufferino.platesOff())
end

function tests.partial_frame_list()
    nearbyPlayer()
    plates={{namePlateUnitToken=UNRELATED_PLATE}}
    assert(nextUnit()==PRIMARY_PLATE)
end

function tests.event_only_plate()
    start()
    guid=nil
    auras={{name="Fortitude"}}
    nearby[EVENT_ONLY_PLATE]="E"
    plateEvents.scripts.OnEvent(plateEvents,"NAME_PLATE_UNIT_ADDED",EVENT_ONLY_PLATE)
    assert(nextUnit()==EVENT_ONLY_PLATE)
    Bufferino.scan()
    plateEvents.scripts.OnEvent(plateEvents,"NAME_PLATE_UNIT_REMOVED",EVENT_ONLY_PLATE)
    assert(not Bufferino.findNext())
end

function tests.reused_plate()
    nearbyPlayer()
    refreshBindings()
    expectAction(WISDOM_R1, PRIMARY_PLATE)
    nearby[PRIMARY_PLATE]="D"
    keyDown()
    assert(not active())
end

function tests.party_before_plate()
    nearbyPlayer()
    group=1
    event("PLAYER_TARGET_CHANGED")
    expectAction(WISDOM_R1, "party1")
end

function tests.unsafe_name()
    nearbyPlayer()
    plateName="Alice\n/cast Other"
    assert(not Bufferino.findNext())
end

function tests.retry_by_guid()
    nearbyPlayer()
    keyDown()
    afterClick()
    advance(CAST_TIMEOUT_SECONDS)
    timeout()
    assert(lastText=="Macro completion not observed")
    nearby[SECOND_PLATE]="Second"
    assert(nextUnit()==SECOND_PLATE)
    nearby[PRIMARY_PLATE]="Reused"
    assert(nextUnit()==PRIMARY_PLATE)
    nearby[PRIMARY_PLATE]="different"
    nearby[SECOND_PLATE]=nil
    guid="different"
    assert(not Bufferino.findNext())
    guid=nil
    advance(PLAYER_RETRY_SECONDS)
    assert(nextUnit()==PRIMARY_PLATE)
end

return tests
