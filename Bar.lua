-------------------------------------------------------------------------------
-- ShamyPower - The bar: the player's totems, one button per element
--
-- A button has the assigned totem until the player chooses another one there,
-- with the wheel or the list. That changes only the button. Left click casts,
-- on the release so that a press can become a drag. Its key casts too, through
-- a button of its own that follows the game's option to cast on the press.
-- The icon is the button's totem or, by a setting, the one on the ground. With
-- another on the ground, the one of the two that isn't the icon shows small in
-- the corner; else, the assigned one when the player has chosen another.
-- The border compares what is placed with the assigned totem (with the
-- chosen one when nothing is assigned).
-- The buttons are secure: what they cast, their size, place and keys change
-- out of combat only. What changes in combat is applied after it; until then
-- a small icon in the other corner shows the totem to come.
-- Unlocked, the bar is dragged by its buttons: see "Moving".
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local UI = ns.UI

local ARROW = 14   -- thickness of the arrow that opens the list
local SAMPLE_DURATION, SAMPLE_PASSED = 300, 75

local bar, timeFont
local buttons = {}   -- [element] = button
local stale = false
local inCombat = false

-------------------------------------------------------------------------------
-- What is placed
-------------------------------------------------------------------------------
-- The name of the player's totem in a slot ("Searing Totem VI"), or nil.
-- The totem functions hide the name in combat; the tooltip doesn't.
function ns.PlacedTotem(e)
    local data = C_TooltipInfo.GetTotem(e)
    local text = data and data.lines[1] and data.lines[1].leftText
    if text == nil or issecretvalue(text) or text == "" then return nil end
    return text
end

