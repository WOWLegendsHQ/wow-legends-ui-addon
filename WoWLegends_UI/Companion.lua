-- WoWLegends_UI/Companion.lua
-- The Companion section: choose your one permanent companion, call
-- it, send it home, and read the memories you share.
-- Addon messages (prefix WLCOMP):
--   C->S  Q
--   S->C  S state name race class level out  |  M text unixTs ... MD count
--         E text (a create failed)            |  X (companions off)
-- Actions are the existing .companion commands (WLUI:Command).
--
-- Test without the server:  /wlcomp test [none|off|fail]

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, CF, TS = WLUI.T, WLUI.TF, WLUI.CF, WLUI.TS
local Main = WLUI.Main
local c, GOLD, GREY, WHITE, RED, GREEN = Main.C, Main.GOLD, Main.GREY, Main.WHITE, Main.RED, Main.GREEN
local PAD, TW = Main.PAD, Main.TW

local P = {}
WLUI.Companion = P

local PREFIX = "WLCOMP"
local askQ = WLUI:Pacer(PREFIX, 2.1)

P.data, P.memories, P.off, P.err = nil, nil, false, nil
P.askedAt, P.at = nil, nil
local notify
P.OnChange, notify = WLUI:Listeners("companion")

function P.Ask() if not P.askedAt then P.askedAt = GetTime() end; askQ("Q") end

local function command(text)
    WLUI:Command(text)
    WLUI:After(1.5, P.Ask)
end

-- the words .companion create reads (ParseRace / ParseClass), by game id
local RACE_WORD = { [1] = "human", [2] = "orc", [3] = "dwarf", [4] = "nightelf", [5] = "undead",
    [6] = "tauren", [7] = "gnome", [8] = "troll", [10] = "bloodelf", [11] = "draenei" }
local CLASS_WORD = { [1] = "warrior", [2] = "paladin", [3] = "hunter", [4] = "rogue", [5] = "priest",
    [6] = "deathknight", [7] = "shaman", [8] = "mage", [9] = "warlock", [11] = "druid" }
local FACTION_RACES = { Alliance = { 1, 3, 4, 7, 11 }, Horde = { 2, 5, 6, 8, 10 } }
local RACE_CLASSES = {     -- the 3.3.5a race / class pairs
    [1] = { 1, 2, 4, 5, 6, 8, 9 }, [2] = { 1, 3, 4, 6, 7, 9 }, [3] = { 1, 2, 3, 4, 5, 6 },
    [4] = { 1, 3, 4, 5, 6, 11 }, [5] = { 1, 4, 5, 6, 8, 9 }, [6] = { 1, 3, 6, 7, 11 },
    [7] = { 1, 4, 6, 8, 9 }, [8] = { 1, 3, 4, 5, 6, 7, 8 }, [10] = { 2, 3, 4, 5, 6, 8, 9 },
    [11] = { 1, 2, 3, 5, 6, 7, 8 },
}
P.RACE_CLASSES = RACE_CLASSES

-- The create line, or nil and why not. name: 2-12 letters, as the game allows.
function P.CreateLine(race, class, name)
    if not RACE_WORD[race] then return nil, T("Choose a race.") end
    local ok = false
    for _, k in ipairs(RACE_CLASSES[race] or {}) do if k == class then ok = true end end
    if not ok then return nil, T("Choose a class.") end
    name = (name or ""):gsub("%s", "")
    if #name < 2 or #name > 12 or name:find("[%d%p]") then return nil, T("Type a name of 2 to 12 letters.") end
    return ".companion create " .. RACE_WORD[race] .. " " .. CLASS_WORD[class] .. " " .. name
end

