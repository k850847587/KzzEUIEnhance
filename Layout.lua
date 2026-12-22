local addon,A=...
local K,L,E=A.engine,A.L,EllesmereUI
if not K or A.layoutLoaded then return end
A.layoutLoaded=true

-- Keep independent screen anchors even when Toolbox rebuilds its chat bar.
local function settings()
    KzzEUIEnhanceDB=KzzEUIEnhanceDB or {}
    local db=KzzEUIEnhanceDB
    db.layout=db.layout or {}
    return db.layout
end
local function anchor(key,label,default,hidden,order)
    local frame=CreateFrame("Frame",nil,UIParent)
    frame:SetSize(280,26)
    frame:SetClampedToScreen(true)
    local function load()
        local pos=settings()[key]
        return pos and K.Copy(pos) or nil
    end
    local function apply()
        local pos=load() or default()
        frame:ClearAllPoints()
        frame:SetPoint(pos.point,UIParent,pos.relPoint or pos.point,pos.x,pos.y)
    end
    local def=E.MakeUnlockElement({
        key="KzzEUI_"..key,label=label,group=A.title,order=order,noResize=true,
        noAnchorTo=true,noAnchorTarget=true,
        getFrame=function() return frame end,
        getSize=function() return frame:GetSize() end,
        isHidden=hidden,
        savePos=function(_,point,relative,x,y)
            if not point then return end
            settings()[key]={point=point,relPoint=relative or point,x=x,y=y}
            if not E._unlockActive then apply() end
        end,
        loadPos=load,applyPos=apply,
        clearPos=function()
            settings()[key]=nil
            if key=="ChatBar" then settings().chatMigrated=true end
            apply()
        end,
    })
    return frame,def,apply
end
local function chatDefault()
    return {point="BOTTOMLEFT",x=32,y=230}
end
local chat,chatDef,placeChat=anchor("ChatBar",L["聊天快捷条"],chatDefault,function()
    return not K.db or not K.db.chat.enabled or not K.db.chat.quickBar
end,710)
local function sharedTip(button,caption)
    if not button or button.kzzLocalized then return end
    button.kzzLocalized=true
    button:SetScript("OnEnter",function(owner)
        GameTooltip:SetOwner(owner,"ANCHOR_TOP")
        GameTooltip:SetText(caption)
        if owner==K.Chat.toolboxButton then
            GameTooltip:AddLine(L["左键：|cffe96373打本工具箱|r"])
            GameTooltip:AddLine(L["右键：|cff57c3ed工具箱|r"])
        end
        GameTooltip:Show()
    end)
end
local function syncChat()
    local bar=K.Chat.bar
    if not bar or not K.db or InCombatLockdown() then return end
    local layout=settings()
    if not layout.ChatBar and not layout.chatMigrated then
        local c=K.db.chat
        local ref=c.barPosition=="INPUT" and ChatFrame1EditBox or ChatFrame1
        local pos=chatDefault()
        if ref and ref:GetLeft() and ref:GetTop() then
            local scale=ref:GetEffectiveScale()/UIParent:GetEffectiveScale()
            pos.x=ref:GetLeft()*scale+K.chatOrigin.x+(c.barX or 0)
            pos.y=ref:GetTop()*scale+K.chatOrigin.y+(c.barY or 0)
        end
        layout.ChatBar=pos
        layout.chatMigrated=true
        placeChat()
    end
    chat:SetSize(math.max(1,bar:GetWidth()),math.max(1,bar:GetHeight()))
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT",chat,"BOTTOMLEFT",0,0)
    if A.shared and GetLocale()=="enUS" then
        if K.Chat.whisperButton then
            K.Chat.whisperButton.text:SetText("W")
            sharedTip(K.Chat.whisperButton,L["密语记录"])
        end
        sharedTip(K.Chat.toolboxButton,"KZZ Toolbox")
        for _,b in ipairs(K.Chat.buttons) do
            if b.channel then
                b.text:SetText(L[b.channel.label])
                b.channel.name=L[b.channel.name]
                if not b.kzzLocalized then
                    b.kzzLocalized=true
                    b:SetScript("OnEnter",function(owner)
                        local entry=owner.channel
                        owner:SetAlpha(.82)
                        GameTooltip:SetOwner(owner,"ANCHOR_TOP")
                        GameTooltip:SetText(entry.name)
                        if entry.macro then
                            GameTooltip:AddLine(L["点击打开或关闭宏窗口。"],.7,.75,.8)
                        elseif entry.available then
                            if entry.channelName then GameTooltip:AddLine(entry.channelName,.7,.75,.8) end
                            GameTooltip:AddLine(L["点击选择频道并打开输入框。"],.7,.75,.8)
                        else
                            GameTooltip:AddLine(L["当前未加入此频道或不在对应队伍中。"],.7,.75,.8)
                        end
                        GameTooltip:Show()
                    end)
                end
            end
        end
    end
