local _, Bufferino = ...
local action = "CLICK BufferinoCast:LeftButton"
BINDING_HEADER_BUFFERINO = "Bufferino"
_G["BINDING_NAME_" .. action] = "Cast recommended buff"

-- Use the active WoW binding set so the panel and game settings stay in sync.
local function assign(key)
    local current = GetBindingKey(action)
    local taken = GetBindingAction(key,true)
    local base = GetBindingAction(key)
    if (taken and taken ~= "" and taken ~= action)
        or (base and base ~= "" and base ~= action) then
        return "Key in use. Choose another."
    end
    if base == action then return end
    local set = GetCurrentBindingSet()
    if not SetBinding(key,action) then return "Could not bind that key." end
    if current then SetBinding(current) end
    SaveBindings(set)
end

function Bufferino.attachBinding(panel,button,status)
    local capture = CreateFrame("Frame",nil,panel)
    capture:Hide()
    local function update()
        local key = GetBindingKey(action)
        button:SetText(key and ("Key: " .. key) or "Bind key")
    end
    local function finish()
        capture:EnableKeyboard(false)
        capture:Hide()
        update()
    end
    capture:SetScript("OnHide",function(self)
        self:EnableKeyboard(false)
        update()
    end)
    capture:SetScript("OnKeyDown",function(_,key)
        if InCombatLockdown() or key == "ESCAPE" then finish() return end
        if key:match("^[LR]SHIFT$") or key:match("^[LR]CTRL$") or key:match("^[LR]ALT$") then return end
        if IsShiftKeyDown() then key = "SHIFT-" .. key end
        if IsControlKeyDown() then key = "CTRL-" .. key end
        if IsAltKeyDown() then key = "ALT-" .. key end
        finish()
        local ok,err = pcall(assign,key)
        update()
        if not ok then
            status:SetText("Use WoW Key Bindings > Bufferino")
        else
            status:SetText(err or "Press your key near friendly players")
        end
    end)
    button:SetScript("OnClick",function()
        if InCombatLockdown() then return end
        if capture:IsShown() then finish() return end
        capture:Show()
        capture:EnableKeyboard(true)
        capture:SetPropagateKeyboardInput(false)
        button:SetText("Press key / Esc")
    end)
    capture:RegisterEvent("UPDATE_BINDINGS")
    capture:RegisterEvent("PLAYER_REGEN_DISABLED")
    capture:SetScript("OnEvent",function(_,event)
        if event == "PLAYER_REGEN_DISABLED" then finish() else update() end
    end)
    panel:SetScript("OnHide",finish)
    update()
end
