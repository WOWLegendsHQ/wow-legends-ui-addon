-- WoWLegends_UI/Camp.lua
-- The Warband Camp section: your account's camp, what you can put
-- up, the nearest thing turned or taken down, and other camps to visit.
-- Addon messages (prefix WLCAMP):
--   C->S  Q (state)  K (catalogue)  L (other camps)
--   S->C  S state zone areaId x y props maxProps claimCdSecs inCamp  |  X
--         K key label kind ... KD count   |   O name zone yards ... OD count
-- Actions are the existing .camp commands (WLUI:Command); the window asks Q
-- again 1.5 s after each one. Buttons show only after the realm answered.
--
-- Test without the server:  /wlcamp test [none|away|off]

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, CF, TS = WLUI.T, WLUI.TF, WLUI.CF, WLUI.TS
local Main = WLUI.Main
local c, GOLD, GREY, WHITE, RED, GREEN = Main.C, Main.GOLD, Main.GREY, Main.WHITE, Main.RED, Main.GREEN
local PAD, TW = Main.PAD, Main.TW

local C = {}
WLUI.Camp = C

local PREFIX = "WLCAMP"
local askQ = WLUI:Pacer(PREFIX, 2.1)
local askK = WLUI:Pacer(PREFIX, 10.1)
local askL = WLUI:Pacer(PREFIX, 5.1)

C.status, C.off, C.catalogue, C.camps = nil, false, nil, nil
C.askedAt, C.at = nil, nil
local notify
C.OnChange, notify = WLUI:Listeners("camp")

function C.Ask() if not C.askedAt then C.askedAt = GetTime() end; askQ("Q") end
function C.AskCatalogue() askK("K") end
function C.AskCamps() askL("L") end

local function command(text)
    WLUI:Command(text)
    WLUI:After(1.5, C.Ask)
end
C.Command = command

