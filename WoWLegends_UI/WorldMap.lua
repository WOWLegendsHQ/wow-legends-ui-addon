-- WoWLegends_UI/WorldMap.lua
-- World map markers: world events, Warband camps and the wanted characters,
-- drawn on the in-game world map (zone and continent view). Protocol WLMAP:
--   client -> server   Q  reqId                       (addon whisper to myself)
--   server -> client   M  kind id name areaId x y isBot extra contAreaId cx cy reqId
--                      D  count reqId
-- Pull only: asks when the map opens and every 10 s while it stays open;
-- nothing is sent while the map is closed. Without the server half nothing
-- happens: no answer, no markers.
--
-- Filters (the "WoW Legends" menu on the map): events, camps, most wanted,
-- bots, real players.  Test without the server: /wlmap test   /wlmap id

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, CF = WLUI.T, WLUI.CF

local PREFIX = "WLMAP"
local ASK_EVERY = 10       -- seconds between questions while the map is open
local KEEP_FOR = 90        -- seconds an answer stays valid without a newer one
local PIN = { EVT = 24, CAMP = 22, WANTED = 20 }          -- zone view
-- Continent view: smaller, most of all the skulls - there can be ~300 of them.
local ON_CONTINENT = { EVT = 0.8, CAMP = 0.75, WANTED = 0.6 }
local MAX_MARKERS = 300    -- the server caps its answer at 300 too
local MEDIA = "Interface\\AddOns\\WoWLegends_UI\\media\\"

-- The continents' map ids (GetCurrentMapAreaID) -> their index in GetMapContinents().
local CONTINENT = { [14] = 1, [15] = 2, [467] = 3, [486] = 4 }

local GOLD, GREY, WHITE, GREEN, RED = "ffd100", "a8a8a8", "ffffff", "6cff6c", "ff7a6a"
local ALLIANCE, HORDE = "4a9dff", "ff4a4a"
local function c(hex, text) return "|cff" .. hex .. tostring(text) .. "|r" end

local DEFAULTS = { EVT = true, CAMP = true, WANTED = true, bots = true, players = true }
local opt = DEFAULTS
WLUI:OnLoad(function()
    WLUI.db.map = WLUI.db.map or {}
    for k, v in pairs(DEFAULTS) do
        if WLUI.db.map[k] == nil then WLUI.db.map[k] = v end
    end
    opt = WLUI.db.map
end)

-- ── Markers ─────────────────────────────────────────────────────────────────

local markers, pending = {}, nil   -- markers = last complete answer
local flags = {}                   -- points another module pins for a while (Map.Flag)
local reqId, answeredAt, expiresAt = 0, 0, 0

local ICONS = {
    EVT    = { "Interface\\WorldStateFrame\\CombatSwords", 0, 0.5, 0, 0.5 },
    CAMP   = { MEDIA .. "camp", 0, 1, 0, 1 },
    WANTED = { "Interface\\TargetingFrame\\UI-RaidTargetingIcons", 0.75, 1, 0.25, 0.5 },
}

local EVENT_NAMES = {
    battlefront = T("Faction Battlefront"),
    raid = T("Town Raid"),
    townghost = T("Fallen town"),
    hunter = T("Bounty Hunter"),
}

local function clockText(secs)
    secs = math.max(0, math.floor(secs + 0.5))
    if secs >= 3600 then
        return string.format("%d:%02d:%02d", math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60)
    end
    return string.format("%d:%02d", math.floor(secs / 60), secs % 60)
end

local function tip()
    return WorldMapTooltip or GameTooltip
end

