-- WoWLegends_UI/BountyShop.lua
-- The bounty clerk's shop window: his goods (item icon + tooltip from the id)
-- and his services with their cost, greyed out with the reason when you
-- cannot buy. The hitman takes a name; a bribe and a hitman ask "Pay ...?"
-- first. Only the services in SERVICE are shown. It opens by itself beside the clerk's
-- gossip (npc 990128 Alliance / 990129 Horde) once the realm has answered,
-- and with /wlbounty shop. Buying works only standing by the clerk (15 yd);
-- the gossip menu keeps working as always. Data: Bounty.lua (I / V / D).
--   I index itemId count price reqId
--   V key level coins|gold cost note whyNot reqId
--   D count reqId armory
--   B key arg name     (always 4 fields; name empty when none)

local _, WLUI = ...
WLUI:Module(function()      -- runs once the settings are loaded: the language is known then
local T, TF, CF, TS, G = WLUI.T, WLUI.TF, WLUI.CF, WLUI.TS, WLUI.G
local B = WLUI.Bounty

local S = {}
B.Shop = S

local CLERKS = { [990128] = true, [990129] = true }
local BUY_GAP = 1.6        -- the server takes one purchase per 1.5 s
local W, H = 370, 470
local CW = W - 50          -- the scroll child's width

local GOLD, GREY, WHITE, RED, GREEN = "ffd100", "a8a8a8", "ffffff", "ff6a5a", "6cff6c"
local function c(hex, text) return "|cff" .. hex .. tostring(text) .. "|r" end

local SERVICE = {
    smoke = T("Smoke"),
    bribe = T("Bribe"),
    guard = T("Bodyguard"),
    hitman = T("Hitman"),
}

S.data = nil               -- { items = {}, services = {}, armory = bool }
local pending = nil
local atClerk = false
local lockedUntil = 0

-- ── Lines from the server ───────────────────────────────────────────────────
function B.OnShopLine(f)
    local t = f[1]
    if t == "I" then
        if tonumber(f[6]) ~= B.shopReq then return end
        pending = pending or { items = {}, services = {} }
        pending.items[#pending.items + 1] = {
            index = tonumber(f[2]) or 0, item = tonumber(f[3]) or 0,
            count = tonumber(f[4]) or 1, price = tonumber(f[5]) or 0,
        }
    elseif t == "V" then
        if tonumber(f[8]) ~= B.shopReq then return end
        pending = pending or { items = {}, services = {} }
        if not SERVICE[f[2] or ""] then return end   -- a service the UI does not show
        pending.services[#pending.services + 1] = {
            key = f[2] or "", level = tonumber(f[3]) or 0, unit = f[4] == "gold" and "gold" or "coins",
            cost = tonumber(f[5]) or 0, note = f[6] or "", whyNot = f[7] or "",
        }
    elseif t == "D" then
        if tonumber(f[3]) ~= B.shopReq then return end
        S.data = pending or { items = {}, services = {} }
        S.data.armory = f[4] == "1"
        pending = nil
        if S.onData then S.onData() end
    end
end

-- ── The window ──────────────────────────────────────────────────────────────
local win = WLUI:Window("WLUI_BountyShop", W, H, T("Bounty clerk"), "bountyShopPos")
S.frame = win

local money = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
money:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -32)

local scroll = CreateFrame("ScrollFrame", "WLUI_BountyShopScroll", win, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -52)
scroll:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -32, 40)
local child = CreateFrame("Frame", nil, scroll)
child:SetWidth(CW)
child:SetHeight(10)
scroll:SetScrollChild(child)

local foot = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
foot:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 14, 14)
foot:SetWidth(W - 28)
foot:SetJustifyH("LEFT")

local empty = win:CreateFontString(nil, "OVERLAY", "GameFontDisable")
empty:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -60)
empty:SetWidth(W - 28)
empty:SetJustifyH("LEFT")

local goodsHead = WLUI:Heading(child, T("Goods"))
local svcHead = WLUI:Heading(child, T("Services"))
for _, h in ipairs({ goodsHead, svcHead }) do h.line:SetWidth(CW - 14 - h:GetStringWidth()) end

