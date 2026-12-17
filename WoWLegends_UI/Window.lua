-- WoWLegends_UI/Window.lua
-- One plain window look for the small panels (My bounty, the clerk's shop,
-- Who knows me): dark, a thin border, a title, the close cross. Drag to move;
-- the spot is remembered; Escape closes it. No other chrome.

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then

-- WLUI:Window(name, width, height, title, dbKey) -> frame
-- frame.title, frame.Dock(anchorFrame) (beside a gossip), frame.Undock().
function WLUI:Window(name, w, h, titleText, dbKey)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetWidth(w)
    f:SetHeight(h)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:Hide()
    f:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetBackdropColor(0.06, 0.05, 0.04, 0.96)
    f:SetBackdropBorderColor(0.6, 0.5, 0.35, 1)
    if UISpecialFrames then table.insert(UISpecialFrames, name) end

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
    f.title:SetText(titleText or "")

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function() f:Hide() end)

    local docked = false
    local function restore()
        f:ClearAllPoints()
        local p = WLUI.db and dbKey and WLUI.db[dbKey]
        if p then
            f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        else
            f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        end
    end
    WLUI:OnLoad(restore)
    restore()

    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        docked = false
        local point, _, relPoint, x, y = self:GetPoint()
        if WLUI.db and dbKey then WLUI.db[dbKey] = { point, relPoint, x, y } end
    end)
    f:HookScript("OnHide", function()
        if docked then docked = false; restore() end
    end)

    -- beside an NPC's gossip window
    function f.Dock(anchor)
        if f:IsShown() and not docked then return end   -- already open where he put it
        if anchor then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", anchor, "TOPRIGHT", -30, -12)
            docked = true
        end
    end
    function f.IsDocked() return docked end

    return f
end

-- A thin section line with a small gold heading, for inside a window.
function WLUI:Heading(parent, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetTexture(0.6, 0.5, 0.35, 0.45)
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 6, 0)
    line:SetWidth(math.max(10, (parent:GetWidth() or 300) - 34 - fs:GetStringWidth()))
    fs.line = line
    function fs.SetShownBoth(show)
        if show then fs:Show(); line:Show() else fs:Hide(); line:Hide() end
    end
    return fs
end

-- the scrollbar only when the list is longer than the window
function WLUI:FitScrollBar(scroll, child)
    local bar = _G[scroll:GetName() .. "ScrollBar"]
    if not bar then return end
    local need = (child:GetHeight() or 0) > (scroll:GetHeight() or 0) + 1
    if need then bar:Show() else bar:Hide(); scroll:SetVerticalScroll(0) end
end

end)
