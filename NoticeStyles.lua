-------------------------------------------------------------------------------
-- ShamyPower - The notice's styles: what a line looks like
--
-- The line on the screen and the samples of the settings are the same view:
--   ns.CreateNoticeView(parent)               -> view
--   ns.PaintNotice(view, key, look, notice)   sets its content and size
-- look: the notice's settings (font, sizes, colors).
-- notice: { name, class, cleared, changes = { [element] = { old, new } } }
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local WHITE = "Interface\\Buttons\\WHITE8X8"
local NO_TOTEM = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local CROP = 0.08
local GAP, GROUP_GAP, ROW_GAP = 4, 10, 4
local PAD, STRIPE = 6, 3          -- of a card
local SMALL = 0.85                -- the second text, of the first
local CLEARED = { 0.9, 0.2, 0.2 }

-- { key, name, tip }, in the settings' order. icon, size: what picking one sets; both can be
-- changed after.
ns.noticeStyles = {
    { "card", "Card", icon = 32, size = 14,
        tip = "The new totem stands out; the one before and who changed it go small. Easy to read over anything." },
    { "name", "With name", icon = 32, size = 14, tip = "The new totem with its name, and who changed it." },
    { "sentence", "Sentence", icon = 18, size = 14, tip = "Reads like a message." },
    { "swap", "Before and after", icon = 22, size = 14, tip = "Who, and from which totem to which." },
    { "compact", "Compact", icon = 26, size = 14, tip = "The shortest: the new totem and who changed it." },
}

-------------------------------------------------------------------------------
-- Parts
-------------------------------------------------------------------------------
local function CreateText(parent)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetWordWrap(false)
    return fs
end

-- An entry: the change of one element
local function CreateEntry(view)
    local en = CreateFrame("Frame", nil, view, "BackdropTemplate")
    en:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    en.stripe = en:CreateTexture(nil, "ARTWORK")
    en.stripe:SetPoint("TOPLEFT")
    en.stripe:SetPoint("BOTTOMLEFT")
    en.stripe:SetWidth(STRIPE)
    en.old, en.new = en:CreateTexture(nil, "ARTWORK"), en:CreateTexture(nil, "ARTWORK")
    en.old:SetDesaturated(true)
    en.old:SetAlpha(0.7)
    en.text, en.sub = CreateText(en), CreateText(en)
    return en
end

function ns.CreateNoticeView(parent)
    local view = CreateFrame("Frame", nil, parent)
    view.text = CreateText(view)
    view.entries = {}
    for i = 1, #ns.ELEMENTS do view.entries[i] = CreateEntry(view) end
    return view
end

local function Clear(view)
    view.text:Hide()
    for _, en in ipairs(view.entries) do
        en:Hide()
        en:SetBackdropColor(0, 0, 0, 0)
        en:SetBackdropBorderColor(0, 0, 0, 0)
        for _, part in ipairs({ en.stripe, en.old, en.new, en.text, en.sub }) do part:Hide() end
    end
end

local function PutIcon(tex, spellID, size, x)
    tex:SetSize(size, size)
    tex:SetTexture(spellID and C_Spell.GetSpellTexture(spellID) or NO_TOTEM)
    local z = spellID and CROP or 0
    tex:SetTexCoord(z, 1 - z, z, 1 - z)
    tex:ClearAllPoints()
    tex:SetPoint("LEFT", x, 0)
    tex:Show()
end

-- Returns its width. y: from the middle of the parent
local function PutText(fs, look, text, x, y)
    ns.StyleText(fs, look)
    fs:SetText(text)
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", x, y or 0)
    fs:Show()
    return fs:GetUnboundedStringWidth()
end

local function Small(look)
    return setmetatable({ size = math.max(6, math.floor(look.size * SMALL + 0.5)) }, { __index = look })
end

local function TotemName(spellID)
    return spellID and C_Spell.GetSpellName(spellID) or L["No totem"]
end

-- A totem's icon inside a text
local function InlineIcon(spellID, size)
    return ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t"):format(C_Spell.GetSpellTexture(spellID) or NO_TOTEM, size, size)
end

-- The icon with two texts beside it, from x. Returns width and height.
local function TwoLines(en, look, change, x, second)
    local small = Small(look)
    PutIcon(en.new, change.new, look.icon, x)
    x = x + look.icon + 2 * GAP
    local w1 = PutText(en.text, look, TotemName(change.new), x, small.size / 2 + 1)
    local w2 = PutText(en.sub, small, second, x, -look.size / 2 - 1)
    return x + math.max(w1, w2), math.max(look.icon, look.size + small.size + 4)
end

local function Box(en, color)
    en:SetBackdropColor(0.06, 0.06, 0.09, 0.9)
    en:SetBackdropBorderColor(0.2, 0.2, 0.24, 1)
    en.stripe:SetColorTexture(unpack(color))
    en.stripe:Show()
