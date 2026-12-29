-------------------------------------------------------------------------------
-- ShamyPower - The settings window (LibFlatyUI-1.0)
--
--   Layout      : the bar's elements, size and place
--   Visibility  : when the bar shows, its opacity
--   Look        : the icons, and what a button looks like in each state
--   Texts       : time left and key
--   Controls    : a key per element, the tooltip, the totem list
--   Notice      : the text that says who changed the player's totems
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
local BAR_PAGES = { layout = true, visibility = true, look = true, texts = true, controls = true, notice = true }

function ns.WindowShown() return win ~= nil and win:IsShown() end
function ns.StylingNotice() return ns.WindowShown() and win.current == "notice" end
function ns.StylingBar() return ns.WindowShown() and BAR_PAGES[win.current] or false end

local function Apply()
    ns.UpdateBar()
    ns.RefreshList()
    ns.RefreshNotice()
end

-- getter and setter of a setting; where() is the table it is in, read each
-- time: another profile brings other tables
local function Field(where, key)
    return function() return where()[key] end, function(v)
        where()[key] = v
        Apply()
    end
end
local function Bar() return ns.P.bar end
local function List() return ns.P.list end
local function Notice() return ns.P.notice end

local function Percent(v) return v .. "%" end

local function Swatch(card, label, where, key, default, opts)
    opts = opts or {}
    opts.alpha, opts.default = true, default
    card:Add(UI.Swatch(card, label, function() return where()[key] end, Apply, opts))
end

-- The offset from the screen's center. A drag leaves fractions, shown rounded.
local function PlaceSliders(card, where, opts)
    for _, axis in ipairs({
        { "x", L["Sideways"], UIParent:GetWidth(), L["From the center of the screen. Negative goes left."] },
        { "y", L["Up or down"], UIParent:GetHeight(), L["From the center of the screen. Negative goes down."] },
    }) do
        local g, s = Field(where, axis[1])
        local half = math.floor(axis[3] / 2)
        card:Add(UI.Slider(card, axis[2], -half, half, 1, function() return math.floor(g() + 0.5) end, s,
            { showIf = opts.showIf, enableIf = opts.enableIf, format = UI.px, tip = axis[4] }))
    end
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

    card = page:Add(2, UI.Card(page.content, L["Buttons"]))
    g, s = Field(Bar, "vertical")
    card:Add(UI.Segmented(card, L["Direction"], { { false, L["Horizontal"] }, { true, L["Vertical"] } }, g, s,
        { tip = L["The buttons in a row or in a column."] }))
    g, s = Field(Bar, "size")
    card:Add(UI.Slider(card, L["Button size"], 16, 80, 1, g, s, { format = UI.px, tip = L["The side of each button."] }))
    g, s = Field(Bar, "gap")
    card:Add(UI.Slider(card, L["Spacing"], 0, 30, 1, g, s, { format = UI.px, tip = L["The space between the buttons."] }))

    card = page:Add(2, UI.Card(page.content, L["Position"]))
    PlaceSliders(card, Bar, {})
    card:Add(UI.Buttons(card, {
        { L["Reset position"], function()
            ns.P.bar.x, ns.P.bar.y = ns.defaults.bar.x, ns.defaults.bar.y
            ns.UpdateBar()
            UI.RefreshAll()
        end, "danger", confirm = true },
    }))
    page:Layout()
end

