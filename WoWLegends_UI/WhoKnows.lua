-- WoWLegends_UI/WhoKnows.lua
-- "Who knows me": your nemesis on a card at the top (Nemesis.lua), then the
-- bots that remember you, from true friend to deep grudge - where and when
-- they last saw you, and what happened between you. Protocol WLSOCIAL:
--   C->S  Q reqId           on opening the window (1 per 5 s; extras dropped)
--   S->C  B name level race class warmth met agoSecs zone flags online nemesis reqId
--           (at most 40, the nemesis first, then the strongest feelings)
--         D count known reqId
--         X reqId           the realm has Bot Social Memory off
--   flags: 1 grouped together, 2 dueled, 4 it slew you, 8 you slew it
--
-- Test without the server:  /wlwho test

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, CF = WLUI.T, WLUI.TF, WLUI.CF
local N = WLUI.Nemesis

local K = {}
WLUI.WhoKnows = K

local PREFIX = "WLSOCIAL"
local ASK_GAP = 5.5
local W, H = WLUI.Main.PAGE_W, WLUI.Main.PAGE_H
local CW = W - 50

local GOLD, GREY, WHITE, RED, GREEN = "ffd100", "a8a8a8", "ffffff", "ff5a50", "6cff6c"
local function c(hex, text) return "|cff" .. hex .. tostring(text) .. "|r" end

-- the game's own words for a bot's feeling
local function warmthWord(w)
    if w >= 40 then return T("True friend"), "4cff4c" end
    if w >= 10 then return T("Fond of you"), "a8e88a" end
    if w <= -40 then return T("Deep grudge"), "ff4a3a" end
    if w <= -10 then return T("Distrusts you"), "ff9a5a" end
    return T("Neutral"), GREY
end

local function flagWords(fl)
    local out = {}
    if bit and bit.band then
        if bit.band(fl, 1) > 0 then out[#out + 1] = T("grouped") end
        if bit.band(fl, 2) > 0 then out[#out + 1] = T("dueled") end
        if bit.band(fl, 4) > 0 then out[#out + 1] = c(RED, T("it slew you")) end
        if bit.band(fl, 8) > 0 then out[#out + 1] = c(GREEN, T("you slew it")) end
    end
    return out
end

-- ── Data ────────────────────────────────────────────────────────────────────
K.list, K.count, K.known, K.off = nil, 0, 0, false
K.askedAt = nil
local reqId, lastAsk = 0, -100
local pending

function K.Ask()
    if GetTime() - lastAsk < ASK_GAP then return end
    lastAsk = GetTime()
    reqId = reqId + 1
    pending = {}
    K.askedAt = GetTime()
    WLUI:Send(PREFIX, "Q\t" .. reqId)
end

local render   -- below

WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") then return end
    local t = f[1]
    if t == "B" then
        if tonumber(f[13]) ~= reqId or not pending then return end
        if #pending >= 40 then return end
        pending[#pending + 1] = {
            name = f[2] or "?", level = tonumber(f[3]) or 0, race = tonumber(f[4]) or 0, class = tonumber(f[5]) or 0,
            warmth = tonumber(f[6]) or 0, met = tonumber(f[7]) or 0, ago = tonumber(f[8]) or 0, zone = f[9] or "",
            flags = tonumber(f[10]) or 0, online = f[11] == "1", nemesis = f[12] == "1",
        }
    elseif t == "D" then
        if tonumber(f[4]) ~= reqId or not pending then return end
        K.list, pending = pending, nil
        K.count, K.known, K.off = tonumber(f[2]) or #K.list, tonumber(f[3]) or 0, false
        K.at = GetTime()
        if render then render() end
    elseif t == "X" then
        if tonumber(f[2]) ~= reqId then return end
        K.off, K.list, pending = true, nil, nil
        if render then render() end
    end
end)

-- ── The window ──────────────────────────────────────────────────────────────
-- the Nemesis section of the WoW Legends window (MainFrame.lua)
local win = WLUI.Main.Page("nemesis", { label = T("Nemesis"), icon = "Ability_Warrior_Rampage", order = 4, dark = true })
K.frame = win

-- the nemesis card
local card = CreateFrame("Frame", nil, win)
card:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -12)
card:SetPoint("TOPRIGHT", win, "TOPRIGHT", -12, -12)
card:SetHeight(96)
local cardHead = WLUI:Heading(card, T("Your nemesis"))
cardHead:SetPoint("TOPLEFT", card, "TOPLEFT", 2, 0)
cardHead.line:SetWidth(W - 24 - 14 - cardHead:GetStringWidth())

local classIcon = card:CreateTexture(nil, "ARTWORK")
classIcon:SetWidth(44)
classIcon:SetHeight(44)
classIcon:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -20)
local raceIcon = card:CreateTexture(nil, "OVERLAY")
raceIcon:SetWidth(22)
raceIcon:SetHeight(22)
raceIcon:SetPoint("BOTTOMRIGHT", classIcon, "BOTTOMRIGHT", 6, -6)

local nemName = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
nemName:SetPoint("TOPLEFT", classIcon, "TOPRIGHT", 12, 0)
local nemWhat = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
nemWhat:SetPoint("TOPLEFT", nemName, "BOTTOMLEFT", 0, -3)
local nemScore = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
nemScore:SetPoint("TOPLEFT", nemWhat, "BOTTOMLEFT", 0, -3)
local nemNext = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
nemNext:SetPoint("TOPLEFT", nemScore, "BOTTOMLEFT", 0, -3)
local nemNone = card:CreateFontString(nil, "OVERLAY", "GameFontDisable")
nemNone:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -22)
nemNone:SetWidth(W - 40)
nemNone:SetJustifyH("LEFT")

