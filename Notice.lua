-------------------------------------------------------------------------------
-- ShamyPower - The notice: who changed the player's totems, and from which to
-- which, in a text that floats by the bar (or anywhere) and fades away
--
-- A line per player who changes them. More changes by the same one while
-- their line shows go on it, and a totem that ends as it was leaves it.
-- It is no part of the secure bar, so it works in combat too.
-- While its settings page is open a sample line stays, to style it and to
-- drag it anywhere.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local UI = ns.UI

local FADE_IN, FADE_OUT, DRIFT = 0.2, 0.8, 24
local GAP, GROUP_GAP, LINE_GAP = 4, 10, 4
local CROP = 0.08
local NO_TOTEM = "Interface\\RaidFrame\\ReadyCheck-NotReady"
local SAMPLE = {}   -- the sample's author

-- By place: the line's point, the bar's, the direction away from it, and
-- the way the lines go one after another
local PLACES = {
    TOP    = { "BOTTOM", "TOP",     0,  1, stack =  1 },
    BOTTOM = { "TOP",    "BOTTOM",  0, -1, stack = -1 },
    LEFT   = { "RIGHT",  "LEFT",   -1,  0, stack = -1 },
    RIGHT  = { "LEFT",   "RIGHT",   1,  0, stack = -1 },
}

local lines = {}   -- those that show, the oldest first
local spare = {}   -- hidden, to use again

-------------------------------------------------------------------------------
-- A line
-------------------------------------------------------------------------------
local PlaceLines

-- Dropped somewhere, the lines start from there. The sample can be below
-- others, so what it is moved down by is taken out.
local function StopDrag(line)
    if not line.moving then return end
    line.moving = false
    line:StopMovingOrSizing()
    if line:GetLeft() == line.fromLeft and line:GetTop() == line.fromTop then return PlaceLines() end
    local x, y = line:GetCenter()
    local cx, cy = UIParent:GetCenter()
    local db = ns.P.notice
    for i, other in ipairs(lines) do
        if other == line then y = y + (i - 1) * (line:GetHeight() + LINE_GAP) end
    end
    db.place, db.x, db.y = "FREE", math.floor(x - cx + 0.5), math.floor(y - cy + 0.5)
    PlaceLines()
    UI.RefreshAll()
end

local function CreateLine()
    local line = CreateFrame("Frame", nil, UIParent)
    line:SetFrameStrata("HIGH")
    line:SetMovable(true)
    line:SetClampedToScreen(true)
    line:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        line.fromLeft, line.fromTop = line:GetLeft(), line:GetTop()
        line.moving = true
        line:StartMoving()
    end)
    line:SetScript("OnMouseUp", StopDrag)
    line.text = line:CreateFontString(nil, "OVERLAY")
    line.text:SetPoint("LEFT")
    line.text:SetWordWrap(false)
    line.pairs = {}
    for i = 1, #ns.ELEMENTS do
        local p = { old = line:CreateTexture(nil, "ARTWORK"), new = line:CreateTexture(nil, "ARTWORK"),
            arrow = line:CreateFontString(nil, "OVERLAY") }
        p.old:SetDesaturated(true)
        p.old:SetAlpha(0.7)
        line.pairs[i] = p
    end

    local show = line:CreateAnimationGroup()
    local function Alpha(order, from, to)
        local a = show:CreateAnimation("Alpha")
        a:SetOrder(order)
        a:SetFromAlpha(from)
        a:SetToAlpha(to)
        return a
    end
    Alpha(1, 0, 1):SetDuration(FADE_IN)
    line.hold = Alpha(2, 1, 1)
    Alpha(3, 1, 0):SetDuration(FADE_OUT)
    line.drift = show:CreateAnimation("Translation")
    line.drift:SetOrder(3)
    line.drift:SetDuration(FADE_OUT)
    line.drift:SetSmoothing("IN")
    line.show = show
    show:SetScript("OnFinished", function()
        ns.EndNotice(line)
        ns.RefreshNotice()
    end)
    return line
end

local function SetIcon(tex, spellID, size)
    tex:SetSize(size, size)
    tex:SetTexture(spellID and C_Spell.GetSpellTexture(spellID) or NO_TOTEM)
    local z = spellID and CROP or 0
    tex:SetTexCoord(z, 1 - z, z, 1 - z)
end