local function showTip(pin)
    local m = pin.m
    if not m then return end
    local t = tip()
    t:SetOwner(pin, "ANCHOR_RIGHT")
    if m.flag then
        t:AddLine(c(GOLD, m.name))
        for _, line in ipairs(m.lines and m.lines() or {}) do t:AddLine(line, 1, 1, 1) end
        t:Show()
        return
    end
    local who = m.isBot and c(GREY, T("Bot")) or c(GREEN, T("Player"))
    if m.kind == "EVT" then
        local ek, secs, pct = strsplit(",", m.extra or "")
        t:AddLine(c(GOLD, m.name))
        t:AddLine(EVENT_NAMES[(ek or ""):lower()] or ek or T("World event"), 1, 1, 1)
        secs = tonumber(secs)
        if secs then
            local left = secs - (GetTime() - m.at)
            t:AddLine(CF(GREY, "Ends in %s", c(WHITE, clockText(left))))
        end
        pct = tonumber(pct)
        if pct then
            t:AddLine(c(ALLIANCE, T("Alliance") .. " " .. pct .. "%") .. c(GREY, "  ·  ") .. c(HORDE, T("Horde") .. " " .. (100 - pct) .. "%"))
        end
    elseif m.kind == "CAMP" then
        t:AddLine(c(GOLD, T("Warband Camp")))
        t:AddLine(m.name, 1, 1, 1)
    elseif m.kind == "WANTED" then
        t:AddLine(c(RED, T("Most wanted")))
        t:AddLine(m.name .. "  " .. who, 1, 1, 1)
        if m.extra and m.extra ~= "" then
            t:AddLine(CF(GREY, "Wanted level %s", c(WHITE, m.extra)))
        end
        if pin.GetObjectType and pin:GetObjectType() == "Button" and not pin.isRow then
            t:AddLine(c(GREY, T("Click for the full list")))
        end
    end
    t:Show()
end

local pins = {}
local function getPin(i)
    local p = pins[i]
    if p then return p end
    p = CreateFrame("Button", nil, WorldMapButton)
    p.tex = p:CreateTexture(nil, "OVERLAY")
    p.tex:SetAllPoints(p)
    p:SetScript("OnEnter", function(self)
        self:SetFrameLevel(self.level + 2)   -- on top of its neighbours
        showTip(self)
    end)
    p:SetScript("OnLeave", function(self)
        self:SetFrameLevel(self.level)
        tip():Hide()
    end)
    -- A skull opens the Most wanted list (MostWanted.lua), left or right click.
    -- Right click on any other pin zooms the map out, as it would without the pin.
    p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- On a continent map the click also opens the skull's zone.
    p:SetScript("OnClick", function(self, button)
        if self.m and self.m.kind == "WANTED" and WLUI.MostWanted then
            local m = self.m
            tip():Hide()
            if GetCurrentMapAreaID() ~= m.areaId then WLUI.Map.ShowZone(m) end
            WLUI.MostWanted:Open(m)
        elseif button == "RightButton" and WorldMapZoomOutButton_OnClick then
            WorldMapZoomOutButton_OnClick()
        end
    end)
    pins[i] = p
    return p
end

local function wanted(m)
    if m.flag then return true end
    if not opt[m.kind] then return false end
    if m.isBot then return opt.bots end
    return opt.players
end

local setUiScale         -- keeps the menu button readable on the small map (below)

-- The small (windowed) map scales WorldMapButton down (0.573 in 3.3.5); our
-- pins sit on it, so grow them back to the same size as on the big map.
local function mapGrow()
    local s = WorldMapButton:GetScale() or 1
    if s >= 0.95 or s <= 0 then return 1 end
    return 1 / s
end

