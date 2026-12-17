-- WoWLegends_UI/TownRaidWarning.lua
-- The town raid warning: when a raid is announced, a quiet strip in the top
-- stack (under the raid / battlefront / hunter bars) with the town, the
-- attackers' crest, their level band, the countdown to the strike, your side,
-- and "Show on map". It goes away when the attack is called off, when the
-- siege bar takes over (the first S for that town), or two minutes after the
-- strike time. Protocol WLTR:
--   W town attackers(A|H) minLvl maxLvl secsToStrike role(A|D) areaId x y contAreaId cx cy joinLvl
--   C town                (the warned raid was called off)
--
-- Test without the server:  /wlwarn test [D|A] [seconds]   /wlwarn off

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, CF = WLUI.T, WLUI.TF, WLUI.CF

local PREFIX = "WLTR"
local LINGER = 120          -- seconds after the strike time before it hides by itself
local FLAG_KEY = "raidwarn"

local GOLD, GREY, WHITE, GREEN = "ffd100", "a8a8a8", "ffffff", "6cff6c"
local function c(hex, text) return "|cff" .. hex .. tostring(text) .. "|r" end
local FACTION = {
    A = { name = T("Alliance"), hex = "5a9bff", icon = "Interface\\TargetingFrame\\UI-PVP-Alliance" },
    H = { name = T("Horde"), hex = "ff5a50", icon = "Interface\\TargetingFrame\\UI-PVP-Horde" },
}

local f = CreateFrame("Frame", "WLUI_RaidWarning", UIParent)
f:SetWidth(400)
f:SetHeight(62)
f:SetFrameStrata("MEDIUM")
f:Hide()

do  -- the soft fade of the bars: no border, no box
    local l = f:CreateTexture(nil, "BACKGROUND")
    l:SetTexture(1, 1, 1, 1)
    l:SetPoint("TOPLEFT", f, "TOPLEFT")
    l:SetPoint("BOTTOMRIGHT", f, "BOTTOM")
    l:SetGradientAlpha("HORIZONTAL", 0, 0, 0, 0, 0, 0, 0, 0.45)
    local r = f:CreateTexture(nil, "BACKGROUND")
    r:SetTexture(1, 1, 1, 1)
    r:SetPoint("TOPLEFT", f, "TOP")
    r:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT")
    r:SetGradientAlpha("HORIZONTAL", 0, 0, 0, 0.45, 0, 0, 0, 0)
end

local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", f, "TOP", 0, -6)
local line2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
line2:SetPoint("TOP", title, "BOTTOM", 0, -4)

local mapBtn = CreateFrame("Button", nil, f)
mapBtn:SetHeight(14)
mapBtn:SetPoint("TOP", line2, "BOTTOM", 0, -4)
local mapText = mapBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
mapText:SetPoint("CENTER", mapBtn, "CENTER")
mapText:SetText(T("Show on map"))
mapBtn:SetWidth(mapText:GetStringWidth() + 8)
mapBtn:SetScript("OnEnter", function() mapText:SetTextColor(1, 1, 1) end)
mapBtn:SetScript("OnLeave", function() mapText:SetTextColor(1, 0.82, 0) end)

local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
close:SetScale(0.7)
close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -40, 0)

f:EnableMouse(true)
f:SetMovable(true)
f:SetClampedToScreen(true)
f:RegisterForDrag("LeftButton")
local moving = false
f:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then moving = true; self:StartMoving() end end)
f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    moving = false
    local point, _, relPoint, x, y = self:GetPoint()
    WLUI.db.raidWarnPos = { point, relPoint, x, y }
end)
local function place()
    if not moving then WLUI:PlaceInStack(f, WLUI.db and WLUI.db.raidWarnPos) end
end

local w = {}   -- the warning shown

local function onMap()
    return (w.areaId or 0) > 0 or (w.cont or 0) > 0
end

local function draw()
    if w.cancelled then return end
    local att = FACTION[w.att] or FACTION.H
    local crest = "|T" .. att.icon .. ":20:20:0:0:64:64:0:40:0:40|t"
    title:SetText(crest .. " " .. CF(WHITE, "%s marching on %s", c(att.hex, att.name), c(GOLD, w.town)))
    local left = (w.endAt or 0) - GetTime()
    local when = left > 0.5 and CF(GREY, "Strikes in %s", c(left < 60 and "ff5a50" or WHITE, WLUI.Clock(left)))
        or c("ff5a50", T("Striking now"))
    local band = CF(GREY, "levels %s", c(WHITE, w.min .. "-" .. w.max))
    local side = w.role == "D" and c(GREEN, T("your town - defend it")) or c(GREEN, T("your side attacks"))
    line2:SetText(when .. c(GREY, "  ·  ") .. band .. c(GREY, "  ·  ") .. side)
