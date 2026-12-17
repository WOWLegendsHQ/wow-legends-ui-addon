-- WoWLegends_UI/Deeds.lua
-- The Deeds section: what the innkeepers heard about you - the
-- deeds the realm remembers and greets you with in the capital inns.
-- Addon messages (prefix WLDEEDS):
--   C->S  Q
--   S->C  E kind text agoSecs ... D count   |   X (innkeepers off)
--
-- Test without the server:  /wldeeds test [none|off]

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, TS = WLUI.T, WLUI.TF, WLUI.TS
local Main = WLUI.Main
local c, GOLD, GREY, WHITE = Main.C, Main.GOLD, Main.GREY, Main.WHITE
local PAD, TW = Main.PAD, Main.TW

local E = {}
WLUI.Deeds = E

local PREFIX = "WLDEEDS"
local askQ = WLUI:Pacer(PREFIX, 5.1)

E.list, E.off = nil, false
E.askedAt, E.at = nil, nil
local notify
E.OnChange, notify = WLUI:Listeners("deeds")

function E.Ask() if not E.askedAt then E.askedAt = GetTime() end; askQ("Q") end

local ICON = {
    raid = "INV_Misc_Head_Dragon_01", worldboss = "INV_Misc_Head_Dragon_01",
    dungeon = "INV_Misc_Bone_HumanSkull_01", loot = "INV_Misc_Coin_02", level = "Spell_Holy_SurgeOfLight",
    pvp = "INV_Sword_04", death = "Spell_Holy_Resurrection", quest = "INV_Misc_Note_01",
}
function E.Icon(kind) return "Interface\\Icons\\" .. (ICON[kind] or "INV_Misc_QuestionMark") end

local pending = nil
WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") then return end
    local t = f[1]
    if t == "E" then
        pending = pending or {}
        pending[#pending + 1] = { kind = f[2] or "", text = f[3] or "", at = GetTime() - (tonumber(f[4]) or 0) }
    elseif t == "D" then
        E.list = pending or {}
        pending = nil
        E.off, E.at = false, GetTime()
        notify("list")
    elseif t == "X" then
        E.off, E.list, E.at = true, nil, GetTime()
        notify("off")
    end
end)

-- ════════════════════════════════════════════════════════════════════════════
-- The section
-- ════════════════════════════════════════════════════════════════════════════
local page = Main.Page("deeds", { label = T("Deeds"), icon = "INV_Drink_05", order = 10, dark = true })
local flow = Main.Flow(page)

local title = Main.Text(page, "GameFontNormalLarge")
title:SetText(T("What the innkeepers heard"))
local intro = Main.Text(page)
intro:SetText(c(GREY, T("The innkeepers of Stormwind, Orgrimmar and Dalaran keep up with what you do, and greet you "
    .. "with your latest deed when you walk in.")))
local note = Main.Text(page, "GameFontDisable")
local ROWS = 14
local rows = {}
for i = 1, ROWS do
    local r = CreateFrame("Frame", nil, page)
    r:SetWidth(TW)
    r:SetHeight(16)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetWidth(14)
    r.icon:SetHeight(14)
    r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.text:SetWidth(TW - 110)
    r.text:SetJustifyH("LEFT")
    r.ago = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    r.ago:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    rows[i] = r
end
local more = Main.Text(page, "GameFontDisableSmall")

local function draw()
    flow.Reset(-14)
    flow.Put(title, 4)
    flow.Put(intro, 12)
    for _, r in ipairs(rows) do r:Hide() end
    more:Hide()
    local list = E.list
    if not list then
        note:SetText(E.off and T("The innkeepers are switched off on this realm.") or Main.Waiting(E.askedAt, E.at) or "")
        flow.Put(note, 0)
        return
    end
    if #list == 0 then
        note:SetText(T("Nothing yet. Kill a boss, find an epic, reach a new level - word gets around."))
        flow.Put(note, 0)
        return
    end
    note:Hide()
    local now = GetTime()
    for i, r in ipairs(rows) do
        local d = list[i]
        if d then
            r.icon:SetTexture(E.Icon(d.kind))
            r.text:SetText(c(WHITE, TS(d.text)))
            r.ago:SetText(WLUI.Ago(now - d.at))
            flow.Put(r, 2)
        end
    end
    if #list > ROWS then
        more:SetText(TF("And %s older.", #list - ROWS))
        flow.Put(more, 0)
    end
end
E.Refresh = function() if page:IsVisible() then draw() end end

page:SetScript("OnShow", function()
    E.Ask()
    draw()
    WLUI:After(4.2, E.Refresh)
end)
E.OnChange(E.Refresh)

-- ── Test fakes ──────────────────────────────────────────────────────────────
local function inject(...)
    WLUI:Dispatch(PREFIX, table.concat({ ... }, "\t"), "WHISPER", UnitName("player"))
end
E.Inject = inject

SLASH_WLDEEDS1 = "/wldeeds"
SlashCmdList["WLDEEDS"] = function(msg)
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(%S*)")
    cmd, arg = (cmd or ""):lower(), (arg or ""):lower()
    if cmd ~= "test" then
        WLUI:Print("/wldeeds test [none|off]   (fake answers for the Deeds section)")
        return
    end
    if arg == "off" then
        inject("X")
    elseif arg == "none" then
        inject("D", 0)
    else
        inject("E", "dungeon", "killed Edwin VanCleef", 600)
        inject("E", "level", "reached level 22", 4000)
        inject("E", "loot", "found an epic item", 9000)
        inject("E", "pvp", "slew an Alliance player in Ashenvale", 90000)
        inject("E", "death", "fell to Mor'Ladim", 200000)
        inject("D", 5)
    end
    Main.Open("deeds")
end

end)
