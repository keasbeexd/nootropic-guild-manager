--[[
    Nootropic Guild Manager - Controller support (steps 1 and 3)
    WoW: Forever has Blizzard's gamepad interface (Blizzard_Gamepad,
    Blizzard_GamepadSmartNavigation, Blizzard_GamepadSharedUtility). When the
    game is in gamepad style (C_InputInterfaceStyle), a window joins it by
    telling GamepadMode.FrameControlsManager when it's shown and hidden (the
    game's own note: "by either being a part of ShowUIPanel or by manually
    calling FrameShown on their OnShow event"). Smart navigation then finds
    the window's buttons, check boxes, edit boxes and scroll lists by itself:
    the D-pad moves between them, A clicks, B closes, the triggers switch
    between open windows.

    Our windows don't open through ShowUIPanel, so each one registers here.
    FrameShown and FrameHidden are wrapped by Blizzard (SecureHelper) to be
    safe to call from addons outside combat; our windows never open in
    combat. Nothing happens with keyboard and mouse, or when the game has no
    gamepad interface. Design: docs/CONTROLLER.md.

    Step 3: smart navigation leaves the shoulders, X and Y alone, so while
    one of our windows is open in gamepad style they do our own things:
    shoulders = previous / next tab, X = the selected row's right-click menu,
    Y = the search box. Bound the way Blizzard's own gamepad code binds
    (priority override click bindings), on our own owner frame, never in
    combat: cleared when the last window closes and when combat starts.
    Blizzard's binding groups (GamepadMode.CreateBindingGroup) are shared
    state inside its secure code, so we don't touch them. They're bound
    only while the frame manager's focus is on one of our windows, so a
    Blizzard popup's own X and Y (and the game's shoulders) keep working.

    Right-click menus: in gamepad style ours are our own small window
    (UI/Widgets.lua, W.ShowMenu), never Blizzard's context menu. Blizzard's
    gamepad code takes in a menu an addon opens without a taint barrier
    (FrameControlsManager's MenuProxy.OnShow / OnClose: SuspendFrame,
    UnsuspendFrame), and that taint reached its binding stack, so a later
    StaticPopup made the game's action bar call a protected function from
    tainted code (3.5.4 bug report: SetPreferredGamepadInteractTarget).
]]
local _, ns = ...
local GP = {}
ns.Gamepad = GP

GP.frames = {}   -- frame -> { kind = "window" | "popup", opts = {...} }
GP.open = {}     -- our windows shown in gamepad style, newest last
GP.KEYS = {
    prev = "PADLSHOULDER",
    next = "PADRSHOULDER",
    menu = "PAD3",   -- X (Square)
    search = "PAD4", -- Y (Triangle)
}

local function Manager()
    local gm = rawget(_G, "GamepadMode")
    return type(gm) == "table" and gm.FrameControlsManager or nil
end

-- Is the game in gamepad style right now?
function GP:Active()
    local style = rawget(_G, "C_InputInterfaceStyle")
    local enum = Enum and Enum.InputDeviceInterfaceType
    if not (Manager() and style and style.GetCurrentStyle and enum and enum.Gamepad) then return false end
    local ok, current = pcall(style.GetCurrentStyle)
    return ok and current == enum.Gamepad
end

local function Busy()
    return InCombatLockdown and InCombatLockdown()
end

------------------------------------------------------------------------
-- Markers for smart navigation (wrapped by Blizzard, safe outside combat)
------------------------------------------------------------------------
local function Mark(fnName, frame)
    local fn = rawget(_G, fnName)
    if not (frame and type(fn) == "function") or Busy() then return false end
    return (pcall(fn, frame))
end

-- Leave a control (and its children) out: resize grips, drag handles.
function GP:Ignore(frame) return Mark("SmartNavigation_MarkFrameIgnored", frame) end

-- Let a plain frame that only shows a tooltip be selected (cards, rows).
function GP:Focusable(frame) return Mark("SmartNavigation_MarkFrameFocusable", frame) end

-- A row whose right-click menu X opens.
function GP:Menu(button)
    if button then button.ngmPadMenu = true end
end

