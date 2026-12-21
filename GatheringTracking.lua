local _,A=...
if not A.engine or A.shared then return end
local K=A.engine
local G={warnings={},inField=false}
K.GatheringTracking=G

local professions={
    [186]={key="mining",label="采矿"},
    [182]={key="herbalism",label="草药"},
}
local trackers={[2580]=186,[2383]=182}
local scopeEvents={
    PLAYER_ENTERING_WORLD=true,ZONE_CHANGED=true,ZONE_CHANGED_INDOORS=true,ZONE_CHANGED_NEW_AREA=true,
    PLAYER_UPDATE_RESTING=true,PLAYER_REGEN_DISABLED=true,PLAYER_REGEN_ENABLED=true,
    PLAYER_DEAD=true,PLAYER_ALIVE=true,PLAYER_UNGHOST=true,
}
local trackingEvents={"MINIMAP_UPDATE_TRACKING","SKILL_LINES_CHANGED","SPELLS_CHANGED"}

local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g end
end

local function readableTable(value)
    return K.Plain(value) and type(value)=="table" and (not canaccesstable or canaccesstable(value))
end

function K:ProfessionRanks(professions)
    local ranks={}
    local function remember(id,rank)
        id,rank=K.Number(id),K.Number(rank)
        if id and professions[id] and rank and rank>0 and not ranks[id] then ranks[id]=rank end
    end
    local function recordLine(id,info)
        if readableTable(info) and K.Plain(info.isHeader) and info.isHeader~=true then
            remember(id,info.rank)
        end
    end
    local skills=C_SkillInfo
    if skills and skills.GetSkillLineInfoByID then
        for id in pairs(professions) do recordLine(id,read(skills.GetSkillLineInfoByID,id)) end
    elseif skills and skills.GetSkillLineInfo then
        local count=K.Number(read(skills.GetNumSkillLines),0)
        for index=1,count do
            local info=read(skills.GetSkillLineInfo,index)
            if readableTable(info) then recordLine(info.skillID,info) end
        end
    end
    local first,second=read(GetProfessions)
    for _,index in pairs({first,second}) do
        if K.Plain(index) and type(index)=="number" then
            local _,_,rank,_,_,_,id=read(GetProfessionInfo,index)
            remember(id,rank)
        end
    end
    return ranks
end

local function canShowOtherReminders()
    if not K:CanConfigure() then return false end
    if UnitAffectingCombat then
        local fighting=read(UnitAffectingCombat,"player")
        if not K.Plain(fighting) or fighting~=false then return false end
    end
    local instance,dead=read(IsInInstance),read(UnitIsDeadOrGhost,"player")
    if not K.Plain(instance) or instance~=false or not K.Plain(dead) or dead==true then return false end
    if K.ExperienceBuffs:IsCapitalCity() then return true end
    local outdoors,resting=read(IsOutdoors),read(IsResting)
    return K.Plain(outdoors) and outdoors==true and K.Plain(resting) and resting~=true
end

local function watchScope(frame)
    for event in pairs(scopeEvents) do pcall(frame.RegisterEvent,frame,event) end
end

local function trackingWarnings(learned)
    local count=K.Number(read(C_Minimap.GetNumTrackingTypes),0)
    local result={}
    for index=1,count do
        local info=read(C_Minimap.GetTrackingInfo,index)
        if not readableTable(info) or not K.Plain(info.spellID) then return {} end
        local id=trackers[K.Number(info.spellID)]
        if id and learned[id] then
            if not K.Plain(info.active) or info.active~=false then return {} end
            local def=professions[id]
            local icon=K.Plain(info.texture) and info.texture or nil
            result[def.key]={label=def.label,icon=icon}
        end
    end
    return result
end

function G:Refresh()
    self.warnings,self.inField={},false
    if K.db.gatheringTracking.enabled and canShowOtherReminders() then
        local known=K:ProfessionRanks(professions)
        self.inField=next(known)~=nil
        if self.inField then self.warnings=trackingWarnings(known) end
    end
    K.ExperienceBuffs:UpdateIcons()