local function BuildVisibility(container)
    local page = UI.Page(container, 2)
    local g, s

    local card = page:Add(1, UI.Card(page.content, L["When it shows"]))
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
    card:Add(UI.Separator(card))
    g, s = Field(Bar, "hideMounted")
    card:Add(UI.Check(card, L["Hide when mounted"], g, s, { tip = L["The bar comes back when you dismount."] }))
    g, s = Field(Bar, "hideVehicle")
    card:Add(UI.Check(card, L["Hide in vehicles"], g, s,
        { tip = L["Also while you control another creature: your totems can't be cast then."] }))

    card = page:Add(2, UI.Card(page.content, L["Opacity"]))
    g, s = Field(Bar, "alphaIn")
    card:Add(UI.Slider(card, L["In combat"], 0, 100, 5, g, s, { format = Percent, tip = L["0% leaves the bar invisible but it still takes clicks."] }))
    g, s = Field(Bar, "alphaOut")
    card:Add(UI.Slider(card, L["Out of combat"], 0, 100, 5, g, s, { format = Percent, tip = L["0% leaves the bar invisible but it still takes clicks."] }))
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

    card = page:Add(1, UI.Card(page.content, L["Clock sweep"]))
    local function Sweep() return ns.P.bar.sweep end
    g, s = Field(Bar, "sweep")
    card:Add(UI.Check(card, L["Show"], g, s, { tip = L["A shade that turns over the icon as the totem's time runs."] }))
    g, s = Field(Bar, "sweepAlpha")
    card:Add(UI.Slider(card, L["Darkness"], 5, 100, 5, g, s, { enableIf = Sweep, format = Percent, tip = L["How dark the shade is."] }))
    g, s = Field(Bar, "sweepFills")
    card:Add(UI.Segmented(card, L["The shade"], { { true, L["Grows"] }, { false, L["Shrinks"] } }, g, s,
        { enableIf = Sweep, tip = L["Grows: the icon starts clear and ends dark. Shrinks: the other way round."] }))

    -- What the button looks like in each state of its element
    card = page:Add(2, UI.Card(page.content, L["By state"]))
    local function State(title, key, tip)
        card:Add(UI.Heading(card, title))
        Swatch(card, L["Border color"], Bar, key, ns.defaults.bar[key], { tip = tip })
    end
    State(L["Assigned totem placed"], "placed", L["The assigned totem is on the ground."])

    State(L["Another totem placed"], "other", L["You placed a different totem of that element."])
    g, s = Field(Bar, "shows")
    card:Add(UI.Segmented(card, L["The icon shows"], { { "placed", L["The placed one"] }, { "assigned", L["The assigned one"] } }, g, s,
        { tip = L["When the totem on the ground isn't the assigned one. A click casts the assigned one either way."] }))
    g, s = Field(Bar, "greyOther")
    card:Add(UI.Check(card, L["Icon in grey"], g, s, { tip = L["Off: the icon keeps its color."] }))
    g, s = Field(Bar, "corner")
    card:Add(UI.Check(card, L["The other one in the corner"], g, s,
        { tip = L["Small, the totem the icon doesn't show. Also the assigned one while you have chosen another on the bar."] }))

    State(L["Nothing placed"], "missing", L["You have no totem of that element on the ground."])
    g, s = Field(Bar, "greyMissing")
    card:Add(UI.Check(card, L["Icon in grey"], g, s, { tip = L["Off: the icon keeps its color."] }))

    State(L["No totem assigned"], "unassigned", L["The element has nothing assigned yet."])
    Swatch(card, L["Background"], Bar, "background", ns.defaults.bar.background,
        { tip = L["Behind the icon: shows on buttons with no totem."] })
    page:Layout()
end

local POINTS = {
    { "TOPLEFT", "Top left" }, { "TOP", "Top" }, { "TOPRIGHT", "Top right" },
    { "LEFT", "Left" }, { "CENTER", "Center" }, { "RIGHT", "Right" },
    { "BOTTOMLEFT", "Bottom left" }, { "BOTTOM", "Bottom" }, { "BOTTOMRIGHT", "Bottom right" },
}

-- Font, size, outline and color of a text
local function FontRows(card, where, default, on)
    local g, s = Field(where, "size")
    card:Add(UI.Slider(card, L["Text size"], 6, 40, 1, g, s, { enableIf = on, format = UI.px, tip = L["The height of the letters."] }))
    g, s = Field(where, "font")
    card:Add(UI.Dropdown(card, L["Font"], function() return UI.MediaList("font") end,
        function() return UI.ResolveMedia(where().font) or STANDARD_TEXT_FONT end, s,
        { enableIf = on, tip = L["Fonts from other installed addons are listed too."] }))
    g, s = Field(where, "outline")
    card:Add(UI.Segmented(card, L["Outline"],
        { { "", L["None"] }, { "OUTLINE", L["Thin"] }, { "THICKOUTLINE", L["Thick"] } }, g, s,
        { enableIf = on, tip = L["The black line around the letters."] }))
    Swatch(card, L["Color"], where, "color", default, { enableIf = on, tip = L["The color of the text."] })
end