-- The control smart navigation has selected, if any.
function GP:Current()
    local nav = rawget(_G, "SmartNavigation")
    if type(nav) ~= "table" or type(nav.GetCurrentButton) ~= "function" then return nil end
    local ok, button = pcall(nav.GetCurrentButton, nav)
    return ok and button or nil
end

local function Inside(child, frame)
    local f = child
    for _ = 1, 30 do
        if not f then return false end
        if f == frame then return true end
        f = f.GetParent and f:GetParent() or nil
    end
    return false
end

------------------------------------------------------------------------
-- Our buttons (step 3)
------------------------------------------------------------------------
-- The window the controller is on: the one Blizzard's frame manager has
-- focused (only read), when it's one of ours. With a Blizzard popup (a
-- StaticPopup's X and Y are its own buttons), another window or the game
-- itself in front, it's nil and our extra buttons go back to the game.
function GP:Top()
    local m = Manager()
    if not (m and m.isUIFocused) then return nil end
    local focused = m.focusedFrame
    for i = #self.open, 1, -1 do
        if self.open[i] == focused then return focused end
    end
    return nil
end

local function Opts(frame)
    local info = frame and GP.frames[frame]
    return info and info.opts or {}
end

-- Does this extra button do something in the window right now?
function GP:Can(frame, action)
    local o = Opts(frame)
    if action == "prev" or action == "next" then return o.tabs ~= nil end
    if action == "menu" then return o.menu == true end
    if action == "search" then
        if not o.search then return false end
        local ok, box = pcall(o.search)
        return ok and box ~= nil and box.IsVisible ~= nil and box:IsVisible() or false
    end
    return false
end

function GP:Press(action)
    local frame = self:Top()
    if not frame or Busy() then return false end
    local o = Opts(frame)
    if action == "prev" or action == "next" then
        if not o.tabs then return false end
        pcall(o.tabs, action == "prev" and -1 or 1)
        self:Legend(frame)
        return true
    elseif action == "menu" then
        local b = self:Current()
        if b and b.ngmPadMenu and Inside(b, frame) and b.Click then
            pcall(b.Click, b, "RightButton")
            return true
        end
    elseif action == "search" and self:Can(frame, "search") then
        local box = o.search()
        pcall(box.SetFocus, box)
        return true
    end
    return false
end

local function Owner()
    if GP.owner then return GP.owner end
    if not CreateFrame then return nil end
    GP.owner = CreateFrame("Frame", "NootropicGMPadOwner", UIParent)
    GP.clickers = {}
    for action in pairs(GP.KEYS) do
        local name = "NootropicGMPad_" .. action
        local b = CreateFrame("Button", name, GP.owner)
        b:SetScript("OnClick", function() GP:Press(action) end)
        GP.clickers[action] = name
    end
    GP.owner:RegisterEvent("PLAYER_REGEN_DISABLED")
    GP.owner:RegisterEvent("PLAYER_REGEN_ENABLED")
    GP.owner:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then GP:Unbind() else GP:Sync() end
    end)
    return GP.owner
end

-- Binds the extra buttons while one of our windows has the controller.
function GP:Bind()
    if self.bound or Busy() or not self:Active() or not self:Top() then return false end
    local owner = Owner()
    if not (owner and SetOverrideBindingClick) then return false end
    for action, key in pairs(self.KEYS) do
        pcall(SetOverrideBindingClick, owner, true, key, self.clickers[action], "LeftButton")
    end
    self.bound = true
    return true
end

-- PLAYER_REGEN_DISABLED comes just before the lockdown, so this works there.
function GP:Unbind()
    if not self.bound or not self.owner or Busy() then return false end
    if ClearOverrideBindings then pcall(ClearOverrideBindings, self.owner) end
    self.bound = false
    return true
end

-- Bound exactly while one of our windows has the controller.
function GP:Sync()
    if Busy() then return end
    if #self.open > 0 and self:Active() and self:Top() then self:Bind() else self:Unbind() end
end

-- While one of our windows is open in gamepad style, a light check (five
-- times a second) follows the frame manager's focus. Polling rather than
-- hooking: nothing of ours runs inside Blizzard's gamepad code.
local WATCH_EVERY = 0.2
function GP:Watch(on)
    local owner = Owner()
    if not owner then return end
    if not on then owner:SetScript("OnUpdate", nil) return end
    local wait = 0
    owner:SetScript("OnUpdate", function(_, elapsed)
        wait = wait - (elapsed or 0)
        if wait > 0 then return end
        wait = WATCH_EVERY
        GP:Sync()
    end)
