-- WoWLegends_UI/MostWanted.lua
-- The Most wanted window: click a skull on the world map and it lists every
-- wanted character of the last WLMAP answer, highest wanted level first, with
-- a continent picker. Click a name to open their zone on the map.
-- It is a child of the world map, so it closes with it. The data is
-- WorldMap.lua's (WLUI.Map); this file never talks to the server itself.

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF = WLUI.T, WLUI.TF
local Map = WLUI.Map
if not Map then return end

local ROWS, ROW_H = 12, 20
local GOLD, GREY, WHITE, GREEN, RED = "ffd100", "a8a8a8", "ffffff", "6cff6c", "ff7a6a"
local function c(hex, text) return "|cff" .. hex .. tostring(text) .. "|r" end

local CONT_IDS = { 14, 15, 467, 486 }   -- continent map ids, in GetMapContinents() order

-- ── Zone names (map id -> localized name), built once on first use ──────────

local zoneNames
local function buildZoneNames()
    zoneNames = {}
    -- Walking the zones moves the map; put it back where it was afterwards.
    local cont, zone = GetCurrentMapContinent(), GetCurrentMapZone()
    for ci = 1, #CONT_IDS do
        local zones = { GetMapZones(ci) }
        for zi = 1, #zones do
            SetMapZoom(ci, zi)
            zoneNames[GetCurrentMapAreaID()] = zones[zi]
        end
    end
    if cont and cont > 0 and zone and zone > 0 then
        SetMapZoom(cont, zone)
    elseif cont then
        SetMapZoom(cont)
    else
        SetMapToCurrentZone()
    end
end

-- Build it at login while the map is closed, so nobody sees the map move.
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    if not zoneNames and not WorldMapFrame:IsShown() then
        buildZoneNames()
        SetMapToCurrentZone()
    end
end)

local function zoneName(m)
    if not zoneNames then buildZoneNames() end
    return zoneNames[m.areaId] or ""
end

local function continentName(i)
    return (select(i, GetMapContinents())) or "?"
end

-- ── Window ──────────────────────────────────────────────────────────────────

local win = CreateFrame("Frame", "WLUI_MostWanted", WorldMapFrame)
win:SetWidth(330)
win:SetHeight(ROWS * ROW_H + 86)
win:SetFrameStrata("FULLSCREEN_DIALOG")
win:SetToplevel(true)
win:SetBackdrop({
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",   -- plain white, tinted below
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
win:SetBackdropColor(0.06, 0.05, 0.04, 0.96)
win:SetBackdropBorderColor(0.6, 0.5, 0.35, 1)

-- Big map: inside it, top right. Small (windowed) map: next to it, so the
-- map stays visible.
local function place()
    win:ClearAllPoints()
    if WorldMapButton:GetScale() < 0.95 then
        win:SetPoint("TOPLEFT", WorldMapButton, "TOPRIGHT", 14, 24)
    else
        win:SetPoint("TOPRIGHT", WorldMapButton, "TOPRIGHT", -12, -30)
    end
end
win:EnableMouse(true)
win:SetMovable(true)
win:SetClampedToScreen(true)
win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", win.StartMoving)
win:SetScript("OnDragStop", win.StopMovingOrSizing)
win:Hide()

local skull = win:CreateTexture(nil, "ARTWORK")
skull:SetTexture(Map.ICONS.WANTED[1])
skull:SetTexCoord(Map.ICONS.WANTED[2], Map.ICONS.WANTED[3], Map.ICONS.WANTED[4], Map.ICONS.WANTED[5])
skull:SetWidth(18)
skull:SetHeight(18)
skull:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -11)

local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("LEFT", skull, "RIGHT", 6, 0)

local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", win, "TOPRIGHT", 0, 0)

-- Continent picker
local state = { cont = 0, selected = nil, list = {} }   -- cont 0 = all continents
local picker = CreateFrame("Frame", "WLUI_MostWantedContinent", win, "UIDropDownMenuTemplate")
picker:SetPoint("TOPLEFT", win, "TOPLEFT", -6, -32)
UIDropDownMenu_SetWidth(picker, 170)

local refresh   -- below

local function counts()
    local n, per = 0, {}
    for _, m in ipairs(Map.Wanted()) do
        n = n + 1
        local ci = Map.CONTINENT[m.contAreaId]
        if ci then per[ci] = (per[ci] or 0) + 1 end
    end
    return n, per
end

local function pick(_, value)
    state.cont = value
    FauxScrollFrame_SetOffset(WLUI_MostWantedScroll, 0)   -- the scroll frame is made below
    WLUI_MostWantedScrollScrollBar:SetValue(0)
    refresh()
end

UIDropDownMenu_Initialize(picker, function()
    local total, per = counts()
    local function add(text, value)
        local info = UIDropDownMenu_CreateInfo()
        info.text, info.arg1, info.func = text, value, pick
        info.checked = state.cont == value
        UIDropDownMenu_AddButton(info)
    end
    add(TF("All continents (%s)", total), 0)
    for i = 1, #CONT_IDS do
        add(continentName(i) .. " (" .. (per[i] or 0) .. ")", i)
    end
end)

-- Column heads
local function head(text, x, justify, width)
    local fs = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    fs:SetPoint("TOPLEFT", win, "TOPLEFT", x, -66)
    fs:SetWidth(width)
    fs:SetJustifyH(justify)
    fs:SetText(text)
end
head(T("Name"), 32, "LEFT", 120)
head(T("Zone"), 156, "LEFT", 110)
head(T("Level"), 266, "RIGHT", 40)

-- Rows
local scroll = CreateFrame("ScrollFrame", "WLUI_MostWantedScroll", win, "FauxScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", win, "TOPLEFT", 8, -80)
scroll:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -30, 8)