local function TextCard(page, col, title, key, showTip, rows)
    local card = page:Add(col, UI.Card(page.content, title))
    local function Text() return ns.P.bar[key] end
    local function On() return ns.P.bar[key].show end
    local g, s = Field(Text, "show")
    card:Add(UI.Check(card, L["Show"], g, s, { tip = showTip }))
    if rows then rows(card, Text, On) end
    card:Add(UI.Separator(card))
    FontRows(card, Text, ns.defaults.bar[key].color, On)
    card:Add(UI.Separator(card))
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
    TextCard(page, 2, L["Key"], "key", L["The key that casts the totem, set on the Controls page."])
    page:Layout()
end

local function BuildControls(container)
    local page = UI.Page(container, 2)
    local g, s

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

    card = page:Add(1, UI.Card(page.content, L["Mouse"]))
    g, s = Field(Bar, "tooltip")
    card:Add(UI.Check(card, L["Tooltips"], g, s, { tip = L["The totem's description when the mouse is over its button."] }))

    card = page:Add(2, UI.Card(page.content, L["Totem list"]))
    g, s = Field(List, "open")
    card:Add(UI.Segmented(card, L["Opens with"],
        { { "arrow", L["Arrow"] }, { "hover", L["Mouse over"] }, { "right", L["Right click"] } }, g, s,
        { tip = L["Arrow: a small arrow shows beside the button under the mouse. With the first two, right click opens the assignments."] }))
    local function Vertical() return ns.P.bar.vertical end
    local function Horizontal() return not ns.P.bar.vertical end
    local sideTip = L["The side of the button where the list comes out."]
    g, s = Field(List, "sideH")
    card:Add(UI.Segmented(card, L["Opens toward"], { { "UP", L["Up"] }, { "DOWN", L["Down"] } }, g, s,
        { showIf = Horizontal, tip = sideTip }))
    g, s = Field(List, "sideV")
    card:Add(UI.Segmented(card, L["Opens toward"], { { "LEFT", L["Left"] }, { "RIGHT", L["Right"] } }, g, s,
        { showIf = Vertical, tip = sideTip }))
    g, s = Field(List, "combat")
    card:Add(UI.Check(card, L["Opens in combat"], g, s,
        { tip = L["A totem picked in combat goes on the button when combat ends. Until then it shows in its corner."] }))
    card:Add(UI.Separator(card))
    g, s = Field(List, "size")
    card:Add(UI.Slider(card, L["Icon size"], 16, 64, 1, g, s, { format = UI.px, tip = L["The side of each totem in the list."] }))
    g, s = Field(List, "gap")
    card:Add(UI.Slider(card, L["Spacing"], 0, 20, 1, g, s, { format = UI.px, tip = L["The space between the totems of the list."] }))
    g, s = Field(List, "line")
    card:Add(UI.Slider(card, L["Totems per line"], 1, 12, 1, g, s, { tip = L["After this many, the list goes on in another line."] }))
    page:Layout()
end

local TILE_W, TILE_H = 250, 50