-- the bots
local listHead = WLUI:Heading(win, T("Bots that remember you"))
listHead.line:SetWidth(W - 28 - 6 - listHead:GetStringWidth())

local scroll = CreateFrame("ScrollFrame", "WLUI_WhoKnowsScroll", win, "UIPanelScrollFrameTemplate")
scroll:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -32, 30)
local child = CreateFrame("Frame", nil, scroll)
child:SetWidth(CW)
child:SetHeight(10)
scroll:SetScrollChild(child)

local foot = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
foot:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 14, 10)
foot:SetWidth(W - 28)
foot:SetJustifyH("LEFT")

local empty = win:CreateFontString(nil, "OVERLAY", "GameFontDisable")
empty:SetWidth(W - 28)
empty:SetJustifyH("LEFT")

local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

local rows = {}
local function row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, child)
    r:SetWidth(CW)
    r:SetHeight(34)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetWidth(22)
    r.icon:SetHeight(22)
    r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 2, -3)
    r.skull = r:CreateTexture(nil, "OVERLAY")
    r.skull:SetTexture(SKULL)
    r.skull:SetTexCoord(0.75, 1, 0.25, 0.5)
    r.skull:SetWidth(14)
    r.skull:SetHeight(14)
    r.skull:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 5, -4)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 32, -2)
    r.name:SetJustifyH("LEFT")
    r.feel = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.feel:SetPoint("TOPRIGHT", r, "TOPRIGHT", -2, -4)
    r.feel:SetJustifyH("RIGHT")
    r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.sub:SetWidth(CW - 34)
    r.sub:SetJustifyH("LEFT")
    rows[i] = r
    return r
end

local day = WLUI.Day

local function drawCard()
    local d = N.data
    if not d or d.state == "off" then
        card:Hide()
        return 0
    end
    card:Show()
    if d.state ~= "active" and d.state ~= "retired" then
        for _, o in ipairs({ classIcon, raceIcon, nemName, nemWhat, nemScore, nemNext }) do o:Hide() end
        nemNone:SetText(T("No nemesis yet."))
        nemNone:Show()
        card:SetHeight(44)
        return 44
    end
    nemNone:Hide()
    for _, o in ipairs({ classIcon, raceIcon, nemName, nemWhat, nemScore, nemNext }) do o:Show() end
    local tex, tc = WLUI.ClassIcon(d.class)
    classIcon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
    if tc then classIcon:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) else classIcon:SetTexCoord(0, 1, 0, 1) end
    local rtex, rtc = WLUI.RaceIcon(d.race)
    if rtex then
        raceIcon:SetTexture(rtex)
        raceIcon:SetTexCoord(rtc[1], rtc[2], rtc[3], rtc[4])
        raceIcon:Show()
    else
        raceIcon:Hide()
    end
    local retired = d.state == "retired"
    classIcon:SetDesaturated(retired)
    raceIcon:SetDesaturated(retired)
    nemName:SetText(c(retired and GREY or RED, d.name) .. (d.online and c(GREEN, "  " .. T("online")) or ""))
    nemWhat:SetText(CF(GREY, "Level %s", c(WHITE, d.level)) .. " " .. WLUI.RaceName(d.race) .. " " .. c(WLUI.ClassHex(d.class), WLUI.ClassName(d.class)))
    if retired then
        nemScore:SetText(c(GREEN, TF("Beaten %s - it gave up", d.wins .. "/" .. d.toRetire)))
        nemNext:SetText(c(GREY, TF(d.itsWins == 1 and "It won %s time" or "It won %s times", d.itsWins)))
    else
        nemScore:SetText(c(WHITE, TF("Beaten %s", d.wins .. "/" .. d.toRetire)) .. c(GREY, " - " .. TF("gives up at %s", d.toRetire)))
        local friends = d.friends == 0 and T("comes alone next")
            or d.friends == 1 and T("brings a friend next")
            or TF("brings %s friends next", d.friends)
        nemNext:SetText(c(GREY, TF("It won %s", d.itsWins) .. "  ·  " .. friends
            .. (day(d.since) and ("  ·  " .. TF("since %s", day(d.since))) or "")))
    end
    card:SetHeight(84)
    return 84
