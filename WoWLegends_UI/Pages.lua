-- WoWLegends_UI/Pages.lua
-- The sections of the WoW Legends window (MainFrame.lua) that have no file of
-- their own: Home, Most Wanted, Events and Map. Nemesis is drawn by
-- WhoKnows.lua; the others have their own files (Hardcore, Companion, Camp,
-- Lfg, Deeds).
-- Data: Bounty.lua (WLBOUNTY), Next.lua (WLNEXT), WorldMap.lua (the filters).

local _, WLUI = ...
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
local home = Main.Page("home", { label = "Home", icon = "INV_Misc_Book_09", order = 1, dark = true })

local hTitle = text(home, "GameFontNormalLarge")
hTitle:SetText("WoW Legends")
local hIntro = text(home, "GameFontHighlightSmall")
hIntro:SetText("The UI for this realm's own features, all in one window. Pick a section on the left or below;"
    .. c(GREY, " the bars and alerts still pop up on their own."))

-- one short line each (two columns); a section that isn't there is left out
local ABOUT = {
    { "wanted", "Most Wanted", "Your wanted level and coins." },
    { "nemesis", "Nemesis", "The bot that hunts you." },
    { "events", "Events", "Battlefronts, raids, World PvP." },
    { "hardcore", "Hardcore", "Permanent death and Mak'gora." },
    { "companion", "Companion", "Your own bot at your side." },
    { "camp", "Warband Camp", "Your account's own camp." },
    { "group", "Find a Group", "Bots fill your group." },
    { "deeds", "Deeds", "What the innkeepers heard." },
    { "map", "Map", "What your map shows." },
}
-- a section loaded before this file can add its own line, first in the grid
for i, a in ipairs(WLUI.homeExtra or {}) do table.insert(ABOUT, i, a) end
local hSections = heading(home, "Sections")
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