-- "Name:" and old > new for each element; one text when they took them all
local function PaintLine(line)
    local db = ns.P.notice
    local name = line.name
    local class = db.classColor and RAID_CLASS_COLORS[line.class]
    if class then name = "|c" .. class.colorStr .. name .. "|r" end
    ns.StyleText(line.text, db)
    line.text:SetText(line.cleared and L["%s cleared your totems"]:format(name) or name .. ":")
    local width = line.text:GetUnboundedStringWidth()
    local n = 0
    for _, e in ipairs(ns.ELEMENTS) do
        local change = line.changes[e]
        if change and not line.cleared then
            n = n + 1
            local p = line.pairs[n]
            width = width + (n == 1 and GAP + 2 or GROUP_GAP)
            local from = db.showOld and change.old ~= nil
            p.old:SetShown(from)
            p.arrow:SetShown(from)
            if from then
                SetIcon(p.old, change.old, db.icon)
                p.old:ClearAllPoints()
                p.old:SetPoint("LEFT", width, 0)
                ns.StyleText(p.arrow, db)
                p.arrow:SetText(">")
                p.arrow:ClearAllPoints()
                p.arrow:SetPoint("LEFT", width + db.icon + GAP, 0)
                width = width + db.icon + 2 * GAP + p.arrow:GetUnboundedStringWidth()
            end
            SetIcon(p.new, change.new, db.icon)
            p.new:ClearAllPoints()
            p.new:SetPoint("LEFT", width, 0)
            p.new:Show()
            width = width + db.icon
        end
    end
    for i = n + 1, #line.pairs do
        local p = line.pairs[i]
        p.old:Hide()
        p.arrow:Hide()
        p.new:Hide()
    end
    line:SetSize(width, math.max(db.icon, db.size))
end

function PlaceLines()
    local db = ns.P.notice
    local at = PLACES[db.place]
    for i, line in ipairs(lines) do
        local offset = (i - 1) * (line:GetHeight() + LINE_GAP) * (at and at.stack or -1)
        if not line.moving then
            line:ClearAllPoints()
            if at then
                line:SetPoint(at[1], ShamyPowerBar, at[2], at[3] * db.distance, at[4] * db.distance + offset)
            else
                line:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y + offset)
            end
        end
    end
end

local function Play(line)
    local db = ns.P.notice
    line.show:Stop()
    line.hold:SetDuration(db.seconds)
    line.drift:SetOffset(0, db.drift and (db.place == "BOTTOM" and -DRIFT or DRIFT) or 0)
    line.show:Play()
end

-------------------------------------------------------------------------------
-- The lines
-------------------------------------------------------------------------------
local function LineOf(author)
    for i, line in ipairs(lines) do
        if line.author == author then return line, i end
    end
end

local function OpenLine(author, name, class)
    local line = LineOf(author)
    if line then return line end
    line = table.remove(spare) or CreateLine()
    line.author, line.name, line.class = author, name, class
    line.changes, line.cleared = {}, false
    line:EnableMouse(author == SAMPLE)
    lines[#lines + 1] = line
    line:Show()
    return line
end

function ns.EndNotice(line)
    local _, i = LineOf(line.author)
    if not i then return end
    if line.moving then
        line.moving = false
        line:StopMovingOrSizing()
    end
    table.remove(lines, i)
    line.show:Stop()
    line:Hide()
    spare[#spare + 1] = line
    PlaceLines()
end

-- They took every totem the player had, and more than one
local function IsCleared(line)
    local n = 0
    for _, e in ipairs(ns.ELEMENTS) do
        if ns.Assigned(ns.myGUID, e) then return false end
        if line.changes[e] then n = n + 1 end
    end
    return n > 1
end

-- Another player changed the player's totem of an element (nil: none)
function ns.NoticeChange(author, e, old, new)
    local db = ns.P.notice
    if db.flash then ns.FlashButton(e) end
    if not db.show or (InCombatLockdown() and not db.combat) then return end
    local name, class = ns.Member(author)
    local fresh = not LineOf(author)
    local line = OpenLine(author, name, class)
    local change = line.changes[e]
    if change then change.new = new else line.changes[e] = { old = old, new = new } end
    change = line.changes[e]
    if change.old == change.new then line.changes[e] = nil end
    if not next(line.changes) then return ns.EndNotice(line) end
    line.cleared = IsCleared(line)
    PaintLine(line)
    PlaceLines()
    Play(line)
    if fresh then ns.PlayNoticeSound() end
end

function ns.PlayNoticeSound()
    local kit = SOUNDKIT[ns.P.notice.sound]
    if kit then PlaySound(kit) end
end

-------------------------------------------------------------------------------
-- The sample
-------------------------------------------------------------------------------
-- The first two elements the player knows totems of, with other totems
local function FillSample(line)
    local known = ns.GetState(ns.myGUID).known
    local n = 0
    for _, e in ipairs(ns.ELEMENTS) do
        if n < 2 and known[e][1] then
            n = n + 1
            line.changes[e] = { old = known[e][1], new = known[e][2] }
        end
    end
end

local function OpenSample()
    local line = OpenLine(SAMPLE, UnitName("player"), "SHAMAN")
    FillSample(line)
    PaintLine(line)
    return line
end

-- After a setting or the open page changes
function ns.RefreshNotice()
    if not ShamyPowerBar then return end
    local sample = LineOf(SAMPLE)
    if ns.StylingNotice() and ns.P.notice.show then
        sample = OpenSample()
        sample.show:Stop()
    elseif sample then
        ns.EndNotice(sample)
    end
    for _, line in ipairs(lines) do PaintLine(line) end
    PlaceLines()
end

-- The sample as a real one, with its sound; then it stays again
function ns.TryNotice()
    Play(OpenSample())
    PlaceLines()
    ns.PlayNoticeSound()
    if ns.P.notice.flash then ns.FlashButton(ns.ELEMENTS[1]) end
end
