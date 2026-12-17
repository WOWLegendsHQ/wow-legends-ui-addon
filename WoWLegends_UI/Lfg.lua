-- WoWLegends_UI/Lfg.lua
-- The Find a Group section: bots fill the missing tanks, healers
-- and damage dealers of your group - the window form of `$lfg`.
-- Addon messages (prefix WLLFG):
--   C->S  Q                    F size name   (name empty = come to me)
--   S->C  S on cooldownSecs levelRange [botMin botMax]   |  G name minLevel maxLevel size ... GD count
--         R state tanks healers dps text      state ok|wait|fail
-- A realm without WLLFG: the section explains `$lfg` and puts the text into
-- the chat box for him to send (never sends a chat line by itself).
--
-- Test without the server:  /wllfg test [off|ok|fail]

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, CF, TS = WLUI.T, WLUI.TF, WLUI.CF, WLUI.TS
local Main = WLUI.Main
local c, GOLD, GREY, WHITE, RED, GREEN = Main.C, Main.GOLD, Main.GREY, Main.WHITE, Main.RED, Main.GREEN
local PAD, TW = Main.PAD, Main.TW

local G = {}
WLUI.Lfg = G

local PREFIX = "WLLFG"
local askQ = WLUI:Pacer(PREFIX, 5.1)
local SIZES = { 5, 10, 20, 25, 40 }

G.status, G.list, G.result = nil, nil, nil
G.askedAt, G.at = nil, nil
G.size, G.where = 5, nil          -- the chosen size and dungeon (nil = come to me)
local notify
G.OnChange, notify = WLUI:Listeners("lfg")

function G.Ask() if not G.askedAt then G.askedAt = GetTime() end; askQ("Q") end

function G.CooldownLeft()
    local s = G.status
    if not s or not s.cdEnd then return 0 end
    return math.max(0, s.cdEnd - GetTime())
end

-- the dungeons of the chosen size: 5 = five-player dungeons, else raids
function G.Choices(size)
    local out = {}
    for _, d in ipairs(G.list or {}) do
        if (size == 5) == (d.size == 5) then out[#out + 1] = d end
    end
    return out
end

function G.Find()
    if G.status then
        WLUI:Send(PREFIX, "F\t" .. G.size .. "\t" .. (G.where or ""))
        G.result = { state = "asking" }
        notify("result")
        WLUI:After(1.5, function() askQ("Q") end)
    elseif ChatFrame_OpenChat then
        ChatFrame_OpenChat("$lfg " .. G.size .. (G.where and (" " .. G.where) or " "))
    end
end

-- ── Messages ────────────────────────────────────────────────────────────────
local pendingG = nil
WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") then return end
    local t = f[1]
    if t == "S" then
        local cd = tonumber(f[3]) or 0
        G.status = { on = f[2] == "1", cdEnd = cd > 0 and (GetTime() + cd) or nil, range = tonumber(f[4]) or 0,
                     botMin = tonumber(f[5]), botMax = tonumber(f[6]) }
        G.at = GetTime()
        pendingG = {}
        notify("status")
    elseif t == "G" then
        pendingG = pendingG or {}
        pendingG[#pendingG + 1] = { name = f[2] or "?", min = tonumber(f[3]) or 0, max = tonumber(f[4]) or 0,
                                    size = tonumber(f[5]) or 5 }
    elseif t == "GD" then
        G.list = pendingG or {}
        pendingG = nil
        notify("list")
    elseif t == "R" then
        G.result = { state = f[2] or "fail", tanks = tonumber(f[3]) or 0, healers = tonumber(f[4]) or 0,
                     dps = tonumber(f[5]) or 0, text = f[6] or "" }
        notify("result")
    end
end)

