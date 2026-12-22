local L=select(2,...).L
local _,A=...
if not A.engine or A.shared then return end
local K=A.engine
local V={pending={},descriptors={}}
K.CVars=V
V.ease={
    {name="alwaysCompareItems",title=L["自动比较装备"],description=L["查看装备提示时自动与当前装备比较。"],on="1",off="0"},
    {name="chatClassColorOverride",title=L["聊天姓名使用职业颜色"],description=L["在聊天栏中按职业显示玩家姓名。"],on="0",off="1",effect="chatColors"},
    {name="lootUnderMouse",title=L["拾取窗口跟随鼠标"],on="1",off="0"},
    {name="instantQuestText",title=L["任务文字立即显示"],on="1",off="0"},
    {name="threatShowNumeric",title=L["显示仇恨数值"],on="1",off="0"},
    {name="showTargetCastbar",title=L["显示目标施法条"],on="1",off="0"},
    {name="showDynamicBuffSize",title=L["放大自己施放的目标光环"],description=L["用于暴雪目标框体；自定义单位框体由对应插件控制。"],on="1",off="0"},
    {name="autoLootDefault",title=L["默认自动拾取"],on="1",off="0"},
    {name="autoLootRate",title=L["加快拾取速度"],description=L["参考 PIG，将自动拾取间隔设为 0；关闭时恢复客户端默认间隔。需要自动拾取生效，按住自动拾取切换键仍可手动拾取。"],on="0",off="150",defaultOff=true},
    {name="AutoPushSpellToActionBar",title=L["禁止技能自动加入动作条"],description=L["禁止将新学技能和切换天赋获得的技能自动加入空动作条格子；取消勾选恢复自动添加。"],on="0",off="1"},
}
for _,d in ipairs(V.ease) do V.descriptors[d.name]=d end
local getCVar=C_CVar and C_CVar.GetCVar or GetCVar
local getDefault=C_CVar and C_CVar.GetCVarDefault or GetCVarDefault
local setCVar=C_CVar and C_CVar.SetCVar or SetCVar
function V:Get(name)
    if not getCVar then return nil end
    local ok,value=pcall(getCVar,name)
    return ok and K.Plain(value) and value or nil
end
function V:Default(name)
    if not getDefault then return nil end
    local ok,value=pcall(getDefault,name)
    return ok and K.Plain(value) and value or nil
end
function V:OffValue(descriptor)
    return descriptor.defaultOff and self:Default(descriptor.name) or descriptor.off
end
function V:Supported(name) return self:Get(name)~=nil or self:Default(name)~=nil end
function V:Effect(name)
    if name=="chatClassColorOverride" and SetChatColorNameByClass then
        local on=self:Get(name)=="0"
        for _,key in ipairs({"SAY","YELL","PARTY","PARTY_LEADER","RAID","RAID_LEADER","RAID_WARNING",
            "GUILD","OFFICER","WHISPER","INSTANCE_CHAT","INSTANCE_CHAT_LEADER"}) do SetChatColorNameByClass(key,on) end
        for channel=1,20 do SetChatColorNameByClass("CHANNEL"..channel,on) end
    end
end
function V:Write(name,value,quiet,force)
    if not self:Supported(name) or not setCVar then return false,L["客户端未提供该 CVar"] end
    value=tostring(value)
    if InCombatLockdown() then self.pending[name]=value;return true,L["脱战后应用"] end
    if force or self:Get(name)~=value then
        local ok,result=pcall(setCVar,name,value)
        if not ok or result==false then
            if not quiet then K:Print(name..L[" 未生效："]..K.Text(result)) end
            return false,result
        end
    end
    self:Effect(name)
    local actual=self:Get(name)
    local accepted=actual==value or tonumber(actual) and tonumber(actual)==tonumber(value)
    if not accepted and not quiet then K:Print(name..L[" 当前值为 "]..K.Text(actual)..L["，客户端可能限制了此设置。"]) end
    K:Signal("CVAR",name)
    return accepted,actual
end
function V:Set(name,value)
    local ok=self:Write(name,value)
    if ok then K.db.cvars.values[name]=tostring(value) end
    return ok
