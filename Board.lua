-------------------------------------------------------------------------------
-- ShamyPower - The assignments window: a row per shaman, a column per
-- element, and the actions on all of them (report, refresh, clear)
--
-- A cell shows its totem's icon and name in the color of the element. One
-- that changes lights up, whoever changed it. The window is as tall as the
-- group needs, and scales down when that is more than the screen.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local UI = ns.UI
local T = UI.theme

local MARGIN, NAME_W = 16, 140
local CELL_W, CELL_H, FACE, CELL_GAP = 142, 40, 32, 8
local ROW_H, GROUP_H = 48, 20
local TOP, HEAD_H, FOOTER_H = 41, 54, 48     -- title bar, element titles, actions
local EMPTY_H = 70
local WIDTH = 2 * MARGIN + NAME_W + 4 * CELL_W + 3 * CELL_GAP
local ROUND = 20                             -- % of the icons' corners
local REPORT_PAUSE = 5                       -- s until the next report

local LOOK = {
    [EARTH_TOTEM_SLOT] = { color = { 0.62, 0.82, 0.32 }, icon = "Interface\\Icons\\INV_Elemental_Primal_Earth" },
    [FIRE_TOTEM_SLOT] = { color = { 1, 0.45, 0.2 }, icon = "Interface\\Icons\\INV_Elemental_Primal_Fire" },
    [WATER_TOTEM_SLOT] = { color = { 0.25, 0.65, 1 }, icon = "Interface\\Icons\\INV_Elemental_Primal_Water" },
    [AIR_TOTEM_SLOT] = { color = { 0.74, 0.64, 1 }, icon = "Interface\\Icons\\INV_Elemental_Primal_Air" },
}
local SHARED = { 1, 0.8, 0.1 }               -- a totem two shamans of a group have

local win
local rows = {}

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------
local function Fade(tex, orientation, c, from, to)
    tex:SetColorTexture(1, 1, 1, 1)
    tex:SetGradient(orientation, CreateColor(c[1], c[2], c[3], from), CreateColor(c[1], c[2], c[3], to))
end