-- A placed totem's name is followed by its rank
local function IsTotem(placed, spellID)
    local name = C_Spell.GetSpellName(spellID)
    return placed == name or placed:sub(1, #name + 1) == name .. " "
end

-- The placed totem as one the player knows
local function KnownTotem(e, placed)
    for _, id in ipairs(ns.GetState(ns.myGUID).known[e]) do
        if IsTotem(placed, id) then return id end
    end
end

-- The corners: the totem the button gets after combat, and the one the icon
-- doesn't show
local function PaintCorners(b)
    local chosen, assigned = ns.Chosen(b.element), ns.Assigned(ns.myGUID, b.element)
    local waits = chosen ~= b.spellID
    b.next:SetShown(waits)
    b.next:SetTexture(waits and (chosen and C_Spell.GetSpellTexture(chosen)
        or "Interface\\RaidFrame\\ReadyCheck-NotReady") or nil)
    local other
    if b.placedID and b.placedID ~= b.spellID then
        other = b.shownID == b.placedID and b.spellID or b.placedID
    elseif assigned ~= chosen then other = assigned end
    if not ns.P.bar.corner then other = nil end
    b.other:SetShown(other ~= nil)
    b.other:SetTexture(other and C_Spell.GetSpellTexture(other) or nil)
end

local function PaintState(b)
    local db, p = ns.P.bar, b.parts
    local placed = ns.PlacedTotem(b.element)
    b.placedID = placed and KnownTotem(b.element, placed)
    b.shownID = db.shows == "placed" and b.placedID or b.spellID or b.placedID
    ns.SetIcon(p, b.shownID)
    PaintCorners(b)
    local wanted = ns.Assigned(ns.myGUID, b.element) or b.spellID
    local color
    if not wanted then color = db.unassigned
    elseif not placed then color = db.missing
    elseif IsTotem(placed, wanted) then color = db.placed
    else color = db.other end
    p.border:SetVertexColor(ns.RGBA(color))
    p.icon:SetDesaturated(not placed and db.greyMissing or color == db.other and db.greyOther)

    local duration = placed and GetTotemDuration(b.element)
    if duration then
        p.cooldown:SetCooldownFromDurationObject(duration)
    elseif ns.StylingBar() and not inCombat and b.spellID then
        p.cooldown:SetCooldown(GetTime() - SAMPLE_PASSED, SAMPLE_DURATION)   -- something to style
    else
        p.cooldown:Clear()
    end
end

local function PaintAll()
    for _, b in pairs(buttons) do PaintState(b) end
end

local function PaintAlpha()
    bar:SetAlpha((inCombat and ns.P.bar.alphaIn or ns.P.bar.alphaOut) / 100)
end

-------------------------------------------------------------------------------
-- The list, and the arrow that opens it
-------------------------------------------------------------------------------
local function Side()
    return ns.P.bar.vertical and ns.P.list.sideV or ns.P.list.sideH
end

local function ListFor(b)
    local db = ns.P.list
    return { owner = b, guid = ns.myGUID, element = b.element, side = Side(),
        size = db.size, gap = db.gap, line = db.line, hover = db.open == "hover",
        offset = db.open == "arrow" and ARROW or 0,
        may = function() return true end,
        none = function() return not ns.Assigned(ns.myGUID, b.element) end,
        pick = function(spellID) ns.Choose(b.element, spellID) end }
end

local function MayOpen() return ns.P.list.combat or not inCombat end

local arrows = {}   -- [side] = button
local arrow         -- the one that shows

local ARROW_PLACE = {
    UP = { "BOTTOM", "TOP" }, DOWN = { "TOP", "BOTTOM" },
    LEFT = { "RIGHT", "LEFT" }, RIGHT = { "LEFT", "RIGHT" },
}

local function CreateArrow(side)
    local a = UI.IconButton(UIParent, side:lower(), ARROW, function(self) ns.ToggleList(ListFor(self.owner)) end)
    a:SetFrameStrata("HIGH")
    a:SetClampedToScreen(true)
    a:SetScript("OnUpdate", function(self)
        if self:IsMouseOver() or self.owner:IsMouseOver() or ns.ListOwner() == self.owner then return end
        self:Hide()
    end)
    arrows[side] = a
    return a
end

local function ShowArrow(b)
    local side = Side()
    if arrow then arrow:Hide() end
    arrow = arrows[side] or CreateArrow(side)
    arrow.owner = b
    if ns.P.bar.vertical then arrow:SetSize(ARROW, b:GetHeight()) else arrow:SetSize(b:GetWidth(), ARROW) end
    arrow:ClearAllPoints()
    arrow:SetPoint(ARROW_PLACE[side][1], b, ARROW_PLACE[side][2])
    arrow:Show()
end

-------------------------------------------------------------------------------
-- Buttons
-------------------------------------------------------------------------------
local function ShowTooltip(b)
    if not ns.P.bar.tooltip then return end
    local chosen, assigned = ns.Chosen(b.element), ns.Assigned(ns.myGUID, b.element)
    ns.SetTotemTooltip(b, ns.myGUID, b.element, chosen)
    if b.placedID and b.placedID ~= b.spellID then
        GameTooltip:AddLine(L["On the ground: %s"]:format(C_Spell.GetSpellName(b.placedID)), 1, 0.8, 0.1)
    end
    if assigned and assigned ~= chosen then
        GameTooltip:AddLine(L["Assigned: %s"]:format(C_Spell.GetSpellName(assigned)), 1, 0.8, 0.1)
    end
    GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- Moving
--
-- Out of combat the game moves the bar with the mouse, from the press. Its
-- drag events don't tell a drag then: the button never leaves the mouse. How
-- far the bar went does: under DRAG_START it was a click, and the bar goes
-- back to its place; over it, the button's click casts nothing.
-- In combat only the game's secure code can move it, and only on a click or
-- a release: a see-through copy follows the mouse and the bar goes there when
-- the button is let go, outside the bar's button it was pressed on (inside,
-- it is a click).
-------------------------------------------------------------------------------
-- Run by the game on a bar's button. grip: where in the bar it was pressed
local PRESS = [[
    local bar = self:GetParent()
    gripX, gripY = nil, nil
    if button ~= "LeftButton" or not bar:GetAttribute("unlocked") then return end
    local x, y = bar:GetMousePosition()
    if not x then return end
    gripX, gripY = x * bar:GetWidth(), y * bar:GetHeight()
    bar:CallMethod("OnPress", self:GetName())
]]
local RELEASE = [[
    if button ~= "LeftButton" or not gripX then return end
    local bar = self:GetParent()
    if not (bar:GetAttribute("live") or self:IsUnderMouse()) then
        bar:ClearAllPoints()
        bar:SetPoint("BOTTOMLEFT", "$cursor", -gripX, -gripY)
        bar:CallMethod("OnLand")
    end
    gripX, gripY = nil, nil
]]

