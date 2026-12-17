-- WoWLegends_UI/TownRaid.lua
-- Town Raid bar: a small, quiet strip at the top of the screen while a siege
-- runs. Protocol WLTR:
--   S  town stage secsLeft barrUp barrTotal raidAlive raidTotal defAlive defTotal role secsTotal
--      holdAt reserve   (defenders see "hold at N · reserve N" when holdAt > 0;
--                        0 on newer servers)
--      control zoneDef zoneAtt   (the banner's ground: a control bar while control >= 0)
--   Accepted only with sender == the player (the server sends it that way).
--   E  town result            (R raiders won, H town held, X stopped)
-- No S for 15 s -> the bar hides (left the area, or the server restarted).
--
-- Test without the server:  /wltr test [A|D] [stall]   /wltr net   /wltr raw S;...
-- Move it: Shift-drag.  /wltr reset puts it back.

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, CF = WLUI.T, WLUI.TF, WLUI.CF

local PREFIX = "WLTR"
local STALE_AFTER = 15     -- seconds without an S before the bar hides
local RESULT_FOR = 8       -- seconds the end result stays up

local GOLD, GREY, WHITE, RED = "ffd100", "a8a8a8", "ffffff", "ff5a50"
local MINE, THEIRS = "6cff6c", "ff7a6a"

-- ── Frame ───────────────────────────────────────────────────────────────────

local bar = CreateFrame("Frame", "WLUI_TownRaidBar", UIParent)
bar:SetWidth(400)
bar:SetHeight(46)
bar:SetFrameStrata("MEDIUM")
bar:Hide()

-- A soft dark fade behind the text, only so it reads over bright ground:
-- strongest in the middle, gone at both ends. No border, no box.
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

local stats = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
stats:SetPoint("TOP", title, "BOTTOM", 0, -4)

-- The banner's ground (stage 2, Eye-of-the-Storm style): the town's share
-- fills from the left in the defenders' colour, the raiders' share is the
-- rest. Shown only while control >= 0.
local ctrl = CreateFrame("StatusBar", nil, bar)
ctrl:SetWidth(240)
ctrl:SetHeight(12)
ctrl:SetPoint("TOP", stats, "BOTTOM", 0, -5)
ctrl:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
ctrl:SetMinMaxValues(0, 100)
ctrl:Hide()
local ctrlBack = ctrl:CreateTexture(nil, "BACKGROUND")
ctrlBack:SetAllPoints(ctrl)
ctrlBack:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
local ctrlMid = ctrl:CreateTexture(nil, "OVERLAY")   -- a hairline at 50 %
ctrlMid:SetTexture(1, 1, 1, 0.35)
ctrlMid:SetWidth(1)
ctrlMid:SetPoint("TOP", ctrl, "TOP")
ctrlMid:SetPoint("BOTTOM", ctrl, "BOTTOM")
local ctrlText = ctrl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
ctrlText:SetPoint("CENTER", ctrl, "CENTER", 0, 0)
local ctrlDef = ctrl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
ctrlDef:SetPoint("RIGHT", ctrl, "LEFT", -6, 0)
local ctrlAtt = ctrl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
ctrlAtt:SetPoint("LEFT", ctrl, "RIGHT", 6, 0)

-- Time left as a hairline under the numbers.
local timeBar = CreateFrame("StatusBar", nil, bar)
timeBar:SetWidth(220)
timeBar:SetHeight(2)
timeBar:SetPoint("TOP", stats, "BOTTOM", 0, -5)
timeBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
timeBar:SetStatusBarColor(1, 0.79, 0.3, 0.9)
timeBar:SetMinMaxValues(0, 1)
local track = timeBar:CreateTexture(nil, "BACKGROUND")
track:SetAllPoints(timeBar)
track:SetTexture(1, 1, 1, 0.08)

-- Shift-drag to move; the spot is remembered.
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
    WLUI.db.townRaidPos = { point, relPoint, x, y }
end)

local function placeBar()
    bar:ClearAllPoints()
    local p = WLUI.db and WLUI.db.townRaidPos
    if p then
        bar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        bar:SetPoint("TOP", UIParent, "TOP", 0, -28)
    end
end
WLUI:OnLoad(placeBar)
placeBar()

-- ── State & drawing ─────────────────────────────────────────────────────────

local s = {}   -- the siege currently shown

local function c(hex, text) return "|cff" .. hex .. text .. "|r" end

local function stageName(stage)
    if stage == 1 then return T("Barricades") end
    if stage == 2 then return T("Inside the town") end
    return TF("Stage %s", tostring(stage or "?"))
end

local function clockText(secs)
    secs = math.max(0, math.floor(secs + 0.5))
    return string.format("%d:%02d", math.floor(secs / 60), secs % 60)
end

