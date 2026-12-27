local L=select(2,...).L
-- Equipment adapter. Inventory links, not normalized item links, own enchants.
local _,A=...
if not A.engine then return end
local K=A.engine
local D=K.EquipmentInfo or {}
K.EquipmentInfo=D
D.slots={{1,L["头部"]},{2,L["颈部"]},{3,L["肩部"]},{5,L["胸部"]},{6,L["腰部"]},{7,L["腿部"]},{8,L["脚部"]},{9,L["手腕"]},
    {10,L["手部"]},{11,L["手指"]},{12,L["手指"]},{13,L["饰品"]},{14,L["饰品"]},{15,L["背部"]},{16,L["主手"]},{17,L["副手"]},{18,L["远程"]}}
function D.Call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q end
end
local call=D.Call
function D.Number(value)
    if K.Plain(value) and type(value)=="number" and value==value and value~=math.huge and value~=-math.huge then return value end
end
local number=D.Number
function D.Text(value) if K.Plain(value) and type(value)=="string" and value~="" then return value end end
local text=D.Text
local function asset(value)
    if K.Plain(value) and (type(value)=="number" or type(value)=="string") then return value end
end
local function tableValue(value) if K.Plain(value) and type(value)=="table" then return value end end
function D:Tooltip(link,slot,unit)
    local api=C_TooltipInfo;local payload
    if api then
        payload=tableValue(call(api.GetInventoryItem,unit or "player",slot)) or tableValue(call(api.GetHyperlink,link))
    end
    local lines=payload and tableValue(payload.lines);local result={}
    local types=Enum and Enum.TooltipDataLineType
    for _,line in ipairs(lines or {}) do
        line=tableValue(line)
        local value=line and text(line.leftText)
        if value and K.Plain(line.type) and types then
            if types.ItemEnchantmentPermanent and line.type==types.ItemEnchantmentPermanent then result.effect=value end
            if types.ItemSetName and line.type==types.ItemSetName then result.set=value end
        end
    end
    return result
end
function D:Profession(skill,rank)
    if not GetProfessions or not GetProfessionInfo then return false end
    local first,second,arch,fishing,cooking=call(GetProfessions)
    for _,index in pairs({first,second,arch,fishing,cooking}) do
        if number(index) then
            local _,_,current,_,_,_,id=call(GetProfessionInfo,index)
            if number(id)==skill and number(current) and current>=rank then return true end
        end
    end
    return false
end
local armorMasks={INVTYPE_HEAD=31,INVTYPE_NECK=1,INVTYPE_SHOULDER=30,INVTYPE_CHEST=31,INVTYPE_ROBE=31,
    INVTYPE_LEGS=31,INVTYPE_SHIELD=64}
local function includes(mask,subclass)
    return mask and subclass and subclass>=0 and subclass<=30 and math.floor(mask/2^subclass)%2==1 or false
end
function D:Enchantable(loc,class,subclass,unit)
    if class==4 then
        if loc=="INVTYPE_WAIST" then
            if unit and unit~="player" then return false end
            if not self:Profession(202,250) then return false end
            for id=1226210,1226212 do
                local info=tableValue(call(C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo,id))
                if info and K.Plain(info.learned) and info.learned==true then return true end
            end
            return false
        end
        if loc=="INVTYPE_HOLDABLE" or loc=="INVTYPE_CLOAK" or loc=="INVTYPE_WRIST" or loc=="INVTYPE_HAND" or loc=="INVTYPE_FEET" then return true end
        return includes(armorMasks[loc],subclass)
    elseif class==2 then
        if subclass==20 then return (not unit or unit=="player") and self:Profession(356,150) end
        if loc=="INVTYPE_RANGED" or loc=="INVTYPE_RANGEDRIGHT" then return includes(262156,subclass) end
        if loc=="INVTYPE_WEAPON" or loc=="INVTYPE_2HWEAPON" or loc=="INVTYPE_WEAPONMAINHAND" or loc=="INVTYPE_WEAPONOFFHAND" then
            return includes(196083,subclass)
        end
    end
    return false
