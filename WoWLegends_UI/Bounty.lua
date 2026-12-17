-- WoWLegends_UI/Bounty.lua
-- My bounty: the data of protocol WLBOUNTY and the hunter bar at the top of
-- the screen. The panel is the Most Wanted section of the window (Pages.lua).
-- The clerk's shop window is BountyShop.lua.
--   S->C  S wanted bounty nextAt coins bestWanted huntersSlain smokeSecs guards guardSecs
--         H W kind "" secsToArrive 0 0 0 wanted       a hunt was warned (every 2 s)
--         H A kind hunterName secsLeft yards escapeYards crew wanted   (every 2 s)
--         H E kind result                              the hunt ended
--         X reqId                                      the realm has Bounty off
--         I/V/D                                        the shop list (BountyShop.lua)
--         P list rank name wanted bounty reqId ... PD countN countE reqId   the top lists (T)
--   C->S  Q reqId   (S now)    L reqId   (the shop)    B key arg name   (buy)
--         T reqId   (the top lists; its own 5 s gate)
-- The server answers one Q/L a second per player and drops the rest, so the
-- client sends them at least 1.1 s apart. Nothing happens without the server.
--
-- Test without the server:  /wlbounty test   /wlbounty hunt [hitman]

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, CF = WLUI.T, WLUI.TF, WLUI.CF

local B = {}
WLUI.Bounty = B

local PREFIX = "WLBOUNTY"
local ASK_GAP = 1.1
local HUNT_STALE = 8      -- seconds without an H line before the bar hides
local RESULT_FOR = 8

local GOLD, GREY, WHITE, RED, GREEN = "ffd100", "a8a8a8", "ffffff", "ff5a50", "6cff6c"
local function c(hex, text) return "|cff" .. hex .. tostring(text) .. "|r" end
local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

B.status = nil     -- { wanted, bounty, nextAt, coins, best, slain, smokeEnd, guards, guardEnd }
B.off = false      -- the realm said X
B.reqId = 0
B.askedAt = nil    -- GetTime() of the last Q
local listeners = {}
function B.OnChange(fn) listeners[#listeners + 1] = fn end
local function notify(what)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, what)
        if not ok then WLUI:Print("bounty: " .. tostring(err)) end
    end
end

-- ── Asking (Q and L share the server's 1 s gate) ────────────────────────────
local want, lastSent = {}, 0
local pump = CreateFrame("Frame")
pump:Hide()
pump:SetScript("OnUpdate", function(self)
    if GetTime() - lastSent < ASK_GAP then return end
    local verb = want.L and "L" or want.Q and "Q"
    if not verb then self:Hide(); return end
    want[verb] = nil
    lastSent = GetTime()
    B.reqId = B.reqId + 1
    if verb == "Q" then B.askedAt = GetTime() else B.shopReq, B.shopAskedAt = B.reqId, GetTime() end
    WLUI:Send(PREFIX, verb .. "\t" .. B.reqId)
end)
function B.Ask() want.Q = true; pump:Show() end

-- the top lists have their own server gate (1 / 5 s)
local lastTop = -100
function B.AskTop()
    local wait = 5.1 - (GetTime() - lastTop)
    if wait > 0 then
        if not B.topQueued then
            B.topQueued = true
            WLUI:After(wait + 0.05, function() B.topQueued = nil; B.AskTop() end)
        end
        return
    end
    lastTop = GetTime()
    B.reqId = B.reqId + 1
    B.topReq, B.topAskedAt = B.reqId, GetTime()
    WLUI:Send(PREFIX, "T\t" .. B.reqId)
end
function B.AskShop() want.L = true; pump:Show() end

-- ── Words ───────────────────────────────────────────────────────────────────
-- only the hunters the realm may show; any other kind reads "Bounty hunter"
local KIND = { hunter = T("Bounty hunter"), hitman = T("Hitman") }
local RESULT = {
    V = { T("You slew the hunter"), GREEN },
    K = { T("The hunter got you - your bounty is gone"), RED },
    X = { T("You got away"), GREEN },
    S = { T("The smoke hid you"), GREEN },
    C = { T("The trail went cold"), GREY },
}
function B.KindName(kind) return KIND[kind] or T("Bounty hunter") end

-- the bounty where a wanted level starts: wanted = floor(sqrt(bounty / 10))
function B.LevelStart(w) return 10 * w * w end

-- ── The hunter bar ──────────────────────────────────────────────────────────
local bar = CreateFrame("Frame", "WLUI_BountyBar", UIParent)
bar:SetWidth(400)
bar:SetHeight(46)
bar:SetFrameStrata("MEDIUM")
bar:Hide()

do  -- the same soft fade as the Town Raid bar: no border, no box
    local l = bar:CreateTexture(nil, "BACKGROUND")
    l:SetTexture(1, 1, 1, 1)
    l:SetPoint("TOPLEFT", bar, "TOPLEFT")
    l:SetPoint("BOTTOMRIGHT", bar, "BOTTOM")
    l:SetGradientAlpha("HORIZONTAL", 0, 0, 0, 0, 0, 0, 0, 0.45)
    local r = bar:CreateTexture(nil, "BACKGROUND")
    r:SetTexture(1, 1, 1, 1)
    r:SetPoint("TOPLEFT", bar, "TOP")
    r:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
    r:SetGradientAlpha("HORIZONTAL", 0, 0, 0, 0.45, 0, 0, 0, 0)
end

local barTitle = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
barTitle:SetPoint("TOP", bar, "TOP", 0, -6)
local barStats = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
barStats:SetPoint("TOP", barTitle, "BOTTOM", 0, -4)

-- how far you are from getting away: fills as the hunter falls behind
local escape = CreateFrame("StatusBar", nil, bar)
escape:SetWidth(220)
escape:SetHeight(2)
escape:SetPoint("TOP", barStats, "BOTTOM", 0, -5)
escape:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
escape:SetStatusBarColor(1, 0.79, 0.3, 0.9)
escape:SetMinMaxValues(0, 1)
local escTrack = escape:CreateTexture(nil, "BACKGROUND")
escTrack:SetAllPoints(escape)
escTrack:SetTexture(1, 1, 1, 0.08)

bar:EnableMouse(true)
bar:SetMovable(true)
bar:SetClampedToScreen(true)
bar:RegisterForDrag("LeftButton")
local moving = false
bar:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() then moving = true; self:StartMoving() end
end)
bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    moving = false
    local point, _, relPoint, x, y = self:GetPoint()
    WLUI.db.bountyBarPos = { point, relPoint, x, y }