end
hooksecurefunc(K.Chat,"RefreshBar",syncChat)

local function defaultProfession()
    local old=K.db and K.db.experience.icons
    if old then return {point=old.point,relPoint=old.relative,x=old.x,y=old.y} end
    return {point="CENTER",x=0,y=180}
end
local group,profDef,placeProfession=anchor("Profession",L["专业提醒"],defaultProfession,
    function() return false end,711)
function A.IconSettings()
    local db=settings()
    db.professionIcons=db.professionIcons or {show=true,size=K.db.experience.icons.size}
    return db.professionIcons
end
local editing=false
local items={{"arcanite",134459,L["转化奥金"]},{"saltShaker",132836,L["筛盐器"]}}
for _,item in ipairs(items) do
    local f=CreateFrame("Frame",nil,group)
    item.frame=f
    f.icon=CreateFrame("Frame",nil,f)
    f.icon:SetPoint("TOP")
    local texture=f.icon:CreateTexture(nil,"ARTWORK")
    texture:SetAllPoints();texture:SetTexture(item[2])
    texture:SetTexCoord(.075,.925,.075,.925)
    f.label=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
    f.label:SetPoint("BOTTOM")
    f:Hide()
end
function A.DrawProfession()
    if not K.db then return end
    local opts=A.IconSettings()
    local size=K.Clamp(opts.size,16,100)
    local h=opts.show and size+22 or 22
    local width=0
    for _,item in ipairs(items) do
        local f=item.frame
        local warning=K.ProfessionCooldowns.warnings[item[1]]
        local visible=editing or (warning and K.db.professionCooldowns[item[1]] and not InCombatLockdown())
        f:SetShown(not not visible)
        if editing or not visible or not opts.show then K.ButtonGlow:Stop(f.icon) end
        if visible then
            local state=editing and L["预览"] or warning.badge and L["缺少物品"] or L["就绪"]
            local short=item[1]=="arcanite" and L["奥金"] or L["筛盐"]
            local title=opts.show and short or item[3]
            if not opts.show or editing or warning.badge then title=title.." · "..state end
            f.label:SetText(title)
            f.icon:SetShown(opts.show);f.icon:SetSize(size,size)
            if opts.show and not editing then K.ButtonGlow:Start(f.icon) end
            local w=math.max(opts.show and size or 0,f.label:GetStringWidth()+6)
            f:SetSize(w,h);f:ClearAllPoints();f:SetPoint("RIGHT",group,"RIGHT",-width,0)
            width=width+w+2
        end
    end
    group:SetSize(math.max(1,width),h)
    group:SetShown(width>0)
end
-- The shared module still owns profession detection and cooldown timers.
if A.shared then
    hooksecurefunc(K.ExperienceBuffs,"UpdateIcons",function(self)
        for _,entry in ipairs(items) do
            local icon=self.icons and self.icons[entry[1]]
            if icon then icon:Hide();K.ButtonGlow:Stop(icon) end
        end
    end)
end
hooksecurefunc(K.ProfessionCooldowns,"Refresh",A.DrawProfession)
K:On("PLAYER_LOGIN",A,function()
    syncChat()
    placeChat();placeProfession();A.DrawProfession()
    E:RegisterUnlockElements({chatDef,profDef},addon)
    E:RegisterUnlockModeListener(addon,function(active)
        editing=active
        if not active then placeChat();placeProfession() end
        A.DrawProfession()
    end)
end)