local empty = win:CreateFontString(nil, "OVERLAY", "GameFontDisable")
empty:SetPoint("TOP", win, "TOP", 0, -120)
empty:SetText(T("Nobody is wanted here right now."))

local rows = {}
for i = 1, ROWS do
    local r = CreateFrame("Button", nil, win)
    r.isRow = true
    r:SetHeight(ROW_H)
    r:SetWidth(290)
    r:SetPoint("TOPLEFT", win, "TOPLEFT", 10, -80 - (i - 1) * ROW_H)
    r:EnableMouseWheel(true)
    r:SetScript("OnMouseWheel", function(_, delta) ScrollFrameTemplate_OnMouseWheel(scroll, delta) end)
    r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r.sel = r:CreateTexture(nil, "BACKGROUND")
    r.sel:SetAllPoints(r)
    r.sel:SetTexture(1, 0.82, 0, 0.12)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetTexture(Map.ICONS.WANTED[1])
    r.icon:SetTexCoord(Map.ICONS.WANTED[2], Map.ICONS.WANTED[3], Map.ICONS.WANTED[4], Map.ICONS.WANTED[5])
    r.icon:SetWidth(14)
    r.icon:SetHeight(14)
    r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r, "LEFT", 22, 0)
    r.name:SetWidth(120)
    r.name:SetJustifyH("LEFT")
    r.zone = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.zone:SetPoint("LEFT", r, "LEFT", 146, 0)
    r.zone:SetWidth(110)
    r.zone:SetJustifyH("LEFT")
    r.level = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.level:SetPoint("RIGHT", r, "RIGHT", -4, 0)
    r:SetScript("OnEnter", Map.showTip)
    r:SetScript("OnLeave", function() (WorldMapTooltip or GameTooltip):Hide() end)
    r:SetScript("OnClick", function(self)
        if not self.m then return end
        state.selected = self.m.id
        Map.ShowZone(self.m)
        refresh()
    end)
    rows[i] = r
end

local function drawRows()
    local list = state.list
    FauxScrollFrame_Update(scroll, #list, ROWS, ROW_H)
    local offset = FauxScrollFrame_GetOffset(scroll)
    for i = 1, ROWS do
        local r, m = rows[i], list[offset + i]
        r.m = m
        if m then
            r.name:SetText(m.name .. " " .. (m.isBot and c(GREY, T("Bot")) or c(GREEN, T("Player"))))
            r.zone:SetText(c(GREY, zoneName(m)))
            r.level:SetText(m.extra or "")
            if m.id == state.selected then r.sel:Show() else r.sel:Hide() end
            r:Show()
        else
            r:Hide()
        end
    end
    if #list == 0 then empty:Show() else empty:Hide() end
end

scroll:SetScript("OnVerticalScroll", function(self, delta)
    FauxScrollFrame_OnVerticalScroll(self, delta, ROW_H, drawRows)
end)

refresh = function()
    local list = {}
    for _, m in ipairs(Map.Wanted()) do
        if state.cont == 0 or Map.CONTINENT[m.contAreaId] == state.cont then
            list[#list + 1] = m
        end
    end
    table.sort(list, function(a, b)
        local la, lb = tonumber(a.extra) or 0, tonumber(b.extra) or 0
        if la ~= lb then return la > lb end
        return a.name < b.name
    end)
    state.list = list
    title:SetText(c(RED, T("Most wanted")) .. c(GREY, "  " .. #list))
    UIDropDownMenu_SetText(picker, state.cont == 0 and T("All continents") or continentName(state.cont))
    drawRows()
end

-- ── Public ──────────────────────────────────────────────────────────────────

local MW = {}
WLUI.MostWanted = MW

-- Open on the continent of the skull that was clicked, with that name marked
-- and scrolled into view.
function MW:Open(m)
    state.cont = (m and Map.CONTINENT[m.contAreaId]) or 0
    state.selected = m and m.id
    place()
    win:Show()
    FauxScrollFrame_SetOffset(scroll, 0)   -- start at the top unless a name is picked
    WLUI_MostWantedScrollScrollBar:SetValue(0)
    refresh()
    for i, x in ipairs(state.list) do
        if x.id == state.selected then
            local maxOffset = math.max(0, #state.list - ROWS)
            local offset = math.min(math.max(0, i - math.ceil(ROWS / 2)), maxOffset)
            FauxScrollFrame_SetOffset(scroll, offset)
            WLUI_MostWantedScrollScrollBar:SetValue(offset * ROW_H)
            drawRows()
            break
        end
    end
end

Map.onAnswer = function()
    if win:IsShown() then refresh() end
end

end)
