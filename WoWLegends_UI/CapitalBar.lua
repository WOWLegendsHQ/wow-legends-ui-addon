-- WoWLegends_UI/CapitalBar.lua
-- The capital battle bar: the two leaders' health face to
-- face - the city's leader on the left, the attackers' on the right - with
-- the battle clock between them and each side's bots under their bar.
-- Faction colours and crests as the Town Raid bar (Alliance blue, Horde red).
-- Protocol WLCB:
--   S city phase secsLeft secsTotal defName defPct attName attPct
--     defUp defAll attUp attAll role defFaction        every 3 s near the gate
--   E city winner how                                  once; how king|warchief|time|nobody
-- Accepted only with sender == the player. Hides 8 s after E, 10 s after the last S.
--
-- Test without the server:  /wlcb test [A|D] [warchief|time]   /wlcb stop   /wlcb reset
-- Move it: Shift-drag.

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF = WLUI.T, WLUI.TF

local PREFIX = "WLCB"
local STALE_AFTER = 10
local RESULT_FOR = 8
local BAR_W, BAR_H = 168, 14
local W, H = 470, 84

local GOLD, GREY, WHITE, RED = "ffd100", "a8a8a8", "ffffff", "ff5a50"
local MINE, THEIRS = "6cff6c", "ff7a6a"
local function c(hex, text) return "|cff" .. hex .. tostring(text) .. "|r" end

-- the same faction look as TownRaid.lua
local FACTION = {
    A = { name = T("Alliance"), rgb = { 0.2, 0.45, 1 }, hex = "5a9bff", icon = "Interface\\TargetingFrame\\UI-PVP-Alliance" },
    H = { name = T("Horde"), rgb = { 0.85, 0.2, 0.15 }, hex = "ff5a50", icon = "Interface\\TargetingFrame\\UI-PVP-Horde" },
}
local OTHER = { A = "H", H = "A" }

-- ── Frame ───────────────────────────────────────────────────────────────────
local bar = CreateFrame("Frame", "WLUI_CapitalBar", UIParent)
bar:SetWidth(W)
bar:SetHeight(H)
bar:SetFrameStrata("MEDIUM")
bar:Hide()

do  -- the soft fade of the other bars: strongest in the middle, no box
    local l = bar:CreateTexture(nil, "BACKGROUND")
    l:SetTexture(1, 1, 1, 1)
    l:SetPoint("TOPLEFT", bar, "TOPLEFT")
    l:SetPoint("BOTTOMRIGHT", bar, "BOTTOM")
    l:SetGradientAlpha("HORIZONTAL", 0, 0, 0, 0, 0, 0, 0, 0.55)
    local r = bar:CreateTexture(nil, "BACKGROUND")
    r:SetTexture(1, 1, 1, 1)
    r:SetPoint("TOPLEFT", bar, "TOP")
    r:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
    r:SetGradientAlpha("HORIZONTAL", 0, 0, 0, 0.55, 0, 0, 0, 0)
end

local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", bar, "TOP", 0, -5)

-- the clock between the two bars
local clock = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
clock:SetPoint("TOP", bar, "TOP", 0, -27)

-- One leader's side: crest at the outer end, name above, a health bar that
-- empties toward the outer end, a pale trail that follows damage, bots below.
local function side(outer)          -- outer = "LEFT" or "RIGHT"
    local sign = outer == "LEFT" and 1 or -1
    local s = {}
    s.crest = bar:CreateTexture(nil, "ARTWORK")
    s.crest:SetWidth(30)
    s.crest:SetHeight(30)
    s.crest:SetTexCoord(0, 40 / 64, 0, 40 / 64)
    s.crest:SetPoint(outer, bar, outer, sign * 6, -4)
    s.track = bar:CreateTexture(nil, "BORDER")
    s.track:SetTexture(0, 0, 0, 0.6)
    s.track:SetWidth(BAR_W)
    s.track:SetHeight(BAR_H)
    s.track:SetPoint("TOP" .. outer, bar, "TOP" .. outer, sign * 40, -32)
    s.trail = bar:CreateTexture(nil, "ARTWORK")
    s.trail:SetTexture(1, 0.95, 0.75, 0.55)
    s.trail:SetHeight(BAR_H)
    s.trail:SetPoint(outer, s.track, outer, 0, 0)
    s.fill = bar:CreateTexture(nil, "OVERLAY")
    s.fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    s.fill:SetHeight(BAR_H)
    s.fill:SetPoint(outer, s.track, outer, 0, 0)
    s.edge = bar:CreateTexture(nil, "OVERLAY")         -- a thin frame line
    s.edge:SetTexture(1, 0.82, 0, 0.35)
    s.edge:SetHeight(1)
    s.edge:SetPoint("TOPLEFT", s.track, "BOTTOMLEFT", 0, 0)
    s.edge:SetPoint("TOPRIGHT", s.track, "BOTTOMRIGHT", 0, 0)
    s.pct = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.pct:SetPoint("CENTER", s.track, "CENTER", 0, 1)
    s.name = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    s.name:SetPoint("BOTTOM" .. outer, s.track, "TOP" .. outer, 0, 3)
    s.bots = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.bots:SetPoint("TOP" .. outer, s.track, "BOTTOM" .. outer, 0, -4)
    s.shown, s.trailPct = 100, 100
    return s
