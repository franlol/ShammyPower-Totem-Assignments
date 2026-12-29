-------------------------------------------------------------------------------
-- ShammyPower - The list: every totem of an element a shaman knows, under the
-- cell of the assignments window it opens from, with who else has each. A
-- click assigns it; the first place is none.
--
-- One list, open for one cell at a time. It closes on a pick and on a click
-- outside.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local UI = ns.UI
local T = UI.theme

local PAD = 4
local GAP = 2

local list
local items = {}
local open   -- { owner, guid, element, size, width, offset, classic }

function ns.CloseList()
    if open then
        open = nil
        list:Hide()
    end
end

-- The cell the list is open for
function ns.ListOwner() return open and open.owner end

local function Watch()
    if not open.owner:IsVisible() then ns.CloseList() end
end

local function CreateItem(i)
    local b = CreateFrame("Button", nil, list)
    local face = CreateFrame("Frame", nil, b)
    face:SetPoint("LEFT")
    b.face = face
    b.parts = ns.CreateIcon(face)
    b.name = UI.Text(b, "", T.labelFont)
    b.name:SetWordWrap(false)
    b.who = UI.Text(b, "", T.labelFont, { 1, 0.8, 0.1 })
    b.who:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -2)
    b.who:SetPoint("RIGHT", -4, 0)
    b.who:SetWordWrap(false)
    b.none = UI.Text(b.parts.front, "", T.labelFont, T.muted)
    b.none:SetPoint("CENTER")
    local light = b.parts.front:CreateTexture(nil, "OVERLAY")
    light:SetAllPoints(b)
    light:SetColorTexture(1, 1, 1, 0.2)
    light:Hide()
    b.light = light
    b:SetScript("OnClick", function()
        local o = open
        GameTooltip:Hide()
        ns.CloseList()
        ns.Assign(o.guid, o.element, b.spellID)
    end)
    b:SetScript("OnEnter", function()
        light:Show()
        ns.SetTotemTooltip(b, open.guid, open.element, b.spellID)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        light:Hide()
        GameTooltip:Hide()
    end)
    b:SetScript("OnHide", function() light:Hide() end)
    items[i] = b
    return b
end

local function CreateList()
    list = CreateFrame("Frame", "ShammyPowerTAList", UIParent, "BackdropTemplate")
    list:Hide()
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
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

local function PaintName(b)
    local who = b.spellID and table.concat(ns.OthersWith(open.guid, open.element, b.spellID), ", ") or ""
    b.name:SetText(b.spellID and C_Spell.GetSpellName(b.spellID) or L["No totem"])
    b.name:SetTextColor(unpack(b.spellID and T.text or T.muted))
    b.name:ClearAllPoints()
    b.name:SetPoint("LEFT", b.face, "RIGHT", 8, who ~= "" and 7 or 0)
    b.name:SetPoint("RIGHT", -4, who ~= "" and 7 or 0)
    b.who:SetText(who)
end

-- Fills the open list again: what a shaman knows or has can change
function ns.RefreshList()
    if not open then return end
    if not ns.CanAssign(open.guid) then return ns.CloseList() end
    local known = ns.GetState(open.guid).known[open.element]
    local assigned = ns.Assigned(open.guid, open.element)
    local size, width = open.size, open.width
    for i = 1, #known + 1 do
        local b = items[i] or CreateItem(i)
        b.spellID = known[i - 1]
        b:SetSize(width, size)
        b.face:SetSize(size, size)
        ns.StyleIcon(b.parts, size)
        ns.SetIcon(b.parts, b.spellID)
        b.none:SetText(b.spellID and "" or "x")
        PaintItem(b, assigned)
        PaintName(b)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", PAD, -PAD - (i - 1) * (size + GAP))
        b:Show()
    end
    for i = #known + 2, #items do items[i]:Hide() end
    list:SetSize(width + 2 * PAD, (#known + 1) * (size + GAP) - GAP + 2 * PAD)
    list:ClearAllPoints()
    list:SetPoint("TOP", open.owner, "BOTTOM", 0, -open.offset)
end

-- opts: owner, guid, element, size (of an icon), width, offset (from the
-- owner), classic (the frame in the classic style)
function ns.OpenList(opts)
    if not ns.CanAssign(opts.guid) then return end
    if not list then CreateList() end
    open = opts
    if opts.classic then ns.ClassicBackdrop(list, 0.9) else UI.Backdrop(list, T.window, T.windowBorder) end
    ns.RefreshList()
    list:Show()
end

function ns.ToggleList(opts)
    if ns.ListOwner() == opts.owner then ns.CloseList() else ns.OpenList(opts) end
end
