local L=select(2,...).L
local _,A=...
if not A.engine or A.shared then return end
local K=A.engine
local E={icons={},bars={},generation=0}
K.ExperienceBuffs=E
local names={
    ["精神饱满"]="sleep",["Well-Rested"]="sleep",["Well Rested"]="sleep",
    ["温馨营火"]="camp",["Cozy Campfire"]="camp",
    ["强化休息"]="restLock",["Enhanced Rest"]="restLock",
}
local cities={
    ["暴风城"]=true,["暴風城"]=true,["Stormwind City"]=true,["铁炉堡"]=true,["鐵爐堡"]=true,["Ironforge"]=true,
    ["达纳苏斯"]=true,["達納蘇斯"]=true,["Darnassus"]=true,["奥格瑞玛"]=true,["奧格瑪"]=true,["Orgrimmar"]=true,
    ["雷霆崖"]=true,["Thunder Bluff"]=true,["幽暗城"]=true,["Undercity"]=true,
}
local cityMaps={[1453]=true,[1454]=true,[1455]=true,[1456]=true,[1457]=true,[1458]=true}
local reminderIcons={
    {key="tent",icon=1001982},{key="sleep",icon=132802},
    {key="mining",icon="Interface\\Icons\\Trade_Mining"},
    {key="herbalism",icon="Interface\\Icons\\Trade_Herbalism"},
    {key="arcanite",icon=134459}, {key="saltShaker",icon=132836},
    {key="legacyPoints",icon="Interface\\Icons\\INV_Misc_Book_11"},
}
local reminderLabelGap=5
local legacyPreview={label=L["传承点"],badge="2"}
local eventNames={"PLAYER_ENTERING_WORLD","PLAYER_UPDATE_RESTING","PLAYER_STARTED_MOVING","PLAYER_STOPPED_MOVING",
    "ZONE_CHANGED","ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA",
    "PLAYER_XP_UPDATE","UPDATE_EXHAUSTION","PLAYER_LEVEL_UP",
    "PLAYER_DEAD","PLAYER_ALIVE","ADDON_RESTRICTION_STATE_CHANGED"}
local unitEvents={"UNIT_AURA","UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_CHANNEL_STOP","UNIT_SPELLCAST_CHANNEL_UPDATE"}
local function num(v)
    if not K.Plain(v) or type(v)~="number" or v~=v or v==math.huge or v==-math.huge then return nil end
    return v
end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c=pcall(fn,...);if ok then return a,b,c end
end
local function word(v) return K.Plain(v) and type(v)=="string" and v or nil end
local function cancel(timer) if timer and timer.Cancel then timer:Cancel() end end
local function remaining(entry)
    if type(entry)~="table" or not entry.expires or not entry.duration or entry.duration<=0 then return nil end
    return math.max(0,entry.expires-GetTime())
end
local function atMaxLevel(newLevel)
    local level=num(newLevel) or num(call(UnitLevel,"player"))
    local check=IsPlayerAtEffectiveMaxLevel or (GameRulesUtil and GameRulesUtil.IsPlayerAtEffectiveMaxLevel)
    local effective=call(check)
    -- Forever's Classic level cap is 60; the native check also handles lower effective caps.
    return K.Plain(effective) and effective==true or level and level>=60 or false
end
function E:IsMaxLevel()
    if self.atMaxLevel==nil then self.atMaxLevel=atMaxLevel() end
    return self.atMaxLevel
end
function E:UpdateLevel(newLevel)
    self.atMaxLevel=atMaxLevel(newLevel)
    if self.atMaxLevel then self:Stop() end
    K:Signal("EXPERIENCE_AVAILABILITY")
end
local function inInstance()
    local inside,kind=call(IsInInstance)
    if not K.Plain(inside) or not K.Plain(kind) then return true end
    return inside==true and kind~="none"
end
function E:IsInInstance()
    if self.inInstance==nil then self.inInstance=inInstance() end
    return self.inInstance
end
function E:IsAvailable()
    return not self:IsMaxLevel() and not self:IsInInstance()
end
function E:UpdateLocation()
    local previous=self.inInstance
    self.inInstance=inInstance()
    if self.inInstance then self:Stop()
    elseif previous and K.ready then self:Apply() end
    K:Signal("EXPERIENCE_AVAILABILITY")