local function drawTitle()
    local left = math.max(0, s.endAt - GetTime())
    local sep = c(GREY, "  ·  ")
    title:SetText(c(GOLD, s.town) .. sep .. c(GREY, stageName(s.stage)) .. sep
        .. c(left < 60 and RED or WHITE, clockText(left)))
    if s.total and s.total > 0 then timeBar:SetValue(left / s.total) end
end

local function drawStats()
    local function side(label, alive, total, mine)
        return c(mine and MINE or THEIRS, label) .. " " .. alive .. "/" .. total
    end
    local parts = {}
    if s.stage == 1 then
        parts[#parts + 1] = c(GREY, T("Barricades")) .. " " .. s.barrUp .. "/" .. s.barrTotal
    end
    local raiders = side(T("Raiders"), s.raidAlive, s.raidTotal, s.role == "A")
    -- Defenders see when the town holds by numbers: raiders standing <= holdAt
    -- for ~30 s (stage 2, real defenders only; the server sends 0 otherwise).
    if s.role == "D" and s.holdAt > 0 then
        local holding = s.raidAlive <= s.holdAt
        raiders = raiders .. c(GREY, " · ") .. CF(GREY, "hold at %s", c(holding and MINE or WHITE, s.holdAt))
        if s.reserve > 0 then
            raiders = raiders .. c(GREY, " · ") .. CF(GREY, "reserve %s", c(WHITE, s.reserve))
        end
    end
    parts[#parts + 1] = raiders
    parts[#parts + 1] = side(T("Defenders"), s.defAlive, s.defTotal, s.role == "D")
    stats:SetText(table.concat(parts, "      "))
end

-- Each side of the banner's ground is drawn in its FACTION's colour with its
-- logo: Alliance blue, Horde red, whichever side holds the town
-- (the ground's capture light uses the same colours). The town's
-- faction is the player's own when role is D, the other one when A.
local FACTION = {
    Alliance = { rgb = { 0.2, 0.45, 1 }, hex = "5a9bff", icon = "Interface\\TargetingFrame\\UI-PVP-Alliance" },
    Horde    = { rgb = { 0.85, 0.2, 0.15 }, hex = "ff5a50", icon = "Interface\\TargetingFrame\\UI-PVP-Horde" },
}
local OTHER = { Alliance = "Horde", Horde = "Alliance" }
-- The target frame's PvP crests: the crest fills the top-left 40x40 of 64x64.

local function sides()
    local mine = UnitFactionGroup("player")
    if not OTHER[mine] then return FACTION.Alliance, FACTION.Horde end
    local town = s.role == "A" and OTHER[mine] or mine
    return FACTION[town], FACTION[OTHER[town]]
end

local function logo(f) return "|T" .. f.icon .. ":20:20:0:0:64:64:0:40:0:40|t" end

local function drawControl()
    timeBar:ClearAllPoints()
    if not s.control or s.control < 0 then
        ctrl:Hide()
        bar:SetHeight(46)
        timeBar:SetPoint("TOP", stats, "BOTTOM", 0, -5)
        return
    end
    local town, raid = sides()
    ctrl:SetStatusBarColor(town.rgb[1], town.rgb[2], town.rgb[3], 0.9)
    ctrlBack:SetVertexColor(raid.rgb[1], raid.rgb[2], raid.rgb[3], 0.55)
    ctrl:SetValue(s.control)
    ctrlText:SetText(TF("Town %s · Raiders %s", s.control .. "%", (100 - s.control) .. "%"))
    ctrlDef:SetText(c(town.hex, TF(s.zoneDef == 1 and "Defender %s" or "Defenders %s", s.zoneDef)) .. " " .. logo(town))
    ctrlAtt:SetText(logo(raid) .. " " .. c(raid.hex, TF(s.zoneAtt == 1 and "%s Raider" or "%s Raiders", s.zoneAtt)))
    ctrl:Show()
    bar:SetHeight(64)
    timeBar:SetPoint("TOP", ctrl, "BOTTOM", 0, -6)
end

local function showBar()
    -- switched off in the WoW Legends window (Events): the data still comes in
    if WLUI.db and WLUI.db.hideTownRaidBar then return end
    if not bar:IsShown() then UIFrameFadeIn(bar, 0.3, 0, 1) end
end

local function hideBar()
    bar:Hide()
    s = {}
end

-- ── Messages ────────────────────────────────────────────────────────────────

local function onStatus(f)
    local town = f[2]
    local n = {}
    for i = 3, 17 do if i ~= 11 then n[i] = tonumber(f[i]) end end
    if not town or town == "" or not n[3] or not n[4] then return end

    -- A new siege (or the first message after the last one ended) starts fresh.
    if s.ended or s.town ~= town then s = {} end

    s.town, s.stage = town, n[3]
    s.endAt = GetTime() + n[4]
    -- secsTotal (field 12) makes the time line exact; older servers lack it,
    -- then the longest secsLeft seen stands in.
    if n[12] and n[12] > 0 then
        s.total = n[12]
    else
        s.total = math.max(s.total or 0, n[4])
    end
    s.barrUp, s.barrTotal = n[5] or 0, n[6] or 0
    s.raidAlive, s.raidTotal = n[7] or 0, n[8] or 0
    s.defAlive, s.defTotal = n[9] or 0, n[10] or 0
    s.role = f[11]
    s.holdAt, s.reserve = n[13] or 0, n[14] or 0   -- 0 = not in play
    -- the banner's ground. -1 / missing = not in play.
    s.control, s.zoneDef, s.zoneAtt = n[15] or -1, n[16] or 0, n[17] or 0
    s.lastS = GetTime()

    timeBar:Show()
    drawControl()
    drawStats()
    drawTitle()
    showBar()
end

local function onEnd(f)
    local town, result = f[2] or s.town or "?", f[3]
    local text
    if result == "R" then
        text = TF("Raiders took %s", town)
    elseif result == "H" then
        text = TF("%s held", town)
    else
        text = TF("Siege of %s stopped", town)
    end

    local won = (result == "R" and s.role == "A") or (result == "H" and s.role == "D")
    local lost = (result == "R" and s.role == "D") or (result == "H" and s.role == "A")
    if won then
        text = c(MINE, T("Victory")) .. c(GREY, "  ·  ") .. c(GOLD, text)
    elseif lost then
        text = c(THEIRS, T("Defeat")) .. c(GREY, "  ·  ") .. c(GOLD, text)
    else
        text = c(GOLD, text)
    end

    s = { ended = GetTime(), town = town }
    title:SetText(text)
    stats:SetText("")
    timeBar:Hide()
    drawControl()
    showBar()

    local endedAt = s.ended
    WLUI:After(RESULT_FOR, function()
        if s.ended == endedAt then hideBar() end
    end)
end

WLUI:RegisterPrefix(PREFIX, function(f, sender)
    -- The server sends WLTR with the receiving player as its own sender, and
    -- nobody else can whisper under your name: anything else is a fake.
    if sender ~= UnitName("player") then return end
    if f[1] == "S" then
        onStatus(f)
    elseif f[1] == "E" then
        onEnd(f)
    end
    -- anything else: a newer message type this client doesn't know yet
end)

-- Tick the clock locally between server messages, and hide when they stop.
local acc = 0
bar:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.2 then return end
    acc = 0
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

-- A compressed siege: one S every 3 s, barricades fall, stage 2, then E.
-- "stall" stops sending after 5 ticks so the 15 s timeout can be seen.
local function simulate(role, stall)
    simId = simId + 1
    local id, tick = simId, 0
    local function step()
        if id ~= simId then return end
        local secs = 600 - tick * 3
        local barr = math.max(0, 5 - math.floor(tick / 2))
        local stage = barr > 0 and 1 or 2
        local raid = math.max(4, 24 - tick)
        local def = math.max(2, 20 - math.floor(tick * 1.2))
        if tick >= 15 then
            inject("E", "Crossroads", "R")
            return
        end
        -- stage 2: the banner's ground, a tug of war from 50; raiders push it down
        local control = stage == 2 and math.max(0, 50 - (tick - 10) * 15) or -1
        local zoneDef = stage == 2 and 2 or 0
        local zoneAtt = stage == 2 and 6 or 0
        inject("S", "Crossroads", stage, secs, barr, 5, raid, 24, def, 20, role, 900, 0, 0, control, zoneDef, zoneAtt)
        tick = tick + 1
        if stall and tick >= 5 then return end
        WLUI:After(3, step)
    end
    step()
end

SLASH_WLTOWNRAID1 = "/wltr"
SlashCmdList["WLTOWNRAID"] = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "test" then
        local role = rest:upper():match("^D") and "D" or "A"
        local stall = rest:lower():find("stall") ~= nil
        simulate(role, stall)
        WLUI:Print("Town Raid test running (" .. role .. (stall and ", stall" or "") .. ").")
    elseif cmd == "net" then
        -- One real round trip through the server: an addon whisper to myself.
        SendAddonMessage(PREFIX, "S\tCrossroads\t1\t480\t3\t5\t18\t24\t12\t20\tA\t900", "WHISPER", UnitName("player"))
        WLUI:Print("Sent one WLTR S to myself through the server.")
    elseif cmd == "raw" and rest ~= "" then
        local f = { strsplit(";", rest) }
        inject(unpack(f))
    elseif cmd == "stop" then
        simId = simId + 1
        hideBar()
    elseif cmd == "reset" then
        WLUI.db.townRaidPos = nil
        placeBar()
        WLUI:Print(T("Town Raid bar back at the top."))
    else
        WLUI:Print("/wltr test [A|D] [stall]  ·  /wltr net  ·  /wltr raw S;Town;1;300;3;5;18;24;12;20;A;900  ·  /wltr stop  ·  /wltr reset")
    end
end

end)
