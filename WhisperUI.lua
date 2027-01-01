local _,A=...
if not A.engine or A.shared then return end
local K,L=A.engine,A.L
local W=K.Whispers
local E=EllesmereUI
local backdrop={bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1}

local function panel(frame,r,g,b,alpha)
    frame:SetBackdrop(backdrop)
    frame:SetBackdropColor(r or .026,g or .029,b or .04,alpha or .98)
    frame:SetBackdropBorderColor(.09,.11,.14,1)
end
local function font(parent,size,color)
    local label=E.MakeFont(parent,size)
    label:SetJustifyH("LEFT")
    label:SetTextColor(unpack(color or {.94,.95,.97}))
    return label
end
local function paint(b)
    local a=b.backgroundAlpha or 1
    local r,g,bl=E.GetAccentColor()
    if b.selected or b.hovered then
        b:SetBackdropColor(r*.18,g*.18,bl*.18,a)
        b:SetBackdropBorderColor(r,g,bl,a)
    else
        b:SetBackdropColor(.055,.073,.095,a)
        b:SetBackdropBorderColor(.13,.18,.23,a)
    end
end
local function button(parent,text,width,callback)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:SetSize(width,30);panel(b)
    b.label=font(b,14);b.label:SetPoint("CENTER");b.label:SetText(text)
    b:SetScript("OnEnter",function() b.hovered=true;paint(b) end)
    b:SetScript("OnLeave",function() b.hovered=false;paint(b) end)
    b:SetScript("OnClick",callback);paint(b)
    return b
end
local function enabled(b,on)
    b:SetEnabled(on);b:SetAlpha(on and 1 or .45)
end
local function scrollFrame(parent)
    local scroll=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate")
    function scroll:SyncScrollBar()
        self:UpdateScrollChildRect()
        local range=self:GetVerticalScrollRange()
        if self:GetVerticalScroll()>range then self:SetVerticalScroll(range) end
    end
    return scroll
end
local function slider(parent,label,get,set,lo,hi,step,width)
    local s=CreateFrame("Slider",nil,parent,"BackdropTemplate")
    s:SetSize(width,10);s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(lo,hi);s:SetValueStep(step);s:SetObeyStepOnDrag(true)
   panel(s,.06,.07,.08,1)
    local thumb=s:CreateTexture(nil,"OVERLAY")
    thumb:SetSize(12,18);thumb:SetColorTexture(E.GetAccentColor())
    s:SetThumbTexture(thumb)
    local title=font(s,14);title:SetPoint("BOTTOMLEFT",s,"TOPLEFT",0,10);title:SetText(label)
    local value=font(s,14);value:SetPoint("BOTTOMRIGHT",s,"TOPRIGHT",0,10)
    s:SetScript("OnValueChanged",function(_,v)
        v=math.floor(v+.5)
        value:SetText(v)
        if v~=get() then set(v) end
    end)
    function s:Refresh()
        self:SetValue(get());value:SetText(get())
    end
    return s
end
local hoverJob="whisper-hover"
local function color(thread)
    if thread.kind=="BN_WHISPER" then return .22,.82,.92 end
    local c=thread.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[thread.class]
    if c then return c.r,c.g,c.b end
    return .94,.95,.97
end
function W:IsViewing(id)
    return self.window and self.window:IsShown() and self.detail and self.detail:IsShown() and self.selected==id
        and not (self.settings and self.settings:IsShown()) and not (self.copy and self.copy:IsShown())
end
function W:ApplyTransparency()
    local db=K.db.whispers
    self.contactAlpha=1-K.Clamp(db.listTransparency,0,100)/100
    self.recordAlpha=1-K.Clamp(db.recordTransparency,0,100)/100
    local function backdrop(frame,opacity)
        if frame then frame:SetBackdropColor(.026,.029,.04,opacity);frame:SetBackdropBorderColor(.09,.11,.14,opacity) end
    end
    local function fade(button,opacity)
        button.backgroundAlpha=opacity;paint(button)
    end
    backdrop(self.window,self.contactAlpha);backdrop(self.detail,self.recordAlpha)
    if self.view then
        for _,button in ipairs(self.view.mainButtons or {}) do fade(button,self.contactAlpha) end
        for _,button in ipairs(self.view.detailButtons or {}) do fade(button,self.recordAlpha) end
        for _,row in ipairs(self.view.rows) do fade(row,self.contactAlpha);fade(row.remove,self.contactAlpha) end
    end
