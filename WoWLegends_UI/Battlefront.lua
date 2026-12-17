-- WoWLegends_UI/Battlefront.lua
-- Battlefront bar: the World Event "Faction Battlefront", same family as the
-- Town Raid bar. Protocol WLBF, server -> client:
--   S  zone alliancePct secsLeft totalSecs onA onH winIn side
--      alliancePct 0-100 (Horde = 100 - it); totalSecs 0 = no time limit;
--      onA / onH alive on the point; winIn -1 = nobody holds 100 %; side A|H.
--   E  zone winner             (A, H, or N = faded / stopped)
--   Accepted only with sender == the player (the server sends it that way).
-- No S for 10 s -> the bar hides (the player left).
--
-- Test without the server:  /wlbf test [A|H] [notime] [stall]   /wlbf raw S;...
-- Move it: Shift-drag.  /wlbf reset puts it back.

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF = WLUI.T, WLUI.TF

local PREFIX = "WLBF"
local STALE_AFTER = 10
local RESULT_FOR = 8

local GOLD, GREY, WHITE, RED = "ffd100", "a8a8a8", "ffffff", "ff5a50"
local MINE, THEIRS = "6cff6c", "ff7a6a"

local FACTION = {
    A = { name = T("Alliance"), rgb = { 0.2, 0.45, 1 }, hex = "5a9bff", icon = "Interface\\TargetingFrame\\UI-PVP-Alliance" },
    H = { name = T("Horde"), rgb = { 0.85, 0.2, 0.15 }, hex = "ff5a50", icon = "Interface\\TargetingFrame\\UI-PVP-Horde" },
}
-- The target frame's PvP crests: the crest fills the top-left 40x40 of 64x64.
local function logo(f) return "|T" .. f.icon .. ":20:20:0:0:64:64:0:40:0:40|t" end
local function c(hex, text) return "|cff" .. hex .. text .. "|r" end

-- ── Frame ───────────────────────────────────────────────────────────────────

local bar = CreateFrame("Frame", "WLUI_BattlefrontBar", UIParent)
bar:SetWidth(400)
bar:SetHeight(46)
bar:SetFrameStrata("MEDIUM")
bar:Hide()

-- The same soft fade as the Town Raid bar: no border, no box.
local left = bar:CreateTexture(nil, "BACKGROUND")
left:SetTexture(1, 1, 1, 1)
left:SetPoint("TOPLEFT", bar, "TOPLEFT")
left:SetPoint("BOTTOMRIGHT", bar, "BOTTOM")
left:SetGradientAlpha("HORIZONTAL", 0, 0, 0, 0, 0, 0, 0, 0.45)
local right = bar:CreateTexture(nil, "BACKGROUND")
right:SetTexture(1, 1, 1, 1)
right:SetPoint("TOPLEFT", bar, "TOP")
right:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
right:SetGradientAlpha("HORIZONTAL", 0, 0, 0, 0.45, 0, 0, 0, 0)

local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", bar, "TOP", 0, -6)

-- The point: Alliance blue fills from the left, Horde red is the rest.
local ctrl = CreateFrame("StatusBar", nil, bar)
ctrl:SetWidth(240)
ctrl:SetHeight(12)
ctrl:SetPoint("TOP", title, "BOTTOM", 0, -6)
ctrl:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
ctrl:SetMinMaxValues(0, 100)
ctrl:SetStatusBarColor(FACTION.A.rgb[1], FACTION.A.rgb[2], FACTION.A.rgb[3], 0.9)
local ctrlBack = ctrl:CreateTexture(nil, "BACKGROUND")
ctrlBack:SetAllPoints(ctrl)
ctrlBack:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
ctrlBack:SetVertexColor(FACTION.H.rgb[1], FACTION.H.rgb[2], FACTION.H.rgb[3], 0.55)
local ctrlMid = ctrl:CreateTexture(nil, "OVERLAY")   -- a hairline at 50 %
ctrlMid:SetTexture(1, 1, 1, 0.35)
ctrlMid:SetWidth(1)
ctrlMid:SetPoint("TOP", ctrl, "TOP")
ctrlMid:SetPoint("BOTTOM", ctrl, "BOTTOM")
local ctrlText = ctrl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
ctrlText:SetPoint("CENTER", ctrl, "CENTER", 0, 0)
local onA = ctrl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
onA:SetPoint("RIGHT", ctrl, "LEFT", -6, 0)
local onH = ctrl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
onH:SetPoint("LEFT", ctrl, "RIGHT", 6, 0)