-- ── Messages ────────────────────────────────────────────────────────────────
local pendingM = nil
WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") then return end
    local t = f[1]
    if t == "S" then
        if f[2] == "has" then
            P.data = { state = "has", name = f[3] or "?", race = tonumber(f[4]) or 0, class = tonumber(f[5]) or 0,
                       level = tonumber(f[6]) or 0, out = f[7] == "1" }
            P.err = nil
        else
            P.data = { state = "none" }
            P.memories = nil
        end
        P.off, P.at = false, GetTime()
        pendingM = {}
        notify("status")
    elseif t == "M" then
        pendingM = pendingM or {}
        pendingM[#pendingM + 1] = { text = f[2] or "", ts = tonumber(f[3]) or 0 }
    elseif t == "MD" then
        P.memories = pendingM or {}
        pendingM = nil
        notify("memories")
    elseif t == "E" then
        P.err = f[2] ~= "" and f[2] or T("That didn't work.")
        notify("error")
    elseif t == "X" then
        P.off, P.data, P.at = true, nil, GetTime()
        notify("off")
    end
end)

-- ════════════════════════════════════════════════════════════════════════════
-- The section
-- ════════════════════════════════════════════════════════════════════════════
local page = Main.Page("companion", { label = T("Companion"), icon = "Ability_Hunter_BeastCall", order = 7, dark = true })
local flow = Main.Flow(page)

local title = Main.Text(page, "GameFontNormalLarge")
local intro = Main.Text(page)
local note = Main.Text(page, "GameFontDisable")

-- choosing: race icons, class icons, a name, Create
local chooseHead = Main.Heading(page, T("Choose your companion"))
local raceLabel = Main.Text(page, "GameFontNormalSmall", 60)
raceLabel:SetText(T("Race"))
local classLabel = Main.Text(page, "GameFontNormalSmall", 60)
classLabel:SetText(T("Class"))
local nameLabel = Main.Text(page, "GameFontNormalSmall", 60)
nameLabel:SetText(T("Name"))
local pick = { race = nil, class = nil }

local function iconButton(size)
    local b = CreateFrame("Button", nil, page)
    b:SetWidth(size)
    b:SetHeight(size)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(b)
    b.sel = b:CreateTexture(nil, "OVERLAY")
    b.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    b.sel:SetBlendMode("ADD")
    b.sel:SetAllPoints(b)
    b.sel:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    hl:SetBlendMode("ADD")
    hl:SetAllPoints(b)
    b:SetScript("OnEnter", function(self)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.tip, 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end
local raceBtns, classBtns = {}, {}
for i = 1, 5 do
    local b = iconButton(30)
    b:SetScript("OnClick", function(self)
        PlaySound("igMainMenuOptionCheckBoxOn")
        pick.race = self.id
        local ok = false
        for _, k in ipairs(RACE_CLASSES[self.id] or {}) do if k == pick.class then ok = true end end
        if not ok then pick.class = nil end
        P.Refresh()
    end)
    raceBtns[i] = b
end
for i = 1, 7 do
    local b = iconButton(30)
    b:SetScript("OnClick", function(self)
        PlaySound("igMainMenuOptionCheckBoxOn")
        pick.class = self.id
        P.Refresh()
    end)
    classBtns[i] = b
end
local updateCreate           -- set below; typing only updates the Create line (a full redraw would
                             -- hide the box and drop its focus after one letter)
local nameBox = CreateFrame("EditBox", "WLUI_CompanionName", page, "InputBoxTemplate")
nameBox:SetWidth(150)
nameBox:SetHeight(20)
nameBox:SetAutoFocus(false)
nameBox:SetMaxLetters(12)
nameBox:SetScript("OnTextChanged", function(self) if self:IsVisible() and updateCreate then updateCreate() end end)
nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
local createBtn = Main.Button(page, T("Create"), 110, function()
    local line = P.CreateLine(pick.race, pick.class, nameBox:GetText())
    if line then
        P.err = nil
        command(line)
    end
end)
local whyNot = Main.Text(page, "GameFontHighlightSmall", TW - 130)

-- having one: the card, the buttons, the memories
local cardIcon = page:CreateTexture(nil, "ARTWORK")
cardIcon:SetWidth(40)
cardIcon:SetHeight(40)
local cardName = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
cardName:SetPoint("TOPLEFT", cardIcon, "TOPRIGHT", 10, -2)
local cardSub = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
cardSub:SetPoint("TOPLEFT", cardName, "BOTTOMLEFT", 0, -4)
local summonBtn = Main.Button(page, T("Summon"), 100, function() command(".companion summon") end)
local dismissBtn = Main.Button(page, T("Dismiss"), 100, function() command(".companion dismiss") end)
local forgetBtn = Main.Button(page, T("Forget..."), 100, function()
    local d = P.data
    Main.Confirm("COMPANION_FORGET", TF("Forget %s?", d and d.name or T("your companion")) .. "\n\n"
        .. T("The bond is gone: it forgets you and every memory you share. You can choose a new companion afterwards."),
        function() command(".companion forget") end)
end)
local memHead = Main.Heading(page, T("Shared memories"))
local MEM_ROWS = 8
local memLines = {}
for i = 1, MEM_ROWS do memLines[i] = Main.Text(page) end

local function hideAll()
    if not nameBox:HasFocus() then nameBox:Hide() end      -- hiding a focused box drops the focus
    for _, o in ipairs({ intro, note, chooseHead, chooseHead.line, raceLabel, classLabel, nameLabel,
                         createBtn, whyNot, cardIcon, cardName, cardSub, summonBtn, dismissBtn, forgetBtn,
                         memHead, memHead.line }) do o:Hide() end
    for _, b in ipairs(raceBtns) do b:Hide() end
    for _, b in ipairs(classBtns) do b:Hide() end
    for _, fs in ipairs(memLines) do fs:Hide() end
end

local function iconRow(btns, ids, y, selected, getIcon, getName)
    for i, b in ipairs(btns) do
        local id = ids[i]
        if id then
            b.id = id
            local tex, tc = getIcon(id)
            b.icon:SetTexture(tex)
            if tc then b.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) end
            b.tip = getName(id)
            if id == selected then b.sel:Show(); b.icon:SetAlpha(1) else b.sel:Hide(); b.icon:SetAlpha(selected and 0.55 or 1) end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", page, "TOPLEFT", PAD + 64 + (i - 1) * 36, y)
            b:Show()
        else
            b.id = nil
            b:Hide()
        end
    end
