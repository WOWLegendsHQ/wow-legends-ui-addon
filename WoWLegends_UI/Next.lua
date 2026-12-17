-- WoWLegends_UI/Next.lua
-- When the next battlefront and town raid come, and what a battlefront pays:
-- the data of protocol WLNEXT for the Events and Home sections.
-- Addon messages (prefix WLNEXT):
--   C->S  Q                       on opening Events/Home, then every 30 s while open
--   S->C  B state secs zone goldCopper honor consolationHonor buff durationMin
--         T state secs town attackers startHour endHour siege honor
--         W mode open secs                      World PvP (mode off|always|timed)
-- The server answers at most once every 2 s; the client keeps 2.1 s apart.
-- Times tick locally between answers (secs -> a GetTime() deadline).
--
-- Test without the server:  /wlnext test [on|soon|off]

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF = WLUI.T, WLUI.TF

local X = {}
WLUI.Next = X

local PREFIX = "WLNEXT"
local ASK_GAP = 2.1

X.bf, X.tr = nil, nil      -- the last B / T lines, parsed
X.askedAt, X.at = nil, nil -- GetTime() of the last ask / answer
local lastAsk = -100
local listeners = {}
function X.OnChange(fn) listeners[#listeners + 1] = fn end
local function notify()
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn)
        if not ok then WLUI:Print("next: " .. tostring(err)) end
    end
end

function X.Ask()
    local wait = ASK_GAP - (GetTime() - lastAsk)
    if wait > 0 then
        if not X.queued then
            X.queued = true
            WLUI:After(wait + 0.05, function() X.queued = nil; X.Ask() end)
        end
        return
    end
    lastAsk = GetTime()
    X.askedAt = GetTime()
    WLUI:Send(PREFIX, "Q")
end

-- seconds left on a parsed line's clock (nil when it has none)
function X.Left(line)
    if not line or not line.endAt then return nil end
    return math.max(0, line.endAt - GetTime())
end

-- the realm never answered (an older server): 4 s after an ask with nothing
function X.Unsupported()
    return not X.at and X.askedAt ~= nil and GetTime() - X.askedAt > 4
end

local function onB(f)
    local secs = tonumber(f[3]) or 0
    local b = {
        state = f[2] or "off", secs = secs, zone = f[4] or "",
        gold = tonumber(f[5]) or 0, honor = tonumber(f[6]) or 0, consolation = tonumber(f[7]) or 0,
        buff = f[8] == "1", duration = tonumber(f[9]) or 0,
    }
    -- next: secs to it; on: secs left (0 = no time limit)
    if secs > 0 and (b.state == "next" or b.state == "on") then b.endAt = GetTime() + secs end
    X.bf = b
end

local function onT(f)
    local secs = tonumber(f[3]) or 0
    local t = {
        state = f[2] or "off", secs = secs, town = f[4] or "", attackers = f[5] or "-",
        startHour = tonumber(f[6]) or 0, endHour = tonumber(f[7]) or 0,
        siege = f[8] == "1", honor = tonumber(f[9]) or 0,
    }
    if secs > 0 then t.endAt = GetTime() + secs end
    X.tr = t
end

WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") then return end
    local t = f[1]
    if t == "B" then
        onB(f)
        X.at = GetTime()
        notify()
    elseif t == "T" then
        onT(f)
        X.at = GetTime()
        notify()
    elseif t == "W" then
        local secs = tonumber(f[4]) or 0
        X.pvp = { mode = f[2] or "off", open = f[3] == "1", secs = secs,
                  endAt = secs > 0 and (GetTime() + secs) or nil }
        notify()
    end
    -- Q: my own question back from a realm without the server half
end)

-- ── Words shared by Home and Events ─────────────────────────────────────────
local FACTION = { A = T("Alliance"), H = T("Horde") }
function X.FactionName(code) return FACTION[code] end

-- One short line per event for the Home summary, or nil when it says nothing.
function X.BattlefrontLine()
    local b = X.bf
    if not b or b.state == "off" then return nil end
    if b.state == "on" then
        local left = X.Left(b)
        return (b.zone ~= "" and TF("Battlefront in %s now", b.zone) or T("Battlefront in progress now"))
            .. (left and ("  -  " .. TF("%s left", WLUI.Clock(left))) or "")
    elseif b.state == "next" then
        local left = X.Left(b)
        return left and TF("Next battlefront in %s", WLUI.Clock(left)) or T("Next battlefront: soon")
    end
    return T("Next battlefront: soon")
end

function X.TownRaidLine()
    local t = X.tr
    if not t or t.state == "off" then return nil end
    local left = X.Left(t)
    if t.state == "warning" then
        return TF("%s march on %s", FACTION[t.attackers] or T("Raiders"), t.town)
            .. (left and ("  -  " .. TF("strikes in %s", WLUI.Clock(left))) or "")
    elseif t.state == "on" then
        return TF("Town raid on %s now", t.town) .. (left and ("  -  " .. TF("%s left", WLUI.Clock(left))) or "")
    elseif t.state == "ghost" then
        return TF("%s fell: a ghost town for now", t.town)
    elseif t.state == "next" then
        return left and TF("Next town raid in %s at the earliest", WLUI.Clock(left)) or T("Next town raid: not rolled yet")
    end
    return nil
end

-- World PvP in one line, or nil (off, or an older realm without W)
function X.WorldPvpLine()
    local p = X.pvp
    if not p or p.mode == "off" then return nil end
    if p.mode == "always" then return T("World PvP is on everywhere") end
    local left = X.Left(p)
    if p.open then
        return T("World PvP is on now") .. (left and ("  -  " .. TF("%s left", WLUI.Clock(left))) or "")
    end
    return left and TF("Next World PvP window in %s", WLUI.Clock(left)) or T("World PvP comes in timed windows")
end

-- ── Test fakes ──────────────────────────────────────────────────────────────
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end
X.Inject = inject

SLASH_WLNEXT1 = "/wlnext"
SlashCmdList["WLNEXT"] = function(msg)
    local cmd = ((msg or ""):match("^%s*(%S*)") or ""):lower()
    if cmd == "test" or cmd == "" then
        inject("B", "next", 2534, "", 500000, 250, 50, 1, 30)
        inject("T", "next", 9120, "", "-", 18, 23, 1, 100)
        inject("W", "always", 0, 0)
    elseif cmd == "on" then
        inject("B", "on", 1260, "The Barrens", 500000, 250, 50, 1, 30)
        inject("T", "warning", 240, "Crossroads", "A", 18, 23, 0, 100)
        inject("W", "timed", 1, 1500)
    elseif cmd == "soon" then
        inject("B", "soon", 0, "", 500000, 250, 50, 0, 0)
        inject("T", "ghost", 0, "Crossroads", "A", 0, 0, 1, 100)
    elseif cmd == "off" then
        inject("B", "off", 0, "", 0, 0, 0, 0, 0)
        inject("T", "off", 0, "", "-", 18, 23, 1, 100)
        inject("W", "off", 0, 0)
    else
        WLUI:Print("/wlnext test|on|soon|off   (fake answers for the Events section)")
        return
    end
    if WLUI.Main then WLUI.Main.Open("events") end
end

end)