end

function G:Apply()
    local enabled=K.db.gatheringTracking.enabled and C_Minimap
        and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo
    if enabled and not self.control then
        self.control=CreateFrame("Frame")
        self.control:SetScript("OnEvent",function(_,event)
            if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then G:Apply()
            else G:Refresh() end
        end)
    end
    if self.control then self.control:UnregisterAllEvents() end
    if not enabled then
        self.warnings,self.inField={},false
        K.ExperienceBuffs:UpdateIcons()
        return
    end
    if K:CanConfigure() then
        watchScope(self.control)
        for _,event in ipairs(trackingEvents) do pcall(self.control.RegisterEvent,self.control,event) end
    else
        self.control:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
    self:Refresh()
end



local P={warnings={}}
K.ProfessionCooldowns=P

local transmute={skill=171,rank=275,spell=17187}
local shaker={skill=165,rank=250,item=15846,spell=19566}
local watchedSkills={[transmute.skill]=true,[shaker.skill]=true}
local updateEvents={"SKILL_LINES_CHANGED","SPELLS_CHANGED","NEW_RECIPE_LEARNED","TRADE_SKILL_SHOW","TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_UPDATE","BAG_UPDATE_DELAYED","BAG_UPDATE_COOLDOWN","SPELL_UPDATE_COOLDOWN",
    "ADDON_RESTRICTION_STATE_CHANGED"}

local function number(value)
    if K.Plain(value) and type(value)=="number" and value==value and math.abs(value)~=math.huge then return value end
end

local function enabled(value)
    if K.Plain(value) then return value==true or value==1 end
end

local function ownProfession(trades)
    return trades and not enabled(read(trades.IsTradeSkillLinked)) and not enabled(read(trades.IsTradeSkillGuild))
end

local function learnedTransmute()
    local spell=transmute.spell
    local book=C_SpellBook
    if enabled(read(book and book.IsSpellKnown,spell)) or enabled(read(IsPlayerSpell,spell))
        or enabled(read(IsSpellKnown,spell)) or enabled(read(book and book.IsSpellInSpellBook,spell,nil,false)) then
        return true
    end
    local trades=C_TradeSkillUI
    if not ownProfession(trades) then return false end
    local recipe=read(trades.GetRecipeInfo,spell)
    return readableTable(recipe) and enabled(recipe.learned)
end

local function cooldownLeft(start,duration,now,rate)
    start,duration=number(start),number(duration)
    if not start or not duration or duration<0 then return end
    if duration<=1.5 then return 0 end
    rate=number(rate)
    if not rate or rate<=0 then rate=1 end
    local offset=start-now
    -- Legacy cooldown timestamps may wrap after roughly 49.7 days of uptime.
    if offset>2147483.648 then offset=offset-4294967.296 end
    return math.max(0,offset+duration/rate)
end

local function transmuteCooldown(now)
    local spell=transmute.spell
    local trades=C_TradeSkillUI
    if ownProfession(trades) then
        local left=number(read(trades.GetRecipeCooldown,spell))
        if left and left>0 then return left end
    end
    local spells=C_Spell
    local info=read(spells and spells.GetSpellCooldown,spell)
    local tracked
    if readableTable(info) then
        if K.Plain(info.isEnabled) and info.isEnabled==false then return end
        tracked=cooldownLeft(info.startTime,info.duration,now,info.modRate)
        if tracked and tracked>0 then return tracked end
    end
    local timer=read(spells and spells.GetSpellCooldownDuration,spell,true)
    if K.Plain(timer) and (type(timer)=="userdata" or readableTable(timer)) then
        local left=number(read(timer.GetRemainingDuration,timer))
        if left and left>=0 then return left end
    end
    if tracked==0 or (readableTable(info) and K.Plain(info.isActive) and info.isActive==false) then return 0 end
    local start,duration,usable=read(GetSpellCooldown,spell)
    if enabled(usable) then return cooldownLeft(start,duration,now) end
end

