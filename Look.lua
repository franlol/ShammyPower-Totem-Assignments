-------------------------------------------------------------------------------
-- ShamyPower - A totem's icon: its parts and their style
--
-- The bar's buttons, the list and the window's cells are built with it. From
-- back to front: background, icon, cooldown sweep, border.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local UI = ns.UI

local WHITE = "Interface\\Buttons\\WHITE8X8"

function ns.CreateIcon(frame)
    local p = { frame = frame }
    p.background = frame:CreateTexture(nil, "BACKGROUND")
    p.background:SetTexture(WHITE)
    p.background:SetAllPoints()
    p.icon = frame:CreateTexture(nil, "ARTWORK")
    p.icon:SetAllPoints()
    p.cooldown = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    p.cooldown:SetAllPoints()
    p.cooldown:SetDrawBling(false)
    p.cooldown:SetDrawEdge(false)
    p.cooldown:SetHideCountdownNumbers(true)
    -- border and texts, over the sweep
    p.front = CreateFrame("Frame", nil, frame)
    p.front:SetAllPoints()
    p.front:SetFrameLevel(p.cooldown:GetFrameLevel() + 1)
    p.border = p.front:CreateTexture(nil, "ARTWORK")
    p.border:SetTexture(WHITE)
    p.border:SetPoint("CENTER")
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
