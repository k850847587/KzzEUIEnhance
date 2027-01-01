local L=select(2,...).L
local _,A=...
if not A.engine or A.shared then return end
local K=A.engine
local C = {editors={}, history={}, oldSticky={}, buttons={}}
K.Chat = C
local fixed = {
    {key="SAY",label=L["说"],name=L["说话"],color={1,1,1},command="/say "},
    {key="YELL",label=L["喊"],name=L["大喊"],color={1,0,0},command="/yell "},
    {key="PARTY",label=L["队"],name=L["小队"],color={0,.8,1},command="/p "},
    {key="RAID",label=L["团"],name=L["团队"],color={1,.55,0},command="/ra "},
    {key="INSTANCE_CHAT",label=L["副"],name=L["副本"],color={1,.55,0},command="/i "},
    {key="GUILD",label=L["会"],name=L["公会"],color={0,1,0},command="/g "},
    {key="BATTLEGROUND",label=L["战"],name=L["战场"],color={1,.2,.2},command="/i "},
}
local public = {
    {key="WORLD",label=L["世"],name=L["世界"],color={0,1,0}},
    {key="GENERAL",label=L["综"],name=L["综合"],color={.78,.61,.43}},
    {key="TRADE",label=L["交"],name=L["交易"],color={.78,.61,.43}},
    {key="LFG",label=L["寻"],name=L["寻找组队"],color={0,1,0}},
}
local defaultOrder={"SAY","YELL","PARTY","RAID","INSTANCE_CHAT","GUILD","WORLD",
    "BATTLEGROUND","GENERAL","TRADE","LFG","MACRO","HUZHULAYER","WHISPER_HISTORY","SHOUT","TOOLBOX"}
local actions={
    WHISPER_HISTORY={key="WHISPER_HISTORY",label=L["密语"],name=L["密语记录"],action=true},
    SHOUT={key="SHOUT",label=L["喊话"],name=L["自动喊话"],action=true},
    TOOLBOX={key="TOOLBOX",label="K",name=L["KZZ 工具箱"],action=true},
}
local macro={key="MACRO",label=L["宏"],name=L["宏窗口"],macro=true}
local layer={key="HUZHULAYER",label=L["位面"],name=L["互助切位面"],layer=true}
local function layerAddon()
    local addon=_G.HuZhuLayer
    if addon and type(addon.TogglePanel)=="function" then return addon end
end

-- Keep the original preference intact, including when KZZ is disabled on reload.
local function hideLayerFloat(root)
    if C.layerActive and root:IsShown() then root:Hide() end
end
function C:SyncLayerFloat(active)
    local addon=layerAddon()
    local root=addon and addon.floatRoot
    if self.layerRoot~=root then
        self.layerRoot=root
        if root then root:HookScript("OnShow",hideLayerFloat) end
    end
    local wasActive=self.layerActive
    self.layerActive=active
    if not root then
        -- HuZhuLayer creates the float lazily if it was hidden at login.
        if active and addon and not self.layerHooked and addon.EnsureMinimap then
            self.layerHooked=true
            hooksecurefunc(addon,"EnsureMinimap",function()
                if C.layerActive and addon.floatRoot then C:SyncLayerFloat(true) end
            end)
        end
        return
    end
    if active then
        hideLayerFloat(root)
    elseif wasActive and not addon:IsFloatIconHidden() then
        root:Show()
    end
end

C.defaultOrder=defaultOrder
C.fixed = fixed
C.bigfootName = "大脚世界频道"
function C:Locked()
    local fn = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if fn then local ok, locked = pcall(fn); return not ok or not K.Plain(locked) or locked ~= false end
    return false