local function itemCooldown(fn,item,now)
    local start,duration,usable=read(fn,item)
    if enabled(usable) then return cooldownLeft(start,duration,now) end
end

local function shakerCooldown(now)
    return itemCooldown(C_Container and C_Container.GetItemCooldown,shaker.item,now)
        or itemCooldown(C_Item and C_Item.GetItemCooldown,shaker.item,now)
        or itemCooldown(GetItemCooldown,shaker.item,now)
end

function P:Schedule(due)
    if not due and not self.due or due and self.due and math.abs(due-self.due)<.5 then return end
    self.due=due
    if not due then K:CancelAfter("profession-cooldown-ready");return end
    K:After("profession-cooldown-ready",math.max(.1,due-GetTime()),function()
        self.due=nil;self:Refresh()
    end)
end

function P:Refresh()
    local settings=K.db.professionCooldowns
    local warnings,due={},nil
    local wasEligible=self.eligible
    self.eligible=false
    if (settings.arcanite or settings.saltShaker) and canShowOtherReminders() then
        local ranks=K:ProfessionRanks(watchedSkills)
        local now=GetTime()
        if settings.arcanite and (ranks[transmute.skill] or 0)>=transmute.rank and learnedTransmute() then
            self.eligible=true
            local left=transmuteCooldown(now)
            if left==0 then warnings.arcanite={label="奥金"}
            elseif left and left>0 then due=now+left+.2 end
        end
        if settings.saltShaker and (ranks[shaker.skill] or 0)>=shaker.rank then
            self.eligible=true
            local count=number(read(C_Item and C_Item.GetItemCount or GetItemCount,shaker.item,false,false,false,false))
            if count==0 then
                warnings.saltShaker={label="筛盐",badge="缺"}
            elseif count and count>0 then
                local left=shakerCooldown(now)
                if left==0 then warnings.saltShaker={label="筛盐"}
                elseif left and left>0 then
                    local ends=now+left+.2
                    due=math.min(due or ends,ends)
                end
            end
        end
    end
    local previous=self.warnings
    self.warnings=warnings
    self:Schedule(due)
    local oldSalt,newSalt=previous.saltShaker,warnings.saltShaker
    if wasEligible~=self.eligible or (previous.arcanite~=nil)~=(warnings.arcanite~=nil)
        or (oldSalt~=nil)~=(newSalt~=nil) or (oldSalt and oldSalt.badge)~=(newSalt and newSalt.badge) then
        K.ExperienceBuffs:UpdateIcons()
    end
end

function P:Event(event,unit,_,spell)
    if event=="UNIT_SPELLCAST_SUCCEEDED" and (not K.Plain(unit) or unit~="player"
        or not K.Plain(spell) or (spell~=transmute.spell and spell~=shaker.spell)) then return end
    if scopeEvents[event] then
        self:Refresh()
    elseif K:CanConfigure() and not self.queued then
        if not self.eligible and (event=="BAG_UPDATE_COOLDOWN" or event=="SPELL_UPDATE_COOLDOWN") then return end
        self.queued=true
        K:After("profession-cooldown-refresh",.2,function()
            self.queued=false;self:Refresh()
        end)
    end
end

function P:Apply()
    local settings=K.db.professionCooldowns
    local listening=settings.arcanite or settings.saltShaker
    if listening and not self.control then
        self.control=CreateFrame("Frame")
        self.control:SetScript("OnEvent",function(_,event,...) P:Event(event,...) end)
    end
    if self.control and self.listening~=listening then
        self.control:UnregisterAllEvents()
        if listening then
            watchScope(self.control)
            for _,event in ipairs(updateEvents) do pcall(self.control.RegisterEvent,self.control,event) end
            pcall(self.control.RegisterUnitEvent,self.control,"UNIT_SPELLCAST_SUCCEEDED","player")
        else
            self.queued=false;K:CancelAfter("profession-cooldown-refresh")
        end
        self.listening=listening
    end
    self:Refresh()
end

K:RegisterModule("ProfessionCooldowns",nil,function() P:Apply() end)