end

------------------------------------------------------------------------
-- Button legend along the bottom (gamepad style only)
------------------------------------------------------------------------
local function Icon(key, fallback)
    local util = rawget(_G, "InputIconTextureSetUtility")
    if type(util) == "table" and type(util.GetNormalActiveInputIconButtonTexture) == "function" then
        local ok, tex = pcall(util.GetNormalActiveInputIconButtonTexture, key)
        if ok and type(tex) == "string" and tex ~= "" then return "|T" .. tex .. ":16:16|t" end
    end
    return fallback
end

function GP:LegendText(frame)
    local parts = {}
    if self:Can(frame, "prev") then
        parts[#parts + 1] = Icon(self.KEYS.prev, "LB") .. " " .. Icon(self.KEYS.next, "RB") .. " Tabs"
    end
    if self:Can(frame, "menu") then parts[#parts + 1] = Icon(self.KEYS.menu, "X") .. " Menu" end
    if self:Can(frame, "search") then parts[#parts + 1] = Icon(self.KEYS.search, "Y") .. " Search" end
    return table.concat(parts, "     ")
end

function GP:Legend(frame)
    local o = Opts(frame)
    if not o.legend then return end
    local text = (frame.ngmGamepad and self:Active()) and self:LegendText(frame) or ""
    if not frame.ngmLegend and text ~= "" and frame.CreateFontString then
        frame.ngmLegend = frame:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
        frame.ngmLegend:SetPoint("BOTTOM", 0, 8)
    end
    if frame.ngmLegend then
        frame.ngmLegend:SetText(text)
        frame.ngmLegend:SetShown(text ~= "")
    end
    if o.onLegend then pcall(o.onLegend, text ~= "") end
end

------------------------------------------------------------------------
-- Joining Blizzard's gamepad interface (step 1)
------------------------------------------------------------------------
local function Remove(list, frame)
    for i = #list, 1, -1 do
        if list[i] == frame then table.remove(list, i) end
    end
end

function GP:Shown(frame)
    if not self:Active() or Busy() then return false end
    local m = Manager()
    local info = self.frames[frame]
    local ok, res = pcall(m.FrameShown, m, frame, info ~= nil and info.kind == "popup")
    if ok and res then
        frame.ngmGamepad = true
        Remove(self.open, frame)
        self.open[#self.open + 1] = frame
        self:Sync()
        self:Watch(true)
        self:Legend(frame)
    end
    return ok and res == true
end

function GP:Hidden(frame)
    Remove(self.open, frame)
    if #self.open == 0 then
        self:Unbind()
        if self.owner then self:Watch(false) end
    end
    if not frame.ngmGamepad then return false end
    frame.ngmGamepad = nil
    self:Legend(frame)
    local m = Manager()
    if not m then return false end
    local ok = pcall(m.FrameHidden, m, frame)
    self:Sync() -- the focus moved on (maybe to another of ours)
    return ok
end

-- Registers one of our windows. kind: "window" (default) or "popup" (a
-- small window opened from another, focused at once). opts (optional):
--   tabs     = function(step): go to the previous (-1) / next (1) tab
--   search   = function() returning the search box Y jumps to (or nil)
--   menu     = true when rows open a right-click menu with X
--   legend   = true to show the extra buttons along the bottom edge
--   onLegend = function(shown) to make room for the legend
function GP:Register(frame, kind, opts)
    if not frame or self.frames[frame] then return end
    self.frames[frame] = { kind = kind or "window", opts = opts or {} }
    frame:HookScript("OnShow", function(f) GP:Shown(f) end)
    frame:HookScript("OnHide", function(f) GP:Hidden(f) end)
end

-- Adds options after registering (views built after the window).
function GP:Options(frame, opts)
    local info = frame and self.frames[frame]
    if not info then return end
    for k, v in pairs(opts) do info.opts[k] = v end
    if frame.ngmGamepad then self:Legend(frame) end
end