-- An icon with round corners, a ring and a soft light behind it
local function CreateFace(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    local shape = UI.Rounded(ROUND)
    f.light = f:CreateTexture(nil, "BACKGROUND")
    f.light:SetTexture(UI.GetShape(shape).glow)
    f.light:SetPoint("CENTER")
    f.light:SetSize(size * 1.5, size * 1.5)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    UI.SetShapeMask(f.icon, shape)
    f.ring = f:CreateTexture(nil, "OVERLAY")
    f.ring:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.ring:SetPoint("CENTER")
    f.ring:SetSize(size, size)
    UI.SetShapeRing(f.ring, shape, 1)
    return f
end

local function AddAlpha(group, order, from, to, duration)
    local a = group:CreateAnimation("Alpha")
    a:SetOrder(order)
    a:SetFromAlpha(from)
    a:SetToAlpha(to)
    a:SetDuration(duration)
    return a
end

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
    local color = LOOK[e].color
    local id = ns.Assigned(guid, e)
    c.open = ns.CanAssign(guid) and #ns.GetState(guid).known[e] > 0
    local hover = c.over and c.open

    local r, g, b = unpack(color)
    local edge = hover and 1 or id and 0.45 or 0.22
    c:SetBackdropBorderColor(r * edge, g * edge, b * edge, 1)
    Fade(c.wash, "HORIZONTAL", color, hover and 0.42 or 0.26, 0.02)
    c.wash:SetShown(id ~= nil or hover)
    c.face.light:SetShown(id ~= nil)
    c.face.light:SetVertexColor(r, g, b, hover and 0.75 or 0.45)
    c.face.icon:SetTexture(id and C_Spell.GetSpellTexture(id) or LOOK[e].icon)
    c.face.icon:SetDesaturated(not id)
    c.face.icon:SetAlpha(id and 1 or 0.22)
    local ring = id and #ns.OthersWith(guid, e, id) > 0 and SHARED or color
    c.face.ring:SetVertexColor(ring[1], ring[2], ring[3], id and 0.9 or 0.25)
    if id then
        c.name:SetText(C_Spell.GetSpellName(id))
    else
        c.name:SetText(#ns.GetState(guid).known[e] == 0 and L["Not learned"] or L["No totem"])
    end
    c.name:SetTextColor(unpack(id and T.text or T.disabled))

    -- the same shaman's cell with another totem than before: light it up
    if c.shownFor == guid and c.shownID ~= id then
        c.flash:Stop()
        c.flash:Play()
        if id then
            c.pop:Stop()
            c.pop:Play()
        end
    end
    c.shownFor, c.shownID = guid, id
end

local function OpenList(c)
    local guid, e = c.row.guid, c.element
    ns.ToggleList({ owner = c, guid = guid, element = e, side = "DOWN",
        size = FACE, width = CELL_W - 8, gap = 2, line = 12, offset = 2,
        may = function() return ns.CanAssign(guid) end,
        none = function() return true end,
        pick = function(spellID) ns.Assign(guid, e, spellID) end })
end

local function CreateCell(row, e)
    local color = LOOK[e].color
    local c = CreateFrame("Button", nil, row, "BackdropTemplate")
    c.row, c.element = row, e
    c:SetSize(CELL_W, CELL_H)
    UI.Backdrop(c, T.field)
    c.wash = c:CreateTexture(nil, "BORDER")
    c.wash:SetPoint("TOPLEFT", 1, -1)
    c.wash:SetPoint("BOTTOMRIGHT", -1, 1)
    c.face = CreateFace(c, FACE)
    c.face:SetPoint("LEFT", 4, 0)
    c.name = UI.Text(c, "", T.labelFont)
    c.name:SetPoint("LEFT", c.face, "RIGHT", 9, 0)
    c.name:SetPoint("RIGHT", -6, 0)
    c.name:SetMaxLines(2)

    local shine = c:CreateTexture(nil, "OVERLAY")
    shine:SetPoint("TOPLEFT", 1, -1)
    shine:SetPoint("BOTTOMRIGHT", -1, 1)
    shine:SetBlendMode("ADD")
    shine:SetColorTexture(color[1], color[2], color[3], 1)
    shine:SetAlpha(0)
    c.flash = shine:CreateAnimationGroup()
    AddAlpha(c.flash, 1, 0.7, 0, 0.6):SetSmoothing("OUT")
    c.pop = c.face:CreateAnimationGroup()
    local scale = c.pop:CreateAnimation("Scale")
    scale:SetScaleFrom(1.35, 1.35)
    scale:SetScaleTo(1, 1)
    scale:SetDuration(0.25)
    scale:SetSmoothing("OUT")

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
local function ColumnX(i) return MARGIN + NAME_W + (i - 1) * (CELL_W + CELL_GAP) end

local function CreateRow(i)
    local row = CreateFrame("Frame", nil, win)
    row:SetSize(WIDTH, ROW_H)
    row.mine = row:CreateTexture(nil, "BACKGROUND")
    row.mine:SetPoint("TOPLEFT", 1, 0)
    row.mine:SetPoint("BOTTOMLEFT", 1, 0)
    row.mine:SetWidth(MARGIN + NAME_W)
    Fade(row.mine, "HORIZONTAL", T.accent, 0.3, 0)
    row.name = UI.Text(row, "", T.titleFont)
    row.name:SetWidth(NAME_W - 10)
    row.name:SetWordWrap(false)
    row.name:SetTextColor(RAID_CLASS_COLORS.SHAMAN:GetRGB())
    row.note = UI.Text(row, "", T.labelFont, T.muted)
    row.note:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row.note:SetWidth(NAME_W - 10)
    row.note:SetWordWrap(false)
    row.group = UI.Text(row, "", T.labelFont, T.dim)
    row.group:SetPoint("BOTTOMLEFT", row, "TOPLEFT", MARGIN, 3)
    row.cells = {}
    for n, e in ipairs(ns.ELEMENTS) do
        local c = CreateCell(row, e)
        c:SetPoint("LEFT", ColumnX(n), 0)
        row.cells[n] = c
    end
    -- the rows come in one after another
    row.enter = row:CreateAnimationGroup()
    AddAlpha(row.enter, 1, 0, 0, 0.04 * i)
    AddAlpha(row.enter, 2, 0, 1, 0.22)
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
    row.name:SetAlpha(s.known and 1 or 0.45)
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", MARGIN, note ~= "" and 7 or 0)
    row.note:SetText(note)
    row.mine:SetShown(mine)
    for _, c in ipairs(row.cells) do
        c:SetShown(s.known ~= nil)
        if s.known then PaintCell(c) end
    end
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function CreateTitle(i, e)
    local color = LOOK[e].color
    -- a column of light falls from the title
    local beam = win:CreateTexture(nil, "BORDER")
    beam:SetPoint("TOPLEFT", ColumnX(i), -TOP)
    beam:SetPoint("BOTTOMLEFT", ColumnX(i), FOOTER_H)
    beam:SetWidth(CELL_W)
    Fade(beam, "VERTICAL", color, 0, 0.2)
    local face = CreateFace(win, 30)
    face:SetPoint("LEFT", win, "TOPLEFT", ColumnX(i) + 9, -TOP - HEAD_H / 2)
    face.icon:SetTexture(LOOK[e].icon)
    face.light:SetVertexColor(color[1], color[2], color[3], 0.8)
    face.ring:SetVertexColor(color[1], color[2], color[3], 1)
    local breath = face.light:CreateAnimationGroup()
    breath:SetLooping("BOUNCE")
    AddAlpha(breath, 1, 1, 0.35, 1.8):SetSmoothing("IN_OUT")
    breath:Play()
    local name = UI.Text(win, ns.ElementName(e), T.titleFont, color)
    name:SetPoint("LEFT", face, "RIGHT", 10, 0)
end

local function PlayEntrance()
    for _, row in ipairs(rows) do
        if row:IsShown() then
            row.enter:Stop()
            row.enter:Play()
        end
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
    local y, group = TOP + HEAD_H, nil
    for i, s in ipairs(list) do
        local row = rows[i] or CreateRow(i)
        local first = IsInRaid() and s.subgroup ~= group
        group = s.subgroup
        if first then y = y + GROUP_H end
        row.group:SetText(first and L["Group %d"]:format(group) or "")
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        FillRow(row, s)
        row:Show()
        y = y + ROW_H
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    win.empty:SetShown(#list == 0)
    if #list == 0 then y = y + EMPTY_H end
    local height = y + 8 + FOOTER_H
    win:SetHeight(height)
    local scale = math.min(1, UIParent:GetHeight() * 0.95 / height)
    if scale ~= win.scale then
        win.scale = scale
        Place(scale)
    end

    if win.free then win.free.Refresh(win.free) end
    local lead = ns.IsLead(ns.myGUID)
    UI.SetEnabled(win.clear, not ns.InEncounter() and (lead or not IsInGroup()))
    UI.SetEnabled(win.refresh, IsInGroup() and not ns.InEncounter())
    UI.SetEnabled(win.report, lead and not win.reported and not C_ChatInfo.InChatMessagingLockdown())
end

local function FooterButton(text, width, onClick, style, tip)
    local b = UI.Button(win, text, width, 26, onClick, style)
    UI.Tip(b, text, tip)
    return b
end

local function CreateFooter()
    local line = win:CreateTexture(nil, "ARTWORK")
    line:SetPoint("BOTTOMLEFT", 1, FOOTER_H)
    line:SetPoint("BOTTOMRIGHT", -1, FOOTER_H)
    line:SetHeight(1)
    line:SetColorTexture(unpack(T.border))

    win.report = FooterButton(L["Report"], 110, function()
        if not ns.Report() then return end
        win.reported = true
        ns.RefreshBoard()
        local mine = win
        C_Timer.After(REPORT_PAUSE, function()
            mine.reported = false
            ns.RefreshBoard()
        end)
    end, "accent", L["Writes every shaman's totems in the group chat. For the leader and assistants."])
    win.report:SetPoint("BOTTOMRIGHT", -MARGIN, 11)
    win.refresh = FooterButton(L["Refresh"], 110, function()
        ns.AskAll()
        PlayEntrance()
    end, nil, L["Asks every shaman for their totems again."])
    win.refresh:SetPoint("RIGHT", win.report, "LEFT", -8, 0)
    win.clear = FooterButton(L["Clear"], 150, function()
        ns.CloseList()
        ns.ClearAll()
    end, "danger", L["Leaves every shaman with no totem assigned."])
    UI.Confirm(win.clear)
    win.clear:SetPoint("RIGHT", win.refresh, "LEFT", -8, 0)

    if ns.isShaman then
        win.free = UI.Check(win, L["Anyone can assign my totems"], ns.IsFree, ns.SetFree,
            { tip = L["Off: in a group, only the leader and assistants."] })
        win.free:SetPoint("BOTTOMLEFT", MARGIN, 15)
        win.free:SetWidth(230)
        win.free.OnWidth(230)
    end
end

local function SavePlace()
    local x, scale = win:GetCenter(), win:GetScale()
    ns.db.board = { x = x * scale, y = win:GetTop() * scale }
    Place(scale)
end

local function Build()
    wipe(rows)
    win = UI.Window({ name = "ShamyPowerBoard", title = "ShamyPower", version = ns.version,
        width = WIDTH, height = 300, navWidth = 0, status = false })
    win:AddHeaderButton(L["Settings"], ns.ToggleSettings)
    for i, e in ipairs(ns.ELEMENTS) do CreateTitle(i, e) end
    win.empty = UI.Text(win, L["No shamans in your group."], T.titleFont, T.muted)
    win.empty:SetPoint("TOP", 0, -TOP - HEAD_H - 24)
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

-- In another language
function ns.RebuildBoard()
    if win then UI.Rebuild(win, Build) end
end

ns.OnLogin(function() ns.On("ENCOUNTER_STATE_CHANGED", ns.RefreshBoard) end)
