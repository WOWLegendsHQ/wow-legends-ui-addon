-- WoWLegends_UI/Hardcore.lua
-- The Hardcore section: this character's hardcore status, choosing
-- hardcore at level 1, and the Mak'gora (a duel to the death).
-- Addon messages (prefix WLHC):
--   C->S  Q
--   S->C  S state realmWide optIn makgora      state normal|hardcore|fallen
--         M state otherName secs                state sent|received|sealed|none
-- Actions: `.hardcore on` (twice: the server's own confirm, sent only after
-- the window's "PERMANENT" popup) and `.makgora` with the other targeted.
--
-- Test without the server:  /wlhc test [normal|hardcore|fallen|challenge|sealed]

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF = WLUI.T, WLUI.TF
local Main = WLUI.Main
local c, GOLD, GREY, WHITE, RED, GREEN = Main.C, Main.GOLD, Main.GREY, Main.WHITE, Main.RED, Main.GREEN
local PAD, TW = Main.PAD, Main.TW

local H = {}
WLUI.Hardcore = H

local PREFIX = "WLHC"
local askQ = WLUI:Pacer(PREFIX, 2.1)

H.data, H.mak = nil, nil
H.askedAt, H.at = nil, nil
local notify
H.OnChange, notify = WLUI:Listeners("hardcore")

function H.Ask() if not H.askedAt then H.askedAt = GetTime() end; askQ("Q") end

function H.MakLeft()
    local m = H.mak
    if not m or not m.endAt then return 0 end
    return math.max(0, m.endAt - GetTime())
end

local function openPage() if Main then Main.Open("hardcore") end end

local function onM(f)
    local state, other, secs = f[2] or "none", f[3] or "", tonumber(f[4]) or 0
    local prev = H.mak
    if state == "none" then
        H.mak = nil
    else
        H.mak = { state = state, other = other, endAt = secs > 0 and (GetTime() + secs) or nil }
    end
    if state == "received" and not (prev and prev.state == "received" and prev.other == other) then
        WLUI:Toast({ top = T("Mak'gora challenge"), name = other, icon = "Interface\\Icons\\Ability_Warrior_Rampage",
                     onClick = openPage })
        PlaySound("RaidWarning")
    elseif state == "sealed" and not (prev and prev.state == "sealed") then
        local text = TF("Mak'gora sealed with %s - your next duel is to the death!", other)
        if RaidNotice_AddMessage and RaidWarningFrame then
            RaidNotice_AddMessage(RaidWarningFrame, text, ChatTypeInfo["RAID_WARNING"])
        end
        PlaySound("RaidWarning")
    end
end

WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") then return end
    local t = f[1]
    if t == "S" then
        local st = f[2]
        if st ~= "hardcore" and st ~= "fallen" then st = "normal" end
        H.data = { state = st, realmWide = f[3] == "1", optIn = f[4] == "1", makgora = f[5] == "1" }
        H.at = GetTime()
        notify("status")
    elseif t == "M" then
        onM(f)
        notify("mak")
    end
end)

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    WLUI:After(7, H.Ask)
end)

-- one line for Home's "At a glance", or nil
function H.GlanceLine()
    local d = H.data
    if not d then return nil end
    if d.state == "hardcore" then return c(RED, T("Hardcore")) .. c(GREY, ": " .. T("death is permanent for this character.")) end
    if d.state == "fallen" then return c(GREY, T("This hardcore character has fallen.")) end
    return nil
end

-- ════════════════════════════════════════════════════════════════════════════
-- The section
-- ════════════════════════════════════════════════════════════════════════════
local page = Main.Page("hardcore", { label = T("Hardcore"), icon = "Spell_Holy_Resurrection", order = 6, dark = true })
local flow = Main.Flow(page)

local title = Main.Text(page, "GameFontNormalLarge")
local status = Main.Text(page, "GameFontNormal")
local about = Main.Text(page)
local note = Main.Text(page, "GameFontDisable")
local becomeBtn = Main.Button(page, T("Become hardcore"), 150, function()
    Main.Confirm("HARDCORE_ON", TF("Make %s a hardcore character?", UnitName("player")) .. "\n\n"
        .. T("If this character dies, it is gone for good. This cannot be undone."),
        function()
            WLUI:Command(".hardcore on")
            WLUI:After(1.5, function() WLUI:Command(".hardcore on") end)
            WLUI:After(3, H.Ask)
        end)
end)
local becomeNote = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
becomeNote:SetPoint("LEFT", becomeBtn, "RIGHT", 10, 0)

local makHead = Main.Heading(page, T("Mak'gora"))
local makAbout = Main.Text(page)
local makStatus = Main.Text(page, "GameFontNormal")
local makBtn = Main.Button(page, T("Challenge my target"), 185, function()
    WLUI:Command(".makgora")
    WLUI:After(1.5, H.Ask)
end)
local makNote = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
makNote:SetPoint("LEFT", makBtn, "RIGHT", 10, 0)

