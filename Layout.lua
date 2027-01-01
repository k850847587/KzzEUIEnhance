local addon,A=...
local K,L,E=A.engine,A.L,EllesmereUI
if not K or A.layoutLoaded then return end
A.layoutLoaded=true

-- Match the mint K on the addon icon at unlock-overlay brightness.
local moverTint={r=131/255*.21,g=248/255*.21,b=194/255*.21}
local moverPrefix=L["KZZ EUI增强："]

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
        key="KzzEUI_"..key,label=moverPrefix..label,moverBg=moverTint,group=A.title,order=order,noResize=true,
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

local totemKey="HealingTotems"
local manaTexture
local watchedElements = { [chatDef.key] = chatDef }
local movers, pendingSync = {}, {}
local watchingMovers
local function refreshMover(def)
    if not E._unlockActive or InCombatLockdown() then return end
    local mover = movers[def.key]
    if mover then
        pendingSync[def.key] = mover._dragging
        if not mover._dragging then mover:Sync() end
    elseif not def.isHidden() then
        E:RegisterUnlockElements({def}, addon)
    end
end

local function queueMoverRefresh(def)
    if E._unlockActive then
        K:After(def.key .. "-mover", 0, function() refreshMover(def) end)
    end
end

local function watchMovers()
    if watchingMovers or not E._unlockAttachMover then return end
    watchingMovers = true
    hooksecurefunc(E, "_unlockAttachMover", function(mover, _, key)
        if type(key)=="string" and key:find("^KzzEUI_") then
            if mover._bg then mover._bg:SetAlpha(.72) end
            if key=="KzzEUI_"..totemKey then
                -- The icon-sized mover clips the normal wrapped label.
                if mover._label then mover._label:SetAlpha(0) end
                if not mover.healingTotemIcon then
                    local icon=mover:CreateTexture(nil,"ARTWORK")
                    icon:SetPoint("CENTER")
                    icon:SetTexture(manaTexture)
                    icon:SetTexCoord(.075,.925,.075,.925)
                    mover.healingTotemIcon=icon
                    local caption=mover:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
                    caption:SetPoint("BOTTOM",mover,"TOP",0,4)
                    caption:SetText(moverPrefix..L["治疗图腾增益"])
                end
                mover.healingTotemIcon:SetSize(mover:GetSize())
            elseif mover._label then
                mover._label:SetWordWrap(true)
                mover._label:SetNonSpaceWrap(true)
            end
        end
        local def = watchedElements[key]
        if not def or mover == movers[key] then return end
        movers[key] = mover
        mover:HookScript("OnDragStop", function()
            if pendingSync[key] then refreshMover(def) end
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
        sharedTip(K.Chat.toolboxButton,L["KZZ 工具箱"])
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
        queueMoverRefresh(chatDef)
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
    db.professionIcons=db.professionIcons or {size=K.db.experience.icons.size}
    db.professionIcons.show=nil
    return db.professionIcons
end
local editing=false
local items={
    {"arcanite",134459,L["奥金"]},{"saltShaker",132836,L["筛盐"]},
    {"diligentStudy",133740,L["潜心研究"]},
    {"mining","Interface\\Icons\\Trade_Mining",L["寻找矿脉"],true},
    {"herbalism","Interface\\Icons\\Trade_Herbalism",L["寻找草药"],true},
}
for _,item in ipairs(items) do
    local f=CreateFrame("Frame",nil,group)
    item.frame=f
    f.icon=CreateFrame("Frame",nil,f)
    f.icon:SetPoint("TOP")
    local texture=f.icon:CreateTexture(nil,"ARTWORK")
    texture:SetAllPoints();texture:SetTexture(item[2])
    f.texture=texture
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
        local gathering=item[4]
        local warning
        if gathering then warning=K.GatheringTracking.reminders[item[1]]
        elseif K.db.professionCooldowns[item[1]] then warning=K.ProfessionCooldowns.warnings[item[1]] end
        local visible=preview or (warning and not inCombat)
        f:SetShown(not not visible)
        if preview or not visible then K.ButtonGlow:Stop(f.icon) end
        if visible then
            local state=preview and L["预览"] or warning.badge and L["缺少物品"] or L["就绪"]
            local short=item[3]
            f.label:SetText((preview or warning.badge) and short.." · "..state or short)
            f.icon:SetSize(size,size)
            local texture=not preview and warning.icon or item[2]
            if item[1]=="diligentStudy" and C_Spell and C_Spell.GetSpellTexture and preview then
                texture=K.Number(C_Spell.GetSpellTexture(1225469),texture)
            end
            if texture~=f.textureID then f.texture:SetTexture(texture);f.textureID=texture end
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

for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
    K:On(event, A, function()
        if editing then
            A.DrawProfession()
        end
    end)
end
local function savedElement(owner, dbKey, key, label, order, opts)
    return E.MakeUnlockElement({
        key = key, label = moverPrefix .. label, moverBg = moverTint, group = A.title, order = order,
        noResize = true, noAnchorTo = true, noAnchorTarget = true, noInitHook = true,
        getFrame = function() return owner.frame end,
        getSize = function()
            if owner.frame then
                local w, h = owner.frame:GetSize()
                if opts.insets then
                    local left, right = opts.insets()
                    w = w - (left or 0) - (right or 0)
                end
                return w, h
            end
            return 0, 0
        end,
        getInsets = opts.insets,
        isHidden = opts.isHidden,
        loadPos = function()
            local pos = K.db and K.db[dbKey]
            if pos then return { point = pos.point, relPoint = pos.relative, x = pos.x, y = pos.y } end
        end,
        savePos = function(_, point, relative, x, y)
            if not point then return end
            local pos = K.db[dbKey]
            pos.point, pos.relative, pos.x, pos.y = point, relative or point, x, y
            if not E._unlockActive then owner:Position() end
        end,
        applyPos = function() owner:Position() end,
        clearPos = function() owner:ResetPosition() end,
    })
end

local shortcuts = K.Shortcuts
local shortcutsDef = savedElement(shortcuts, "shortcuts", "KzzEUI_Shortcuts", L["快捷按钮"], 713, {
    isHidden = function() return not (shortcuts.frame and shortcuts.frame:IsShown() and (shortcuts.visibleWidth or 0) > 0) end,
    insets = function()
        if shortcuts.frame and shortcuts.visibleWidth then
            return 0, shortcuts.frame:GetWidth() - shortcuts.visibleWidth, 0, 0
        end
    end,
})
watchedElements[shortcutsDef.key] = shortcutsDef
hooksecurefunc(shortcuts, "Apply", function() queueMoverRefresh(shortcutsDef) end)

local sets = A.EquipmentSets
local setsDef = savedElement(sets, "equipmentSets", "KzzEUI_EquipmentSets", L["装备切换按钮"], 714, {
    isHidden = function() return not (sets.frame and sets.frame:IsShown()) end,
})
watchedElements[setsDef.key] = setsDef
hooksecurefunc(sets, "Apply", function() queueMoverRefresh(setsDef) end)

for _, event in ipairs({"DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED"}) do
    K:On(event, chat, function()
        queueMoverRefresh(chatDef)
        queueMoverRefresh(shortcutsDef)
        queueMoverRefresh(setsDef)
    end)
end

K:On("PLAYER_LOGIN",A,function()
    syncChat()
    placeChat();placeProfession();A.DrawProfession()
    sets:Apply()
    E:RegisterUnlockElements({chatDef,profDef,shortcutsDef,setsDef},addon)
    E:RegisterUnlockModeListener(addon,function(active)
        editing=active
        if active then watchMovers() else placeChat();placeProfession() end
        A.DrawProfession()
        shortcuts.unlockEditing = active
        shortcuts:Apply()
        sets.unlockEditing = active
        sets:Apply()
    end)
end)

-- Use a separate EUI mover so editing the healing position never writes RF_RaidFrames.
local raidKey="RF_RaidFrames"
local raid={key="HealingRaid"}
A.HealingRaid=raid
local function raidElement()
    return E._unlockRegisteredElements and E._unlockRegisteredElements[raidKey]
end
local function healingDefault()
    return {point="CENTER",x=0,y=-150}
end
local function inBattleground()
    local _,kind=IsInInstance()
    return K.Plain(kind) and kind=="pvp"
end
local function healingRole()
    -- Battlegrounds can leave the player unassigned. Use the active talent
    -- profile there, independent of any manually selected stat display.
    if inBattleground() then return K.CharacterStats:GetProfile().autoMode=="heal" end
    local role=UnitGroupRolesAssigned("player")
    return K.Plain(role) and role=="HEALER"
end
function raid:TotemSettings()
    local box=_G.KzzRaidToolbox
    return box and box.Totems and box.db and box.db.totems
end

local function hiddenTotems()
    local db,opts=settings(),raid:TotemSettings()
    return not (db.healingRaidEnabled and db.healingTotemsEnabled and opts and opts.enabled)
end

local totemGhost,totemDef,placeTotem=anchor(totemKey,L["治疗图腾增益"],
    function() return {point="CENTER",x=0,y=-240} end,hiddenTotems,716)
totemGhost:EnableMouse(false)
local function sizeTotem()
    local _,_,_,size=_G.KzzRaidToolbox.Totems:IconLayout({})
    totemGhost:SetSize(size,size)
end

-- Keep the toolbox's saved anchor and six-icon editor independent of this mover.
local function positionTotems()
    local box=_G.KzzRaidToolbox
    local t=box and box.Totems
    if not t or not t.drag or t.moving or InCombatLockdown() then return end
    if not hiddenTotems() and not E._unlockActive and not box.Movers.editing and healingRole() then
        sizeTotem()
        placeTotem()
        local edge=t:Growth()=="LEFT" and "RIGHT" or "LEFT"
        t.frame:ClearAllPoints()
        t.frame:SetPoint(edge,totemGhost,edge)
        raid.totemPlaced=true
    elseif raid.totemPlaced then
        raid.totemPlaced=nil
        t.drag:Position()
    end
end

local function bindTotems()
    if not raid:TotemSettings() then return end
    local box=_G.KzzRaidToolbox
    local t=box.Totems
    for _,buff in ipairs(t.definitions) do
        if buff.key=="mana" then manaTexture="Interface\\Icons\\"..buff.icon;break end
    end
    sizeTotem()
    placeTotem()
    E:RegisterUnlockElements({totemDef},addon)
    -- The toolbox rebuilds its native aura rows on login, spec changes and combat exit.
    hooksecurefunc(t,"Apply",positionTotems)
    hooksecurefunc(t,"Create",function()
        -- Restore the live frame before the normal editor samples its center.
        if box.Movers.editing and raid.totemPlaced then positionTotems() end
    end)
    positionTotems()
end

local function hiddenRaidMover()
    return not settings().healingRaidEnabled or not raidElement()
end
local ghost,healingDef,placeGhost=anchor(raid.key,L["治疗团队框体"],healingDefault,hiddenRaidMover,715)
ghost:EnableMouse(false)

local function syncSize()
    local frame=raid.frame
    if not frame or InCombatLockdown() then return end
    local scale=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
    ghost:SetSize(math.max(10,frame:GetWidth()*scale),math.max(10,frame:GetHeight()*scale))
end
local function queueRaid()
    if raid.pending then return end
    raid.pending=true
    C_Timer.After(0,function()
        raid.pending=nil
        raid:Apply()
    end)
end
local function raidMoved(frame)
    -- EUI reapplies its size-tier position on roster and layout changes.
    if raid.placed and frame==raid.frame and not E._unlockActive then queueRaid() end
end
local function restoreRaid(def)
    raid.placed=false
    if E.UnlockAnchorPlaces and E.UnlockAnchorPlaces(raidKey) and E.ReapplyUnlockAnchor then
        E.ReapplyUnlockAnchor(raidKey)
    else
        def.applyPosition(raidKey)
    end
end
function raid:Apply()
    if InCombatLockdown() then return end
    positionTotems()
    local def=raidElement()
    if not def or not def.getFrame or not def.applyPosition then return end
    local frame=def.getFrame(raidKey)
    if not frame then return end
    local db=settings()
    if not db.healingRaidEnabled and not self.placed then return end
    -- Let EUI suspend its screen-edge anchor while this role owns the frame.
    -- The native anchor and the normal saved position stay in EUI's profile.
    if self.element~=def then
        local held=def.isPositionHeld
        def.isPositionHeld=function(key)
            return raid.placed or (held and held(key)) or false
        end
        self.element=def
    end
    if self.frame~=frame then
        self.frame=frame
        hooksecurefunc(frame,"SetPoint",raidMoved)
        frame:HookScript("OnShow",function()
            if settings().healingRaidEnabled then queueRaid() end
        end)
    end
    if E._unlockActive then
        if self.placed then restoreRaid(def) end
        syncSize()
        return
    end
    if db.healingRaidEnabled and healingRole() then
        local pos=db[raid.key] or healingDefault()
        local point,relative,relPoint,x,y=frame:GetPoint(1)
        local target=pos.relPoint or pos.point
        if point==pos.point and relative==UIParent and relPoint==target and x==pos.x and y==pos.y then
            self.placed=true
            return
        end
        self.placed=false
        frame:ClearAllPoints()
        frame:SetPoint(pos.point,UIParent,target,pos.x,pos.y)
        self.placed=true
    elseif self.placed then
        restoreRaid(def)
    end
end
local function talentsChanged()
    if inBattleground() then queueRaid() end
end
function raid:Update()
    if settings().healingRaidEnabled then
        K.CharacterStats:Subscribe(self,talentsChanged)
        placeGhost()
        syncSize()
    else
        K.CharacterStats:Unsubscribe(self)
    end
    self:Apply()
end
function raid:Settings() return settings() end

function raid:Status()
    if not raidElement() then return L["请先启用 EUI 团队框体。"] end
    if InCombatLockdown() then return L["战斗中，脱战后自动刷新框体位置。"] end
    if inBattleground() then
        if healingRole() then return L["战场中，当前为治疗天赋，使用治疗位置。"] end
        return L["战场中，未识别到治疗天赋，使用原位置。"]
    end
    if healingRole() then return L["当前职责为治疗，使用治疗团队框体位置。"] end
    return L["当前职责为坦克、输出或未分配，使用 EUI 原位置。"]
end
K:On("PLAYER_LOGIN",raid,function()
    bindTotems()
    E:RegisterUnlockElements({healingDef},addon)
    E:RegisterUnlockModeListener(addon.."HealingRaid",function(active)
        if active then
            raid:Apply()
            placeGhost()
            if not hiddenTotems() then sizeTotem();placeTotem() end
        else
            queueRaid()
        end
    end)
    -- The raid module registers its native container after its login layout pass.
    hooksecurefunc(E,"RegisterUnlockElements",function(_,elements)
        if not settings().healingRaidEnabled then return end
        for _,def in ipairs(elements or {}) do
            if def.key==raidKey then queueRaid();return end
        end
    end)
    raid:Update()
end)
-- Role assignment can change without a talent update. Check again after EUI
-- finishes its roster layout and after combat releases the protected headers.
for _,event in ipairs({"PLAYER_REGEN_ENABLED","PLAYER_ENTERING_WORLD","PLAYER_ROLES_ASSIGNED",
    "ROLE_CHANGED_INFORM","GROUP_ROSTER_UPDATE"}) do
    K:On(event,raid,function()
        if settings().healingRaidEnabled or raid.placed or raid.totemPlaced then queueRaid() end
    end)
end
