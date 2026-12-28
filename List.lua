-------------------------------------------------------------------------------
-- ShamyPower - The list: every totem of an element a shaman knows, beside
-- the button it opens from. A click picks it; the first place can be none.
--
-- One list for the bar and the window, open for one button at a time. It
-- casts nothing, so it is a plain frame and works in combat too. It closes on
-- a pick, on a click outside and, opened by hovering, when the mouse leaves.
-------------------------------------------------------------------------------

local _, ns = ...
local UI = ns.UI
local T = UI.theme

local PAD = 4
local LEAVE_TIME = 0.25   -- the mouse can cross the gap to the list

-- How the list sits for each side: its anchor, the button's, the direction
-- to it, the way a line of icons goes and the way the next line goes
local SIDES = {
    UP    = { "BOTTOM", "TOP",    0,  1, line = {  0,  1 }, next = { 1, 0 }, start = "BOTTOMLEFT" },
    DOWN  = { "TOP",    "BOTTOM", 0, -1, line = {  0, -1 }, next = { 1, 0 }, start = "TOPLEFT" },
    RIGHT = { "LEFT",   "RIGHT",  1,  0, line = {  1,  0 }, next = { 0, -1 }, start = "TOPLEFT" },
    LEFT  = { "RIGHT",  "LEFT",  -1,  0, line = { -1,  0 }, next = { 0, -1 }, start = "TOPRIGHT" },
}

local list
local items = {}
local open   -- { owner, guid, element, side, size, gap, line, offset, hover, may, none, pick }

function ns.CloseList()
    if open then
        open = nil
        list:Hide()
    end
end

-- The button the list is open for
function ns.ListOwner() return open and open.owner end

local function Watch(self, elapsed)
    if not open.owner:IsVisible() then return ns.CloseList() end
    if not open.hover then return end
    if self:IsMouseOver() or open.owner:IsMouseOver() then
        self.away = 0
    else
        self.away = self.away + elapsed
        if self.away > LEAVE_TIME then ns.CloseList() end
    end
end

local function CreateItem(i)
    local b = CreateFrame("Button", nil, list)
    b.parts = ns.CreateIcon(b)
    b.none = UI.Text(b.parts.front, "", T.labelFont, T.muted)
    b.none:SetPoint("CENTER")
    local light = b:CreateTexture(nil, "HIGHLIGHT")
    light:SetAllPoints()
    light:SetColorTexture(1, 1, 1, 0.2)
    b.light = light
    b:SetScript("OnClick", function()
        local o = open
        GameTooltip:Hide()
        ns.CloseList()
        o.pick(b.spellID)
    end)
    b:SetScript("OnEnter", function()
        ns.SetTotemTooltip(b, open.guid, open.element, b.spellID)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    items[i] = b
    return b
end

local function CreateList()
    list = CreateFrame("Frame", "ShamyPowerList", UIParent, "BackdropTemplate")
    list:Hide()
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
    UI.Backdrop(list, T.window, T.windowBorder)
    list:SetScript("OnUpdate", Watch)
    ns.On("GLOBAL_MOUSE_DOWN", function()
        if open and not (list:IsMouseOver() or open.owner:IsMouseOver()) then ns.CloseList() end
    end)
end

-- Border: the assigned totem in the accent, one that another shaman of the
-- subgroup has in yellow
local function PaintItem(b, assigned)
    if b.spellID == assigned then
        b.parts.border:SetVertexColor(T.accent[1], T.accent[2], T.accent[3], 1)
    elseif b.spellID and #ns.OthersWith(open.guid, open.element, b.spellID) > 0 then
        b.parts.border:SetVertexColor(1, 0.8, 0.1, 1)
    else
        b.parts.border:SetVertexColor(unpack(T.border))
    end
end

-- Fills the open list again: what a shaman knows or has can change
function ns.RefreshList()
    if not open then return end
    if not open.may() then return ns.CloseList() end
    local known = ns.GetState(open.guid).known[open.element]
    local assigned = ns.Assigned(open.guid, open.element)
    local side, size, step = SIDES[open.side], open.size, open.size + open.gap
    local first = open.none() and 0 or 1
    local count = #known + 1 - first
    for i = 1, count do
        local b = items[i] or CreateItem(i)
        b.spellID = known[i - 1 + first]
        b:SetSize(size, size)
        ns.StyleIcon(b.parts, size)
        UI.SetShapeMask(b.light, UI.Rounded(ns.P.bar.corners))
        ns.SetIcon(b.parts, b.spellID)
        b.none:SetText(b.spellID and "" or "x")
        PaintItem(b, assigned)
        local along, across = (i - 1) % open.line, math.floor((i - 1) / open.line)
        local x = (side.line[1] * along + side.next[1] * across) * step
        local y = (side.line[2] * along + side.next[2] * across) * step
        b:ClearAllPoints()
        b:SetPoint(side.start, x + (side.start:find("LEFT") and PAD or -PAD),
            y + (side.start:find("TOP") and -PAD or PAD))
        b:Show()
    end
    for i = count + 1, #items do items[i]:Hide() end

    local long = math.min(count, open.line) * step - open.gap + 2 * PAD
    local wide = math.ceil(count / open.line) * step - open.gap + 2 * PAD
    if side.line[1] == 0 then list:SetSize(wide, long) else list:SetSize(long, wide) end
    list:ClearAllPoints()
    list:SetPoint(side[1], open.owner, side[2], side[3] * open.offset, side[4] * open.offset)
end

-- opts: owner, guid, element, side, size, gap, line (icons per line),
-- offset (from the owner), hover (closes when the mouse leaves), may()
-- (whether the player can pick), none() (whether no totem is a choice),
-- pick(spellID or nil)
function ns.OpenList(opts)
    if not opts.may() then return end
    if not list then CreateList() end
    open = opts
    list.away = 0
    ns.RefreshList()
    list:Show()
end

function ns.ToggleList(opts)
    if ns.ListOwner() == opts.owner then ns.CloseList() else ns.OpenList(opts) end
end