end
local enchantLocationAliases={
    INVTYPE_ROBE="INVTYPE_CHEST",
    INVTYPE_WEAPONMAINHAND="INVTYPE_WEAPON",
    INVTYPE_WEAPONOFFHAND="INVTYPE_WEAPON",
}
function D:Enchant(record)
    local id=record.enchantID
    if id==nil then return {state="pending",icon=134400} end
    if id==0 then
        return {state=self:Enchantable(record.loc,record.class,record.subclass,record.unit) and "missing" or "none",icon=130775}
    end
    local maps=K.EquipmentData
    local perSlot=maps.slotSpells[id]
    local spell,item
    if perSlot then
        local loc=record.loc
        spell=perSlot[loc] or perSlot[enchantLocationAliases[loc]]
    else
        spell,item=maps.spells[id],maps.items[id]
    end
    local info=spell and tableValue(call(C_Spell and C_Spell.GetSpellInfo,spell))
    local icon=item and asset(call(C_Item and C_Item.GetItemIconByID,item)) or info and asset(info.iconID)
    local result={id=id,spell=spell,item=item,state=(spell or item) and "present" or "unknown",icon=icon or 134400,
        name=info and text(info.name),effect=record.effect}
    if result.state=="unknown" then
        local records=K.db.equipmentPanel.unknown
        local old=tableValue(records[id])
        local effect=record.effect or L["未读取到附魔说明"]
        if not old or (not old.manual and (old.effect~=effect or old.slot~=record.slotName)) then
            records[id]={effect=effect,slot=record.slotName};result.recordChanged=true
        end
    end
    return result
end
function D:Read(slot,label,unit)
    if InCombatLockdown() then return end
    unit=text(unit) or "player"
    local ok,raw=pcall(GetInventoryItemID,unit,slot)
    if not ok or not K.Plain(raw) then return {slot=slot,slotName=label,unavailable=true} end
    local id=number(raw)
    local link=text(call(GetInventoryItemLink,unit,slot))
    if not id and link then id=tonumber(link:match("item:(%d+)")) end
    if not id or id<=0 then return {slot=slot,slotName=label,empty=true} end
    local record={slot=slot,slotName=label,id=id,link=link,unit=unit}
    if not link then record.pending=true;record.enchant={state="pending",icon=134400};return record end
    local name,_,quality,base,_,_,_,_,equip,icon,_,class,subclass,_,_,setID=call(C_Item and C_Item.GetItemInfo or GetItemInfo,link)
    local detailed=call(C_Item and C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo,link)
    record.name=text(name);record.quality=number(quality);record.icon=asset(icon)
    if K.Plain(detailed) then record.level=number(detailed) or number(base) end
    local _,_,_,instantLoc,_,instantClass,instantSubclass=call(C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant,link)
    record.loc=text(instantLoc) or text(equip)
    record.class,record.subclass=number(instantClass) or number(class),number(instantSubclass) or number(subclass)
    record.pending=not record.name or not record.level
    local enchant=link:match("item:%d+:(%d*)")
    record.enchantID=enchant and (enchant=="" and 0 or tonumber(enchant)) or nil
    local tooltip=self:Tooltip(link,slot,unit)
    record.effect,record.set=tooltip.effect,tooltip.set
    -- Inspect tooltips can omit the set header even when item data is available.
    setID=number(setID)
    if setID and setID>0 then
        local setName=text(call(C_Item and C_Item.GetItemSetInfo or GetItemSetInfo,setID))
        record.set=setName or record.set or "#" .. setID
    end
    record.enchant=self:Enchant(record)
    return record
end
-- Forever may supply only the tree name and order. Use the inspected class,
-- never the player's current specialization, for missing classic tab artwork.
local treeIcons={
    WARRIOR={"Ability_Warrior_SavageBlow","Ability_Warrior_InnerRage","Ability_Warrior_DefensiveStance"},
    PALADIN={"Spell_Holy_HolyBolt","Spell_Holy_DevotionAura","Spell_Holy_AuraOfLight"},
    HUNTER={"Ability_Hunter_BeastTaming","Ability_Marksmanship","Ability_Hunter_SwiftStrike"},
    ROGUE={"Ability_Rogue_Eviscerate","Ability_BackStab","Ability_Stealth"},
    PRIEST={"Spell_Holy_WordFortitude","Spell_Holy_HolyBolt","Spell_Shadow_ShadowWordPain"},
    SHAMAN={"Spell_Nature_Lightning","Spell_Nature_LightningShield","Spell_Nature_HealingWaveGreater"},
    MAGE={"Spell_Holy_MagicalSentry","Spell_Fire_FireBolt02","Spell_Frost_FrostBolt02"},
    WARLOCK={"Spell_Shadow_DeathCoil","Spell_Shadow_Metamorphosis","Spell_Shadow_RainOfFire"},
    DRUID={"Spell_Nature_StarFall","Ability_Druid_CatForm","Spell_Nature_HealingTouch"},
}
local function treeIcon(class,index,texture)
    local image=asset(texture)
    if image and image~=0 and image~="" then return image end
    local icon=treeIcons[class] and treeIcons[class][index]
    if icon then return "Interface\\Icons\\"..icon end