-- the name box for the hitman
local nameRow = CreateFrame("Frame", nil, child)
nameRow:SetWidth(CW)
nameRow:SetHeight(26)
local nameLabel = nameRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
nameLabel:SetPoint("LEFT", nameRow, "LEFT", 2, 0)
nameLabel:SetText(T("Hunt whom?"))
local nameBox = CreateFrame("EditBox", "WLUI_BountyShopName", nameRow, "InputBoxTemplate")
nameBox:SetWidth(130)
nameBox:SetHeight(20)
nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 12, 0)
nameBox:SetAutoFocus(false)
nameBox:SetMaxLetters(12)
local nameHint = nameRow:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
nameHint:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
nameHint:SetText(T("a character's name"))
nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

local function targetName()
    local n = (nameBox:GetText() or ""):gsub("%s", "")
    if n == "" or not n:match("^[%a\128-\255]+$") or #n > 24 then return nil end
    -- the server matches any case; send it as the game writes names
    return n:sub(1, 1):upper() .. n:sub(2):lower()
end

-- rows: an icon, a name, a second line, the cost, a Buy button
local rows = {}
-- the name ends before the price; a name too long for that gets the small font
local function fitName(r, left)
    local room = CW - left - 62 - 8 - math.ceil(r.cost:GetStringWidth())
    r.name:SetFontObject(GameFontHighlight)
    r.name:SetWidth(0)
    if r.name:GetStringWidth() > room then r.name:SetFontObject(GameFontHighlightSmall) end
    r.name:SetWidth(room)
end
local function row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, child)
    r:SetWidth(CW)
    r.icon = CreateFrame("Button", nil, r)
    r.icon:SetWidth(24)
    r.icon:SetHeight(24)
    r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 2, -2)
    r.iconTex = r.icon:CreateTexture(nil, "ARTWORK")
    r.iconTex:SetAllPoints(r.icon)
    r.icon:SetScript("OnEnter", function(self)
        local p = self:GetParent()
        if not p.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        p.tip(GameTooltip)
        GameTooltip:Show()
    end)
    r.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 32, -2)
    r.name:SetWidth(CW - 32 - 130)
    r.name:SetJustifyH("LEFT")
    r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.sub:SetWidth(CW - 32 - 64)
    r.sub:SetJustifyH("LEFT")
    r.cost = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.cost:SetPoint("TOPRIGHT", r, "TOPRIGHT", -62, -5)
    r.cost:SetJustifyH("RIGHT")
    r.buy = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.buy:SetWidth(54)
    r.buy:SetHeight(20)
    r.buy:SetPoint("TOPRIGHT", r, "TOPRIGHT", -2, -2)
    WLUI.Main.FitButton(r.buy)
    r.buy:SetText(T("Buy"))
    if r.buy.SetMotionScriptsWhileDisabled then r.buy:SetMotionScriptsWhileDisabled(true) end
    r.buy:SetScript("OnEnter", function(self)
        local p = self:GetParent()
        if self:IsEnabled() == 1 or not p.blocked then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(p.blocked, 1, 0.42, 0.35, true)
        GameTooltip:Show()
    end)
    r.buy:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = r
    return r
end

local function send(key, arg, name)
    lockedUntil = GetTime() + BUY_GAP
    WLUI:Send("WLBOUNTY", "B\t" .. key .. "\t" .. (arg or 0) .. "\t" .. (name or ""))
    -- the new S follows by itself; the list is asked again for the new prices
    WLUI:After(BUY_GAP + 0.2, function() if win:IsShown() then B.AskShop() end end)
    if S.Render then S.Render() end
end

StaticPopupDialogs["WLUI_BOUNTY_PAY"] = {
    text = "%s",
    button1 = G(YES, "Yes"),
    button2 = G(NO, "No"),
    OnAccept = function(self) local a = self.data; if a then send(a.key, a.arg, a.name) end end,
    timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
}

local function ask(question, key, arg, name)
    local dlg = StaticPopup_Show("WLUI_BOUNTY_PAY", question)
    if dlg then dlg.data = { key = key, arg = arg, name = name } end
end

local function costText(n, unit)
    if unit == "gold" then return WLUI.Num(n) .. "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t" end
    return WLUI.Num(n) .. c(GREY, " " .. (n == 1 and T("coin") or T("coins")))
end

local function itemTip(id)
    return function(tt) tt:SetHyperlink("item:" .. id .. ":0:0:0:0:0:0:0") end
end

local scanTip = CreateFrame("GameTooltip", "WLUI_BountyShopScanTip", UIParent, "GameTooltipTemplate")
local missingItems = false