end

-------------------------------------------------------------------------------
-- The styles: each paints an entry and returns its width and height
-------------------------------------------------------------------------------
local PAINT = {}

function PAINT.card(en, look, change, who, e)
    Box(en, ns.ELEMENT_LOOK[e].color)
    local second = who
    if change.old then second = L["before %s"]:format(InlineIcon(change.old, look.size)) .. "  " .. who end
    local w, h = TwoLines(en, look, change, STRIPE + PAD, second)
    return w + 2 * PAD, h + 2 * PAD
end

function PAINT.name(en, look, change, who)
    return TwoLines(en, look, change, 0, who)
end

function PAINT.sentence(en, look, change, who)
    local id = change.new or change.old
    local text = change.new and L["%s gave you %s"] or L["%s removed your %s"]
    local w = PutText(en.text, look, text:format(who, InlineIcon(id, look.icon) .. " " .. TotemName(id)), 0)
    return w, math.max(look.icon, look.size)
end

function PAINT.swap(en, look, change)
    local x = 0
    if change.old then
        PutIcon(en.old, change.old, look.icon, 0)
        x = look.icon + GAP
        x = x + PutText(en.text, look, ">", x) + GAP
    end
    PutIcon(en.new, change.new, look.icon, x)
    return x + look.icon, look.icon
end

function PAINT.compact(en, look, change)
    PutIcon(en.new, change.new, look.icon, 0)
    return look.icon, look.icon
end

-- These go in a row with one name for all: before or after them. The rest
-- go one under another.
local NAME_AT = { swap = "first", compact = "last" }

local function PaintCleared(view, key, look, who)
    local text = L["%s cleared your totems"]:format(who)
    if key ~= "card" then
        view:SetSize(PutText(view.text, look, text, 0), look.size)
        return
    end
    local en = view.entries[1]
    Box(en, CLEARED)
    local w, h = STRIPE + PAD + PutText(en.text, look, text, STRIPE + PAD) + PAD, look.size + 2 * PAD
    en:SetSize(w, h)
    en:ClearAllPoints()
    en:SetPoint("TOPLEFT")
    en:Show()
    view:SetSize(w, h)
end

function ns.PaintNotice(view, key, look, notice)
    Clear(view)
    local who = notice.name
    local class = look.classColor and RAID_CLASS_COLORS[notice.class]
    if class then who = "|c" .. class.colorStr .. who .. "|r" end
    if notice.cleared then return PaintCleared(view, key, look, who) end

    local nameAt = NAME_AT[key]
    local x = nameAt == "first" and PutText(view.text, look, who .. ":", 0) + GAP + 2 or 0
    local n, y, width, height = 0, 0, 0, look.size
    for _, e in ipairs(ns.ELEMENTS) do
        local change = notice.changes[e]
        if change then
            n = n + 1
            local en = view.entries[n]
            local w, h = PAINT[key](en, look, change, who, e)
            en:SetSize(w, h)
            en:ClearAllPoints()
            if nameAt then
                if n > 1 then x = x + (key == "swap" and GROUP_GAP or GAP) end
                en:SetPoint("LEFT", x, 0)
                x = x + w
                height = math.max(height, h)
            else
                if n > 1 then y = y + ROW_GAP end
                en:SetPoint("TOPLEFT", 0, -y)
                y = y + h
                width = math.max(width, w)
            end
            en:Show()
        end
    end
    if nameAt then
        if nameAt == "last" then x = x + GAP + 2 + PutText(view.text, look, who, x + GAP + 2) end
        view:SetSize(x, height)
        return
    end
    for i = 1, n do view.entries[i]:SetWidth(width) end
    view:SetSize(width, y)
end

-------------------------------------------------------------------------------
-- A style's sample, to fit in a tile of the settings
-------------------------------------------------------------------------------
local SAMPLE_OLD, SAMPLE_NEW = 8071, 8143   -- Stoneskin, Tremor

function ns.DrawNoticeSample(holder, key, width, height)
    local view = holder.view
    if not view then
        view = ns.CreateNoticeView(holder)
        view:SetPoint("CENTER")
        holder.view = view
    end
    local look
    for _, s in ipairs(ns.noticeStyles) do
        if s[1] == key then look = setmetatable({ icon = s.icon, size = s.size }, { __index = ns.P.notice }) end
    end
    ns.PaintNotice(view, key, look, { name = UnitName("player"), class = "SHAMAN",
        changes = { [EARTH_TOTEM_SLOT] = { old = SAMPLE_OLD, new = SAMPLE_NEW } } })
    view:SetScale(math.min(1, width / view:GetWidth(), height / view:GetHeight()))
end
