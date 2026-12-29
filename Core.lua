-------------------------------------------------------------------------------
-- ShamyPower - Settings, events, slash command
--
-- ShamyPowerDB = {
--     language = "enUS" | "esES",
--     icon     = LibDBIcon's saved state,
--     chars    = { [guid] = { assigned = { [element] = spellID },
--                            choice = { [element] = spellID }, free = bool } },
--     board    = { x, y }: where the assignments window is (its top center),
--     boardStyle = "modern" | "classic",
--     profiles, profileOf = LibFlatyUI's profile store: how the bar looks
-- }
-- ns.P is the profile in use: { bar = {...}, list = {...}, notice = {...} },
-- see ns.defaults.
-------------------------------------------------------------------------------

local ADDON, ns = ...
local L = ns.L

ns.version = C_AddOns.GetAddOnMetadata(ADDON, "Version") or ""
if ns.version:find("^@") then ns.version = "dev" end

ns.UI = LibStub("LibFlatyUI-1.0"):New({ accent = { 0.25, 0.6, 1 } })

function ns.Print(msg)
    print("|cff4099ffShamyPower|r: " .. msg)
end

local ACCOUNT = { icon = {}, chars = {}, boardStyle = "modern" }

-- Colors are { r, g, b, a }
ns.defaults = {
    bar = {
        x = 0, y = -180,                     -- offset from the screen center
        locked = true,
        vertical = false,
        order = { 2, 1, 3, 4 },              -- elements, in the order shown
        elements = { true, true, true, true },
        empty = true,                        -- buttons with no totem assigned
        size = 36, gap = 4,
        showIn = { raid = true, party = true, alone = true },
        combat = "always",                   -- "always", "in" or "out" (of combat)
        hideMounted = false, hideVehicle = true,
        alphaIn = 100, alphaOut = 100,       -- %, in and out of combat
        tooltip = true,

        corners = 0, zoom = 8, border = 2,
        background = { r = 0.05, g = 0.05, b = 0.07, a = 0.8 },
        placed = { r = 0.2, g = 0.9, b = 0.3, a = 1 },
        other = { r = 1, g = 0.8, b = 0.1, a = 1 },
        missing = { r = 0.9, g = 0.2, b = 0.2, a = 1 },
        unassigned = { r = 0.3, g = 0.3, b = 0.35, a = 1 },
        greyMissing = false,
        -- with a totem on the ground that isn't the assigned one
        shows = "placed",                    -- the icon: "placed" or "assigned"
        greyOther = true, corner = true,     -- corner: the one the icon doesn't show
        sweep = true, sweepAlpha = 60, sweepFills = true,

        time = { show = true, font = "", outline = "OUTLINE", size = 14, clock = false,
            point = "CENTER", x = 0, y = 0, color = { r = 1, g = 1, b = 1, a = 1 } },
        key = { show = true, font = "", outline = "OUTLINE", size = 10,
            point = "TOPRIGHT", x = -2, y = -2, color = { r = 0.8, g = 0.8, b = 0.8, a = 1 } },
        keys = {},                           -- [element] = key
    },
    list = {
        open = "arrow",                      -- "arrow", "hover" or "right" (click)
        combat = true,
        sideH = "UP", sideV = "RIGHT",       -- where it opens, by the bar's direction
        size = 32, gap = 2, line = 12,
    },
    notice = {                               -- who changed the player's totems
        show = true, combat = true, flash = true,
        place = "TOP",                       -- side of the bar, or "FREE": x, y from the screen center
        distance = 24, x = 0, y = 0,
        style = "card",                      -- see ns.noticeStyles
        icon = 32,
        font = "", outline = "OUTLINE", size = 14, color = { r = 1, g = 1, b = 1, a = 1 },
        classColor = true,
        seconds = 4, drift = true,
        sound = "",                          -- a key of SOUNDKIT; "": none
    },
}

local function Fill(t, def)
    for k, v in pairs(def) do
        if type(v) == "table" then
            if type(t[k]) ~= "table" then t[k] = {} end
            Fill(t[k], v)
        elseif t[k] == nil then
            t[k] = v
        end
    end
end

-------------------------------------------------------------------------------
-- Events: ns.On(event, fn) for any file; fn(event, ...)
-------------------------------------------------------------------------------
local handlers = {}
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event]) do fn(event, ...) end
end)

function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        ev:RegisterEvent(event)
    end
    table.insert(handlers[event], fn)
end

-- Every file adds what runs at login (after the settings are loaded)
local starts = {}
function ns.OnLogin(fn) starts[#starts + 1] = fn end

ns.On("ADDON_LOADED", function(_, name)
    if name ~= ADDON then return end
    ShamyPowerDB = ShamyPowerDB or {}
    ns.db = ShamyPowerDB
    Fill(ns.db, ACCOUNT)
    ns.SetLanguage(ns.db.language or "enUS")
end)

ns.On("PLAYER_LOGIN", function()
    ns.myGUID = UnitGUID("player")
    ns.isShaman = select(2, UnitClass("player")) == "SHAMAN"
    ns.profiles = LibStub("LibFlatyUI-1.0").Profiles(ns.db, {
        complete = function(p) Fill(p, ns.defaults) end,
        loaded = function(p) ns.P = p end,
        apply = function()
            ns.UpdateBar()
            ns.RefreshNotice()
            ns.RefreshBoard()
        end,
    })
    for _, fn in ipairs(starts) do fn() end
end)

-- Shows the current state everywhere
function ns.Refresh()
    ns.UpdateBar()
    ns.RefreshList()
    ns.RefreshBoard()
end

-------------------------------------------------------------------------------
-- /shamy: the assignments. "config": the settings. "lock": locks or unlocks
-- the bar. "check": a plain-words self-check.
-------------------------------------------------------------------------------
SLASH_SHAMYPOWER1 = "/shamypower"
SLASH_SHAMYPOWER2 = "/shamy"
SlashCmdList.SHAMYPOWER = function(msg)
    msg = strtrim(msg or ""):lower()
    if msg == "check" then return ns.Check() end
    if msg == "config" then return ns.ToggleSettings() end
    if msg == "lock" and ns.isShaman then
        ns.ToggleLock()
        return ns.Print(ns.P.bar.locked and L["Bar locked."] or L["Bar unlocked: drag it by its buttons."])
    end
    ns.ToggleBoard()
end

function ShamyPower_OnCompartmentClick()
    ns.ToggleBoard()
end

function ns.Check()
    local function YesNo(v) return v and L["yes"] or ("|cffff6666" .. L["no"] .. "|r") end
    ns.Print(L["Self-check"])
    print("  " .. L["Messages registered: %s"]:format(YesNo(ns.prefixOk)))
    if ns.lastSend then
        print("  " .. L["Last message sent: %s"]:format(ns.lastSend == 0 and L["ok"]
            or ("|cffff6666" .. L["blocked"] .. " (" .. tostring(ns.lastSend) .. ")|r")))
    end
    for _, s in ipairs(ns.Shamans()) do
        print("  " .. s.name .. (s.known and "" or ": " .. L["no addon"]))
        for _, e in ipairs(s.known and ns.ELEMENTS or {}) do
            local id = ns.Assigned(s.guid, e)
            print(("    %s: %s (%s)"):format(ns.ElementName(e), id and C_Spell.GetSpellName(id) or L["None"],
                L["%d known"]:format(#s.known[e])))
        end
    end
    if ns.isShaman then
        for _, e in ipairs(ns.ELEMENTS) do
            print("  " .. L["Placed now, %s: %s"]:format(ns.ElementName(e), ns.PlacedTotem(e) or L["None"]))
        end
    end
end