end
function E:CanRead()
    if not self:IsAvailable() or InCombatLockdown() then return false end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok,restricted=pcall(C_Secrets.ShouldAurasBeSecret)
        if not ok or not K.Plain(restricted) or restricted~=false then return false end
    end
    if UnitAffectingCombat then
        local fighting=call(UnitAffectingCombat,"player")
        if not K.Plain(fighting) or fighting~=false then return false end
    end
    return true
end
function E:ReadRestedPercent()
    if not self:CanRead() or type(GetXPExhaustion)~="function" or type(UnitXPMax)~="function" then return nil end
    local ok,rested=pcall(GetXPExhaustion)
    local maxOK,total=pcall(UnitXPMax,"player")
    if not ok or not maxOK or not K.Plain(rested) then return nil end
    local amount=rested==nil and 0 or num(rested)
    total=num(total)
    if amount and amount>=0 and total and total>0 then return amount/total*100 end
end
function E:Scan()
    if not self:CanRead() or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then return nil end
    local state={complete=true}
    for _,filter in ipairs({"HELPFUL","HARMFUL"}) do
        for i=1,80 do
            local ok,aura=pcall(C_UnitAuras.GetAuraDataByIndex,"player",i,filter)
            if not ok or not K.Plain(aura) then return nil end
            if not aura then break end
            local name,id=word(aura.name),num(aura.spellId)
            if not name and not id then state.complete=false end
            local key=name and names[name] or id==429959 and "sleep"
            if key then
                local stacks=K.Plain(aura.applications) and (num(aura.applications) or 1) or nil
                state[key]={stacks=stacks and math.max(1,stacks),expires=num(aura.expirationTime),
                    duration=num(aura.duration),icon=num(aura.icon)}
            end
        end
    end
    if state.complete then
        for _,key in ipairs({"sleep","camp","restLock"}) do if not state[key] then state[key]=false end end
    end
    return state
end
function E:IsCapitalCity()
    if cities[word(call(GetRealZoneText))] then return true end
    local mapID=num(call(C_Map and C_Map.GetBestMapForUnit,"player"))
    return cityMaps[mapID]==true
end
function E:Sleeping()
    if not self:CanRead() then return false end
    if call(UnitIsDeadOrGhost,"player")==true then return false end
    if UnitChannelInfo then
        local ok,name,_,_,startMS,_,_,_,id=pcall(UnitChannelInfo,"player")
        if ok and word(name) then
            local bagName,bagID=call(C_Item and C_Item.GetItemSpell or GetItemSpell,211527)
            id,bagID=num(id),num(bagID);bagName=word(bagName)
            if id==429961 or id and bagID and id==bagID or bagName and name==bagName then
                local start=num(startMS);return true,start and start/1000
            end
        end
    end
    if call(IsResting)~=true or call(IsIndoors)==true or call(UnitOnTaxi,"player")==true then return false end
    local speed=num(call(GetUnitSpeed,"player"));if speed and speed>0 then return false end
    if self:IsCapitalCity() then return false end
    for _,fn in ipairs({GetSubZoneText or false,GetMinimapZoneText or false}) do
        local text=word(call(fn))
        if text then
            text=text:lower()
            for _,part in ipairs({"旅店","旅馆","旅館","客栈","客棧","酒馆","酒館","inn","tavern"}) do
                if text:find(part,1,true) then return false end
            end
        end
    end
    return true
end
function E:StopSleep()
    self.sleeping,self.cycleStart,self.lastStacks,self.lastExpiration,self.fullReady=false,nil,nil,nil,false
    if K.db then K.db.experience.sleepCycle=nil end
end
function E:UpdateSleep(state,event)
    local asleep,start=self:Sleeping()
    if event=="PLAYER_DEAD" or not asleep then self:StopSleep();return end
    local buff=type(state.sleep)=="table" and state.sleep
    local stacks
    if buff then stacks=buff.stacks elseif state.sleep==false then stacks=0 end
    if stacks then stacks=math.min(3,stacks) end
    local expiration=buff and buff.expires
    local now=GetTime()
    if not self.sleeping then
        local saved=K.db.experience.sleepCycle
        local guid=word(call(UnitGUID,"player"))
        if not start and guid and saved and saved.guid==guid and num(saved.start) and saved.start<=now
            and num(saved.server) and num(call(GetServerTime)) and GetServerTime()-saved.server<300 then start=saved.start end
        self.cycleStart=start and math.min(start,now) or now
        self.cycleStart=self.cycleStart+math.floor(math.max(0,now-self.cycleStart)/60)*60
        self.sleeping,self.fullReady=true,false
    elseif self.lastStacks and stacks and stacks~=self.lastStacks then
        self.cycleStart=now;self.fullReady=stacks>=3 and stacks>self.lastStacks
        if stacks>self.lastStacks and K.db.experience.announce and UIErrorsFrame then
            UIErrorsFrame:AddMessage(stacks>=3 and L["睡袋已满 3/3 层，可以起身了"] or L["睡袋：已获得第 "]..stacks..L[" 层"],.4,1,.6)
        end
    elseif stacks and stacks>=3 and not self.fullReady and expiration and self.lastExpiration
        and expiration>self.lastExpiration+1 then
        self.fullReady=true
        if K.db.experience.announce and UIErrorsFrame then UIErrorsFrame:AddMessage(L["睡袋：3/3 层已刷新，可以起身了"],.4,1,.6) end
    end
    self.lastStacks=stacks;self.lastExpiration=expiration
    K.db.experience.sleepCycle={start=self.cycleStart,server=num(call(GetServerTime)),guid=word(call(UnitGUID,"player"))}
