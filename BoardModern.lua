-------------------------------------------------------------------------------
-- ShammyPower - The assignments window's modern style: flat, each column in
-- its element's color, icon and name in every cell. A change lights up.
-- What a style has: see Board.lua.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local UI = ns.UI
local T = UI.theme

local MARGIN, NAME_W = 16, 140
local CELL_W, FACE = 142, 32
local TOP, TITLE_H, FOOTER = 41, 54, 48   -- title bar, element titles, actions
local ROUND = 20                          -- % of the icons' corners

local style = {
    margin = MARGIN, nameWidth = NAME_W,
    cellWidth = CELL_W, cellHeight = 40, cellGap = 8,
    rowHeight = 48, groupHeight = 20, emptyHeight = 70,
    top = TOP, titleHeight = TITLE_H, footer = FOOTER, checkHeight = 0,
    list = { size = FACE, width = CELL_W - 8, offset = 2 },
}
ns.boardStyles.modern = style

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
function style.CreateCell(c)
    local color = ns.ELEMENT_LOOK[c.element].color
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
end

function style.PaintCell(c, id, known, shared)
    local look = ns.ELEMENT_LOOK[c.element]
    local r, g, b = unpack(look.color)
    local hover = c.over and c.open
    local edge = hover and 1 or id and 0.45 or 0.22
    c:SetBackdropBorderColor(r * edge, g * edge, b * edge, 1)
    Fade(c.wash, "HORIZONTAL", look.color, hover and 0.42 or 0.26, 0.02)
    c.wash:SetShown(id ~= nil or hover)
    c.face.light:SetShown(id ~= nil)
    c.face.light:SetVertexColor(r, g, b, hover and 0.75 or 0.45)
    c.face.icon:SetTexture(id and C_Spell.GetSpellTexture(id) or look.icon)
    c.face.icon:SetDesaturated(not id)
    c.face.icon:SetAlpha(id and 1 or 0.22)
    local ring = shared and ns.SHARED_COLOR or look.color
    c.face.ring:SetVertexColor(ring[1], ring[2], ring[3], id and 0.9 or 0.25)
    c.name:SetText(id and C_Spell.GetSpellName(id) or known and L["No totem"] or L["Not learned"])
    c.name:SetTextColor(unpack(id and T.text or T.disabled))
end

function style.LightCell(c, id)
    c.flash:Stop()
    c.flash:Play()
    if id then
        c.pop:Stop()
        c.pop:Play()
    end
end

-------------------------------------------------------------------------------
-- Rows
-------------------------------------------------------------------------------
function style.CreateRow(row, i)
    row.mine = row:CreateTexture(nil, "BACKGROUND")
    row.mine:SetPoint("TOPLEFT", 1, 0)
    row.mine:SetPoint("BOTTOMLEFT", 1, 0)
    row.mine:SetWidth(MARGIN + NAME_W)
    Fade(row.mine, "HORIZONTAL", T.accent, 0.3, 0)
    row.name = UI.Text(row, "", T.titleFont)
    row.name:SetTextColor(RAID_CLASS_COLORS.SHAMAN:GetRGB())
    row.note = UI.Text(row, "", T.labelFont, T.muted)
    row.lock = row:CreateTexture(nil, "ARTWORK")
    row.lock:SetAtlas("talents-lock-c60")
    row.lock:SetSize(8, 11)
    row.lock:SetPoint("RIGHT", row, "LEFT", MARGIN - 3, 0)
    row.group = UI.Text(row, "", T.labelFont, T.dim)
    -- the rows come in one after another
    row.enter = row:CreateAnimationGroup()
    AddAlpha(row.enter, 1, 0, 0, 0.04 * i)
    AddAlpha(row.enter, 2, 0, 1, 0.22)
end

-- A row the player may not assign has a lock and is dimmer
function style.PaintRow(row, s)
    local locked = s.known ~= nil and not ns.CanAssign(s.guid)
    row.lock:SetShown(locked)
    row.name:SetAlpha(s.known and 1 or 0.45)
    for _, c in ipairs(row.cells) do c:SetAlpha(locked and 0.6 or 1) end
end

function style.EnterRow(row)
    row.enter:Stop()
    row.enter:Play()
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
function style.CreateWindow(name, width)
    local win = UI.Window({ name = name, title = "ShammyPower", version = ns.version,
        width = width, height = 300, navWidth = 0, status = false })
    win:AddHeaderButton(L["Settings"], ns.ToggleSettings)
    win.empty = UI.Text(win, "", T.titleFont, T.muted)
    local line = win:CreateTexture(nil, "ARTWORK")
    line:SetPoint("BOTTOMLEFT", 1, FOOTER)
    line:SetPoint("BOTTOMRIGHT", -1, FOOTER)
    line:SetHeight(1)
    line:SetColorTexture(unpack(T.border))
    return win
end

function style.CreateTitle(win, e, x)
    local look = ns.ELEMENT_LOOK[e]
    local color = look.color
    -- a column of light falls from the title
    local beam = win:CreateTexture(nil, "BORDER")
    beam:SetPoint("TOPLEFT", x, -TOP)
    beam:SetPoint("BOTTOMLEFT", x, FOOTER)
    beam:SetWidth(CELL_W)
    Fade(beam, "VERTICAL", color, 0, 0.2)
    local face = CreateFace(win, 30)
    face:SetPoint("LEFT", win, "TOPLEFT", x + 9, -TOP - TITLE_H / 2)
    face.icon:SetTexture(look.icon)
    face.light:SetVertexColor(color[1], color[2], color[3], 0.8)
    face.ring:SetVertexColor(color[1], color[2], color[3], 1)
    local breath = face.light:CreateAnimationGroup()
    breath:SetLooping("BOUNCE")
    AddAlpha(breath, 1, 1, 0.35, 1.8):SetSmoothing("IN_OUT")
    breath:Play()
    local name = UI.Text(win, ns.ElementName(e), T.titleFont, color)
    name:SetPoint("LEFT", face, "RIGHT", 10, 0)
end

local BUTTON_STYLE = { report = "accent", clear = "danger" }

function style.CreateActions(win, actions)
    local x = -MARGIN
    for _, a in ipairs(actions) do
        local b = UI.Button(win, a.text, 110, 26, a.run, BUTTON_STYLE[a.key])
        b:SetPoint("BOTTOMRIGHT", x, 11)
        x = x - 118
        win[a.key] = b
    end
end

style.CreateLock = ns.AddLockButton

function style.CreateCheck(win, label, get, set, tip)
    local check = UI.Check(win, label, get, set, { tip = tip })
    check:SetPoint("BOTTOMLEFT", MARGIN, 15)
    check:SetWidth(230)
    check.OnWidth(230)
    return check
end
