local _, Bufferino = ...
local say, show = Bufferino.say, Bufferino.show
if not Bufferino.provider then
    SLASH_BUFFERINO1 = "/bufferino"
    SlashCmdList.BUFFERINO = function()
        say("No buffs configured for your class (" .. tostring(Bufferino.playerClass) .. ").")
    end
    return
end

local button, watching
local events = CreateFrame("Frame")

local function arm(id, unit)
    if unit ~= "target" and unit ~= "player" and not unit:match("^party[1-4]$")
        and not unit:match("^raid%d+$") and not unit:match("^nameplate%d+$") then
        return say("Use target, player, partyN, raidN or nameplateN")
    end
    local info = Bufferino.read(C_Spell.GetSpellInfo(id))
    if not info or not Bufferino.read(C_SpellBook.IsSpellKnown(id))
        or not Bufferino.read(C_Spell.IsSpellHelpful(id)) then return say("Need a known helpful spell ID") end
    if not Bufferino.read(UnitIsPlayer(unit)) or not Bufferino.read(UnitCanAssist("player", unit))
        or Bufferino.read(UnitIsDeadOrGhost(unit)) then return say("Choose a living assistable player") end
    if not button then
        button = CreateFrame("Button", "BufferinoProbeButton", UIParent, "SecureActionButtonTemplate")
        button:Hide()
        button:SetSize(340, 36)
        button:SetPoint("CENTER", 0, -160)
        button:SetNormalTexture("Interface/Buttons/UI-Panel-Button-Up")
        button:SetHighlightTexture("Interface/Buttons/UI-Panel-Button-Highlight")
        button:SetNormalFontObject(GameFontNormal)
        button:RegisterForClicks("AnyDown", "AnyUp")
    end
    button:SetAttribute("type1", nil)
    button:SetAttribute("unit", unit)
    button:SetAttribute("spell", id)
    button:SetText("Test " .. Bufferino.read(info.name) .. " (" .. id .. ") on " .. unit)
    RegisterStateDriver(button, "visibility", "[combat] hide; show")
    button:SetAttribute("type1", "spell")
    say("Real cast on left click. Unit follows token changes. Disarm with /bufferino off.")
end

function Bufferino.disarm()
    if button then
        button:SetAttribute("type1", nil)
        UnregisterStateDriver(button, "visibility")
        button:Hide()
    end

end

local function report(event, unit, a, b, c)
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        say(event .. " lockdown=" .. show(InCombatLockdown()))
    elseif event == "PLAYER_TARGET_CHANGED" then
        if not InCombatLockdown() then Bufferino.unit("target") end
    elseif Bufferino.read(unit) == "player" then
        if event == "UNIT_SPELLCAST_SENT" then
            say(event .. " recipient=" .. show(a) .. " cast=" .. show(b) .. " spell=" .. show(c))
        else
            say(event .. " cast=" .. show(a) .. " spell=" .. show(b))
        end
    end
end

events:SetScript("OnEvent", function(_, ...)
    if not pcall(report, ...) then say("Event data unavailable") end
end)

local function watch()
    events:UnregisterAllEvents()
    watching = not watching
    if watching then
        for _, name in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED",
            "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED",
            "UNIT_SPELLCAST_INTERRUPTED"}) do
            if not pcall(events.RegisterEvent, events, name) then say("Unavailable event " .. name) end
        end
    end
    say("Watching=" .. show(watching))
end

local function run(msg)
    local cmd, args = msg:match("^%s*(%S*)%s*(.-)%s*$")
    local unit = args ~= "" and args or "target"
    if cmd == "" or cmd == "ui" then return Bufferino.toggle() end
    if cmd == "priorities" then
        for class, list in pairs(Bufferino.priorities) do say(class .. "  " .. table.concat(list, " > ")) end
        return
    end
    if cmd == "build" then return Bufferino.build() end
    if cmd == "_done" then return Bufferino.actionComplete() end
    if cmd == "toggle" then return Bufferino.prepareOnce() end
    if cmd == "settings" then return Bufferino.settings() end
    if cmd == "watch" then return watch() end
    if InCombatLockdown() then return say("Wait until combat lockdown ends") end
    if cmd == "off" then Bufferino.disarm() return say("Cast probe off") end
    if cmd == "unit" then return Bufferino.unit(unit) end
    if cmd == "scan" then return Bufferino.scan() end
    if cmd == "auras" then return Bufferino.auras(unit) end
    if cmd == "book" then return Bufferino.book(args) end
    local id, token = args:match("^(%d+)%s*(%w*)$")
    if id then
        if token == "" then token = "target" end
        if cmd == "spell" then return Bufferino.spell(tonumber(id), token) end
        if cmd == "arm" then return arm(tonumber(id), token) end
    end
    say("/bufferino ui | settings | toggle | priorities | build | scan | unit [unit] | auras [unit] | book [text]")
    say("/bufferino spell ID [unit] | arm ID [unit] | off | watch")
end

SLASH_BUFFERINO1 = "/bufferino"
SlashCmdList.BUFFERINO = function(msg)
    local ok, err = pcall(run, msg)
    if not ok then say("Probe unavailable: " .. show(err)) end
end