end
function E:Create()
    if self.iconsFrame then return end
    self.iconsFrame=CreateFrame("Frame","KzzToolboxExperienceIcons",UIParent)
    self.barsFrame=CreateFrame("Frame","KzzToolboxExperienceBars",UIParent)
    for _,f in ipairs({self.iconsFrame,self.barsFrame}) do f:SetFrameStrata("MEDIUM");f:EnableMouse(false);f:Hide() end
    self.iconsOwner,self.barsOwner={},{}
    self.iconsDrag=K.Movers:Create("reminderIcons",self.iconsFrame,self.iconsOwner,"KzzToolboxExperienceIconsMover")
    self.barsDrag=K.Movers:Create("experienceBars",self.barsFrame,self.barsOwner,"KzzToolboxExperienceBarsMover")
    for _,entry in ipairs(reminderIcons) do
        local f=CreateFrame("Frame",nil,self.iconsFrame);self.icons[entry.key]=f
        f.icon=f:CreateTexture(nil,"ARTWORK");f.icon:SetAllPoints(f);f.icon:SetTexture(entry.icon)
        -- WA zoom 0.3: texture width = 1 - 0.5 * zoom.
        f.icon:SetTexCoord(.075,.925,.075,.925)
        f.label=f:CreateFontString(nil,"OVERLAY","GameFontNormal");f.label:SetPoint("TOP",f,"BOTTOM",0,-reminderLabelGap)
        if entry.key=="sleep" or entry.key=="saltShaker" or entry.key=="legacyPoints" then
            f.count=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
            f.count:SetPoint("TOPRIGHT",f,"TOPRIGHT",-2,-2);f.count:SetTextColor(1,1,1,1)
        end
        f:Hide()
    end
    self.iconsDrag:Position()
    for _,key in ipairs({"camp","sleep"}) do
        local row=CreateFrame("Frame",nil,self.barsFrame);self.bars[key]=row
        row.icon=row:CreateTexture(nil,"ARTWORK");row.icon:SetTexture(key=="camp" and 135805 or 133662)
        row.icon:SetTexCoord(.075,.925,.075,.925)
        row.track=CreateFrame("StatusBar",nil,row);row.track:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        row.track:SetMinMaxValues(0,1)
        row.background=row.track:CreateTexture(nil,"BACKGROUND");row.background:SetAllPoints(row.track)
        row.background:SetColorTexture(.015,.02,.03,.65)
        row.title=row.track:CreateFontString(nil,"OVERLAY","GameFontNormal")
        row.time=row.track:CreateFontString(nil,"OVERLAY","GameFontNormal")
        row.title:SetTextColor(1,1,1,1);row.time:SetTextColor(1,1,1,1)
        row:Hide()
    end
end
function E:Place(frame,objects,w,h,gap,growth)
    local count=#objects
    local horizontal=growth=="LEFT" or growth=="RIGHT"
    frame:SetSize(horizontal and math.max(1,count)*w+math.max(0,count-1)*gap or w,
        horizontal and h or math.max(1,count)*h+math.max(0,count-1)*gap)
    for i,object in ipairs(objects) do
        local index=(growth=="LEFT" or growth=="UP") and count-i or i-1
        object:ClearAllPoints();object:SetPoint("TOPLEFT",frame,"TOPLEFT",horizontal and index*(w+gap) or 0,
            horizontal and 0 or -index*(h+gap));object:Show()
    end