end

-- Forever stores three classic talent trees as groups in one combat config.
-- Inspect data belongs to the last INSPECT_READY unit, never the player's config.
local function primaryTree(configID,class)
    local traits=C_Traits
    if not traits or not configID then return end
    local config=tableValue(call(traits.GetConfigInfo,configID))
    local trees=config and tableValue(config.treeIDs)
    local tree=trees and number(trees[1])
    local groups=tree and tableValue(call(traits.GetGroupDisplayInfoByTreeID,tree))
    if not groups or #groups<3 then return end
    local ids,byID={},{}
    for i,group in ipairs(groups) do
        local id=tableValue(group) and number(group.groupID)
        if id and text(group.displayName) then
            ids[#ids+1]=id
            byID[id]={name=group.displayName,order=number(group.orderIndex) or i,icon=asset(group.iconID) or asset(group.iconFileID)}
        end
    end
    if #ids<3 then return end
    -- orderIndex can start at zero and group IDs are not tree indices.
    table.sort(ids,function(a,b) return byID[a].order<byID[b].order end)
    for index,id in ipairs(ids) do
        local group=byID[id]
        group.index=index
        group.icon=treeIcon(class,index,group.icon)
    end
    local best,spent,received=nil,0,0
    local currency=tableValue(call(traits.GetGroupCurrencyInfo,configID,ids))
    for _,entry in ipairs(currency or {}) do
        local group=tableValue(entry) and byID[number(entry.traitNodeGroupID)]
        local values=group and tableValue(entry.currencyInfos)
        if values and tableValue(values[1]) then
            local points=number(values[1].spent)
            if points then
                received=received+1
                if points>spent or (points==spent and best and group.order<best.order) then
                    best,spent=group,points
                end
            end
        end
    end
    if received==#ids then
        if best then return best.name,best.icon,best.index end
        if configID>0 then return L["未分配"] end
    end

    -- Some inspect responses include purchased ranks before currency totals.
    local nodes=tableValue(call(traits.GetTreeNodes,tree))
    if not nodes or #nodes==0 then return end
    best,spent=nil,0
    for _,nodeID in ipairs(nodes) do
        local node=tableValue(call(traits.GetNodeInfo,configID,nodeID))
        local rank=node and (number(node.ranksPurchased) or number(node.currentRank))
        local membership=node and tableValue(node.groupIDs)
        if rank and rank>0 and membership then
            for _,id in ipairs(membership) do
                local group=byID[number(id)]
                if group then
                    group.points=(group.points or 0)+rank
                    if group.points>spent or (group.points==spent and best and group.order<best.order) then
                        best,spent=group,group.points
                    end
                    break
                end
            end
        end
    end
    if best then return best.name,best.icon,best.index end
end

local function talentName(unit,className,class)
    local inspect=unit~="player"
    local specs=C_SpecializationInfo
    local configID
    if inspect then
        if call(C_Traits and C_Traits.HasValidInspectData)==false then return end
        configID=Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID or -1
    else
        configID=number(call(C_ClassTalents and C_ClassTalents.GetActiveConfigID))
        if not configID then
            local group=number(call(specs and specs.GetActiveSpecGroup))
            configID=group and number(call(specs and specs.GetCombatConfigIDForSpecGroup,group))
        end
    end
    local function describe(index,name,icon)
        if class=="DRUID" and index then
            local key,label=A.TalentIdentity:Identify(class,index,configID,inspect)
            if key=="DRUID:bear" then icon="Interface\\Icons\\Ability_Racial_BearForm"
            elseif key=="DRUID:cat" then icon=treeIcon(class,2) end
            return label or name,icon
        end
        return name,icon
    end
    local name,icon,tree=primaryTree(configID,class)
    if name and name~=className and name~=class then return describe(tree,name,icon) end

    local getTab=specs and specs.GetTalentTabInfo or GetTalentTabInfo
    local group=number(call(specs and specs.GetActiveSpecGroup or GetActiveTalentGroup,inspect))
    local highest,complete=0,true
    local mainTab
    for index=1,3 do
        local id,value,texture,_,points=call(getTab,index,inspect,false,group)
        if tableValue(id) then value,texture,points=id.name,id.icon or id.iconID,id.pointsSpent
        elseif text(id) then value,texture,points=id,value,texture end
        points=number(points)
        if not text(value) or not points or value==className or value==class then complete=false
        elseif points>highest then name,icon,highest,mainTab=value,treeIcon(class,index,texture),points,index end
    end
    if complete then
        if highest>0 then return describe(mainTab,name,icon) end
        return L["未分配"]
    end
    if inspect then
        local id=number(call(specs and specs.GetInspectSpecialization or GetInspectSpecialization,unit))
        if id and id>0 then
            local _,value,_,image=call(specs and specs.GetSpecializationInfoByID or GetSpecializationInfoByID,id)
            if text(value) and value~=className and value~=class then return value,asset(image) end
        end
    else
        local provider=K.CharacterStats
        local names=provider and provider.talentNames and provider.talentNames[class]
        local index=names and number(call(provider.TalentTree,provider))
        if index and names[index] then return describe(index,names[index],treeIcon(class,index)) end
    end
end

function D:InspectHeader(unit)
    if InCombatLockdown() then return end
    local name,realm=call(UnitName,unit);name,realm=text(name),text(realm) or text(call(GetRealmName))
    local className,class=call(UnitClass,unit)
    local specName,specIcon=talentName(unit,text(className),text(class))
    return {name=name and (name..(realm and " "..realm or "")) or L["角色信息待读取"],level=number(call(UnitLevel,unit)),
        class=text(class),className=text(className),ilevel=number(call(C_PaperDollInfo and C_PaperDollInfo.GetInspectItemLevel,unit)),
        spec=specName or L["天赋待读取"],specIcon=specIcon}
end
function D:Header(unit)
    if InCombatLockdown() then return self.header end
    if unit and unit~="player" then return self:InspectHeader(unit) end
    local name,realm=call(UnitName,"player")
    name,realm=text(name),text(realm)
    if not name then
        name,realm=call(UnitNameUnmodified,"player")
        name,realm=text(name),text(realm)
    end
    realm=realm or text(call(GetRealmName))
    local previous=self.header
    local className,class=call(UnitClass,"player")
    local _,equipped=call(C_PaperDollInfo and C_PaperDollInfo.GetAverageItemLevel or GetAverageItemLevel)
    local specName,specIcon=talentName("player",text(className),text(class))
    self.header={name=name and (name..(realm and " "..realm or "")) or (previous and previous.name) or L["自己"],
        level=number(call(UnitLevel,"player")) or (previous and previous.level),
        class=text(class) or (previous and previous.class),className=text(className) or (previous and previous.className),
        ilevel=number(equipped),spec=specName or L["天赋待读取"],specIcon=specIcon}
    return self.header
end
function D:Source(id)
    if InCombatLockdown() then return end
    local ns=tableValue(_G.DF_NS)
    if not (ns and type(ns.EnsureGearSrc)=="function") and not self.sourceAttempted then
        self.sourceAttempted=true
        call(C_AddOns and C_AddOns.LoadAddOn,"DungeonsForeverGear")
        ns=tableValue(_G.DF_NS)
    end
    if ns and not self.sources then self.sources=tableValue(call(ns.EnsureGearSrc)) or tableValue(ns.GearSrc) end
    local value=self.sources and text(self.sources[id])
    return value and value:gsub("|"," · ") or nil
end
function D:AddUnknown(input)
    input = text(input)
    if not input or not input:find("%S") then return false, L["请输入附魔记录。"] end
    local idText, slot, effect
    if not input:find("%c") then
        idText, slot, effect = input:gsub("｜", "|"):match("^%s*(%d+)%s*|%s*([^|]-)%s*|%s*([^|]-)%s*$")
    end
    local id = number(tonumber(idText))
    if not id or id < 1 or id > 4294967295 or slot == "" or effect == "" then
        return false, L["请输入正整数附魔 ID、部位和效果，用竖线分隔。"]
    end
    local records = K.db.equipmentPanel.unknown
    if records[id] ~= nil or records[tostring(id)] ~= nil then
        return false, L["该附魔 ID 已有记录。"]
    end
    records[id] = { effect = effect, slot = slot, manual = true }
    return true, id
end

function D:UnknownText(firstID)
    local ids={}
    for id,value in pairs(K.db.equipmentPanel.unknown) do
        if number(id) and type(value)=="table" then ids[#ids+1]=id end
    end
    table.sort(ids)
    local out={}
    local function append(id)
        local value=K.db.equipmentPanel.unknown[id]
        local slot = L[text(value.slot) or "装备"]:gsub("[\r\n]+", " ")
        local effect = (text(value.effect) or L["说明待读取"]):gsub("[\r\n]+", " ")
        out[#out+1]=L["附魔 ID "]..id.." · "..slot.." · "..effect
    end
    if firstID and type(K.db.equipmentPanel.unknown[firstID]) == "table" then append(firstID) end
    for _, id in ipairs(ids) do
        if id ~= firstID then append(id) end
    end
    return #out==0 and L["暂无未知附魔。"] or table.concat(out,"\n")
end
