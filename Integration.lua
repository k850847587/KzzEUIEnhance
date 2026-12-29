local L=select(2,...).L
local name,A=...
local K,U=A.engine,A.controls
if not K or A.integrated then return end
A.integrated=true

-- Keep one owner for events, secure hooks and widgets when both addons load.
if A.shared then
    K:On("PLAYER_LOGOUT",A,function()
        if not K.db then return end
        KzzEUIEnhanceDB=KzzEUIEnhanceDB or {}
        for _,key in ipairs({"chat","shout","shortcuts","equipmentPanel",
            "professionCooldowns","gatheringTracking","latency","equipmentSets","cvars","schema"}) do
            KzzEUIEnhanceDB[key]=K.Copy(K.db[key])
        end
    end)
end

local groups={
    {"Chat",L["聊天增强"],{L["聊天输入"],"ChatInput"},{L["聊天快捷条"],"ChatBar"},{L["频道选择"],"Channels"},{L["自动喊话"],"ChatShout"}},
    {"Character",L["装备列表"],{L["装备列表"],"CharacterPanel"},{L["装备管理"],"EquipmentSets"},{L["未知附魔"],"UnknownEnchants"}},
    {"Ease",L["易用性"],{L["游戏设置"],"EaseOptions"},{L["姓名板"],"Nameplates"}},
    {"RaidEnhancement",L["团队框体增强"],{L["团队框体增强"],"RaidEnhancement"}},
    {"Shortcuts",L["快捷按钮"],{L["快捷按钮"],"Shortcuts"}},
    {"Latency",L["延迟容限"],{L["施法延迟容限"],"Latency"},{L["各职业设置"],"Classes"}},
    {"Reminders",L["专业提醒"],{L["其他提醒"],"Cooldowns"},{L["图标设置"],"Icons"}},
}
function A.AddPages(modules)
    for _,group in ipairs(groups) do
        local pages,builders={},{}
        for i=3,#group do
            local entry=group[i]
            pages[#pages+1]=entry[1];builders[entry[1]]=U["Build"..entry[2]]
        end
        modules[#modules+1]={key=group[1],title=group[2],pages=pages,
            buildPage=function(page,parent,y)
                if not K.db then return 0 end
                local build = builders[page] or builders[pages[1]]
                return math.abs(build(U, parent, y)) + 12
            end}
    end
end

-- Blizzard owns this button. EllesmereUI only changes its anchor.
local eventButton
local function hideActivity()
    local button=MinimapBackdrop and MinimapBackdrop.ExternalEventURLButton
    if not button or InCombatLockdown() then return end
    if eventButton~=button then
        eventButton=button
        button:HookScript("OnShow",hideActivity)
    end
    if button:IsShown() then button:Hide() end
end
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED"}) do
    K:On(event,hideActivity,hideActivity)
end
hideActivity()