end
function W:HideDetail()
    K:CancelAfter(hoverJob);self.hoveredRow=nil
    if self.detail then self.detail:Hide() end
    self:RefreshList()
end
function W:ScheduleDetailHide()
    self.hoveredRow=nil
    if not self.window or not self.window:IsShown() then K:CancelAfter(hoverJob);return end
    K:After(hoverJob,.2,function()
        if not W.window or not W.window:IsShown() then return end
        if W.copy and W.copy:IsShown() or W.confirm and W.confirm:IsShown() then return end
        if K.IsMouseOver(W.detail) then return end
        W:HideDetail()
    end)
end
local function hoverSurface(frame)
    frame:HookScript("OnEnter",function() K:CancelAfter(hoverJob);W.hoveredRow=nil end)
    frame:HookScript("OnLeave",function() W:ScheduleDetailHide() end)
end
function W:ShowThread(id,row)
    if not self.index[id] or not self.window or not self.window:IsShown() then return end
    K:CancelAfter(hoverJob);self.hoveredRow=row
    local force=self.selected~=id or not self.detail:IsShown()
    self.selected=id
    local x=self.window:GetCenter()
    local scale=self.window:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local left=K.Plain(x) and type(x)=="number" and x*scale>UIParent:GetWidth()/2
    self.detail:ClearAllPoints()
    self.detail:SetPoint(left and "TOPRIGHT" or "TOPLEFT",self.window,left and "TOPLEFT" or "TOPRIGHT",left and -2 or 2,0)
    self.detail:Show();self:RefreshView(force)