local function draw()
    flow.Reset(-14)
    for _, o in ipairs({ status, about, note, becomeBtn, becomeNote, makHead, makHead.line, makAbout, makStatus,
                         makBtn, makNote }) do o:Hide() end
    title:SetText(T("Hardcore"))
    flow.Put(title, 6)
    local d = H.data
    if not d then
        note:SetText(Main.Waiting(H.askedAt, H.at) or "")
        flow.Put(note, 0)
        return
    end
    if d.state == "hardcore" then
        status:SetText(c(RED, T("This character is hardcore.")) .. c(WHITE, " " .. T("Death is permanent.")))
    elseif d.state == "fallen" then
        status:SetText(c(GREY, T("This hardcore character has fallen.")))
    else
        status:SetText(c(WHITE, d.realmWide and T("Hardcore") or T("This character is not hardcore.")))
    end
    flow.Put(status, 6)
    local text = T("A hardcore character that dies becomes a fallen hero: it stays on your account, but it can't be played again.")
    if d.realmWide then text = text .. " " .. T("On this realm every character is hardcore.") end
    about:SetText(c(GREY, text))
    flow.Put(about, 10)

    if d.state == "normal" and d.optIn and not d.realmWide then
        flow.Put(becomeBtn, 14)
        local lvl = UnitLevel("player") or 0
        if lvl == 1 then
            becomeBtn:Enable()
            becomeNote:SetText(T("Only now, at level 1."))
        else
            becomeBtn:Disable()
            becomeNote:SetText(T("Only a level 1 character can choose hardcore."))
        end
        becomeNote:Show()
    end

    if not d.makgora then return end
    flow.y = flow.y - 6
    flow.Put(makHead, 6)
    makAbout:SetText(c(GREY, T("A duel to the death between two hardcore characters. Each of you targets the other "
        .. "and agrees; the next duel within 30 seconds is to the death, and the loser falls. Normal duels never kill.")))
    flow.Put(makAbout, 8)
    local m, left = H.mak, H.MakLeft()
    local clock = left > 0 and (" (" .. WLUI.Clock(left) .. ")") or ""
    if m and m.state == "sent" then
        makStatus:SetText(c(WHITE, TF("You challenged %s.", m.other)) .. c(GREY, " " .. T("Waiting for them to accept") .. clock .. "."))
    elseif m and m.state == "received" then
        makStatus:SetText(c(GOLD, TF("%s challenges you!", m.other)) .. c(GREY, " " .. T("Target them and accept") .. clock .. "."))
    elseif m and m.state == "sealed" then
        makStatus:SetText(c(RED, TF("Sealed with %s: your next duel is to the death", m.other) .. clock .. "."))
    else
        makStatus:SetText(c(GREY, T("No Mak'gora now.")))
    end
    flow.Put(makStatus, 10)
    if d.state ~= "hardcore" then return end
    makBtn:SetText(m and m.state == "received" and T("Accept the challenge") or T("Challenge my target"))
    flow.Put(makBtn, 0)
    if UnitIsPlayer and UnitIsPlayer("target") then
        makBtn:Enable()
        makNote:SetText(TF("Target: %s", UnitName("target") or "?"))
    else
        makBtn:Disable()
        makNote:SetText(m and m.state == "received" and TF("Target %s first.", m.other) or T("Target a hardcore player first."))
    end
    makNote:Show()
end
H.Refresh = function() if page:IsVisible() then draw() end end

page:SetScript("OnShow", function()
    H.Ask()
    draw()
    WLUI:After(4.2, H.Refresh)
end)
do
    local acc = 0
    page:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.5 then return end
        acc = 0
        draw()      -- the Mak'gora clock and the target
    end)
end
H.OnChange(H.Refresh)

-- ── Test fakes ──────────────────────────────────────────────────────────────
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end
H.Inject = inject

SLASH_WLHC1 = "/wlhc"
SlashCmdList["WLHC"] = function(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(%S*)")
    cmd, arg = (cmd or ""):lower(), (arg or ""):lower()
    if cmd ~= "test" then
        WLUI:Print("/wlhc test [normal|hardcore|fallen|challenge|sealed]   (fake answers for the Hardcore section)")
        return
    end
    if arg == "normal" or arg == "" then
        inject("S", "normal", 0, 1, 1)
        inject("M", "none", "", 0)
    elseif arg == "fallen" then
        inject("S", "fallen", 0, 1, 1)
    else
        inject("S", "hardcore", 0, 1, 1)
        if arg == "challenge" then inject("M", "received", "Grommash", 30)
        elseif arg == "sealed" then inject("M", "sealed", "Grommash", 30)
        else inject("M", "none", "", 0) end
    end
    Main.Open("hardcore")
end

end)
