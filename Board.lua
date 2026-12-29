-------------------------------------------------------------------------------
-- ShamyPower - The assignments window: a row per shaman, a column per
-- element, and the actions on all of them (report, refresh, clear)
--
-- The window is as tall as the group needs, and scales down when that is
-- more than the screen. This file has what it does; how it looks is in a
-- style, one file each (BoardModern, BoardClassic). A style has:
--   sizes: margin, nameWidth, cellWidth, cellHeight, cellGap, rowHeight,
--     groupHeight (a raid group's title), emptyHeight (no shamans), top,
--     titleHeight (the element titles), footer, checkHeight (what the check
--     adds to the footer), list = { size, width, offset, classic }
--   CreateWindow(name, width) -> frame with SetSubtitle(text) and .empty
--   CreateTitle(win, element, x)
--   CreateActions(win, { { key, text, run }, ... }), right to left -> win[key]
--   CreateCheck(win, label, get, set, tip) -> frame with Refresh(self)
--   CreateLock(win) -> the bar's lock button, with Refresh(self)
--   CreateRow(row, i) -> row.name, .note, .group, .mine; PaintRow(row, shaman)
--   CreateCell(cell); PaintCell(cell, spellID, known, shared)
--   optional: LightCell(cell, spellID), when its totem changes, and
--     EnterRow(row), when the window opens
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local UI = ns.UI

local REPORT_PAUSE = 5   -- s until the next report

local win, style
local rows = {}

-------------------------------------------------------------------------------
-- Cells
-------------------------------------------------------------------------------
local function CellTooltip(c)
    local guid, e = c.row.guid, c.element
    ns.SetTotemTooltip(c, guid, e, ns.Assigned(guid, e))
    if c.open then
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(L["Click"], L["Choose a totem"], 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L["Wheel"], L["Next totem"], 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L["Right click"], L["No totem"], 1, 0.82, 0, 1, 1, 1)
    end
    GameTooltip:Show()
end

local function PaintCell(c)
    local guid, e = c.row.guid, c.element
    local id = ns.Assigned(guid, e)
    local known = #ns.GetState(guid).known[e] > 0
    c.open = known and ns.CanAssign(guid)
    style.PaintCell(c, id, known, id ~= nil and #ns.OthersWith(guid, e, id) > 0)
    -- the same shaman's cell with another totem than before
    if style.LightCell and c.shownFor == guid and c.shownID ~= id then style.LightCell(c, id) end
    c.shownFor, c.shownID = guid, id
end

local function OpenList(c)
    local guid, e = c.row.guid, c.element
    local look = style.list
    ns.ToggleList({ owner = c, guid = guid, element = e, side = "DOWN",
        size = look.size, width = look.width, gap = 2, line = 12, offset = look.offset, classic = look.classic,
        may = function() return ns.CanAssign(guid) end,
        none = function() return true end,
        pick = function(spellID) ns.Assign(guid, e, spellID) end })
end

local function CreateCell(row, e)
    local c = CreateFrame("Button", nil, row, "BackdropTemplate")
    c.row, c.element = row, e
    c:SetSize(style.cellWidth, style.cellHeight)
    style.CreateCell(c)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c:SetScript("OnClick", function(_, button)
        if not c.open then return end
        if button == "RightButton" then
            ns.CloseList()
            ns.Assign(row.guid, e, nil)
            CellTooltip(c)
        else
            GameTooltip:Hide()
            OpenList(c)
        end
    end)
    c:EnableMouseWheel(true)
    c:SetScript("OnMouseWheel", function(_, delta)
        if not c.open then return end
        ns.CloseList()
        ns.Cycle(row.guid, e, -delta)
        CellTooltip(c)
    end)
    c:SetScript("OnEnter", function()
        c.over = true
        PaintCell(c)
        if ns.ListOwner() ~= c then CellTooltip(c) end
    end)
    c:SetScript("OnLeave", function()
        c.over = false
        PaintCell(c)
        GameTooltip:Hide()
    end)
    c:SetScript("OnHide", function() c.over = false end)
    return c
end

-------------------------------------------------------------------------------
-- Rows
-------------------------------------------------------------------------------
local function ColumnX(i)
    return style.margin + style.nameWidth + (i - 1) * (style.cellWidth + style.cellGap)
end

local function Width() return ColumnX(#ns.ELEMENTS) + style.cellWidth + style.margin end

local function CreateRow(i)
    local row = CreateFrame("Frame", nil, win)
    row:SetSize(Width(), style.rowHeight)
    style.CreateRow(row, i)
    for _, text in ipairs({ row.name, row.note }) do
        text:SetWidth(style.nameWidth - 10)
        text:SetWordWrap(false)
    end
    row.note:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row.group:SetPoint("BOTTOMLEFT", row, "TOPLEFT", style.margin, 3)
    row.cells = {}
    for n, e in ipairs(ns.ELEMENTS) do
        local c = CreateCell(row, e)
        c:SetPoint("LEFT", ColumnX(n), 0)
        row.cells[n] = c
    end
    rows[i] = row
    return row
end

local function FillRow(row, s)
    row.guid = s.guid
    local mine = s.guid == ns.myGUID
    local note = not s.known and L["no addon"]
        or ns.GetState(s.guid).free and L["anyone can assign"]
        or mine and L["you"] or ""
    row.name:SetText(s.name)
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", style.margin, note ~= "" and 7 or 0)
    row.note:SetText(note)
    row.mine:SetShown(mine)
    style.PaintRow(row, s)
    for _, c in ipairs(row.cells) do
        c:SetShown(s.known ~= nil)
        if s.known then PaintCell(c) end
    end
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function PlayEntrance()
    if not style.EnterRow then return end
    for _, row in ipairs(rows) do
        if row:IsShown() then style.EnterRow(row) end
    end
end

local function Rights()
    if not IsInGroup() then return L["Not in a group: you assign your own totems"] end
    if ns.InEncounter() then return L["Boss fight: assignments wait until it ends"] end
    if ns.IsLead(ns.myGUID) then return L["You assign the totems of the group"] end
    return L["Only the leader and assistants assign"]
end

-- The place is kept from the top center, so the window grows downwards
local function Place(scale)
    local at = ns.db.board
    win:SetScale(scale)
    win:ClearAllPoints()
    win:SetPoint("TOP", UIParent, "BOTTOMLEFT", at.x / scale, at.y / scale)
end

function ns.RefreshBoard()
    if not (win and win:IsShown()) then return end
    win:SetSubtitle(Rights())
    local list = ns.Shamans()
    local y, group = style.top + style.titleHeight, nil
    for i, s in ipairs(list) do
        local row = rows[i] or CreateRow(i)
        local first = IsInRaid() and s.subgroup ~= group
        group = s.subgroup
        if first then y = y + style.groupHeight end
        row.group:SetText(first and L["Group %d"]:format(group) or "")
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        FillRow(row, s)
        row:Show()
        y = y + style.rowHeight
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    win.empty:SetShown(#list == 0)
    if #list == 0 then y = y + style.emptyHeight end
    local height = y + 8 + style.footer + (win.free and style.checkHeight or 0)
    win:SetHeight(height)
    local scale = math.min(1, UIParent:GetHeight() * 0.95 / height)
    if scale ~= win.scale then
        win.scale = scale
        Place(scale)
    end

    if win.free then
        win.free.Refresh(win.free)
        win.lock.Refresh(win.lock)
    end
    local lead = ns.IsLead(ns.myGUID)
    UI.SetEnabled(win.clear, not ns.InEncounter() and (lead or not IsInGroup()))
    UI.SetEnabled(win.refresh, IsInGroup() and not ns.InEncounter())
    UI.SetEnabled(win.report, lead and not win.reported and not C_ChatInfo.InChatMessagingLockdown())
end

local function Report()
    if not ns.Report() then return end
    local mine = win
    mine.reported = true
    ns.RefreshBoard()
    C_Timer.After(REPORT_PAUSE, function()
        mine.reported = false
        ns.RefreshBoard()
    end)
end

local function CreateFooter()
    style.CreateActions(win, {
        { key = "report", text = L["Report"], run = Report },
        { key = "refresh", text = L["Refresh"], run = function()
            ns.AskAll()
            PlayEntrance()
        end },
        { key = "clear", text = L["Clear"], run = function()
            ns.CloseList()
            ns.ClearAll()
        end },
    })
    UI.Tip(win.report, L["Report"], L["Writes every shaman's totems in the group chat. For the leader and assistants."])
    UI.Tip(win.refresh, L["Refresh"], L["Asks every shaman for their totems again."])
    UI.Tip(win.clear, L["Clear"], L["Leaves every shaman with no totem assigned."])
    UI.Confirm(win.clear, L["Are you sure?"])
    if ns.isShaman then
        win.free = style.CreateCheck(win, L["Anyone can assign my totems"], ns.IsFree, ns.SetFree,
            L["Off: in a group, only the leader and assistants."])
        win.lock = style.CreateLock(win)
    end
end

local function SavePlace()
    local x, scale = win:GetCenter(), win:GetScale()
    ns.db.board = { x = x * scale, y = win:GetTop() * scale }
    Place(scale)
end

local function Build()
    wipe(rows)
    style = ns.boardStyles[ns.db.boardStyle] or ns.boardStyles.modern
    win = style.CreateWindow("ShamyPowerBoard", Width())
    for i, e in ipairs(ns.ELEMENTS) do style.CreateTitle(win, e, ColumnX(i)) end
    win.empty:SetText(L["No shamans in your group."])
    win.empty:SetPoint("TOP", 0, -style.top - style.titleHeight - 24)
    CreateFooter()
    win:HookScript("OnDragStop", SavePlace)
    win:HookScript("OnShow", function()
        ns.RefreshBoard()
        PlayEntrance()
    end)
    win:HookScript("OnHide", ns.CloseList)
    if not ns.db.board then
        ns.db.board = { x = UIParent:GetWidth() / 2, y = UIParent:GetHeight() * 0.78 }
    end
    ns.RefreshBoard()
    PlayEntrance()
    return win
end

function ns.ToggleBoard()
    if win then win:SetShown(not win:IsShown()) else Build() end
end

-- In another language or style
function ns.RebuildBoard()
    if win then UI.Rebuild(win, Build) end
end

ns.OnLogin(function() ns.On("ENCOUNTER_STATE_CHANGED", ns.RefreshBoard) end)
