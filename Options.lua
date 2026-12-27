-------------------------------------------------------------------------------
-- ShamyPower - The window (LibFlatyUI-1.0)
--
--   Assignments : a row per shaman, a cell per element
--   Bar         : the player's bar
--   General     : minimap button, language
-------------------------------------------------------------------------------

local ADDON, ns = ...
local L = ns.L
local UI = ns.UI
local T = UI.theme

UI.OnChange = function() UI.RefreshAll() end
UI.Translate(L)

local win
local Build   -- builds the window (below)

-------------------------------------------------------------------------------
-- Assignments
-------------------------------------------------------------------------------
local ROW_H, CELL, COLUMN, HEAD_H = 38, 32, 62, 20

local function CreateCell(row, e)
    local c = CreateFrame("Button", nil, row, "BackdropTemplate")
    c:SetSize(CELL, CELL)
    UI.Backdrop(c, T.field)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetPoint("TOPLEFT", 1, -1)
    c.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local function Tooltip()
        ns.ShowTotemTooltip(c, row.guid, e)
        if ns.CanAssign(row.guid) then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(L["Click or wheel"], L["Next totem"], 1, 0.82, 0, 1, 1, 1)
            GameTooltip:AddDoubleLine(L["Right click"], L["No totem"], 1, 0.82, 0, 1, 1, 1)
        end
        GameTooltip:Show()
    end
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c:SetScript("OnClick", function(_, button)
        if button == "RightButton" then ns.Clear(row.guid, e) else ns.Cycle(row.guid, e, 1) end
        Tooltip()
    end)
    c:EnableMouseWheel(true)
    c:SetScript("OnMouseWheel", function(_, delta)
        ns.Cycle(row.guid, e, -delta)
        Tooltip()
    end)
    c:SetScript("OnEnter", function()
        if ns.CanAssign(row.guid) then c:SetBackdropBorderColor(unpack(T.accent)) end
        Tooltip()
    end)
    c:SetScript("OnLeave", function()
        c:SetBackdropBorderColor(unpack(T.border))
        GameTooltip:Hide()
    end)
    return c
end

