-------------------------------------------------------------------------------
-- ShammyPower - The assignments window's classic style: a dark panel with the
-- game's own border and buttons, and a compact table of icons. No animations.
-- What a style has: see Board.lua.
--
-- A name is white when you can assign that shaman's totems; when you can't,
-- green for the leader and assistants and red for the rest.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local UI = ns.UI

local MARGIN, NAME_W = 16, 160
local CELL, CELL_GAP = 40, 20
local TOP, TITLE_H = 46, 46
local BUTTON_W, BUTTON_H, BUTTON_GAP = 94, 22, 8
local FOOTER = 44
local CROP = 0.08

local style = {
    margin = MARGIN, nameWidth = NAME_W,
    cellWidth = CELL, cellHeight = CELL, cellGap = CELL_GAP,
    rowHeight = 46, groupHeight = 18, emptyHeight = 50,
    top = TOP, titleHeight = TITLE_H, footer = FOOTER, checkHeight = 26,
    list = { size = 28, width = 170, offset = 2, classic = true },
}
ns.boardStyles.classic = style

-------------------------------------------------------------------------------
-- Cells
-------------------------------------------------------------------------------
function style.CreateCell(c)
    ns.ClassicBackdrop(c, 0.5)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetPoint("TOPLEFT", 4, -4)
    c.icon:SetPoint("BOTTOMRIGHT", -4, 4)
    c.icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
    c.light = c:CreateTexture(nil, "OVERLAY")
    c.light:SetAllPoints(c.icon)
    c.light:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    c.light:SetBlendMode("ADD")
end

function style.PaintCell(c, id, known, shared)
    c.icon:SetTexture(id and C_Spell.GetSpellTexture(id) or nil)
    c.light:SetShown(c.over and c.open or false)
    if shared then c:SetBackdropBorderColor(unpack(ns.SHARED_COLOR))
    else ns.ClassicBorderColor(c, known and 1 or 0.35) end
end

-------------------------------------------------------------------------------
-- Rows
-------------------------------------------------------------------------------
function style.CreateRow(row)
    row.mine = row:CreateTexture(nil, "BACKGROUND")
    row.mine:SetPoint("TOPLEFT", 5, 0)
    row.mine:SetPoint("BOTTOMRIGHT", -5, 0)
    row.mine:SetColorTexture(1, 1, 1, 0.07)
    row.name = UI.Text(row, "", "GameFontHighlight")
    row.note = UI.Text(row, "", "GameFontDisableSmall")
    row.group = UI.Text(row, "", "GameFontNormalSmall")
end

function style.PaintRow(row, s)
    if not s.known then row.name:SetTextColor(0.5, 0.5, 0.5)
    elseif ns.CanAssign(s.guid) then row.name:SetTextColor(1, 1, 1)
    elseif ns.IsLead(s.guid) then row.name:SetTextColor(0, 1, 0)
    else row.name:SetTextColor(1, 0.1, 0.1) end
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function CreateButton(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(BUTTON_W, BUTTON_H)
    b:SetNormalFontObject("GameFontNormalSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    b:SetText(text)
    b.text = b:GetFontString()
    b:SetScript("OnClick", onClick)
    return b
end

function style.CreateWindow(name, width)
    local win = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    win:SetSize(width, 300)
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    ns.ClassicBackdrop(win, 0.85, 16)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    table.insert(UISpecialFrames, name)

    local title = UI.Text(win, "ShammyPower", "GameFontNormal")
    title:SetPoint("TOP", 0, -10)
    local subtitle = UI.Text(win, "", "GameFontDisableSmall")
    subtitle:SetPoint("TOP", title, "BOTTOM", 0, -3)
    function win:SetSubtitle(text) subtitle:SetText(text) end

    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    close:SetScript("OnClick", function() win:Hide() end)
    CreateButton(win, L["Settings"], ns.ToggleSettings):SetPoint("BOTTOMLEFT", MARGIN, 12)
    win.empty = UI.Text(win, "", "GameFontDisable")
    return win
end

function style.CreateTitle(win, e, x)
    local name = UI.Text(win, ns.ElementName(e), "GameFontNormalSmall")
    name:SetPoint("TOP", win, "TOPLEFT", x + CELL / 2, -TOP)
    local icon = win:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("TOP", name, "BOTTOM", 0, -3)
    icon:SetTexture(ns.ELEMENT_LOOK[e].icon)
    icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
end

function style.CreateActions(win, actions)
    local x = -MARGIN
    for _, a in ipairs(actions) do
        local b = CreateButton(win, a.text, a.run)
        b:SetPoint("BOTTOMRIGHT", x, 12)
        x = x - BUTTON_W - BUTTON_GAP
        win[a.key] = b
    end
end

-- On the check's row, at its other end
function style.CreateLock(win)
    local b = CreateButton(win, ns.LockText(), ns.ToggleLock)
    b:SetPoint("BOTTOMRIGHT", -MARGIN, FOOTER - 3)
    ns.AddLockTip(b)
    function b:Refresh() self:SetText(ns.LockText()) end
    return b
end

function style.CreateCheck(win, label, get, set, tip)
    local check = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check:SetPoint("BOTTOMLEFT", MARGIN - 4, FOOTER - 4)
    check.Text:SetText(label)
    check:SetScript("OnClick", function(self) set(self:GetChecked()) end)
    function check:Refresh() self:SetChecked(get()) end
    UI.Tip(check, label, tip)
    return check
end