end

render = function()
    if not win:IsVisible() then return end
    local top = -12 - drawCard() - 8
    listHead:ClearAllPoints()
    listHead:SetPoint("TOPLEFT", win, "TOPLEFT", 14, top)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", win, "TOPLEFT", 12, top - 18)
    scroll:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -32, 30)
    empty:ClearAllPoints()
    empty:SetPoint("TOPLEFT", win, "TOPLEFT", 14, top - 22)

    local list = K.list
    if not list or #list == 0 then
        for _, r in ipairs(rows) do r:Hide() end
        if K.off then
            empty:SetText(T("This realm has bot memory switched off."))
        elseif list then
            empty:SetText(T("No bot remembers you yet."))
        elseif K.askedAt and GetTime() - K.askedAt > 4 then
            empty:SetText(T("This realm doesn't support this window yet."))
        else
            empty:SetText(T("Asking the realm..."))
        end
        empty:Show()
        foot:SetText("")
        return
    end
    empty:Hide()
    local y = 0
    for i, b in ipairs(list) do
        local r = row(i)
        local tex, tc = WLUI.ClassIcon(b.class)
        r.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
        if tc then r.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) else r.icon:SetTexCoord(0, 1, 0, 1) end
        if b.nemesis then r.skull:Show() else r.skull:Hide() end
        r.name:SetText(c(WLUI.ClassHex(b.class), b.name) .. c(GREY, "  " .. b.level)
            .. (b.nemesis and c(RED, "  " .. T("nemesis")) or ""))
        local word, hex = warmthWord(b.warmth)
        r.feel:SetText(c(hex, word))
        local parts = {}
        parts[#parts + 1] = TF(b.met == 1 and "met %s time" or "met %s times", b.met)
        if b.online then
            parts[#parts + 1] = c(GREEN, T("online")) .. (b.zone ~= "" and (" " .. TF("in %s", b.zone)) or "")
        else
            parts[#parts + 1] = TF("seen %s", WLUI.Ago(b.ago)) .. (b.zone ~= "" and (" " .. TF("in %s", b.zone)) or "")
        end
        for _, w in ipairs(flagWords(b.flags)) do parts[#parts + 1] = w end
        r.sub:SetText(c(GREY, table.concat(parts, c(GREY, "  ·  "))))
        local h = 20 + math.max(12, r.sub:GetHeight())
        r:SetHeight(h)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
        r:Show()
        y = y - h - 4
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    child:SetHeight(-y + 4)
    WLUI:FitScrollBar(scroll, child)
    local more = K.known > #list and TF("%s shown of %s bots that have met you", #list, K.known)
        or TF(K.known == 1 and "%s bot has met you" or "%s bots have met you", K.known)
    foot:SetText(more)
end
K.Render = render

N.OnChange(function() render() end)

win:SetScript("OnShow", function()
    K.Ask()
    N.Ask()
    render()
    WLUI:After(4.3, render)
end)

function K.Open()
    WLUI.Main.Open("nemesis")
    render()
end
function K.Toggle() WLUI.Main.Toggle("nemesis") end

-- ── Test fake ───────────────────────────────────────────────────────────────
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end

SLASH_WLWHOKNOWS1 = "/wlwho"
SlashCmdList["WLWHOKNOWS"] = function(msg)
    local cmd = ((msg or ""):match("^%s*(%S*)") or ""):lower()
    if cmd == "test" then
        N.Inject("N", "active", "Grimtusk", 34, 2, 1, 2, 5, 3, 2, time() - 6 * 86400, 1)
        reqId = reqId + 1
        pending = {}
        local r = reqId
        inject("B", "Grimtusk", 34, 2, 1, -78, 9, 1200, "The Barrens", 4 + 8, 1, 1, r)
        inject("B", "Elowen", 31, 4, 11, 62, 14, 7200, "Ashenvale", 1, 0, 0, r)
        inject("B", "Thrandor", 33, 3, 2, 41, 6, 300, "Stonetalon Mountains", 1 + 2, 1, 0, r)
        inject("B", "Kazrak", 35, 8, 3, -45, 4, 86400 * 2, "Thousand Needles", 8, 0, 0, r)
        inject("B", "Mirabel", 29, 1, 5, 18, 3, 3600 * 5, "Duskwood", 1, 0, 0, r)
        inject("B", "Vexa", 36, 10, 9, -22, 5, 3600 * 30, "Desolace", 2 + 4, 0, 0, r)
        inject("B", "Borin", 30, 7, 8, 0, 3, 600, "Wetlands", 0, 1, 0, r)
        inject("D", 7, 23, r)
        K.Open()
    else
        K.Toggle()
    end
end

end)
