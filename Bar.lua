-------------------------------------------------------------------------------
-- ShamyPower - The bar: the player's assigned totems, one button per element
--
-- Left click casts. Right click opens the window. The wheel changes the
-- totem, out of combat. The border says how the element is:
--   green   the assigned totem is placed
--   yellow  another totem is
--   red     none is
-- The buttons are secure: what they cast, their size and their place change
-- out of combat only, and what changed in combat is applied after it.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local GAP = 4
local GREEN, YELLOW, RED = { 0.2, 0.9, 0.3, 1 }, { 1, 0.8, 0.1, 1 }, { 0.9, 0.2, 0.2, 1 }
local EMPTY = { 0.3, 0.3, 0.35, 1 }

local bar
local buttons = {}   -- [element] = button
local stale = false

-------------------------------------------------------------------------------
-- What is placed
-------------------------------------------------------------------------------
-- The name of the player's totem in a slot ("Searing Totem VI"), or nil.
-- The totem functions hide the name in combat; the tooltip doesn't.
function ns.PlacedTotem(e)
    local data = C_TooltipInfo.GetTotem(e)
    local text = data and data.lines[1] and data.lines[1].leftText
    if text == nil or issecretvalue(text) or text == "" then return nil end
    return text
end

local function PaintState(b)
    local placed = ns.PlacedTotem(b.element)
    local color = EMPTY
    if b.spellID then
        local name = C_Spell.GetSpellName(b.spellID)
        -- a placed totem's name is followed by its rank
        if not placed then color = RED
        elseif placed == name or placed:sub(1, #name + 1) == name .. " " then color = GREEN
        else color = YELLOW end
    end
    b:SetBackdropBorderColor(unpack(color))
    local duration = placed and GetTotemDuration(b.element)
    if duration then b.cooldown:SetCooldownFromDurationObject(duration) else b.cooldown:Clear() end
end

-------------------------------------------------------------------------------
-- Buttons
-------------------------------------------------------------------------------
-- The tooltip of an assignment, here and in the window
function ns.ShowTotemTooltip(owner, guid, e)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local id = ns.Assigned(guid, e)
    if id then GameTooltip:SetSpellByID(id) else GameTooltip:SetText(ns.ElementName(e), 1, 1, 1) end
    local same = ns.SameTotem(guid, e)
    if #same > 0 then
        GameTooltip:AddLine(L["Same totem in this group: %s"]:format(table.concat(same, ", ")), 1, 0.8, 0.1, true)
    end
end

local function CreateButton(e)
    local b = CreateFrame("Button", "ShamyPowerButton" .. e, bar, "SecureActionButtonTemplate,BackdropTemplate")
    b.element = e
    ns.UI.Backdrop(b, { 0.05, 0.05, 0.07, 0.8 }, EMPTY)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints(b.icon)
    b.cooldown:SetReverse(true)
    b.cooldown:SetDrawBling(false)
    b.cooldown:SetDrawEdge(false)

    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetAttribute("type1", "spell")
    b:HookScript("OnClick", function(_, button, down)
        if button == "RightButton" and not down then ns.ToggleWindow() end
    end)
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(self, delta)
        if InCombatLockdown() then return end
        ns.Cycle(ns.myGUID, e, -delta)
        ns.ShowTotemTooltip(self, ns.myGUID, e)
        GameTooltip:Show()
    end)
    b:SetScript("OnEnter", function(self)
        ns.ShowTotemTooltip(self, ns.myGUID, e)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-------------------------------------------------------------------------------
-- The bar
-------------------------------------------------------------------------------
function ns.BarSize()
    local size = ns.db.bar.size
    return size * #ns.ELEMENTS + GAP * (#ns.ELEMENTS - 1), size
end

function ns.UpdateBar()
    if not bar then return end
    if InCombatLockdown() then
        stale = true
        return
    end
    stale = false
    local db = ns.db.bar
    bar:SetSize(ns.BarSize())
    bar:ClearAllPoints()
    bar:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y)
    bar:SetShown(db.alone or IsInGroup())
    for i, e in ipairs(ns.ELEMENTS) do
        local b = buttons[e]
        b:SetSize(db.size, db.size)
        b:SetPoint("LEFT", (i - 1) * (db.size + GAP), 0)
        b.spellID = ns.Assigned(ns.myGUID, e)
        b:SetAttribute("spell", b.spellID)
        b.icon:SetTexture(b.spellID and C_Spell.GetSpellTexture(b.spellID))
        PaintState(b)
    end
end

ns.OnLogin(function()
    if not ns.isShaman then return end
    bar = CreateFrame("Frame", "ShamyPowerBar", UIParent)
    for _, e in ipairs(ns.ELEMENTS) do buttons[e] = CreateButton(e) end
    ns.UpdateBar()
    ns.On("PLAYER_TOTEM_UPDATE", function()
        for _, b in pairs(buttons) do PaintState(b) end
    end)
    ns.On("PLAYER_REGEN_ENABLED", function()
        if stale then ns.UpdateBar() end
    end)
end)