end
function E:Warnings(state,preview)
    if preview then return {tent=L["帐篷"],sleep=L["睡袋"]},1 end
    if not self:IsAvailable() then return {} end
    if not state or not state.complete or call(UnitIsDeadOrGhost,"player")==true then return {} end
    local result={}
    local stacks=state.sleep==false and 0 or type(state.sleep)=="table" and num(state.sleep.stacks) or nil
    if stacks and stacks<3 then result.sleep=L["睡袋"] end
    local rested=num(state.restedPercent)
    if state.restLock==false and state.camp==false and rested and rested<=5 then result.tent=L["帐篷"] end
    return result,stacks
end
function E:BarModels(state,preview)
    local now=GetTime()
    if preview then
        local deadline=self.previewUntil or now+15
        return {
            camp={name=L["营火"],expires=deadline+33,duration=60},
            sleep={name=L["睡袋 1/3 → 2层"],expires=deadline+21,duration=60,stacks=1},
        }
    end
    local models={}
    if not state then return models end
    if type(state.camp)=="table" and state.restLock==false and remaining(state.camp) and remaining(state.camp)>0 then
        models.camp={name=L["营火"],expires=state.camp.expires,duration=state.camp.duration}
    end
    if self.sleeping and self.cycleStart then
        local stacks=self.lastStacks
        local name=not stacks and L["睡袋 · 层数读取中"] or stacks>=3 and L["睡袋 3/3 · 刷新中"]
            or L["睡袋 "]..stacks.."/3 → "..(stacks+1)..L["层"]
        models.sleep={name=self.fullReady and L["睡袋 3/3 层已刷新"] or name,expires=self.cycleStart+60,duration=60,
            done=self.fullReady,stacks=stacks}
    end
    return models
end
function E:IconSizes()
    local icons=K.db.experience.icons
    local size=math.floor(K.Clamp(icons.size,16,100)+.5)
    local automatic=math.max(8,math.floor(size/4))
    local fontSize=math.floor(K.Clamp(K.Number(icons.labelFontSize,automatic),8,32)+.5)
    return size,fontSize
