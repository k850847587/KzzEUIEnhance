local L=select(2,...).L
local _,A=...
if not A.engine then return end
local K=A.engine
local U={pages={},navigation={},refreshers={},tabButtons={},selectedTabs={}}
if not A.shared then K.UI=U end
A.controls=U
local background={bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1}
local function panel(frame,r,g,b,a)
    frame:SetBackdrop(background)
    frame:SetBackdropColor(r or .035,g or .037,b or .048,a or .98)
    frame:SetBackdropBorderColor(.09,.11,.14,1)
end
local function font(parent,size,color)
    local label=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    local path=GameFontNormal:GetFont()
    label:SetFont(path,size or 15,"")
    label:SetTextColor(unpack(color or {.94,.95,.97}))
    label:SetJustifyH("LEFT")
    return label
end
local function hint(frame,text)
    frame:HookScript("OnEnter",function(owner)
        GameTooltip:SetOwner(owner,"ANCHOR_RIGHT")
        GameTooltip:AddLine(text,1,1,1,true);GameTooltip:Show()
    end)
    frame:HookScript("OnLeave",function() GameTooltip:Hide() end)
end
local function wheel(owner,delta)
    local current=owner
    while current do
        if current.kzzScroll then current:Wheel(delta);return end
        current=current:GetParent()
    end
end
local function scrollableControl(control)
    control:EnableMouseWheel(false)
end
local function paint(b)
    local active=b.selected
    local opacity=b.backgroundAlpha or 1
    if active then b:SetBackdropColor(.075,.17,.23,opacity);b:SetBackdropBorderColor(.18,.47,.6,opacity)
    elseif b.hovered then b:SetBackdropColor(.09,.14,.19,opacity);b:SetBackdropBorderColor(.22,.36,.44,opacity)
    else b:SetBackdropColor(.055,.073,.095,opacity);b:SetBackdropBorderColor(.13,.18,.23,opacity) end
    if b.indicator then b.indicator:SetShown(active and true or false);b.indicator:SetAlpha(opacity) end
end
local function button(parent,text,width,callback)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:EnableMouse(true)
    b:SetSize(width or 130,30);panel(b,.085,.105,.135,1)
    b.label=font(b,14);b.label:SetPoint("CENTER");b.label:SetText(text)
    b.indicator=b:CreateTexture(nil,"OVERLAY");b.indicator:SetColorTexture(.38,.77,1,1)
    b.indicator:SetPoint("BOTTOMLEFT",1,1);b.indicator:SetPoint("BOTTOMRIGHT",-1,1);b.indicator:SetHeight(2);b.indicator:Hide()
    b:SetScript("OnEnter",function() b.hovered=true;paint(b) end)
    b:SetScript("OnLeave",function() b.hovered=false;paint(b) end)
    b:SetScript("OnClick",callback)
    scrollableControl(b);paint(b)
    return b