end)
local function placeBar()
    if not moving then WLUI:PlaceInStack(bar, WLUI.db and WLUI.db.bountyBarPos) end
end

local hunt = {}   -- { phase = W|A|E, kind, name, endAt, yards, esc, crew, wanted, last, ended }

local function drawHunt()
    local kind = B.KindName(hunt.kind)
    if hunt.phase == "W" then
        local left = math.max(0, (hunt.arriveAt or 0) - GetTime())
        if hunt.waiting or left < 0.5 then
            barTitle:SetText(c(RED, kind) .. c(GREY, "  ·  ") .. c(WHITE, T("on your trail")))
        else
            barTitle:SetText(c(RED, TF("%s in %s s", kind, math.ceil(left))))
        end
        barStats:SetText(hunt.wanted and hunt.wanted > 0 and CF(GREY, "Wanted level %s", c(WHITE, hunt.wanted)) or "")
        escape:Hide()
    elseif hunt.phase == "A" then
        local sep = c(GREY, "  ·  ")
        local t = c(RED, kind)
        if KIND[hunt.kind] then t = t .. sep .. c(GOLD, hunt.name or "?") end
        if (hunt.esc or 0) > 0 and hunt.endAt then
            local left = math.max(0, hunt.endAt - GetTime())
            t = t .. sep .. c(left < 30 and GREEN or WHITE, WLUI.Clock(left))
        end
        barTitle:SetText(t)
        local parts = {}
        if (hunt.esc or 0) == 0 then
            parts[#parts + 1] = c(WHITE, T("Reach a town or inn."))
            escape:Hide()
        else
            local away = hunt.yards > hunt.esc
            parts[#parts + 1] = CF(GREY, "%s to escape", c(away and GREEN or WHITE, TF("%s yd", hunt.yards .. "/" .. hunt.esc)))
            escape:SetValue(math.min(1, hunt.yards / hunt.esc))
            escape:Show()
        end
        if (hunt.crew or 0) > 0 then
            parts[#parts + 1] = CF(GREY, "crew %s", c(WHITE, hunt.crew))
        end
        barStats:SetText(table.concat(parts, c(GREY, "  ·  ")))
    end
end

local function showBar()
    placeBar()
    if not bar:IsShown() then UIFrameFadeIn(bar, 0.3, 0, 1) end
end

local function onHunt(f)
    local phase = f[2]
    if phase == "E" then
        local r = RESULT[f[4] or ""] or { T("The hunt is over"), GREY }
        hunt = { phase = "E", ended = GetTime(), kind = f[3] }
        barTitle:SetText(c(r[2], r[1]))
        barStats:SetText("")
        escape:Hide()
        showBar()
        local endedAt = hunt.ended
        WLUI:After(RESULT_FOR, function()
            if hunt.ended == endedAt then hunt = {}; bar:Hide() end
        end)
        notify("hunt")
        return
    end
    if phase ~= "W" and phase ~= "A" then return end
    hunt.phase, hunt.kind, hunt.ended = phase, f[3], nil
    -- fields: H phase kind name secs yards escapeYards crew wanted
    hunt.wanted = tonumber(f[9])
    hunt.last = GetTime()
    local secs = tonumber(f[5]) or 0
    if phase == "W" then
        hunt.waiting = secs == 0
        hunt.arriveAt = GetTime() + secs
    else
        hunt.name = f[4]
        hunt.endAt = secs > 0 and (GetTime() + secs) or nil
        hunt.yards, hunt.esc, hunt.crew = tonumber(f[6]) or 0, tonumber(f[7]) or 0, tonumber(f[8]) or 0
    end
    drawHunt()
    showBar()
    notify("hunt")
end

local acc = 0
bar:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.25 then return end
    acc = 0
    placeBar()
    if hunt.ended then return end
    if not hunt.last or GetTime() - hunt.last > HUNT_STALE then
        hunt = {}
        bar:Hide()
        return
    end
    drawHunt()
end)
WLUI:OnLoad(placeBar)

function B.Hunting() return hunt.phase == "W" or hunt.phase == "A" end

-- ── Messages ────────────────────────────────────────────────────────────────
local function onStatus(f)
    local n = {}
    for i = 2, 10 do n[i] = tonumber(f[i]) or 0 end
    local now = GetTime()
    B.off = false
    B.status = {
        wanted = n[2], bounty = n[3], nextAt = n[4], coins = n[5], best = n[6], slain = n[7],
        smokeEnd = n[8] > 0 and (now + n[8]) or nil,
        guards = n[9], guardEnd = n[10] > 0 and (now + n[10]) or nil,
    }
    notify("status")
end

WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") then return end
    local t = f[1]
    if t == "S" then
        onStatus(f)
    elseif t == "H" then
        onHunt(f)
    elseif t == "X" then
        B.off = true
        B.status = nil
        hunt = {}
        bar:Hide()
        notify("off")
    elseif t == "I" or t == "V" or t == "D" then
        if B.OnShopLine then B.OnShopLine(f) end
    elseif t == "P" then
        if tonumber(f[7]) ~= B.topReq then return end
        B.topPending = B.topPending or { N = {}, E = {} }
        local list = B.topPending[f[2]]
        if list then
            list[#list + 1] = { rank = tonumber(f[3]) or 0, name = f[4] or "?", wanted = tonumber(f[5]) or 0,
                                bounty = tonumber(f[6]) or 0 }
        end
    elseif t == "PD" then
        if tonumber(f[4]) ~= B.topReq then return end
        B.top = B.topPending or { N = {}, E = {} }
        B.topPending = nil
        notify("top")
    end
    -- Q / L / B: my own request coming back from a realm without the server half
end)

-- the server pushes S once when you come online; ask too, a few seconds in
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    WLUI:After(5, B.Ask)
end)

