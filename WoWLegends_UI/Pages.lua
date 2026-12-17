-- WoWLegends_UI/Pages.lua
-- The sections of the WoW Legends window (MainFrame.lua) that have no file of
-- their own: Home, Most Wanted, Events and Map. Nemesis is drawn by
-- WhoKnows.lua; the others have their own files (Hardcore, Companion, Camp,
-- Lfg, Deeds).
-- Data: Bounty.lua (WLBOUNTY), Next.lua (WLNEXT), WorldMap.lua (the filters).

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, CF = WLUI.T, WLUI.TF, WLUI.CF
local Main, B, X = WLUI.Main, WLUI.Bounty, WLUI.Next

local PW, PH = Main.PAGE_W, Main.PAGE_H
local PAD = 16
local TW = PW - 2 * PAD          -- text width

local GOLD, GREY, WHITE, RED, GREEN = "ffd100", "a8a8a8", "ffffff", "ff5a50", "6cff6c"
local function c(hex, text) return "|cff" .. hex .. tostring(text) .. "|r" end
local SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

local text, flow, heading = Main.Text, Main.Flow, Main.Heading

-- ════════════════════════════════════════════════════════════════════════════
-- Home
-- ════════════════════════════════════════════════════════════════════════════
local home = Main.Page("home", { label = T("Home"), icon = "INV_Misc_Book_09", order = 1, dark = true })

local hTitle = text(home, "GameFontNormalLarge")
hTitle:SetText("WoW Legends")
local hIntro = text(home, "GameFontHighlightSmall")
hIntro:SetText(T("The UI for this realm's own features, all in one window. Pick a section on the left or below.")
    .. c(GREY, " " .. T("The bars and alerts still pop up on their own.")))

-- the language, at the top right
local langMenu = CreateFrame("Frame", "WLUI_LanguageMenu", UIParent, "UIDropDownMenuTemplate")
local langBtn
langBtn = Main.Button(home, "", 170, function(self)
    EasyMenu(WLUI.LanguageMenu(function() langBtn:SetText(WLUI.LanguageLabel()) end), langMenu, self, 0, 0, "MENU")
end)
langBtn:SetPoint("TOPRIGHT", home, "TOPRIGHT", -PAD, -10)
langBtn:SetText(WLUI.LanguageLabel())

-- one short line each (two columns); a section that isn't there is left out
local ABOUT = {
    { "wanted", T("Most Wanted"), T("Your wanted level and coins.") },
    { "nemesis", T("Nemesis"), T("The bot that hunts you.") },
    { "events", T("Events"), T("Battlefronts, raids, World PvP.") },
    { "hardcore", T("Hardcore"), T("Permanent death and Mak'gora.") },
    { "companion", T("Companion"), T("Your own bot at your side.") },
    { "camp", T("Warband Camp"), T("Your account's own camp.") },
    { "group", T("Find a Group"), T("Bots fill your group.") },
    { "deeds", T("Deeds"), T("What the innkeepers heard.") },
    { "map", T("Map"), T("What your map shows.") },
}
-- a section loaded before this file can add its own line, first in the grid
for i, a in ipairs(WLUI.homeExtra or {}) do table.insert(ABOUT, i, a) end
local hSections = heading(home, T("Sections"))
local COL_W = math.floor((TW - 8) / 2)
local rows = {}
for i, a in ipairs(ABOUT) do
    local r = CreateFrame("Button", nil, home)
    r:SetWidth(COL_W)
    r:SetHeight(28)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(1, 1, 1, 0.08)
    hl:SetAllPoints(r)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 4, -2)
    r.name:SetText(a[2])
    r.what = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.what:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -1)
    r.what:SetWidth(COL_W - 8)
    r.what:SetJustifyH("LEFT")
    r.what:SetText(c(GREY, a[3]))
    r:SetScript("OnClick", function() PlaySound("igMainMenuOptionCheckBoxOn"); Main.Show(a[1]) end)
    r.key = a[1]
    rows[i] = r
end

local hGlance = heading(home, T("At a glance"))
local glance = {}
for i = 1, 5 do glance[i] = text(home) end

