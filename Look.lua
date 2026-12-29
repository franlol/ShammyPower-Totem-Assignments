-------------------------------------------------------------------------------
-- ShammyPower - What the bar, the list and the assignments window share: the
-- elements' colors, the classic frame, a totem's icon and its tooltip
--
-- An icon, from back to front: background, icon, border, cooldown sweep (it
-- stays inside the border) with the time left, and the front: other texts.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local UI = ns.UI

local WHITE = "Interface\\Buttons\\WHITE8X8"

ns.ELEMENT_LOOK = {
    [EARTH_TOTEM_SLOT] = { color = { 0.62, 0.82, 0.32 }, icon = "Interface\\Icons\\INV_Elemental_Primal_Earth" },
    [FIRE_TOTEM_SLOT] = { color = { 1, 0.45, 0.2 }, icon = "Interface\\Icons\\INV_Elemental_Primal_Fire" },
    [WATER_TOTEM_SLOT] = { color = { 0.25, 0.65, 1 }, icon = "Interface\\Icons\\INV_Elemental_Primal_Water" },
    [AIR_TOTEM_SLOT] = { color = { 0.74, 0.64, 1 }, icon = "Interface\\Icons\\INV_Elemental_Primal_Air" },
}
ns.SHARED_COLOR = { 1, 0.8, 0.1 }   -- a totem two shamans of a group have

ns.boardStyles = {}                 -- the assignments window's, by key: see Board.lua

-------------------------------------------------------------------------------
-- The classic style's frame: the game's tooltip border over black, at an
-- opacity
-------------------------------------------------------------------------------
function ns.ClassicBorderColor(frame, light)
    frame:SetBackdropBorderColor(0.7 * light, 0.7 * light, 0.7 * light, 1)
end

function ns.ClassicBackdrop(frame, opacity, edgeSize)
    edgeSize = edgeSize or 8
    local inset = edgeSize / 4
    frame:SetBackdrop({ bgFile = WHITE,
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = edgeSize,
        insets = { left = inset, right = inset, top = inset, bottom = inset } })
    frame:SetBackdropColor(0, 0, 0, opacity)
    ns.ClassicBorderColor(frame, 1)
end

-------------------------------------------------------------------------------
-- The button that locks and unlocks the bar. It says what a click does.
-------------------------------------------------------------------------------
function ns.LockText() return ns.P.bar.locked and L["Unlock"] or L["Lock"] end

function ns.AddLockTip(button)
    UI.Tip(button, L["Move the bar"], L["Unlocked, drag the bar by its buttons whenever you want, in combat too: there it moves when you let go. Also /shammy lock."])
end

-- In a flat window's title bar, lit while unlocked
function ns.AddLockButton(win)
    local b = win:AddHeaderButton(ns.LockText(), ns.ToggleLock, function() return not ns.P.bar.locked end)
    ns.AddLockTip(b)
    local Light = b.Refresh
    b.Refresh = function()
        Light()
        b.text:SetText(ns.LockText())
    end
    return b
end

-------------------------------------------------------------------------------
-- Icons
-------------------------------------------------------------------------------
function ns.CreateIcon(frame)
    local p = { frame = frame }
    p.background = frame:CreateTexture(nil, "BACKGROUND")
    p.background:SetTexture(WHITE)
    p.background:SetAllPoints()
    p.icon = frame:CreateTexture(nil, "ARTWORK")
    p.icon:SetAllPoints()
    p.border = frame:CreateTexture(nil, "OVERLAY")
    p.border:SetTexture(WHITE)
    p.border:SetPoint("CENTER")
    p.cooldown = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    p.cooldown:SetDrawBling(false)
    p.cooldown:SetDrawEdge(false)
    p.cooldown:SetHideCountdownNumbers(true)
    p.front = CreateFrame("Frame", nil, frame)
    p.front:SetAllPoints()
    p.front:SetFrameLevel(p.cooldown:GetFrameLevel() + 1)
    return p
end

-- The parts at a size, with the shape of the profile's bar
function ns.StyleIcon(p, size)
    local db = ns.P.bar
    local shape = UI.Rounded(db.corners)
    local z = db.zoom / 100
    p.icon:SetTexCoord(z, 1 - z, z, 1 - z)
    UI.SetShapeMask(p.icon, shape)
    UI.SetShapeMask(p.background, shape)
    p.background:SetVertexColor(ns.RGBA(db.background))
    local inset = math.min(db.border, size / 2 - 1)
    p.cooldown:ClearAllPoints()
    p.cooldown:SetPoint("TOPLEFT", inset, -inset)
    p.cooldown:SetPoint("BOTTOMRIGHT", -inset, inset)
    p.cooldown:SetSwipeTexture(UI.GetShape(shape).mask)
    p.cooldown:SetSwipeColor(0, 0, 0, db.sweepAlpha / 100)
    p.border:SetSize(size, size)
    p.border:SetShown(db.border > 0)
    if db.border > 0 then UI.SetShapeRing(p.border, shape, db.border) end
end

function ns.RGBA(c) return c.r, c.g, c.b, c.a or 1 end

function ns.SetIcon(p, spellID)
    p.icon:SetTexture(spellID and C_Spell.GetSpellTexture(spellID))
end

-- A font string or font object, from a text's settings
function ns.StyleText(fs, t)
    UI.SetFontFile(fs, t.font, t.size, t.outline)
    fs:SetTextColor(ns.RGBA(t.color))
end

-------------------------------------------------------------------------------
-- Tooltip of a totem (nil: none) of a shaman; the caller shows it
-------------------------------------------------------------------------------
function ns.SetTotemTooltip(owner, guid, e, spellID)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if not spellID then
        GameTooltip:SetText(ns.ElementName(e), 1, 1, 1)
        GameTooltip:AddLine(L["No totem"], 0.65, 0.65, 0.65)
        return
    end
    GameTooltip:SetSpellByID(spellID)
    local others = ns.OthersWith(guid, e, spellID)
    if #others > 0 then
        GameTooltip:AddLine(L["Same totem in this group: %s"]:format(table.concat(others, ", ")), 1, 0.8, 0.1, true)
    end
end