local function render()
    local d, st = S.data, B.status
    local coins = st and st.coins or 0
    money:SetText(CF(GREY, "Bounty coins %s", c(GOLD, WLUI.Num(coins))) .. c(GREY, "      " .. T("Gold") .. " ")
        .. WLUI.Num(math.floor(GetMoney() / 10000)) .. "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t")

    if not d then
        scroll:Hide()
        if B.off then
            empty:SetText(T("This realm has bounties switched off."))
        elseif B.shopAskedAt and GetTime() - B.shopAskedAt > 4 then
            empty:SetText(T("This realm doesn't support the shop window yet. The clerk's own menu works as always."))
        else
            empty:SetText(T("Asking the clerk..."))
        end
        empty:Show()
        foot:SetText("")
        return
    end
    empty:Hide()
    scroll:Show()

    local locked = GetTime() < lockedUntil
    local name = targetName()
    local y, n = -4, 0
    missingItems = false

    local function place(r, height)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
        r:SetHeight(height)
        r:Show()
        y = y - height - 4
    end
    local function setBuy(r, blocked)
        r.blocked = blocked
        if not atClerk and not blocked then r.blocked = T("Stand by the bounty clerk to buy.") end
        if r.blocked or locked then r.buy:Disable() else r.buy:Enable() end
    end

    -- goods
    if #d.items > 0 then
        goodsHead:ClearAllPoints()
        goodsHead:SetPoint("TOPLEFT", child, "TOPLEFT", 2, y)
        goodsHead.SetShownBoth(true)
        y = y - 18
        for _, it in ipairs(d.items) do
            n = n + 1
            local r = row(n)
            local iname, _, quality = GetItemInfo(it.item)
            if not iname then
                missingItems = true
                scanTip:SetOwner(UIParent, "ANCHOR_NONE")
                scanTip:SetHyperlink("item:" .. it.item .. ":0:0:0:0:0:0:0")
                scanTip:Hide()
            end
            r.iconTex:SetTexture(GetItemIcon(it.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.icon:Show()
            r.tip = itemTip(it.item)
            local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
            local label = iname or TF("Item %s", it.item)
            if color and color.hex then label = color.hex .. label .. "|r" end
            if it.count > 1 then label = label .. c(GREY, " x" .. it.count) end
            r.name:SetText(label)
            r.name:ClearAllPoints()
            r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 32, -6)
            r.sub:SetText("")
            r.cost:SetText(costText(it.price, "coins"))
            fitName(r, 32)
            setBuy(r, coins < it.price and T("Not enough coins.") or nil)
            local index = it.index
            r.buy:SetScript("OnClick", function() send("item", index, "") end)
            place(r, 28)
        end
    else
        goodsHead.SetShownBoth(false)
    end

    -- services
    local needsName = false
    for _, v in ipairs(d.services) do
        if v.key == "hitman" then needsName = true end
    end
    if #d.services > 0 then
        y = y - 6
        svcHead:ClearAllPoints()
        svcHead:SetPoint("TOPLEFT", child, "TOPLEFT", 2, y)
        svcHead.SetShownBoth(true)
        y = y - 18
    else
        svcHead.SetShownBoth(false)
    end
    local namePlaced = false
    for _, v in ipairs(d.services) do
        if needsName and not namePlaced and v.key == "hitman" then
            nameRow:ClearAllPoints()
            nameRow:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
            nameRow:Show()
            y = y - 30
            namePlaced = true
        end
        n = n + 1
        local r = row(n)
        r.icon:Hide()
        r.tip = nil
        local label = SERVICE[v.key] or v.key
        if v.key == "hitman" then label = label .. c(GREY, " · " .. TF("wanted level %s", v.level)) end
        r.name:SetText(label)
        r.name:ClearAllPoints()
        r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 4, -2)
        local sub = c(GREY, TS(v.note))
        if v.whyNot ~= "" then sub = sub .. "\n" .. c(RED, TS(v.whyNot)) end
        r.sub:SetText(sub)
        r.cost:SetText(costText(v.cost, v.unit))
        fitName(r, 4)
        local blocked = v.whyNot ~= "" and TS(v.whyNot) or nil
        if not blocked and v.key == "hitman" and not name then
            blocked = T("Type a character's name in the box first.")
        end
        setBuy(r, blocked)
        local key, level, cost = v.key, v.level, v.cost
        r.buy:SetScript("OnClick", function()
            local who = targetName()
            if key == "bribe" then
                ask(TF("Pay %s gold for a bribe?", WLUI.Num(cost)), "bribe", 0, "")
            elseif key == "hitman" and who then
                ask(TF("Pay %s gold for a wanted level %s hitman after %s?", WLUI.Num(cost), level, who), "hitman", level, who)
            elseif key ~= "hitman" then
                send(key, 0, "")
            end
        end)
        local hgt = 22 + math.max(12, r.sub:GetHeight())
        place(r, hgt)
    end
    if not namePlaced then nameRow:Hide() end
    for i = n + 1, #rows do rows[i]:Hide() end
    child:SetHeight(-y + 4)
    WLUI:FitScrollBar(scroll, child)

    local notes = {}
    if not atClerk then notes[#notes + 1] = T("You can buy only standing by the bounty clerk.") end
    if d.armory then notes[#notes + 1] = T("Armory: ask the clerk.") end
    foot:SetText(table.concat(notes, "   "))
end
S.Render = render

nameBox:SetScript("OnTextChanged", function() render() end)

S.onData = function() if win:IsShown() then render() end end
B.OnChange(function() if win:IsShown() then render() end end)

win:SetScript("OnShow", function()
    PlaySound("igCharacterInfoOpen")
    B.AskShop()
    render()
    WLUI:After(4.3, function() if win:IsShown() and not S.data then render() end end)
end)
win:HookScript("OnHide", function()
    PlaySound("igCharacterInfoClose")
    StaticPopup_Hide("WLUI_BOUNTY_PAY")
end)

-- buttons come back after the purchase gap; item names arrive from the cache
local acc = 0
win:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.5 then return end
    acc = 0
    if missingItems or (lockedUntil > 0 and GetTime() >= lockedUntil) then
        if GetTime() >= lockedUntil then lockedUntil = 0 end
        render()
    end
end)

function S.Toggle()
    if win:IsShown() then win:Hide() else win:Show(); win:Raise() end
end

-- from the WoW Legends window (Most Wanted): open beside it, to look
function S.OpenBeside(anchor)
    if win:IsShown() then win:Raise(); return end
    win.Dock(anchor)
    win:Show()
    win:Raise()
end

-- ── Beside the clerk's gossip ───────────────────────────────────────────────
-- Ask when his gossip opens; open beside it when the answer comes (an older
-- realm never answers, and then nothing opens).
local waitingForClerk = false
local gossip = CreateFrame("Frame")
gossip:RegisterEvent("GOSSIP_SHOW")
gossip:RegisterEvent("GOSSIP_CLOSED")
gossip:SetScript("OnEvent", function(_, event)
    if event == "GOSSIP_SHOW" then
        local entry = WLUI.NpcEntry("npc")
        atClerk = entry and CLERKS[entry] or false
        if not atClerk or B.off then return end
        if win:IsShown() then
            render()
            B.AskShop()
        else
            waitingForClerk = true
            B.AskShop()
        end
    elseif event == "GOSSIP_CLOSED" then
        atClerk = false
        waitingForClerk = false
        if win.IsDocked() then win:Hide() elseif win:IsShown() then render() end
    end
end)

local prevOnData = S.onData
S.onData = function()
    if waitingForClerk and atClerk then
        waitingForClerk = false
        win.Dock(GossipFrame)
        win:Show()
        win:Raise()
        return
    end
    prevOnData()
end

-- ── Test fake ───────────────────────────────────────────────────────────────
function S.Fake(nearClerk)
    local r = B.reqId + 1
    B.reqId, B.shopReq, B.shopAskedAt = r, r, GetTime()
    local inject = B.Inject
    inject("I", 0, 5512, 1, 3, r)        -- Healthstone
    inject("I", 1, 33447, 5, 4, r)       -- Runic Healing Potion x5
    inject("I", 2, 6948, 1, 1, r)        -- Hearthstone
    inject("V", "smoke", 0, "coins", 5, "Hunters lose your trail for 30 min; wanted +1; fails 20%", "", r)
    inject("V", "bribe", 0, "gold", 40, "Wanted level 4 becomes 3; dearer each time this week", "", r)
    inject("V", "guard", 0, "coins", 8, "Fights the next bounty hunter only (within 2 h); you have 2 of 2", "You have all you can hire.", r)
    for lvl = 1, 3 do
        inject("V", "hitman", lvl, "gold", lvl * 25, "A wanted level " .. lvl .. " hunter after any player", lvl == 3 and "Not enough gold." or "", r)
    end
    inject("D", 10, r, 1)
    atClerk = nearClerk and true or false
    if not win:IsShown() then win:Show() else render() end
end

end)
