local L=select(2,...).L
local _,A=...
if not A.engine then return end
local K=A.engine
local Q=K.Shortcuts or {buttons={}}
local lycheeName="LycheeGroupForever"
K.Shortcuts=Q
local normalColor,hoverColor={1,1,1,1},{.22,.82,.92,1}
local function invoke(fn,...)
    if type(fn)~="function" then return false end
    local ok,result=pcall(fn,...)
    return ok and result~=false
end
local function load(name)
    local api=C_AddOns
    local loaded=api and api.IsAddOnLoaded or IsAddOnLoaded
    if loaded and loaded(name) then return true end
    local fn=api and api.LoadAddOn or LoadAddOn
    if not fn then return false end
    local ok,result=pcall(fn,name)
    return ok and result and true or false
end
local function installed(name)
    local info=C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
    if type(info)~="function" then return false end
    local ok,found=pcall(info,name)
    return ok and found==name
end
function Q:GroupFinder()
    load("Blizzard_GroupFinder_VanillaStyle")
    if invoke(ToggleGroupFinderFrame) or invoke(PVEFrame_ToggleFrame) or invoke(ToggleLFGParentFrame) then return true end
    K:Print(L["当前客户端的队伍查找器尚不可用。"]);return false
end
function Q:Meeting()
    local lycheeLoaded=load(lycheeName)
    if lycheeLoaded or installed(lycheeName) then
        if lycheeLoaded and invoke(SlashCmdList and SlashCmdList.LYCHEEGROUPFOREVER,"") then return true end
        K:Print(L["荔枝组队打开失败，请检查插件和界面模块是否启用。"]);return false
    end
    if load("MeetingStoneAutoMatch") then
        -- /jjh uses MEETINGSTONEAUTOMATCH since 0.6. Legacy versions use RAM.
        local commands=SlashCmdList
        if commands and (invoke(commands.MEETINGSTONEAUTOMATCH,"")
            or invoke(commands.RAM,"")) then return true end
        K:Print(L["集合石打开失败，请检查 MeetingStoneAutoMatch 是否正常加载。"]);return false
    end
    for _,name in ipairs({"MeetingHorn","MeetingStone"}) do
        if load(name) then
            local addon=_G[name]
            if addon and (invoke(addon.Toggle,addon) or invoke(addon.SlashCommand,addon,"")
                or invoke(addon.HandleChatCommand,addon,"")) then return true end
            for _,key in ipairs({name,name:upper(),"MEETINGHORNHEROIC"}) do
                if invoke(SlashCmdList and SlashCmdList[key],"") then return true end
            end
        end
    end
    for _,name in ipairs({"MeetingHornHeroicMainFrame","MeetingHornFrame","MeetingHornMainFrame","MeetingStoneFrame"}) do
        local frame=_G[name]
        if frame then frame:SetShown(not frame:IsShown());return true end
    end
    return self:GroupFinder()
end
function Q:Journal()
    if not (DF_NS and type(DF_NS.Toggle)=="function") then load("DungeonsForever") end
    if DF_NS and invoke(DF_NS.Toggle) then return true end
    K:Print(L["副本手册：请启用 DungeonsForever 插件。"]);return false
end
function Q:Polestar()
    if not (_G.Polestar and type(_G.Polestar.ToggleHidden)=="function") then load("Polestar") end
    if _G.Polestar and invoke(_G.Polestar.ToggleHidden) then return true end
    K:Print(L["请启用 Polestar 插件。"]);return false
