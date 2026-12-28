-------------------------------------------------------------------------------
-- ShamyPower - The settings window (LibFlatyUI-1.0)
--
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

UI.OnChange = function() UI.RefreshAll() end
UI.Translate(L)

local win
local Build   -- builds the window (below)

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
local function ClassicBar() return ns.P.bar.classic end
local function IsClassic() return ns.P.bar.style == "classic" end
local function IsModern() return not IsClassic() end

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
    g, s = Field(Bar, "style")
    card:Add(UI.Segmented(card, L["Style"], { { "modern", L["Modern"] }, { "classic", L["Classic"] } }, g, s,
        { tip = L["Modern: an icon with a colored border. Classic: a wide button with icon, name and time, all of it in the state's color."] }))
    g, s = Field(Bar, "vertical")
    card:Add(UI.Segmented(card, L["Direction"], { { false, L["Horizontal"] }, { true, L["Vertical"] } }, g, s,
        { tip = L["The buttons in a row or in a column."] }))
    g, s = Field(Bar, "size")
    card:Add(UI.Slider(card, L["Button size"], 16, 80, 1, g, s, { format = UI.px, tip = L["The side of each button. In the classic style, its height."] }))
    g, s = Field(ClassicBar, "width")
    card:Add(UI.Slider(card, L["Button width"], 60, 300, 1, g, s,
        { showIf = IsClassic, format = UI.px, tip = L["A name that doesn't fit is cut."] }))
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
        { tip = L["Arrow: a small arrow shows beside the button under the mouse. With the first two, right click opens the assignments."] }))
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
    card:Add(UI.Slider(card, L["Border"], 0, 8, 1, g, s, { showIf = IsModern, format = UI.px, tip = L["The colored line that says how the element is. 0 px removes it."] }))
    Swatch(card, L["Background"], Bar, "background", ns.defaults.bar.background,
        { tip = L["Behind the icon: shows on buttons with no totem."] })
    g, s = Field(Bar, "greyMissing")
    card:Add(UI.Check(card, L["Grey while not placed"], g, s,
        { tip = L["The icon loses its color until the assigned totem is on the ground."] }))

    card = page:Add(2, UI.Card(page.content, L["State colors"]))
    for _, c in ipairs({
        { "placed", "Totem placed", "The assigned totem is on the ground." },
        { "other", "Another totem", "You placed a different totem of that element." },
        { "missing", "Nothing placed", "You have no totem of that element on the ground." },
        { "unassigned", "No totem assigned", "The element has nothing assigned yet." },
    }) do
        Swatch(card, L[c[2]], Bar, c[1], ns.defaults.bar[c[1]], { tip = L[c[3]] })
    end
    g, s = Field(ClassicBar, "strength")
    card:Add(UI.Slider(card, L["Color strength"], 10, 100, 5, g, s,
        { showIf = IsClassic, format = Percent, tip = L["Lower lets the game show through the button."] }))
    g, s = Field(ClassicBar, "texture")
    card:Add(UI.Dropdown(card, L["Texture"], function() return UI.MediaList("statusbar") end,
        function() return UI.ResolveMedia(ns.P.bar.classic.texture) end, s,
        { showIf = IsClassic, tip = L["The pattern of the color. Textures from other installed addons are listed too."] }))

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

-- A text's settings. where: the table that has it, by its key; opts.rows adds
-- rows after the first, opts.placeIf says when its position can be chosen,
-- opts.fixed that it never can, opts.color is its default color
local function TextCard(page, col, title, where, key, showTip, opts)
    opts = opts or {}
    local rows, placeIf = opts.rows, opts.placeIf
    local card = page:Add(col, UI.Card(page.content, title))
    local function Text() return where()[key] end
    local function On() return where()[key].show end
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
    Swatch(card, L["Color"], Text, "color", opts.color or ns.defaults.bar[key].color, { enableIf = On, tip = L["The color of the text."] })
    if opts.fixed then return card end
    local points = {}
    for i, p in ipairs(POINTS) do points[i] = { p[1], L[p[2]] } end
    g, s = Field(Text, "point")
    card:Add(UI.Dropdown(card, L["Position"], points, g, s, { showIf = placeIf, enableIf = On, tip = L["The part of the button the text starts from."] }))
    g, s = Field(Text, "x")
    card:Add(UI.Slider(card, L["Move sideways"], -40, 40, 1, g, s, { showIf = placeIf, enableIf = On, format = UI.px, tip = L["Negative goes left."] }))
    g, s = Field(Text, "y")
    card:Add(UI.Slider(card, L["Move up or down"], -40, 40, 1, g, s, { showIf = placeIf, enableIf = On, format = UI.px, tip = L["Negative goes down."] }))
    return card
end

local function BuildTexts(container)
    local page = UI.Page(container, 2)
    TextCard(page, 1, L["Time left"], Bar, "time", L["How long the placed totem still lasts."], { placeIf = IsModern, rows = function(card, Text, On)
        local g, s = Field(Text, "clock")
        card:Add(UI.Segmented(card, L["Minutes"], { { false, "4 m" }, { true, "3:45" } }, g, s,
            { enableIf = On, tip = L["How times over a minute are written."] }))
    end })
    TextCard(page, 2, L["Key"], Bar, "key", L["The key that casts the totem, set on the Keys page."])
    TextCard(page, 1, L["Totem name"], ClassicBar, "name", L["Beside the icon. With no totem, the element's name."],
        { fixed = true, color = ns.defaults.bar.classic.name.color }).showIf = IsClassic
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

-- What the minimap button's tooltip says a click does
local function NameClick() UI.strings.openOptions = L["Open the assignments"] end

local function BuildGeneral(container)
    local page = UI.Page(container, 2)
    UI.AddonCard(page, 1, { minimap = minimapButton, language = {
        get = function() return ns.language end,
        set = function(v)
            if v == ns.language then return end
            ns.db.language = v
            ns.SetLanguage(v)
            NameClick()
            UI.Rebuild(win, Build)
            ns.RebuildBoard()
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
    win:AddHeaderButton(L["Assignments"], ns.ToggleBoard)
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
    win:Select(ns.isShaman and "layout" or "general")
    return win
end

-- a page change starts or ends the bar's sample
local styling = false
UI.OnRefresh = function()
    if ns.StylingBar() == styling then return end
    styling = not styling
    ns.UpdateBar()
end

function ns.ToggleSettings()
    if win then
        win:Toggle()
    else
        Build()
        ns.UpdateBar()
    end
end

ns.OnLogin(function()
    NameClick()
    minimapButton = UI.MinimapButton({
        name = ADDON, version = ns.version,
        icon = "Interface\\Icons\\Spell_Nature_StoneSkinTotem",
        db = ns.db.icon,
        onClick = ns.ToggleBoard,
        rightClick = { function() return L["Settings"] end, ns.ToggleSettings },
    })
end)