end
function E:UpdateIcons()
    if not K.db then return end
    local db=K.db.experience
    local safe=not InCombatLockdown()
    local editing=K.Movers:IsEditing()
    local preview=self.previewUntil and GetTime()<self.previewUntil
    local experience=editing or safe and db.icons.enabled and (preview or db.enabled and self.active) and self:IsAvailable()
    local gather=K.GatheringTracking
    local gathering=safe and not editing and gather and gather.inField
    local profession=K.ProfessionCooldowns
    local crafting=safe and not editing and profession and profession.eligible
    local legacy=editing and legacyPreview or safe and K.LegacyPointsReminder and K.LegacyPointsReminder.warning
    if not self.iconsFrame and not experience and not gathering and not crafting and not legacy then return end
    self:Create()
    local exp,stacks={},nil
    if experience then exp,stacks=self:Warnings(self.state,editing or preview) end
    local font=GameFontNormal:GetFont()
    local size,fontSize=self:IconSizes()
    local growth=db.icons.growth
    local horizontal=growth=="LEFT" or growth=="RIGHT"
    local customFont=K.Number(db.icons.labelFontSize)~=nil
    local height,extraGap=size+16,0
    local icons={}
    for _,entry in ipairs(reminderIcons) do
        local icon=self.icons[entry.key]
        local tracked=entry.key=="legacyPoints" and legacy or gathering and gather.warnings[entry.key]
            or crafting and profession.warnings[entry.key]
        local label=exp[entry.key] or tracked and tracked.label
        if label then
            icon:SetSize(size,size)
            if tracked then
                local texture=tracked.icon or entry.icon
                if icon.trackingTexture~=texture then
                    icon.trackingTexture=texture
                    icon.icon:SetTexture(texture)
                end
            end
            icon.label:SetFont(font,fontSize,"OUTLINE")
            icon.label:SetText(label)
            if not horizontal then
                height=math.max(height,size+reminderLabelGap+math.ceil(icon.label:GetStringHeight()))
            elseif customFont then
                extraGap=math.max(extraGap,math.ceil(icon.label:GetStringWidth())-size)
            end
            if icon.count then
                icon.count:SetFont(font,math.max(10,math.floor(size/3)),"OUTLINE")
                local count=entry.key=="sleep" and stacks and tostring(stacks) or tracked and tracked.badge
                icon.count:SetText(count or "")
            end
            icons[#icons+1]=icon
        else
            icon:Hide()
            K.ButtonGlow:Stop(icon)
            if icon.count then icon.count:SetText("") end
        end
    end
    self:Place(self.iconsFrame,icons,size,height,db.icons.spacing+extraGap,growth)
    if #icons==0 then self.iconsFrame:SetSize(size*2+db.icons.spacing,size+16) end
    self.iconsFrame:SetShown(#icons>0 or editing)
    local regions=editing and {} or nil
    for _,icon in ipairs(icons) do
        K.ButtonGlow:Start(icon)
        if regions then
            regions[#regions+1]=icon.icon
            regions[#regions+1]=icon.label
            if icon.count then regions[#regions+1]=icon.count end
        end
    end
    self.iconsDrag:Update(editing,regions and K.Movers:VisibleBounds(self.iconsFrame,regions))
end

function E:ApplyIcons()
    if self.iconsDrag then
        self.iconsDrag:Finish()
        self.iconsDrag:Position()
    end
    self:UpdateIcons()
end

function E:UpdateViews()
    local editing=K.Movers:IsEditing()
    if not editing and not self:IsAvailable() then self:Stop();return end
    if InCombatLockdown() then self:Pause();return end
    local preview=self.previewUntil and GetTime()<self.previewUntil
    if self.previewUntil and not preview then self.previewUntil=nil end
    local db=K.db.experience
    if not db.enabled and not preview and not editing then self:Stop();return end
    self:Create()
    self:UpdateIcons()
    local models=self:BarModels(self.state,editing or preview)
    local font=GameFontNormal:GetFont()
    local timed=false
    local length=math.floor(K.Clamp(db.bars.width,80,600)+.5)
    local thickness=math.floor(K.Clamp(db.bars.height,12,70)+.5)
    local vertical=db.bars.direction=="UP" or db.bars.direction=="DOWN"
    local rowWidth=vertical and math.max(72,thickness) or length+thickness+2
    local rowHeight=vertical and length+thickness+24 or thickness
    local barObjects={}
    for _,key in ipairs({"camp","sleep"}) do
        local row=self.bars[key];row:Hide()
        local model=models[key]
        if (db.bars.enabled or editing) and model then
            row:SetSize(rowWidth,rowHeight);row.icon:ClearAllPoints();row.track:ClearAllPoints()
            row.icon:SetSize(thickness,thickness)
            row.track:SetSize(vertical and thickness or length,vertical and length or thickness)
            if vertical then
                row.track:SetPoint("TOP",row,"TOP",0,0);row.icon:SetPoint("TOP",row.track,"BOTTOM",0,-2)
            else
                row.icon:SetPoint("TOPLEFT",row,"TOPLEFT",0,0);row.track:SetPoint("TOPLEFT",row.icon,"TOPRIGHT",2,0)
            end
            row.track:SetOrientation(vertical and "VERTICAL" or "HORIZONTAL")
            row.track:SetReverseFill(db.bars.direction=="LEFT" or db.bars.direction=="DOWN")
            local color=db.bars.colors[key];row.track:SetStatusBarColor(unpack(color))
            row.title:ClearAllPoints();row.time:ClearAllPoints()
            local textSize=math.floor(math.max(8,math.min(12,thickness*.45)))
            row.title:SetFont(font,textSize,"OUTLINE");row.time:SetFont(font,textSize,"OUTLINE")
            if vertical then
                row.title:SetPoint("TOP",row.icon,"BOTTOM",0,-1)
                row.title:SetText(key=="sleep" and (L["睡袋\n"]..(model.stacks or "?").."/3") or model.name)
                row.time:SetPoint("CENTER",row.track,"CENTER",0,0)
            else
                row.title:SetPoint("LEFT",row.track,"LEFT",4,0);row.title:SetText(model.name)
                row.time:SetPoint("RIGHT",row.track,"RIGHT",-4,0)
            end
            local left=math.max(0,model.expires-GetTime())
            local ratio=math.min(1,left/model.duration)
            row.track:SetValue(model.done and 1 or ratio)
            row.time:SetText(model.done and L["完成"] or left>0 and (math.ceil(left)..L["秒"]) or key=="sleep" and L["等待叠层"] or L["完成"])
            timed=timed or not model.done
            barObjects[#barObjects+1]=row
        end
    end
    self:Place(self.barsFrame,barObjects,rowWidth,rowHeight,db.bars.spacing,db.bars.growth)
    if #barObjects==0 then self.barsFrame:SetSize(rowWidth,rowHeight*2+db.bars.spacing) end
    self.barsFrame:SetShown(#barObjects>0)
    local regions=editing and {} or nil
    if regions then
        for _,row in ipairs(barObjects) do
            regions[#regions+1]=row.icon
            regions[#regions+1]=row.track
            regions[#regions+1]=row.title
            regions[#regions+1]=row.time
        end
    end
    self.barsDrag:Update(editing,regions and K.Movers:VisibleBounds(self.barsFrame,regions))
    local ticking=preview or timed and not editing
    if ticking and not self.ticker then
        self.ticker=C_Timer.NewTicker(.1,function() E:UpdateViews() end)
    elseif not ticking then cancel(self.ticker);self.ticker=nil end
end
function E:Refresh(event)
    if not self.active or InCombatLockdown() then if InCombatLockdown() then self:Pause() end;return end
    self.state=self:Scan()
    if self.state then
        self.state.restedPercent=self:ReadRestedPercent()
        self:UpdateSleep(self.state,event)
    else self:StopSleep() end
    self:UpdateViews()
end
function E:Hide()
    if K.Movers:IsEditing() then self:UpdateViews();return end
    if self.barsFrame then
        self.barsDrag:Update(false)
        self.barsFrame:Hide()
    end
    self:UpdateIcons()
end
function E:Stop()
    self.generation=self.generation+1;self.active=false;self.previewUntil=nil
    cancel(self.ticker);cancel(self.updateTimer)
    self.ticker,self.updateTimer=nil,nil
    if self.control then self.control:UnregisterAllEvents() end
    self:StopSleep();self.state=nil;self:Hide()
end
function E:Pause()
    self:Stop()
    local db=K.db.experience
    if db.enabled and (db.icons.enabled or db.bars.enabled) then
        self:Control();self.control:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end
function E:Control()
    if self.control then return end
    self.control=CreateFrame("Frame")
    self.control:SetScript("OnEvent",function(_,event,unit) E:Event(event,unit) end)
end
function E:Event(event,unit)
    if event=="PLAYER_REGEN_DISABLED" then self:Pause();return end
    if event=="PLAYER_REGEN_ENABLED" then self:Apply();return end
    if not self.active then return end
    if event:sub(1,5)=="UNIT_" and (not K.Plain(unit) or unit~="player") then return end
    if event=="PLAYER_XP_UPDATE" and (not K.Plain(unit) or unit~="player") then return end
    if event=="PLAYER_STARTED_MOVING" or event=="PLAYER_DEAD" then self:StopSleep() end
    if self.updateTimer then return end
    self.updateTimer=C_Timer.NewTimer(.15,function() E.updateTimer=nil;E:Refresh(event) end)
end
function E:Apply()
    if K.Movers:IsEditing() then
        self:Create();self.iconsDrag:Position();self.barsDrag:Position();self:UpdateViews()
        return
    end
    if not self:IsAvailable() then self:Stop();return end
    local db=K.db.experience
    if not db.enabled and self.previewUntil and GetTime()<self.previewUntil and not InCombatLockdown() then
        self:Create();self.iconsDrag:Position();self.barsDrag:Position();self:UpdateViews();return
    end
    if not db.enabled or not (db.icons.enabled or db.bars.enabled) then self:Stop();return end
    if InCombatLockdown() then self:Pause();return end
    self:Create();self.iconsDrag:Finish();self.barsDrag:Finish()
    self.iconsDrag:Position();self.barsDrag:Position()
    if not self.active then
        self:Control();self.control:UnregisterAllEvents();self.control:RegisterEvent("PLAYER_REGEN_DISABLED")
        for _,event in ipairs(eventNames) do pcall(self.control.RegisterEvent,self.control,event) end
        for _,event in ipairs(unitEvents) do pcall(self.control.RegisterUnitEvent,self.control,event,"player") end
        self.active=true;self:Refresh()
    else self:UpdateViews() end
end
function E:Preview()
    if not self:IsAvailable() then return false end
    if InCombatLockdown() then K:Print(L["脱战后可以预览经验 Buff。"]);return false end
    self:Create();self:Control();self.control:RegisterEvent("PLAYER_REGEN_DISABLED")
    self.previewUntil=GetTime()+15
    self.iconsDrag:Position();self.barsDrag:Position();self:UpdateViews();return true
end
function E:ResetPosition(which)
    local drag=which=="icons" and self.iconsDrag or self.barsDrag
    if drag then drag:Finish() end
    local db,defaults=K.db.experience[which],K.defaults.experience[which]
    for _,key in ipairs({"point","relative","x","y"}) do db[key]=defaults[key] end
    if which=="icons" then self:ApplyIcons() else self:Apply() end
end