-- The x of an element's column, from the right edge of the table
local function ColumnX(i) return -(#ns.ELEMENTS - i) * COLUMN end

local function CreateRow(grid)
    local row = CreateFrame("Frame", nil, grid)
    row:SetHeight(ROW_H)
    row.group = UI.Text(row, "", T.labelFont, T.muted)
    row.group:SetPoint("LEFT")
    row.name = UI.Text(row, "", T.labelFont)
    row.name:SetPoint("LEFT", 24, 0)
    row.name:SetTextColor(RAID_CLASS_COLORS.SHAMAN:GetRGB())
    row.missing = UI.Text(row, L["no addon"], T.labelFont, T.muted)
    row.missing:SetPoint("RIGHT")
    row.cells = {}
    for i, e in ipairs(ns.ELEMENTS) do
        local c = CreateCell(row, e)
        c:SetPoint("CENTER", row, "RIGHT", ColumnX(i) - COLUMN / 2, 0)
        row.cells[e] = c
    end
    return row
end

local function FillRow(row, s)
    row.guid = s.guid
    row.group:SetText(IsInRaid() and s.subgroup or "")
    row.name:SetText(s.name)
    row.name:SetAlpha(s.known and 1 or 0.5)
    row.missing:SetShown(not s.known)
    for e, c in pairs(row.cells) do
        c:SetShown(s.known ~= nil)
        local id = ns.Assigned(s.guid, e)
        c.icon:SetTexture(id and C_Spell.GetSpellTexture(id))
        c:SetAlpha(ns.CanAssign(s.guid) and 1 or 0.6)
    end
end

local function CreateGrid(card)
    local grid = CreateFrame("Frame", nil, card)
    grid:SetHeight(HEAD_H)
    local rows = {}
    for i, e in ipairs(ns.ELEMENTS) do
        local t = UI.Text(grid, ns.ElementName(e), T.labelFont, T.muted)
        t:SetPoint("CENTER", grid, "TOPRIGHT", ColumnX(i) - COLUMN / 2, -HEAD_H / 2)
    end
    local empty = UI.Text(grid, L["No shamans in your group."], T.labelFont, T.muted)
    empty:SetPoint("TOPLEFT", 0, -HEAD_H - 8)
    function grid:Refresh()
        local list = ns.Shamans()
        for i, s in ipairs(list) do
            local row = rows[i]
            if not row then
                row = CreateRow(self)
                row:SetPoint("TOPLEFT", 0, -HEAD_H - (i - 1) * ROW_H)
                row:SetPoint("TOPRIGHT", 0, -HEAD_H - (i - 1) * ROW_H)
                rows[i] = row
            end
            FillRow(row, s)
            row:Show()
        end
        for i = #list + 1, #rows do rows[i]:Hide() end
        empty:SetShown(#list == 0)
        self:SetHeight(HEAD_H + math.max(1, #list) * ROW_H)
    end
    grid:SetScript("OnShow", grid.Refresh)
    table.insert(UI.widgets, grid)
    return grid
end

local function BuildAssignments(container)
    local page = UI.Page(container, 1)
    local card = page:Add(1, UI.Card(page.content, L["Assignments"]))
    card:Add(CreateGrid(card))
    if ns.isShaman then
        card = page:Add(1, UI.Card(page.content, L["Your totems"]))
        card:Add(UI.Check(card, L["Anyone can assign them"], ns.IsFree, ns.SetFree,
            { tip = L["Off: only you, the group leader and assistants."] }))
    end
    page:Layout()
end

-------------------------------------------------------------------------------
-- Bar
-------------------------------------------------------------------------------
local mover

local function MoveBar()
    mover = mover or UI.Mover({
        label = "ShamyPower",
        get = function() return ns.db.bar.x, ns.db.bar.y end,
        set = function(x, y)
            ns.db.bar.x, ns.db.bar.y = x, y
            ns.UpdateBar()
        end,
    })
    local w, h = ns.BarSize()
    mover:SetSize(w, math.max(h, 44))
    mover:Show()
end

local function BuildBar(container)
    local page = UI.Page(container, 1)
    local card = page:Add(1, UI.Card(page.content, L["Bar"]))
    local db = ns.db.bar
    card:Add(UI.Check(card, L["Show when alone"], function() return db.alone end, function(v)
        db.alone = v
        ns.UpdateBar()
    end, { tip = L["Off: the bar only shows in a party or raid."] }))
    card:Add(UI.Slider(card, L["Button size"], 20, 64, 1, function() return db.size end, function(v)
        db.size = v
        ns.UpdateBar()
    end, { format = UI.px, tip = L["Changes made in combat apply when it ends."] }))
    card:Add(UI.Buttons(card, {
        { L["Move"], MoveBar, "accent" },
        { L["Reset"], function()
            local def = ns.defaults.bar
            db.x, db.y, db.size = def.x, def.y, def.size
            ns.UpdateBar()
            UI.RefreshAll()
        end, "danger", confirm = true },
    }))
    page:Layout()
end

-------------------------------------------------------------------------------
-- General
-------------------------------------------------------------------------------
local minimapButton

local function BuildGeneral(container)
    local page = UI.Page(container, 1)
    UI.AddonCard(page, 1, { minimap = minimapButton, language = {
        get = function() return ns.language end,
        set = function(v)
            if v == ns.language then return end
            ns.db.language = v
            ns.SetLanguage(v)
            UI.Rebuild(win, Build)
        end,
    } })
    page:Layout()
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
function Build()
    win = UI.Window({ name = "ShamyPowerWindow", title = "ShamyPower", version = ns.version,
        width = 600, height = 440, navWidth = 120 })
    win:HookScript("OnHide", function()
        if mover then mover:Hide() end
    end)
    win:AddSection(L["TOTEMS"])
    win:AddNav("assignments", L["Assignments"], BuildAssignments)
    if ns.isShaman then win:AddNav("bar", L["Bar"], BuildBar) end
    win:AddSection(L["SETTINGS"])
    win:AddNav("general", L["General"], BuildGeneral)
    win:Select("assignments")
    return win
end

function ns.RefreshWindow()
    if win and win:IsShown() then UI.RefreshAll() end
end

function ns.ToggleWindow()
    if win then win:Toggle() else Build() end
end

ns.OnLogin(function()
    minimapButton = UI.MinimapButton({
        name = ADDON, version = ns.version,
        icon = "Interface\\Icons\\Spell_Nature_StoneSkinTotem",
        db = ns.db.icon,
        onClick = ns.ToggleWindow,
    })
end)
