local addon, Bufferino = ...
if not Bufferino.provider then return end
local options = Bufferino.provider.options
local editorHeight = 70 + 29 * #options
local panel = CreateFrame("Frame", nil, UIParent)
panel:SetSize(332, 146)
panel:SetPoint("CENTER", 0, 170)
panel:SetMovable(true)
panel:SetClampedToScreen(true)
panel:EnableMouse(true)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
local bg = panel:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(0.04, 0.06, 0.10, 0.96)

local function label(parent,x,y,font,text)
    local l = parent:CreateFontString(nil,"OVERLAY",font)
    l:SetPoint("TOPLEFT",x,-y)
    l:SetText(text)
    return l
end
local function button(parent,x,y,width,text,action)
    local b = CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetPoint("TOPLEFT",x,-y)
    b:SetSize(width,24)
    b:SetText(text)
    b:SetScript("OnClick",action)
    return b
end
label(panel,14,12,"GameFontNormalLarge","Bufferino  0.1.12")
button(panel,290,7,30,"X",function() panel:Hide() end)
local status = label(panel,14,40,"GameFontHighlight","Stopped")
local summary = label(panel,14,63,"GameFontNormalSmall","")
summary:SetWidth(305)
summary:SetJustifyH("LEFT")
local plates = button(panel,12,76,308,"Enable friendly player nameplates",function()
    Bufferino.enablePlates()
end)
local function updatePlates()
    if Bufferino.platesOff() then plates:Show() summary:Hide()
    else plates:Hide() summary:Show() end
end
updatePlates()
button(panel,12,108,162,"Priorities",function() Bufferino.settings() end)
Bufferino.attachBinding(panel,button(panel,182,108,138,"Bind key",function() end),status)

