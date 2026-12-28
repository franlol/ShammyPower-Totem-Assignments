-------------------------------------------------------------------------------
-- ShamyPower - The window (LibFlatyUI-1.0)
--
--   Assignments : a row per shaman, a cell per element
--   Layout      : the bar's elements, size, place, when it shows, its list
--   Look        : the bar's icons and colors
--   Texts       : time left and key
--   Keys        : a key per element
--   General     : minimap button, language
--   Profiles    : the bar's settings, export / import
-- While the window is open the bar always shows; on its own pages, with a
-- sample time on the elements with no totem placed.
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
        ns.SetTotemTooltip(c, row.guid, e, ns.Assigned(row.guid, e))
        if ns.CanAssign(row.guid) then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(L["Click"], L["Choose a totem"], 1, 0.82, 0, 1, 1, 1)
            GameTooltip:AddDoubleLine(L["Right click"], L["No totem"], 1, 0.82, 0, 1, 1, 1)
        end
        GameTooltip:Show()
    end
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            ns.CloseList()
            ns.Assign(row.guid, e, nil)
            Tooltip()
            return
        end
        GameTooltip:Hide()
        ns.ToggleList({ owner = c, guid = row.guid, element = e, side = "DOWN",
            size = CELL, gap = 2, line = 12, offset = 2,
            may = function() return ns.CanAssign(row.guid) end,
            none = function() return true end,
            pick = function(spellID) ns.Assign(row.guid, e, spellID) end })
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
            { tip = L["Off: in a group, only the leader and assistants."] }))
    end
    page:Layout()
end

-------------------------------------------------------------------------------
-- The bar's pages
-------------------------------------------------------------------------------
local BAR_PAGES = { layout = true, look = true, texts = true, keys = true }

function ns.WindowShown() return win ~= nil and win:IsShown() end
function ns.StylingBar() return ns.WindowShown() and BAR_PAGES[win.current] or false end

-- getter and setter of a setting; where() is the table it is in, read each
-- time: another profile brings other tables
local function Field(where, key)
    return function() return where()[key] end, function(v)
        where()[key] = v
        ns.UpdateBar()
        ns.RefreshList()
    end
end
local function Bar() return ns.P.bar end
local function List() return ns.P.list end

local function Percent(v) return v .. "%" end

local function Swatch(card, label, where, key, default, opts)
    opts = opts or {}
    opts.alpha, opts.default = true, default
    card:Add(UI.Swatch(card, label, function() return where()[key] end, ns.UpdateBar, opts))
end

local mover

local function MoveBar()
    mover = mover or UI.Mover({
        label = "ShamyPower",
        get = function() return ns.P.bar.x, ns.P.bar.y end,
        set = function(x, y)
            ns.P.bar.x, ns.P.bar.y = x, y
            ns.UpdateBar()
        end,
    })
    local w, h = ns.BarSize()
    mover:SetSize(math.max(w, 110), math.max(h, 44))
    mover:Show()
end

local ELEMENT_ROWS = {}   -- a row per element, kept: the list knows a row by its table
for _, e in ipairs(ns.ELEMENTS) do ELEMENT_ROWS[e] = { element = e } end

