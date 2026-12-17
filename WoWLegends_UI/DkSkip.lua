-- WoWLegends_UI/DkSkip.lua
-- The Death Knight skip offer: the realm tells a new Death Knight in
-- the Ebon Hold chain that it may skip it; the window asks once per login.
-- Addon messages (prefix WLDK):
--   S->C  O mode level gearQuality
-- "Skip it" sends `.dkskip` and, 1.5 s later, `.dkskip confirm` (the
-- server's own two-step). "Not now" asks again next login; "Never" is kept
-- per character (WoWLegendsUI_DB.dkskipNever).
--
-- Test without the server:  /wldk test

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF = WLUI.T, WLUI.TF

local D = {}
WLUI.DkSkip = D

local PREFIX = "WLDK"
local QUALITY = { [2] = T("green gear"), [3] = T("blue gear"), [4] = T("epic gear") }

local function charKey() return (UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "") end

function D.Text(level, quality)
    local gear = QUALITY[quality] or T("your starting gear")
    return T("Skip the Ebon Hold chain?") .. "\n\n" .. TF("Your Death Knight leaves Acherus at level %s with %s, Runeforging, "
        .. "the Deathcharger and Death Gate, and arrives before your faction's leader.", level, gear)
        .. "\n\n" .. T("This cannot be undone.")
end

StaticPopupDialogs["WLUI_DKSKIP"] = {
    text = "%s",
    button1 = T("Skip it"), button2 = T("Not now"), button3 = T("Never"),
    OnAccept = function()
        WLUI:Command(".dkskip")
        WLUI:After(1.5, function() WLUI:Command(".dkskip confirm") end)
    end,
    OnAlt = function()
        if WLUI.db then
            WLUI.db.dkskipNever = WLUI.db.dkskipNever or {}
            WLUI.db.dkskipNever[charKey()] = true
        end
        WLUI:Print(T("The skip won't be offered again for this character. You can still type .dkskip."))
    end,
    timeout = 0, whileDead = 1, hideOnEscape = 1, showAlert = 1,
}

D.offered = false
WLUI:RegisterPrefix(PREFIX, function(f, sender)
    if sender ~= UnitName("player") or f[1] ~= "O" then return end
    if D.offered then return end                                    -- once per login
    local never = WLUI.db and WLUI.db.dkskipNever and WLUI.db.dkskipNever[charKey()]
    if never then return end
    D.offered = true
    StaticPopup_Show("WLUI_DKSKIP", D.Text(tonumber(f[3]) or 58, tonumber(f[4]) or 0))
end)

SLASH_WLDK1 = "/wldk"
SlashCmdList["WLDK"] = function(msg)
    if ((msg or ""):match("^%s*(%S*)") or ""):lower() == "test" then
        D.offered = false
        WLUI:Dispatch(PREFIX, "O\t1\t58\t3", "WHISPER", UnitName("player"))
    else
        WLUI:Print("/wldk test   (the Death Knight skip popup, as the realm would offer it)")
    end
end

end)
