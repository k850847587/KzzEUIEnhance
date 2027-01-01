local _,A=...
if not A.engine or A.shared then return end
local K,L=A.engine,A.L
local W={index={},seen={},seenOrder={}}
K.Whispers=W
W.limits={threads=100,messages=1000,total=10000,text=4096}
local events={CHAT_MSG_WHISPER=false,CHAT_MSG_WHISPER_INFORM=true,
    CHAT_MSG_BN_WHISPER=false,CHAT_MSG_BN_WHISPER_INFORM=true}
local function text(value)
    return K.Plain(value) and type(value)=="string" and value~="" and value or nil
end
local function number(value)
    return K.Plain(value) and type(value)=="number" and value==value and value<math.huge and value>-math.huge and value or nil
end
local function call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c=pcall(fn,...);if ok then return a,b,c end
end
local function stamp() return number(call(GetServerTime)) or number(call(time)) or 0 end
local function cutFront(array,count)
    local size=#array;count=math.min(count,size)
    for i=1,size-count do array[i]=array[i+count] end
    for i=size-count+1,size do array[i]=nil end
end
local function realm() return (text(call(GetNormalizedRealmName)) or text(call(GetRealmName)) or ""):gsub("%s+","") end
function W:Owner()
    if self.owner then return self.owner end
    local guid=text(call(UnitGUID,"player"))
    if guid then self.owner=guid;return guid end
    local name=text(call(UnitName,"player"))
    if name and realm()~="" then self.owner=name.."-"..realm();return self.owner end
