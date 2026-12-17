-- WoWLegends_UI/Toast.lua
-- One toast for the whole addon, in the 3.3.5a achievement-alert style with
-- its sound: the nemesis (a fight won or lost, a new one risen), a Mak'gora
-- challenge. One at a time, queued; it holds while the
-- mouse is on it; a click runs its action.
--   WLUI:Toast{ top = "small line", name = "big line", icon = texture,
--               grey = bool, onClick = fn }

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local ACH = "Interface\\AchievementFrame\\"

local toast = CreateFrame("Button", "WLUI_Toast", UIParent)
toast:SetWidth(300)
toast:SetHeight(88)
toast:SetFrameStrata("DIALOG")
toast:RegisterForClicks("LeftButtonUp")
toast:Hide()

local bg = toast:CreateTexture(nil, "BACKGROUND")
bg:SetTexture(ACH .. "UI-Achievement-Alert-Background")
bg:SetTexCoord(0, 0.605, 0, 0.703)
bg:SetAllPoints(toast)

local topText = toast:CreateFontString(nil, "ARTWORK", "GameFontBlackTiny")
topText:SetWidth(200)
topText:SetHeight(12)
topText:SetPoint("TOP", toast, "TOP", 7, -23)

local nameText = toast:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
nameText:SetPoint("BOTTOMLEFT", toast, "BOTTOMLEFT", 72, 36)
nameText:SetPoint("BOTTOMRIGHT", toast, "BOTTOMRIGHT", -60, 36)
nameText:SetHeight(16)

local iconHolder = CreateFrame("Frame", nil, toast)
iconHolder:SetWidth(124)
iconHolder:SetHeight(124)
iconHolder:SetPoint("TOPLEFT", toast, "TOPLEFT", -26, 16)
local iconTex = iconHolder:CreateTexture(nil, "ARTWORK")
iconTex:SetWidth(50)
iconTex:SetHeight(50)
iconTex:SetPoint("CENTER", iconHolder, "CENTER", 0, 3)
local iconFrame = iconHolder:CreateTexture(nil, "OVERLAY")
iconFrame:SetTexture(ACH .. "UI-Achievement-IconFrame")
iconFrame:SetTexCoord(0, 0.5625, 0, 0.5625)
iconFrame:SetWidth(72)
iconFrame:SetHeight(72)
iconFrame:SetPoint("CENTER", iconHolder, "CENTER", -1, 2)

local shield = toast:CreateTexture(nil, "BORDER")
shield:SetTexture(ACH .. "UI-Achievement-Shields-NoPoints")
shield:SetTexCoord(0, 0.5, 0, 0.9)
shield:SetWidth(52)
shield:SetHeight(48)
shield:SetPoint("TOPRIGHT", toast, "TOPRIGHT", -9, -19)

local glow = toast:CreateTexture(nil, "OVERLAY")
glow:SetTexture(ACH .. "UI-Achievement-Alert-Glow")
glow:SetTexCoord(0, 0.78125, 0, 0.66796875)
glow:SetBlendMode("ADD")
glow:SetWidth(400)
glow:SetHeight(171)
glow:SetPoint("CENTER", toast, "CENTER")

local shine = toast:CreateTexture(nil, "OVERLAY")
shine:SetTexture(ACH .. "UI-Achievement-Alert-Glow")
shine:SetTexCoord(0.78125, 0.912109375, 0, 0.28125)
shine:SetBlendMode("ADD")
shine:SetWidth(67)
shine:SetHeight(72)

local queue = {}
local shownAt, showing
local HOLD, FADE = 4.05, 1.5

local function placeToast()
    toast:ClearAllPoints()
    for i = 2, 1, -1 do
        local a = _G["AchievementAlertFrame" .. i]
        if a and a:IsShown() then
            toast:SetPoint("BOTTOM", a, "TOP", 0, 10)
            return
        end
    end
    toast:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 128)
end

local function showNext()
    local t = table.remove(queue, 1)
    if not t then showing = nil; toast:Hide(); return end
    topText:SetText(t.top or "")
    nameText:SetText(t.name or "")
    iconTex:SetTexture(t.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    iconTex:SetTexCoord(0, 1, 0, 1)
    if t.coords then iconTex:SetTexCoord(unpack(t.coords)) end
    iconTex:SetDesaturated(t.grey and true or false)
    showing, shownAt = t, GetTime()
    placeToast()
    toast:SetAlpha(0)
    glow:SetAlpha(0)
    shine:SetAlpha(0)
    toast:Show()
    PlaySound("AchievementSound")
end

toast:SetScript("OnUpdate", function(self)
    if not showing then return end
    local t = GetTime() - shownAt
    -- in: 0.2 s; glow flashes; the shine sweeps across
    self:SetAlpha(math.min(1, t / 0.2))
    if t < 0.2 then glow:SetAlpha(t / 0.2)
    elseif t < 0.7 then glow:SetAlpha(1 - (t - 0.2) / 0.5)
    else glow:SetAlpha(0) end
    shine:ClearAllPoints()
    if t < 0.2 then
        shine:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 0, 8)
        shine:SetAlpha(t / 0.2)
    elseif t < 1.05 then
        shine:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 240 * (t - 0.2) / 0.85, 8)
        shine:SetAlpha(t < 0.55 and 1 or math.max(0, 1 - (t - 0.55) / 0.5))
    else
        shine:SetAlpha(0)
    end
    -- hold while the mouse is on it, then fade out
    if MouseIsOver(self) and t > 0.2 then
        shownAt = GetTime() - 0.2
        self:SetAlpha(1)
        return
    end
    local hold = showing.hold or HOLD
    if t > hold then
        local a = 1 - (t - hold) / FADE
        if a <= 0 then showNext() else self:SetAlpha(a) end
    end
end)

toast:SetScript("OnClick", function()
    if showing and showing.onClick then showing.onClick() end
end)

function WLUI:Toast(t)
    queue[#queue + 1] = t
    if not showing then showNext() end
end

end)