end
local def, att = side("LEFT"), side("RIGHT")


-- the time left, as the hairline of the other bars
local timeBar = CreateFrame("StatusBar", nil, bar)
timeBar:SetWidth(2 * BAR_W + 50)
timeBar:SetHeight(2)
timeBar:SetPoint("BOTTOM", bar, "BOTTOM", 0, 6)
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
local moving = false
bar:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() then moving = true; self:StartMoving() end
end)
bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    moving = false
    local point, _, relPoint, x, y = self:GetPoint()
    WLUI.db.capitalBarPos = { point, relPoint, x, y }
end)
local function placeBar()
    if not moving then WLUI:PlaceInStack(bar, WLUI.db and WLUI.db.capitalBarPos) end
end
WLUI:OnLoad(placeBar)

-- ── State & drawing ─────────────────────────────────────────────────────────
local st = {}       -- the battle on screen

local function paintSide(s, f, leader, pct, up, all, dead)
    s.crest:SetTexture(f.icon)
    s.fill:SetVertexColor(f.rgb[1], f.rgb[2], f.rgb[3], 1)
    s.name:SetText(c(f.hex, leader ~= "" and leader or f.name))
    s.target = pct
    if dead then
        s.pct:SetText(c(GREY, T("fallen")))
        s.crest:SetDesaturated(true)
    else
        s.pct:SetText(pct .. "%")
        s.crest:SetDesaturated(false)
    end
    if all and all > 0 then
        s.bots:SetText(c(f.hex, f.name) .. c(GREY, " " .. T("bots") .. " ") .. up .. c(GREY, "/" .. all))
    else
        s.bots:SetText("")
    end
end

-- a width of 0 hides a texture in 3.3.5; keep 1 px and hide instead
local function setWidth(tex, pct)
    local w = math.floor(BAR_W * math.max(0, math.min(100, pct)) / 100 + 0.5)
    if w < 1 then tex:Hide() else tex:SetWidth(w); tex:Show() end
end

local function drawBars(elapsed)
    for _, s in ipairs({ def, att }) do
        local target = s.target or 100
        -- the fill follows quickly, the pale trail slowly: damage reads as a hit
        s.shown = s.shown + (target - s.shown) * math.min(1, (elapsed or 1) * 8)
        if s.trailPct < target then s.trailPct = target
        else s.trailPct = math.max(target, s.trailPct - (elapsed or 1) * 12) end
        setWidth(s.fill, s.shown)
        setWidth(s.trail, s.trailPct)
        -- below a quarter the bar pulses
        if target > 0 and target <= 25 and not st.ended then
            s.fill:SetAlpha(0.6 + 0.4 * math.abs(math.sin(GetTime() * 4)))
        else
            s.fill:SetAlpha(1)
        end
    end
end

local function drawClock()
    if st.ended then return end
    if st.phase == "P" then
        clock:SetText(c(GREY, T("vs")))
        timeBar:SetValue(1)
        return
    end
    local left = math.max(0, (st.endAt or 0) - GetTime())
    clock:SetText(c(left < 60 and RED or WHITE, WLUI.Clock(left)))
    if st.total and st.total > 0 then timeBar:SetValue(left / st.total) end
end

local function showBar()
    placeBar()
    if not bar:IsShown() then UIFrameFadeIn(bar, 0.3, 0, 1) end
end

local function hideBar()
    bar:Hide()
    st = {}
end

local function myFaction()
    local f = UnitFactionGroup("player")
    return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end

local function onStatus(f)
    local city = f[2]
    if not city or city == "" then return end
    if st.ended or st.city ~= city then
        st = {}
        def.shown, def.trailPct, att.shown, att.trailPct = 100, 100, 100, 100
    end
    local n = {}
    for i = 4, 13 do n[i] = tonumber(f[i]) end
    st.city, st.phase = city, f[3] == "B" and "B" or "P"
    st.total = (n[5] and n[5] > 0) and n[5] or math.max(st.total or 0, n[4] or 0)
    st.endAt = GetTime() + (n[4] or 0)
    st.defFaction = (f[15] == "H") and "H" or "A"
    st.attFaction = OTHER[st.defFaction]
    st.role = f[14] == "D" and "D" or "A"
    st.defName, st.attName = f[6] or "", f[8] or ""
    st.lastS = GetTime()

    title:SetText(c(GOLD, TF("Battle for %s", city)) .. c(GREY, "  ·  ")
        .. c(GREY, st.phase == "P" and T("the leaders speak") or T("the battle")) .. c(GREY, "  ·  ")
        .. c(WHITE, st.role == "D" and T("you defend") or T("you attack")))
    local dPct, aPct = n[7] or 100, n[9] or 100
    paintSide(def, FACTION[st.defFaction], st.defName, dPct, n[10] or 0, n[11] or 0, dPct <= 0)
    paintSide(att, FACTION[st.attFaction], st.attName, aPct, n[12] or 0, n[13] or 0, aPct <= 0)
    timeBar:Show()
    drawClock()
    drawBars(1)
    showBar()
