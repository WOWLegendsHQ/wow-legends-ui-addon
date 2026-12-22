-- WoWLegends_UI/Fonts.lua
-- Russian on a client that is not Russian. The normal font of those clients
-- (FRIZQT__.TTF) has no Russian letters, their chat font (ARIALN.TTF) has all of
-- them. So when Russian is chosen there, this addon draws with the chat font.
-- The modules need no change for it: Core.lua runs them with the few client
-- functions below replaced (WLUI.FontEnv). Every other language, and a Russian
-- client, never gets here. What belongs to the client (popups, raid warnings,
-- menus) is changed only while it shows one of our texts.

local _, WLUI = ...

local FACE = "Fonts\\ARIALN.TTF"
local BIGGER = 1        -- it looks smaller than the normal font

local FONTS = { "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge", "GameFontNormalHuge",
    "GameFontHighlight", "GameFontHighlightSmall", "GameFontHighlightLarge", "GameFontDisable",
    "GameFontDisableSmall", "GameFontBlackTiny" }

-- True for a language whose letters this client's normal font does not have.
local function foreign(code)
    return code == "ruRU" and GetLocale() ~= "ruRU"
end

-- The chat font in the size and colour of one of the client's font objects.
local made = {}
local function ours(font)
    local name = type(font) == "table" and font:GetName() or font
    if made[name] then return made[name] end
    local base = _G[name]
    if type(base) ~= "table" or name:find("^WLUI_") then return font end
    local o = CreateFont("WLUI_" .. name)
    local _, size, flags = base:GetFont()
    o:CopyFontObject(base)
    o:SetFont(FACE, math.floor((size or 12) + 0.5) + BIGGER, flags)
    o:SetTextColor(base:GetTextColor())     -- not copied with the rest
    made[name] = o
    return o
end

-- The language menu lists every language by its own name.
function WLUI.NameFont(code)
    return foreign(code) and ours("GameFontHighlightSmallLeft") or nil
end

-- Can a normal text of ours show the name of this language right now?
function WLUI.CanShow(code)
    return not foreign(code) or WLUI.locale == code
end

local function buttonFonts(b)
    b:SetNormalFontObject(ours("GameFontNormal"))
    b:SetHighlightFontObject(ours("GameFontHighlight"))
    b:SetDisabledFontObject(ours("GameFontDisable"))
end

local function newFrame(kind, name, parent, template, ...)
    local f = CreateFrame(kind, name, parent, template, ...)
    local make = f.CreateFontString
    f.CreateFontString = function(self, n, layer, font)
        local fs = make(self, n, layer, font)
        if font then fs:SetFontObject(ours(font)) end
        return fs
    end
    if template == "UIPanelButtonTemplate" then
        buttonFonts(f)
    elseif template == "UIDropDownMenuTemplate" and _G[name .. "Text"] then
        local text = _G[name .. "Text"]
        local _, size, flags = text:GetFont()
        text:SetFont(FACE, (size or 10) + BIGGER, flags)
    end
    return f
end

-- Our own tooltip, so the client's keeps its font.
local function newTooltip(name, parent)
    local tip = CreateFrame("GameTooltip", name, parent, "GameTooltipTemplate")
    local function fonts(lines)
        for i = 1, lines do
            for _, side in ipairs({ "TextLeft", "TextRight" }) do
                local fs = _G[name .. side .. i]
                if fs then fs:SetFont(FACE, (i == 1 and 14 or 12) + BIGGER) end
            end
        end
    end
    fonts(8)
    local show = tip.Show
    tip.Show = function(self)
        fonts(self:NumLines() or 0)
        show(self)
    end
    tip:SetFrameStrata("TOOLTIP")
    return tip
end

-- The client's popup takes the font on while it shows ours.
local hooked = {}
local function showPopup(which, ...)
    local d = StaticPopup_Show(which, ...)
    local name = d and d.GetName and d:GetName()
    local text = name and _G[name .. "Text"]
    if not text or d.wluiFonts then return d end
    local old = { text = { text:GetFont() }, buttons = {} }
    text:SetFont(FACE, (old.text[2] or 12) + BIGGER, old.text[3])
    for i = 1, 3 do
        local b = _G[name .. "Button" .. i]
        if b then
            old.buttons[b] = { b:GetNormalFontObject(), b:GetHighlightFontObject(), b:GetDisabledFontObject() }
            buttonFonts(b)
        end
    end
    d.wluiFonts = old
    if not hooked[d] then
        hooked[d] = true
        d:HookScript("OnHide", function(self)
            local was = self.wluiFonts
            if not was then return end
            self.wluiFonts = nil
            text:SetFont(unpack(was.text))
            for b, f in pairs(was.buttons) do
                b:SetNormalFontObject(f[1] or GameFontNormal)
                b:SetHighlightFontObject(f[2] or GameFontHighlight)
                b:SetDisabledFontObject(f[3] or GameFontDisable)
            end
        end)
    end
    StaticPopup_Resize(d, which)
    return d
end

-- A raid warning is gone after 13.2 seconds; then its font comes back.
local slots, notices = {}, 0
local function raidNotice(frame, ...)
    for _, key in ipairs({ "slot1", "slot2" }) do
        local s = frame[key]
        if s then
            slots[s] = slots[s] or { s:GetFont() }
            s:SetFont(FACE, slots[s][2] or 20, slots[s][3])
        end
    end
    RaidNotice_AddMessage(frame, ...)
    notices = notices + 1
    local mine = notices
    WLUI:After(14, function()
        if mine ~= notices then return end
        for s, f in pairs(slots) do s:SetFont(unpack(f)) end
        slots = {}
    end)
end

-- The client sets the fonts of a menu row anew each time, so nothing to undo.
local function addRow(info, level)
    info.fontObject = ours("GameFontHighlightSmallLeft")
    UIDropDownMenu_AddButton(info, level)
    local listName = "DropDownList" .. (level or 1)
    local list = _G[listName]
    local b = list and _G[listName .. "Button" .. (list.numButtons or 0)]
    if not b then return end
    b:SetDisabledFontObject(ours(info.isTitle and "GameFontNormalSmallLeft" or "GameFontDisableSmallLeft"))
    -- it measured the text in the old font
    local width = b:GetTextWidth() + (info.notCheckable and 10 or 40)
    if width > (list.maxWidth or 0) then list.maxWidth = width end
end

local function easyMenu(items, frame, anchor, x, y, mode)
    frame.displayMode = mode
    UIDropDownMenu_Initialize(frame, function(_, level)
        for _, item in ipairs(items) do
            if item.text then addRow(item, level) end
        end
    end, mode)
    ToggleDropDownMenu(1, nil, frame, anchor, x, y)
end

-- What the modules run with, or nil when the normal font will do.
function WLUI.FontEnv()
    if not foreign(WLUI.locale) then return nil end
    local env = {
        CreateFrame = newFrame,
        GameTooltip = newTooltip("WLUI_Tooltip", UIParent),
        WorldMapTooltip = newTooltip("WLUI_MapTooltip", WorldMapFrame),
        StaticPopup_Show = showPopup,
        RaidNotice_AddMessage = raidNotice,
        UIDropDownMenu_AddButton = addRow,
        EasyMenu = easyMenu,
    }
    for _, name in ipairs(FONTS) do
        if _G[name] then env[name] = ours(name) end
    end
    WLUI.ShowPopup = showPopup
    return setmetatable(env, { __index = _G, __newindex = _G })
end
