-------------------------------------------------------------------------------
-- ShamyPower - The bar: the player's totems, one button per element
--
-- A button has the assigned totem until the player chooses another one there,
-- with the wheel or the list. That changes only the button: the assigned
-- totem then shows small in its corner. Left click or its key casts.
-- The state color compares what is placed with the assigned totem (with the
-- chosen one when nothing is assigned). It goes on the icon's border or, in
-- the classic style, on the whole button: icon, name and time left in a row.
-- The buttons are secure: what they cast, their size, place and keys change
-- out of combat only. What changes in combat is applied after it; until then
-- a small icon in the other corner shows the totem to come.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local UI = ns.UI

local ARROW = 14   -- thickness of the arrow that opens the list
local EDGE = 4     -- between a classic button's side and its icon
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

local function Classic() return ns.P.bar.style == "classic" end

-- A placed totem's name is followed by its rank
local function IsTotem(placed, spellID)
    local name = C_Spell.GetSpellName(spellID)
    return placed == name or placed:sub(1, #name + 1) == name .. " "
end

local function PaintState(b)
    local db, p = ns.P.bar, b.parts
    local placed = ns.PlacedTotem(b.element)
    local wanted = ns.Assigned(ns.myGUID, b.element) or b.spellID
    local color
    if not wanted then color = db.unassigned
    elseif not placed then color = db.missing
    elseif IsTotem(placed, wanted) then color = db.placed
    else color = db.other end
    p.border:SetVertexColor(ns.RGBA(color))
    b.fill:SetVertexColor(color.r, color.g, color.b, (color.a or 1) * db.classic.strength / 100)
    p.icon:SetDesaturated(db.greyMissing and color ~= db.placed)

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

-- The corners: the totem the button gets after combat, and the assigned one
-- while it has another
local function PaintCorners(b)
    local chosen, assigned = ns.Chosen(b.element), ns.Assigned(ns.myGUID, b.element)
    local waits = chosen ~= b.spellID
    b.next:SetShown(waits)
    b.next:SetTexture(waits and (chosen and C_Spell.GetSpellTexture(chosen)
        or "Interface\\RaidFrame\\ReadyCheck-NotReady") or nil)
    local differs = assigned ~= nil and assigned ~= chosen
    b.assigned:SetShown(differs)
    b.assigned:SetTexture(differs and C_Spell.GetSpellTexture(assigned) or nil)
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
    if assigned and assigned ~= chosen then
        GameTooltip:AddLine(L["Assigned: %s"]:format(C_Spell.GetSpellName(assigned)), 1, 0.8, 0.1)
    end
    GameTooltip:Show()
end

local function CreateButton(e)
    local b = CreateFrame("Button", "ShamyPowerButton" .. e, bar, "SecureActionButtonTemplate")
    b.element = e
    b.fill = b:CreateTexture(nil, "BACKGROUND")
    b.fill:SetPoint("TOPLEFT", 2, -2)
    b.fill:SetPoint("BOTTOMRIGHT", -2, 2)
    b.edge = CreateFrame("Frame", nil, b, "BackdropTemplate")
    b.edge:SetAllPoints()
    b.edge:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8 })
    b.edge:SetBackdropBorderColor(0.7, 0.7, 0.7, 1)
    b.face = CreateFrame("Frame", nil, b)
    b.parts = ns.CreateIcon(b.face)
    b.label = b.parts.front:CreateFontString(nil, "OVERLAY")
    b.label:SetJustifyH("LEFT")
    b.label:SetWordWrap(false)
    b.key = b.parts.front:CreateFontString(nil, "OVERLAY")
    b.next = b.parts.front:CreateTexture(nil, "OVERLAY")
    b.next:SetPoint("BOTTOMLEFT", 2, 2)
    b.next:Hide()
    b.assigned = b.parts.front:CreateTexture(nil, "OVERLAY")
    b.assigned:SetPoint("BOTTOMRIGHT", -2, 2)
    b.assigned:Hide()

    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetAttribute("type1", "spell")
    b:HookScript("OnClick", function(_, button, down)
        if button ~= "RightButton" or down then return end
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

local function ButtonSize()
    local db = ns.P.bar
    return Classic() and math.max(db.classic.width, db.size) or db.size, db.size
end

local function StyleName(b)
    local db = ns.P.bar
    local n = db.classic.name
    ns.StyleText(b.label, n)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", b.face, "RIGHT", 6, 0)
    b.label:SetPoint("RIGHT", b, "RIGHT", db.time.show and -(db.time.size * 2.5 + 6) or -6, 0)
    b.label:SetText(b.spellID and C_Spell.GetSpellName(b.spellID) or ns.ElementName(b.element))
    b.label:SetShown(Classic() and n.show)
end

local function StyleButton(b)
    local db, p = ns.P.bar, b.parts
    local classic = Classic()
    local side = classic and db.size - 2 * EDGE or db.size
    b:SetSize(ButtonSize())
    b.face:SetSize(side, side)
    b.face:ClearAllPoints()
    b.face:SetPoint("LEFT", classic and EDGE or 0, 0)
    ns.StyleIcon(p, side)
    if classic then p.border:Hide() end
    UI.SetBgTexture(b.fill, db.classic.texture)
    b.fill:SetShown(classic)
    b.edge:SetShown(classic)
    StyleName(b)
    p.cooldown:SetDrawSwipe(db.sweep)
    p.cooldown:SetReverse(db.sweepFills)

    -- the game writes the time left: it is secret in combat
    local t = db.time
    p.cooldown:SetHideCountdownNumbers(not t.show)
    p.cooldown:SetCountdownFont("ShamyPowerTimeFont")
    p.cooldown:SetCountdownAbbrevThreshold(t.clock and 3600 or 0)
    local text = p.cooldown:GetCountdownFontString()
    text:ClearAllPoints()
    if classic then text:SetPoint("RIGHT", b, "RIGHT", -6, 0)
    else text:SetPoint(t.point, b, t.point, t.x, t.y) end

    local k = db.key
    ns.StyleText(b.key, k)
    b.key:ClearAllPoints()
    b.key:SetPoint(k.point, k.x, k.y)
    b.key:SetText(k.show and db.keys[b.element] and ShortKey(db.keys[b.element]) or "")

    b.next:SetSize(side * 0.4, side * 0.4)
    b.assigned:SetSize(side * 0.4, side * 0.4)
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
    local w, h = ButtonSize()
    local gaps = (n - 1) * db.gap
    if db.vertical then return w, n * h + gaps end
    return n * w + gaps, h
end

function ns.UpdateBar()
    if not bar then return end
    if InCombatLockdown() then
        stale = true
        for _, b in pairs(buttons) do
            PaintCorners(b)
            PaintState(b)
        end
        return
    end
    stale = false
    local db = ns.P.bar
    bar:SetSize(ns.BarSize())
    bar:ClearAllPoints()
    bar:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y)
    RegisterStateDriver(bar, "visibility", Visibility())
    PaintAlpha()

    ns.StyleText(timeFont, db.time)
    local w, h = ButtonSize()
    local step = (db.vertical and h or w) + db.gap
    ClearOverrideBindings(bar)
    for _, b in pairs(buttons) do b:Hide() end
    for i, e in ipairs(ShownElements()) do
        local b = buttons[e]
        b.spellID = ns.Chosen(e)
        b:SetAttribute("spell", b.spellID)
        if db.keys[e] then SetOverrideBindingClick(bar, false, db.keys[e], b:GetName(), "LeftButton") end
        local offset = (i - 1) * step
        b:ClearAllPoints()
        if db.vertical then b:SetPoint("TOP", 0, -offset) else b:SetPoint("LEFT", offset, 0) end
        b:SetShown(b.spellID ~= nil or db.empty or ns.WindowShown())
        StyleButton(b)
        ns.SetIcon(b.parts, b.spellID)
        PaintCorners(b)
        PaintState(b)
    end
end

ns.OnLogin(function()
    if not ns.isShaman then return end
    inCombat = InCombatLockdown()
    timeFont = CreateFont("ShamyPowerTimeFont")
    bar = CreateFrame("Frame", "ShamyPowerBar", UIParent, "SecureHandlerStateTemplate")
    for _, e in ipairs(ns.ELEMENTS) do buttons[e] = CreateButton(e) end
    ns.UpdateBar()
    ns.On("PLAYER_TOTEM_UPDATE", PaintAll)
    ns.On("PLAYER_REGEN_DISABLED", function()
        inCombat = true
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
