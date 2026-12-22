local L=select(2,...).L
local _,A=...
if not A.engine then return end
local K=A.engine
local S=K.LootRollResults or {queue={},visibleRows={}}
K.LootRollResults=S

local solid="Interface\\Buttons\\WHITE8X8"
local rowHeight,visibleLimit=22,5
local options={
    need={L["需求"],.52,.84,.48},greed={L["贪婪"],.9,.72,.34},pass={L["放弃"],.6,.6,.62},
    transmog={L["幻化"],.76,.53,.93},disenchant={L["分解"],.55,.75,.96},
    waiting={L["待选择"],.62,.62,.64},
}

local sample={
    preview=true,name=L["无尽黑暗之刃"],quality=4,icon="Interface\\Icons\\INV_Sword_09",winner=L["队友一"],
    rows={
        {name=L["队友一"],choice="need",roll=98,winner=true},
        {name=L["队友二"],choice="need",roll=75},
        {name=L["队友三"],choice="greed",roll=89},
        {name=L["队友四"],choice="greed",roll=42},
        {name=L["队友五"],choice="pass"},{name=L["队友六"],choice="waiting"},
    },
}

local function label(owner,align)
    local f=owner:CreateFontString(nil,"OVERLAY","GameFontNormal")
    f:SetWordWrap(false);f:SetJustifyH(align or "LEFT")
    return f
end

function S:Create()
    if self.frame then return end
    local frame=CreateFrame("Frame","KzzToolboxLootRollResults",UIParent,"BackdropTemplate")
    self.frame=frame
    frame:SetBackdrop({bgFile=solid,edgeFile=solid,edgeSize=1})
    frame:SetFrameStrata("DIALOG");frame:SetClampedToScreen(true);frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel",function(_,delta) self.scroll:SetValue(self.scroll:GetValue()-delta) end)
    frame:SetScript("OnUpdate",function(owner,elapsed)
        if self.editing or not self.result or owner:IsMouseOver() then return end
        self.remaining=self.remaining-elapsed
        if self.remaining<=0 then self:Dismiss() end
    end)
    local icon=frame:CreateTexture(nil,"ARTWORK")
    icon:SetPoint("TOPLEFT",8,-8);icon:SetSize(34,34);icon:SetTexCoord(.075,.925,.075,.925)
    frame.icon=icon
    frame.title=label(frame)
    frame.title:SetPoint("TOPLEFT",icon,"TOPRIGHT",8,0)
    frame.title:SetPoint("TOPRIGHT",-29,-8)
    frame.winner=label(frame)
    frame.winner:SetPoint("BOTTOMLEFT",icon,"BOTTOMRIGHT",8,0)
    frame.winner:SetPoint("RIGHT",-12,0)
    frame.winner:SetFont(GameFontNormal:GetFont(),12,"OUTLINE")
    frame.winner:SetTextColor(.93,.79,.49)
    local close=CreateFrame("Button",nil,frame)
    close:SetSize(20,20);close:SetPoint("TOPRIGHT",-4,-4)
    close:SetNormalFontObject(GameFontNormal);close:SetHighlightFontObject(GameFontHighlight)
    close:SetText("×");close:SetScript("OnClick",function()
        if not self.editing then self:Dismiss() end
    end)

    local scroll=CreateFrame("Slider",nil,frame,"BackdropTemplate")
    self.scroll=scroll
    scroll:SetOrientation("VERTICAL")
    scroll:SetPoint("TOPRIGHT",-8,-48);scroll:SetPoint("BOTTOMRIGHT",-8,8);scroll:SetWidth(6)
    scroll:SetBackdrop({bgFile=solid});scroll:SetBackdropColor(.2,.2,.22,1)
    scroll:SetThumbTexture(solid)
    local thumb=scroll:GetThumbTexture();thumb:SetSize(8,18);thumb:SetVertexColor(.66,.66,.7)
    scroll:SetValueStep(1)
    if scroll.SetObeyStepOnDrag then scroll:SetObeyStepOnDrag(true) end
    scroll:SetScript("OnValueChanged",function() self:PaintRows() end)

    for i=1,visibleLimit do
        local row=CreateFrame("Frame",nil,frame)
        row:SetPoint("TOPLEFT",8,-48-(i-1)*rowHeight)
        row:SetPoint("RIGHT",-23,0);row:SetHeight(rowHeight)
        row.background=row:CreateTexture(nil,"BACKGROUND");row.background:SetAllPoints(row)
        row.name,row.choice,row.value=label(row),label(row),label(row,"RIGHT")
        row.name:SetPoint("LEFT",7,0);row.name:SetPoint("RIGHT",row,"CENTER",8,0)
        row.choice:SetPoint("LEFT",row,"CENTER",18,0)
        row.value:SetPoint("RIGHT",-7,0)
        self.visibleRows[i]=row
    end
    frame:Hide()
    if A.shared then
        self.mover=K.Movers:Create("lootRollResults",frame,self,"KzzToolboxLootRollResultsMover")
    end
    self:Position()
