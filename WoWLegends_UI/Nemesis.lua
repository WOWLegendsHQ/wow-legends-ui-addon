-- WoWLegends_UI/Nemesis.lua
-- Your nemesis: the data of protocol WLNEM, an alert when it comes for you
-- and a toast when a fight with it ends or a new one rises. Its card is in
-- the "Who knows me" window (WhoKnows.lua).
--   C->S  Q reqId                                  on login and on opening the window (1 / s)
--   S->C  N state name level race class yourWins winsToRetire itsWins friendsNext since online
--           state active | retired (it gave up) | none | off (the realm has it off)
--         A name friends                           it is coming NOW: alert
--         R result name yourWins winsToRetire      W you won, L it won, T it gave up for good
-- Also here: race and class names/icons from the game's ids, for both windows.
--
-- Test without the server:  /wlnem test   /wlnem coming   /wlnem won|lost|gaveup

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, G = WLUI.T, WLUI.TF, WLUI.G

local N = {}
WLUI.Nemesis = N

local PREFIX = "WLNEM"
local ASK_GAP = 1.1

-- ── Races and classes (ChrRaces / ChrClasses ids) ───────────────────────────
local RACES = {
    [1] = { T("Human"), "HUMAN" }, [2] = { T("Orc"), "ORC" }, [3] = { T("Dwarf"), "DWARF" },
    [4] = { T("Night Elf"), "NIGHTELF" }, [5] = { T("Undead"), "SCOURGE" }, [6] = { T("Tauren"), "TAUREN" },
    [7] = { T("Gnome"), "GNOME" }, [8] = { T("Troll"), "TROLL" }, [10] = { T("Blood Elf"), "BLOODELF" },
    [11] = { T("Draenei"), "DRAENEI" },
}
local RACE_TC = {   -- the male faces of UI-CharacterCreate-Races (3.3.5a)
    HUMAN = { 0, 0.125, 0, 0.25 }, DWARF = { 0.125, 0.25, 0, 0.25 }, GNOME = { 0.25, 0.375, 0, 0.25 },
    NIGHTELF = { 0.375, 0.5, 0, 0.25 }, DRAENEI = { 0.5, 0.625, 0, 0.25 },
    TAUREN = { 0, 0.125, 0.25, 0.5 }, SCOURGE = { 0.125, 0.25, 0.25, 0.5 }, TROLL = { 0.25, 0.375, 0.25, 0.5 },
    ORC = { 0.375, 0.5, 0.25, 0.5 }, BLOODELF = { 0.5, 0.625, 0.25, 0.5 },
}
local CLASSES = {
    [1] = "WARRIOR", [2] = "PALADIN", [3] = "HUNTER", [4] = "ROGUE", [5] = "PRIEST",
    [6] = "DEATHKNIGHT", [7] = "SHAMAN", [8] = "MAGE", [9] = "WARLOCK", [11] = "DRUID",
}
local CLASS_TC = {
    WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.49609375, 0, 0.25 },
    ROGUE = { 0.49609375, 0.7421875, 0, 0.25 }, DRUID = { 0.7421875, 0.98828125, 0, 0.25 },
    HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.49609375, 0.25, 0.5 },
    PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 }, WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 },
    PALADIN = { 0, 0.25, 0.5, 0.75 }, DEATHKNIGHT = { 0.25, 0.49609375, 0.5, 0.75 },
}
local RACE_TEX = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Races"
local CLASS_TEX = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local CLIENT = LOCALIZED_CLASS_NAMES_MALE or {}
local CLASS_NAME = {
    WARRIOR = G(CLIENT.WARRIOR, "Warrior"),
    PALADIN = G(CLIENT.PALADIN, "Paladin"),
    HUNTER = G(CLIENT.HUNTER, "Hunter"),
    ROGUE = G(CLIENT.ROGUE, "Rogue"),
    PRIEST = G(CLIENT.PRIEST, "Priest"),
    DEATHKNIGHT = G(CLIENT.DEATHKNIGHT, "Death Knight"),
    SHAMAN = G(CLIENT.SHAMAN, "Shaman"),
    MAGE = G(CLIENT.MAGE, "Mage"),
    WARLOCK = G(CLIENT.WARLOCK, "Warlock"),
    DRUID = G(CLIENT.DRUID, "Druid"),
}

function WLUI.RaceName(id) local r = RACES[tonumber(id) or 0]; return r and r[1] or "" end
function WLUI.ClassName(id)
    local t = CLASSES[tonumber(id) or 0]
    if not t then return "" end
    return CLASS_NAME[t]
end
-- texture, { l, r, t, b } or nil
function WLUI.RaceIcon(id)
    local r = RACES[tonumber(id) or 0]
    if not r then return nil end
    return RACE_TEX, RACE_TC[r[2]]
end
function WLUI.ClassIcon(id)
    local t = CLASSES[tonumber(id) or 0]
    if not t then return nil end
    return CLASS_TEX, (CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[t]) or CLASS_TC[t]
