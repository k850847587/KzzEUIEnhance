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
            "professionCooldowns","latency","lootRoll","lootRollResults","cvars","schema"}) do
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
        :gsub("%%s",".+"):gsub("%%d","%%d+").."$"
end
local pattern=rollPattern(RANDOM_ROLL_RESULT)
K:On("CHAT_MSG_SYSTEM",A,function(_,msg)
    if K.db and K.db.lootRoll.results and K.Plain(msg) and type(msg)=="string"
        and pattern and msg:match(pattern) then record(msg) end
end)
hooksecurefunc(K.LootRollResults,"Push",function(_,result)
    if result.preview or not K.db.lootRoll.results then return end
    local rows={}
    for _,row in ipairs(result.rows or {}) do
        local choice=({need=L["需求"],greed=L["贪婪"],pass=L["放弃"],disenchant=L["分解"],transmog=L["幻化"]})[row.choice]
        rows[#rows+1]=(row.name or "?").." "..(choice or "").." "..(row.roll or "")
    end
    record((result.name or L["装备"]).."  "..(result.winner or L["无人获胜"]).."\n"..table.concat(rows,"  "))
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
    local frame = CreateFrame("Frame", "KzzEUIRollHistory", UIParent, "BackdropTemplate")
    frame:SetSize(460, 340)
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    U.widgets.panel(frame)

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT", -36, 0)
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
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT")
    close:SetScript("OnClick", function() frame:Hide() end)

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
    hooksecurefunc(K.Shout,"CreateWindow",function()
        if K.Shout.edit then A.StyleInput(K.Shout.edit) end
    end)
    if K.Shout.edit then A.StyleInput(K.Shout.edit) end
    hooksecurefunc(K.Chat,"RefreshBar",bind)
    bind()
end

local groups={
    {"Chat",L["聊天增强"],{L["聊天输入"],"ChatInput"},{L["聊天快捷条"],"ChatBar"},{L["频道选择"],"Channels"},{L["自动喊话"],"ChatShout"}},
    {"Character",L["属性面板"],{L["属性面板"],"CharacterPanel"},{L["未知附魔"],"UnknownEnchants"}},
    {"Ease",L["易用性"],{L["游戏设置"],"EaseOptions"},{L["插件性能分析"],"Profiler"}},
    {"Shortcuts",L["快捷按钮"],{L["快捷按钮"],"Shortcuts"}},
    {"Latency",L["延迟容限"],{L["施法延迟容限"],"Latency"},{L["各职业设置"],"Classes"}},
    {"Roll",L["掷骰详情"],{L["掷骰详情"],"LootRoll"}},
    {"Reminders",L["专业提醒"],{L["其他提醒"],"Cooldowns"},{L["图标设置"],"Icons"}},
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
