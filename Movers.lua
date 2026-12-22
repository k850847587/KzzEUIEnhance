local L=select(2,...).L
local _,A=...
if not A.engine or A.shared then return end
local K=A.engine
local M={controllers={},definitions={
    {key="shortcuts",module="Shortcuts",title=L["快捷按钮"]},
    {key="reminderIcons",module="ExperienceBuffs",title=L["Buff 提醒图标"],section="icons"},
    {key="experienceBars",module="ExperienceBuffs",title=L["经验 Buff 进度条"],section="bars"},
    {key="lootRollResults",module="LootRollResults",title=L["掷骰结果"]},
}}
K.Movers=M
local definitions={}
for _,def in ipairs(M.definitions) do definitions[def.key]=def end
local function options(db,def)
    if def.section then return db.experience[def.section] end
    return db[def.key]
end
local Controller={};Controller.__index=Controller
local padding=4
local anchorFractions={
    TOPLEFT={0,0},TOP={.5,0},TOPRIGHT={1,0},
    LEFT={0,.5},CENTER={.5,.5},RIGHT={1,.5},
    BOTTOMLEFT={0,1},BOTTOM={.5,1},BOTTOMRIGHT={1,1},
}

function M:IncludeRect(bounds,x,y,width,height)
    if width<=0 or height<=0 then return end
    bounds.left=math.min(bounds.left or x,x)
    bounds.top=math.min(bounds.top or y,y)
    bounds.right=math.max(bounds.right or x+width,x+width)
    bounds.bottom=math.max(bounds.bottom or y+height,y+height)
end

local function rectangle(region)
    if not region.GetRect then return end
    local ok,x,y,w,h=pcall(region.GetRect,region)
    if ok then return K.Number(x),K.Number(y),K.Number(w),K.Number(h) end
end

function M:VisibleBounds(frame,regions)
    local bounds={}
    if #regions==0 then return bounds end
    local frameX,frameY,_,frameHeight=rectangle(frame)
    if not frameX or not frameY or not frameHeight then return end
    local frameTop=frameY+frameHeight
    for _,region in ipairs(regions) do
        local x,y,w,h=rectangle(region)
        if x and y and w and h then self:IncludeRect(bounds,x-frameX,frameTop-y-h,w,h) end
    end
    if bounds.left then return bounds end
end

function Controller:Fit(bounds)
    local frame,overlay=self.frame,self.overlay
    local left,top,right,bottom=0,0,frame:GetWidth(),frame:GetHeight()
    if bounds and bounds.left then
        left,top=math.floor(bounds.left),math.floor(bounds.top)
        right,bottom=math.ceil(bounds.right),math.ceil(bounds.bottom)
    elseif bounds then
        -- Keep a small handle available when the display is idle.
        local anchor=anchorFractions[self.getDB().point] or anchorFractions.CENTER
        local width,height=math.min(32,right),math.min(24,bottom)
        left,top=anchor[1]*(right-width),anchor[2]*(bottom-height)
        right,bottom=left+width,top+height
    end
    if self.left==left and self.top==top and self.right==right and self.bottom==bottom then return end
    self.left,self.top,self.right,self.bottom=left,top,right,bottom
    overlay:ClearAllPoints()
    overlay:SetPoint("TOPLEFT",frame,"TOPLEFT",left-padding,padding-top)
    overlay:SetPoint("BOTTOMRIGHT",frame,"TOPLEFT",right+padding,-bottom-padding)
end

function M:IsEditing()
    return self.editing==true and K:CanConfigure()
end

function Controller:Begin()
    if not M:IsEditing() or not self.overlay:IsShown() or self.owner.moving then return end
    M:Select(self.key)
    self.dragLeft,self.dragBottom=rectangle(self.frame)
    self.frame:StartMoving();self.owner.moving=true
end
function Controller:Finish()
    if not self.owner.moving then return end
    self.frame:StopMovingOrSizing();self.owner.moving=false
    local x,y=rectangle(self.frame)
    if K:CanConfigure() and x and y and self.dragLeft and self.dragBottom then
        local db=self.getDB()
        db.x=K.Number(db.x,0)+x-self.dragLeft
        db.y=K.Number(db.y,0)+y-self.dragBottom
        self:Position()
        K:Signal("UI_EDITOR")
    end
    self.dragLeft,self.dragBottom=nil,nil
end
function Controller:Update(editing,bounds)
    local shown=editing and self.frame:IsShown() or false
    if shown then self:Fit(bounds) else self:Finish() end
    self.overlay:SetShown(shown)
end
function Controller:Position()
    if self.owner.moving then return end
    local db=self.getDB()
    self.frame:ClearAllPoints()
    self.frame:SetPoint(db.point or "CENTER",UIParent,db.relative or "CENTER",K.Number(db.x,0),K.Number(db.y,0))
end
function Controller:SetSelected(selected)
    self.overlay:SetFrameLevel(selected and 160 or 150)
    self.overlay:SetBackdropColor(.05,.2,.32,selected and .25 or .16)
    if selected then
        self.overlay:SetBackdropBorderColor(.38,.77,1,1)
        self.caption:SetTextColor(.38,.77,1)
    else
        self.overlay:SetBackdropBorderColor(.24,.42,.55,1)
        self.caption:SetTextColor(.88,.9,.94)
    end
