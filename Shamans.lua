-------------------------------------------------------------------------------
-- ShamyPower - The shamans of the group, the totems they know and the totem
-- each one is assigned per element
--
-- An element is its totem slot (1 fire, 2 earth, 3 water, 4 air). A totem is
-- a spell ID; ranks of one totem share their name, so a totem assigned at
-- one rank is the shaman's own rank of it.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

ns.ELEMENTS = { EARTH_TOTEM_SLOT, FIRE_TOTEM_SLOT, WATER_TOTEM_SLOT, AIR_TOTEM_SLOT }   -- in the order shown

local NAMES = {
    [FIRE_TOTEM_SLOT] = "Fire", [EARTH_TOTEM_SLOT] = "Earth",
    [WATER_TOTEM_SLOT] = "Water", [AIR_TOTEM_SLOT] = "Air",
}
function ns.ElementName(e) return L[NAMES[e]] end

-- What is known of each shaman with the addon, the player included:
-- states[guid] = { known = { [element] = { spellID, ... } },
--                  assigned = { [element] = spellID }, free = bool }
local states = {}

local function State(guid)
    local st = states[guid]
    if not st then
        st = { known = { {}, {}, {}, {} }, assigned = {}, free = false }
        states[guid] = st
    end
    return st
end

-------------------------------------------------------------------------------
-- The group
-------------------------------------------------------------------------------
local units = {}   -- [guid] = unit, everyone in the group
local shamans = {}

local function AddMember(unit, subgroup)
    local guid = UnitGUID(unit)
    if not guid then return end
    units[guid] = unit
    if select(2, UnitClass(unit)) == "SHAMAN" then
        shamans[#shamans + 1] = { guid = guid, name = UnitName(unit) or "?", subgroup = subgroup }
    end
end

function ns.BuildRoster()
    wipe(units)
    wipe(shamans)
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            AddMember("raid" .. i, select(3, GetRaidRosterInfo(i)) or 1)
        end
    else
        AddMember("player", 1)
        for i = 1, GetNumSubgroupMembers() do AddMember("party" .. i, 1) end
    end
    table.sort(shamans, function(a, b)
        if a.subgroup ~= b.subgroup then return a.subgroup < b.subgroup end
        if a.name ~= b.name then return a.name < b.name end
        return a.guid < b.guid
    end)
end

-- { guid, name, subgroup, known (nil: without the addon) }, by subgroup
function ns.Shamans()
    for _, s in ipairs(shamans) do
        s.known = states[s.guid] and states[s.guid].known
    end
    return shamans
end

function ns.InGroupWithMe(guid) return units[guid] ~= nil end

-- Out of the group nobody else's state is kept up to date
function ns.ForgetOthers()
    for guid in pairs(states) do
        if guid ~= ns.myGUID then states[guid] = nil end
    end
end

-------------------------------------------------------------------------------
-- Assignments
-------------------------------------------------------------------------------
-- The position in a shaman's list of the totem spellID is a rank of
local function IndexOf(list, spellID)
    if not spellID then return nil end
    local name = C_Spell.GetSpellName(spellID)
    for i, id in ipairs(list) do
        if id == spellID or (name and C_Spell.GetSpellName(id) == name) then return i end
    end
end

-- The assigned totem, in the rank the shaman knows; nil when there is none
-- or it is not known (another talent build)
function ns.Assigned(guid, e)
    local st = states[guid]
    if not st then return nil end
    return st.known[e][IndexOf(st.known[e], st.assigned[e])]
end

-- A group leader or assistant assigns anyone; others only themselves and
-- those who let everyone do it
function ns.MayAssign(author, guid)
    if author == guid then return true end
    local unit, st = units[author], states[guid]
    if not (unit and st and units[guid]) then return false end
    return st.free or UnitIsGroupLeader(unit) or UnitIsGroupAssistant(unit)
end

-- No messages get out in a boss fight, so then only one's own can change
function ns.CanAssign(guid)
    if not states[guid] then return false end
    return guid == ns.myGUID or (not ns.InEncounter() and ns.MayAssign(ns.myGUID, guid))
end

function ns.SetAssigned(guid, e, spellID)
    State(guid).assigned[e] = spellID
end

local function Assign(guid, e, spellID)
    ns.SetAssigned(guid, e, spellID)
    if guid == ns.myGUID then ns.SendState(e) else ns.SendAssign(guid, e, spellID) end
    ns.Refresh()
end

-- The next (dir 1) or previous (-1) totem the shaman knows; none is one of
-- the steps
function ns.Cycle(guid, e, dir)
    if not ns.CanAssign(guid) then return end
    local list = states[guid].known[e]
    local i = IndexOf(list, states[guid].assigned[e]) or 0
    Assign(guid, e, list[(i + dir) % (#list + 1)])
end

function ns.Clear(guid, e)
    if ns.CanAssign(guid) then Assign(guid, e, nil) end
end

-- Other shamans of the same subgroup with the same totem
function ns.SameTotem(guid, e)
    local mine = ns.Assigned(guid, e)
    local names, subgroup = {}, nil
    if not mine then return names end
    for _, s in ipairs(shamans) do
        if s.guid == guid then subgroup = s.subgroup end
    end
    for _, s in ipairs(shamans) do
        local id = s.guid ~= guid and s.subgroup == subgroup and ns.Assigned(s.guid, e)
        if id and C_Spell.GetSpellName(id) == C_Spell.GetSpellName(mine) then names[#names + 1] = s.name end
    end
    return names
end

-------------------------------------------------------------------------------
-- State of a shaman, as the messages carry it
-------------------------------------------------------------------------------
function ns.GetState(guid) return states[guid] end

function ns.SetState(guid, e, free, assigned, known)
    local st = State(guid)
    st.free = free
    st.assigned[e] = assigned
    st.known[e] = known
end

-------------------------------------------------------------------------------
-- The player's own
-------------------------------------------------------------------------------
function ns.IsFree() return states[ns.myGUID].free end

function ns.SetFree(on)
    states[ns.myGUID].free = on
    ns.db.chars[ns.myGUID].free = on
    for _, e in ipairs(ns.ELEMENTS) do ns.SendState(e) end
end

local function ScanKnown()
    local st = states[ns.myGUID]
    local changed = false
    for _, e in ipairs(ns.ELEMENTS) do
        local list = { GetMultiCastTotemSpells(e) }
        if table.concat(list, ",") ~= table.concat(st.known[e], ",") then
            st.known[e] = list
            ns.SendState(e)
            changed = true
        end
    end
    if changed then ns.Refresh() end
end

ns.OnLogin(function()
    ns.BuildRoster()
    if not ns.isShaman then return end
    local chars = ns.db.chars
    chars[ns.myGUID] = chars[ns.myGUID] or { assigned = {}, free = false }
    local st = State(ns.myGUID)
    st.assigned = chars[ns.myGUID].assigned   -- the saved table itself: every change is kept
    st.free = chars[ns.myGUID].free
    ScanKnown()
    ns.On("SPELLS_CHANGED", ScanKnown)
    ns.On("UPDATE_MULTI_CAST_ACTIONBAR", ScanKnown)
end)
