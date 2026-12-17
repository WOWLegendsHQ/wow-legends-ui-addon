-- WoWLegends_UI/Launcher.lua
-- One small minimap button for all of WoW Legends UI. Left-click: the
-- WoW Legends window (MainFrame.lua) on its last section. Right-click: every
-- section and the world map. Drag it round the minimap; "Hide this button" puts it away, and
-- /wlui button brings it back.

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, G = WLUI.T, WLUI.G

local RADIUS = 80
local DEFAULT_ANGLE = 200      -- degrees; lower left of the minimap, away from Blizzard's buttons

local b = CreateFrame("Button", "WLUI_MinimapButton", Minimap)
b:SetSize(31, 31)
b:SetFrameStrata("MEDIUM")
b:SetFrameLevel(8)
b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
b:RegisterForDrag("LeftButton")
b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local bg = b:CreateTexture(nil, "BACKGROUND")
bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
bg:SetSize(20, 20)
bg:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -5)

local icon = b:CreateTexture(nil, "ARTWORK")
icon:SetTexture("Interface\\Icons\\Ability_Hunter_Pathfinding")
icon:SetSize(17, 17)
icon:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -6)
icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

local ring = b:CreateTexture(nil, "OVERLAY")
ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
ring:SetSize(53, 53)
ring:SetPoint("TOPLEFT", b, "TOPLEFT")

local function place(angle)
    local a = math.rad(angle or DEFAULT_ANGLE)
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * RADIUS, math.sin(a) * RADIUS)
end

local function refresh()
    local db = WLUI.db or {}
    place(db.launcherAngle)
    if db.launcherHidden then b:Hide() else b:Show() end
end
WLUI:OnLoad(refresh)
refresh()

-- drag round the rim
local function follow()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local s = Minimap:GetEffectiveScale()
    local angle = math.deg(math.atan2(py / s - my, px / s - mx))
    if WLUI.db then WLUI.db.launcherAngle = angle end
    place(angle)
end
b:SetScript("OnDragStart", function(self)
    self:LockHighlight()
    self:SetScript("OnUpdate", follow)
end)
b:SetScript("OnDragStop", function(self)
    self:UnlockHighlight()
    self:SetScript("OnUpdate", nil)
end)

-- the menu
local menuFrame = CreateFrame("Frame", "WLUI_LauncherMenu", UIParent, "UIDropDownMenuTemplate")

local function menu()
    local m = { { text = "WoW Legends", isTitle = true, notCheckable = true } }
    local Main = WLUI.Main
    for _, key in ipairs(Main and Main.Keys() or {}) do
        m[#m + 1] = { text = Main.Label(key), notCheckable = true, func = function() Main.Open(key) end }
    end
    for _, item in ipairs(WLUI.menuExtra or {}) do m[#m + 1] = item end
    m[#m + 1] = { text = T("World map"), notCheckable = true, func = function() ToggleFrame(WorldMapFrame) end }
    m[#m + 1] = { text = T("Hide this button (/wlui button shows it)"), notCheckable = true,
        func = function()
            if WLUI.db then WLUI.db.launcherHidden = true end
            b:Hide()
            WLUI:Print(T("Minimap button hidden. /wlui button shows it again; /wlui opens the window."))
        end }
    m[#m + 1] = { text = G(CLOSE, "Close"), notCheckable = true, func = function() CloseDropDownMenus() end }
    return m
end

b:SetScript("OnClick", function(self, button)
    GameTooltip:Hide()
    if button == "RightButton" then
        EasyMenu(menu(), menuFrame, self, 0, 0, "MENU")
    else
        CloseDropDownMenus()
        if WLUI.Main then WLUI.Main.Toggle() end
    end
end)

b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("WoW Legends", 1, 0.82, 0)
    GameTooltip:AddLine(T("Click: the WoW Legends window"), 1, 1, 1)
    GameTooltip:AddLine(T("Right-click: go straight to a section"), 1, 1, 1)
    GameTooltip:AddLine(T("Drag to move round the minimap."), 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)
b:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- /wlui (MainFrame.lua) opens the window; /wlui button brings this back
if WLUI.Main then
    WLUI.Main.ShowButton = function()
        if WLUI.db then WLUI.db.launcherHidden = false end
        refresh()
        WLUI:Print(T("Minimap button shown. Click: the WoW Legends window. Right-click: a section."))
    end
end

end)