end
local function checkbox(parent,text,get,set,width,isolated)
    local b=CreateFrame("CheckButton",nil,parent,"BackdropTemplate")
    b:EnableMouse(true)
    b:SetSize(20,20);panel(b,.035,.052,.067,1)
    b.mark=b:CreateTexture(nil,"OVERLAY");b.mark:SetColorTexture(.38,.77,1,1)
    b.mark:SetPoint("TOPLEFT",5,-5);b.mark:SetPoint("BOTTOMRIGHT",-5,5)
    b.label=font(b,14);b.label:SetPoint("LEFT",b,"RIGHT",8,0)
    b.label:SetWidth(width or 260)
    b:SetHitRectInsets(0,-(width or 260),0,0)
    b.refresh=function()
        b.sync=true;b:SetChecked(get() and true or false);b.mark:SetShown(b:GetChecked());b.sync=false
    end
    b:SetScript("OnClick",function()
        if not b.sync then b.mark:SetShown(b:GetChecked());set(b:GetChecked() and true or false) end
    end)
    b:SetScript("OnEnter",function() b:SetBackdropBorderColor(.3,.65,.8,1) end)
    b:SetScript("OnLeave",function() b:SetBackdropBorderColor(.13,.18,.23,1) end)
    scrollableControl(b)
    b.label:SetText(text);b.refresh()
    if not isolated then U.refreshers[#U.refreshers+1]=b.refresh end
    return b
end
-- Match the slider and value field used by the macro page's DualRow.
local E=EllesmereUI
function A.StyleInput(box)
    if box.kzzEUIInput then return end
    box.kzzEUIInput=true
    if box.SetBackdrop then box:SetBackdrop(nil) end
    local bg=box:CreateTexture(nil,"BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(E.SL_INPUT_R,E.SL_INPUT_G,E.SL_INPUT_B,math.min(1,E.SL_INPUT_A+E.MW_INPUT_ALPHA_BOOST))
    E.MakeRoundedBorder(box,E.BORDER_R,E.BORDER_G,E.BORDER_B,E.SL_INPUT_BRD_A,bg)
    box:SetFont(E.EXPRESSWAY,13,"")
    local function dim()
        box:SetTextColor(E.TEXT_DIM_R,E.TEXT_DIM_G,E.TEXT_DIM_B,E.TEXT_DIM_A)
    end
    dim()
    box:HookScript("OnEditFocusGained",function() box:SetTextColor(1,1,1,1) end)
    box:HookScript("OnEditFocusLost",dim)
end

local function slider(parent,label,get,set,lo,hi,step,width)
    local holder=CreateFrame("Frame",nil,parent)
    holder:SetSize(width,54)
    local title=font(holder,14)
    title:SetFont(E.EXPRESSWAY,14,"")
    title:SetPoint("TOPLEFT");title:SetText(label)
    title:SetWidth(width-2);title:SetWordWrap(false)
    local track,box,refresh,thumb=E.BuildSliderCore(holder,width-62,4,14,40,26,13,
        E.SL_INPUT_A,lo,hi,step,get,set,true)
    box:SetPoint("BOTTOMRIGHT",holder,"BOTTOMRIGHT",0,2)
    track:SetPoint("RIGHT",box,"LEFT",-12,0)
    function holder:SetAvailable(on)
        if not on and box:HasFocus() then box:ClearFocus() end
        thumb._sliderDisabled=not on
        box:EnableMouse(on)
        self:SetAlpha(on and 1 or .3)
    end
    U.refreshers[#U.refreshers+1]=function()
        if not box:HasFocus() then refresh() end
    end
    return holder
end
local function scrollFrame(parent)
    -- Keep the client's native hit testing, paging and dragging; replace its art.
    local f=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate")
    f.kzzScroll=true;f:EnableMouse(true)
    local bar=f.ScrollBar
    local thumb=bar:GetThumbTexture()
    for _,region in ipairs({bar:GetRegions()}) do
        if region~=thumb and region:IsObjectType("Texture") then region:SetAlpha(0) end
    end
    thumb:SetTexture("Interface\\Buttons\\WHITE8X8");thumb:SetVertexColor(.28,.6,.74,1)
    local track=CreateFrame("Frame",nil,bar,"BackdropTemplate")
    track:SetAllPoints();track:SetFrameLevel(math.max(0,bar:GetFrameLevel()-1));track:EnableMouse(false)
    panel(track,.025,.038,.05,1)
    local up,down=bar:GetChildren()
    local function skinArrow(arrow,text)
        for _,region in ipairs({arrow:GetRegions()}) do
            if region:IsObjectType("Texture") then region:SetAlpha(0) end
        end
        local bg=CreateFrame("Frame",nil,arrow,"BackdropTemplate")
        bg:SetAllPoints();bg:EnableMouse(false);panel(bg,.055,.073,.095,1)
        bg.text=font(bg,10);bg.text:SetPoint("CENTER");bg.text:SetText(text)
        hooksecurefunc(arrow,"Enable",function() bg:SetAlpha(1) end)
        hooksecurefunc(arrow,"Disable",function() bg:SetAlpha(.4) end)
        arrow:HookScript("OnEnter",function() bg:SetBackdropBorderColor(.3,.65,.8,1) end)
        arrow:HookScript("OnLeave",function() bg:SetBackdropBorderColor(.13,.18,.23,1) end)
    end
    skinArrow(up,"▲");skinArrow(down,"▼")
    function f:SyncScrollBar()
        if self.syncing then return end
        self.syncing=true
        local range=math.max(0,self:GetVerticalScrollRange())
        local current=K.Clamp(self:GetVerticalScroll(),0,range)
        if self:GetVerticalScroll()~=current then self:SetVerticalScroll(current) end
        bar:SetMinMaxValues(0,math.max(1,range));bar:SetValue(current)
        local height=math.max(24,bar:GetHeight()-36)
        local visible=math.max(1,self:GetHeight())
        thumb:SetSize(8,math.max(24,math.min(height,height*visible/(visible+range))))
        if range>0 and current>0 then up:Enable() else up:Disable() end
        if range>0 and current<range then down:Enable() else down:Disable() end
        bar:SetShown(range>0)
        self.syncing=false
    end
    function f:Wheel(delta)
        self:SetVerticalScroll(K.Clamp(self:GetVerticalScroll()-delta*48,0,self:GetVerticalScrollRange()))
        self:SyncScrollBar()
    end
    f.rail,f.bar=bar,bar
    f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",function(_,delta) f:Wheel(delta) end)
    f:HookScript("OnScrollRangeChanged",function() f:SyncScrollBar() end)
    f:HookScript("OnVerticalScroll",function() f:SyncScrollBar() end)
    f:HookScript("OnSizeChanged",function() f:SyncScrollBar() end)
    f:HookScript("OnShow",function() f:SyncScrollBar() end)
    scrollableControl(bar)
    up:SetScript("OnMouseWheel",function(_,delta) f:Wheel(delta) end)
    down:SetScript("OnMouseWheel",function(_,delta) f:Wheel(delta) end)
    bar:SetScript("OnMouseWheel",function(_,delta) f:Wheel(delta) end)
    return f
end
local function dropdown(parent,entries,get,set,width,name)
    width=width or 340
    local b=button(parent,"",width,function() end)
    b.label:ClearAllPoints();b.label:SetPoint("LEFT",10,0);b.label:SetWidth(width-40);b.label:SetWordWrap(false)
    local arrow=font(b,11);arrow:SetText("▼");arrow:SetPoint("RIGHT",-10,0)
    U.dropdownSerial=(U.dropdownSerial or 0)+1
    local popupName=name.."_"..U.dropdownSerial
    local popup=CreateFrame("Frame",popupName,UIParent,"BackdropTemplate")
    b.popup=popup;popup.rows={};popup:Hide();panel(popup)
    popup:SetFrameStrata("FULLSCREEN_DIALOG");popup:SetToplevel(true);popup:SetClampedToScreen(true);popup:EnableMouse(true)
    local scroll=scrollFrame(popup);scroll:SetPoint("TOPLEFT",4,-4);scroll:SetPoint("BOTTOMRIGHT",-23,4)
    local content=CreateFrame("Frame",nil,scroll);content:SetSize(width-30,1);scroll:SetScrollChild(content)
    popup.scroll,popup.content=scroll,content
    local function render()
        local list=entries();local selected=get()
        popup:SetSize(width,math.max(1,math.min(#list,7))*28+8)
        content:SetSize(width-30,math.max(1,#list*28))
        for i,entry in ipairs(list) do
            local row=popup.rows[i]
            if not row then
                row=button(content,"",width-32,function() end);popup.rows[i]=row
                row:SetHeight(26);row:SetPoint("TOPLEFT",0,-(i-1)*28)
                row.label:ClearAllPoints();row.label:SetPoint("LEFT",8,0);row.label:SetWidth(width-50);row.label:SetWordWrap(false)
                row:SetScript("OnClick",function() popup:Hide();set(row.value);U:Refresh() end)
            end
            row.value=entry.value;row.label:SetText(entry.label);row.selected=entry.value==selected;paint(row);row:Show()
        end
        for i=#list+1,#popup.rows do popup.rows[i]:Hide() end
        scroll:SyncScrollBar()
    end
    b.refresh=function()
        local value,label=get()
        if not label then for _,entry in ipairs(entries()) do if entry.value==value then label=entry.label;break end end end
        b.label:SetText(label or L["请选择"])
        if popup:IsShown() then render() end
    end
    b:SetScript("OnClick",function()
        if popup:IsShown() then popup:Hide();return end
        if U.openDropdown then U.openDropdown:Hide() end
        render();popup:ClearAllPoints();popup:SetPoint("TOPLEFT",b,"BOTTOMLEFT",0,-2)
        U.openDropdown=popup;popup:Show();scroll:SetVerticalScroll(0)
    end)
    popup:SetScript("OnShow",function() popup:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    popup:SetScript("OnHide",function() popup:UnregisterAllEvents();if U.openDropdown==popup then U.openDropdown=nil end end)
    popup:SetScript("OnEvent",function()
        if not K.IsMouseOver(b) and not K.IsMouseOver(popup) then popup:Hide() end
    end)
    b:HookScript("OnHide",function() popup:Hide() end)
    if UISpecialFrames then table.insert(UISpecialFrames,popupName) end
    b.refresh();U.refreshers[#U.refreshers+1]=b.refresh
    return b
end
U.widgets={panel=panel,font=font,button=button,checkbox=checkbox,slider=slider,dropdown=dropdown,
    scrollFrame=scrollFrame,paint=paint}
function U:Section(parent,title)
    local y=parent.cursor or 0
    local label=font(parent,18,{.38,.77,1});label:SetPoint("TOPLEFT",10,-y);label:SetText(title)
    parent.cursor=y+34
end
function U:Paragraph(parent,text,height)
    local label=font(parent,14,{.66,.7,.76})
    label:SetPoint("TOPLEFT",10,-parent.cursor);label:SetWidth(650)
    label:SetWordWrap(true);label:SetText(text)
    local actual=label:GetStringHeight()
    parent.cursor=parent.cursor+math.max(height or 0,actual)+18
    return label
end
function U:Check(parent,text,get,set,description)
    local y=parent.cursor
    local b=checkbox(parent,text,get,set,610);b:SetPoint("TOPLEFT",8,-y)
    parent.cursor=y+38
    if description then hint(b,description) end
    return b
end
function U:Range(parent,text,get,set,lo,hi,width)
    local s=slider(parent,text,get,set,lo,hi,1,width or 420)
    s:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+70
    return s
end
function U:Choice(parent,title,choices,get,set)
    local label=font(parent,14);label:SetPoint("TOPLEFT",12,-parent.cursor)
    label:SetWidth(646);label:SetWordWrap(false);label:SetText(title)
    parent.cursor=parent.cursor+32
    local width=math.min(150,math.floor((646-(#choices-1)*10)/#choices))
    for i,choice in ipairs(choices) do
        local control=button(parent,choice.name,width,function() set(choice.key);U:Refresh() end)
        control:SetPoint("TOPLEFT",12+(i-1)*(width+10),-parent.cursor)
        self.refreshers[#self.refreshers+1]=function() control.selected=get()==choice.key;paint(control) end
    end
    parent.cursor=parent.cursor+44
end
local function changed()
    K.Chat:Apply();U:Refresh()
end
local function field(tableName,key)
    return function() return K.db[tableName][key] end,
        function(value) K.db[tableName][key]=value;changed() end
end
function U:BuildChatInput(parent)
    self:Section(parent,L["聊天输入"])
    self:Check(parent,L["启用聊天增强"],field("chat","enabled"))
    local getArrows,setArrows=field("chat","altArrows")
    self:Check(parent,L["免 Alt 移动光标／上下查看输入记录"],getArrows,setArrows,
        L["普通聊天使用免 Alt 历史；斜杠命令请用原生 Alt＋上下键历史。"])
    self:Check(parent,L["Tab 切频道，Shift＋Tab 反向切换"],field("chat","tab"))
    self:Check(parent,L["记住上一次发言频道（频道粘连）"],field("chat","sticky"))
    local getBigfoot,setBigfoot=field("chat","autoBigfoot")
    self:Check(parent,L["自动加入大脚频道"],getBigfoot,setBigfoot,
        L["启用后自动加入“大脚世界频道”。关闭只停止自动加入，不会退出已加入的频道。"])
end
function U:BuildChatBar(parent)
    self:Section(parent,L["聊天快捷条"])
    self:Check(parent,L["显示聊天快捷条"],field("chat","quickBar"))
    self:Paragraph(parent,L["频道顺序在「频道选择」里调整。点击骰子查看 Roll 点详情。"])
    self:Paragraph(parent,L["通过 EUI 编辑模式移动聊天快捷条。"])
    self:Range(parent,L["快捷条字号"],function() return K.db.chat.barFontSize end,function(v) K.db.chat.barFontSize=v;K.Chat:RefreshBar() end,12,30)
    self:Range(parent,L["按钮宽度"],function() return K.db.chat.buttonSize end,function(v) K.db.chat.buttonSize=v;K.Chat:RefreshBar() end,18,40)
    self:Range(parent,L["文字间距"],function() return K.db.chat.barSpacing end,function(v) K.db.chat.barSpacing=v;K.Chat:RefreshBar() end,-8,15)
end
function U:BuildChatShout(parent)
    self:Paragraph(parent,L["填写喊话内容，选择综合、交易、寻求组队或大脚世界频道。启用聊天快捷条后，左键「喊话」可单发。"])
    local control=button(parent,L["编辑喊话"],158,function(owner) K.Shout:Open(owner) end)
    control:SetPoint("TOPLEFT",12,-parent.cursor)
    control:HookScript("OnHide",function(owner)
        local shout=K.Shout
        if shout and shout.anchor==owner and shout.window then shout.window:Hide() end
    end)
    parent.cursor=parent.cursor+46
end
function U:BuildChannels(parent)
    self:Section(parent,L["频道选择"])
    self:Paragraph(parent,L["勾选要显示的快捷字，用右侧箭头调整顺序；“宏”也能排序。公共频道使用当前已加入的编号，换地图后无需重设。"])
    parent.rows={};parent.rowTop=parent.cursor
    parent.note=font(parent,14,{.66,.7,.76});parent.note:SetWidth(650);parent.note:SetWordWrap(true)
    parent.note:SetText(L["未加入或不在对应队伍时，点击只提示当前不可用。“世”对应大脚世界频道／世界频道；公共频道共用粘连设置。私聊和 / 命令保留 Tab 补全。"])
    self:UpdateChannels(parent)
end
function U:UpdateChannels(parent)
    for _,row in pairs(parent.rows) do row:Hide() end
    parent.cursor=parent.rowTop
    local entries=K.Chat:QuickEntries()
    for index,entry in ipairs(entries) do
        local y=parent.cursor
        local row=parent.rows[entry.key]
        if not row then
            row=CreateFrame("Frame",nil,parent);row:SetSize(650,32)
            row.name=font(row,14);row.name:SetPoint("TOPLEFT",0,-3);row.name:SetWidth(155)
            row.quick=checkbox(row,L["快捷条"],function() return K.db.chat.quickChannels[entry.key]~=false end,
                function(v) K.db.chat.quickChannels[entry.key]=v;changed() end,84)
            row.quick:SetPoint("TOPLEFT",165,0)
            row.tab=checkbox(row,"Tab",function() return K.db.chat.tabChannels[entry.key] end,
                function(v) K.db.chat.tabChannels[entry.key]=v;changed() end,68)
            row.tab:SetPoint("TOPLEFT",283,0)
            local stickyKey=entry.type or entry.key
            row.sticky=checkbox(row,L["粘连"],function() return K.db.chat.stickyChannels[stickyKey] end,
                function(v) K.db.chat.stickyChannels[stickyKey]=v;changed() end,95)
            row.sticky:SetPoint("TOPLEFT",377,0)
            row.up=button(row,"↑",32,function() K.Chat:MoveQuick(entry.key,-1);U:UpdateChannels(parent) end)
            row.up:SetPoint("TOPLEFT",520,4);hint(row.up,L["在快捷条中向前移一位"])
            row.down=button(row,"↓",32,function() K.Chat:MoveQuick(entry.key,1);U:UpdateChannels(parent) end)
            row.down:SetPoint("TOPLEFT",560,4);hint(row.down,L["在快捷条中向后移一位"])
            parent.rows[entry.key]=row
        end
        row:ClearAllPoints();row:SetPoint("TOPLEFT",12,-y);row:Show()
        row.name:SetText(L[entry.label].." · "..L[entry.name])
        row.tab:SetShown(not entry.macro);row.sticky:SetShown(not entry.macro)
        if index>1 then row.up:Enable() else row.up:Disable() end
        if index<#entries then row.down:Enable() else row.down:Disable() end
        row.quick.refresh();row.tab.refresh();row.sticky.refresh()
        parent.cursor=y+38
    end
    parent.note:ClearAllPoints();parent.note:SetPoint("TOPLEFT",12,-parent.cursor-12)
    parent.cursor=parent.cursor+parent.note:GetStringHeight()+42
    parent:SetHeight(parent.cursor+15)
end
function U:BuildCharacterPanel(parent)
    self:Section(parent,L["装备展示"])
    if not K.EquipmentPanel then self:Paragraph(parent,L["请完整退出游戏后重新进入，再打开此页面。"]);return end
    local function apply() K.EquipmentPanel:Apply() end
    self:Check(parent,L["显示角色装备展示"],function() return K.db.equipmentPanel.enabled end,
        function(v) K.db.equipmentPanel.enabled=v;apply() end)
    self:Paragraph(parent,L["贴在人物或观察窗口右侧；观察时，对方装备右边并排显示自己的装备。高度和背景跟随对应窗口。"])
    self:Range(parent,L["面板宽度"],function() return K.db.equipmentPanel.width end,
        function(v) K.db.equipmentPanel.width=v;apply() end,240,520)
    self:Range(parent,L["文字大小"],function() return K.db.equipmentPanel.fontSize end,
        function(v) K.db.equipmentPanel.fontSize=v;apply() end,10,18)
    self:Check(parent,L["显示附魔图标"],function() return K.db.equipmentPanel.enchants end,
        function(v) K.db.equipmentPanel.enchants=v;apply() end)
    self:Check(parent,L["显示装备来源"],function() return K.db.equipmentPanel.sources end,
        function(v) K.db.equipmentPanel.sources=v;apply() end)
    self:Section(parent,L["未知附魔"])
    self:Paragraph(parent,L["未收录的附魔使用齿轮图标，保留实际效果和 ID。下方记录可选中复制。"])
    local scroll=scrollFrame(parent);scroll:SetPoint("TOPLEFT",12,-parent.cursor);scroll:SetSize(630,140)
    local box=CreateFrame("EditBox",nil,scroll)
    box:SetWidth(596);box:SetTextInsets(8,8,6,6)
    box:SetMultiLine(true);box:SetAutoFocus(false);scroll:SetScrollChild(box)
    box:SetScript("OnEscapePressed",function(owner) owner:ClearFocus() end)
    box:SetScript("OnEditFocusGained",function(owner) owner.editing=true;owner:HighlightText() end)
    box:SetScript("OnEditFocusLost",function(owner) owner.editing=false end)
    A.StyleInput(box)
    box:EnableMouseWheel(true);box:SetScript("OnMouseWheel",function(_,delta) scroll:Wheel(delta) end)
    self.refreshers[#self.refreshers+1]=function()
        if box.editing then return end
        local value=K.EquipmentInfo:UnknownText()
        box:SetText(value)
        local _,breaks=value:gsub("\n","")
        local lines=box.GetNumLines and box:GetNumLines() or breaks+1
        box:SetHeight(math.max(125,lines*18+12))
        scroll:SyncScrollBar()
    end
    parent.cursor=parent.cursor+154
end
function U:BuildShortcuts(parent)
    self:Section(parent,L["快捷按钮"])
    self:Check(parent,L["启用快捷按钮"],function() return K.db.shortcuts.enabled end,
        function(v) K.db.shortcuts.enabled=v;K.Shortcuts:Apply() end)
    self:Paragraph(parent,L["集结号左键优先打开荔枝组队，其次打开集合石。右键打开官方队伍查找器。副本手册左键打开手册，右键开关 Polestar。"])
    for _,entry in ipairs({{key="meeting",name=L["显示集结号"]},{key="journal",name=L["显示副本手册"]}}) do
        self:Check(parent,entry.name,function() return K.db.shortcuts[entry.key] end,
            function(v) K.db.shortcuts[entry.key]=v;K.Shortcuts:Apply() end)
    end
    self:Range(parent,L["按钮字号"],function() return K.db.shortcuts.fontSize end,
        function(v) K.db.shortcuts.fontSize=v;K.Shortcuts:Apply() end,10,24)
    self:Range(parent,L["按钮间隔"],function() return K.db.shortcuts.spacing end,
        function(v) K.db.shortcuts.spacing=v;K.Shortcuts:Apply() end,0,60)
    local reset=button(parent,L["重置快捷按钮位置"],190,function() K.Shortcuts:ResetPosition() end)
    reset:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
end
function U:BuildLootRoll(parent)
    local roll,results=K.LootRoll,K.LootRollResults
    local db=K.db.lootRoll
    self:Check(parent,L["显示掷骰结果"],function() return db.results end,
        function(value) db.results=value;roll:Apply() end,
        L["查看队友选择、点数和获胜者。悬停时暂停关闭计时。"])
    self:Range(parent,L["结果停留时间（秒）"],function() return db.resultDuration end,
        function(value) db.resultDuration=value end,1,15)
    local preview=button(parent,L["预览结果"],130,function() results:Preview() end)
    preview:SetPoint("TOPLEFT",12,-parent.cursor)
    local reset=button(parent,L["重置结果位置"],152,function() results:ResetPosition() end)
    reset:SetPoint("LEFT",preview,"RIGHT",10,0)
    parent.cursor=parent.cursor+46
    for _,setting in ipairs({{"width",L["窗口宽度"],250,500},{"fontSize",L["文字大小"],12,18},
        {"backgroundTransparency",L["背景透明度（%）"],0,100}}) do
        local key=setting[1]
        self:Range(parent,setting[2],function() return db[key] end,
            function(value) db[key]=value;results:Apply() end,setting[3],setting[4])
    end
end
function U:BuildLatency(parent)
    self:Section(parent,L["施法延迟容限"])
    self:Paragraph(parent,L["控制技能队列窗口 SpellQueueWindow。数值范围 10～400 毫秒，客户端通常默认 400。这里只设置施法队列，不修改实际网络延迟。"])
    self:Check(parent,L["保存并应用延迟容限"],function() return K.db.latency.managed end,
        function(v) K.db.latency.managed=v;K.Latency:Apply();U:Refresh() end)
    self:Check(parent,L["按登录时职业／天赋选择"],function() return K.db.latency.dynamic end,
        function(v) K.db.latency.dynamic=v;K.Latency:Apply();U:Refresh() end)
    local global=self:Range(parent,L["通用值（毫秒）"],function() return K.db.latency.manual end,
        function(v) K.db.latency.manual=v;K.Latency:Apply() end,10,400)
    self.refreshers[#self.refreshers+1]=function() global:SetAvailable(K.db.latency.managed and not K.db.latency.dynamic) end
    local network=button(parent,L["填入世界延迟＋150"],190,function()
        K.db.latency.manual=K.Latency:FromNetwork();K.Latency:Apply();U:Refresh()
    end)
    network:SetPoint("TOPLEFT",12,-parent.cursor);parent.cursor=parent.cursor+46
    local status=self:Paragraph(parent,"",24)
    self.refreshers[#self.refreshers+1]=function()
        local actual=K.CVars:Get("SpellQueueWindow") or L["不可读取"]
        status:SetText(L["客户端当前值："]..actual.." ms　"..(K.Latency.treeName and (L["当前天赋："]..L[K.Latency.treeName]) or ""))
    end
end
function U:BuildClasses(parent)
    self:Section(parent,L["各职业设置"])
    self:Paragraph(parent,L["每个职业可选“通用”或“天赋”。只在角色登录时自动选择并应用；识别不到主要天赋时采用职业通用值。手动修改时即时生效。"])
    K.Latency:Detect()
    for _,cl in ipairs(K.Latency.classes) do
        local settings=K.Latency:ClassSettings(cl.id)
        local y=parent.cursor
        local label=font(parent,16);label:SetPoint("TOPLEFT",12,-y-6);label:SetText(L[cl.name])
        local mode=button(parent,settings.mode=="talent" and L["天赋"] or L["通用"],88,function()
            settings.mode=settings.mode=="talent" and "general" or "talent"
            K.Latency:Apply();U:Refresh()
        end)
        mode:SetPoint("TOPLEFT",120,-y)
        local names=cl.id==K.Latency.classID and #K.Latency.treeNames>0 and K.Latency.treeNames or cl.trees
        local talentControls={}
        for i=1,#names do
            local width=math.min(200,620/math.max(3,#names))
            local control=slider(parent,L[names[i]],function() return settings.talents[i] or settings.general end,
                function(v) settings.talents[i]=v;K.Latency:Apply() end,10,400,1,width-12)
            control:SetPoint("TOPLEFT",12+(i-1)*width,-y-44)
            talentControls[#talentControls+1]=control
        end
        local general=slider(parent,L["该职业通用值"],function() return settings.general end,
                function(v) settings.general=v;K.Latency:Apply() end,10,400,1,420)
        general:SetPoint("TOPLEFT",12,-y-44)
        self.refreshers[#self.refreshers+1]=function()
            mode.label:SetText(settings.mode=="talent" and L["天赋"] or L["通用"])
            general:SetShown(settings.mode~="talent")
            for _,control in ipairs(talentControls) do control:SetShown(settings.mode=="talent") end
        end
        parent.cursor=y+120
    end
end
function U:Refresh()
    if self.refreshing then return end
    self.refreshing=true
    for _,refresh in ipairs(self.refreshers) do refresh() end
    self.refreshing=false
end
