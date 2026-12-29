-------------------------------------------------------------------------------
-- ShammyPower - Messages between players with the addon
--
--   Q1                                       everyone sends their state
--   K1;guid;element;free;assigned;id,id,...  a shaman's own state for one
--                                            element (assigned 0: none)
--   A1;author;guid;element;id                author assigns a totem to guid
--   C1;author                                the leader or an assistant clears all
--
-- A shaman's own K1 is the truth about them; it answers every A1 and C1 for
-- them. What is to be sent waits in an outbox, one message per subject, so fast
-- changes go out as one and what the game refuses (a boss fight, too many
-- messages) goes out later. It goes out in order: a clear must not undo
-- what was assigned after it.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local PREFIX = "ShammyPower"
local DELAY = 0.5   -- changes in this time go out together
local RETRY = 2

function ns.InEncounter()
    return C_InstanceEncounter.IsEncounterInProgress()
end

-------------------------------------------------------------------------------
-- Sending
-------------------------------------------------------------------------------
local outbox = {}   -- { subject, message }, the oldest first
local waiting = false

function ns.Channel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
end

local Flush

local function FlushIn(seconds)
    if waiting then return end
    waiting = true
    C_Timer.After(seconds, function()
        waiting = false
        Flush()
    end)
end

function Flush()
    local channel = ns.Channel()
    if not channel then
        wipe(outbox)
        return
    end
    if not ns.InEncounter() then
        while outbox[1] do
            ns.lastSend = C_ChatInfo.SendAddonMessage(PREFIX, outbox[1][2], channel)
            if ns.lastSend ~= Enum.SendAddonMessageResult.Success then break end
            table.remove(outbox, 1)
        end
    end
    if outbox[1] then FlushIn(RETRY) end
end

-- Forgets what waits under the subjects that start with a text
local function Drop(start)
    for i = #outbox, 1, -1 do
        if outbox[i][1]:sub(1, #start) == start then table.remove(outbox, i) end
    end
end

local function Post(subject, msg)
    if not IsInGroup() then return end
    Drop(subject)
    outbox[#outbox + 1] = { subject, msg }
    FlushIn(DELAY)
end

function ns.SendState(e)
    local st = ns.GetState(ns.myGUID)
    Post("state" .. e, ("K1;%s;%d;%d;%d;%s"):format(ns.myGUID, e, st.free and 1 or 0,
        ns.Assigned(ns.myGUID, e) or 0, table.concat(st.known[e], ",")))
end

function ns.SendAssign(guid, e, spellID)
    Post("assign" .. guid .. e, ("A1;%s;%s;%d;%d"):format(ns.myGUID, guid, e, spellID or 0))
end

function ns.SendClear()
    Drop("assign")
    Post("clear", "C1;" .. ns.myGUID)
end

local function SendAll()
    if not ns.isShaman then return end
    for _, e in ipairs(ns.ELEMENTS) do ns.SendState(e) end
end

function ns.AskAll()
    Post("ask", "Q1")
    SendAll()
end

-- The assignments in the group's chat, a line per shaman; false: not allowed
function ns.Report()
    if not ns.IsLead(ns.myGUID) or C_ChatInfo.InChatMessagingLockdown() then return false end
    local channel = ns.Channel()
    C_ChatInfo.SendChatMessage(L["ShammyPower: totem assignments"], channel)
    for _, s in ipairs(ns.Shamans()) do
        if s.known then
            local names = {}
            for _, e in ipairs(ns.ELEMENTS) do
                local id = ns.Assigned(s.guid, e)
                if id then names[#names + 1] = C_Spell.GetSpellName(id) end
            end
            C_ChatInfo.SendChatMessage(("%s%s: %s"):format(IsInRaid() and "[" .. s.subgroup .. "] " or "", s.name,
                #names > 0 and table.concat(names, ", ") or L["No totem"]), channel)
        end
    end
    return true
end

-------------------------------------------------------------------------------
-- Receiving
-------------------------------------------------------------------------------
local function SpellID(text)
    local id = tonumber(text)
    return id and id > 0 and id or nil
end

local function Element(text)
    local e = tonumber(text)
    return (e == 1 or e == 2 or e == 3 or e == 4) and e or nil
end

local receive = {}

function receive.Q1()
    SendAll()
end

function receive.K1(guid, element, free, assigned, ids)
    local e = Element(element)
    if not e or guid == ns.myGUID or not ns.InGroupWithMe(guid) then return end
    local known = {}
    for id in (ids or ""):gmatch("%d+") do known[#known + 1] = tonumber(id) end
    ns.SetState(guid, e, free == "1", SpellID(assigned), known)
    ns.Refresh()
end

function receive.A1(author, guid, element, id)
    local e = Element(element)
    if not e or author == ns.myGUID or not ns.MayAssign(author, guid) then return end
    ns.SetAssigned(author, guid, e, SpellID(id))
    if guid == ns.myGUID then ns.SendState(e) end
    ns.Refresh()
end

function receive.C1(author)
    if author == ns.myGUID or not ns.IsLead(author) then return end
    ns.ClearFor(author)
    SendAll()
end

ns.On("CHAT_MSG_ADDON", function(_, prefix, text)
    if prefix ~= PREFIX then return end
    local kind, a, b, c, d, e = strsplit(";", text)
    if receive[kind] then receive[kind](a, b, c, d, e) end
end)

-------------------------------------------------------------------------------
-- The group
-------------------------------------------------------------------------------
local grouped = false

local function OnRoster()
    ns.BuildRoster()
    local now = IsInGroup()
    if now and not grouped then
        ns.AskAll()
    elseif grouped and not now then
        ns.ForgetOthers()
    end
    grouped = now
    ns.Refresh()
end

ns.OnLogin(function()
    local result = C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    ns.prefixOk = result == true or result == Enum.RegisterAddonMessagePrefixResult.Success
        or result == Enum.RegisterAddonMessagePrefixResult.DuplicatePrefix
    ns.On("GROUP_ROSTER_UPDATE", OnRoster)
    ns.On("PLAYER_ENTERING_WORLD", OnRoster)
end)
