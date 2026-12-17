-- WoWLegends_UI/MainFrame.lua
-- The one "WoW Legends" window: the sections on the left,
-- the chosen one on the right, in the style of the 3.3.5a Achievement frame.
-- The first open shows Home; after that it opens on the last section
-- (WoWLegendsUI_DB.mainSection). The slash commands stay as shortcuts.
--
-- Each section is a page made by WLUI.Main.Page(key, opts); the files that
-- own a section draw into it (WhoKnows.lua, Pages.lua, Camp.lua...).
--   Main.Open([key])  Main.Toggle([key])  Main.Show(key)  Main.Hide()
--   Main.Dock(anchor) beside an NPC's gossip; Main.IsDocked()
-- A page is shown only while the window is open and it is the chosen one, so
-- its OnShow / OnHide mean "this section came on screen / went away".

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, G = WLUI.T, WLUI.G

local Main = {}
WLUI.Main = Main

local W, H = 726, 420
local NAV_W = 160
local TOP_Y = -48
Main.PAGE_W = W - 20 - NAV_W - 6 - 20     -- 520
Main.PAGE_H = H + TOP_Y - 20              -- 352
local ACH = "Interface\\AchievementFrame\\"

-- ── The frame ───────────────────────────────────────────────────────────────
local f = CreateFrame("Frame", "WLUI_MainFrame", UIParent)
f:SetWidth(W)
f:SetHeight(H)
f:SetFrameStrata("HIGH")
f:SetToplevel(true)
f:SetMovable(true)
f:SetClampedToScreen(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:Hide()
f:SetBackdrop({
    bgFile = "Interface\\TutorialFrame\\TutorialFrameBackground",
    edgeFile = ACH .. "UI-Achievement-WoodBorder", tile = true, tileSize = 32, edgeSize = 64,
    insets = { left = 5, right = 5, top = 5, bottom = 5 },
})
Main.frame = f
if UISpecialFrames then table.insert(UISpecialFrames, "WLUI_MainFrame") end

do  -- wood corners, as the Achievement frame
    local corners = {
        { "TOPLEFT", 4, -2, 0, 1, 0, 1 }, { "TOPRIGHT", -4, -2, 1, 0, 0, 1 },
        { "BOTTOMLEFT", 4, 3, 0, 1, 1, 0 }, { "BOTTOMRIGHT", -4, 3, 1, 0, 1, 0 },
    }
    for _, c in ipairs(corners) do
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ACH .. "UI-Achievement-WoodBorder-Corner")
        t:SetWidth(64)
        t:SetHeight(64)
        t:SetPoint(c[1], f, c[1], c[2], c[3])
        t:SetTexCoord(c[4], c[5], c[6], c[7])
    end
end

local titleBar = f:CreateTexture(nil, "ARTWORK")
titleBar:SetTexture(ACH .. "UI-Achievement-Title")
titleBar:SetTexCoord(0, 0.9765625, 0, 0.3125)
titleBar:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -18)
titleBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -20, -18)
titleBar:SetHeight(26)

local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
title:SetPoint("CENTER", titleBar, "CENTER", 0, 1)
title:SetText("WoW Legends")

local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -12)
close:SetScript("OnClick", function() f:Hide() end)

-- ── Left: the sections ──────────────────────────────────────────────────────
local nav = CreateFrame("Frame", nil, f)
nav:SetPoint("TOPLEFT", f, "TOPLEFT", 20, TOP_Y)
nav:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 20)
nav:SetWidth(NAV_W)
local navBG = nav:CreateTexture(nil, "BACKGROUND")
navBG:SetTexture(ACH .. "UI-Achievement-Parchment")
navBG:SetAllPoints(nav)

-- ── Right: where the pages sit ──────────────────────────────────────────────
local content = CreateFrame("Frame", nil, f)
content:SetPoint("TOPLEFT", nav, "TOPRIGHT", 6, 0)
content:SetWidth(Main.PAGE_W)
content:SetHeight(Main.PAGE_H)
Main.content = content

local pages, order = {}, {}
local current            -- key of the page on screen (or chosen for the next open)

