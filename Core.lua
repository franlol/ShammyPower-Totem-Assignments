-------------------------------------------------------------------------------
-- ShamyPower - Settings, events, slash command
--
-- ShamyPowerDB = {
--     language = "enUS" | "esES",
--     icon     = LibDBIcon's saved state,
--     bar      = { x, y, size, alone },
--     chars    = { [guid] = { assigned = { [element] = spellID }, free = bool } },
-- }
-------------------------------------------------------------------------------

local ADDON, ns = ...
local L = ns.L

ns.version = C_AddOns.GetAddOnMetadata(ADDON, "Version") or ""
if ns.version:find("^@") then ns.version = "dev" end

ns.UI = LibStub("LibFlatyUI-1.0"):New({ accent = { 0.25, 0.6, 1 } })

function ns.Print(msg)
    print("|cff4099ffShamyPower|r: " .. msg)
end

ns.defaults = {
    icon = {},
    chars = {},
    bar = { x = 0, y = -180, size = 36, alone = true },   -- offset from the screen center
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
    Fill(ns.db, ns.defaults)
    ns.SetLanguage(ns.db.language or "enUS")
end)

ns.On("PLAYER_LOGIN", function()
    ns.myGUID = UnitGUID("player")
    ns.isShaman = select(2, UnitClass("player")) == "SHAMAN"
    for _, fn in ipairs(starts) do fn() end
end)

-- Shows the current state everywhere
function ns.Refresh()
    ns.UpdateBar()
    ns.RefreshWindow()
end

-------------------------------------------------------------------------------
-- /shamy: the window. "check": a plain-words self-check.
-------------------------------------------------------------------------------
SLASH_SHAMYPOWER1 = "/shamypower"
SLASH_SHAMYPOWER2 = "/shamy"
SlashCmdList.SHAMYPOWER = function(msg)
    if strtrim(msg or ""):lower() == "check" then return ns.Check() end
    ns.ToggleWindow()
end

function ShamyPower_OnCompartmentClick()
    ns.ToggleWindow()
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