end
function W:Trim()
    while #self.store.threads>self.limits.threads do
        local removed=table.remove(self.store.threads)
        self.index[removed.id]=nil;self.total=self.total-#removed.messages
    end
    for i=#self.store.threads,1,-1 do
        if self.total<=self.limits.total then break end
        local thread=self.store.threads[i]
        local remove=math.min(#thread.messages,self.total-self.limits.total)
        cutFront(thread.messages,remove);self.total=self.total-remove
        thread.unread=math.min(thread.unread or 0,#thread.messages)
        if #thread.messages==0 then self.index[thread.id]=nil;table.remove(self.store.threads,i) end
    end
end
function W:Store()
    if self.store then return self.store end
    local owner=self:Owner();if not owner then return end
    local profiles=K.db.whispers.characters
    local store=type(profiles[owner])=="table" and profiles[owner] or {}
    profiles[owner]=store;store.threads=type(store.threads)=="table" and store.threads or {}
    self.store=store;self.total=0
    local valid={}
    for _,thread in ipairs(store.threads) do
        if type(thread)=="table" and text(thread.id) and text(thread.name) and not self.index[thread.id]
            and (thread.kind=="WHISPER" or thread.kind=="BN_WHISPER") and type(thread.messages)=="table" then
            local messages={}
            for i=math.max(1,#thread.messages-self.limits.messages+1),#thread.messages do
                local message=thread.messages[i]
                if type(message)=="table" and text(message.text) and number(message.at) then
                    messages[#messages+1]={text=message.text:sub(1,self.limits.text),at=message.at,out=message.out==true}
                end
            end
            if #messages>0 then
                thread.messages=messages;thread.last=messages[#messages].at
                thread.display=text(thread.display) or thread.name;thread.class=text(thread.class)
                thread.battleTag=text(thread.battleTag);thread.accountID=number(thread.accountID)
                thread.unread=math.floor(K.Clamp(thread.unread,0,#messages))
                valid[#valid+1]=thread;self.index[thread.id]=thread;self.total=self.total+#messages
            end
        end
    end
    store.threads=valid;self:Trim()
    return store
end
function W:Peer(event,sender,guid,accountID)
    local name=text(sender);if not name then return end
    if event=="CHAT_MSG_BN_WHISPER" or event=="CHAT_MSG_BN_WHISPER_INFORM" then
        local id=number(accountID)
        local info=id and call(C_BattleNet and C_BattleNet.GetAccountInfoByID,id)
        info=K.Plain(info) and type(info)=="table" and info or nil
        local tag=info and text(info.battleTag)
        return {id="bn:"..(tag or name):lower(),name=name,display=info and text(info.accountName) or name,
            kind="BN_WHISPER",battleTag=tag,accountID=id}
    end
    local full=name
    if not full:find("-",1,true) and realm()~="" then full=full.."-"..realm() end
    local class;guid=text(guid)
    if guid then local _,value=call(GetPlayerInfoByGUID,guid);class=text(value) end
    return {id="player:"..full:lower(),name=full,display=name,kind="WHISPER",class=text(class)}
end
function W:Unread()
    local count=0
    for _,thread in ipairs(self.store and self.store.threads or {}) do count=count+(thread.unread or 0) end
    return count
end
function W:MarkRead(id)
    local thread=self.index[id]
    if not thread or thread.unread==0 then return end
    thread.unread=0
end
function W:MarkAllRead()
    local store=self:Store();if not store then return false end
    local changed=false
    for _,thread in ipairs(store.threads) do
        if thread.unread>0 then thread.unread=0;changed=true end
    end
    return changed
end
function W:Capture(event,...)
    if not self.active or events[event]==nil or K.Chat:Locked() then return false end
    local message,sender=...;message=text(message)
    if not message or not text(sender) then return false end
    local peer=self:Peer(event,sender,select(12,...),select(13,...))
    if not peer or not self:Store() then return false end
    local lineID=number(select(11,...))
    local token=lineID and lineID>0 and (event..":"..lineID) or nil
    if token and self.seen[token] then return false end
    if token then
        self.seen[token]=true;self.seenOrder[#self.seenOrder+1]=token
        if #self.seenOrder>200 then self.seen[table.remove(self.seenOrder,1)]=nil end
    end
    local thread=self.index[peer.id]
    if thread then
        for i,item in ipairs(self.store.threads) do if item==thread then table.remove(self.store.threads,i);break end end
        for _,key in ipairs({"display","class","battleTag","accountID"}) do if peer[key]~=nil then thread[key]=peer[key] end end
    else thread=peer;thread.messages={};thread.unread=0;self.index[peer.id]=thread end
    table.insert(self.store.threads,1,thread)
    local entry={text=message:sub(1,self.limits.text),at=stamp(),out=events[event]}
    thread.messages[#thread.messages+1]=entry;thread.last=entry.at;self.total=self.total+1
    if #thread.messages>self.limits.messages then
        local remove=#thread.messages-self.limits.messages;cutFront(thread.messages,remove);self.total=self.total-remove
    end
    local viewing=self.IsViewing and self:IsViewing(thread.id)
    if not entry.out and not viewing then thread.unread=math.min(#thread.messages,(thread.unread or 0)+1) end
    if viewing then thread.unread=0 end
    self:Trim()
    if not entry.out and not viewing and K.db.whispers.sound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then
        call(PlaySound,SOUNDKIT.TELL_MESSAGE,"Master")
    end
    K:Signal("WHISPERS",thread.id,entry);return true
end
function W:Delete(id)
    if not self:Store() then return end
    if id then
        local thread=self.index[id];if not thread then return end
        self.total=self.total-#thread.messages;self.index[id]=nil
        for i,item in ipairs(self.store.threads) do if item==thread then table.remove(self.store.threads,i);break end end
    else self.store.threads={};self.index={};self.total=0 end
    K:Signal("WHISPERS")
end
function W:ResolveAccount(thread)
    local api=C_BattleNet
    if not api or not thread.battleTag then return nil end
    local current=number(thread.accountID) and call(api.GetAccountInfoByID,thread.accountID)
    if K.Plain(current) and type(current)=="table" and text(current.battleTag)==thread.battleTag then return thread.accountID, current end
    local count=number(call(BNGetNumFriends)) or 0
    for i=1,math.min(count,300) do
        local info=call(api.GetFriendAccountInfo,i)
        if K.Plain(info) and type(info)=="table" and text(info.battleTag)==thread.battleTag then
            local id=number(info.bnetAccountID);if id then thread.accountID=id;return id, info end
        end
    end
end
function W:ResolveBattleNetTarget(thread)
    local accountID, account = self:ResolveAccount(thread)
    if not accountID then return end

    -- The chat box displays and resolves a name. Match it back to the live
    -- account so an ambiguous display name cannot select another contact.
    local lookup = BNet_GetBNetIDAccount or (C_AutoComplete and C_AutoComplete.GetAutoCompletePresenceID)
    local name = text(account.accountName)
    if name and number(call(lookup, name)) == accountID then return name end
    local tagName = thread.battleTag:match("^[^#]+")
    if tagName and tagName ~= name and number(call(lookup, tagName)) == accountID then return tagName end
end
function W:Reply(id)
    local thread=self.index[id or self.selected];if not thread then return false end
    if K.Chat and K.Chat:Locked() then K:Print(L["当前无法打开聊天输入框，请稍后再试。"]);return false end
    local target=thread.name
    if thread.kind=="BN_WHISPER" then
        target=self:ResolveBattleNetTarget(thread)
        if not target then K:Print(L["该战网联系人目前不可用。"]);return false end
    end
    if thread.kind=="WHISPER" and ChatFrameUtil and ChatFrameUtil.SendTell and not target:find("%s") then
        return pcall(ChatFrameUtil.SendTell,target)
    end
    local edit=call(ChatFrameUtil and ChatFrameUtil.ChooseBoxForSend or ChatEdit_ChooseBoxForSend) or ChatFrame1EditBox
    if not edit then return false end
    edit:SetAttribute("chatType",thread.kind);edit:SetAttribute("tellTarget",target)
    if edit.UpdateHeader then edit:UpdateHeader() else call(ChatEdit_UpdateHeader,edit) end
    local activate=ChatFrameUtil and ChatFrameUtil.ActivateChat or ChatEdit_ActivateChat
    if activate then activate(edit) else edit:Show();edit:SetFocus() end
    return true
end
function W:NameColor(thread)
    if thread.kind=="BN_WHISPER" then return 0,1,.965 end
    local class=thread.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[thread.class]
    if class then return class.r,class.g,class.b end
    return 1,1,1
end
function W:FormatMessage(message,thread,rich)
    local when=date and date("%m-%d %H:%M",message.at) or tostring(message.at)
    local name=thread.display or thread.name
    if thread.kind=="WHISPER" then name=name:match("^[^-]+") or name end
    local template=message.out and CHAT_WHISPER_INFORM_GET or CHAT_WHISPER_GET
    local fallback=message.out and L["你悄悄地对%s说："] or L["%s悄悄地说："]
    local r,g,b
    if message.out then r,g,b=136/255,136/255,136/255
    elseif thread.kind=="BN_WHISPER" then r,g,b=0,1,246/255
    else r,g,b=1,128/255,1 end
    local label="["..name.."]"
    if rich then
        local nr,ng,nb=self:NameColor(thread)
        if message.out then nr,ng,nb=r,g,b end
        local hex=string.format("%02x%02x%02x",math.floor(nr*255+.5),math.floor(ng*255+.5),math.floor(nb*255+.5))
        label="|Hkzzwhisper:"..thread.id.."|h[|cff"..hex..name.."|r]|h"
    end
    local ok,prefix=pcall(string.format,type(template)=="string" and template or fallback,label)
    if not ok then prefix=string.format(fallback,label) end
    local body=message.text
    if not rich then
        body=body:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|H.-|h(.-)|h","%1")
            :gsub("|T.-|t",""):gsub("|A.-|a","")
        return "["..when.."] "..prefix..body
    end
    return "|cffc0c0c0["..when.."]|r "..prefix..body,r,g,b
end
function W:Export(id)
    local thread=self.index[id or self.selected];if not thread then return "" end
    local lines={thread.display or thread.name}
    for _,message in ipairs(thread.messages) do
        lines[#lines+1]=self:FormatMessage(message,thread,false)
    end
    return table.concat(lines,"\n")
end
function W:Apply()
    local active=K.db.chat.enabled and K.db.whispers.enabled
    if active then self:Store() end
    if self.active==active then return end
    if active and not self.frame then
        self.frame=CreateFrame("Frame")
        self.frame:SetScript("OnEvent",function(_,event,...) W:Capture(event,...) end)
    end
    if self.frame then
        self.frame:UnregisterAllEvents()
        if active then for event in pairs(events) do pcall(self.frame.RegisterEvent,self.frame,event) end end
    end
    self.active=active and true or false;K:Signal("WHISPERS")
end
K:RegisterModule("Whispers",function()
    K:On("PLAYER_LOGIN",W,function() W:Apply() end)
end)