end

function M:Create(key,frame,owner,name)
    local def=definitions[key]
    local c=setmetatable({key=key,frame=frame,owner=owner,getDB=function() return options(K.db,def) end},Controller)
    self.controllers[key]=c
    frame:SetMovable(true);frame:SetClampedToScreen(true)
    local overlay=CreateFrame("Frame",name,UIParent,"BackdropTemplate")
    c.overlay=overlay
    overlay:SetFrameStrata("FULLSCREEN_DIALOG");overlay:SetFrameLevel(150)
    overlay:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    overlay:EnableMouse(true);overlay:RegisterForDrag("LeftButton")
    overlay:SetScript("OnMouseDown",function(_,mouse) if mouse=="LeftButton" then M:Select(key) end end)
    overlay:SetScript("OnDragStart",function() c:Begin() end)
    overlay:SetScript("OnDragStop",function() c:Finish() end)
    overlay:SetScript("OnMouseUp",function(_,mouse) if mouse=="LeftButton" then c:Finish() end end)
    overlay:SetScript("OnHide",function() c:Finish() end)
    overlay:Hide()
    local caption=overlay:CreateFontString(nil,"OVERLAY","GameFontNormal")
    caption:SetFont(GameFontNormal:GetFont(),13,"OUTLINE")
    caption:SetPoint("BOTTOMLEFT",overlay,"TOPLEFT",0,4);caption:SetText(def.title)
    c.caption=caption;c:SetSelected(key==self.selected)
    return c
end

function M:Select(key)
    if not self:IsEditing() or not self.controllers[key] then return end
    self.selected=key;K.db.editor.selected=key
    for name,c in pairs(self.controllers) do c:SetSelected(key==name) end
    K:Signal("UI_EDITOR")
end

local function relativeOffset(db,width,height)
    local anchor=anchorFractions[db.relative] or anchorFractions.CENTER
    return (anchor[1]-.5)*width,(.5-anchor[2])*height
end
function M:Coordinates()
    local c=self.controllers[self.selected]
    if not c then return 0,0 end
    local db=c.getDB()
    local dx,dy=relativeOffset(db,UIParent:GetSize())
    return K.Number(db.x,0)+dx,K.Number(db.y,0)+dy
end
function M:SetCoordinates(x,y)
    local c=self.controllers[self.selected]
    x,y=K.Number(x),K.Number(y)
    if not self:IsEditing() or not c then return false,L["请先选中一个框体。"] end
    if not x or not y or x~=x or y~=y or math.abs(x)==math.huge or math.abs(y)==math.huge then
        return false,L["请输入有效的 X、Y 坐标。"]
    end
    c:Finish()
    local db=c.getDB()
    local sw,sh=UIParent:GetSize()
    local width,height=c.frame:GetSize()
    local anchor=anchorFractions[db.point] or anchorFractions.CENTER
    local centerX,centerY=(.5-anchor[1])*width,(anchor[2]-.5)*height
    local maxX,maxY=math.max(0,(sw-width)/2),math.max(0,(sh-height)/2)
    local dx,dy=relativeOffset(db,sw,sh)
    db.x=K.Clamp(x+centerX,-maxX,maxX)-centerX-dx
    db.y=K.Clamp(y+centerY,-maxY,maxY)-centerY-dy
    c:Position();K:Signal("UI_EDITOR")
    return true
end
function M:Nudge(dx,dy)
    local x,y=self:Coordinates()
    local step=K.Clamp(K.db.editor.step,1,100)
    return self:SetCoordinates(x+dx*step,y+dy*step)
end
function M:ResetSelected()
    local c,def=self.controllers[self.selected],definitions[self.selected]
    if not self:IsEditing() or not c then return end
    c:Finish();K[def.module]:ResetPosition(def.section)
    K:Signal("UI_EDITOR")
end

function M:RefreshDisplays()
    local refreshed={}
    for _,def in ipairs(self.definitions) do
        local module=K[def.module]
        if module and not refreshed[module] then
            module:Apply();refreshed[module]=true
        end
    end
end
function M:OpenEditor()
    if not K:CanConfigure() then K:Print(L["请在脱战后编辑 UI。"]);return false end
    if self.editing then return true end
    K.UI:CreateEditor()
    self.returnPage=K.UI.current or "chat"
    self.editing=true
    if K.UI.frame then K.UI.frame:Hide() end
    self:RefreshDisplays()
    local key=K.db.editor.selected
    self:Select(self.controllers[key] and key or self.definitions[1].key)
    K.UI.editor:Show()
    return true
end
function M:CloseEditor(restore)
    if not self.editing then return end
    self.editing=false
    for _,c in pairs(self.controllers) do c:Update(false) end
    if K.UI.editor then K.UI.editor:Hide() end
    self:RefreshDisplays()
    if restore~=false and K:CanConfigure() then K:Open(self.returnPage) end
end

K:RegisterModule("Movers",function()
    for _,def in ipairs(M.definitions) do options(K.db,def).locked=nil end
    K:On("PLAYER_REGEN_DISABLED",M,function() M:CloseEditor(false) end)
end)