end

local HOW = {
    king = function(s) return TF("%s has fallen", s.defName ~= "" and s.defName or T("The city's leader")) end,
    warchief = function(s) return TF("%s has fallen", s.attName ~= "" and s.attName or T("The attackers' leader")) end,
    time = function(s) return T("Time ran out") end,
    nobody = function(s) return T("Nobody came to fight") end,
}

local function onEnd(f)
    local city, winner, how = f[2] or st.city or "?", f[3], f[4] or ""
    local mine = myFaction()
    local holds = winner == (st.defFaction or "A")
    local what = (HOW[how] and HOW[how](st) or T("The battle is over"))
        .. c(GREY, "  ·  ") .. c(GOLD, TF(holds and "%s holds" or "%s falls", city))
    local text
    if how ~= "nobody" and mine and (winner == "A" or winner == "H") then
        text = (winner == mine and c(MINE, T("Victory")) or c(THEIRS, T("Defeat"))) .. c(GREY, "  ·  ") .. c(WHITE, what)
    else
        text = c(WHITE, what)
    end
    -- the fallen leader's bar empties; the result stays a few seconds
    if how == "king" then def.target = 0; def.pct:SetText(c(GREY, T("fallen"))); def.crest:SetDesaturated(true) end
    if how == "warchief" then att.target = 0; att.pct:SetText(c(GREY, T("fallen"))); att.crest:SetDesaturated(true) end
    st.ended = GetTime()
    title:SetText(text)
    clock:SetText("")
    timeBar:Hide()
    showBar()
    local endedAt = st.ended
    WLUI:After(RESULT_FOR, function() if st.ended == endedAt then hideBar() end end)
end

WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") then return end
    if f[1] == "S" then onStatus(f)
    elseif f[1] == "E" then onEnd(f) end
end)

local acc = 0
bar:SetScript("OnUpdate", function(_, elapsed)
    drawBars(elapsed)
    acc = acc + elapsed
    if acc < 0.2 then return end
    acc = 0
    placeBar()
    if st.ended then return end
    if not st.lastS or GetTime() - st.lastS > STALE_AFTER then
        hideBar()
        return
    end
    drawClock()
end)

-- ── Test fakes ──────────────────────────────────────────────────────────────
local simId = 0
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end

-- the talk (3 ticks), then a compressed battle, one S every 3 s
local function simulate(roleCode, ending)
    simId = simId + 1
    local id, tick = simId, 0
    local king, warchief = "King Varian Wrynn", "Garrosh Hellscream"
    local function step()
        if id ~= simId then return end
        if tick < 3 then
            inject("S", "Stormwind", "P", 1200, 1200, king, 100, warchief, 100, 40, 40, 40, 40, roleCode, "A")
        else
            local t = tick - 3
            local v = math.max(0, 100 - t * (ending == "warchief" and 4 or 9))
            local g = math.max(0, 100 - t * (ending == "warchief" and 9 or 4))
            local done = (ending == "time" and t >= 10) or v == 0 or g == 0
            inject("S", "Stormwind", "B", math.max(0, 1200 - t * 3), 1200, king, v, warchief, g,
                math.max(3, 40 - t * 3), 40, math.max(6, 40 - t * 2), 40, roleCode, "A")
            if done then
                local how = ending == "time" and "time" or (v == 0 and "king" or "warchief")
                local winner = how == "king" and "H" or "A"
                WLUI:After(1.5, function() if id == simId then inject("E", "Stormwind", winner, how) end end)
                return
            end
        end
        tick = tick + 1
        WLUI:After(3, step)
    end
    step()
end

SLASH_WLCB1 = "/wlcb"
SlashCmdList["WLCB"] = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd, rest = (cmd or ""):lower(), (rest or ""):lower()
    if cmd == "test" then
        local r = rest:match("^d") and "D" or "A"
        local ending = rest:find("warchief") and "warchief" or rest:find("time") and "time" or "king"
        simulate(r, ending)
        WLUI:Print("Capital battle test running (" .. r .. ", " .. ending .. ").")
    elseif cmd == "stop" then
        simId = simId + 1
        hideBar()
    elseif cmd == "reset" then
        WLUI.db.capitalBarPos = nil
        placeBar()
        WLUI:Print(T("Capital battle bar back at the top."))
    else
        WLUI:Print("/wlcb test [A|D] [warchief|time]  ·  /wlcb stop  ·  /wlcb reset")
    end
end

end)