-- "Alliance wins in 12s" while one side holds the whole point.
local winLine = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
winLine:SetPoint("TOP", ctrl, "BOTTOM", 0, -4)

-- Time left as a hairline at the bottom (only with a time limit).
local timeBar = CreateFrame("StatusBar", nil, bar)
timeBar:SetWidth(220)
timeBar:SetHeight(2)
timeBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
timeBar:SetStatusBarColor(1, 0.79, 0.3, 0.9)
timeBar:SetMinMaxValues(0, 1)
local track = timeBar:CreateTexture(nil, "BACKGROUND")
track:SetAllPoints(timeBar)
track:SetTexture(1, 1, 1, 0.08)

bar:EnableMouse(true)
bar:SetMovable(true)
bar:SetClampedToScreen(true)
bar:RegisterForDrag("LeftButton")
bar:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() then self:StartMoving() end
end)
bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    WLUI.db.battlefrontPos = { point, relPoint, x, y }
end)

-- At the top of the screen; under the Town Raid bar when that one shows too.
-- placedUnder remembers which, so OnUpdate can move it when that bar comes or goes.
local placedUnder
local function townRaidShown()
    return WLUI_TownRaidBar and WLUI_TownRaidBar:IsShown() and true or false
end
local function placeBar()
    bar:ClearAllPoints()
    local p = WLUI.db and WLUI.db.battlefrontPos
    local tr = WLUI_TownRaidBar
    placedUnder = townRaidShown()
    if p then
        bar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif placedUnder then
        bar:SetPoint("TOP", tr, "BOTTOM", 0, -4)
    else
        bar:SetPoint("TOP", UIParent, "TOP", 0, -28)
    end
end
WLUI:OnLoad(placeBar)
placeBar()

-- ── State & drawing ─────────────────────────────────────────────────────────

local s = {}

local function clockText(secs)
    secs = math.max(0, math.floor(secs + 0.5))
    return string.format("%d:%02d", math.floor(secs / 60), secs % 60)
end

local function drawTitle()
    local sep = c(GREY, "  ·  ")
    local text = c(GOLD, s.zone) .. sep .. c(GREY, T("Battlefront"))
    if s.total and s.total > 0 then
        local left = math.max(0, s.endAt - GetTime())
        text = text .. sep .. c(left < 60 and RED or WHITE, clockText(left))
        timeBar:SetValue(left / s.total)
    end
    title:SetText(text)
    if s.winAt then
        local f = FACTION[s.holder]
        local secs = math.max(0, math.ceil(s.winAt - GetTime()))
        winLine:SetText(c(f.hex, TF("%s wins in %s", f.name, secs .. "s")))
    else
        winLine:SetText("")
    end
end

local function drawPoint()
    local a = s.pct
    ctrl:SetValue(a)
    ctrlText:SetText(TF("Alliance %s · Horde %s", a .. "%", (100 - a) .. "%"))
    onA:SetText(c(FACTION.A.hex, T("Alliance") .. " " .. s.onA) .. " " .. logo(FACTION.A))
    onH:SetText(logo(FACTION.H) .. " " .. c(FACTION.H.hex, s.onH .. " " .. T("Horde")))
    ctrl:Show()
end

-- Height and the time line follow what is on show.
local function layout()
    local h = 46
    timeBar:ClearAllPoints()
    local under = (s.winAt and winLine) or (ctrl:IsShown() and ctrl) or title
    timeBar:SetPoint("TOP", under, "BOTTOM", 0, -5)
    if s.winAt then h = h + 14 end
    if s.total and s.total > 0 and not s.ended then timeBar:Show() else timeBar:Hide(); h = h - 6 end
    if s.ended then h = 28 end
    bar:SetHeight(h)
end

local function showBar()
    -- switched off in the WoW Legends window (Events): the data still comes in
    if WLUI.db and WLUI.db.hideBattlefrontBar then return end
    if not bar:IsShown() then
        placeBar()
        UIFrameFadeIn(bar, 0.3, 0, 1)
    end
end

local function hideBar()
    bar:Hide()
    s = {}
end

-- ── Messages ────────────────────────────────────────────────────────────────