end

local function hide()
    w = {}
    f:Hide()
    if WLUI.Map and WLUI.Map.Unflag then WLUI.Map.Unflag(FLAG_KEY) end
end

mapBtn:SetScript("OnClick", function()
    if not onMap() or not WLUI.Map then return end
    local town, att = w.town, (FACTION[w.att] or FACTION.H).name
    WLUI.Map.Flag({
        key = FLAG_KEY, name = town, kind = "EVT",
        areaId = w.areaId, x = w.x, y = w.y, contAreaId = w.cont, cx = w.cx, cy = w.cy,
        secs = math.max(60, (w.endAt or 0) - GetTime() + LINGER),
        lines = function()
            local left = (w.endAt or 0) - GetTime()
            return { TF("Town raid: the %s attack", att),
                     left > 0.5 and TF("Strikes in %s", WLUI.Clock(left)) or T("Striking now") }
        end,
    })
end)
close:SetScript("OnClick", hide)

local function onWarn(m)
    local n = {}
    for i = 4, 14 do n[i] = tonumber(m[i]) end
    if not m[2] or m[2] == "" then return end
    w = {
        town = m[2], att = m[3], min = n[4] or 0, max = n[5] or 0,
        endAt = GetTime() + (n[6] or 0), role = m[7],
        areaId = n[8] or 0, x = n[9] or 0, y = n[10] or 0, cont = n[11] or 0, cx = n[12] or 0, cy = n[13] or 0,
        join = n[14] or 0,
    }
    if onMap() then mapBtn:Show() else mapBtn:Hide() end
    f:SetHeight(onMap() and 62 or 46)
    draw()
    place()
    if not f:IsShown() then UIFrameFadeIn(f, 0.3, 0, 1) end
    PlaySound("RaidWarning")
end

local function onCancel(m)
    if not w.town or (m[2] and m[2] ~= w.town) then return end
    w.cancelled = GetTime()
    title:SetText(c(GOLD, w.town) .. c(GREY, "  ·  ") .. c(WHITE, T("the attack never came")))
    line2:SetText("")
    mapBtn:Hide()
    f:SetHeight(32)
    if WLUI.Map and WLUI.Map.Unflag then WLUI.Map.Unflag(FLAG_KEY) end
    local at = w.cancelled
    WLUI:After(6, function() if w.cancelled == at then hide() end end)
end

WLUI:RegisterPrefix(PREFIX, function(m, sender)
    if sender ~= UnitName("player") then return end
    if m[1] == "W" then
        onWarn(m)
    elseif m[1] == "C" then
        onCancel(m)
    elseif m[1] == "S" and w.town and m[2] == w.town then
        hide()   -- it struck: the siege bar takes over for players there
    end
end)

local acc = 0
f:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.25 then return end
    acc = 0
    place()
    if not w.town or w.cancelled then return end
    if GetTime() > (w.endAt or 0) + LINGER then hide(); return end
    draw()
end)
WLUI:OnLoad(place)

-- ── Test fake ───────────────────────────────────────────────────────────────
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end

SLASH_WLWARN1 = "/wlwarn"
SlashCmdList["WLWARN"] = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "test" then
        local role = rest:upper():match("^A") and "A" or "D"
        local secs = tonumber(rest:match("(%d+)")) or 300
        local mine = UnitFactionGroup("player") == "Alliance" and "A" or "H"
        local att = role == "D" and (mine == "A" and "H" or "A") or mine
        -- the Crossroads, as measured in game
        inject("W", "Crossroads", att, 10, 25, secs, role, 12, "0.526", "0.310", 14, "0.537", "0.541", 10)
    elseif cmd == "off" then
        inject("C", w.town or "Crossroads")
    elseif cmd == "reset" then
        WLUI.db.raidWarnPos = nil
        place()
    else
        WLUI:Print("/wlwarn test [D|A] [seconds]  ·  /wlwarn off  ·  /wlwarn reset")
    end
end

end)
