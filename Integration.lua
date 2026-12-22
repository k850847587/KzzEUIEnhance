local L=select(2,...).L
local name,A=...
local K,U=A.engine,A.controls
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
function A.OpenRolls()
    if not window then
        window=CreateFrame("Frame","KzzEUIRollHistory",UIParent,"BackdropTemplate")
        window:SetSize(460,340);window:SetPoint("CENTER");window:SetFrameStrata("DIALOG")
        U.widgets.panel(window)
        local title=U.widgets.font(window,18)
        title:SetPoint("TOPLEFT",14,-14);title:SetText(L["Roll 点详情"])
        local close=CreateFrame("Button",nil,window,"UIPanelCloseButton")
        close:SetPoint("TOPRIGHT")
        local scroll=CreateFrame("ScrollFrame",nil,window,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",14,-48);scroll:SetPoint("BOTTOMRIGHT",-34,14)
        local content=CreateFrame("Frame",nil,scroll)
        content:SetWidth(402);scroll:SetScrollChild(content)
        local text=U.widgets.font(content,15)
        text:SetPoint("TOPLEFT");text:SetWidth(402);text:SetWordWrap(true)
        function window:Refresh()
            text:SetText(#history>0 and table.concat(history,"\n\n") or
                (K.db.lootRoll.results and L["本次登录暂无记录"] or L["请在掷骰详情中开启显示掷骰结果"]))
            content:SetHeight(math.max(24,text:GetStringHeight()+10))
        end
        table.insert(UISpecialFrames,"KzzEUIRollHistory")
    end
    window:Show();window:Refresh()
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

function U:BuildEaseOptions(p)
    for _,entry in ipairs({{"lootUnderMouse",L["拾取窗口跟随鼠标"]},{"instantQuestText",L["任务文本立即显示"]}}) do
        local key=entry[1]
        self:Check(p,entry[2],function() return K.CVars:Get(key)=="1" end,
            function(on) K.CVars:Set(key,on and "1" or "0") end)
    end
    self:Section(p,L["游戏设置"])
    local g=K.GameSettings
    local db=g:Profile()
    self:Check(p,L["关闭插件性能分析"],function() return db.disableAddonProfiler end,
        function(on) db.disableAddonProfiler=on;if on then g:DisableProfiler() end end,
        L["登录时尝试关闭。战斗中推迟到脱战，取消勾选不会重新开启分析。"])
    self:Check(p,L["关闭时提示"],function() return db.notifyAddonProfiler end,
        function(on) db.notifyAddonProfiler=on end)
    if not g:Enabled() then self:Paragraph(p,L["请先在工具箱中启用游戏设置。"]) end
end
function U:BuildCooldowns(p)
    self:Section(p,L["其他提醒"])
    self:Section(p,L["专业冷却提醒"])
    local db=K.db.professionCooldowns
    for _,entry in ipairs({{"arcanite",L["转化奥金"],L["炼金达到 275 且已学配方时提醒。"]},
        {"saltShaker",L["筛盐器"],L["制皮达到 250 时提醒，背包缺少筛盐器时标记缺。"]}}) do
        local key=entry[1]
        self:Check(p,entry[2],function() return db[key] end,
            function(on) db[key]=on;K.ProfessionCooldowns:Apply() end,entry[3])
    end
end
function U:BuildIcons(p)
    local db=A.IconSettings()
    self:Check(p,L["显示图标"],function() return db.show end,function(v) db.show=v;A.DrawProfession() end)
    self:Range(p,L["图标大小"],function() return db.size end,function(v) db.size=v;A.DrawProfession() end,16,100)
end
local groups={
    {"Chat",L["聊天增强"],{L["聊天输入"],"ChatInput"},{L["聊天快捷条"],"ChatBar"},{L["频道选择"],"Channels"},{L["自动喊话"],"ChatShout"}},
    {"Character",L["属性面板"],{L["属性面板"],"CharacterPanel"}},
    {"Ease",L["易用性"],{L["游戏设置"],"EaseOptions"}},
    {"Shortcuts",L["快捷按钮"],{L["快捷按钮"],"Shortcuts"}},
    {"Latency",L["延迟容限"],{L["施法延迟容限"],"Latency"},{L["各职业设置"],"Classes"}},
    {"Roll",L["掷骰详情"],{L["掷骰详情"],"LootRoll"}},
    {"Reminders",L["专业提醒"],{L["其他提醒"],"Cooldowns"},{L["图标设置"],"Icons"}},
}
function A.AddPages(modules)
    for _,group in ipairs(groups) do
        local pages,builders,cache={},{},{}
        for i=3,#group do
            local entry=group[i]
            pages[#pages+1]=entry[1];builders[entry[1]]=U["Build"..entry[2]]
        end
        modules[#modules+1]={key=group[1],title=group[2],pages=pages,searchPrebuild=false,
            buildPage=function(page,parent,y)
                if not K.db then return 0 end
                page=builders[page] and page or pages[1]
                local p=cache[page]
                if not p then
                    p=CreateFrame("Frame",nil,parent)
                    cache[page]=p;p.cursor=8;p:SetWidth(680)
                    builders[page](U,p)
                    p:SetHeight(p.cursor+16)
                    p:SetScript("OnShow",function()
                        if p.rows then U:UpdateChannels(p) end
                        U:Refresh()
                    end)
                end
                p:SetParent(parent);p:ClearAllPoints();p:SetPoint("TOPLEFT",0,y)
                p:Show();U:Refresh()
                return math.abs(y)+p:GetHeight()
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
