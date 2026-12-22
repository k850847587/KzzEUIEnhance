local L=select(2,...).L
local _,A=...
if not A.engine or (A.shared and GetLocale()~="enUS") then return end
local K=A.engine
local S=K.Shout or {}
K.Shout=S
local T=A.controls.widgets
local windowHeight=174
local choices={
    {key="GENERAL",name=L["综合"]},{key="TRADE",name=L["交易"]},
    {key="LFG",name=L["寻求组队"]},{key="WORLD",name="大脚世界频道"},
}

-- Reuse the chat bar's named channel resolution; never persist channel numbers.
-- Only public channels can be selected, including when old saved keys remain.
function S:Channels()
    local byKey,result={},{}
    for _,entry in ipairs(K.Chat:Channels(true)) do byKey[entry.key]=entry end
    for _,choice in ipairs(choices) do
        local entry=byKey[choice.key]
        result[#result+1]={key=choice.key,name=choice.name,type=entry and (entry.type or entry.key),
            id=entry and entry.id,available=entry and entry.available or false,
            channelName=entry and entry.channelName}
    end
    return result
end
function S:Message(text)
    if not K.Plain(text) or type(text)~="string" then return nil,L["无法读取喊话内容。"] end
    text=text:match("^%s*(.-)%s*$")
    if text=="" then return nil,L["请先填写喊话内容。"] end
    if text:find("%c") then return nil,L["请将喊话内容写在一行内。"] end
    if #text>255 then return nil,L["喊话内容过长，请缩短后保存。"] end
    return text