local function BuildLayout(container)
    local page = UI.Page(container, 2)
    local g, s

    local card = page:Add(1, UI.Card(page.content, L["Elements"]))
    card:Add(UI.List(card, {
        rows = #ns.ELEMENTS,
        items = function()
            local out = {}
            for i, e in ipairs(ns.P.bar.order) do out[i] = ELEMENT_ROWS[e] end
            return out
        end,
        label = function(item) return ns.ElementName(item.element) end,
        checked = function(item) return ns.P.bar.elements[item.element] end,
        onCheck = function(item, v)
            ns.P.bar.elements[item.element] = v and true or false
            ns.UpdateBar()
        end,
        onReorder = function(from, to)
            local order = ns.P.bar.order
            table.insert(order, to, table.remove(order, from))
            ns.UpdateBar()
            UI.RefreshAll()
        end,
    }))
    g, s = Field(Bar, "empty")
    card:Add(UI.Check(card, L["Buttons with no totem assigned"], g, s,
        { tip = L["Off: an element shows on the bar only once it has a totem."] }))

    card = page:Add(1, UI.Card(page.content, L["Size and place"]))
    g, s = Field(Bar, "vertical")
    card:Add(UI.Segmented(card, L["Direction"], { { false, L["Horizontal"] }, { true, L["Vertical"] } }, g, s,
        { tip = L["The buttons in a row or in a column."] }))
    g, s = Field(Bar, "size")
    card:Add(UI.Slider(card, L["Button size"], 16, 80, 1, g, s, { format = UI.px, tip = L["The side of each button."] }))
    g, s = Field(Bar, "gap")
    card:Add(UI.Slider(card, L["Spacing"], 0, 30, 1, g, s, { format = UI.px, tip = L["The space between the buttons."] }))
    card:Add(UI.Buttons(card, {
        { L["Move"], MoveBar, "accent" },
        { L["Reset"], function()
            ns.P.bar.x, ns.P.bar.y = ns.defaults.bar.x, ns.defaults.bar.y
            ns.UpdateBar()
        end, "danger", confirm = true },
    }))

    card = page:Add(2, UI.Card(page.content, L["Totem list"]))
    g, s = Field(List, "open")
    card:Add(UI.Segmented(card, L["Opens with"],
        { { "arrow", L["Arrow"] }, { "hover", L["Mouse over"] }, { "right", L["Right click"] } }, g, s,
        { tip = L["Arrow: a small arrow shows beside the button under the mouse. With the first two, right click opens this window."] }))
    local function Vertical() return ns.P.bar.vertical end
    local function Horizontal() return not ns.P.bar.vertical end
    local sideTip = { tip = L["The side of the button where the list comes out."] }
    g, s = Field(List, "sideH")
    card:Add(UI.Segmented(card, L["Opens toward"], { { "UP", L["Up"] }, { "DOWN", L["Down"] } }, g, s,
        { showIf = Horizontal, tip = sideTip.tip }))
    g, s = Field(List, "sideV")
    card:Add(UI.Segmented(card, L["Opens toward"], { { "LEFT", L["Left"] }, { "RIGHT", L["Right"] } }, g, s,
        { showIf = Vertical, tip = sideTip.tip }))
    g, s = Field(List, "size")
    card:Add(UI.Slider(card, L["Icon size"], 16, 64, 1, g, s, { format = UI.px, tip = L["The side of each totem in the list."] }))
    g, s = Field(List, "gap")
    card:Add(UI.Slider(card, L["Spacing"], 0, 20, 1, g, s, { format = UI.px, tip = L["The space between the totems of the list."] }))
    g, s = Field(List, "line")
    card:Add(UI.Slider(card, L["Totems per line"], 1, 12, 1, g, s, { tip = L["After this many, the list goes on in another line."] }))
    g, s = Field(List, "combat")
    card:Add(UI.Check(card, L["Opens in combat"], g, s,
        { tip = L["A totem picked in combat goes on the button when combat ends. Until then it shows in its corner."] }))

    card = page:Add(2, UI.Card(page.content, L["When it shows"]))
    card:Add(UI.CheckGroup(card, L["In"], {
        { "raid", L["Raid"] }, { "party", L["Party"] }, { "alone", L["Alone"] },
    }, function(k) return ns.P.bar.showIn[k] end, function(k, v)
        ns.P.bar.showIn[k] = v
        ns.UpdateBar()
    end, { columns = 3, tip = L["The bar hides everywhere else. While this window is open it always shows."] }))
    g, s = Field(Bar, "combat")
    card:Add(UI.Segmented(card, L["Combat"],
        { { "always", L["Always"] }, { "in", L["In combat"] }, { "out", L["Out of combat"] } }, g, s,
        { tip = L["In combat: hidden until a fight starts. Out of combat: hidden during it."] }))
    g, s = Field(Bar, "hideMounted")
    card:Add(UI.Check(card, L["Hide when mounted"], g, s, { tip = L["The bar comes back when you dismount."] }))
    g, s = Field(Bar, "hideVehicle")
    card:Add(UI.Check(card, L["Hide in vehicles"], g, s,
        { tip = L["Also while you control another creature: your totems can't be cast then."] }))
    g, s = Field(Bar, "alphaIn")
    card:Add(UI.Slider(card, L["Opacity in combat"], 0, 100, 5, g, s, { format = Percent, tip = L["0% leaves the bar invisible but it still takes clicks."] }))
    g, s = Field(Bar, "alphaOut")
    card:Add(UI.Slider(card, L["Opacity out of combat"], 0, 100, 5, g, s, { format = Percent, tip = L["0% leaves the bar invisible but it still takes clicks."] }))
    g, s = Field(Bar, "tooltip")
    card:Add(UI.Check(card, L["Tooltips"], g, s, { tip = L["The totem's description when the mouse is over its button."] }))
    page:Layout()