end
function V:Preset(status,reset)
    local changed=0
    for _,d in ipairs(self.ease) do
        if (d.status==true)==(status==true) and self:Supported(d.name) then
            local value=reset and self:Default(d.name) or d.recommended or d.on
            if value and self:Write(d.name,value,true) then
                if reset then K.db.cvars.values[d.name]=nil
                else K.db.cvars.values[d.name]=tostring(value) end
                changed=changed+1
            end
        end
    end
    if not status then
        K.db.cvars.minimapZoomOut=not reset
        if reset then self.minimapDefaultApplied=nil;self.minimapDefaultPending=nil
        else self:ApplyMinimapDefault() end
        changed=changed+1
    end
    K:Signal("SETTINGS")
    return changed
end
function V:Apply()
    if K.GameSettings then
        local applied=K.GameSettings:ApplyCurrent(false)
        if K.Latency then K.Latency:Apply() end
        return applied
    end
    for name,value in pairs(K.db.cvars.values) do self:Write(name,value,true) end
    if K.db.cvars.autoEase then self:Preset(false,false) end
    if K.Latency then K.Latency:Apply() end
end
function V:ApplyMinimapDefault()
    if not K.db.cvars.minimapZoomOut then self.minimapDefaultPending=nil;return end
    if self.minimapDefaultApplied then return end
    if InCombatLockdown() then self.minimapDefaultPending=true;return end
    self.minimapDefaultApplied=true;self.minimapDefaultPending=nil
    self:Write("minimapZoom","0",true)
    self:Write("minimapInsideZoom","0",true)
    -- Login only: subsequent wheel zoom must survive settings and zone updates.
    if Minimap and type(Minimap.SetZoom)=="function" then pcall(Minimap.SetZoom,Minimap,0) end
end
function V:SetMinimapDefault(on)
    K.db.cvars.minimapZoomOut=on==true
    self.minimapDefaultApplied=nil;self.minimapDefaultPending=nil
    if on then self:ApplyMinimapDefault() end
    K:Signal("SETTINGS")
end

local T={}
K.Latency=T
T.classes={
    {id=1,token="WARRIOR",name=L["战士"],trees={L["武器"],L["狂怒"],L["防护"]}},
    {id=2,token="PALADIN",name=L["圣骑士"],trees={L["神圣"],L["防护"],L["惩戒"]}},
    {id=3,token="HUNTER",name=L["猎人"],trees={L["野兽控制"],L["射击"],L["生存"]}},
    {id=4,token="ROGUE",name=L["潜行者"],trees={L["刺杀"],L["战斗"],L["敏锐"]}},
    {id=5,token="PRIEST",name=L["牧师"],trees={L["戒律"],L["神圣"],L["暗影"]}},
    {id=7,token="SHAMAN",name=L["萨满"],trees={L["元素"],L["增强"],L["恢复"]}},
    {id=8,token="MAGE",name=L["法师"],trees={L["奥术"],L["火焰"],L["冰霜"]}},
    {id=9,token="WARLOCK",name=L["术士"],trees={L["痛苦"],L["恶魔学识"],L["毁灭"]}},
    {id=11,token="DRUID",name=L["德鲁伊"],trees={L["平衡"],L["野性战斗"],L["恢复"]}},
}
function T:ClassSettings(id)
    local settings=K.db.latency.classes[id]
    if not settings then settings={mode="general",general=400,talents={400,400,400,400}};K.db.latency.classes[id]=settings end
    settings.talents=settings.talents or {400,400,400,400}
    return settings
