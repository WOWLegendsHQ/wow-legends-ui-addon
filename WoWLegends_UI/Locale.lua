-- WoWLegends_UI/Locale.lua
-- Translations. Every text is written in English in the code and passes through
-- T() on its way to the screen. A language file (Locales\<code>.lua) maps the
-- English text to the translated one; whatever it does not have stays English.
-- How to add a language: Locales\README.txt.
--   T(text)                 the text in the current language
--   TF(text, ...)           the same for a text with %s in it
--   CF(hex, text, ...)      TF() in a colour; the %s may bring their own colours
--   TS(text)                a fixed English sentence from the realm, for display only

local _, WLUI = ...

-- The language codes of the 3.3.5a client. All are listed in the TOC, so a new
-- translation only has to be put into Locales\ under its code.
WLUI.localeNames = { enUS = "English", deDE = "Deutsch" }
local LATIN = { ruRU = "Russian" }
local ALIAS = { enGB = "enUS", esMX = "esES", esES = "esMX" }

local loaded = {}        -- code -> strings
local active             -- strings of the language in use

-- Called by each language file.
function WLUI.AddLocale(code, name, strings)
    if type(code) ~= "string" or type(strings) ~= "table" then return end
    loaded[code] = strings
    WLUI.localeNames[code] = name or code
end

local function T(text)
    local t = active and active[text]
    if type(t) == "string" and t ~= "" then return t end
    return text
end
WLUI.T = T

-- A translation with broken placeholders falls back to English instead of
-- raising an error.
local function TF(text, ...)
    local ok, out = pcall(string.format, T(text), ...)
    if ok then return out end
    return string.format(text, ...)
end
WLUI.TF = TF

-- |r ends every colour, so the text after a coloured %s gets its colour again.
function WLUI.CF(hex, text, ...)
    local args, n = { ... }, select("#", ...)
    for i = 1, n do
        if type(args[i]) == "string" then args[i] = args[i]:gsub("|r", "|r|cff" .. hex) end
    end
    return "|cff" .. hex .. TF(text, unpack(args, 1, n)) .. "|r"
end

-- The realm's own sentences: looked up with their numbers replaced by %s.
-- A sentence no language file knows is shown as it came.
function WLUI.TS(text)
    if type(text) ~= "string" or not active then return text end
    if active[text] then return T(text) end
    local nums = {}
    local key = text:gsub("%d+", function(d) nums[#nums + 1] = d; return "%s" end)
    if #nums == 0 or not active[key] or active[key] == "" then return text end
    local i = 0
    return (active[key]:gsub("%%s", function() i = i + 1; return nums[i] or "" end))
end

-- Words the game client has itself (Yes, No, class names): our translation, else
-- the client's word, unless another language was chosen by hand.
function WLUI.G(clientWord, text)
    local t = T(text)
    if t ~= text then return t end
    if clientWord and (WLUI.db and WLUI.db.language or "auto") == "auto" then return clientWord end
    return text
end

-- A date: "17 Dec 2026" in English, "17.12.2026" in any other language.
function WLUI.Day(t)
    if not t or t <= 0 or not date then return nil end
    if WLUI.locale and WLUI.locale ~= "enUS" then return date("%d.%m.%Y", t) end
    return (date("%d %b %Y", t):gsub("^0", ""))
end

local function pick(code)
    if code and loaded[code] then return code end
    local other = code and ALIAS[code]
    if other and loaded[other] then return other end
end

-- "auto" (or a language that is no longer installed) follows the game client.
function WLUI.InitLocale(choice)
    local code = (choice ~= "auto" and pick(choice)) or pick(GetLocale()) or "enUS"
    WLUI.locale = code
    active = loaded[code]
end

-- Codes of the installed languages, sorted.
function WLUI.InstalledLocales()
    local list = {}
    for code in pairs(loaded) do list[#list + 1] = code end
    table.sort(list)
    return list
end

-- Saves the choice and asks for the reload it needs: texts are set while the
-- windows are built. False for a language that is not installed.
function WLUI.SetLanguage(choice)
    if choice ~= "auto" then choice = pick(choice) end
    if not choice then return false end
    if choice == (WLUI.db.language or "auto") then return true end
    WLUI.db.language = choice
    StaticPopupDialogs["WLUI_RELOAD"] = {
        text = T("Reload the interface now to change the language?"),
        button1 = WLUI.G(YES, "Yes"), button2 = WLUI.G(NO, "No"),
        OnAccept = function() ReloadUI() end,
        timeout = 0, whileDead = 1, hideOnEscape = 1,
    }
    local show = WLUI.ShowPopup or StaticPopup_Show
    show("WLUI_RELOAD")
    return true
end

-- What the language button says: "Language: auto" or the chosen language.
function WLUI.LanguageLabel()
    local code = WLUI.db and WLUI.db.language or "auto"
    if code == "auto" or not loaded[code] then return T("Language: auto") end
    -- "Русский" needs its font, and that one comes with the reload
    return WLUI.CanShow(code) and WLUI.localeNames[code] or LATIN[code] or code
end

-- The entries of the language menu. onPick runs after a choice.
function WLUI.LanguageMenu(onPick)
    local now = WLUI.db and WLUI.db.language or "auto"
    local function entry(text, code)
        return { text = text, checked = now == code, fontObject = WLUI.NameFont(code), func = function()
            WLUI.SetLanguage(code)
            if onPick then onPick() end
        end }
    end
    local m = { entry(T("Language: auto"), "auto") }
    for _, code in ipairs(WLUI.InstalledLocales()) do m[#m + 1] = entry(WLUI.localeNames[code], code) end
    return m
end