end

local function drawChoose()
    title:SetText(T("Your companion"))
    flow.Put(title, 4)
    intro:SetText(c(GREY, T("One permanent companion: a real bot of your faction that fights at your side, "
        .. "talks with you and remembers what you live through together. It is yours until you forget it.")))
    flow.Put(intro, 12)
    flow.Put(chooseHead, 10)

    local faction = UnitFactionGroup("player")
    local races = FACTION_RACES[faction] or FACTION_RACES.Alliance
    local valid = false
    for _, r in ipairs(races) do if r == pick.race then valid = true end end
    if not valid then pick.race, pick.class = nil, nil end

    local y = flow.y
    raceLabel:ClearAllPoints(); raceLabel:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y - 9); raceLabel:Show()
    iconRow(raceBtns, races, y, pick.race, WLUI.RaceIcon, WLUI.RaceName)
    y = y - 38
    classLabel:ClearAllPoints(); classLabel:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y - 9); classLabel:Show()
    iconRow(classBtns, pick.race and RACE_CLASSES[pick.race] or {}, y, pick.class, WLUI.ClassIcon, WLUI.ClassName)
    if not pick.race then
        whyNot:SetText("")
    end
    y = y - 38
    nameLabel:ClearAllPoints(); nameLabel:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y - 4); nameLabel:Show()
    nameBox:ClearAllPoints(); nameBox:SetPoint("TOPLEFT", page, "TOPLEFT", PAD + 70, y); nameBox:Show()
    y = y - 32
    createBtn:ClearAllPoints(); createBtn:SetPoint("TOPLEFT", page, "TOPLEFT", PAD + 64, y); createBtn:Show()
    whyNot:ClearAllPoints(); whyNot:SetPoint("LEFT", createBtn, "RIGHT", 12, 0)
    updateCreate()
end

updateCreate = function()
    local line, why = P.CreateLine(pick.race, pick.class, nameBox:GetText())
    if line then createBtn:Enable() else createBtn:Disable() end
    if P.err then
        whyNot:SetText(c(RED, TS(P.err)))
    elseif line then
        local who = WLUI.RaceName(pick.race) .. " " .. WLUI.ClassName(pick.class)
        local name = nameBox:GetText():gsub("%s", "")
        whyNot:SetText(CF(GREY, who:match("^[AEIOU]") and "An %s named %s" or "A %s named %s", who, c(WHITE, name)))
    else
        whyNot:SetText(c(GREY, why or ""))
    end
    whyNot:Show()