end

local function BuildLook(container)
    local page = UI.Page(container, 2)
    local g, s

    local card = page:Add(1, UI.Card(page.content, L["Icon"]))
    g, s = Field(Bar, "corners")
    card:Add(UI.Slider(card, L["Corners"], 0, 100, 1, g, s, { format = Percent, tip = L["0% is a square, 100% a circle."] }))
    g, s = Field(Bar, "zoom")
    card:Add(UI.Slider(card, L["Zoom"], 0, 30, 1, g, s, { format = Percent, tip = L["Cuts the edges of the picture. 8% removes the frame it comes with."] }))
    g, s = Field(Bar, "border")
    card:Add(UI.Slider(card, L["Border"], 0, 8, 1, g, s, { format = UI.px, tip = L["The colored line that says how the element is. 0 px removes it."] }))
    Swatch(card, L["Background"], Bar, "background", ns.defaults.bar.background,
        { tip = L["Behind the icon: shows on buttons with no totem."] })
    g, s = Field(Bar, "greyMissing")
    card:Add(UI.Check(card, L["Grey while not placed"], g, s,
        { tip = L["The icon loses its color until the assigned totem is on the ground."] }))

    card = page:Add(2, UI.Card(page.content, L["Border colors"]))
    for _, c in ipairs({
        { "placed", "Totem placed", "The assigned totem is on the ground." },
        { "other", "Another totem", "You placed a different totem of that element." },
        { "missing", "Nothing placed", "You have no totem of that element on the ground." },
        { "unassigned", "No totem assigned", "The element has nothing assigned yet." },
    }) do
        Swatch(card, L[c[2]], Bar, c[1], ns.defaults.bar[c[1]], { tip = L[c[3]] })
    end

    card = page:Add(2, UI.Card(page.content, L["Clock sweep"]))
    local function Sweep() return ns.P.bar.sweep end
    g, s = Field(Bar, "sweep")
    card:Add(UI.Check(card, L["Show"], g, s, { tip = L["A shade that turns over the icon as the totem's time runs."] }))
    g, s = Field(Bar, "sweepAlpha")
    card:Add(UI.Slider(card, L["Darkness"], 5, 100, 5, g, s, { enableIf = Sweep, format = Percent, tip = L["How dark the shade is."] }))
    g, s = Field(Bar, "sweepFills")
    card:Add(UI.Segmented(card, L["The shade"], { { true, L["Grows"] }, { false, L["Shrinks"] } }, g, s,
        { enableIf = Sweep, tip = L["Grows: the icon starts clear and ends dark. Shrinks: the other way round."] }))
    page:Layout()
end

local POINTS = {
    { "TOPLEFT", "Top left" }, { "TOP", "Top" }, { "TOPRIGHT", "Top right" },
    { "LEFT", "Left" }, { "CENTER", "Center" }, { "RIGHT", "Right" },
    { "BOTTOMLEFT", "Bottom left" }, { "BOTTOM", "Bottom" }, { "BOTTOMRIGHT", "Bottom right" },
}

local function TextCard(page, col, title, key, showTip, rows)
    local card = page:Add(col, UI.Card(page.content, title))
    local function Text() return ns.P.bar[key] end
    local function On() return ns.P.bar[key].show end
    local g, s = Field(Text, "show")
    card:Add(UI.Check(card, L["Show"], g, s, { tip = showTip }))
    if rows then rows(card, Text, On) end
    g, s = Field(Text, "size")
    card:Add(UI.Slider(card, L["Text size"], 6, 40, 1, g, s, { enableIf = On, format = UI.px, tip = L["The height of the letters."] }))
    g, s = Field(Text, "font")
    card:Add(UI.Dropdown(card, L["Font"], function() return UI.MediaList("font") end,
        function() return UI.ResolveMedia(Text().font) or STANDARD_TEXT_FONT end, s,
        { enableIf = On, tip = L["Fonts from other installed addons are listed too."] }))
    g, s = Field(Text, "outline")
    card:Add(UI.Segmented(card, L["Outline"],
        { { "", L["None"] }, { "OUTLINE", L["Thin"] }, { "THICKOUTLINE", L["Thick"] } }, g, s,
        { enableIf = On, tip = L["The black line around the letters."] }))
    Swatch(card, L["Color"], Text, "color", ns.defaults.bar[key].color, { enableIf = On, tip = L["The color of the text."] })
    local points = {}
    for i, p in ipairs(POINTS) do points[i] = { p[1], L[p[2]] } end
    g, s = Field(Text, "point")
    card:Add(UI.Dropdown(card, L["Position"], points, g, s, { enableIf = On, tip = L["The part of the button the text starts from."] }))
    g, s = Field(Text, "x")
    card:Add(UI.Slider(card, L["Move sideways"], -40, 40, 1, g, s, { enableIf = On, format = UI.px, tip = L["Negative goes left."] }))
    g, s = Field(Text, "y")
    card:Add(UI.Slider(card, L["Move up or down"], -40, 40, 1, g, s, { enableIf = On, format = UI.px, tip = L["Negative goes down."] }))