end

function S:Position()
    if not self.frame then return end
    if self.mover then
        self.mover:Position()
        return
    end
    local pos = K.db.lootRollResults
    self.frame:ClearAllPoints()
    self.frame:SetPoint(pos.point or "CENTER", UIParent, pos.relative or "CENTER",
        K.Number(pos.x, 0), K.Number(pos.y, 0))
end

function S:PaintRows()
    if not self.displayed then return end
    local offset=math.floor(self.scroll:GetValue()+.5)
    local size=K.Clamp(K.db.lootRoll.fontSize,12,18)
    local font=GameFontNormal:GetFont()
    for i,row in ipairs(self.visibleRows) do
        local info=self.displayed.rows[offset+i]
        if info then
            local choice=options[info.choice] or options.waiting
            row.name:SetFont(font,size,"OUTLINE")
            row.choice:SetFont(font,math.min(size,15),"OUTLINE")
            row.value:SetFont(font,size,"OUTLINE")
            row.background:SetColorTexture(1,.73,.30,info.winner and .17 or i%2==1 and .035 or .065)
            row.name:SetText((info.winner and "★ " or "")..info.name)
            local color=info.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
            if color then row.name:SetTextColor(color.r,color.g,color.b)
            else row.name:SetTextColor(.95,.94,.91) end
            row.choice:SetText(choice[1]);row.choice:SetTextColor(choice[2],choice[3],choice[4])
            row.value:SetText(info.roll or "")
            row.value:SetTextColor(info.winner and 1 or .95,info.winner and .8 or .94,info.winner and .49 or .91)
        end
        row:SetShown(info~=nil)
    end
end

function S:Draw(result)
    self:Create()
    local changed=self.displayed~=result
    self.displayed=result
    local db,frame=K.db.lootRoll,self.frame
    local color=ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[result.quality]
    local red,green,blue=.9,.9,.92
    if color then red,green,blue=color.r,color.g,color.b end
    local width=K.Clamp(db.width,250,500)
    frame:SetSize(width,56+rowHeight*math.min(visibleLimit,#result.rows))
    frame:SetBackdropColor(.052,.051,.062,.98*(1-K.Clamp(db.backgroundTransparency,0,100)/100))
    frame:SetBackdropBorderColor(.18+red*.27,.18+green*.27,.22+blue*.27)
    frame.icon:SetTexture(result.icon)
    frame.title:SetTextColor(red,green,blue)
    frame.title:SetText(result.name)
    frame.winner:SetText(result.winner and (L["获胜  "]..result.winner)
        or result.allPassed and L["全部放弃"] or L["掷骰结束"])
    local maximum=math.max(0,#result.rows-visibleLimit)
    self.scroll:SetMinMaxValues(0,maximum)
    if changed then self.scroll:SetValue(0) end
    self.scroll:SetShown(maximum>0)
    local toolboxEditing = self.editing and not self.unlockEditing
    frame:SetFrameStrata(toolboxEditing and "FULLSCREEN_DIALOG" or "DIALOG")
    if not self.unlockEditing then self:Position() end
    self:PaintRows();frame:Show()
    if self.mover then self.mover:Update(toolboxEditing) end
end

function S:Apply()
    self.editing=(self.unlockEditing and not InCombatLockdown()) or (A.shared and K.Movers:IsEditing())
    local result=self.editing and sample or self.result
    if result then
        self:Draw(result)
    elseif self.frame then
        self.displayed=nil
        if self.mover then self.mover:Update(false) end
        self.frame:Hide()
    end
end

function S:ShowResult(result)
    self.result=result
    self.remaining=K.Clamp(K.db.lootRoll.resultDuration,1,15)
    self:Apply()
end

function S:Push(result)
    if not self.result or self.result.preview then self:ShowResult(result);return end
    if #self.queue>=16 then table.remove(self.queue,1) end
    self.queue[#self.queue+1]=result
end

function S:Dismiss()
    local nextResult=table.remove(self.queue,1)
    if nextResult then self:ShowResult(nextResult);return end
    self.result,self.remaining=nil,nil
    self:Apply()
end

function S:Clear()
    self.queue={};self:Dismiss()
end

function S:Preview()
    if InCombatLockdown() or (self.result and not self.result.preview) then return end
    self:ShowResult(sample)
end

function S:ResetPosition()
    local db,defaults=K.db.lootRollResults,K.defaults.lootRollResults
    for _,key in ipairs({"point","relative","x","y"}) do db[key]=defaults[key] end
    self:Position()
end

-- The Toolbox instance already owns the event subscriptions.
if A.shared then return end
K:RegisterModule("LootRollResults",nil,function() S:Apply() end)