local DRAG_START = 4   -- px

local hold    -- runs while the mouse button is down: { pressed (button), gripX, gripY }
local ghost   -- the copy: { icons = { [element] = icon } }

local function HideHelp()
    GameTooltip:Hide()
    ns.CloseList()
    if arrow then arrow:Hide() end
end

local function PlaceBar()
    bar:ClearAllPoints()
    bar:SetPoint("CENTER", UIParent, "CENTER", ns.P.bar.x, ns.P.bar.y)
end

local function SavePlace()
    local x, y = bar:GetCenter()
    local cx, cy = UIParent:GetCenter()
    ns.P.bar.x, ns.P.bar.y = math.floor(x - cx + 0.5), math.floor(y - cy + 0.5)
    if InCombatLockdown() then stale = true else PlaceBar() end
    if ns.WindowShown() then UI.RefreshAll() end
end

local function StartMove()
    bar.moving, bar.dragged = true, false
    bar.fromX, bar.fromY = bar:GetLeft(), bar:GetBottom()
    bar:SetAttribute("live", true)
    bar:StartMoving()
end

local function CheckDrag()
    if bar.dragged or math.max(math.abs(bar:GetLeft() - bar.fromX), math.abs(bar:GetBottom() - bar.fromY)) < DRAG_START then
        return
    end
    bar.dragged = true
    HideHelp()
end

-- Always out of combat: its start ends the move
local function StopMove()
    if not bar.moving then return end
    CheckDrag()
    bar.moving = false
    bar:StopMovingOrSizing()
    bar:SetAttribute("live", nil)
    if bar.dragged then SavePlace() else PlaceBar() end
end

local function CreateGhost()
    ghost = CreateFrame("Frame", nil, UIParent)
    ghost:Hide()
    ghost:SetFrameStrata("HIGH")
    ghost:SetAlpha(0.6)
    ghost.icons = {}
    for _, e in ipairs(ns.ELEMENTS) do ghost.icons[e] = ns.CreateIcon(CreateFrame("Frame", nil, ghost)) end
end

local function ShowGhost()
    if not ghost then CreateGhost() end
    HideHelp()
    ghost:SetSize(bar:GetSize())
    for e, p in pairs(ghost.icons) do
        local b = buttons[e]
        p.frame:SetShown(b:IsShown())
        if b:IsShown() then
            local size = b:GetWidth()
            p.frame:SetSize(size, size)
            p.frame:ClearAllPoints()
            p.frame:SetPoint("BOTTOMLEFT", b:GetLeft() - bar:GetLeft(), b:GetBottom() - bar:GetBottom())
            ns.StyleIcon(p, size)
            ns.SetIcon(p, b.shownID)
        end
    end
    ghost:Show()
end

local function Cursor()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    return x / scale, y / scale
end

local function Follow()
    if not IsMouseButtonDown("LeftButton") then return hold:Hide() end
    if bar.moving then return CheckDrag() end
    if hold.pressed:IsMouseOver() then
        if ghost then ghost:Hide() end
        return
    end
    if not (ghost and ghost:IsShown()) then ShowGhost() end
    local x, y = Cursor()
    ghost:ClearAllPoints()
    ghost:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x - hold.gripX, y - hold.gripY)
end

local function OnPress(_, name)
    local x, y = Cursor()
    hold.pressed = _G[name]
    hold.gripX, hold.gripY = x - bar:GetLeft(), y - bar:GetBottom()
    hold:Show()
    if not InCombatLockdown() then StartMove() end
end

local function CreateHold()
    hold = CreateFrame("Frame", nil, UIParent)
    hold:Hide()
    hold:SetScript("OnUpdate", Follow)
    hold:SetScript("OnHide", function() if ghost then ghost:Hide() end end)
end

function ns.ToggleLock()
    ns.P.bar.locked = not ns.P.bar.locked
    ns.UpdateBar()
    if ns.WindowShown() then UI.RefreshAll() end
    ns.RefreshBoard()
end