end
function W:Filtered()
    local rows={};local filter=(self.filter or ""):lower()
    for _,thread in ipairs(self.store and self.store.threads or {}) do
        if filter=="" or (thread.display or thread.name):lower():find(filter,1,true)
            or thread.name:lower():find(filter,1,true) or (thread.battleTag or ""):lower():find(filter,1,true) then
            rows[#rows+1]=thread
        end
    end
    return rows
end
function W:RefreshList()
    local view=self.view
    if not view or not self.window:IsShown() or self.listUpdating then return end
    self.listUpdating=true
    -- Do not move a different contact under the cursor and mark it read when a whisper arrives.
    local rows=view.filtered
    if not rows or not self.hoveredRow or not self.index[self.hoveredRow.threadID] then
        rows=self:Filtered();view.filtered=rows
    end
    view.listContent:SetHeight(math.max(1,#rows*24))
    local first=math.floor(view.listScroll:GetVerticalScroll()/24)+1
    local visible=math.ceil(view.listScroll:GetHeight()/24)+1
    local pending
    for i=1,visible do
        local index=first+i-1;local thread=rows[index]
        local row=view.rows[i]
        if thread then
            if not row then
                row=button(view.listContent,"",210,function() end);row:SetHeight(23)
                row.portrait=row:CreateTexture(nil,"ARTWORK");row.portrait:SetSize(20,20);row.portrait:SetPoint("LEFT",2,0)
                row.label:ClearAllPoints();row.label:SetPoint("LEFT",26,0);row.label:SetWidth(138);row.label:SetWordWrap(false)
                row.unread=font(row,10,{.38,.77,1});row.unread:SetPoint("RIGHT",-26,0)
                row.remove=button(row,"×",22,function() W:ShowConfirm(row.threadID) end)
                row.remove:SetHeight(21);row.remove:SetPoint("RIGHT",0,0);row.remove.label:SetTextColor(.92,.35,.35)
                row:SetScript("OnClick",function(owner) W:Reply(owner.threadID) end)
                row:HookScript("OnEnter",function(owner) W:ShowThread(owner.threadID,owner) end)
                row:HookScript("OnLeave",function() W:ScheduleDetailHide() end)
                row.remove:HookScript("OnEnter",function() W:ShowThread(row.threadID,row) end)
                row.remove:HookScript("OnLeave",function() W:ScheduleDetailHide() end)
                view.rows[i]=row
            end
            if self.hoveredRow==row and row.threadID~=thread.id then pending={id=thread.id,row=row} end
            row.backgroundAlpha=self.contactAlpha or .92;row.remove.backgroundAlpha=row.backgroundAlpha;paint(row.remove)
            row.threadID=thread.id;row.selected=thread.id==self.selected and self.detail:IsShown();paint(row)
            row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-(index-1)*24)
            row.label:SetText(thread.display or thread.name)
            if row.selected or thread.unread>0 then row.label:SetTextColor(color(thread))
            else row.label:SetTextColor(.65,.69,.73) end
            local coords=thread.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[thread.class]
            if thread.kind=="BN_WHISPER" then
                row.portrait:SetTexture("Interface\\FriendsFrame\\Battlenet-Portrait");row.portrait:SetTexCoord(0,1,0,1)
            elseif coords then
                row.portrait:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES");row.portrait:SetTexCoord(unpack(coords))
            else row.portrait:SetTexture("Interface\\ChatFrame\\UI-ChatWhisperIcon");row.portrait:SetTexCoord(0,1,0,1) end
            row.unread:SetText(thread.unread>0 and (thread.unread>99 and "99+" or thread.unread) or "")
            row:Show()
        elseif row then row:Hide() end
    end
    for i=visible+1,#view.rows do view.rows[i]:Hide() end
    view.listScroll:SyncScrollBar();self.listUpdating=false
    if pending then
        if self.viewUpdating then self.pendingHover=pending else self:ShowThread(pending.id,pending.row) end
    end
end
function W:DrawMessage(message,thread)
    self.view.messages:AddMessage(self:FormatMessage(message,thread,true))
end
function W:RefreshView(force)
    if not self.window or not self.window:IsShown() or self.viewUpdating then return end
    self.viewUpdating=true
    local view=self.view
    if not self.index[self.selected or ""] then self.selected=nil;self:HideDetail() end
    local thread=self.selected and self.index[self.selected]
    if thread then
        view.title:SetText((thread.display or thread.name)..L[" 密语记录"]);view.title:SetTextColor(color(thread))
        view.meta:SetText((thread.battleTag or thread.name).."  ·  "..#thread.messages..L[" 条"])
    else view.title:SetText(L["密语记录"]);view.title:SetTextColor(.94,.95,.97);view.meta:SetText(L["暂无密语记录"]) end
    if self.detail:IsShown() and (force or view.rendered~=self.selected) then
        view.messages:Clear();view.rendered=self.selected
        if thread then for _,message in ipairs(thread.messages) do self:DrawMessage(message,thread) end end
        view.messages:ScrollToBottom()
    end
    if thread and self:IsViewing(thread.id) then self:MarkRead(thread.id) end
    self:RefreshList()
    enabled(view.reply,thread~=nil);enabled(view.copy,thread~=nil)
    enabled(view.markAllRead,self:Unread()>0)
    self:UpdateButton()
    self.viewUpdating=false
    local pending=self.pendingHover;self.pendingHover=nil
    if pending and self.hoveredRow==pending.row then self:ShowThread(pending.id,pending.row) end
end
function W:Select(id)
    self:ShowThread(id)
end
function W:ShowConfirm(id)
    K:CancelAfter(hoverJob)
    if not self.confirm then
        local f=CreateFrame("Frame",nil,self.window,"BackdropTemplate");self.confirm=f
        f:SetSize(360,140);f:SetPoint("CENTER");f:SetClampedToScreen(true);f:SetFrameLevel(self.window:GetFrameLevel()+30);f:EnableMouse(true);panel(f)
        f.label=font(f,15);f.label:SetPoint("TOPLEFT",18,-20);f.label:SetWidth(324);f.label:SetWordWrap(true)
        local yes=button(f,L["确认删除"],140,function() local key=f.key;f:Hide();W:Delete(key) end)
        yes:SetPoint("BOTTOMLEFT",24,18)
        local no=button(f,L["取消"],140,function() f:Hide() end);no:SetPoint("BOTTOMRIGHT",-24,18)
        f.accept=yes
        f:SetScript("OnHide",function()
            if W.window:IsShown() and W.detail:IsShown() then W:ScheduleDetailHide() end
        end)
    end
    self.confirm.key=id
    self.confirm.label:SetText(id and L["删除这位联系人的密语记录？"] or L["清空当前角色的全部密语记录？"])
    self.confirm:Show()
end
function W:ShowCopy()
    if not self.selected then return end
    K:CancelAfter(hoverJob)
    if not self.copy then
        local f=CreateFrame("Frame",nil,self.window,"BackdropTemplate");self.copy=f
        f:SetSize(660,390);f:SetPoint("CENTER");f:SetClampedToScreen(true);f:SetFrameLevel(self.window:GetFrameLevel()+20);f:EnableMouse(true);panel(f)
        local title=font(f,18,{.38,.77,1});title:SetPoint("TOPLEFT",16,-15);title:SetText(L["复制记录"])
        local close=button(f,"×",30,function() f:Hide() end);close:SetPoint("TOPRIGHT",-10,-10)
        local scroll=scrollFrame(f);scroll:SetPoint("TOPLEFT",14,-54);scroll:SetSize(600,286)
        local edit=CreateFrame("EditBox",nil,scroll);edit:SetMultiLine(true);edit:SetAutoFocus(false)
        edit:SetFont(GameFontNormal:GetFont(),14,"");edit:SetWidth(588);edit:SetTextInsets(6,6,6,6)
        edit:SetScript("OnEscapePressed",function() edit:ClearFocus();f:Hide() end)
        scroll:SetScrollChild(edit);f.edit,f.scroll=edit,scroll
        f.measure=font(f,14);f.measure:SetWidth(576);f.measure:SetWordWrap(true);f.measure:Hide()
        local tip=font(f,12,{.66,.7,.76});tip:SetPoint("BOTTOMLEFT",16,16);tip:SetText(L["Ctrl＋A 全选，Ctrl＋C 复制"])
        f:SetScript("OnHide",function()
            if W.window:IsShown() then
                W:RefreshView()
                if W.detail:IsShown() then W:ScheduleDetailHide() end
            end
        end)
    end
    local value=self:Export();self.copy.measure:SetText(value)
    self.copy.edit:SetHeight(math.max(286,self.copy.measure:GetStringHeight()+18))
    self.copy.edit:SetText(value);self.copy:Show();self.copy.scroll:SetVerticalScroll(0)
    self.copy.scroll:SyncScrollBar();self.copy.edit:SetFocus();self.copy.edit:HighlightText()
end
function W:ShowSettings()
    self:HideDetail()
    if not self.settings then
        local f=CreateFrame("Frame",nil,self.window,"BackdropTemplate");self.settings=f
        f:SetSize(370,410);f:SetPoint("CENTER");f:SetClampedToScreen(true);f:SetFrameLevel(self.window:GetFrameLevel()+15);f:EnableMouse(true);panel(f)
        f:Hide()
        local title=font(f,18,{.38,.77,1});title:SetPoint("TOPLEFT",18,-16);title:SetText(L["密语记录设置"])
        local close=button(f,"×",30,function() f:Hide() end);close:SetPoint("TOPRIGHT",-10,-10)
        f.controls={}
        for i,entry in ipairs({{key="enabled",name=L["启用密语记录"]},{key="sound",name=L["新密语提示音"]}}) do
            local control=A.PopupCheckbox(f,entry.name,300,function() return K.db.whispers[entry.key] end,
                function(v) K.db.whispers[entry.key]=v;W:Apply() end)
            control:SetPoint("TOPLEFT",18,-58-(i-1)*40);f.controls[#f.controls+1]=control
        end
        local scale=slider(f,L["窗口缩放（%）"],function() return K.db.whispers.scale end,
            function(v) K.db.whispers.scale=v;W.window:SetScale(v/100);W:PositionWindow() end,80,160,10,310)
        scale:SetPoint("TOPLEFT",18,-150);f.controls[#f.controls+1]=scale
        for i,entry in ipairs({{key="listTransparency",name=L["联系人窗口透明度（%）"]},{key="recordTransparency",name=L["记录窗口透明度（%）"]}}) do
            local control=slider(f,entry.name,function() return K.db.whispers[entry.key] end,
                function(v) K.db.whispers[entry.key]=v;W:ApplyTransparency() end,0,100,1,310)
            control:SetPoint("TOPLEFT",18,-220-(i-1)*70);f.controls[#f.controls+1]=control
        end
        local clear=button(f,L["清空全部记录"],180,function() W:ShowConfirm() end);clear:SetPoint("BOTTOMLEFT",18,18)
        f:SetScript("OnShow",function() for _,control in ipairs(f.controls) do control:Refresh() end end)
        f:SetScript("OnHide",function() if W.window:IsShown() then W:RefreshView() end end)
    end
    self.settings:SetShown(not self.settings:IsShown())
end
function W:PositionWindow()
    local f=self.window;if not f then return end
    local saved=K.db.whispers.window
    local oldCenter=not saved.manual and saved.point=="CENTER" and saved.relative=="CENTER"
        and math.abs(K.Number(saved.x,0))<.5 and math.abs(K.Number(saved.y,70)-70)<.5
    f:ClearAllPoints()
    if saved.point and saved.relative and not oldCenter then
        f:SetPoint(saved.point,UIParent,saved.relative,K.Number(saved.x,0),K.Number(saved.y,0))
    else
        local ratio=UIParent:GetEffectiveScale()/f:GetEffectiveScale()
        f:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",UIParent:GetWidth()*.2*ratio,UIParent:GetHeight()*.2*ratio)
    end
end
function W:CreateWindow()
    if self.window then return end
    local f=CreateFrame("Frame","KzzEUIEnhanceWhisperHistory",UIParent,"BackdropTemplate")
    self.window=f;f:SetSize(240,350);f:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",0,0)
    f:SetFrameStrata("DIALOG");f:SetToplevel(true);f:SetMovable(true);f:SetClampedToScreen(true);f:EnableMouse(true)
    panel(f,.026,.029,.04,.92);f:Hide();table.insert(UISpecialFrames,"KzzEUIEnhanceWhisperHistory")
    local title=font(f,15,{.38,.77,1});title:SetPoint("TOP",0,-10);title:SetText(L["密语记录"])
    local drag=CreateFrame("Frame",nil,f);drag:SetPoint("TOPLEFT");drag:SetPoint("TOPRIGHT");drag:SetHeight(34)
    drag:EnableMouse(true);drag:RegisterForDrag("LeftButton");drag:SetScript("OnDragStart",function() f:StartMoving() end)
    drag:SetScript("OnDragStop",function()
        f:StopMovingOrSizing();local point,_,relative,x,y=f:GetPoint()
        if K.Plain(point) and K.Plain(relative) and K.Plain(x) and K.Plain(y) then K.db.whispers.window={point=point,relative=relative,x=x,y=y,manual=true} end
    end)
    local settings=button(f,L["设置"],42,function() W:ShowSettings() end)
    settings:SetHeight(24);settings:SetPoint("TOPLEFT",6,-5);settings:SetFrameLevel(drag:GetFrameLevel()+2)
    local close=button(f,"×",24,function() f:Hide() end)
    close:SetHeight(24);close:SetPoint("TOPRIGHT",-6,-5);close:SetFrameLevel(drag:GetFrameLevel()+2)
    self.view={rows={}};local view=self.view;view.settings=settings;view.mainButtons={settings,close}
    local list=scrollFrame(f);list:SetPoint("TOPLEFT",6,-39);list:SetSize(210,282);view.listScroll=list
    local content=CreateFrame("Frame",nil,list);content:SetSize(210,1);list:SetScrollChild(content);view.listContent=content
    list:HookScript("OnVerticalScroll",function() W:RefreshList() end)
    local body=CreateFrame("Frame",nil,f,"BackdropTemplate");self.detail=body
    body:SetSize(460,350);body:SetPoint("TOPLEFT",f,"TOPRIGHT",2,0);body:SetClampedToScreen(true)
    body:SetFrameLevel(f:GetFrameLevel()+5);body:EnableMouse(true);panel(body,.026,.029,.04,.92);body:Hide();hoverSurface(body)
    view.title=font(body,15);view.title:SetPoint("TOPLEFT",10,-9);view.title:SetWidth(430);view.title:SetWordWrap(false)
    view.meta=font(body,11,{.58,.65,.72});view.meta:SetPoint("TOPLEFT",10,-30);view.meta:SetWidth(430)
    local messages=CreateFrame("ScrollingMessageFrame",nil,body);view.messages=messages
    messages:SetPoint("TOPLEFT",10,-50);messages:SetSize(408,260);messages:SetFont(GameFontNormal:GetFont(),14,"OUTLINE")
    messages:SetFading(false);messages:SetInsertMode("BOTTOM");messages:SetMaxLines(W.limits.messages)
    messages:SetJustifyH("LEFT");messages:SetSpacing(4);messages:SetHyperlinksEnabled(true)
    messages:EnableMouse(true);messages:EnableMouseWheel(true);hoverSurface(messages)
    messages:SetScript("OnMouseWheel",function(owner,delta) if delta>0 then owner:ScrollUp() else owner:ScrollDown() end end)
    messages:SetScript("OnHyperlinkClick",function(owner,link,label,mouse)
        if not K.Plain(link) or type(link)~="string" then return end
        local id=link:match("^kzzwhisper:(.+)$")
        if id then W:Reply(id) elseif SetItemRef then SetItemRef(link,label,mouse,owner) end
    end)
    local up=button(body,"▲",24,function() messages:ScrollUp() end);up:SetPoint("TOPRIGHT",-8,-50);hoverSurface(up)
    local down=button(body,"▼",24,function() messages:ScrollDown() end);down:SetPoint("BOTTOMRIGHT",-8,42);hoverSurface(down)
    view.reply=button(body,L["回复"],70,function() W:Reply() end);view.reply:SetHeight(24);view.reply:SetPoint("BOTTOMLEFT",10,8);hoverSurface(view.reply)
    view.copy=button(body,L["复制记录"],100,function() W:ShowCopy() end);view.copy:SetHeight(24);view.copy:SetPoint("LEFT",view.reply,"RIGHT",8,0);hoverSurface(view.copy)
    local latest=button(body,L["最新"],70,function() messages:ScrollToBottom() end);latest:SetHeight(24);latest:SetPoint("BOTTOMRIGHT",-8,8);hoverSurface(latest)
    view.detailButtons={up,down,view.reply,view.copy,latest}
    view.markAllRead=button(f,L["一键已读"],224,function() W:MarkAllRead();W:RefreshView(false) end)
    view.markAllRead:SetHeight(22);view.markAllRead:SetPoint("BOTTOMLEFT",8,4)
    view.mainButtons[#view.mainButtons+1]=view.markAllRead
    f:SetScript("OnHide",function()
        K:CancelAfter(hoverJob);W.hoveredRow=nil;W.detail:Hide()
        for _,popup in ipairs({W.settings or false,W.copy or false,W.confirm or false}) do if popup then popup:Hide() end end
    end)
    self:ApplyTransparency()
end
function W:UpdateButton()
    local b=K.Chat and K.Chat.whisperButton
    if not b then return end
    if self:Unread()>0 then b.text:SetTextColor(1,.30,.43)
    else b.text:SetTextColor(87/255,195/255,237/255) end
end

function W:Open(settings)
    if not self:Store() then K:Print(L["角色信息尚未就绪，请稍后再试。"]);return end
    self:CreateWindow()
    if self.window:IsShown() then
        if settings then self:ShowSettings() else self.window:Hide() end
        return
    end
    self:HideDetail();self.window:SetScale(K.Clamp(K.db.whispers.scale,80,160)/100);self:PositionWindow();self.window:Show();self:RefreshView()
    if settings then self:ShowSettings() end
end
K:RegisterModule("WhisperUI",function()
    K:Subscribe("WHISPERS",W,function(id,message)
        W:UpdateButton()
        if W.window and W.window:IsShown() then
            local append=W.detail:IsShown() and id==W.selected and W.view.rendered==id and message and W.index[id]
            if append then W:DrawMessage(message,W.index[id]);W.view.messages:ScrollToBottom() end
            W:RefreshView(not message)
        end
    end)
end)