local function onStatus(f)
    local zone = f[2]
    local pct, left, total = tonumber(f[3]), tonumber(f[4]), tonumber(f[5])
    if not zone or zone == "" or not pct then return end

    if s.ended or s.zone ~= zone then s = {} end
    s.zone = zone
    s.pct = math.max(0, math.min(100, math.floor(pct + 0.5)))
    s.total = total or 0
    s.endAt = GetTime() + (left or 0)
    s.onA, s.onH = tonumber(f[6]) or 0, tonumber(f[7]) or 0
    local winIn = tonumber(f[8]) or -1
    s.side = f[9]
    if winIn >= 0 then
        s.holder = s.pct >= 50 and "A" or "H"
        s.winAt = GetTime() + winIn
    else
        s.holder, s.winAt = nil, nil
    end
    s.lastS = GetTime()

    drawPoint()
    drawTitle()
    layout()
    showBar()
end

local function onEnd(f)
    local zone, winner = f[2] or s.zone or "?", f[3]
    local side = s.side
    local text
    if FACTION[winner] then
        text = TF("%s won %s", FACTION[winner].name, zone)
        if side == winner then
            text = c(MINE, T("Victory")) .. c(GREY, "  ·  ") .. c(GOLD, text)
        elseif FACTION[side] then
            text = c(THEIRS, T("Defeat")) .. c(GREY, "  ·  ") .. c(GOLD, text)
        else
            text = c(GOLD, text)
        end
    else
        text = c(GOLD, TF("The battlefront in %s ended", zone))
    end

    s = { ended = GetTime(), zone = zone }
    title:SetText(text)
    ctrl:Hide()
    winLine:SetText("")
    layout()
    showBar()

    local endedAt = s.ended
    WLUI:After(RESULT_FOR, function()
        if s.ended == endedAt then hideBar() end
    end)
end

WLUI:RegisterPrefix(PREFIX, function(f, sender)
    -- Sent with the receiving player as its own sender; anything else is fake.
    if sender ~= UnitName("player") then return end
    if f[1] == "S" then
        onStatus(f)
    elseif f[1] == "E" then
        onEnd(f)
    end
end)

local acc = 0
bar:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.2 then return end
    acc = 0
    if not (WLUI.db and WLUI.db.battlefrontPos) and townRaidShown() ~= placedUnder then placeBar() end
    if s.ended then return end
    if not s.lastS or GetTime() - s.lastS > STALE_AFTER then
        hideBar()
        return
    end
    drawTitle()
end)

-- ── Local test fakes (no server needed) ─────────────────────────────────────

local simId = 0

local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end

-- The Alliance takes the point from 50 to 100, holds it, and wins.
local function simulate(side, notime, stall)
    simId = simId + 1
    local id, tick = simId, 0
    local function step()
        if id ~= simId then return end
        local pct = math.min(100, 50 + tick * 10)
        local winIn = pct == 100 and math.max(0, 15 - (tick - 5) * 3) or -1
        if pct == 100 and winIn == 0 then
            inject("E", "The Barrens", "A")
            return
        end
        local total = notime and 0 or 1800
        inject("S", "The Barrens", pct, total - tick * 3, total, 6, math.max(0, 3 - tick), winIn, side)
        tick = tick + 1
        if stall and tick >= 3 then return end
        WLUI:After(3, step)
    end
    step()
end

SLASH_WLBATTLEFRONT1 = "/wlbf"
SlashCmdList["WLBATTLEFRONT"] = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "test" then
        local side = rest:upper():match("^H") and "H" or "A"
        local notime = rest:lower():find("notime") ~= nil
        local stall = rest:lower():find("stall") ~= nil
        simulate(side, notime, stall)
        WLUI:Print("Battlefront test running (" .. side .. (notime and ", no time limit" or "") .. (stall and ", stall" or "") .. ").")
    elseif cmd == "raw" and rest ~= "" then
        inject(strsplit(";", rest))
    elseif cmd == "stop" then
        simId = simId + 1
        hideBar()
    elseif cmd == "reset" then
        WLUI.db.battlefrontPos = nil
        placeBar()
        WLUI:Print(T("Battlefront bar back at the top."))
    else
        WLUI:Print("/wlbf test [A|H] [notime] [stall]  ·  /wlbf raw S;The Barrens;60;900;1800;3;2;-1;A  ·  /wlbf stop  ·  /wlbf reset")
    end
end

end)