end
function WLUI.ClassHex(id)
    local t = CLASSES[tonumber(id) or 0]
    local col = t and RAID_CLASS_COLORS and RAID_CLASS_COLORS[t]
    if not col then return "ffffff" end
    return string.format("%02x%02x%02x", math.floor(col.r * 255 + 0.5), math.floor(col.g * 255 + 0.5),
        math.floor(col.b * 255 + 0.5))
end

-- ── Data ────────────────────────────────────────────────────────────────────
N.data = nil      -- the last N: { state, name, level, race, class, wins, toRetire, itsWins, friends, since, online }
N.askedAt = nil
local reqId, lastAsk = 0, 0
local listeners = {}
function N.OnChange(fn) listeners[#listeners + 1] = fn end
local function notify()
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, N.data)
        if not ok then WLUI:Print("nemesis: " .. tostring(err)) end
    end
end

function N.Ask()
    local wait = ASK_GAP - (GetTime() - lastAsk)
    if wait > 0 then
        if not N.askQueued then
            N.askQueued = true
            WLUI:After(wait + 0.05, function() N.askQueued = nil; N.Ask() end)
        end
        return
    end
    lastAsk = GetTime()
    reqId = reqId + 1
    N.askedAt = GetTime()
    WLUI:Send(PREFIX, "Q\t" .. reqId)
end

local function openWindow()
    if WLUI.WhoKnows then WLUI.WhoKnows.Open() end
end

local function toastOf(top, name, d, grey)
    local tex, tc = WLUI.ClassIcon(d and d.class)
    WLUI:Toast({ top = top, name = name, icon = tex or "Interface\\Icons\\Ability_Warrior_Rampage",
                 coords = tc, grey = grey, onClick = openWindow })
end

local function onN(f)
    local prev = N.data
    local d = { state = f[2] or "none" }
    if d.state == "active" or d.state == "retired" then
        d.name = f[3] or "?"
        d.level, d.race, d.class = tonumber(f[4]) or 0, tonumber(f[5]) or 0, tonumber(f[6]) or 0
        d.wins, d.toRetire, d.itsWins = tonumber(f[7]) or 0, tonumber(f[8]) or 0, tonumber(f[9]) or 0
        d.friends, d.since, d.online = tonumber(f[10]) or 0, tonumber(f[11]) or 0, f[12] == "1"
    end
    N.data = d
    -- a new nemesis has risen: none -> active, or another bot took the place
    if prev and d.state == "active" and (prev.state == "none" or (prev.state ~= "off" and prev.name ~= d.name)) then
        toastOf(T("A new nemesis has risen"), d.name, d)
        PlaySound("RaidWarning")
    end
    notify()
end

local function onComing(f)
    local name, friends = f[2] or "?", tonumber(f[3]) or 0
    local text = TF("Your nemesis %s is coming!", name)
    if friends == 1 then text = TF("Your nemesis %s is coming - with a friend!", name)
    elseif friends > 1 then text = TF("Your nemesis %s is coming - with %s friends!", name, friends) end
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, text, ChatTypeInfo["RAID_WARNING"])
    end
    PlaySound("RaidWarning")
    WLUI:Print("|cffff5a50" .. text .. "|r")
end

local function onResult(f)
    local res, name = f[2], f[3] or "?"
    local wins, toRetire = tonumber(f[4]) or 0, tonumber(f[5]) or 0
    local d = N.data
    if res == "W" then
        toastOf(TF("Nemesis beaten %s", wins .. "/" .. toRetire), name, d)
    elseif res == "L" then
        toastOf(T("Your nemesis won"), name, d, true)
    elseif res == "T" then
        toastOf(T("Your nemesis gave up for good"), name, d)
    end
end

WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") then return end
    local t = f[1]
    if t == "N" then onN(f)
    elseif t == "A" then onComing(f)
    elseif t == "R" then onResult(f) end
    -- Q: my own question back from a realm without the server half
end)

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    WLUI:After(6, N.Ask)
end)

-- ── Test fakes ──────────────────────────────────────────────────────────────
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end
N.Inject = inject

SLASH_WLNEMESIS1 = "/wlnem"
SlashCmdList["WLNEMESIS"] = function(msg)
    local cmd = ((msg or ""):match("^%s*(%S*)") or ""):lower()
    local since = time() - 6 * 86400
    if cmd == "test" then
        inject("N", "none")
        inject("N", "active", "Grimtusk", 34, 2, 1, 2, 5, 3, 2, since, 1)
    elseif cmd == "coming" then
        inject("A", "Grimtusk", 2)
    elseif cmd == "won" then
        inject("R", "W", "Grimtusk", 3, 5)
        inject("N", "active", "Grimtusk", 34, 2, 1, 3, 5, 3, 3, since, 1)
    elseif cmd == "lost" then
        inject("R", "L", "Grimtusk", 3, 5)
    elseif cmd == "gaveup" then
        inject("R", "T", "Grimtusk", 5, 5)
        inject("N", "retired", "Grimtusk", 34, 2, 1, 5, 5, 3, 0, since, 1)
    elseif cmd == "none" then
        inject("N", "none")
    else
        WLUI:Print("/wlnem test  ·  /wlnem coming  ·  /wlnem won|lost|gaveup|none   (the card: Who knows me)")
    end
end

end)