end
function Q:Create()
    if self.frame then return end
    local frameName = A.shared and "KzzToolboxShortcuts" or "KzzEUIEnhanceShortcuts"
    local f=CreateFrame("Frame",frameName,UIParent)
    self.frame=f;f:SetFrameStrata("MEDIUM");f:Hide()
    f:SetClampedToScreen(true)
    if A.shared then self.drag=K.Movers:Create("shortcuts",f,self,"KzzToolboxShortcutsMover") end
    self:Position()
    local entries={
        {key="meeting",title=L["集结号"],icon="Interface\\AddOns\\KzzEUIEnhance\\Media\\ShortcutMeeting"},
        {key="journal",title=L["副本手册"],icon="Interface\\AddOns\\KzzEUIEnhance\\Media\\ShortcutJournal"},
    }
    for _,entry in ipairs(entries) do
        local b=CreateFrame("Button",nil,f)
        self.buttons[entry.key]=b
        b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetTexture(entry.icon)
        if entry.key=="meeting" then
            b.icon:SetVertexColor(.216,.816,.918,1);b.icon:SetBlendMode("ADD")
        end
        b.label=b:CreateFontString(nil,"OVERLAY","GameFontNormal");b.label:SetText(entry.title)
        b:RegisterForClicks("AnyUp")
        b:SetScript("OnClick",function(_,mouse)
            if entry.key=="journal" then
                if mouse=="RightButton" then Q:Polestar() else Q:Journal() end
            elseif mouse=="RightButton" then Q:GroupFinder() else Q:Meeting() end
        end)
        b:SetScript("OnEnter",function()
            b.hovered=true;b.label:SetTextColor(unpack(hoverColor))
            GameTooltip:SetOwner(b,"ANCHOR_BOTTOM");GameTooltip:SetText(entry.title)
            local left=entry.key=="meeting" and (installed(lycheeName) and L["荔枝组队"] or L["集合石"]) or entry.title
            GameTooltip:AddLine(L["左："]..left,1,1,1)
            if entry.key=="meeting" then GameTooltip:AddLine(L["右：官方队伍查找器"],1,1,1) end
            if entry.key=="journal" then GameTooltip:AddLine(L["右：开关 Polestar"],1,1,1) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function()
            b.hovered=false;b.label:SetTextColor(unpack(normalColor));GameTooltip:Hide()
        end)
    end
end
function Q:Position()
    if not self.frame then return end
    if self.drag then
        self.drag:Position()
    else
        local db=K.db.shortcuts
        self.frame:ClearAllPoints()
        self.frame:SetPoint(db.point or "TOP", UIParent, db.relative or "TOP", K.Number(db.x,0), K.Number(db.y,0))
    end
end
function Q:Apply()
    if self.drag then self.drag:Finish() end
    local db=K.db.shortcuts
    local editing=A.shared and not self.unlockEditing and K.Movers:IsEditing()
    if not db.enabled and not editing then
        if self.drag then self.drag:Update(false) end
        if self.frame then self.frame:Hide() end
        return
    end
    self:Create()
    local font=GameFontNormal:GetFont()
    local size=math.floor(K.Clamp(db.fontSize,10,24)+.5)
    local spacing=math.floor(K.Clamp(db.spacing,0,60)+.5)
    local x,contentHeight=0,size+4
    for _,key in ipairs({"meeting","journal"}) do
        local b=self.buttons[key]
        if db[key] then
            b.label:SetFont(font,size,"OUTLINE")
            b.label:SetTextColor(unpack(b.hovered and hoverColor or normalColor))
            local width=size+8+b.label:GetStringWidth()
            b:ClearAllPoints();b:SetPoint("TOPLEFT",self.frame,"TOPLEFT",x,0)
            b:SetSize(width,size+12)
            b.icon:ClearAllPoints();b.icon:SetSize(size+4,size+4);b.icon:SetPoint("LEFT",0,0)
            b.label:ClearAllPoints();b.label:SetPoint("LEFT",b.icon,"RIGHT",4,0)
            b:Show();x=x+width+spacing
            contentHeight=math.max(contentHeight,K.Number(b.label:GetStringHeight(),0))
        else b:Hide() end
    end
    local width,height=x-spacing,size+12
    self.frame:SetSize(math.max(80,width),height)
    self.visibleWidth=math.max(0,width)
    if not self.unlockEditing then self:Position() end
    self.frame:SetShown(x>0 or editing)
    if self.drag then
        local bounds=x>0 and {left=0,right=width,top=(height-contentHeight)/2,bottom=(height+contentHeight)/2} or {}
        self.drag:Update(editing,bounds)
    end
end
function Q:ResetPosition()
    for _,key in ipairs({"point","relative","x","y"}) do K.db.shortcuts[key]=K.defaults.shortcuts[key] end
    if self.unlockEditing then self:Position() else self:Apply() end
end
-- The Toolbox instance already owns the event subscriptions.
if A.shared then return end
K:RegisterModule("Shortcuts",nil,function() Q:Apply() end)