local hGlance = heading(home, "At a glance")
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
        out[#out + 1] = (s.wanted > 0 and c(RED, "Wanted level " .. s.wanted) or c(GREY, "Not wanted"))
            .. c(GREY, "   -   Bounty coins ") .. c(GOLD, WLUI.Num(s.coins))
    elseif B.off then
        out[#out + 1] = c(GREY, "Bounties are switched off on this realm.")
    end
    local hc = WLUI.Hardcore and WLUI.Hardcore.GlanceLine()
    if hc then out[#out + 1] = hc end
    local bf, tr, pvp = X.BattlefrontLine(), X.TownRaidLine(), X.WorldPvpLine()
    if bf then out[#out + 1] = bf end
    if tr then out[#out + 1] = tr end
    if pvp then out[#out + 1] = pvp end
    if #out == 0 or (not bf and not tr) then
        if X.Unsupported() then
            out[#out + 1] = c(GREY, "This realm doesn't tell the next events yet.")
        elseif not X.at then
            out[#out + 1] = c(GREY, "Asking the realm...")
        elseif not bf and not tr then
            out[#out + 1] = c(GREY, "No automatic events on this realm.")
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
local wanted = Main.Page("wanted", { label = "Most Wanted", icon = "INV_Misc_Bone_HumanSkull_01", order = 3, dark = true })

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
local wActiveHead = heading(wanted, "Active now")
local wActive = {}
for i = 1, 3 do wActive[i] = text(wanted) end
local wShopHead = heading(wanted, "The bounty clerk")
local wShopText = text(wanted)
wShopText:SetText(c(GREY, "Smoke bombs, bodyguards and the clerk's goods, for bounty coins or gold. "
    .. "The shop opens anywhere to look; you can buy only standing by the clerk."))
local wShopBtn = Main.Button(wanted, "Open the shop", 140, function()
    if B.Shop then B.Shop.OpenBeside(Main.frame) end
end)
local wMapBtn = Main.Button(wanted, "World map", 110, function() ToggleFrame(WorldMapFrame) end)
wMapBtn:SetPoint("LEFT", wShopBtn, "RIGHT", 8, 0)
local showTop = false
local wTopBtn = Main.Button(wanted, "Top 10", 90, function()
    showTop = not showTop
    if showTop then B.AskTop() end
    if wanted:IsVisible() then wanted:GetScript("OnShow")(wanted) end
end)
wTopBtn:SetPoint("LEFT", wMapBtn, "RIGHT", 8, 0)
local wMapNote = wanted:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
wMapNote:SetPoint("LEFT", wTopBtn, "RIGHT", 8, 0)
wMapNote:SetText("skulls = wanted")

-- the top lists, in place of the rest of the page
local TOP_ROWS = 10
local topHeads = { heading(wanted, "Right now", math.floor(TW / 2) - 6), heading(wanted, "All time", math.floor(TW / 2) - 6) }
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
    wTopBtn:SetText("Back")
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
                    .. c(GREY, "  -  ") .. c(RED, "level " .. e.wanted)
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
        topNote:SetText(B.off and "This realm has bounties switched off."
            or (B.topAskedAt and GetTime() - B.topAskedAt > 4) and "This realm doesn't support the top lists yet."
            or "Asking the realm...")
    elseif n == 0 then
        topNote:SetText("Nobody yet.")
    else
        topNote:SetText("Right now: wanted level and wanted points.  All time: the highest wanted level reached.")
    end
    topNote:ClearAllPoints()
    topNote:SetPoint("TOPLEFT", wanted, "TOPLEFT", PAD, top - 26 - math.max(1, n) * 15)
    topNote:Show()
end

local function drawWanted()
    if showTop then return drawTop() end
    wTopBtn:SetText("Top 10")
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
            wEmpty:SetText("This realm has bounties switched off.")
        elseif B.askedAt and GetTime() - B.askedAt > 4 then
            wEmpty:SetText("This realm doesn't support this section yet.")
        else
            wEmpty:SetText("Asking the realm...")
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
        wLevel:SetText(c(RED, "Wanted level " .. s.wanted))
        wSkull:SetDesaturated(false)
        wSkull:SetAlpha(1)
    else
        wLevel:SetText(c(GREY, "Not wanted"))
        wSkull:SetDesaturated(true)
        wSkull:SetAlpha(0.5)
    end
    wSub:SetText(c(GREY, "Wanted points ") .. WLUI.Num(s.bounty))
    local from = B.LevelStart(s.wanted)
    local span = math.max(1, s.nextAt - from)
    wBar:SetValue(math.max(0, math.min(1, (s.bounty - from) / span)))
    local need = math.max(0, s.nextAt - s.bounty)
    wBarText:SetText(WLUI.Num(s.bounty) .. " / " .. WLUI.Num(s.nextAt)
        .. c(GREY, "   -   " .. WLUI.Num(need) .. " more to level " .. (s.wanted + 1)))

    wFlow.Reset(-62)
    wFlow.Put(wBar, 10)
    wStats[1]:SetText(c(GREY, "Bounty coins ") .. c(GOLD, WLUI.Num(s.coins)))
    wStats[2]:SetText(c(GREY, "Best wanted level ") .. s.best .. c(GREY, "   -   Hunters slain ") .. s.slain)
    wFlow.Put(wStats[1], 3)
    wFlow.Put(wStats[2], 12)

    wFlow.Put(wActiveHead, 6)
    local out = {}
    if B.Hunting() then
        out[#out + 1] = c(RED, "A hunter is on your trail") .. c(GREY, " - the bar at the top of the screen shows it.")
    end
    if s.smokeEnd and s.smokeEnd > now then
        out[#out + 1] = c(GREEN, "Smoke bomb") .. c(GREY, ": hunters cannot find you for ") .. WLUI.Clock(s.smokeEnd - now)
    end
    if s.guards > 0 and s.guardEnd and s.guardEnd > now then
        out[#out + 1] = c(GREEN, s.guards == 1 and "1 hired guard" or (s.guards .. " hired guards"))
            .. c(GREY, " with you for ") .. WLUI.Clock(s.guardEnd - now)
    end
    if #out == 0 then out[1] = c(GREY, "Nothing active.") end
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
local events = Main.Page("events", { label = "Events", icon = "INV_BannerPVP_02", order = 5, dark = true })

local function block(label, dbKey, barName, tip)
    local b = { head = heading(events, label), status = text(events, "GameFontNormal"), lines = {} }
    for i = 1, 5 do b.lines[i] = text(events) end
    b.check = Main.Check(events, nil, "Show the bar", function(on)
        if WLUI.db then WLUI.db[dbKey] = not on end
        if not on and _G[barName] then _G[barName]:Hide() end
    end, tip)
    b.dbKey = dbKey
    return b
end
local bfBlock = block("Battlefront", "hideBattlefrontBar", "WLUI_BattlefrontBar",
    "The Battlefront bar at the top of the screen, when you are at the point.")
local trBlock = block("Town Raid", "hideTownRaidBar", "WLUI_TownRaidBar",
    "The Town Raid bar at the top of the screen, when you are at the town.")
local pvpHead = heading(events, "World PvP")
local pvpStatus = text(events, "GameFontHighlightSmall")
local evNote = text(events, "GameFontDisableSmall")

local evFlow = flow(events)

local function fill(b, status, lines)
    evFlow.Put(b.head, 6)
    b.check:ClearAllPoints()
    b.check:SetPoint("TOPRIGHT", events, "TOPRIGHT", -PAD - 112, evFlow.y + 24)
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
    if bf.state == "off" then return c(GREY, "Off on this realm.") end
    if bf.state == "soon" then return c(WHITE, "The next one is being set - a moment...") end
    local left = X.Left(bf)
    if bf.state == "on" then
        return c(GREEN, "On now") .. c(WHITE, " in " .. (bf.zone ~= "" and bf.zone or "a zone"))
            .. (left and c(GREY, "   -   ") .. c(WHITE, WLUI.Clock(left) .. " left") or c(GREY, "   -   no time limit"))
    end
    return left and (c(WHITE, "Next one in ") .. c(GOLD, WLUI.Clock(left))) or c(WHITE, "Next one: soon")
end

local function bfLines(bf)
    local out = {}
    out[#out + 1] = c(GREY, "A capture point erupts in a random open-world zone, and both factions - players and bots - "
        .. "fight over its banner. Hold it at 100% long enough and your side wins. The zone is known only when it starts.")
    if bf.state ~= "off" then
        out[#out + 1] = c(GREY, bf.duration > 0 and ("Time limit: " .. bf.duration .. " min.") or "No time limit.")
    end
    if bf.gold > 0 or bf.honor > 0 or bf.buff then
        local pay = {}
        if bf.gold > 0 then pay[#pay + 1] = WLUI.Money(bf.gold) end
        if bf.honor > 0 then pay[#pay + 1] = WLUI.Num(bf.honor) .. " honor" end
        local s = table.concat(pay, ", ")
        if bf.buff then s = s .. (s ~= "" and " and " or "") .. "a war buff (Rallying Cry)" end
        out[#out + 1] = c(GOLD, "Winners: ") .. s
    end
    if bf.consolation > 0 then
        out[#out + 1] = c(GOLD, "Losers: ") .. WLUI.Num(bf.consolation) .. " honor"
    end
    if bf.gold > 0 or bf.honor > 0 or bf.consolation > 0 then
        out[#out + 1] = c(GREY, "Paid to the real players at the point when it is decided.")
    end
    return out
end

local function hour(h) return string.format("%02d:00", h % 24) end

local function trStatus(tr)
    local left = X.Left(tr)
    local att = X.FactionName(tr.attackers) or "Raiders"
    if tr.state == "off" then return c(GREY, "Automatic town raids are off on this realm.") end
    if tr.state == "warning" then
        return c(RED, att .. " march on " .. tr.town) .. (left and (c(GREY, "   -   strikes in ") .. c(WHITE, WLUI.Clock(left))) or "")
    end
    if tr.state == "on" then
        return c(RED, tr.town .. " is under attack") .. c(GREY, " by the " .. att)
            .. (left and (c(GREY, "   -   ") .. c(WHITE, WLUI.Clock(left) .. " left")) or "")
    end
    if tr.state == "ghost" then
        return c(GREY, tr.town .. " fell: a ghost town, held by the " .. att .. " until its banner is taken down.")
    end
    if left then
        return c(WHITE, "Next one in ") .. c(GOLD, WLUI.Clock(left)) .. c(GREY, " at the earliest")
    end
    return c(WHITE, "The next one is not set yet.")
end

local function trLines(tr)
    local out = {}
    out[#out + 1] = c(GREY, "Bots of one faction march on a town of the other. Everyone online is warned before it strikes; "
        .. "real players of both sides can fight there. A fallen town stays a ghost town until its banner is taken down.")
    if tr.state ~= "off" then
        if tr.startHour ~= tr.endHour then
            out[#out + 1] = c(GREY, "Raids come only between " .. hour(tr.startHour) .. " and " .. hour(tr.endHour)
                .. " server time. A battlefront nearby can hold the next one back.")
        else
            out[#out + 1] = c(GREY, "Raids can come at any hour. A battlefront nearby can hold the next one back.")
        end
    end
    -- with sieges on, a planted siege pays battleground honor;
    -- a town without a siege, or a siege ended before the banner is planted,
    -- pays the flat honor. With sieges off, only the flat honor.
    if tr.siege then
        out[#out + 1] = c(GOLD, "Sieges: ") .. "battleground honor for your level, as a random battleground pays "
            .. "(first win of the day, any win, or a loss)" .. c(GREY, " - once the banner is planted, only to who fought in the ring.")
    end
    if tr.honor > 0 then
        out[#out + 1] = c(GOLD, tr.siege and "Other raids: " or "Pays: ") .. WLUI.Num(tr.honor) .. " honor"
            .. c(GREY, " to the real players of the winning side near the town"
            .. (tr.siege and " (a town without a siege, or a siege that ends before the banner is planted)." or "."))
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
        evNote:SetText(X.Unsupported() and "This realm doesn't support this section yet." or "Asking the realm...")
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
            line = c(GREY, "Off on this realm.")
        else
            line = c(WHITE, X.WorldPvpLine() or "") .. c(GREY, ": the other faction, bots too, outside Dalaran and Shattrath.")
        end
        pvpStatus:SetText(line)
        evFlow.Put(pvpStatus, 6)
    else
        pvpHead:Hide(); pvpHead.line:Hide(); pvpStatus:Hide()
    end
    evNote:SetText("Times update by themselves while this page is open.")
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
local map = Main.Page("map", { label = "Map", icon = "INV_Misc_Map_01", order = 11, dark = true })
local mHead = heading(map, "On your world map")
local mHead2 = heading(map, "Whose")
local OPTIONS = {
    { "EVT", "World events", "Battlefronts, town raids and bounty hunts that are on now." },
    { "CAMP", "Warband camps", "Every player's Warband camp." },
    { "WANTED", "Most wanted", "A skull on every wanted character, bot or player. Click one for the list." },
}
local WHOSE = {
    { "bots", "Bots", "Markers of bots." },
    { "players", "Real players", "Markers of real players." },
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
local mOpen = Main.Button(map, "Open the world map", 160, function() ToggleFrame(WorldMapFrame) end)
local mNote = text(map, "GameFontDisableSmall")
mNote:SetText("The same switches are in the WoW Legends menu at the top right of the world map.")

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