local homeFlow = flow(home)
local function drawHome()
    homeFlow.Reset()
    homeFlow.Put(hTitle, 4)
    homeFlow.Put(hIntro, 12)
    homeFlow.Put(hSections, 6)
    -- two columns; a row is as tall as the taller of its two (a line may wrap)
    local shown = {}
    for _, r in ipairs(rows) do
        if Main.Label(r.key) then shown[#shown + 1] = r else r:Hide() end
    end
    local y = homeFlow.y
    for i = 1, #shown, 2 do
        local h = 0
        for k = i, math.min(i + 1, #shown) do
            local r = shown[k]
            local rh = 3 + (r.name:GetHeight() or 12) + 1 + (r.what:GetHeight() or 10) + 3
            r:SetHeight(rh)
            if rh > h then h = rh end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", home, "TOPLEFT", PAD + (k - i) * (COL_W + 8), y)
            r:Show()
        end
        y = y - h - 1
    end
    homeFlow.y = y - 7
    homeFlow.Put(hGlance, 6)

    local out = {}
    local s = B.status
    if s then
        out[#out + 1] = (s.wanted > 0 and c(RED, TF("Wanted level %s", s.wanted)) or c(GREY, T("Not wanted")))
            .. c(GREY, "   -   ") .. CF(GREY, "Bounty coins %s", c(GOLD, WLUI.Num(s.coins)))
    elseif B.off then
        out[#out + 1] = c(GREY, T("Bounties are switched off on this realm."))
    end
    local hc = WLUI.Hardcore and WLUI.Hardcore.GlanceLine()
    if hc then out[#out + 1] = hc end
    local bf, tr, pvp = X.BattlefrontLine(), X.TownRaidLine(), X.WorldPvpLine()
    if bf then out[#out + 1] = bf end
    if tr then out[#out + 1] = tr end
    if pvp then out[#out + 1] = pvp end
    if #out == 0 or (not bf and not tr) then
        if X.Unsupported() then
            out[#out + 1] = c(GREY, T("This realm doesn't tell the next events yet."))
        elseif not X.at then
            out[#out + 1] = c(GREY, T("Asking the realm..."))
        elseif not bf and not tr then
            out[#out + 1] = c(GREY, T("No automatic events on this realm."))
        end
    end
    for i, fs in ipairs(glance) do
        fs:SetText(out[i] or "")
        if out[i] then homeFlow.Put(fs, 3) else fs:Hide() end
    end
end

-- ════════════════════════════════════════════════════════════════════════════
-- Most Wanted
-- ════════════════════════════════════════════════════════════════════════════
local wanted = Main.Page("wanted", { label = T("Most Wanted"), icon = "INV_Misc_Bone_HumanSkull_01", order = 3, dark = true })

local wSkull = wanted:CreateTexture(nil, "ARTWORK")
wSkull:SetTexture(SKULL)
wSkull:SetTexCoord(0.75, 1, 0.25, 0.5)
wSkull:SetWidth(36)
wSkull:SetHeight(36)
wSkull:SetPoint("TOPLEFT", wanted, "TOPLEFT", PAD, -14)
local wLevel = wanted:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
wLevel:SetPoint("TOPLEFT", wSkull, "TOPRIGHT", 10, -2)
local wSub = wanted:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
wSub:SetPoint("TOPLEFT", wLevel, "BOTTOMLEFT", 0, -3)

local wBar = CreateFrame("StatusBar", nil, wanted)
wBar:SetWidth(TW)
wBar:SetHeight(16)
wBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
wBar:SetStatusBarColor(0.75, 0.12, 0.08)
wBar:SetMinMaxValues(0, 1)
local wBarBg = wBar:CreateTexture(nil, "BACKGROUND")
wBarBg:SetAllPoints(wBar)
wBarBg:SetTexture(1, 1, 1, 0.08)
local wBarText = wBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
wBarText:SetPoint("CENTER", wBar, "CENTER", 0, 1)

local wStats = {}
for i = 1, 2 do wStats[i] = text(wanted) end
local wActiveHead = heading(wanted, T("Active now"))
local wActive = {}
for i = 1, 3 do wActive[i] = text(wanted) end
local wShopHead = heading(wanted, T("The bounty clerk"))
local wShopText = text(wanted)
wShopText:SetText(c(GREY, T("Smoke bombs, bodyguards and the clerk's goods, for bounty coins or gold. "
    .. "The shop opens anywhere to look; you can buy only standing by the clerk.")))
local wShopBtn = Main.Button(wanted, T("Open the shop"), 140, function()
    if B.Shop then B.Shop.OpenBeside(Main.frame) end
end)
local wMapBtn = Main.Button(wanted, T("World map"), 110, function() ToggleFrame(WorldMapFrame) end)
wMapBtn:SetPoint("LEFT", wShopBtn, "RIGHT", 8, 0)
local showTop = false
local wTopBtn = Main.Button(wanted, T("Top 10"), 90, function()
    showTop = not showTop
    if showTop then B.AskTop() end
    if wanted:IsVisible() then wanted:GetScript("OnShow")(wanted) end
end)
wTopBtn:SetPoint("LEFT", wMapBtn, "RIGHT", 8, 0)
local wMapNote = wanted:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
wMapNote:SetPoint("LEFT", wTopBtn, "RIGHT", 8, 0)
wMapNote:SetText(T("skulls = wanted"))

-- the top lists, in place of the rest of the page
local TOP_ROWS = 10
local topHeads = { heading(wanted, T("Right now"), math.floor(TW / 2) - 6), heading(wanted, T("All time"), math.floor(TW / 2) - 6) }
local topCols = { {}, {} }
for k = 1, 2 do
    for i = 1, TOP_ROWS do topCols[k][i] = text(wanted, "GameFontHighlightSmall", math.floor(TW / 2) - 10) end
end
local topNote = text(wanted, "GameFontDisableSmall")
local wEmpty = text(wanted, "GameFontDisable")

local wFlow = flow(wanted)
local function drawTop()
    for _, o in ipairs({ wSkull, wLevel, wSub, wBar, wActiveHead, wActiveHead.line, wEmpty, wShopHead, wShopHead.line,
                         wShopText }) do o:Hide() end
    for _, fs in ipairs(wStats) do fs:Hide() end
    for _, fs in ipairs(wActive) do fs:Hide() end
    wFlow.Reset(-14)
    wFlow.Put(wShopBtn, 14)
    wTopBtn:SetText(T("Back"))
    local top = wFlow.y
    local lists = B.top and { B.top.N, B.top.E }
    for k = 1, 2 do
        local x = PAD + (k - 1) * math.floor(TW / 2)
        topHeads[k]:ClearAllPoints()
        topHeads[k]:SetPoint("TOPLEFT", wanted, "TOPLEFT", x, top)
        topHeads[k]:Show(); topHeads[k].line:Show()
        local list = lists and lists[k] or {}
        for i, fs in ipairs(topCols[k]) do
            local e = list[i]
            if e then
                local line = c(GREY, (e.rank > 0 and e.rank or i) .. ".  ") .. c(WHITE, e.name)
                    .. c(GREY, "  -  ") .. c(RED, TF("level %s", e.wanted))
                if k == 1 and e.bounty > 0 then line = line .. c(GREY, "  (" .. WLUI.Num(e.bounty) .. ")") end
                fs:SetText(line)
                fs:ClearAllPoints()
                fs:SetPoint("TOPLEFT", wanted, "TOPLEFT", x + 2, top - 20 - (i - 1) * 15)
                fs:Show()
            else
                fs:Hide()
            end
        end
    end
    local n = lists and math.max(#lists[1], #lists[2]) or 0
    if not B.top then
        topNote:SetText(B.off and T("This realm has bounties switched off.")
            or (B.topAskedAt and GetTime() - B.topAskedAt > 4) and T("This realm doesn't support the top lists yet.")
            or T("Asking the realm..."))
    elseif n == 0 then
        topNote:SetText(T("Nobody yet."))
    else
        topNote:SetText(T("Right now: wanted level and wanted points.  All time: the highest wanted level reached."))
    end
    topNote:ClearAllPoints()
    topNote:SetPoint("TOPLEFT", wanted, "TOPLEFT", PAD, top - 26 - math.max(1, n) * 15)
    topNote:Show()
end

local function drawWanted()
    if showTop then return drawTop() end
    wTopBtn:SetText(T("Top 10"))
    for k = 1, 2 do
        topHeads[k]:Hide(); topHeads[k].line:Hide()
        for _, fs in ipairs(topCols[k]) do fs:Hide() end
    end
    topNote:Hide()
    local s = B.status
    local show = s ~= nil
    for _, o in ipairs({ wSkull, wLevel, wSub, wBar, wActiveHead, wActiveHead.line }) do
        if show then o:Show() else o:Hide() end
    end
    if not show then
        for _, fs in ipairs(wStats) do fs:Hide() end
        for _, fs in ipairs(wActive) do fs:Hide() end
        if B.off then
            wEmpty:SetText(T("This realm has bounties switched off."))
        elseif B.askedAt and GetTime() - B.askedAt > 4 then
            wEmpty:SetText(T("This realm doesn't support this section yet."))
        else
            wEmpty:SetText(T("Asking the realm..."))
        end
        wFlow.Reset(-14)
        wFlow.Put(wEmpty, 18)
        wFlow.Put(wShopHead, 6)
        wFlow.Put(wShopText, 8)
        wFlow.Put(wShopBtn, 0)
        return
    end
    wEmpty:Hide()
    local now = GetTime()
    if s.wanted > 0 then
        wLevel:SetText(c(RED, TF("Wanted level %s", s.wanted)))
        wSkull:SetDesaturated(false)
        wSkull:SetAlpha(1)
    else
        wLevel:SetText(c(GREY, T("Not wanted")))
        wSkull:SetDesaturated(true)
        wSkull:SetAlpha(0.5)
    end
    wSub:SetText(CF(GREY, "Wanted points %s", c(WHITE, WLUI.Num(s.bounty))))
    local from = B.LevelStart(s.wanted)
    local span = math.max(1, s.nextAt - from)
    wBar:SetValue(math.max(0, math.min(1, (s.bounty - from) / span)))
    local need = math.max(0, s.nextAt - s.bounty)
    wBarText:SetText(WLUI.Num(s.bounty) .. " / " .. WLUI.Num(s.nextAt)
        .. c(GREY, "   -   " .. TF("%s more to level %s", WLUI.Num(need), s.wanted + 1)))

    wFlow.Reset(-62)
    wFlow.Put(wBar, 10)
    wStats[1]:SetText(CF(GREY, "Bounty coins %s", c(GOLD, WLUI.Num(s.coins))))
    wStats[2]:SetText(CF(GREY, "Best wanted level %s", c(WHITE, s.best)) .. c(GREY, "   -   ") .. CF(GREY, "Hunters slain %s", c(WHITE, s.slain)))
    wFlow.Put(wStats[1], 3)
    wFlow.Put(wStats[2], 12)

    wFlow.Put(wActiveHead, 6)
    local out = {}
    if B.Hunting() then
        out[#out + 1] = c(RED, T("A hunter is on your trail")) .. c(GREY, " - " .. T("the bar at the top of the screen shows it."))
    end
    if s.smokeEnd and s.smokeEnd > now then
        out[#out + 1] = CF(GREY, "%s: hunters cannot find you for %s", c(GREEN, T("Smoke bomb")), c(WHITE, WLUI.Clock(s.smokeEnd - now)))
    end
    if s.guards > 0 and s.guardEnd and s.guardEnd > now then
        out[#out + 1] = CF(GREY, "%s with you for %s",
            c(GREEN, TF(s.guards == 1 and "%s hired guard" or "%s hired guards", s.guards)), c(WHITE, WLUI.Clock(s.guardEnd - now)))
    end
    if #out == 0 then out[1] = c(GREY, T("Nothing active.")) end
    for i, fs in ipairs(wActive) do
        fs:SetText(out[i] or "")
        if out[i] then wFlow.Put(fs, 3) else fs:Hide() end
    end
    wFlow.y = wFlow.y - 9
    wFlow.Put(wShopHead, 6)
    wFlow.Put(wShopText, 8)
    wFlow.Put(wShopBtn, 0)
end

wanted:SetScript("OnShow", function()
    B.Ask()
    drawWanted()
    WLUI:After(4.2, function() if wanted:IsVisible() then drawWanted() end end)
end)
do
    local acc = 0
    wanted:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.5 then return end
        acc = 0
        drawWanted()      -- the smoke and guard clocks
    end)
end
B.OnChange(function() if wanted:IsVisible() then drawWanted() end end)

-- ════════════════════════════════════════════════════════════════════════════
-- Events
-- ════════════════════════════════════════════════════════════════════════════
local events = Main.Page("events", { label = T("Events"), icon = "INV_BannerPVP_02", order = 5, dark = true })

local function block(label, dbKey, barName, tip)
    local b = { head = heading(events, label), status = text(events, "GameFontNormal"), lines = {} }
    for i = 1, 5 do b.lines[i] = text(events) end
    b.check = Main.Check(events, nil, T("Show the bar"), function(on)
        if WLUI.db then WLUI.db[dbKey] = not on end
        if not on and _G[barName] then _G[barName]:Hide() end
    end, tip)
    b.dbKey = dbKey
    return b
end
local bfBlock = block(T("Battlefront"), "hideBattlefrontBar", "WLUI_BattlefrontBar",
    T("The Battlefront bar at the top of the screen, when you are at the point."))
local trBlock = block(T("Town Raid"), "hideTownRaidBar", "WLUI_TownRaidBar",
    T("The Town Raid bar at the top of the screen, when you are at the town."))
local pvpHead = heading(events, T("World PvP"))
local pvpStatus = text(events, "GameFontHighlightSmall")
local evNote = text(events, "GameFontDisableSmall")

local evFlow = flow(events)

local function fill(b, status, lines)
    evFlow.Put(b.head, 6)
    b.check:ClearAllPoints()
    b.check:SetPoint("TOPRIGHT", events, "TOPRIGHT", -PAD - 14 - b.check.label:GetStringWidth(), evFlow.y + 24)
    b.check:SetChecked(not (WLUI.db and WLUI.db[b.dbKey]))
    b.check:Show()
    b.status:SetText(status)
    evFlow.Put(b.status, 3)
    for i, fs in ipairs(b.lines) do
        fs:SetText(lines[i] or "")
        if lines[i] then evFlow.Put(fs, 3) else fs:Hide() end
    end
    evFlow.y = evFlow.y - 6
end

local function bfStatus(bf)
    if bf.state == "off" then return c(GREY, T("Off on this realm.")) end
    if bf.state == "soon" then return c(WHITE, T("The next one is being set - a moment...")) end
    local left = X.Left(bf)
    if bf.state == "on" then
        return CF(GREEN, "On now in %s", c(WHITE, bf.zone ~= "" and bf.zone or T("a zone"))) .. c(GREY, "   -   ")
            .. (left and c(WHITE, TF("%s left", WLUI.Clock(left))) or c(GREY, T("no time limit")))
    end
    return left and CF(WHITE, "Next one in %s", c(GOLD, WLUI.Clock(left))) or c(WHITE, T("Next one: soon"))
end

local function bfLines(bf)
    local out = {}
    out[#out + 1] = c(GREY, T("A capture point erupts in a random open-world zone, and both factions - players and bots - "
        .. "fight over its banner. Hold it at 100% long enough and your side wins. The zone is known only when it starts."))
    if bf.state ~= "off" then
        out[#out + 1] = c(GREY, bf.duration > 0 and TF("Time limit: %s min.", bf.duration) or T("No time limit."))
    end
    if bf.gold > 0 or bf.honor > 0 or bf.buff then
        local pay = {}
        if bf.gold > 0 then pay[#pay + 1] = WLUI.Money(bf.gold) end
        if bf.honor > 0 then pay[#pay + 1] = TF("%s honor", WLUI.Num(bf.honor)) end
        local s = table.concat(pay, ", ")
        if bf.buff then s = s .. (s ~= "" and (" " .. T("and") .. " ") or "") .. T("a war buff (Rallying Cry)") end
        out[#out + 1] = c(GOLD, T("Winners:")) .. " " .. s
    end
    if bf.consolation > 0 then
        out[#out + 1] = c(GOLD, T("Losers:")) .. " " .. TF("%s honor", WLUI.Num(bf.consolation))
    end
    if bf.gold > 0 or bf.honor > 0 or bf.consolation > 0 then
        out[#out + 1] = c(GREY, T("Paid to the real players at the point when it is decided."))
    end
    return out
end

local function hour(h) return string.format("%02d:00", h % 24) end

local function trStatus(tr)
    local left = X.Left(tr)
    local att = X.FactionName(tr.attackers) or T("Raiders")
    if tr.state == "off" then return c(GREY, T("Automatic town raids are off on this realm.")) end
    if tr.state == "warning" then
        return c(RED, TF("%s march on %s", att, tr.town)) .. (left and (c(GREY, "   -   ") .. CF(GREY, "strikes in %s", c(WHITE, WLUI.Clock(left)))) or "")
    end
    if tr.state == "on" then
        return c(RED, TF("%s is under attack", tr.town)) .. c(GREY, " " .. TF("by the %s", att))
            .. (left and (c(GREY, "   -   ") .. c(WHITE, TF("%s left", WLUI.Clock(left)))) or "")
    end
    if tr.state == "ghost" then
        return c(GREY, TF("%s fell: a ghost town, held by the %s until its banner is taken down.", tr.town, att))
    end
    if left then
        return CF(WHITE, "Next one in %s", c(GOLD, WLUI.Clock(left))) .. c(GREY, " " .. T("at the earliest"))
    end
    return c(WHITE, T("The next one is not set yet."))
end

local function trLines(tr)
    local out = {}
    out[#out + 1] = c(GREY, T("Bots of one faction march on a town of the other. Everyone online is warned before it strikes; "
        .. "real players of both sides can fight there. A fallen town stays a ghost town until its banner is taken down."))
    if tr.state ~= "off" then
        if tr.startHour ~= tr.endHour then
            out[#out + 1] = c(GREY, TF("Raids come only between %s and %s server time. "
                .. "A battlefront nearby can hold the next one back.", hour(tr.startHour), hour(tr.endHour)))
        else
            out[#out + 1] = c(GREY, T("Raids can come at any hour. A battlefront nearby can hold the next one back."))
        end
    end
    -- with sieges on, a planted siege pays battleground honor;
    -- a town without a siege, or a siege ended before the banner is planted,
    -- pays the flat honor. With sieges off, only the flat honor.
    if tr.siege then
        out[#out + 1] = c(GOLD, T("Sieges:")) .. " " .. T("battleground honor for your level, as a random battleground pays "
            .. "(first win of the day, any win, or a loss)") .. c(GREY, " - " .. T("once the banner is planted, only to who fought in the ring."))
    end
    if tr.honor > 0 then
        out[#out + 1] = c(GOLD, tr.siege and T("Other raids:") or T("Pays:")) .. " " .. TF("%s honor", WLUI.Num(tr.honor)) .. " "
            .. c(GREY, tr.siege and T("to the real players of the winning side near the town "
                .. "(a town without a siege, or a siege that ends before the banner is planted).")
                or T("to the real players of the winning side near the town."))
    end
    return out
end

local function drawEvents()
    evFlow.Reset(-14)
    local bf, tr = X.bf, X.tr
    if not bf and not tr then
        bfBlock.check:Hide(); trBlock.check:Hide()
        pvpHead:Hide(); pvpHead.line:Hide(); pvpStatus:Hide()
        for _, b in ipairs({ bfBlock, trBlock }) do
            b.head:Hide(); b.head.line:Hide(); b.status:Hide()
            for _, fs in ipairs(b.lines) do fs:Hide() end
        end
        evNote:SetText(X.Unsupported() and T("This realm doesn't support this section yet.") or T("Asking the realm..."))
        evFlow.Put(evNote, 0)
        return
    end
    bfBlock.head.line:Show(); trBlock.head.line:Show()
    if bf then fill(bfBlock, bfStatus(bf), bfLines(bf)) end
    if tr then fill(trBlock, trStatus(tr), trLines(tr)) end
    local pvp = X.pvp
    if pvp then
        evFlow.Put(pvpHead, 6)
        local line
        if pvp.mode == "off" then
            line = c(GREY, T("Off on this realm."))
        else
            line = c(WHITE, X.WorldPvpLine() or "") .. c(GREY, ": " .. T("the other faction, bots too, outside Dalaran and Shattrath."))
        end
        pvpStatus:SetText(line)
        evFlow.Put(pvpStatus, 6)
    else
        pvpHead:Hide(); pvpHead.line:Hide(); pvpStatus:Hide()
    end
    evNote:SetText(T("Times update by themselves while this page is open."))
    evFlow.Put(evNote, 0)
end

-- Ask on open and every 30 s while Events or Home is on screen; a "soon"
-- (the next battlefront being set) asks again a few seconds later.
local sinceAsk = 0
local function asking(page, draw)
    page:SetScript("OnShow", function()
        sinceAsk = 0
        X.Ask()
        if page == home then B.Ask() end
        draw()
        WLUI:After(4.2, function() if page:IsVisible() then draw() end end)
    end)
    local acc = 0
    page:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 1 then return end
        sinceAsk = sinceAsk + acc
        acc = 0
        local soon = X.bf and X.bf.state == "soon"
        if sinceAsk >= 30 or (soon and sinceAsk >= 4) then
            sinceAsk = 0
            X.Ask()
        end
        draw()
    end)
end
asking(events, drawEvents)
asking(home, drawHome)
X.OnChange(function()
    if events:IsVisible() then drawEvents() end
    if home:IsVisible() then drawHome() end
end)
B.OnChange(function() if home:IsVisible() then drawHome() end end)

-- ════════════════════════════════════════════════════════════════════════════
-- Map
-- ════════════════════════════════════════════════════════════════════════════
local map = Main.Page("map", { label = T("Map"), icon = "INV_Misc_Map_01", order = 11, dark = true })
local mHead = heading(map, T("On your world map"))
local mHead2 = heading(map, T("Whose"))
local OPTIONS = {
    { "EVT", T("World events"), T("Battlefronts, town raids and bounty hunts that are on now.") },
    { "CAMP", T("Warband camps"), T("Every player's Warband camp.") },
    { "WANTED", T("Most wanted"), T("A skull on every wanted character, bot or player. Click one for the list.") },
}
local WHOSE = {
    { "bots", T("Bots"), T("Markers of bots.") },
    { "players", T("Real players"), T("Markers of real players.") },
}
local checks = {}
local function mapCheck(o)
    local cb = Main.Check(map, nil, o[2], function(on)
        if WLUI.Map then WLUI.Map.SetOption(o[1], on) end
    end)
    cb.key = o[1]
    local note = cb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    note:SetPoint("LEFT", cb.label, "RIGHT", 10, 0)
    note:SetText(o[3])
    checks[#checks + 1] = cb
    return cb
end
local mFlow = flow(map)
local mBoxes1, mBoxes2 = {}, {}
for _, o in ipairs(OPTIONS) do mBoxes1[#mBoxes1 + 1] = mapCheck(o) end
for _, o in ipairs(WHOSE) do mBoxes2[#mBoxes2 + 1] = mapCheck(o) end
local mOpen = Main.Button(map, T("Open the world map"), 160, function() ToggleFrame(WorldMapFrame) end)
local mNote = text(map, "GameFontDisableSmall")
mNote:SetText(T("The same switches are in the WoW Legends menu at the top right of the world map."))

local function drawMap()
    mFlow.Reset(-14)
    mFlow.Put(mHead, 8)
    for _, cb in ipairs(mBoxes1) do mFlow.Put(cb, 2, PAD + 4) end
    mFlow.y = mFlow.y - 10
    mFlow.Put(mHead2, 8)
    for _, cb in ipairs(mBoxes2) do mFlow.Put(cb, 2, PAD + 4) end
    mFlow.y = mFlow.y - 14
    mFlow.Put(mOpen, 10)
    mFlow.Put(mNote, 0)
    for _, cb in ipairs(checks) do
        cb:SetChecked(WLUI.Map and WLUI.Map.GetOption(cb.key))
    end
end
map:SetScript("OnShow", drawMap)
Main.RefreshMap = function() if map:IsVisible() then drawMap() end end

end)