-------------------------------------------------------------------------------
-- A button
-------------------------------------------------------------------------------
local function CreateButton(e)
    local b = CreateFrame("Button", "ShamyPowerButton" .. e, bar,
        "SecureActionButtonTemplate, SecureHandlerMouseUpDownTemplate")
    b.element = e
    b:SetAttribute("_onmousedown", PRESS)
    b:SetAttribute("_onmouseup", RELEASE)
    b:HookScript("OnMouseUp", StopMove)
    b:HookScript("OnHide", StopMove)
    b.parts = ns.CreateIcon(b)
    b.key = b.parts.front:CreateFontString(nil, "OVERLAY")
    local shine = b.parts.front:CreateTexture(nil, "OVERLAY")
    shine:SetAllPoints()
    shine:SetBlendMode("ADD")
    shine:SetColorTexture(unpack(ns.ELEMENT_LOOK[e].color))
    shine:SetAlpha(0)
    b.shine = shine
    b.flash = shine:CreateAnimationGroup()
    for i = 1, 2 do
        local a = b.flash:CreateAnimation("Alpha")
        a:SetOrder(i)
        a:SetFromAlpha(0.8)
        a:SetToAlpha(0)
        a:SetDuration(0.5)
    end
    b.next = b.parts.front:CreateTexture(nil, "OVERLAY")
    b.next:SetPoint("BOTTOMLEFT", 2, 2)
    b.next:Hide()
    b.other = b.parts.front:CreateTexture(nil, "OVERLAY")
    b.other:SetPoint("BOTTOMRIGHT", -2, 2)
    b.other:Hide()

    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "spell")
    -- the click that ends a drag casts nothing
    b:SetScript("PreClick", function()
        if bar.dragged and not (ns.P.bar.locked or InCombatLockdown()) then b:SetAttribute("type1", nil) end
    end)
    b:SetScript("PostClick", function()
        bar.dragged = false
        if not InCombatLockdown() then b:SetAttribute("type1", "spell") end
    end)
    b.caster = CreateFrame("Button", "ShamyPowerKey" .. e, bar, "SecureActionButtonTemplate")
    b.caster:RegisterForClicks("AnyDown", "AnyUp")
    b.caster:SetAttribute("type", "spell")
    b:HookScript("OnClick", function(_, button)
        if button ~= "RightButton" then return end
        if ns.P.list.open ~= "right" then ns.ToggleBoard()
        elseif MayOpen() then ns.ToggleList(ListFor(b)) end
    end)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(_, delta)
        ns.CycleChoice(e, -delta)
        ShowTooltip(b)
    end)
    b:SetScript("OnEnter", function()
        ShowTooltip(b)
        if not MayOpen() or ns.ListOwner() == b then return end
        if ns.P.list.open == "hover" then ns.OpenList(ListFor(b))
        elseif ns.P.list.open == "arrow" then ShowArrow(b) end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- Short form of a key: SHIFT-1 -> S1, BUTTON4 -> M4, NUMPAD3 -> N3
local SHORT = {
    { "ALT%-", "A" }, { "CTRL%-", "C" }, { "SHIFT%-", "S" }, { "META%-", "M" },
    { "MOUSEWHEELUP", "WU" }, { "MOUSEWHEELDOWN", "WD" }, { "BUTTON", "M" }, { "NUMPAD", "N" },
    { "PAGEUP", "PU" }, { "PAGEDOWN", "PD" }, { "SPACE", "Sp" }, { "INSERT", "Ins" },
    { "DELETE", "Del" }, { "HOME", "Hm" }, { "END", "End" },
}
local function ShortKey(key)
    for _, r in ipairs(SHORT) do key = key:gsub(r[1], r[2]) end
    return key
end

local function StyleButton(b)
    local db, p = ns.P.bar, b.parts
    b:SetSize(db.size, db.size)
    ns.StyleIcon(p, db.size)
    UI.SetShapeMask(b.shine, UI.Rounded(db.corners))
    p.cooldown:SetDrawSwipe(db.sweep)
    p.cooldown:SetReverse(db.sweepFills)

    -- the game writes the time left: it is secret in combat
    local t = db.time
    p.cooldown:SetHideCountdownNumbers(not t.show)
    p.cooldown:SetCountdownFont("ShamyPowerTimeFont")
    p.cooldown:SetCountdownAbbrevThreshold(t.clock and 3600 or 0)
    local text = p.cooldown:GetCountdownFontString()
    text:ClearAllPoints()
    text:SetPoint(t.point, b, t.point, t.x, t.y)

    local k = db.key
    ns.StyleText(b.key, k)
    b.key:ClearAllPoints()
    b.key:SetPoint(k.point, k.x, k.y)
    b.key:SetText(k.show and db.keys[b.element] and ShortKey(db.keys[b.element]) or "")

    b.next:SetSize(db.size * 0.4, db.size * 0.4)
    b.other:SetSize(db.size * 0.4, db.size * 0.4)
end

-- Lights up an element's button
function ns.FlashButton(e)
    buttons[e].flash:Stop()
    buttons[e].flash:Play()
end

-------------------------------------------------------------------------------
-- The bar
-------------------------------------------------------------------------------
-- Macro conditions, so the game shows and hides the bar in combat too. It
-- always shows while the window is open.
local function Visibility()
    local db = ns.P.bar
    if ns.WindowShown() then return "show" end
    local rule = ""
    if db.hideVehicle then rule = rule .. "[vehicleui][overridebar][possessbar] hide; " end
    if db.hideMounted then rule = rule .. "[mounted] hide; " end
    if db.combat == "in" then rule = rule .. "[nocombat] hide; "
    elseif db.combat == "out" then rule = rule .. "[combat] hide; " end
    local function Show(on) return on and "show" or "hide" end
    return ("%s[group:raid] %s; [group] %s; %s"):format(rule,
        Show(db.showIn.raid), Show(db.showIn.party), Show(db.showIn.alone))
end

local function ShownElements()
    local out = {}
    for _, e in ipairs(ns.P.bar.order) do
        if ns.P.bar.elements[e] then out[#out + 1] = e end
    end
    return out
end

function ns.BarSize()
    local db = ns.P.bar
    local n = math.max(1, #ShownElements())
    local long = n * db.size + (n - 1) * db.gap
    if db.vertical then return db.size, long end
    return long, db.size
end

function ns.UpdateBar()
    if not bar then return end
    if InCombatLockdown() then
        stale = true
        for _, b in pairs(buttons) do
            PaintState(b)
        end
        return
    end
    stale = false
    local db = ns.P.bar
    bar:SetSize(ns.BarSize())
    if not bar.moving then PlaceBar() end
    bar:SetAttribute("unlocked", not db.locked)
    RegisterStateDriver(bar, "visibility", Visibility())
    PaintAlpha()

    ns.StyleText(timeFont, db.time)
    ClearOverrideBindings(bar)
    for e, b in pairs(buttons) do
        if not db.elements[e] then b:Hide() end
    end
    for i, e in ipairs(ShownElements()) do
        local b = buttons[e]
        b.spellID = ns.Chosen(e)
        b:SetAttribute("spell", b.spellID)
        b.caster:SetAttribute("spell", b.spellID)
        if db.keys[e] then SetOverrideBindingClick(bar, false, db.keys[e], b.caster:GetName(), "LeftButton") end
        local offset = (i - 1) * (db.size + db.gap)
        b:ClearAllPoints()
        if db.vertical then b:SetPoint("TOP", 0, -offset) else b:SetPoint("LEFT", offset, 0) end
        b:SetShown(b.spellID ~= nil or db.empty or ns.WindowShown())
        StyleButton(b)
        PaintState(b)
    end
end

ns.OnLogin(function()
    if not ns.isShaman then return end
    inCombat = InCombatLockdown()
    timeFont = CreateFont("ShamyPowerTimeFont")
    bar = CreateFrame("Frame", "ShamyPowerBar", UIParent, "SecureHandlerStateTemplate")
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    bar.OnPress, bar.OnLand = OnPress, SavePlace
    CreateHold()
    for _, e in ipairs(ns.ELEMENTS) do buttons[e] = CreateButton(e) end
    ns.UpdateBar()
    ns.On("PLAYER_TOTEM_UPDATE", PaintAll)
    ns.On("PLAYER_REGEN_DISABLED", function()
        inCombat = true
        StopMove()
        if not MayOpen() and ns.ListOwner() then ns.CloseList() end
        PaintAlpha()
        PaintAll()
    end)
    ns.On("PLAYER_REGEN_ENABLED", function()
        inCombat = false
        PaintAlpha()
        PaintAll()
        if stale then ns.UpdateBar() end
    end)
end)
