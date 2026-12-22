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
local function anchor(key,label,default,hidden,order,insets)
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
        getSize=function()
            local width, height = frame:GetSize()
            if insets then
                local left, right = insets()
                width = width - left - right
            end
            return width, height
        end,
        getInsets=insets,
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
local chatLeft, chatRight = 0, 0
local chat,chatDef,placeChat=anchor("ChatBar",L["聊天快捷条"],chatDefault,function()
    return not (K.Chat.bar and K.Chat.bar:IsShown())
end,710,function() return chatLeft, chatRight, 0, 0 end)

local chatMover, chatMoverDirty, watchingChatMover
local function refreshChatMover()
    if not E._unlockActive or InCombatLockdown() then return end
    if chatMover then
        chatMoverDirty = chatMover._dragging
        if not chatMoverDirty then chatMover:Sync() end
    elseif not chatDef.isHidden() then
        E:RegisterUnlockElements({chatDef}, addon)
    end
end

local function watchChatMover()
    if watchingChatMover or not E._unlockAttachMover then return end
    watchingChatMover = true
    hooksecurefunc(E, "_unlockAttachMover", function(mover, _, key)
        if key ~= chatDef.key or mover == chatMover then return end
        chatMover = mover
        mover:HookScript("OnDragStop", function()
            if chatMoverDirty then refreshChatMover() end
        end)
    end)
end

local function chatInsets(bar)
    local left, right = math.huge, -math.huge
    for _, button in ipairs({bar:GetChildren()}) do
        local art = button.icon or button.text
        if art and button:IsShown() and art:IsShown() then
            -- Both chat-bar builders center the art in buttons laid out from LEFT.
            -- Read the local offsets so chat-window movement cannot leave stale coordinates.
            local point, relative, relativePoint, x = button:GetPoint()
            if point == "LEFT" and relative == bar and relativePoint == "LEFT" then
                local width = button.icon and art:GetWidth() or art:GetStringWidth()
                if width > 0 then
                    local center = x + button:GetWidth() / 2
                    left = math.min(left, center - width / 2)
                    right = math.max(right, center + width / 2)
                end
            end
        end
    end
    if left <= right then return left, bar:GetWidth() - right end
    return 0, 0
end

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
local chatShown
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
    local shown = bar:IsShown()
    local width, height = bar:GetSize()
    local left, right = chatLeft, chatRight
    if shown then left, right = chatInsets(bar) end
    if left ~= chatLeft or right ~= chatRight then
        chatLeft, chatRight = left, right
        chat:SetClampRectInsets(left, -right, 0, 0)
        chatShown = nil
    end
    if shown ~= chatShown or width ~= chat:GetWidth() or height ~= chat:GetHeight() then
        chatShown = shown
        chat:SetSize(width, height)
        if E._unlockActive then K:After("eui-chat-mover", 0, refreshChatMover) end
    end
end
hooksecurefunc(K.Chat,"RefreshBar",syncChat)
for _, event in ipairs({"DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED"}) do
    K:On(event, chat, function()
        if E._unlockActive then K:After("eui-chat-mover", 0, refreshChatMover) end
    end)
end

local function defaultProfession()
    local old=K.db and K.db.experience.icons
    if old then return {point=old.point,relPoint=old.relative,x=old.x,y=old.y} end
    return {point="CENTER",x=0,y=180}
end
local group,profDef,placeProfession=anchor("Profession",L["专业提醒"],defaultProfession,
    function() return false end,711)
function A.IconSettings()
    local db=settings()
    db.professionIcons=db.professionIcons or {size=K.db.experience.icons.size}
    db.professionIcons.show=nil
    return db.professionIcons
end
local editing=false
local items={{"arcanite",134459,L["奥金"]},{"saltShaker",132836,L["筛盐"]}}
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
    local inCombat = InCombatLockdown()
    local preview = editing and not inCombat
    local size=K.Clamp(opts.size,16,100)
    local h=size+22
    local width=0
    for _,item in ipairs(items) do
        local f=item.frame
        local warning=K.ProfessionCooldowns.warnings[item[1]]
        local visible=preview or (warning and K.db.professionCooldowns[item[1]] and not inCombat)
        f:SetShown(not not visible)
        if preview or not visible then K.ButtonGlow:Stop(f.icon) end
        if visible then
            local state=preview and L["预览"] or warning.badge and L["缺少物品"] or L["就绪"]
            local short=item[3]
            f.label:SetText((preview or warning.badge) and short.." · "..state or short)
            f.icon:SetSize(size,size)
            if not preview then K.ButtonGlow:Start(f.icon) end
            local w=math.max(size,f.label:GetStringWidth()+6)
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

local results = K.LootRollResults
for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
    K:On(event, results, function()
        if editing then
            A.DrawProfession()
            results:Apply()
        end
    end)
end
local rollDef = E.MakeUnlockElement({
    key = "KzzEUI_RollResults", label = L["掷骰结果"], group = A.title, order = 712,
    noResize = true, noAnchorTo = true, noAnchorTarget = true, noInitHook = true,
    getFrame = function() return results.frame end,
    getSize = function()
        if results.frame then return results.frame:GetSize() end
        return K.Clamp(K.db.lootRoll.width, 250, 500), 0
    end,
    loadPos = function()
        local pos = K.db and K.db.lootRollResults
        if pos then return { point = pos.point, relPoint = pos.relative, x = pos.x, y = pos.y } end
    end,
    savePos = function(_, point, relative, x, y, sourcePoint)
        if not point then return end
        local pos = K.db.lootRollResults
        -- EUI reports the preview's center on save. Store its top left so the
        -- live window starts there when it has fewer rows than the preview.
        if sourcePoint and E._unlockActive and point == "CENTER" and relative == "CENTER" and results.frame then
            local w, h = results.frame:GetSize()
            point, x, y = "TOPLEFT", x - w / 2, y + h / 2
        end
        pos.point, pos.relative, pos.x, pos.y = point, relative or point, x, y
        if not E._unlockActive then results:Position() end
    end,
    applyPos = function() results:Position() end,
    clearPos = function() results:ResetPosition() end,
})

K:On("PLAYER_LOGIN",A,function()
    syncChat()
    placeChat();placeProfession();A.DrawProfession()
    E:RegisterUnlockElements({chatDef,profDef,rollDef},addon)
    E:RegisterUnlockModeListener(addon,function(active)
        editing=active
        if active then watchChatMover() else placeChat();placeProfession() end
        A.DrawProfession()
        results.unlockEditing = active
        results:Apply()
    end)
end)