end
function S:Send()
    if not K.db.chat.enabled or not K.db.chat.quickBar then return false,"disabled" end
    if K.Chat:Locked() then K:Print(L["客户端当前限制聊天，请稍后再试。"]);return false,"locked" end
    local text,reason=self:Message(K.db.shout.message)
    if not text then K:Print(reason);return false,"message" end
    local send=C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    if type(send)~="function" then K:Print(L["客户端未提供聊天发送接口。"]);return false,"api" end
    local sent,selected,seen,unavailable,failed=0,0,{},{},{}
    for _,entry in ipairs(self:Channels()) do
        if K.db.shout.channels[entry.key]==true then
            selected=selected+1
            local valid=entry.available
            if entry.type=="CHANNEL" then
                valid=valid and K.Plain(entry.id) and type(entry.id)=="number" and entry.id>0
            end
            if not valid then unavailable[#unavailable+1]=entry.name
            else
                local destination=entry.type=="CHANNEL" and "CHANNEL:"..entry.id or entry.type
                if not seen[destination] then
                    seen[destination]=true
                    self.sending,self.blockedDuringSend=true,false
                    local ok,result=pcall(send,text,entry.type,nil,entry.id)
                    self.sending=false
                    if self.blockedDuringSend then return false,"api" end
                    if ok and result~=false then sent=sent+1 else failed[#failed+1]=entry.name end
                end
            end
        end
    end
    if selected==0 then K:Print(L["请在「喊话」中选择发言频道。"]);return false,"channels" end
    if #unavailable>0 then K:Print(L["未加入或不可用的频道："]..table.concat(unavailable,"、").."。") end
    if #failed>0 then K:Print(L["发送失败的频道："]..table.concat(failed,"、").."。");return sent>0,"api" end
    return sent>0,sent==0 and "unavailable" or nil
end
function S:ApplyButtonFont(reference,path,size)
    local label=self.button.text
    local flags="OUTLINE"
    if reference then
        local actualPath,actualSize,actualFlags=reference:GetFont()
        path=actualPath or path;size=K.Number(actualSize,size);flags=actualFlags or flags
        local object=reference.GetFontObject and reference:GetFontObject()
        if object then label:SetFontObject(object) end
    end
    label:SetFont(path,size,flags)
    if label.SetShadowColor and reference and reference.GetShadowColor then label:SetShadowColor(reference:GetShadowColor()) end
    if label.SetShadowOffset and reference and reference.GetShadowOffset then label:SetShadowOffset(reference:GetShadowOffset()) end
    label:SetTextColor(1,.67,.18)
end
function S:CreateButton(parent)
    if self.button then return self.button end
    local b=CreateFrame("Button",nil,parent);self.button=b
    b.text=b:CreateFontString(nil,"OVERLAY","GameFontNormal");b.text:SetPoint("CENTER");b.text:SetText(L["喊话"])
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",function(_,mouse)
        if mouse=="RightButton" then S:Open()
        elseif mouse=="LeftButton" then S:Send() end
    end)
    b:SetScript("OnEnter",function()
        b:SetAlpha(.82);GameTooltip:SetOwner(b,"ANCHOR_TOP");GameTooltip:SetText(L["喊话"])
        GameTooltip:AddLine(L["左：发送"],1,1,1);GameTooltip:AddLine(L["右：编辑与设置"],1,1,1);GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() b:SetAlpha(1);GameTooltip:Hide() end)
    return b
end
function S:RefreshChannels()
    if not self.window then return end
    for index,entry in ipairs(self:Channels()) do
        local row=self.rows[index]
        row.label:SetText(entry.channelName or entry.name)
        row.label:SetTextColor(unpack(entry.available and {.94,.95,.97} or {.52,.57,.63}))
        row.refresh()
    end
end
function S:SetSettings(shown)
    self.settings:SetShown(shown)
    self.window:SetHeight(windowHeight+(shown and (16+#choices*28) or 0))
    self.settingsButton.selected=shown and true or false;T.paint(self.settingsButton)
    if shown then self:RefreshChannels() end
end
function S:Save()
    local text,reason=self:Message(self.edit:GetText())
    if not text then self.status:SetText(reason);return false end
    K.db.shout.message=text
    self.window:Hide()
    return true
end
function S:CreateWindow()
    if self.window then return end
    local f=CreateFrame("Frame","KzzToolboxShoutWindow",UIParent,"BackdropTemplate");self.window=f
    f:Hide();f:SetSize(380,windowHeight);f:SetFrameStrata("DIALOG");f:SetToplevel(true)
    f:SetClampedToScreen(true);f:EnableMouse(true);T.panel(f)
    local title=T.font(f,16,{.38,.77,1});title:SetPoint("TOPLEFT",12,-12);title:SetText(L["喊话"])
    local close=T.button(f,"×",24,function() f:Hide() end);close:SetHeight(24);close:SetPoint("TOPRIGHT",-8,-8)
    local label=T.font(f,14);label:SetPoint("TOPLEFT",12,-42);label:SetText(L["喊话内容"])
    local edit=CreateFrame("EditBox",nil,f);self.edit=edit
    edit:SetSize(356,32);edit:SetPoint("TOPLEFT",12,-64);A.StyleInput(edit)
    edit:SetAutoFocus(false);edit:SetTextInsets(8,8,4,4)
    edit:SetScript("OnEnterPressed",function() S:Save() end)
    edit:SetScript("OnEscapePressed",function() f:Hide() end)
    edit:SetScript("OnTextChanged",function() S.status:SetText("") end)
    self.status=T.font(f,12,{1,.67,.18});self.status:SetPoint("TOPLEFT",12,-102);self.status:SetSize(356,26)
    self.settingsButton=T.button(f,L["设置"],72,function() S:SetSettings(not S.settings:IsShown()) end)
    self.settingsButton:SetPoint("BOTTOMLEFT",12,12)
    self.saveButton=T.button(f,L["保存"],72,function() S:Save() end);self.saveButton:SetPoint("BOTTOMRIGHT",-12,12)
    local settings=CreateFrame("Frame",nil,f);self.settings=settings
    settings:SetPoint("TOPLEFT",12,-138);settings:SetSize(350,#choices*28);settings:Hide();self.rows={}
    for index,choice in ipairs(choices) do
        local key=choice.key
        local row=T.checkbox(settings,choice.name,function() return K.db.shout.channels[key]==true end,
            function(value) K.db.shout.channels[key]=value end,310,true)
        row.label:SetWordWrap(false)
        row:SetPoint("TOPLEFT",0,-(index-1)*28);self.rows[index]=row
    end
    f:SetScript("OnShow",function() f:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    f:SetScript("OnHide",function() f:UnregisterAllEvents();edit:ClearFocus() end)
    f:SetScript("OnEvent",function()
        if not K.IsMouseOver(f) and not K.IsMouseOver(S.anchor) then f:Hide() end
    end)
    if UISpecialFrames then table.insert(UISpecialFrames,"KzzToolboxShoutWindow") end
end
function S:Open(settingsButton)
    local anchor=settingsButton or self.button
    if not anchor then return end
    if self.window and self.window:IsShown() then
        self.window:Hide()
        if self.anchor==anchor then return end
    end
    self.anchor=anchor
    self:CreateWindow()
    self:SetSettings(settingsButton~=nil)
    self.edit:SetText(K.db.shout.message)
    self.status:SetText("")
    self.window:ClearAllPoints()
    if settingsButton then
        self.window:SetFrameStrata("FULLSCREEN_DIALOG")
        self.window:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,-6)
    else
        self.window:SetFrameStrata("DIALOG")
        self.window:SetPoint("BOTTOMLEFT",anchor,"TOPLEFT",0,6)
    end
    self.window:Show()
    if not settingsButton then self.edit:SetFocus() end
end
-- The Toolbox instance already owns the event subscriptions.
if A.shared then return end
K:RegisterModule("Shout",function()
    K:Subscribe("CHANNELS",S,function()
        if S.window and S.window:IsShown() and S.settings:IsShown() then S:RefreshChannels() end
    end)
    for _,event in ipairs({"ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN"}) do
        K:On(event,S,function(_,addon)
            if not K.Plain(addon) or addon~=K.name then return end
            if S.sending then S.blockedDuringSend=true end
        end)
    end
end)