end

local function drawHas(d)
    local tex, tc = WLUI.ClassIcon(d.class)
    cardIcon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
    if tc then cardIcon:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) end
    cardIcon:ClearAllPoints()
    cardIcon:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -14)
    cardIcon:Show()
    cardName:SetText("|cff" .. WLUI.ClassHex(d.class) .. d.name .. "|r")
    cardName:Show()
    cardSub:SetText(c(GREY, TF("Level %s", d.level) .. " " .. WLUI.RaceName(d.race) .. " " .. WLUI.ClassName(d.class)
        .. "   -   ") .. (d.out and c(GREEN, T("with you now")) or c(GREY, T("not summoned"))))
    cardSub:Show()
    flow.Reset(-64)
    local y = flow.y
    summonBtn:ClearAllPoints(); summonBtn:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, y); summonBtn:Show()
    dismissBtn:ClearAllPoints(); dismissBtn:SetPoint("LEFT", summonBtn, "RIGHT", 6, 0); dismissBtn:Show()
    forgetBtn:ClearAllPoints(); forgetBtn:SetPoint("LEFT", dismissBtn, "RIGHT", 6, 0); forgetBtn:Show()
    if d.out then summonBtn:Disable(); dismissBtn:Enable() else summonBtn:Enable(); dismissBtn:Disable() end
    flow.y = y - 36
    flow.Put(memHead, 8)
    local mem = P.memories
    local lines = {}
    if not mem then
        lines[1] = c(GREY, T("Asking the realm..."))
    elseif #mem == 0 then
        lines[1] = c(GREY, T("No shared memories yet. Level up, fell a boss or fall in battle while it is "
            .. "in your group, and it will remember."))
    else
        for i = #mem, math.max(1, #mem - MEM_ROWS + 1), -1 do      -- newest first
            local m = mem[i]
            local when = WLUI.Day(m.ts) or ""
            lines[#lines + 1] = c(GOLD, when) .. (when ~= "" and "   " or "") .. m.text
        end
    end
    for i, fs in ipairs(memLines) do
        fs:SetText(lines[i] or "")
        if lines[i] then flow.Put(fs, 4) else fs:Hide() end
    end
end

local function draw()
    hideAll()
    flow.Reset(-14)
    local d = P.data
    if not d then
        title:SetText(T("Your companion"))
        flow.Put(title, 8)
        note:SetText(P.off and T("Companions are switched off on this realm.") or Main.Waiting(P.askedAt, P.at) or "")
        flow.Put(note, 0)
    elseif d.state == "has" then
        title:Hide()
        drawHas(d)
    else
        title:Show()
        drawChoose()
        return
    end
    nameBox:ClearFocus()      -- not choosing: the box goes even when it had the focus
    nameBox:Hide()
end
P.Refresh = function() if page:IsVisible() then draw() end end

page:SetScript("OnShow", function()
    P.Ask()
    draw()
    WLUI:After(4.2, P.Refresh)
end)
P.OnChange(P.Refresh)

-- ── Test fakes ──────────────────────────────────────────────────────────────
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end
P.Inject = inject

SLASH_WLCOMP1 = "/wlcomp"
SlashCmdList["WLCOMP"] = function(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(%S*)")
    cmd, arg = (cmd or ""):lower(), (arg or ""):lower()
    if cmd ~= "test" then
        WLUI:Print("/wlcomp test [none|off|fail]   (fake answers for the Companion section)")
        return
    end
    if arg == "off" then
        inject("X")
    elseif arg == "none" or arg == "fail" then
        inject("S", "none")
        inject("MD", 0)
        if arg == "fail" then inject("E", "That name is taken.") end
    else
        inject("S", "has", "Brakka", 2, 3, 34, 1)
        inject("M", "We reached level 30 together.", time() - 86400 * 3)
        inject("M", "We brought down Herod in the Scarlet Monastery.", time() - 86400)
        inject("M", "You fell in Stranglethorn, and I carried on alone.", time() - 3600)
        inject("MD", 3)
    end
    Main.Open("companion")
end

end)