local function draw()
    local grow = mapGrow()
    if setUiScale then setUiScale(grow) end
    local n = 0
    local list = {}
    if GetTime() < expiresAt then
        for _, m in ipairs(markers) do list[#list + 1] = m end
    end
    for i = #flags, 1, -1 do
        if GetTime() > flags[i].untilAt then table.remove(flags, i) end
    end
    for _, m in ipairs(flags) do list[#list + 1] = m end
    if WorldMapFrame:IsShown() and #list > 0 then
        local cur = GetCurrentMapAreaID()
        local w, h = WorldMapButton:GetWidth(), WorldMapButton:GetHeight()
        local level = WorldMapButton:GetFrameLevel() + 6
        for _, m in ipairs(list) do
            local x, y, zoom
            if m.areaId == cur then
                x, y, zoom = m.x, m.y, 1
            elseif m.contAreaId == cur then
                x, y, zoom = m.cx, m.cy, ON_CONTINENT[m.kind] or 1
            end
            if x and y and wanted(m) then
                n = n + 1
                local p = getPin(n)
                local icon = ICONS[m.kind] or ICONS.EVT
                local size = (PIN[m.kind] or PIN.EVT) * zoom * grow
                p:SetWidth(size)
                p:SetHeight(size)
                -- small continent pins are easy to miss: catch clicks a few px around them
                local pad = zoom < 1 and -3 or 0
                p:SetHitRectInsets(pad, pad, pad, pad)
                p.tex:SetTexture(icon[1])
                p.tex:SetTexCoord(icon[2], icon[3], icon[4], icon[5])
                p.tex:SetVertexColor(1, 1, 1, 1)
                p.m = m
                -- most wanted on top, then events, then camps
                p.level = level + ((m.flag or m.kind == "WANTED") and 2 or m.kind == "EVT" and 1 or 0)
                p:SetFrameLevel(p.level)
                p:ClearAllPoints()
                p:SetPoint("CENTER", WorldMapButton, "TOPLEFT", x * w, -y * h)
                p:Show()
            end
        end
    end
    for i = n + 1, #pins do
        pins[i]:Hide()
        pins[i].m = nil
    end
end

-- ── Messages ────────────────────────────────────────────────────────────────

local function onMarker(f)
    if tonumber(f[13]) ~= reqId or not pending then return end
    if #pending >= MAX_MARKERS then return end
    local m = {
        kind = f[2], id = f[3], name = f[4] or "?",
        areaId = tonumber(f[5]), x = tonumber(f[6]), y = tonumber(f[7]),
        isBot = f[8] == "1", extra = f[9],
        contAreaId = tonumber(f[10]), cx = tonumber(f[11]), cy = tonumber(f[12]),
        at = GetTime(),
    }
    if ICONS[m.kind] then pending[#pending + 1] = m end
end

local function onDone(f, keep)
    if tonumber(f[3]) ~= reqId or not pending then return end
    markers, pending = pending, nil
    answeredAt = GetTime()
    expiresAt = answeredAt + (keep or KEEP_FOR)
    draw()
    if WLUI.Map.onAnswer then WLUI.Map.onAnswer() end
end

WLUI:RegisterPrefix(PREFIX, function(f, sender)
    -- Like WLTR: the server answers with the player as the sender.
    if sender ~= UnitName("player") then return end
    if f[1] == "M" then
        onMarker(f)
    elseif f[1] == "D" then
        onDone(f)
    end
    -- "Q" is my own question coming back; anything else is newer than me.
end)

local function ask()
    reqId = reqId + 1
    pending = {}
    SendAddonMessage(PREFIX, "Q\t" .. reqId, "WHISPER", UnitName("player"))
end

-- Ask when the map opens and every ASK_EVERY s while it stays open. The
-- server answers at most once per 5 s per player anyway.
local asker = CreateFrame("Frame", nil, WorldMapFrame)
local lastAsk, tick = 0, 0
asker:SetScript("OnShow", function()
    if GetTime() - lastAsk >= 5 then
        lastAsk = GetTime()
        ask()
    end
    draw()
end)
-- Closing the map never leaves a pin's tooltip behind.
asker:SetScript("OnHide", function()
    local t = tip()
    local owner = t:IsShown() and t:GetOwner()
    if owner and owner.m then t:Hide() end
end)
asker:SetScript("OnUpdate", function(_, elapsed)
    tick = tick + elapsed
    if tick < 1 then return end
    tick = 0
    if GetTime() - lastAsk >= ASK_EVERY then
        lastAsk = GetTime()
        ask()
    end
    if expiresAt > 0 and GetTime() >= expiresAt then
        expiresAt = 0
        draw()
    end
end)

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("WORLD_MAP_UPDATE")
watcher:SetScript("OnEvent", draw)
for _, fn in ipairs({ "WorldMap_ToggleSizeUp", "WorldMap_ToggleSizeDown" }) do
    if _G[fn] then hooksecurefunc(fn, draw) end
end

-- ── Filter menu on the map ──────────────────────────────────────────────────

local menu = CreateFrame("Frame", "WLUI_WorldMapMenu", WorldMapFrame, "UIDropDownMenuTemplate")

local function toggle(_, key)
    opt[key] = not opt[key]
    draw()
    if WLUI.Main and WLUI.Main.RefreshMap then WLUI.Main.RefreshMap() end
end

UIDropDownMenu_Initialize(menu, function()
    local function add(text, key)
        local info = UIDropDownMenu_CreateInfo()
        info.text, info.arg1 = text, key
        info.checked = opt[key]
        info.keepShownOnClick = 1
        info.func = toggle
        UIDropDownMenu_AddButton(info)
    end
    local head = UIDropDownMenu_CreateInfo()
    head.text, head.isTitle, head.notCheckable = "WoW Legends", 1, 1
    UIDropDownMenu_AddButton(head)
    add(T("World events"), "EVT")
    add(T("Warband camps"), "CAMP")
    add(T("Most wanted"), "WANTED")
    local sep = UIDropDownMenu_CreateInfo()
    sep.text, sep.isTitle, sep.notCheckable = T("Show"), 1, 1
    UIDropDownMenu_AddButton(sep)
    add(T("Bots"), "bots")
    add(T("Real players"), "players")
end, "MENU")

local button = CreateFrame("Button", nil, WorldMapButton)
button:SetHeight(18)
button:SetFrameLevel(WorldMapButton:GetFrameLevel() + 8)
button:SetPoint("TOPRIGHT", WorldMapButton, "TOPRIGHT", -8, -6)
local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
label:SetPoint("RIGHT", button, "RIGHT")
label:SetText("WoW Legends")
button:SetWidth(label:GetStringWidth() + 4)
button:SetScript("OnEnter", function() label:SetTextColor(1, 1, 1) end)
button:SetScript("OnLeave", function() label:SetTextColor(1, 0.82, 0) end)
button:SetScript("OnClick", function(self)
    ToggleDropDownMenu(1, nil, menu, self, 0, 0)
end)

setUiScale = function(s)
    if button:GetScale() ~= s then button:SetScale(s) end
end

-- ── For the Most wanted window (MostWanted.lua) ─────────────────────────────

local Map = {}
WLUI.Map = Map
Map.ICONS = ICONS
Map.CONTINENT = CONTINENT
Map.showTip = showTip

-- The wanted characters of the last answer that pass the bots/players filter.
function Map.Wanted()
    local list = {}
    if GetTime() < expiresAt then
        for _, m in ipairs(markers) do
            if m.kind == "WANTED" and (m.isBot and opt.bots or not m.isBot and opt.players) then
                list[#list + 1] = m
            end
        end
    end
    return list
end

-- Open the zone a marker is in.
function Map.ShowZone(m)
    -- 3.3.5's SetMapByID takes the WorldMapArea row id = our map id - 1
    -- (measured: SetMapByID(496) shows map 497, Zul'Drak).
    if SetMapByID and m.areaId and pcall(SetMapByID, m.areaId - 1) and GetCurrentMapAreaID() == m.areaId then
        return
    end
    if CONTINENT[m.contAreaId] then SetMapZoom(CONTINENT[m.contAreaId]) end
end

Map.onAnswer = nil   -- set by MostWanted.lua; called after each new answer

-- The filters, for the Map section of the WoW Legends window (the same
-- switches as the menu on the map): EVT, CAMP, WANTED, bots, players.
function Map.GetOption(key) return opt[key] and true or false end
function Map.SetOption(key, on)
    if DEFAULTS[key] == nil then return end
    opt[key] = on and true or false
    draw()
end

-- Pin one point on the map for a while and open the map there (the town raid
-- warning's "Show on map"). m = { key, name, areaId, x, y, contAreaId, cx, cy,
-- kind = "EVT", lines = fn() -> tooltip lines, secs = how long it stays }.
function Map.Flag(m)
    for i = #flags, 1, -1 do
        if flags[i].key == m.key then table.remove(flags, i) end
    end
    m.flag = true
    m.kind = m.kind or "EVT"
    m.untilAt = GetTime() + (m.secs or 600)
    flags[#flags + 1] = m
    if not WorldMapFrame:IsShown() then ToggleFrame(WorldMapFrame) end
    Map.ShowZone(m)
    draw()
end

function Map.Unflag(key)
    for i = #flags, 1, -1 do
        if flags[i].key == key then table.remove(flags, i) end
    end
    draw()
end

-- ── Local test fakes (no server needed) ─────────────────────────────────────

-- Where the player is, on the zone map and on the continent map.
local function whereAmI()
    SetMapToCurrentZone()
    local zone = GetCurrentMapAreaID()
    local x, y = GetPlayerMapPosition("player")
    SetMapZoom(GetCurrentMapContinent())
    local cont = GetCurrentMapAreaID()
    local cx, cy = GetPlayerMapPosition("player")
    SetMapToCurrentZone()
    return zone, x, y, cont, cx, cy
end

local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end

local function fake()
    local zone, x, y, cont, cx, cy = whereAmI()
    if x == 0 and y == 0 then
        WLUI:Print("No map position here (instance?). Try outdoors.")
        return
    end
    reqId = reqId + 1
    pending = {}
    local r = reqId
    local function at(dx, dy) return string.format("%.3f", x + dx), string.format("%.3f", y + dy),
                                     string.format("%.3f", cx + dx / 8), string.format("%.3f", cy + dy / 8) end
    local a1, b1, c1, d1 = at(0.06, -0.04)
    inject("M", "EVT", "e1", "Battle for the Barrens", zone, a1, b1, "0", "battlefront,1260,62", cont, c1, d1, r)
    local a2, b2, c2, d2 = at(-0.05, 0.03)
    inject("M", "CAMP", "c1", "Aldren", zone, a2, b2, "0", "", cont, c2, d2, r)
    local a3, b3, c3, d3 = at(0.02, 0.07)
    inject("M", "WANTED", "w1", "Grimtusk", zone, a3, b3, "1", "4", cont, c3, d3, r)
    local a4, b4, c4, d4 = at(-0.08, -0.06)
    inject("M", "WANTED", "w2", "Torvald", zone, a4, b4, "0", "2", cont, c4, d4, r)
    -- a few more for the Most wanted list, one per other continent (positions are made up)
    inject("M", "WANTED", "w3", "Brakka", 30, "0.420", "0.650", "1", "7", 15, "0.452", "0.751", r)
    inject("M", "WANTED", "w4", "Halerio", 493, "0.500", "0.400", "1", "5", 486, "0.420", "0.300", r)
    inject("M", "WANTED", "w5", "Lirael", 478, "0.400", "0.500", "0", "1", 467, "0.300", "0.600", r)
    inject("D", "7", r)
    expiresAt = GetTime() + 300
    lastAsk = GetTime() + 300   -- no real questions while the fake is up
    WLUI:Print("Test markers for 5 minutes: 4 around you, 3 wanted elsewhere. Open the map (M).")
end

SLASH_WLMAP1 = "/wlmap"
SlashCmdList["WLMAP"] = function(msg)
    local cmd = ((msg or ""):match("^%s*(%S*)") or ""):lower()
    if cmd == "test" then
        fake()
    elseif cmd == "id" then
        local zone, x, y, cont, cx, cy = whereAmI()
        WLUI:Print(string.format("zone map %d (%.3f, %.3f)  ·  continent map %d (%.3f, %.3f)", zone, x, y, cont, cx, cy))
    elseif cmd == "ask" then
        lastAsk = GetTime()
        ask()
        WLUI:Print("Asked the server (WLMAP Q " .. reqId .. ").")
    elseif cmd == "clear" then
        markers, expiresAt, lastAsk = {}, 0, 0
        draw()
    else
        WLUI:Print("/wlmap test  ·  /wlmap id  ·  /wlmap ask  ·  /wlmap clear   (filters: the WoW Legends menu on the map)")
    end
end

end)