local function navButton(p)
    local b = CreateFrame("Button", nil, nav)
    b:SetWidth(NAV_W - 6)
    b:SetHeight(40)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(ACH .. "UI-Achievement-Category-Background")
    bg:SetTexCoord(0, 0.6640625, 0, 1)
    bg:SetAllPoints(b)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(ACH .. "UI-Achievement-Category-Highlight")
    hl:SetTexCoord(0, 0.6640625, 0, 1)
    hl:SetBlendMode("ADD")
    hl:SetAllPoints(b)
    b.sel = b:CreateTexture(nil, "ARTWORK")
    b.sel:SetTexture(ACH .. "UI-Achievement-Category-Highlight")
    b.sel:SetTexCoord(0, 0.6640625, 0, 1)
    b.sel:SetBlendMode("ADD")
    b.sel:SetAllPoints(b)
    b.sel:Hide()
    local ic = b:CreateTexture(nil, "ARTWORK")
    ic:SetWidth(22)
    ic:SetHeight(22)
    ic:SetPoint("LEFT", b, "LEFT", 9, 0)
    ic:SetTexture("Interface\\Icons\\" .. (p.icon or "INV_Misc_QuestionMark"))
    ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local name = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    name:SetPoint("LEFT", ic, "RIGHT", 7, 0)
    name:SetWidth(NAV_W - 46)
    b.name = name
    name:SetJustifyH("LEFT")
    name:SetText(p.label)
    b:SetScript("OnClick", function()
        PlaySound("igMainMenuOptionCheckBoxOn")
        Main.Show(p.key)
    end)
    return b
end

