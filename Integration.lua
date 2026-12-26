local L=select(2,...).L
local name,A=...
local K,U=A.engine,A.controls
local E=EllesmereUI
if not K or A.integrated then return end
A.integrated=true

-- Keep one owner for events, secure hooks and widgets when both addons load.
if A.shared then
    K:On("PLAYER_LOGOUT",A,function()
        if not K.db then return end
        KzzEUIEnhanceDB=KzzEUIEnhanceDB or {}
        for _,key in ipairs({"chat","shout","shortcuts","equipmentPanel",
            "professionCooldowns","gatheringTracking","latency","lootRoll","lootRollResults","equipmentSets","cvars","schema"}) do
            KzzEUIEnhanceDB[key]=K.Copy(K.db[key])
        end
    end)
end

local history,window={},nil
local function record(line)
    table.insert(history,1,line)
    history[101]=nil
    if window and window:IsShown() then window:Refresh() end
end
local function rollPattern(format)
    if type(format)~="string" then return end
    return "^"..format:gsub("%%%d+%$","%%"):gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1")
        :gsub("%%s","().+()"):gsub("%%d","%%d+").."$"
end

local function plainString(value)
    return K.Plain(value) and type(value) == "string" and value ~= "" and value or nil
end

local function realmKey(realm)
    return plainString(realm) and realm:gsub("[%s%-]", ""):lower() or nil
end

local function rosterClass(identity)
    if not UnitFullName then return end
    local name, realm = identity:match("^([^%-]+)%-(.+)$")
    name = (name or identity):lower()
    realm = realmKey(realm)
    local ownRealm = realmKey(GetNormalizedRealmName and GetNormalizedRealmName())
    local matches, class = 0, nil

    local function consider(unit)
        if unit ~= "player" and UnitIsUnit then
            local isPlayer = UnitIsUnit(unit, "player")
            if K.Plain(isPlayer) and isPlayer == true then return end
        end
        local char, server = UnitFullName(unit)
        if not plainString(char) or char:lower() ~= name then return end
        local serverKey
        if K.Plain(server) then
            serverKey = realmKey(server)
            if server == "" or unit == "player" and not serverKey then serverKey = ownRealm end
        end
        if realm and serverKey and serverKey ~= realm then return end
        matches = matches + 1
        -- A short name from another realm needs its realm to identify the
        -- roller, even when the current roster contains just one such name.
        if realm and serverKey == realm or not realm and (unit == "player" or serverKey and serverKey == ownRealm) then
            class = select(2, UnitClass(unit))
        end
    end

    consider("player")
    if IsInRaid() then
        for i = 1, K.Clamp(GetNumGroupMembers(), 0, 40) do consider("raid" .. i) end
    elseif IsInGroup() then
        for i = 1, 4 do consider("party" .. i) end
    end
    if matches == 1 then return class end
end