end
function T:Detect()
    local _,token,id=UnitClass("player")
    self.classID=K.Number(id)
    if not self.classID and GetClassInfo then
        for _,cl in ipairs(self.classes) do if cl.token==token then self.classID=cl.id end end
    end
    self.treeIndex,self.treeName,self.treeNames=nil,nil,{}
    if C_ClassTalents and C_Traits and C_ClassTalents.GetActiveConfigID and C_Traits.GetGroupDisplayInfoByTreeID
        and C_Traits.GetGroupCurrencyInfo then
        local ok=pcall(function()
            local configID=C_ClassTalents.GetActiveConfigID()
            local config=configID and C_Traits.GetConfigInfo(configID)
            local tree=config and config.treeIDs and config.treeIDs[1]
            if not tree then return end
            local displays=C_Traits.GetGroupDisplayInfoByTreeID(tree) or {}
            local ids={};for _,entry in ipairs(displays) do ids[#ids+1]=entry.groupID end
            local currency=C_Traits.GetGroupCurrencyInfo(configID,ids) or {}
            local spent={}
            for _,entry in ipairs(currency) do
                local sum=0
                for _,value in ipairs(entry.currencyInfos or {}) do sum=sum+K.Number(value.spent,0) end
                if K.Plain(entry.traitNodeGroupID) then spent[entry.traitNodeGroupID]=sum end
            end
            local best=0
            for i,entry in ipairs(displays) do
                self.treeNames[i]=entry.displayName
                local points=K.Plain(entry.groupID) and spent[entry.groupID] or 0
                if points and points>best then best=points;self.treeIndex=i;self.treeName=entry.displayName end
            end
        end)
        if ok and self.treeIndex then return end
    end
    if GetNumTalentTabs and GetTalentTabInfo then
        local best=0
        for i=1,GetNumTalentTabs() do
            local _,name,_,_,points=GetTalentTabInfo(i)
            self.treeNames[i]=name
            points=K.Number(points,0)
            if points>best then best=points;self.treeIndex=i;self.treeName=name end
        end
    end
end
function T:Value()
    local db=K.db.latency
    if not db.dynamic then return K.Clamp(db.manual,10,400) end
    if not self.classID then self:Detect() end
    if not self.classID then return K.Clamp(db.manual,10,400) end
    local settings=self:ClassSettings(self.classID)
    local value=settings.general
    if settings.mode=="talent" and self.treeIndex then value=settings.talents[self.treeIndex] or value end
    return K.Clamp(value or 400,10,400)
end
function T:Apply()
    if not K.db.latency.managed then return end
    if InCombatLockdown() then self.pending=true;return end
    self.pending=false;self:Detect()
    V:Write("SpellQueueWindow",self:Value(),true)
end
function T:FromNetwork()
    local _,_,_,world=GetNetStats()
    return math.floor(K.Clamp(K.Number(world,0)+150,10,400))
end

local G={pending={}}
K.GameSettings=G
G.catalog={
    ["alwaysCompareItems"]={["category"]="interface",["default"]=1,["description"]=L["鼠标悬停在装备上时自动对比属性"],["name"]=L["装备自动对比"],["type"]="toggle"},
    ["cameraDistanceMaxZoomFactor"]={["category"]="camera",["default"]=3.4,["description"]=L["控制镜头的最大缩放距离"],["max"]=3.4,["min"]=1,["name"]=L["最远视距"],["step"]=0.1,["type"]="range"},
    ["chatClassColorOverride"]={["category"]="interface",["default"]=0,["description"]=L["在聊天框中显示职业颜色"],["invert"]=true,["name"]=L["聊天框职业色"],["type"]="toggle"},
    ["contentTrackingFilter"]={["category"]="interface",["default"]=1,["description"]=L["在世界地图上显示追踪的物品。"],["name"]=L["追踪的物品"],["type"]="toggle"},
    ["equipmentManager"]={["category"]="interface",["default"]=1,["description"]=L["启用系统自带的装备管理功能"],["name"]=L["装备管理"],["type"]="toggle"},
    ["ffxDeath"]={["category"]="effects",["default"]=0,["description"]=L["角色死亡时的视觉特效"],["name"]=L["死亡特效"],["type"]="toggle"},
    ["ffxGlow"]={["category"]="effects",["default"]=0,["description"]=L["全屏幕的光晕效果"],["name"]=L["全屏幕泛光"],["type"]="toggle"},
    ["floatingCombatTextCombatDamage"]={["category"]="combat",["default"]=1,["description"]=L["显示战斗伤害数字"],["name"]=L["伤害数字"],["type"]="toggle"},
    ["questPOI"]={["category"]="interface",["default"]=1,["description"]=L["在世界地图上显示任务目标。"],["name"]=L["任务目标"],["type"]="toggle"},
    ["showDungeonEntrancesOnMap"]={["category"]="interface",["default"]=1,["description"]=L["在世界地图上显示副本入口。"],["name"]=L["副本入口"],["type"]="toggle"},
    ["showQuestDifficultyColor"]={["category"]="interface",["default"]=1,["description"]=L["按任务难度显示任务标题颜色。"],["name"]=L["任务难度颜色"],["type"]="toggle"},
    ["spellActivationOverlayOpacity"]={["category"]="combat",["default"]=0,["description"]=L["控制法术触发提示（如冰冷手指、节能施法等）的透明度"],["max"]=1,["min"]=0,["name"]=L["法术警报透明度"],["step"]=0.1,["type"]="range"},
    ["violenceLevel"]={["category"]="effects",["default"]=2,["description"]=L["血液和暴力效果的强度"],["max"]=5,["min"]=0,["name"]=L["暴力等级"],["optionNames"]={L["无"],L["最小"],L["低"],L["中"],L["高"],L["最大"]},["step"]=1,["type"]="range"},
    ["weatherdensity"]={["category"]="environment",["default"]=1,["description"]=L["天气效果的密度和强度"],["max"]=3,["min"]=0,["name"]=L["天气密度"],["optionNames"]={L["关闭"],L["低"],L["中"],L["高"]},["step"]=1,["type"]="range"},
    ["worldMapShowCursorCoords"]={["category"]="interface",["default"]=1,["description"]=L["在系统大地图上显示鼠标指向位置的坐标。"],["name"]=L["大地图鼠标坐标"],["type"]="toggle"},
    ["worldMapShowPlayerCoords"]={["category"]="interface",["default"]=1,["description"]=L["在系统大地图上显示玩家位置坐标。"],["name"]=L["大地图玩家坐标"],["type"]="toggle"},
}
local function safeCall(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c=pcall(fn,...);if ok then return a,b,c end
end
function G:Profile() return K.db.cvars.game end
function G:Enabled() return K.db and self:Profile().enabled==true end
function G:Resolve(name)
    if name=="floatingCombatTextCombatDamage" and V:Get(name.."_v2")~=nil then return name.."_v2" end
    return name
end
function G:Get(name) return V:Get(self:Resolve(name)) end
function G:Supported(name) return V:Supported(self:Resolve(name)) end
function G:Value(name)
    local d=self.catalog[name]
    local saved=K.db.cvars.values[name]
    if saved~=nil and K.Plain(saved) then return tostring(saved) end
    return self:Get(name) or (d and tostring(d.default))
end
function G:Validate(name,value)
    if not K.Plain(value) then return false end
    local d=self.catalog[name];value=tostring(value)
    if not d then return V.descriptors[name]~=nil end
    if d.type=="toggle" then return value=="0" or value=="1" end
    local number=K.Number(value)
    if not number or number<d.min or number>d.max then return false end
    local steps=(number-d.min)/d.step
    return math.abs(steps-math.floor(steps+.5))<.00001
end
function G:Write(name,value,quiet)
    if not self:Enabled() or not self:Validate(name,value) or not self:Supported(name) then return false end
    value=tostring(value)
    local changed=not self:Profile().smartApply or self:Get(name)~=value
    if InCombatLockdown() then
        if changed then self.pending[name]=value;return true,"queued",true end
        return true,"unchanged",false
    end
    local ok=V:Write(self:Resolve(name),value,quiet,not self:Profile().smartApply)
    return ok,nil,ok and changed
end
function G:Set(name,value)
    if not self:Validate(name,value) then return false end
    value=tostring(value)
    local ok=self:Write(name,value,false)
    if ok then K.db.cvars.values[name]=value end
    K:Signal("SETTINGS");return ok
end
function G:Initialize()
    if self:Profile().migrated then return end
    for name in pairs(self.catalog) do
        if K.db.cvars.values[name]==nil then
            local value=self:Get(name)
            if value~=nil then K.db.cvars.values[name]=tostring(value) end
        end
    end
    self:Profile().migrated=true
end
function G:ProfilerSupported()
    return C_AddOnProfiler and type(C_AddOnProfiler.IsEnabled)=="function" and C_CVar
        and type(C_CVar.SetCVar)=="function" and (V:Supported("addonProfilerEnabled") or type(C_CVar.RegisterCVar)=="function")
end
function G:ProfilerEnabled()
    local value=C_AddOnProfiler and safeCall(C_AddOnProfiler.IsEnabled)
    if K.Plain(value) and type(value)=="boolean" then return value end
end
function G:DisableProfiler()
    if not self:Enabled() or not self:Profile().disableAddonProfiler or not self:ProfilerSupported() then return false end
    if InCombatLockdown() then self.pendingProfiler=true;return false end
    if not V:Supported("addonProfilerEnabled") then
        local ok=pcall(C_CVar.RegisterCVar,"addonProfilerEnabled","1");if not ok then return false end
    end
    local ok=V:Write("addonProfilerEnabled","0",true)
    local disabled=ok and self:ProfilerEnabled()==false
    if disabled and self:Profile().notifyAddonProfiler then K:Print(L["暴雪插件性能分析已关闭"]) end
    return disabled
end
function G:RepairDeathRecap(force)
    if not self:Enabled() or not self:Profile().repairDeathRecap then return false end
    local value=K.Number(V:Get("combatLogRetentionTime"))
    if not value then return false end
    if not force and value>=300 then return true end
    if InCombatLockdown() then self.pendingDeath=force and "repair" or self.pendingDeath or "minimum";return true end
    return V:Write("combatLogRetentionTime","300",true)
end
function G:SetRepair(on)
    local was=self:Profile().repairDeathRecap;self:Profile().repairDeathRecap=on==true
    if not on then self.pendingDeath=nil elseif not was then self:RepairDeathRecap(true) end
end
function G:SetEnabled(on)
    self:Profile().enabled=on==true
    if not on then
        self.pending={};self.pendingDeath=nil;self.pendingProfiler=nil
        V.minimapDefaultPending=nil
    elseif K.db.cvars.autoEase then self:ApplyCurrent(true) end
    K:Signal("SETTINGS")
end
function G:ApplyCurrent(fromLogin)
    if not self:Enabled() or (fromLogin and not K.db.cvars.autoEase) then return 0 end
    local count=0
    local function apply(name,value)
        local ok,_,changed=self:Write(name,value,true)
        if ok and changed then count=count+1 end
    end
    for name in pairs(self.catalog) do
        local value=self:Value(name)
        if value then apply(name,value) end
    end
    for name,value in pairs(K.db.cvars.values) do
        if not self.catalog[name] and V.descriptors[name] then apply(name,value) end
    end
    self:RepairDeathRecap(false);self:DisableProfiler()
    if self:Profile().notifyOnApply then K:Print(L["已应用 "]..count..L[" 项游戏设置"]) end
    K:Signal("SETTINGS");return count
end
function G:RestorePreset()
    local defaults=K.defaults.cvars
    for name,d in pairs(self.catalog) do
        K.db.cvars.values[name]=defaults.values[name] or tostring(d.default)
    end
    for name in pairs(V.descriptors) do
        if not self.catalog[name] and defaults.values[name]~=nil then K.db.cvars.values[name]=defaults.values[name] end
    end
    local profile=self:Profile()
    profile.repairDeathRecap=defaults.game.repairDeathRecap
    return self:ApplyCurrent(false)
end
function G:Flush()
    if InCombatLockdown() then return end
    if self:Enabled() then
        local pending=self.pending;self.pending={}
        for name,value in pairs(pending) do self:Write(name,value,true) end
        local death=self.pendingDeath;self.pendingDeath=nil
        if death then self:RepairDeathRecap(death=="repair") end
        if self.pendingProfiler then self.pendingProfiler=nil;self:DisableProfiler() end
    end
end
K:RegisterModule("CVars",function()
    G:Initialize()
    if not K.db.latency.managed then K.db.latency.manual=K.Number(V:Get("SpellQueueWindow"),400) end

    K:On("PLAYER_REGEN_ENABLED",V,function()
        local pending=V.pending;V.pending={}
        for name,value in pairs(pending) do V:Write(name,value,true) end
        if T.pending then T:Apply() end
        if V.minimapDefaultPending then V:ApplyMinimapDefault() end
        if V.chatColorPending then V.chatColorPending=nil;V:Effect("chatClassColorOverride") end
        G:Flush()
    end)
    K:On("CVAR_UPDATE",V,function(_,name) K:Signal("CVAR",name) end)
end,function()
    if not V.loginApplied then
        V.loginApplied=true
        for _,key in ipairs({"lootUnderMouse","instantQuestText"}) do
            local value=K.db.cvars.values[key]
            if value then V:Write(key,value,true) end
        end
        G:DisableProfiler()
        if T then T:Apply() end
    end
end)