function G.ResultLine()
    local r = G.result
    if not r then return nil end
    if r.state == "asking" then return c(GREY, T("Asking the realm...")) end
    if r.state == "ok" then
        local parts = {}
        if r.tanks > 0 then parts[#parts + 1] = TF(r.tanks == 1 and "%s tank" or "%s tanks", r.tanks) end
        if r.healers > 0 then parts[#parts + 1] = TF(r.healers == 1 and "%s healer" or "%s healers", r.healers) end
        if r.dps > 0 then parts[#parts + 1] = TF(r.dps == 1 and "%s damage dealer" or "%s damage dealers", r.dps) end
        if #parts == 0 then return c(GREEN, r.text ~= "" and TS(r.text) or T("Your group is already full.")) end
        local s = table.concat(parts, ", "):gsub(", ([^,]*)$", " " .. T("and") .. " %1")
        return c(GREEN, TF("Added %s.", s)) .. (r.text ~= "" and c(GREY, " " .. TS(r.text)) or "")
    end
    return c(r.state == "wait" and GOLD or RED, r.text ~= "" and TS(r.text) or T("That didn't work."))
end

-- ════════════════════════════════════════════════════════════════════════════
-- The section
-- ════════════════════════════════════════════════════════════════════════════
local page = Main.Page("group", { label = T("Find a Group"), icon = "INV_Misc_GroupNeedMore", order = 9, dark = true })
local flow = Main.Flow(page)

local title = Main.Text(page, "GameFontNormalLarge")
title:SetText(T("Find a group"))
local intro = Main.Text(page)
intro:SetText(c(GREY, T("Free bots of your faction near your level fill the tanks, healers and damage dealers "
    .. "your group is missing, get geared and come to you - or wait for you at the dungeon's entrance.")))
local note = Main.Text(page, "GameFontDisable")

local sizeLabel = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
sizeLabel:SetText(T("Group size"))
local sizeBtns = {}
for i, n in ipairs(SIZES) do
    local b = Main.Button(page, tostring(n), 44, function()
        G.size = n
        G.where = nil
        G.listPage = 1
        G.Refresh()
    end)
    b.n = n
    sizeBtns[i] = b
end

local whereHead = Main.Heading(page, T("Where"))
local ROWS, COLS = 6, 2
local CELL_W = math.floor((TW - 6) / COLS)
local rows = {}
for i = 1, ROWS * COLS do
    local r = CreateFrame("Button", nil, page)
    r:SetWidth(CELL_W)
    r:SetHeight(18)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(1, 1, 1, 0.08)
    hl:SetAllPoints(r)
    r.sel = r:CreateTexture(nil, "BACKGROUND")
    r.sel:SetTexture(1, 0.82, 0, 0.18)
    r.sel:SetAllPoints(r)
    r.sel:Hide()
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", r, "LEFT", 4, 0)
    r.text:SetWidth(CELL_W - 8)
    r.text:SetJustifyH("LEFT")
    r:SetScript("OnClick", function(self)
        PlaySound("igMainMenuOptionCheckBoxOn")
        G.where = self.name
        G.Refresh()
    end)
    rows[i] = r
end
G.listPage = 1
local prevBtn = Main.Button(page, "<", 28, function() G.listPage = G.listPage - 1; G.Refresh() end)
local nextBtn = Main.Button(page, ">", 28, function() G.listPage = G.listPage + 1; G.Refresh() end)
local pageText = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")

local findBtn = Main.Button(page, T("Find a group"), 140, function() G.Find() end)
local findNote = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
findNote:SetPoint("LEFT", findBtn, "RIGHT", 10, 0)
local result = Main.Text(page)

local function hideAll()
    for _, o in ipairs({ note, sizeLabel, whereHead, whereHead.line, prevBtn, nextBtn, pageText, findBtn,
                         findNote, result }) do o:Hide() end
    for _, b in ipairs(sizeBtns) do b:Hide() end
    for _, r in ipairs(rows) do r:Hide() end
end

local function draw()
    hideAll()
    flow.Reset(-14)
    flow.Put(title, 4)
    flow.Put(intro, 12)
    local s = G.status
    local waiting = Main.Waiting(G.askedAt, G.at)
    if s and not s.on then
        note:SetText(T("Find a Group is switched off on this realm."))
        flow.Put(note, 0)
        return
    end
    if not s and waiting == T("Asking the realm...") then
        note:SetText(waiting)
        flow.Put(note, 0)
        return
    end

    -- the size row
    local y = flow.y
    sizeLabel:ClearAllPoints()
    sizeLabel:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y - 5)
    sizeLabel:Show()
    for i, b in ipairs(sizeBtns) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", page, "TOPLEFT", PAD + math.max(80, sizeLabel:GetStringWidth() + 12) + (i - 1) * 48, y)
        b:Show()
        if b.n == G.size then b:LockHighlight() else b:UnlockHighlight() end
    end
    flow.y = y - 32

    if not s then
        -- an older realm: say how to type it
        note:SetText(TF("This realm has no Find a Group window yet. Type %s in any chat instead - the button puts it in your chat box.",
            c(WHITE, "$lfg " .. G.size .. " [" .. T("dungeon") .. "]")))
        flow.Put(note, 10)
        findBtn:SetWidth(170)
        findBtn:SetText(T("Put it in my chat box"))
        flow.Put(findBtn, 0)
        findBtn:Enable()
        return
    end
    findBtn:SetWidth(140)
    findBtn:SetText(T("Find a group"))

    flow.Put(whereHead, 6)
    local choices = { { name = nil, label = T("Come to me") } }
    local lvl = UnitLevel("player") or 0
    for _, d in ipairs(G.Choices(G.size)) do
        local near = lvl >= d.min - 2 and lvl <= d.max + 2
        local range = d.min == d.max and tostring(d.min) or (d.min .. "-" .. d.max)
        choices[#choices + 1] = { name = d.name, label = c(near and WHITE or GREY, TS(d.name)) .. c(GREY, "  " .. range) }
    end
    local per = ROWS * COLS
    local pages = math.max(1, math.ceil(#choices / per))
    G.listPage = math.max(1, math.min(G.listPage or 1, pages))
    local top = flow.y
    for i, r in ipairs(rows) do
        local ch = choices[(G.listPage - 1) * per + i]
        if ch then
            r.name = ch.name
            r.text:SetText(ch.label)
            if ch.name == G.where then r.sel:Show() else r.sel:Hide() end
            local col, row = math.floor((i - 1) / ROWS), (i - 1) % ROWS
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", page, "TOPLEFT", PAD + col * (CELL_W + 6), top - row * 19)
            r:Show()
        end
    end
    flow.y = top - ROWS * 19 - 4
    if pages > 1 then
        prevBtn:ClearAllPoints()
        prevBtn:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, flow.y)
        nextBtn:ClearAllPoints()
        nextBtn:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
        pageText:ClearAllPoints()
        pageText:SetPoint("LEFT", nextBtn, "RIGHT", 8, 0)
        pageText:SetText(c(GREY, G.listPage .. " / " .. pages .. "   -   " .. T("white = near your level")))
        prevBtn:Show(); nextBtn:Show(); pageText:Show()
        if G.listPage > 1 then prevBtn:Enable() else prevBtn:Disable() end
        if G.listPage < pages then nextBtn:Enable() else nextBtn:Disable() end
        flow.y = flow.y - 26
    end
    if not G.list then
        pageText:ClearAllPoints()
        pageText:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, flow.y)
        pageText:SetText(c(GREY, T("Asking the realm for its dungeons...")))
        pageText:Show()
        flow.y = flow.y - 18
    end

    flow.y = flow.y - 4
    flow.Put(findBtn, 8)
    local cd = G.CooldownLeft()
    if cd > 0 then
        findBtn:Disable()
        findNote:SetText(CF(GREY, "You can ask again in %s", c(WHITE, WLUI.Clock(cd))))
    else
        findBtn:Enable()
        local band = ""
        local s2 = G.status
        if not G.where and s2 and s2.botMin and s2.botMax and s2.botMax > 0 then
            band = c(GREY, "  -  ") .. CF(GREY, "bots level %s", c(WHITE, s2.botMin == s2.botMax and tostring(s2.botMin) or (s2.botMin .. "-" .. s2.botMax)))
        end
        findNote:SetText(c(GREY, TF("%s players", G.size)) .. c(GREY, "  -  ") .. c(WHITE, G.where and TS(G.where) or T("come to me")) .. band)
    end
    findNote:Show()
    local line = G.ResultLine()
    if line then
        result:SetText(line)
        flow.Put(result, 0)
    end
end
G.Refresh = function() if page:IsVisible() then draw() end end

page:SetScript("OnShow", function()
    G.Ask()
    draw()
    WLUI:After(4.2, G.Refresh)
end)
do
    local acc = 0
    page:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 1 then return end
        acc = 0
        if G.status and G.status.cdEnd then draw() end
    end)
end
G.OnChange(G.Refresh)

-- ── Test fakes ──────────────────────────────────────────────────────────────
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end
G.Inject = inject

SLASH_WLLFG1 = "/wllfg"
SlashCmdList["WLLFG"] = function(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(%S*)")
    cmd, arg = (cmd or ""):lower(), (arg or ""):lower()
    if cmd ~= "test" then
        WLUI:Print("/wllfg test [off|ok|fail]   (fake answers for the Find a Group section)")
        return
    end
    if arg == "off" then
        inject("S", 0, 0, 4)
    else
        inject("S", 1, 0, 4, 76, 80)
        local fake = {
            { "Ragefire Chasm", 13, 18, 5 }, { "Wailing Caverns", 15, 25, 5 }, { "The Deadmines", 15, 21, 5 },
            { "Shadowfang Keep", 16, 26, 5 }, { "Blackfathom Deeps", 20, 30, 5 }, { "The Stockade", 22, 30, 5 },
            { "Gnomeregan", 24, 34, 5 }, { "Razorfen Kraul", 24, 34, 5 }, { "Scarlet Monastery", 26, 45, 5 },
            { "Razorfen Downs", 33, 43, 5 }, { "Uldaman", 35, 45, 5 }, { "Zul'Farrak", 42, 46, 5 },
            { "Maraudon", 46, 55, 5 }, { "Molten Core", 60, 60, 40 }, { "Onyxia's Lair", 80, 80, 25 },
        }
        for _, d in ipairs(fake) do inject("G", d[1], d[2], d[3], d[4]) end
        inject("GD", #fake)
        if arg == "ok" then inject("R", "ok", 1, 1, 2, "")
        elseif arg == "fail" then inject("R", "fail", 0, 0, 0, "No free bots near your level right now.") end
    end
    Main.Open("group")
end

end)
