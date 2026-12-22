-- WoWLegends_UI/Core.lua
-- Shared plumbing for every WoW Legends UI feature.
--
-- Server -> client messages arrive as LANG_ADDON whispers: CHAT_MSG_ADDON
-- (prefix, message, "WHISPER", sender). 3.3.5a has no
-- RegisterAddonMessagePrefix, so every module registers the prefix it wants
-- here and the one listener routes on it. Each module lists the messages of its
-- prefix at the top of its file.

local addonName, WLUI = ...
_G.WoWLegendsUI = WLUI

WLUI.handlers = {}

-- Register fn(fields, sender) for a prefix. fields = the tab-separated payload.
-- A prefix may have several listeners (WLTR: the raid bar and the warning toast).
function WLUI:RegisterPrefix(prefix, fn)
    local list = self.handlers[prefix] or {}
    list[#list + 1] = fn
    self.handlers[prefix] = list
end

-- Route one addon message. Also used by the local test fakes, so a fake line
-- goes through exactly the same parsing as a real one.
function WLUI:Dispatch(prefix, message, channel, sender)
    local list = self.handlers[prefix]
    if not list or channel ~= "WHISPER" or type(message) ~= "string" then return end
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn, { strsplit("\t", message) }, sender)
        if not ok then self:Print(prefix .. ": " .. tostring(err)) end
    end
end

-- An addon whisper to myself: how every client -> server request travels.
function WLUI:Send(prefix, text)
    SendAddonMessage(prefix, text, "WHISPER", UnitName("player"))
end

-- A request pacer: ask(verb) sends `verb` at most once per `gap` seconds; an
-- ask inside the gap goes out when it ends (once). One pacer per server gate.
function WLUI:Pacer(prefix, gap)
    local last, queued = -1000, {}
    local function ask(verb)
        verb = verb or "Q"
        local wait = gap - (GetTime() - last)
        if wait > 0 then
            if not queued[verb] then
                queued[verb] = true
                WLUI:After(wait + 0.05, function() queued[verb] = nil; ask(verb) end)
            end
            return
        end
        last = GetTime()
        WLUI:Send(prefix, verb)
    end
    return ask
end

-- A chat command exactly as the player would type it (".camp go"). Only sent
-- by a section after the realm answered its Q, so the realm knows the command.
function WLUI:Command(text)
    SendChatMessage(text, "SAY")
end

-- A small listener list: local on, fire = WLUI:Listeners("camp")
function WLUI:Listeners(tag)
    local list = {}
    local function on(fn) list[#list + 1] = fn end
    local function fire(...)
        for _, fn in ipairs(list) do
            local ok, err = pcall(fn, ...)
            if not ok then WLUI:Print(tag .. ": " .. tostring(err)) end
        end
    end
    return on, fire
end

-- The bars at the top of the screen stack in this order, each under the one
-- before it that shows (unless it was Shift-dragged somewhere of its own).
WLUI.TOP_STACK = { "WLUI_TownRaidBar", "WLUI_CapitalBar", "WLUI_BattlefrontBar", "WLUI_BountyBar", "WLUI_RaidWarning" }

function WLUI:PlaceInStack(frame, savedPos)
    frame:ClearAllPoints()
    if savedPos then
        frame:SetPoint(savedPos[1], UIParent, savedPos[2], savedPos[3], savedPos[4])
        return
    end
    local above
    for _, n in ipairs(self.TOP_STACK) do
        if n == frame:GetName() then break end
        local f = _G[n]
        if f and f:IsShown() then above = f end
    end
    if above then
        frame:SetPoint("TOP", above, "BOTTOM", 0, -4)
    else
        frame:SetPoint("TOP", UIParent, "TOP", 0, -28)
    end
end

-- "1:05", "12:00", "1:02:03"
function WLUI.Clock(secs)
    secs = math.max(0, math.floor((secs or 0) + 0.5))
    if secs >= 3600 then
        return string.format("%d:%02d:%02d", math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60)
    end
    return string.format("%d:%02d", math.floor(secs / 60), secs % 60)
end

-- "3 min ago", "2 h ago", "5 days ago"
function WLUI.Ago(secs)
    secs = tonumber(secs) or 0
    local T, TF = WLUI.T, WLUI.TF
    if secs < 90 then return T("just now") end
    if secs < 5400 then return TF("%s min ago", math.floor(secs / 60 + 0.5)) end
    if secs < 129600 then return TF("%s h ago", math.floor(secs / 3600 + 0.5)) end
    local d = math.floor(secs / 86400 + 0.5)
    return TF(d == 1 and "a day ago" or "%s days ago", d)
end

-- 1234567 -> "1,234,567"
function WLUI.Num(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""):gsub("^%-,", "-"))
end

-- The npc entry of a unit ("npc", "target"): hex chars 7-12 of a 3.3.5a GUID.
function WLUI.NpcEntry(unit)
    local guid = UnitGUID(unit)
    if not guid then return nil end
    return tonumber(guid:sub(7, 12), 16)
end

-- A tiny scheduler (3.3.5a has no C_Timer): WLUI:After(seconds, fn).
local timers = {}
local clock = CreateFrame("Frame")
clock:Hide()
clock:SetScript("OnUpdate", function(self)
    local now = GetTime()
    for i = #timers, 1, -1 do
        local t = timers[i]
        if now >= t.at then
            table.remove(timers, i)
            t.fn()
        end
    end
    if #timers == 0 then self:Hide() end
end)

function WLUI:After(seconds, fn)
    timers[#timers + 1] = { at = GetTime() + seconds, fn = fn }
    clock:Show()
end

-- Every feature file is one module: WLUI:Module(fn). They run in the order of the
-- TOC once the saved settings are loaded, because only then the chosen language
-- is known and their texts are set while they build their windows.
local modules = {}
function WLUI:Module(fn)
    modules[#modules + 1] = fn
end

-- Hooks that run after all modules: WLUI:OnLoad(fn).
local loaders = {}
function WLUI:OnLoad(fn)
    loaders[#loaders + 1] = fn
end

function WLUI:Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffc94d[WL UI]|r " .. msg)
end

local listener = CreateFrame("Frame")
listener:RegisterEvent("CHAT_MSG_ADDON")
listener:RegisterEvent("ADDON_LOADED")
listener:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
    if event == "ADDON_LOADED" then
        if a1 == addonName then
            WoWLegendsUI_DB = WoWLegendsUI_DB or {}
            WLUI.db = WoWLegendsUI_DB
            WLUI.db.language = WLUI.db.language or "auto"
            WLUI.InitLocale(WLUI.db.language)
            -- set when the language needs another font than the client's (Fonts.lua)
            local env = WLUI.FontEnv()
            -- one broken module must not take the others with it
            for _, fn in ipairs(modules) do
                if env then setfenv(fn, env) end
                xpcall(fn, geterrorhandler())
            end
            for _, fn in ipairs(loaders) do fn() end
        end
        return
    end
    WLUI:Dispatch(a1, a2, a3, a4)
end)
