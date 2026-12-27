local L=select(2,...).L
local _,A=...
if not A.engine or A.shared then return end
local K=A.engine
local D = {generation=0, dirty=true, subscribers={}, profiles={}}
K.CharacterStats = D
D.modes = {
    {key="auto",name=L["自动（天赋）"]}, {key="melee",name=L["近战"]},
    {key="ranged",name=L["远程"]}, {key="spell",name=L["法术"]}, {key="heal",name=L["治疗"]},
}
local talents=A.TalentIdentity.names
D.talentNames = talents
-- When talent points are unavailable, only a learned final-tier talent is used.
local specEvents = {
    PLAYER_ENTERING_WORLD=true, PLAYER_TALENT_UPDATE=true, PLAYER_SPECIALIZATION_CHANGED=true,
    ACTIVE_TALENT_GROUP_CHANGED=true, ACTIVE_COMBAT_CONFIG_CHANGED=true, TRAIT_CONFIG_UPDATED=true,
    CHARACTER_POINTS_CHANGED=true, SPELLS_CHANGED=true, UPDATE_SHAPESHIFT_FORM=true, UNIT_DISPLAYPOWER=true,
}
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e=pcall(fn,...)
    if ok then return a,b,c,d,e end
end
local function number(value)
    if not K.Plain(value) or type(value)~="number" then return nil end
    if value~=value or value==math.huge or value==-math.huge then return nil end
    return value
end
function D:TalentTree()
    return A.TalentIdentity:TalentTree(self.class)
end
function D:Detect()
    local className,class=call(UnitClass,"player")
    self.class=K.Plain(class) and type(class)=="string" and class or nil
    self.className=K.Plain(className) and type(className)=="string" and className or L["未知职业"]
    self.tree=self:TalentTree()
    self.specKey,self.specName=A.TalentIdentity:Identify(self.class,self.tree)
    local c,t=self.class,self.tree
    local mode="spell"
    if c=="WARRIOR" or c=="ROGUE" or c=="DEATHKNIGHT" then mode="melee"
    elseif c=="HUNTER" then mode=t==3 and "melee" or "ranged"
    elseif c=="PALADIN" then mode=t==1 and "heal" or "melee"
    elseif c=="SHAMAN" then mode=t==2 and "melee" or t==3 and "heal" or "spell"
    elseif c=="PRIEST" then mode=(t==1 or t==2) and "heal" or "spell"
    elseif c=="DRUID" then
        local power=number(call(UnitPowerType,"player"))
        mode=t==2 and "melee" or t==3 and "heal" or (not t and (power==1 or power==3)) and "melee" or "spell"
    end
    self.autoMode=mode
    self.dirty=false
end
function D:GetProfile(mode)
    if self.dirty then self:Detect();self.profiles={} end
    mode=mode or self.autoMode
    if not self.profiles[mode] then
        self.profiles[mode]={class=self.class,className=self.className,tree=self.tree,specKey=self.specKey,specName=self.specName,
            mode=mode,autoMode=self.autoMode}
    end
    return self.profiles[mode]
end
function D:Refresh()
    self.dirty=true
    for _,callback in pairs(self.subscribers) do callback() end
end
function D:Event(event)
    if not next(self.subscribers) then return end
    if self.pending then return end
    self.pending=true
    local generation=self.generation
    C_Timer.After(.15,function()
        if D.generation~=generation then return end
        D.pending=false;D:Refresh()
    end)
end
function D:Subscribe(owner,callback)
    self.subscribers[owner]=callback
    if self.registered then return end
    if not self.frame then
        self.frame=CreateFrame("Frame")
        self.frame:SetScript("OnEvent",function(_,event) D:Event(event) end)
    end
    self.dirty=true;self.profiles={}
    for event in pairs(specEvents) do
        if event=="UNIT_DISPLAYPOWER" then pcall(self.frame.RegisterUnitEvent,self.frame,event,"player")
        else pcall(self.frame.RegisterEvent,self.frame,event) end
    end
    self.registered=true
end
function D:Unsubscribe(owner)
    self.subscribers[owner]=nil
    if next(self.subscribers) then return end
    self.generation=self.generation+1;self.pending=false
    self.profiles={};self.dirty=true
    if self.frame then self.frame:UnregisterAllEvents() end
    self.registered=false
end