local function classColor(token)
    if not plainString(token) then return end
    local upper = token:upper()
    local color = (E.GetRawClassColor and E.GetRawClassColor(upper)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[upper])
    if not color and E.ClassTokenFromLocalized then
        local class = E.ClassTokenFromLocalized(token)
        if class then
            color = (E.GetRawClassColor and E.GetRawClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
        end
    end
    return color
end

local function coloredName(name, class, ambiguous)
    local plain = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", ""):gsub("|r", "")
    local identity, display = plain:match("^|Hplayer:([^:|]+)[^|]*|h(.-)|h$")
    local color = classColor(class)
    if not color and not ambiguous then color = classColor(rosterClass(identity or plain)) end
    local hex = "ffffff"
    if color then
        hex = ("%02x%02x%02x"):format(
            math.floor(K.Clamp(color.r, 0, 1) * 255 + 0.5),
            math.floor(K.Clamp(color.g, 0, 1) * 255 + 0.5),
            math.floor(K.Clamp(color.b, 0, 1) * 255 + 0.5))
    end
    return "|cff" .. hex .. (display or plain) .. "|r"
end

local pattern=rollPattern(RANDOM_ROLL_RESULT)
K:On("CHAT_MSG_SYSTEM",A,function(_,msg)
    if not (K.db and K.db.lootRoll.results and pattern and plainString(msg)) then return end
    local first, last = msg:match(pattern)
    if not first then return end
    if type(first) ~= "number" or not last then record(msg); return end
    local name = msg:sub(first, last - 1):match("^%s*(.-)%s*$")
    local tail = msg:sub(last):gsub("^%s+", "")
    if tail ~= "" then tail = " " .. tail end
    record(msg:sub(1, first - 1) .. coloredName(name) .. tail)
end)
hooksecurefunc(K.LootRollResults,"Push",function(_,result)
    if result.preview or not K.db.lootRoll.results then return end
    local rows={}
    local winnerClass, winnerMatches = nil, 0
    for _,row in ipairs(result.rows or {}) do
        local choice=({need=L["需求"],greed=L["贪婪"],pass=L["放弃"],disenchant=L["分解"],transmog=L["幻化"]})[row.choice]
        rows[#rows+1]=coloredName(row.name or "?", row.class).." "..(choice or "").." "..(row.roll or "")
        if result.winner and row.name == result.winner then
            winnerMatches = winnerMatches + 1
            winnerClass = row.class
        end
    end
    local winner = L["无人获胜"]
    if result.winner then winner = coloredName(result.winner, winnerMatches == 1 and winnerClass, winnerMatches > 1) end
    record((result.name or L["装备"]).."  "..winner.."\n"..table.concat(rows,"  "))
end)
local function placeHistory(frame)
    KzzEUIEnhanceDB = KzzEUIEnhanceDB or {}
    local pos = KzzEUIEnhanceDB.rollHistoryPosition
    frame:ClearAllPoints()
    if pos then
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", pos.x, pos.y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local function createHistory()
    local frame = CreateFrame("Frame", "KzzEUIRollHistory", UIParent)
    frame:SetSize(460, 340)
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT", -42, 0)
    header:SetHeight(38)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    local dragging
    local function stopMoving()
        if not dragging then return end
        dragging = nil
        frame:StopMovingOrSizing()
        local left, top = frame:GetLeft(), frame:GetTop()
        if left and top then
            local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
            KzzEUIEnhanceDB.rollHistoryPosition = {
                x = left * scale - UIParent:GetLeft(),
                y = top * scale - UIParent:GetTop(),
            }
            placeHistory(frame)
        end
    end
    header:SetScript("OnDragStart", function()
        dragging = true
        frame:StartMoving()
    end)
    header:SetScript("OnDragStop", stopMoving)
    frame:SetScript("OnHide", stopMoving)

    local title = E.MakeFont(header, 18)
    title:SetPoint("TOPLEFT", 14, -14)
    title:SetText(L["Roll 点详情"])
    A.StylePopup(frame, title)
    local close = A.PopupButton(frame, "×", 26, 24, function() frame:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)

    local scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", 14, -48)
    scroll:SetPoint("BOTTOMRIGHT", -28, 14)
    scroll:EnableMouse(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetWidth(418)
    scroll:SetScrollChild(content)
    local text = E.MakeFont(content, 15)
    text:SetPoint("TOPLEFT")
    text:SetWidth(418)
    text:SetWordWrap(true)

    -- The dedicated rail exposes the thumb created by EUI's scroll component.
    local rail = CreateFrame("Frame", nil, frame)
    rail:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -48)
    rail:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 14)
    rail:SetWidth(8)
    local _, scrollTo = E.AttachSmoothScrollbar(scroll, {
        child = content, trackParent = rail, width = 6, thumbMin = 24,
    })
    local track = rail:GetChildren()
    local thumb = track:GetChildren()
    local thumbTexture = thumb:GetRegions()
    local r, g, b = E.GetAccentColor()
    thumbTexture:SetColorTexture(r, g, b, 0.9)
    E.RegAccent({ type = "solid", obj = thumbTexture, a = 0.9 })
    local function wheel(_, delta)
        scroll:GetScript("OnMouseWheel")(scroll, delta)
    end
    frame:SetScript("OnMouseWheel", wheel)
    thumb:EnableMouseWheel(true)
    thumb:SetScript("OnMouseWheel", wheel)

    function frame:Refresh()
        text:SetText(#history > 0 and table.concat(history, "\n\n") or
            (K.db.lootRoll.results and L["本次登录暂无记录"] or L["请在掷骰详情中开启显示掷骰结果"]))
        content:SetHeight(math.max(scroll:GetHeight(), text:GetStringHeight() + 10))
        scroll:UpdateScrollChildRect()
        scrollTo(scroll:GetVerticalScroll())
    end
    table.insert(UISpecialFrames, "KzzEUIRollHistory")
    return frame
end

function A.OpenRolls()
    if not window then window = createHistory() end
    placeHistory(window)
    window:Show()
    window:Refresh()
end
if A.shared then
    local function bind()
        local b=K.Chat.rollButton
        if not b or b.kzzDetails then return end
        b.kzzDetails=true
        b:SetScript("OnClick",A.OpenRolls)
        b:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_TOP");GameTooltip:SetText(L["Roll 点详情"]);GameTooltip:Show()
        end)
    end
    hooksecurefunc(K.Chat,"RefreshBar",bind)
    bind()