end

local function BuildTexts(container)
    local page = UI.Page(container, 2)
    TextCard(page, 1, L["Time left"], "time", L["How long the placed totem still lasts."], function(card, Text, On)
        local g, s = Field(Text, "clock")
        card:Add(UI.Segmented(card, L["Minutes"], { { false, "4 m" }, { true, "3:45" } }, g, s,
            { enableIf = On, tip = L["How times over a minute are written."] }))
    end)
    TextCard(page, 2, L["Key"], "key", L["The key that casts the totem, set on the Keys page."])
    page:Layout()
end

local function BuildKeys(container)
    local page = UI.Page(container, 1)
    local card = page:Add(1, UI.Card(page.content, L["Keys"]))
    for _, e in ipairs(ns.ELEMENTS) do
        card:Add(UI.KeyBind(card, ns.ElementName(e), function() return ns.P.bar.keys[e] end, function(key)
            local keys = ns.P.bar.keys
            for other, k in pairs(keys) do
                if k == key then keys[other] = nil end
            end
            keys[e] = key
            ns.UpdateBar()
        end, { tip = L["Casts the totem on this element's button. It replaces what the key does in the game."] }))
    end
    page:Layout()
end

-------------------------------------------------------------------------------
-- General and profiles
-------------------------------------------------------------------------------
local minimapButton

local function BuildGeneral(container)
    local page = UI.Page(container, 2)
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

local function BuildProfiles(container)
    local page = UI.Page(container, 2)
    UI.ProfileCards(page, { store = ns.profiles, share = { tag = "SHAMYPOWER1", name = "ShamyPower" } })
    page:Layout()
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
function Build()
    win = UI.Window({ name = "ShamyPowerWindow", title = "ShamyPower", version = ns.version,
        width = 760, height = 580, navWidth = 120 })
    win:HookScript("OnShow", ns.UpdateBar)
    win:HookScript("OnHide", function()
        if mover then mover:Hide() end
        ns.CloseList()
        ns.UpdateBar()
    end)
    win:AddSection(L["TOTEMS"])
    win:AddNav("assignments", L["Assignments"], BuildAssignments)
    if ns.isShaman then
        win:AddSection(L["BAR"])
        win:AddNav("layout", L["Layout"], BuildLayout)
        win:AddNav("look", L["Look"], BuildLook)
        win:AddNav("texts", L["Texts"], BuildTexts)
        win:AddNav("keys", L["Keys"], BuildKeys)
    end
    win:AddSection(L["SETTINGS"])
    win:AddNav("general", L["General"], BuildGeneral)
    if ns.isShaman then win:AddNav("profiles", L["Profiles"], BuildProfiles) end
    win:Select("assignments")
    return win
end

-- a page change starts or ends the bar's sample
local styling = false
UI.OnRefresh = function()
    if ns.StylingBar() == styling then return end
    styling = not styling
    ns.UpdateBar()
end

function ns.RefreshWindow()
    if ns.WindowShown() then UI.RefreshAll() end
end

function ns.ToggleWindow()
    if win then
        win:Toggle()
    else
        Build()
        ns.UpdateBar()
    end
end

ns.OnLogin(function()
    minimapButton = UI.MinimapButton({
        name = ADDON, version = ns.version,
        icon = "Interface\\Icons\\Spell_Nature_StoneSkinTotem",
        db = ns.db.icon,
        onClick = ns.ToggleWindow,
    })
end)