-- ── The "My bounty" panel: the Most Wanted section of the WoW
-- Legends window (Pages.lua draws it from B.status) ─────────────────────────
function B.Open() if WLUI.Main then WLUI.Main.Open("wanted") end end
function B.Toggle() if WLUI.Main then WLUI.Main.Toggle("wanted") end end

-- ── Local test fakes (no server needed) ─────────────────────────────────────
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end
B.Inject = inject

local simId = 0
local function simulateHunt(kind)
    simId = simId + 1
    local id, tick = simId, 0
    local function step()
        if id ~= simId then return end
        if tick < 4 then
            inject("H", "W", kind, "", 8 - tick * 2, 0, 0, 0, 4)
        elseif tick < 14 then
            local yards = math.min(220, 40 + (tick - 4) * 20)
            inject("H", "A", kind, "Grimgor the Collector",
                180 - (tick - 4) * 2, yards, 200, tick < 9 and 2 or 1, 4)
        else
            inject("H", "E", kind, "X")
            return
        end
        tick = tick + 1
        WLUI:After(2, step)
    end
    step()
end

SLASH_WLBOUNTY1 = "/wlbounty"
SlashCmdList["WLBOUNTY"] = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "test" then
        inject("S", 4, 212, 250, 35, 6, 2, 754, 2, 6120)
        B.Open()
    elseif cmd == "hunt" then
        local kind = rest:lower()
        if kind ~= "hitman" then kind = "hunter" end
        simulateHunt(kind)
        WLUI:Print("Hunter bar test running (" .. kind .. ").")
    elseif cmd == "stop" then
        simId = simId + 1
        hunt = {}
        bar:Hide()
    elseif cmd == "reset" then
        WLUI.db.bountyBarPos = nil
        placeBar()
    elseif cmd == "shop" then
        if B.Shop then B.Shop.Toggle() end
    elseif cmd == "" then
        B.Toggle()
    else
        WLUI:Print("/wlbounty  ·  /wlbounty shop  ·  /wlbounty test  ·  /wlbounty hunt [hitman]  ·  /wlbounty stop  ·  /wlbounty reset")
    end
end

end)