local function BuildNotice(container)
    local page = UI.Page(container, 2)
    local g, s
    local function On() return ns.P.notice.show end
    local function Free() return ns.P.notice.place == "FREE" end
    local function ByBar() return not Free() end

    -- one under another, wide enough to read them
    local card = page:Add(1, UI.Card(page.content, L["Style"]))
    for _, style in ipairs(ns.noticeStyles) do
        card:Add(UI.Tiles(card, nil, { { style[1], L[style[2]] } }, function() return ns.P.notice.style end, function(key)
            local db = ns.P.notice
            db.style, db.icon, db.size = key, style.icon, style.size
            Apply()
        end, { width = TILE_W, height = TILE_H, enableIf = On, tip = L[style.tip],
            draw = function(holder, key) ns.DrawNoticeSample(holder, key, TILE_W - 16, TILE_H - 8) end }))
    end
    card:Add(UI.Buttons(card, { { L["Try it"], ns.TryNotice, "accent" } }, { enableIf = On }))

    card = page:Add(2, UI.Card(page.content, L["Notice"]))
    g, s = Field(Notice, "show")
    card:Add(UI.Check(card, L["Show"], g, s,
        { tip = L["Says who changed your totems, and from which to which. Your own changes don't show."] }))
    g, s = Field(Notice, "combat")
    card:Add(UI.Check(card, L["In combat"], g, s, { enableIf = On, tip = L["Off: changes made during a fight don't show."] }))
    g, s = Field(Notice, "sound")
    card:Add(UI.Dropdown(card, L["Sound"], { { "", L["None"] }, { "TELL_MESSAGE", L["Whisper"] },
        { "MAP_PING", L["Map ping"] }, { "READY_CHECK", L["Ready check"] }, { "RAID_WARNING", L["Raid warning"] } }, g, s,
        { enableIf = On, tip = L["Plays once per line."] }))
    card:Add(UI.Separator(card))
    g, s = Field(Notice, "seconds")
    card:Add(UI.Slider(card, L["Stays for"], 1, 15, 1, g, s,
        { enableIf = On, format = function(v) return v .. " s" end, tip = L["Then it fades away. A new change by the same player starts it again."] }))
    g, s = Field(Notice, "drift")
    card:Add(UI.Check(card, L["Drifts as it fades"], g, s, { enableIf = On, tip = L["Off: it fades in its place."] }))
    card:Add(UI.Separator(card))
    g, s = Field(Notice, "flash")
    card:Add(UI.Check(card, L["Light up the button"], g, s, { tip = L["The bar's button of the changed totem flashes twice, with or without the text."] }))

    card = page:Add(2, UI.Card(page.content, L["Position"]))
    g, s = Field(Notice, "place")
    card:Add(UI.Dropdown(card, L["Position"], { { "TOP", L["Above the bar"] }, { "BOTTOM", L["Below the bar"] },
        { "LEFT", L["Left of the bar"] }, { "RIGHT", L["Right of the bar"] }, { "FREE", L["Anywhere"] } }, g, s,
        { enableIf = On, tip = L["Beside the bar it follows it. Drag the sample on the screen to put it anywhere."] }))
    g, s = Field(Notice, "distance")
    card:Add(UI.Slider(card, L["Distance"], 0, 200, 1, g, s,
        { showIf = ByBar, enableIf = On, format = UI.px, tip = L["The space between the bar and the text."] }))
    PlaceSliders(card, Notice, { showIf = Free, enableIf = On })

    card = page:Add(2, UI.Card(page.content, L["Icon and text"]))
    g, s = Field(Notice, "icon")
    card:Add(UI.Slider(card, L["Icon size"], 10, 64, 1, g, s, { enableIf = On, format = UI.px, tip = L["The side of each totem in the notice. Picking a style sets it."] }))
    FontRows(card, Notice, ns.defaults.notice.color, On)
    g, s = Field(Notice, "classColor")
    card:Add(UI.Check(card, L["Name in the class color"], g, s, { enableIf = On, tip = L["Off: the name has the color of the text."] }))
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
    local card = page:Add(2, UI.Card(page.content, L["Assignments"]))
    card:Add(UI.Segmented(card, L["Style"], { { "modern", L["Modern"] }, { "classic", L["Classic"] } },
        function() return ns.db.boardStyle end, function(v)
            if v == ns.db.boardStyle then return end
            ns.db.boardStyle = v
            ns.RebuildBoard()
        end, { tip = L["Modern: the icon and name of each totem, in its element's color. Classic: a compact table of icons, with the game's own buttons."] }))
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
    win:HookScript("OnShow", Apply)
    win:HookScript("OnHide", function()
        ns.CloseList()
        Apply()
    end)
    win:AddHeaderButton(L["Assignments"], ns.ToggleBoard)
    if ns.isShaman then
        ns.AddLockButton(win)
        win:AddSection(L["BAR"])
        win:AddNav("layout", L["Layout"], BuildLayout)
        win:AddNav("visibility", L["Visibility"], BuildVisibility)
        win:AddNav("look", L["Look"], BuildLook)
        win:AddNav("texts", L["Texts"], BuildTexts)
        win:AddNav("controls", L["Controls"], BuildControls)
        win:AddNav("notice", L["Notice"], BuildNotice)
    end
    win:AddSection(L["SETTINGS"])
    win:AddNav("general", L["General"], BuildGeneral)
    if ns.isShaman then win:AddNav("profiles", L["Profiles"], BuildProfiles) end
    win:Select(ns.isShaman and "layout" or "general")
    return win
end

-- a page change starts or ends the samples
local page
UI.OnRefresh = function()
    local now = ns.WindowShown() and win.current or nil
    if now == page then return end
    page = now
    Apply()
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