local editor = CreateFrame("Frame",nil,panel)
editor:SetPoint("TOPLEFT",0,-146)
editor:SetSize(332,editorHeight)
editor:Hide()
local index, rows = 1, {}
local title = label(editor,55,6,"GameFontNormal","")
title:SetWidth(220)
local refresh
local function draw()
    local key = Bufferino.targetClasses[index]
    local order = Bufferino.priorities[key]
    title:SetText(key)
    local all, enabled = {}, {}
    for i,name in ipairs(order) do all[i], enabled[name] = name,true end
    for _,name in ipairs(Bufferino.provider.defaults[key] or Bufferino.provider.fallback) do
        if not enabled[name] then all[#all+1] = name end
    end
    for i,row in ipairs(rows) do
        row.name = all[i]
        row.text:SetText((order[i] and i .. ". " or "|cff888888- ") .. all[i] .. "|r")
        row.up:SetEnabled(i > 1 and i <= #order)
        row.down:SetEnabled(i < #order)
        row.switch:SetText(order[i] and "Disable" or "Enable")
    end
end
local function edit(i,delta)
    local order = Bufferino.priorities[Bufferino.targetClasses[index]]
    if delta then
        order[i],order[i+delta] = order[i+delta],order[i]
    elseif order[i] then table.remove(order,i)
    else order[#order+1] = rows[i].name end
    draw()
    refresh()
end
button(editor,12,0,40,"<",function() index=(index-2)%#Bufferino.targetClasses+1 draw() end)
button(editor,280,0,40,">",function() index=index%#Bufferino.targetClasses+1 draw() end)
for i = 1,#options do
    local y = 31+(i-1)*29
    rows[i] = {
        text=label(editor,15,y+6,"GameFontHighlight",""),
        up=button(editor,134,y,40,"Up",function() edit(i,-1) end),
        down=button(editor,176,y,56,"Down",function() edit(i,1) end),
        switch=button(editor,234,y,86,"",function() edit(i) end),
    }
end
label(editor,14,editorHeight-32,"GameFontNormalSmall","First learned, missing buff wins. Changes saved.")
function Bufferino.toggle()
    if panel:IsShown() then panel:Hide() else panel:Show() refresh() end
end
function Bufferino.settings()
    if editor:IsShown() and panel:IsShown() then
        editor:Hide()
        panel:SetHeight(146)
    else
        panel:Show()
        panel:SetHeight(146 + editorHeight)
        draw()
        editor:Show()
    end
end

-- Keep protected controls separate from the movable editor.
local cast = CreateFrame("Button","BufferinoCast",UIParent,"SecureActionButtonTemplate,SecureHandlerStateTemplate")
-- A macro or binding invokes this button. It has no clickable screen area.
cast:SetPoint("CENTER")
cast:SetSize(1,1)
cast:SetAlpha(0)
cast:EnableMouse(false)
cast:RegisterForClicks("LeftButtonDown")
cast:SetAttribute("useOnKeyDown",true)
cast:SetAttribute("_onstate-lock", [[
    if newstate == "combat" then
        self:SetAttribute("type",nil)
        self:SetAttribute("macrotext",nil)
    end
]])
RegisterStateDriver(cast,"lock","[combat] combat; safe")
RegisterStateDriver(cast,"visibility","[combat] hide; show")
local armed, recipient, selected, spell, display
local pending, ticker, clicking
local refreshAfterClick
local cycleMode, selecting = false, false
local function clear()
    selecting = false
    armed,recipient,selected,spell,display = nil,nil,nil,nil,nil
    cast:SetAttribute("type",nil)
    cast:SetAttribute("macrotext",nil)
end
clear()

-- Prepare the secure action ahead of the hardware event.
refresh = function()
    if clicking or InCombatLockdown() then return end
    local id,text,guid,unit,name = Bufferino.findNext()
    -- If exact targeting failed, keep the current target while cycling.
    -- Clearing it would restart the cycle on the same player every time.
    if cycleMode and ((not unit and text ~= "Waiting for cooldown" and text ~= "Low mana")
        or (unit and unit:match("^nameplate"))) then
        if selecting and cast:GetAttribute("type") == "macro" then return end
        clear()
        selecting = true
        cast:SetAttribute("macrotext","/targetfriendplayer [nocombat]\n/bufferino _done")
        cast:SetAttribute("type","macro")
        return
    end
    if id == armed and guid == recipient and unit == selected
        and (not id or cast:GetAttribute("type") == "macro") then return end
    clear()
    if not id then return end
    local ok,localized = pcall(C_Spell.GetSpellName,id)
    if not ok or (issecretvalue and issecretvalue(localized))
        or type(localized) ~= "string" or localized == "" then return end
    if localized:find("[%c;]") then return end
    local baseName = localized
    local rank = Bufferino.rankLabel(id)
    if rank then
        localized = localized.."("..rank..")"
        text = text.." ("..rank..")"
    end
    local command
    if unit:match("^nameplate%d+$") then
        -- Nameplates are inspection tokens. Clear first so a failed name
        -- lookup cannot leave a previous friendly target eligible for /cast.
        command = "/stopmacro [combat]\n/cleartarget\n/targetexact "..name
            .."\n/cast [@target,exists,help,nodead,nocombat] "..localized.."\n/bufferino _picked"
        -- Only try a short cross-realm name AFTER the cast line. A new
        -- recipient must be inspected before we can cast anything on them.
        local short = name:match("^([^%-]+)%-")
        if short then command = command.."\n/targetexact [noexists] "..short end
        command = command.."\n/targetfriendplayer [noexists]"
    elseif unit=="target" or unit:match("^party%d+$") or unit:match("^raid%d+$") then
        command = "/cast [@"..unit..",help,nodead,nocombat] "..localized
    else return end
    cast:SetAttribute("macrotext",command.."\n/bufferino _done")
    cast:SetAttribute("type","macro")
    armed,recipient,selected,spell,display = id,guid,unit,baseName,name.." - "..text
end

function Bufferino.prepareOnce()
    if InCombatLockdown() then return Bufferino.say("Combat restricted") end
    Bufferino.disarm()
    refresh()
    status:SetText(display or "No eligible player")
    summary:SetText("Use your assigned key to cast")
end

local function finish(message)
    pending = nil
    summary:SetText(message)
end

-- Observe selection during execution. Later manual target changes are unrelated.
local function observeTarget()
    if not pending or not pending.unit:match("^nameplate") or InCombatLockdown() then return end
    local ok,guid = pcall(function() return Bufferino.read(UnitGUID("target")) end)
    if not ok then return end
    if guid == pending.guid then pending.matched = true
    elseif guid then pending.different = true end
end

local function showSelection(attempt)
    if pending ~= attempt or InCombatLockdown() then return end
    local id,reason = Bufferino.check("target")
    status:SetText(id and ("Selected - "..reason) or reason)
    finish(id and "Press again to cast on this player" or "Press again to cycle friendly players")
end

function Bufferino.checkExact()
    if not pending or not pending.unit:match("^nameplate") then return end
    observeTarget()
    pending.exact = pending.matched == true
end

function Bufferino.actionComplete()
    if not pending then return end
    pending.completed = true
    observeTarget()
    if pending.unit == "cycle" or (pending.unit:match("^nameplate") and not pending.cast
        and (pending.exact == false or not pending.matched)) then
        cycleMode = true
        local attempt = pending
        C_Timer.After(0.15,function() showSelection(attempt) end)
    end
end

cast:SetScript("PreClick",function(_,button,down)
    if not down or InCombatLockdown() or button ~= "LeftButton" then return end
    pending = nil
    if not selected then refresh() end
    if selecting then
        clicking = true
        pending = {unit="cycle"}
        return
    end
    if not selected then
        status:SetText("No eligible player")
        summary:SetText("Check range, mana and friendly plates")
        return
    end
    local id, _, guid = Bufferino.check(selected)
    if id ~= armed or guid ~= recipient then
        clear()
        status:SetText("Recipient or blessing changed")
        summary:SetText("Press again to search")
        return
    end
    status:SetText(display)
    summary:SetText("Waiting for WoW to acknowledge cast")
    local attempt = {spell=spell, id=id, unit=selected, guid=guid}
    Bufferino.endRetry()
    pending = attempt
    clicking = true
    C_Timer.After(2,function()
        if pending == attempt then
            local why = "Macro completion not observed"
            if attempt.matched then why = "Target acquired, no cast event"
            elseif attempt.completed and attempt.unit:match("^nameplate") then
                why = attempt.different and "Different target selected" or "Macro ran, name lookup failed"
            elseif attempt.completed then
                why = "Macro ran, no cast event"
            end
            finish(attempt.error or (attempt.cast and "Cast sent, result unavailable")
                or attempt.detail or why)
        end
    end)
end)
cast:SetScript("PostClick",function(_,_,down)
    clicking = false
    if down and not InCombatLockdown() then
        observeTarget()
        if pending and pending.unit:match("^nameplate") and not cycleMode then
            Bufferino.deferPlayer(pending.guid)
        end
        clear()
        if refreshAfterClick then
            refreshAfterClick = false
            refresh()
        end
        if pending and pending.unit=="cycle" and not pending.completed then
            finish("Selection command not confirmed")
        end
    end
end)

local function rankFailure(message)
    if pending.unit == "cycle" or InCombatLockdown() then return false end
    if message ~= SPELL_FAILED_LOWLEVEL and message ~= "Target is too low level"
        and message ~= "Target is too low level." then return false end
    -- UI errors have no cast GUID. Require the original recipient to still
    -- match the actual cast unit, not just a previously seen nameplate.
    local unit = pending.unit:match("^nameplate") and "target" or pending.unit
    if Bufferino.read(UnitGUID(unit)) ~= pending.guid then return false end
    if not Bufferino.rejectRank(pending.guid,pending.id) then return false end
    Bufferino.retryRank(unit,pending.guid)
    local id,reason = Bufferino.check(unit)
    local label = id and Bufferino.rankLabel(id)
    finish(id and ("Next press: "..reason..(label and " ("..label..")" or ""))
        or ("Level too low - "..reason))
    if not clicking then refresh() end
    return true
end

local function result(event,unit,a,b,c)
    if not pending then return end
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if Bufferino.read(unit) == addon then finish("WoW blocked "..Bufferino.show(a)) end
        return
    end
    if event == "UI_ERROR_MESSAGE" then
        local message = Bufferino.read(a)
        if pending.guid and type(message) == "string" and
            (message == SPELL_FAILED_LINE_OF_SIGHT or message == "Target not in line of sight"
                or message == "Target not in line of sight.") then
            -- The target token can already belong to another player when
            -- the error arrives. Defer the GUID captured on this keypress.
            Bufferino.deferPlayer(pending.guid)
            finish("Line of sight blocked. Skipping this player.")
            if clicking then
                refreshAfterClick = true
            elseif not InCombatLockdown() then
                clear()
                refresh()
            end
            return
        end
        if type(message) == "string" and not rankFailure(message) then
            summary:SetText(message)
            pending.error=message
        end
        return
    end
    if pending.unit == "cycle" then return end
    if Bufferino.read(unit) ~= "player" then return end
    local sent = event == "UNIT_SPELLCAST_SENT"
    local castID,spellID = a,b
    if sent then castID,spellID = b,c end
    castID,spellID = Bufferino.read(castID),Bufferino.read(spellID)
    if spellID ~= pending.id and (not spellID or Bufferino.read(C_Spell.GetSpellName(spellID)) ~= pending.spell) then
        pending.detail = "Different spell reported by WoW"
        return
    end
    if pending.cast and castID ~= pending.cast then return end
    if sent then
        pending.cast = castID
        summary:SetText("Cast sent")
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        finish("WoW confirmed the cast")
    else
        -- Some clients report the failure before the explanatory UI error.
        local attempt = pending
        C_Timer.After(0.25,function()
            if pending == attempt then finish(attempt.error or "Cast failed or interrupted") end
        end)
    end
end

local events = CreateFrame("Frame")
for _,event in ipairs({"ADDON_LOADED","PLAYER_TARGET_CHANGED","PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED","PLAYER_ENTERING_WORLD","SPELLS_CHANGED","CVAR_UPDATE",
    "UPDATE_BINDINGS","UI_ERROR_MESSAGE","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN"}) do events:RegisterEvent(event) end
for _,event in ipairs({"UNIT_SPELLCAST_SENT","UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED"}) do
    events:RegisterUnitEvent(event,"player")
end
local loaded = false
events:SetScript("OnEvent",function(self,event,firstArg,...)
    if event == "ADDON_LOADED" then
        if firstArg ~= addon then return end
        self:UnregisterEvent(event)
        Bufferino.restoreOrders()
        draw()
        loaded = true
    elseif not loaded then return
    elseif event == "UI_ERROR_MESSAGE" or event:match("^UNIT_SPELLCAST") or event:match("^ADDON_ACTION") then
        if pending and not pcall(result,event,firstArg,...) then
            pending.detail = "Event data unavailable: "..event
        end
        return
    elseif event == "CVAR_UPDATE" then
        if firstArg=="nameplateShowFriends" or firstArg=="nameplateShowFriendlyPlayers" then updatePlates() end
        return
    elseif event == "PLAYER_REGEN_DISABLED" then
        status:SetText("Paused in combat")
        return
    elseif event == "PLAYER_TARGET_CHANGED" and clicking then
        observeTarget()
        return
    elseif event == "SPELLS_CHANGED" then Bufferino.invalidate()
    end
    if event == "PLAYER_ENTERING_WORLD" then
        cycleMode = false
        if selecting and not InCombatLockdown() then clear() end
        updatePlates()
    end
    if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" or event == "UPDATE_BINDINGS" then
        local bound = GetBindingKey("CLICK BufferinoCast:LeftButton")
        if bound and not ticker then
            ticker = C_Timer.NewTicker(0.75,refresh)
        elseif not bound and ticker then
            ticker:Cancel()
            ticker = nil
        end
        status:SetText(bound and "Ready for your key" or "Choose a buff key")
        summary:SetText("One press per blessing")
    end
    if InCombatLockdown() then return end
    if ticker then refresh() else clear() end
end)