local function layoutNav()
    table.sort(order, function(a, b) return (pages[a].order or 99) < (pages[b].order or 99) end)
    -- 40 px rows while they fit; with more sections they shrink to fit the 352 px
    local step = math.min(42, math.floor((Main.PAGE_H - 8) / math.max(1, #order)))
    for i, key in ipairs(order) do
        local b = pages[key].button
        b:SetHeight(step - 2)
        -- short rows: the small font keeps a long label on one line
        b.name:SetFontObject(step < 40 and GameFontNormalSmall or GameFontNormal)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", nav, "TOPLEFT", 3, -6 - (i - 1) * step)
    end
end

-- Make a section. opts = { label, icon (Interface\Icons name), order, dark }.
-- dark: the page gets a dark tint for light text (leave it
-- out for a page with its own background). Returns the page frame, PAGE_W x PAGE_H.
function Main.Page(key, opts)
    local page = CreateFrame("Frame", "WLUI_MainPage_" .. key, content)
    page:SetWidth(Main.PAGE_W)
    page:SetHeight(Main.PAGE_H)
    page:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    page:Hide()
    if opts.dark then
        local bg = page:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(0, 0, 0, 0.55)
        bg:SetAllPoints(page)
    end
    local p = { key = key, label = opts.label or key, icon = opts.icon, order = opts.order, frame = page }
    p.button = navButton(p)
    pages[key] = p
    order[#order + 1] = key
    layoutNav()
    return page
end

function Main.Label(key) return pages[key] and pages[key].label end
function Main.Keys() return order end
function Main.Current() return current end
function Main.IsShown(key) return f:IsShown() and (key == nil or current == key) end

-- the section to open on: the last one (saved), else Home
local function chosen()
    local saved = WLUI.db and WLUI.db.mainSection
    if saved and pages[saved] then return saved end
    if not WLUI.db and current and pages[current] then return current end
    return "home"
end

-- Put section `key` on screen (opens the window if it is closed).
function Main.Show(key)
    if not pages[key] then key = chosen() end
    if not pages[key] then return end
    current = key
    if WLUI.db then WLUI.db.mainSection = key end
    for k, p in pairs(pages) do
        p.button.sel:Hide()
        if k ~= key then p.frame:Hide() end
    end
    pages[key].button.sel:Show()
    title:SetText("WoW Legends  -  " .. pages[key].label)
    if not f:IsShown() then
        f:Show()
    else
        pages[key].frame:Show()
    end
    f:Raise()
end

function Main.Open(key) Main.Show(key or chosen()) end

-- Toggle: closes the window when it already shows that section (or no key).
function Main.Toggle(key)
    if f:IsShown() and (not key or key == current) then
        f:Hide()
    else
        Main.Open(key)
    end
end

function Main.Hide() f:Hide() end

-- ── Open / close / where ────────────────────────────────────────────────────
local docked = false

local function restorePosition()
    f:ClearAllPoints()
    local p = WLUI.db and WLUI.db.mainPos
    if p then
        f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
end

f:SetScript("OnDragStart", function(self) self:StartMoving() end)
f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    docked = false
    local point, _, relPoint, x, y = self:GetPoint()
    if WLUI.db then WLUI.db.mainPos = { point, relPoint, x, y } end
end)

f:SetScript("OnShow", function()
    PlaySound("AchievementMenuOpen")
    local key = chosen()
    current = key
    pages[key].button.sel:Show()
    pages[key].frame:Show()
end)
f:SetScript("OnHide", function()
    PlaySound("AchievementMenuClose")
    -- pages are shown only while the window is: the next open fires OnShow again
    for _, p in pairs(pages) do p.frame:Hide() end
    if docked then docked = false; restorePosition() end
end)

-- beside an NPC's gossip window
function Main.Dock(anchor)
    if f:IsShown() and not docked then return end   -- already open where he put it
    if anchor then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", anchor, "TOPRIGHT", -30, -12)
        docked = true
    end
end
function Main.IsDocked() return docked end

WLUI:OnLoad(restorePosition)
restorePosition()

-- ── Shared bits for the pages ───────────────────────────────────────────────
Main.PAD = 16
Main.TW = Main.PAGE_W - 2 * Main.PAD        -- text width
function Main.C(hex, text) return "|cff" .. hex .. tostring(text) .. "|r" end
Main.GOLD, Main.GREY, Main.WHITE, Main.RED, Main.GREEN = "ffd100", "a8a8a8", "ffffff", "ff5a50", "6cff6c"

-- a left-aligned, top-aligned text of a given width
function Main.Text(parent, font, width)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWidth(width or Main.TW)
    return fs
end

-- A page's lines laid out top-down: F.Put(obj, gap, x) after setting its text.
function Main.Flow(page, top)
    local F = { y = top or -14 }
    function F.Reset(y) F.y = y or top or -14 end
    function F.Put(obj, gap, x)
        obj:ClearAllPoints()
        obj:SetPoint("TOPLEFT", page, "TOPLEFT", x or Main.PAD, F.y)
        obj:Show()
        F.y = F.y - (obj:GetHeight() or 12) - (gap or 4)
    end
    return F
end

-- a gold heading with a thin line to the right edge
function Main.Heading(page, label, width)
    local h = WLUI:Heading(page, label)
    h.line:SetWidth((width or Main.TW) - 8 - h:GetStringWidth())
    return h
end

-- "This realm doesn't support this section yet." / "Asking the realm..." /
-- nil once it answered. askedAt = GetTime() of the first ask, at = of the answer.
function Main.Waiting(askedAt, at)
    if at then return nil end
    if askedAt and GetTime() - askedAt > 4 then return T("This realm doesn't support this section yet.") end
    return T("Asking the realm...")
end

-- A popup "Are you sure?" with Yes/No: Main.Confirm(key, text, onYes)
function Main.Confirm(key, text, onYes)
    local name = "WLUI_CONFIRM_" .. key
    StaticPopupDialogs[name] = {
        text = text, button1 = G(YES, "Yes"), button2 = G(NO, "No"),
        OnAccept = function() onYes() end,
        timeout = 0, whileDead = 1, hideOnEscape = 1, showAlert = 1,
    }
    StaticPopup_Show(name)
end

-- A small check box with a label on its right. onClick(on).
local checkN = 0
function Main.Check(parent, name, label, onClick, tip)
    checkN = checkN + 1
    local cb = CreateFrame("CheckButton", name or ("WLUI_MainCheck" .. checkN), parent, "UICheckButtonTemplate")
    cb:SetWidth(24)
    cb:SetHeight(24)
    local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    fs:SetText(label)
    cb.label = fs
    cb:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        PlaySound(on and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
        onClick(on)
    end)
    if tip then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label, 1, 0.82, 0)
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return cb
end

-- A text too long for its red button is drawn in the small font.
function Main.FitButton(b)
    local set = b.SetText
    function b:SetText(text)
        local function font(small)
            self:SetNormalFontObject(small and GameFontNormalSmall or GameFontNormal)
            self:SetHighlightFontObject(small and GameFontHighlightSmall or GameFontHighlight)
            self:SetDisabledFontObject(small and GameFontDisableSmall or GameFontDisable)
        end
        font(false)
        set(self, text)
        if self:GetTextWidth() > self:GetWidth() - 14 then font(true) end
    end
end

-- A standard red button.
function Main.Button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetWidth(width or 140)
    b:SetHeight(22)
    Main.FitButton(b)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

-- 123456 copper -> "12g 34s 56c" with the coin icons (no zero parts)
function WLUI.Money(copper)
    copper = math.floor(tonumber(copper) or 0)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local icon = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
    local out = {}
    if g > 0 then out[#out + 1] = WLUI.Num(g) .. icon:format("Gold") end
    if s > 0 then out[#out + 1] = s .. icon:format("Silver") end
    if c > 0 or #out == 0 then out[#out + 1] = c .. icon:format("Copper") end
    return table.concat(out, " ")
end

-- /wlui [<section key>|button|lang <code>]
SLASH_WLUI1 = "/wlui"
SlashCmdList["WLUI"] = function(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(%S*)")
    cmd = (cmd or ""):lower()
    if cmd == "lang" then
        if arg == "" or not WLUI.SetLanguage(arg) then
            WLUI:Print(WLUI.TF("usage: /wlui lang <code>. Installed: %s", "auto, " .. table.concat(WLUI.InstalledLocales(), ", ")))
        end
        return
    end
    if cmd == "button" then
        if Main.ShowButton then Main.ShowButton() end
        return
    end
    if WLUI.db and WLUI.db.launcherHidden and Main.ShowButton then Main.ShowButton() end
    if pages[cmd] then Main.Open(cmd) else Main.Toggle() end
end

end)