-- ── Messages ────────────────────────────────────────────────────────────────
local pendingK, pendingO = nil, nil
WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") then return end
    local t = f[1]
    if t == "S" then
        local cd = tonumber(f[9]) or 0
        C.status = {
            state = f[2] == "camp" and "camp" or "none", zone = f[3] or "",
            areaId = tonumber(f[4]) or 0, x = tonumber(f[5]) or 0, y = tonumber(f[6]) or 0,
            props = tonumber(f[7]) or 0, maxProps = tonumber(f[8]) or 0,
            cdEnd = cd > 0 and (GetTime() + cd) or nil, inCamp = f[10] == "1",
        }
        C.off, C.at = false, GetTime()
        notify("status")
    elseif t == "X" then
        C.off, C.status, C.at = true, nil, GetTime()
        notify("off")
    elseif t == "K" then
        pendingK = pendingK or {}
        pendingK[#pendingK + 1] = { key = f[2] or "", label = f[3] ~= "" and f[3] or (f[2] or "?"), kind = f[4] or "prop" }
    elseif t == "KD" then
        C.catalogue = pendingK or {}
        pendingK = nil
        notify("catalogue")
    elseif t == "O" then
        pendingO = pendingO or {}
        pendingO[#pendingO + 1] = { name = f[2] or "?", zone = f[3] or "", yards = tonumber(f[4]) or -1 }
    elseif t == "OD" then
        C.camps = pendingO or {}
        pendingO = nil
        notify("camps")
    end
    -- Q / K / L: my own request coming back from a realm without the server half
end)

function C.CooldownLeft()
    local s = C.status
    if not s or not s.cdEnd then return 0 end
    return math.max(0, s.cdEnd - GetTime())
end

-- ════════════════════════════════════════════════════════════════════════════
-- The section
-- ════════════════════════════════════════════════════════════════════════════
local page = Main.Page("camp", { label = T("Warband Camp"), icon = "INV_Misc_Rune_01", order = 8, dark = true })

local sTitle = Main.Text(page, "GameFontNormalLarge")
local sSub = Main.Text(page)
local note = Main.Text(page, "GameFontDisable")

local BTN_W = 92
local actions = {
    { "claim", T("Claim here"), ".camp claim", T("Claim the ground you stand on as your account's camp.") },
    { "go", T("Go there"), ".camp go", T("Travel to your camp.") },
    { "back", T("Head back"), ".camp back", T("Return to where you were before you went to your camp.") },
    { "alts", T("Gather alts"), ".camp alts", T("Your other characters gather at the camp. Stand in it first.") },
    { "leave", T("Give it up"), nil, T("Give up your camp. This cannot be undone.") },
}
local actionBtn = {}
for i, a in ipairs(actions) do
    local b = Main.Button(page, a[2], BTN_W, function()
        if a[1] == "leave" then
            Main.Confirm("CAMP_LEAVE", T("Give up your Warband Camp?\n\nEverything put up there goes with it. This cannot be undone."),
                function() command(".camp leave confirm") end)
        else
            command(a[3])
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(a[2], 1, 0.82, 0)
        GameTooltip:AddLine(a[4], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    actionBtn[a[1]] = b
    actionBtn[i] = b
end

-- left: the catalogue (3 columns x 6 rows, paged) or the camps to visit
local GRID_X, GRID_COLS, GRID_ROWS = PAD, 3, 6
local CELL_W, CELL_H = 106, 22
local PER_PAGE = GRID_COLS * GRID_ROWS
local gridHead = Main.Heading(page, T("Put up where you stand"), GRID_COLS * (CELL_W + 4) + 4)
local cells = {}
for i = 1, PER_PAGE do
    local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    b:SetWidth(CELL_W)
    b:SetHeight(CELL_H - 2)
    Main.FitButton(b)
    b:SetScript("OnClick", function(self)
        if self.key then command(".camp place " .. self.key) end
    end)
    b:SetScript("OnEnter", function(self)
        if not self.key then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.label or self.key, 1, 0.82, 0)
        GameTooltip:AddLine(self.propKind == "staff" and T("Someone to work at your camp.") or T("Put it up where you stand."), 1, 1, 1, true)
        GameTooltip:AddLine(".camp place " .. self.key, 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cells[i] = b
end
local pageNo = 1
local prevBtn = Main.Button(page, "<", 28, function() pageNo = pageNo - 1; C.Refresh() end)
local nextBtn = Main.Button(page, ">", 28, function() pageNo = pageNo + 1; C.Refresh() end)
local pageText = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")

-- the camps to visit, in place of the catalogue
local visiting = false
local VISIT_ROWS = 7
local visitRows = {}
for i = 1, VISIT_ROWS do
    local r = CreateFrame("Frame", nil, page)
    r:SetWidth(GRID_COLS * (CELL_W + 4))
    r:SetHeight(CELL_H)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", r, "LEFT", 2, 0)
    r.text:SetWidth(GRID_COLS * (CELL_W + 4) - 70)
    r.text:SetJustifyH("LEFT")
    r.btn = Main.Button(r, T("Visit"), 60, function()
        if r.name then command(".camp visit " .. r.name) end
    end)
    r.btn:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    visitRows[i] = r
end
local visitNote = Main.Text(page, "GameFontDisableSmall", GRID_COLS * (CELL_W + 4))

-- right: the nearest thing, and other camps
local RX = PAD + GRID_COLS * (CELL_W + 4) + 14
local RW = Main.PAGE_W - RX - PAD
local nearHead = Main.Heading(page, T("The nearest thing"), RW)
local nearBtn = {
    Main.Button(page, T("Turn left"), RW, function() command(".camp rotate left") end),
    Main.Button(page, T("Turn right"), RW, function() command(".camp rotate right") end),
    Main.Button(page, T("Face me"), RW, function() command(".camp rotate face") end),
    Main.Button(page, T("Take it down"), RW, function() command(".camp remove") end),
}
local campsHead = Main.Heading(page, T("Other camps"), RW)
local visitBtn = Main.Button(page, T("Visit a camp"), RW, function()
    visiting = not visiting
    if visiting then C.AskCamps() end
    C.Refresh()
end)

local flow = Main.Flow(page)
local function hideAll()
    for _, b in ipairs(actionBtn) do b:Hide() end
    for _, b in ipairs(cells) do b:Hide() end
    for _, r in ipairs(visitRows) do r:Hide() end
    for _, b in ipairs(nearBtn) do b:Hide() end
    for _, o in ipairs({ gridHead, gridHead.line, nearHead, nearHead.line, campsHead, campsHead.line,
                         visitBtn, prevBtn, nextBtn, pageText, visitNote, sSub }) do o:Hide() end
end

local function enable(b, on) if on then b:Enable() else b:Disable() end end

local function draw()
    flow.Reset(-14)
    local s = C.status
    if not s then
        hideAll()
        sTitle:SetText(T("Warband Camp"))
        flow.Put(sTitle, 8)
        note:SetText(C.off and T("Warband Camp is switched off on this realm.")
            or Main.Waiting(C.askedAt, C.at) or "")
        flow.Put(note, 0)
        return
    end
    note:Hide()
    local has = s.state == "camp"
    local cd = C.CooldownLeft()
    if has then
        sTitle:SetText(T("Your camp") .. c(GREY, "  -  ") .. c(WHITE, s.zone ~= "" and s.zone or "?"))
        -- props counts the staff too, maxProps limits the props only (0 = no limit)
        local sub = CF(GREY, s.props == 1 and "%s thing put up" or "%s things put up", c(GOLD, s.props)) .. c(GREY, "   -   ")
            .. (s.maxProps > 0 and c(GREY, TF("up to %s props", s.maxProps) .. "   -   ") or "")
            .. (s.inCamp and c(GREEN, T("you are in your camp")) or c(GREY, T("you are away from it")))
        sSub:SetText(sub)
    else
        sTitle:SetText(T("No camp yet"))
        sSub:SetText(cd > 0 and CF(GREY, "You can claim a new camp in %s", c(WHITE, WLUI.Clock(cd)))
            or c(GREY, T("A camp belongs to your account: every character you own shares it. "
                .. "Stand somewhere you like and claim it.")))
    end
    flow.Put(sTitle, 3)
    flow.Put(sSub, 10)

    -- the action row
    local y = flow.y
    for i, b in ipairs(actionBtn) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", page, "TOPLEFT", PAD + (i - 1) * (BTN_W + 6), y)
        b:Show()
    end
    enable(actionBtn.claim, not has and cd == 0)
    enable(actionBtn.go, has and not s.inCamp)
    enable(actionBtn.back, has)
    enable(actionBtn.alts, has and s.inCamp)
    enable(actionBtn.leave, has)
    flow.y = y - 34

    local top = flow.y
    -- right column
    nearHead:ClearAllPoints()
    nearHead:SetPoint("TOPLEFT", page, "TOPLEFT", RX, top)
    nearHead:Show(); nearHead.line:Show()
    local ry = top - 20
    for _, b in ipairs(nearBtn) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", page, "TOPLEFT", RX, ry)
        b:Show()
        enable(b, has and s.inCamp)
        ry = ry - 25
    end
    ry = ry - 10
    campsHead:ClearAllPoints()
    campsHead:SetPoint("TOPLEFT", page, "TOPLEFT", RX, ry)
    campsHead:Show(); campsHead.line:Show()
    visitBtn:ClearAllPoints()
    visitBtn:SetPoint("TOPLEFT", page, "TOPLEFT", RX, ry - 20)
    visitBtn:SetText(visiting and T("Back to the list") or T("Visit a camp"))
    visitBtn:Show()

    -- left: the catalogue or the camps
    gridHead:SetText(visiting and T("Camps to visit") or T("Put up where you stand"))
    gridHead:ClearAllPoints()
    gridHead:SetPoint("TOPLEFT", page, "TOPLEFT", GRID_X, top)
    gridHead:Show(); gridHead.line:Show()
    local gy = top - 20
    if visiting then
        for _, b in ipairs(cells) do b:Hide() end
        prevBtn:Hide(); nextBtn:Hide(); pageText:Hide()
        local list = C.camps
        for i, r in ipairs(visitRows) do
            local o = list and list[i]
            if o then
                r.name = o.name
                local far = o.yards < 0 and T("far away") or TF("%s yd", WLUI.Num(o.yards))
                r.text:SetText(c(WHITE, o.name) .. c(GREY, "  -  " .. (o.zone ~= "" and (o.zone .. ", ") or "") .. far))
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", page, "TOPLEFT", GRID_X, gy - (i - 1) * CELL_H)
                r:Show()
                r.btn:Show()
            else
                r.name = nil
                r:Hide()
            end
        end
        local n = list and #list or 0
        visitNote:SetText(not list and T("Asking the realm...")
            or (n == 0 and T("No other camps yet."))
            or (n > VISIT_ROWS and TF("The %s nearest of %s.", VISIT_ROWS, n) or T("Nearest first.")))
        visitNote:ClearAllPoints()
        visitNote:SetPoint("TOPLEFT", page, "TOPLEFT", GRID_X, gy - VISIT_ROWS * CELL_H - 4)
        visitNote:Show()
        return
    end
    for _, r in ipairs(visitRows) do r:Hide() end
    visitNote:Hide()
    local cat = C.catalogue
    if not cat then
        for _, b in ipairs(cells) do b:Hide() end
        prevBtn:Hide(); nextBtn:Hide()
        pageText:SetText(c(GREY, T("Asking the realm what you can put up...")))
        pageText:ClearAllPoints()
        pageText:SetPoint("TOPLEFT", page, "TOPLEFT", GRID_X, gy)
        pageText:Show()
        return
    end
    local pages = math.max(1, math.ceil(#cat / PER_PAGE))
    pageNo = math.max(1, math.min(pageNo, pages))
    local placeOk = has and s.inCamp
    for i, b in ipairs(cells) do
        local e = cat[(pageNo - 1) * PER_PAGE + i]
        if e then
            b.key, b.label, b.propKind = e.key, TS(e.label), e.kind
            b:SetText(e.kind == "staff" and (b.label .. "*") or b.label)
            local col, row = (i - 1) % GRID_COLS, math.floor((i - 1) / GRID_COLS)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", page, "TOPLEFT", GRID_X + col * (CELL_W + 4), gy - row * CELL_H)
            b:Show()
            enable(b, placeOk)
        else
            b.key = nil
            b:Hide()
        end
    end
    local py = gy - GRID_ROWS * CELL_H - 4
    prevBtn:ClearAllPoints()
    prevBtn:SetPoint("TOPLEFT", page, "TOPLEFT", GRID_X, py)
    nextBtn:ClearAllPoints()
    nextBtn:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
    pageText:ClearAllPoints()
    pageText:SetPoint("LEFT", nextBtn, "RIGHT", 8, 0)
    pageText:SetText(c(GREY, pageNo .. " / " .. pages .. "   -   "
        .. (placeOk and T("* = camp staff") or T("stand in your camp to put things up"))))
    prevBtn:Show(); nextBtn:Show(); pageText:Show()
    enable(prevBtn, pageNo > 1)
    enable(nextBtn, pageNo < pages)
end
C.Refresh = function() if page:IsVisible() then draw() end end

page:SetScript("OnShow", function()
    C.Ask()
    if not C.catalogue then C.AskCatalogue() end
    if visiting then C.AskCamps() end
    draw()
    WLUI:After(4.2, C.Refresh)
end)
do
    local acc = 0
    page:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 1 then return end
        acc = 0
        if C.status and C.status.cdEnd then draw() end   -- the claim clock
    end)
end
C.OnChange(C.Refresh)

-- ── Test fakes ──────────────────────────────────────────────────────────────
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end
C.Inject = inject

SLASH_WLCAMP1 = "/wlcamp"
SlashCmdList["WLCAMP"] = function(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(%S*)")
    cmd, arg = (cmd or ""):lower(), (arg or ""):lower()
    if cmd ~= "test" then
        WLUI:Print("/wlcamp test [none|away|off]   (fake answers for the Warband Camp section)")
        return
    end
    if arg == "off" then
        inject("X")
    elseif arg == "none" then
        inject("S", "none", "", 0, 0, 0, 0, 200, 4000, 0)
    else
        inject("S", "camp", "Elwynn Forest", 31, 0.412, 0.655, 18, 200, 0, arg == "away" and 0 or 1)
    end
    local keys = { "banker", "merchant", "barkeep", "steward", "tent", "campfire", "bonfire", "brazier", "lantern",
        "table", "chair", "bench", "rug", "bookshelf", "crate", "barrel", "keg", "cauldron", "cookpot", "wagon", "anvil",
        "forge", "banner", "torch", "chest", "gong", "statue", "cottage", "stable" }
    for i, k in ipairs(keys) do
        inject("K", k, k:sub(1, 1):upper() .. k:sub(2), i <= 4 and "staff" or "prop")
    end
    inject("KD", #keys)
    inject("O", "Arthas", "Elwynn Forest", 120)
    inject("O", "Jaina", "Westfall", 2400)
    inject("O", "Thrall", "Durotar", -1)
    inject("OD", 3)
    Main.Open("camp")
end

end)