end

local groups={
    {"Chat",L["聊天增强"],{L["聊天输入"],"ChatInput"},{L["聊天快捷条"],"ChatBar"},{L["频道选择"],"Channels"},{L["自动喊话"],"ChatShout"}},
    {"Character",L["属性面板"],{L["属性面板"],"CharacterPanel"},{L["装备管理"],"EquipmentSets"},{L["未知附魔"],"UnknownEnchants"}},
    {"Ease",L["易用性"],{L["游戏设置"],"EaseOptions"},{L["姓名板"],"Nameplates"}},
    {"Shortcuts",L["快捷按钮"],{L["快捷按钮"],"Shortcuts"}},
    {"Latency",L["延迟容限"],{L["施法延迟容限"],"Latency"},{L["各职业设置"],"Classes"}},
    {"Roll",L["掷骰详情"],{L["掷骰详情"],"LootRoll"}},
    {"Reminders",L["专业提醒"],{L["其他提醒"],"Cooldowns"},{L["图标设置"],"Icons"}},
    {"UnitFrames",L["单位框体增强"],{L["德鲁伊法力条"],"UnitFrames"}},
    {"SecondaryStats",L["次要属性显示增强"],{L["次要属性显示增强"],"SecondaryStats"}},
}
function A.AddPages(modules)
    for _,group in ipairs(groups) do
        local pages,builders={},{}
        for i=3,#group do
            local entry=group[i]
            pages[#pages+1]=entry[1];builders[entry[1]]=U["Build"..entry[2]]
        end
        modules[#modules+1]={key=group[1],title=group[2],pages=pages,
            buildPage=function(page,parent,y)
                if not K.db then return 0 end
                local build = builders[page] or builders[pages[1]]
                return math.abs(build(U, parent, y)) + 12
            end}
    end
end

-- Blizzard owns this button. EllesmereUI only changes its anchor.
local eventButton
local function hideActivity()
    local button=MinimapBackdrop and MinimapBackdrop.ExternalEventURLButton
    if not button or InCombatLockdown() then return end
    if eventButton~=button then
        eventButton=button
        button:HookScript("OnShow",hideActivity)
    end
    if button:IsShown() then button:Hide() end
end
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED"}) do
    K:On(event,hideActivity,hideActivity)
end
hideActivity()
