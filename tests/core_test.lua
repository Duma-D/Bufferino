if not SUITE_LOADER then return dofile("tests/run.lua") end

local tests = {}

function tests.unsupported_caster()
    start("MAGE")
    SlashCmdList.BUFFERINO("toggle")
    assert(not Bufferino.provider and not Bufferino.running and #frames == 0)
end

function tests.paladin_provider()
    start()
    assert(Bufferino.provider and Bufferino.playerClass == "PALADIN")
end

function tests.shared_slots()
    start()
    -- Two exclusive buffs and one independent buff. Only the shared slot
    -- is blocked when the first buff is ours or its owner is unknown.
    local order = {"First", "Alternative", "Independent"}
    local learned = {First="primarySpell", Alternative="fallbackSpell", Independent="separateSpell"}
    local slots = {First="shared", Alternative="shared"}
    assert(Bufferino.choose(order,learned,{First="mine"},slots)==learned.Independent)
    assert(Bufferino.choose(order,learned,{First="unknown"},slots)==learned.Independent)
    assert(Bufferino.choose(order,learned,{First="other"},slots)==learned.Alternative)
    assert(Bufferino.choose(order,learned,{First="mine"})==learned.Alternative)
    assert(Bufferino.choose(order,learned,nil,slots)==nil)
    assert(Bufferino.choose(order,{Independent=learned.Independent},{},slots)==learned.Independent)
end

function tests.saved_priorities()
    BufferinoClassOrders={TEST={MAGE={"Example"}}}
    BufferinoOrders={ROGUE={"Kings","Kings","bad","Might"},HUNTER={}}
    start()
    assert(table.concat(Bufferino.priorities.ROGUE,",")=="Kings,Might,Sanctuary,Light,Wisdom")
    assert(#Bufferino.priorities.HUNTER==0)
    for _,f in ipairs(frames) do
        if f.caption=="Down" then f.scripts.OnClick() break end
    end
    assert(BufferinoOrders==nil and BufferinoClassOrders.PALADIN.WARRIOR[1]=="Kings")
    assert(BufferinoClassOrders.TEST.MAGE[1]=="Example")
    Bufferino.restoreOrders()
    assert(Bufferino.priorities.WARRIOR[1]=="Kings")
end

function tests.binding_conflicts()
    start()
    local bind,capture
    for _,f in ipairs(frames) do
        if f.caption=="Bind key" then bind=f end
        if f.scripts.OnKeyDown then capture=f end
    end
    local function press(k)
        bind.scripts.OnClick()
        assert(capture:IsShown())
        capture.scripts.OnKeyDown(capture,k)
        assert(not capture:IsShown())
    end
    press("ESCAPE")
    press("W")
    assert(saved==0 and bindings.W=="MOVEFORWARD")
    press("G")
    assert(bindings.G=="CLICK BufferinoCast:LeftButton" and saved==1)
    press("H")
    assert(not bindings.G and bind.caption=="Key: H" and saved==2)
end

function tests.combat_reset()
    readyTarget()
    assert(active()==WISDOM_R1)
    combat=true
    event("PLAYER_REGEN_DISABLED")
    auras={}
    combat=false
    event("PLAYER_REGEN_ENABLED")
    assert(not active() )
end

function tests.stale_target()
    start()
    bindings.G = "CLICK BufferinoCast:LeftButton"
    refreshBindings()
    assert(not active())
    auras={{name="Fortitude"}}
    event("PLAYER_TARGET_CHANGED")
    assert(active()==WISDOM_R1)
    guid="B"
    keyDown()
    assert(not active())
    event("PLAYER_TARGET_CHANGED")
    assert(active()==WISDOM_R1)
end

function tests.no_preview_button()
    start()
    for _,f in ipairs(frames) do assert(f.caption~="Preview") end
end

return tests