end
local function available(key)
    if key == "PARTY" then return IsInGroup() end
    if key == "RAID" then return IsInRaid() end
    if key == "GUILD" then return IsInGuild() end
    if key == "INSTANCE_CHAT" or key == "BATTLEGROUND" then
        local _,kind=IsInInstance()
        if not K.Plain(kind) then return false end
        local pvp=kind=="pvp" or kind=="arena"
        if key=="BATTLEGROUND" and not pvp then return false end
        local instanceGroup=IsInGroup(LE_PARTY_CATEGORY_INSTANCE or 2)
        if not K.Plain(instanceGroup) then return false end
        if instanceGroup==true then return true end
        if pvp or not HasLFGRestrictions then return false end
        local restrictions=HasLFGRestrictions()
        return K.Plain(restrictions) and restrictions==true
    end
    return true
end
local function canSelect(entry)
    if entry.key=="INSTANCE_CHAT" or entry.key=="BATTLEGROUND" then
        -- A combat-deferred bar layout can leave the cached availability stale.
        return available(entry.key)
    end
    return entry.available~=false
end
function C:NormalizeOrder()
    local known,seen,order={},{},{}
    for _,key in ipairs(defaultOrder) do known[key]=true end
    for _,key in ipairs(K.db.chat.quickOrder) do
        if known[key] and not seen[key] then order[#order+1]=key;seen[key]=true end
    end
    for _,key in ipairs(defaultOrder) do if not seen[key] then order[#order+1]=key end end
    K.db.chat.quickOrder=order
    return order
end
local function publicKey(name)
    -- These are button aliases, not channel numbers: the same selection survives
    -- zoning and renumbering. PIG/private addon channels are never bar entries.
    if name:find("大脚世界频道",1,true) or name=="BigFoot World" or name=="世界" or name=="World" then return "WORLD" end
    if name:match("^综合") or name:match("^綜合") or name:match("^General") then return "GENERAL" end
    if name:match("^交易") or name:match("^Trade") then return "TRADE" end
    if name:match("^寻求组队") or name:match("^寻找组队") or name:match("^尋求組隊") or name:match("^LookingForGroup") or name:match("^Looking for Group") then return "LFG" end
end
function C:JoinedChannels()
    local result={}
    local channels={GetChannelList()}
    for i=1,#channels,3 do
        local id,name,disabled=channels[i],channels[i+1],channels[i+2]
        if K.Plain(id) and K.Plain(name) and K.Plain(disabled) and type(id)=="number"
            and type(name)=="string" and not disabled then
            result[#result+1]={id=id,name=name}
        end
    end
    return result
end
function C:Channels(all)
    local result,byKey = {},{}
    for _, entry in ipairs(fixed) do
        local item=K.Copy(entry)
        item.available=available(item.key) and true or false
        if item.key=="BATTLEGROUND" then
            item.type="INSTANCE_CHAT"
        end
        byKey[item.key]=item
    end
    for _,entry in ipairs(public) do
        local item=K.Copy(entry);item.type="CHANNEL";item.available=false;byKey[item.key]=item
    end
    for _,channel in ipairs(self:JoinedChannels()) do
        local key=publicKey(channel.name)
        local item=key and byKey[key]
        if item and (not item.id or channel.name==self.bigfootName) then
            item.id,item.channelName,item.available=channel.id,channel.name,true
            for _,field in ipairs({"quickChannels","tabChannels"}) do
                local choices=K.db.chat[field]
                local oldKey="CHANNEL:"..channel.name
                if choices[key]==nil and choices[oldKey]~=nil then choices[key]=choices[oldKey] end
            end
        end
    end
    for _,key in ipairs(self:NormalizeOrder()) do
        local item=byKey[key]
        if item and (all or item.available) then result[#result+1]=item end
    end
    return result
end
function C:QuickEntries()
    local byKey,result={},{}
    for _,entry in ipairs(self:Channels(true)) do byKey[entry.key]=entry end
    for key,entry in pairs(actions) do byKey[key]=entry end
    byKey.MACRO=macro
    if layerAddon() then byKey.HUZHULAYER=layer end
    for _,key in ipairs(self:NormalizeOrder()) do result[#result+1]=byKey[key] end
    return result
end
function C:MoveQuick(key,direction)
    local order=self:NormalizeOrder()
    for index,value in ipairs(order) do
        if value==key then
            local nextIndex=index+direction
            if order[nextIndex]==layer.key and not layerAddon() then nextIndex=nextIndex+direction end
            if nextIndex<1 or nextIndex>#order then return false end
            order[index],order[nextIndex]=order[nextIndex],order[index]
            self:RefreshBar();K:Signal("CHANNELS")
            return true
        end
    end
    return false
end
function C:Select(edit, entry)
    if self:Locked() or entry.macro or entry.layer or entry.action or not canSelect(entry) then return false end
    edit:SetAttribute("chatType",entry.type or entry.key)
    if entry.id then edit:SetAttribute("channelTarget",entry.id) end
    if edit.UpdateHeader then edit:UpdateHeader() elseif ChatEdit_UpdateHeader then ChatEdit_UpdateHeader(edit) end
    return true
end
function C:Cycle(edit, reverse)
    if self:Locked() then return false end
    local text = edit:GetText()
    if not K.Plain(text) or type(text)~="string" or text:match("^%s*/") then return false end
    local kind = edit:GetAttribute("chatType")
    if not K.Plain(kind) or type(kind)~="string" then return false end
    if kind == "WHISPER" or kind == "BN_WHISPER" then return false end
    local channel=kind=="CHANNEL" and edit:GetAttribute("channelTarget") or nil
    if not K.Plain(channel) then return false end
    local ring, seen, selected = {}, {}, 0
    for _, entry in ipairs(self:Channels()) do
        local chatType=entry.type or entry.key
        local destination=entry.id or chatType
        if K.db.chat.tabChannels[entry.key] and not seen[destination] then
            seen[destination]=true
            ring[#ring+1] = entry
            if kind == chatType and (kind ~= "CHANNEL" or channel==entry.id) then selected=#ring end
        end
    end
    if #ring==0 then return false end
    local nextIndex = selected==0 and 1 or ((selected-1+(reverse and -1 or 1)) % #ring)+1
    return self:Select(edit, ring[nextIndex])
end
function C:Recallable(message)
    return K.Plain(message) and type(message)=="string" and not message:match("^%s*/")
end
function C:Remember(edit,message)
    if not K.db or not K.db.chat.enabled or not K.db.chat.altArrows or not self.editors[edit] then return end
    if not self:Recallable(message) or message=="" then return end
    if self.history[1]~=message then table.insert(self.history,1,message) end
    if #self.history>100 then table.remove(self.history) end
    self.editors[edit].cursor=0
end
function C:History(edit, direction)
    local state = self.editors[edit]
    if #self.history == 0 or not state then return end
    local current=edit:GetText()
    if not self:Recallable(current) then return end
    if state.cursor == 0 then state.draft=current end
    local index=math.max(0,state.cursor+direction)
    while index>0 and index<=#self.history and not self:Recallable(self.history[index]) do index=index+direction end
    if index>#self.history then return end
    local message=index==0 and (state.draft or "") or self.history[index]
    if not self:Recallable(message) then return end
    state.cursor=index
    edit:SetText(message);edit:SetCursorPosition(#message)
end
function C:EditorCallbacks()
    -- Blizzard dispatches these through securecallfunction. Do not hook
    -- OnShow/AddHistoryLine in the native send or activation execution.
    if not self.editorCallbacks and EventRegistry and EventRegistry.RegisterCallback then
        self.editorCallbacks=true
        EventRegistry:RegisterCallback("ChatFrame.OnEditBoxShow",function(_,edit)
            local state=C.editors[edit]
            if state then state.cursor=0;state.draft=nil end
        end,self)
        EventRegistry:RegisterCallback("ChatFrame.OnEditBoxPreSendText",function(_,edit)
            if C.editors[edit] then C:Remember(edit,edit:GetText()) end
        end,self)
    end
    -- The client explicitly calls this extension through securecall, with a
    -- true return value consuming Tab. Leave the native widget script intact.
    if not self.tabHooked and type(ChatEdit_CustomTabPressed)=="function" then
        self.tabHooked=true
        local previous=ChatEdit_CustomTabPressed
        ChatEdit_CustomTabPressed=function(edit,...)
            if C.editors[edit] and K.db and K.db.chat.enabled and K.db.chat.tab
                and C:Cycle(edit,IsShiftKeyDown()) then return true end
            return previous(edit,...)
        end
    end
end
function C:Attach(frame)
    if not frame then return end
    local edit = frame.editBox or (frame.GetName and _G[frame:GetName().."EditBox"])
    if not edit then return end
    if not self.editors[edit] then
        local state = {cursor=0,originalAlt=edit:GetAltArrowKeyMode()}
        self.editors[edit] = state
        edit:HookScript("OnKeyDown",function(owner,key)
            if K.db.chat.enabled and K.db.chat.altArrows and not IsAltKeyDown() then
                if key=="UP" then C:History(owner,1) elseif key=="DOWN" then C:History(owner,-1) end
            end
        end)
    end
    self:EditorCallbacks()
    local on = K.db.chat.enabled and K.db.chat.altArrows
    if on then edit:SetAltArrowKeyMode(false)
    else edit:SetAltArrowKeyMode(self.editors[edit].originalAlt) end
end
function C:Sticky()
    for key,wanted in pairs(K.db.chat.stickyChannels) do
        local info=ChatTypeInfo and ChatTypeInfo[key]
        if info then
            if self.oldSticky[key]==nil then self.oldSticky[key]=info.sticky end
            if K.db.chat.enabled and K.db.chat.sticky then info.sticky=wanted and 1 or 0
            else info.sticky=self.oldSticky[key] end
        end
    end
end
local function battlegroundCommand(fallback)
    -- Use /bg only when the client registers it for instance chat.
    local index=1
    local alias=_G.SLASH_INSTANCE_CHAT1
    while K.Plain(alias) and type(alias)=="string" do
        if alias:lower()=="/bg" then return "/bg " end
        index=index+1
        alias=_G["SLASH_INSTANCE_CHAT"..index]
    end
    return fallback
end
local function quickCommand(entry)
    if entry.type=="CHANNEL" then
        local match
        for _,channel in ipairs(C:JoinedChannels()) do
            if channel.id>0 and publicKey(channel.name)==entry.key
                and (not match or channel.name==C.bigfootName) then
                match=channel
            end
        end
        if match then return "/"..match.id.." ",match.name end
        return
    end
    if not canSelect(entry) then return end
    if entry.key=="BATTLEGROUND" then return battlegroundCommand(entry.command) end
    return entry.command
end
local function tooltip(button)
    GameTooltip:SetOwner(button,"ANCHOR_TOP")
    local entry=button.channel
    GameTooltip:AddLine(entry.name,1,1,1)
    if entry.layer then GameTooltip:AddLine(L["点击打开或关闭位面列表。"],.7,.75,.8)
    elseif entry.macro then GameTooltip:AddLine(L["点击打开或关闭宏窗口。"],.7,.75,.8)
    else
        local command,channelName=quickCommand(entry)
        if command then
            if channelName then GameTooltip:AddLine(channelName,.7,.75,.8) end
            GameTooltip:AddLine(L["点击选择频道并打开输入框。"],.7,.75,.8)
        else
            GameTooltip:AddLine(L["当前未加入此频道或不在对应队伍中。"],.7,.75,.8)
        end
    end
    GameTooltip:Show()
end
function C:OpenMacro()
    if InCombatLockdown() then K:Print(L["请在脱战后打开宏窗口。"]);return false end
    if not MacroFrame then
        if UIParentLoadAddOn then UIParentLoadAddOn("Blizzard_MacroUI")
        elseif C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("Blizzard_MacroUI") end
    end
    if MacroFrame and MacroFrame:IsShown() then
        if HideUIPanel then HideUIPanel(MacroFrame) else MacroFrame:Hide() end
    elseif ShowMacroFrame then ShowMacroFrame()
    elseif MacroFrame then
        if ShowUIPanel then ShowUIPanel(MacroFrame) else MacroFrame:Show() end
    else K:Print(L["客户端未能加载宏窗口。"]);return false end
    return true
end
local function quickDraft()
    if C:Locked() then return "" end
    local choose=ChatEdit_ChooseBoxForSend or ChatFrameUtil and ChatFrameUtil.ChooseBoxForSend
    local edit=choose and choose() or ChatFrame1EditBox
    if edit and edit.GetText then
        local ok,draft=pcall(edit.GetText,edit)
        if ok and C:Recallable(draft) then return draft end
    end
    return ""
end
function C:QuickClick(entry)
    if entry.layer then
        local addon=layerAddon()
        if not addon then return false end
        if addon.RunPlayerClick then
            addon:RunPlayerClick(function() addon:TogglePanel() end)
        else
            addon:TogglePanel()
        end
        return true
    end
    if entry.macro then return self:OpenMacro() end
    local command=quickCommand(entry)
    if not command then K:Print(L["当前无法使用“"]..entry.name..L["”频道。"]);return false end
    local open=ChatFrame_OpenChat or ChatFrameUtil and ChatFrameUtil.OpenChat
    if type(open)~="function" or not pcall(open,command..quickDraft()) then
        K:Print(L["游戏当前无法打开聊天输入框。"])
        return false
    end
    return true
end
local function barAction(parent,label,title,click,rightClick)
    local button=CreateFrame("Button",nil,parent)
    button.text=button:CreateFontString(nil,"OVERLAY","GameFontNormal")
    button.text:SetPoint("CENTER");button.text:SetText(label)
    button.text:SetTextColor(87/255,195/255,237/255)
    if rightClick then button:RegisterForClicks("LeftButtonUp","RightButtonUp")
    else button:RegisterForClicks("LeftButtonUp") end
    button:SetScript("OnClick",click)
    button:SetScript("OnEnter",function(owner)
        GameTooltip:SetOwner(owner,"ANCHOR_TOP");GameTooltip:SetText(title)
        if rightClick then
            GameTooltip:AddLine(L["左键：|cffe96373打本工具箱|r"],1,1,1)
            GameTooltip:AddLine(L["右键：|cff57c3ed增强设置|r"],1,1,1)
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return button
end
local function openToolbox(_, mouse)
    if mouse == "RightButton" then
        if SlashCmdList.KZZEUIENHANCE then SlashCmdList.KZZEUIENHANCE() end
        return
    end
    local raid = _G.KzzRaidToolbox
    if raid and type(raid.Open) == "function" then
        raid:Open()
    else
        K:Print(L["请在插件列表启用 KZZ 打本工具箱。"])
    end
end
function C:ActionButton(entry,path,size)
    if entry.key=="WHISPER_HISTORY" and K.Whispers then
        if not self.whisperButton then
            local b=barAction(self.bar,entry.label,entry.name,function(_,mouse)
                K.Whispers:Open(mouse=="RightButton")
            end)
            b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b:HookScript("OnEnter",function()
                GameTooltip:AddLine(L["左键查看密语记录，右键打开记录设置。"],1,1,1)
                GameTooltip:Show()
            end)
            self.whisperButton=b
        end
        self.whisperButton.text:SetFont(path,size,"OUTLINE")
        K.Whispers:UpdateButton()
        return self.whisperButton
    elseif entry.key=="SHOUT" and K.Shout and K.Shout.CreateButton then
        local button=K.Shout:CreateButton(self.bar)
        K.Shout:ApplyButtonFont(self.widthProbe,path,size)
        return button
    elseif entry.key=="TOOLBOX" then
        if not self.toolboxButton then
            self.toolboxButton=barAction(self.bar,entry.label,entry.name,openToolbox,true)
        end
        self.toolboxButton.text:SetFont(path,size,"THICKOUTLINE")
        return self.toolboxButton
    end
end

function C:RefreshBar()
    if InCombatLockdown() then self.barPending=true;return end
    self.barPending=false
    if not self.bar then
        self.bar=CreateFrame("Frame","KzzToolboxChatBar",UIParent)
        self.bar:SetSize(1,24);self.bar:SetFrameStrata("LOW");self.bar:SetFrameLevel(5)
    end
    local config=K.db.chat
    self.bar:Hide()
    for _,button in ipairs(self.buttons) do button:Hide() end
    if self.whisperButton then self.whisperButton:Hide() end
    if self.toolboxButton then self.toolboxButton:Hide() end
    if K.Shout and K.Shout.button then K.Shout.button:Hide() end
    if K.Shout and K.Shout.window and K.Shout.anchor==K.Shout.button and config.quickChannels.SHOUT==false then
        K.Shout.window:Hide()
    end
    if not config.enabled or not config.quickBar or not ChatFrame1 then
        self:SyncLayerFloat(false)
        if K.Shout and K.Shout.window then K.Shout.window:Hide() end
        if K.Whispers and K.Whispers.window then K.Whispers.window:Hide() end
        return
    end
    local shown,nextX=0,6
    local hasButtons=false
    local showLayer=false
    local width=K.Clamp(config.buttonSize,18,40)
    local spacing=K.Clamp(config.barSpacing,-8,15)
    local size=K.Clamp(config.barFontSize,12,30)
    local path=STANDARD_TEXT_FONT or GameFontNormal:GetFont()
    -- Match the gap between single-character channels, regardless of label length.
    if not self.widthProbe then
        self.widthProbe=self.bar:CreateFontString(nil,"OVERLAY","GameFontNormal")
        self.widthProbe:SetText(L["说"])
        self.widthProbe:Hide()
    end
    self.widthProbe:SetFont(path,size,"OUTLINE")
    local padding=width-self.widthProbe:GetStringWidth()
    local function append(button)
        hasButtons=true
        local buttonWidth=math.max(1,button.text:GetStringWidth()+padding)
        button:SetSize(buttonWidth,math.max(18,size+2))
        button:ClearAllPoints();button:SetPoint("LEFT",self.bar,"LEFT",nextX,0)
        button:Show()
        nextX=nextX+buttonWidth+spacing
    end
    for _,entry in ipairs(self:QuickEntries()) do
        if entry.action then
            if config.quickChannels[entry.key]~=false then
                local button=self:ActionButton(entry,path,size)
                if button then append(button) end
            end
        elseif config.quickChannels[entry.key]~=false then
            shown=shown+1
            local button=self.buttons[shown]
            if not button then
                -- The shortcut bar is only colored text: no button art or panel.
                button=CreateFrame("Button",nil,self.bar)
                button.text=button:CreateFontString(nil,"OVERLAY","GameFontNormal")
                button.text:SetPoint("CENTER")
                button:RegisterForClicks("LeftButtonUp")
                button:SetScript("OnEnter",function(owner) owner:SetAlpha(.82);tooltip(owner) end)
                button:SetScript("OnLeave",function(owner) owner:SetAlpha(1);GameTooltip:Hide() end)
                button:SetScript("OnClick",function(owner) C:QuickClick(owner.channel) end)
                self.buttons[shown]=button
            end
            button.channel=entry
            button.text:SetFont(path,size,"OUTLINE")
            button.text:SetText(entry.label)
            if entry.layer then showLayer=true end
            local color=entry.color
            if entry.macro then
                local _,class=UnitClass("player")
                local classColor=K.Plain(class) and class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
                color=classColor and {classColor.r,classColor.g,classColor.b} or {.45,.8,1}
            end
            button.text:SetTextColor(unpack(color or {.45,.8,1}))
            button:SetAlpha(1)
            append(button)
        end
    end
    if not hasButtons then
        self:SyncLayerFloat(false)
        return
    end
    self.bar:SetSize(nextX-spacing+6,math.max(24,size+8))
    self.bar:Show()
    self:SyncLayerFloat(showLayer)
end
function C:AutoJoinBigfoot(attempt)
    if not K.db.chat.enabled or not K.db.chat.autoBigfoot then return end
    if InCombatLockdown() then self.bigfootDeferred=true;return end
    attempt = attempt or 1
    local joined = false
    for _, entry in ipairs(self:JoinedChannels()) do
        if entry.name == self.bigfootName then joined = true;break end
    end
    if joined then
        self.bigfootDeferred=false
        if ChatFrame_AddChannel and ChatFrame1 then pcall(ChatFrame_AddChannel, ChatFrame1, self.bigfootName) end
        self:RefreshBar();K:Signal("CHANNELS")
        return
    end
    if InCombatLockdown() then self.bigfootDeferred=true
    elseif not self:Locked() then
        local join = JoinPermanentChannel or JoinChannelByName
        if join then
            local chatID = ChatFrame1 and ChatFrame1:GetID() or 1
            pcall(join, self.bigfootName, nil, chatID, 1)
        end
    end
    -- Bounded startup retries; no permanent polling or changes to other channels.
    if attempt < 3 then
        K:After("chat-bigfoot", 4, function() C:AutoJoinBigfoot(attempt + 1) end)
    end
end
function C:ScheduleBigfoot()
    if not K.db.chat.enabled or not K.db.chat.autoBigfoot then return end
    if InCombatLockdown() then self.bigfootDeferred=true;return end
    K:After("chat-bigfoot", 2, function() C:AutoJoinBigfoot(1) end)
end
function C:Apply()
    if not K.db then return end
    if K.Whispers then K.Whispers:Apply() end
    if InCombatLockdown() then self.applyPending=true;return end
    self.applyPending=false
    for i=1,(NUM_CHAT_WINDOWS or 10) do self:Attach(_G["ChatFrame"..i]) end
    for _,name in ipairs(CHAT_FRAMES or {}) do self:Attach(_G[name]) end
    self:Sticky();self:RefreshBar()
    if self.autoBigfoot ~= (K.db.chat.enabled and K.db.chat.autoBigfoot) then
        self.autoBigfoot = K.db.chat.enabled and K.db.chat.autoBigfoot
        if self.autoBigfoot then self:ScheduleBigfoot() end
    end
end
K:RegisterModule("Chat",function()
    C:NormalizeOrder()
    K:On("ADDON_LOADED",C,function(_,name)
        if name=="HuZhuLayer" then
            K:After("chat-layer",0,function() C:RefreshBar();K:Signal("CHANNELS") end)
        end
    end)
    K:On("PLAYER_REGEN_DISABLED",C,function()
        K:CancelAfter("chat-bar");K:CancelAfter("chat-bigfoot");K:CancelAfter("chat-new")
        C.barPending=true
        if K.db.chat.autoBigfoot then C.bigfootDeferred=true end
    end)
    for _,event in ipairs({"GROUP_ROSTER_UPDATE","CHANNEL_UI_UPDATE","PLAYER_GUILD_UPDATE","PLAYER_ENTERING_WORLD"}) do
        K:On(event,C,function(currentEvent)
            if InCombatLockdown() then
                C.barPending=true
                if currentEvent=="PLAYER_ENTERING_WORLD" then C.bigfootDeferred=K.db.chat.autoBigfoot end
                return
            end
            K:After("chat-bar",.1,function() C:RefreshBar();K:Signal("CHANNELS") end)
            if currentEvent=="PLAYER_ENTERING_WORLD" then C:ScheduleBigfoot() end
        end)
    end
    K:On("PLAYER_REGEN_ENABLED",C,function()
        if C.applyPending then C:Apply()
        elseif C.barPending then C:RefreshBar();K:Signal("CHANNELS") end
        if C.bigfootDeferred then C.bigfootDeferred=false;C:ScheduleBigfoot() end
    end)
    if FCF_OpenTemporaryWindow then hooksecurefunc("FCF_OpenTemporaryWindow",function() K:After("chat-new",0,function() C:Apply() end) end) end
end,function() C:Apply() end)
