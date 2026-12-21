local _,A=...
if not A.engine or A.shared then return end
local K=A.engine
local P={rows={},hookedPanels={},pendingIDs={},requested={},foreign={}}
K.CharacterPanel=P
local slots={"Head","Neck","Shoulder","Shirt","Chest","Waist","Legs","Feet","Wrist","Hands",
    "Finger0","Finger1","Trinket0","Trinket1","Back","MainHand","SecondaryHand","Ranged","Tabard"}
local function read(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d=pcall(fn,...);if ok then return a,b,c,d end
end
local function number(v)
    if K.Plain(v) and type(v)=="number" and v==v and v~=math.huge and v~=-math.huge then return v end
end
local function text(v) if K.Plain(v) and type(v)=="string" and v~="" then return v end end
function P:Enabled()
    local db=K.db.characterPanel
    return not K:EllesmereActive() and (db.durability or db.itemLevel)
end
function P:Visible()
    return self.panel and self.panel:IsShown() and (not CharacterFrame or CharacterFrame:IsShown())
end
function P:Quiet(target)
    if not target or type(target.GetAlpha)~="function" or type(target.SetAlpha)~="function" then return end
    if self.foreign[target]==nil then
        local alpha=number(read(target.GetAlpha,target));if not alpha then return end
        self.foreign[target]=alpha
    end
    target:SetAlpha(0)
end
function P:RestoreForeign()
    for target,alpha in pairs(self.foreign) do target:SetAlpha(alpha) end
    self.foreign={}
end
function P:Row(id,button)
    local row=self.rows[id]
    if not row or row.button~=button then
        if row then row.frame:Hide() end
        local frame=CreateFrame("Frame",nil,button)
        frame:EnableMouse(false)
        row={frame=frame,button=button,level=frame:CreateFontString(nil,"OVERLAY","GameFontNormal"),
            durability=frame:CreateFontString(nil,"OVERLAY","GameFontNormal")}
        self.rows[id]=row
    end
    local anchor=button.icon or button.Icon or button
    row.frame:SetAllPoints(anchor)
    row.frame:SetFrameLevel(math.max(150,(number(read(button.GetFrameLevel,button)) or 1)+20))
    local path=STANDARD_TEXT_FONT or GameFontNormal:GetFont()
    for _,label in ipairs({row.level,row.durability}) do
        label:SetFont(path,12,"OUTLINE");label:SetWordWrap(false)
    end
    row.level:ClearAllPoints();row.level:SetPoint("TOPRIGHT",anchor,"TOPRIGHT",-2,-1);row.level:SetJustifyH("RIGHT")
    row.durability:ClearAllPoints();row.durability:SetPoint("BOTTOMLEFT",anchor,"BOTTOMLEFT",2,1);row.durability:SetJustifyH("LEFT")
    -- Only quiet the known per-slot number labels, preserving enchants and the side panel.
    self:Quiet(button.iLvlText)
    self:Quiet(button.ItemLevelFrame and button.ItemLevelFrame.levelString)
    self:Quiet(button.TinyInspectDurabilityFrame)
    row.frame:Show()
    return row
end
function P:ReadLevel(row,id)
    row.level:SetText("")
    local itemID=number(read(GetInventoryItemID,"player",id))
    local link=text(read(GetInventoryItemLink,"player",id))
    if itemID and itemID<=0 then itemID=nil end
    if not itemID and link then itemID=tonumber(link:match("item:(%d+)")) end
    if not itemID and not link then return end
    local item=link or itemID
    local detailed=read(C_Item and C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo,item)
    if not K.Plain(detailed) then return end
    local level=number(detailed)
    if not level or level<=0 then
        local _,_,_,base=read(C_Item and C_Item.GetItemInfo or GetItemInfo,item)
        level=number(base)
    end
    if level and level>0 then
        row.level:SetFormattedText("%d",math.floor(level+.5))
        local quality=number(read(GetInventoryItemQuality,"player",id))
        local color=quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
        row.level:SetTextColor(color and number(color.r) or 1,color and number(color.g) or 1,color and number(color.b) or 1)
    elseif itemID then
        self.pendingIDs[itemID]=true
        if not self.requested[itemID] and C_Item and C_Item.RequestLoadItemDataByID then
            self.requested[itemID]=true;read(C_Item.RequestLoadItemDataByID,itemID)
        end
    end
end
function P:ReadDurability(row,id)
    row.durability:SetText("")
    local current,total=read(GetInventoryItemDurability,id)
    current,total=number(current),number(total)
    if not current or not total or total<=0 then return end
    local percent=math.floor(math.max(0,math.min(1,current/total))*100+1e-7)
    row.durability:SetFormattedText("%d%%",percent)
    if percent>79 then row.durability:SetTextColor(0,1,0)
    elseif percent>59 then row.durability:SetTextColor(1,215/255,0)
    elseif percent>39 then row.durability:SetTextColor(1,140/255,0)
    elseif percent>19 then row.durability:SetTextColor(1,69/255,0)
    else row.durability:SetTextColor(1,0,0) end
end
function P:Refresh(items)
    if not self:Enabled() or not self:Visible() then return end
    if items then self.pendingIDs={} end
    local db=K.db.characterPanel
    for id,name in ipairs(slots) do
        local button=_G["Character"..name.."Slot"]
        if button then
            local row=self:Row(id,button)
            if not db.itemLevel then row.level:SetText("") elseif items then self:ReadLevel(row,id) end
            if db.durability then self:ReadDurability(row,id) else row.durability:SetText("") end
        elseif self.rows[id] then self.rows[id].frame:Hide() end
    end
end
function P:Queue(items)
    if not self:Enabled() or not self:Visible() then return end
    self.itemDirty=self.itemDirty or items
    if self.queued then return end
    self.queued=true
    K:After("character-panel",.1,function()
        local dirty=P.itemDirty;P.queued,P.itemDirty=nil,nil
        P:Refresh(dirty)
    end)
end
function P:Close()
    K:CancelAfter("character-panel");self.queued,self.itemDirty=nil,nil
    self.pendingIDs,self.requested={},{}
    if self.frame then
        self.frame:UnregisterAllEvents()
        if self:Enabled() then self.frame:RegisterEvent("ADDON_LOADED") end
    end
    for _,row in pairs(self.rows) do row.frame:Hide();row.level:SetText("");row.durability:SetText("") end
    self:RestoreForeign()
end
function P:Open()
    if not self:Enabled() or not self:Visible() then self:Close();return end
    for _,event in ipairs({"PLAYER_EQUIPMENT_CHANGED","UPDATE_INVENTORY_DURABILITY","GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT"}) do
        self.frame:RegisterEvent(event)
    end
    self.frame:RegisterUnitEvent("UNIT_INVENTORY_CHANGED","player")
    self:Queue(true)
end
function P:Bind()
    local panel=PaperDollFrame or CharacterFrame
    self.panel=panel
    if panel and not self.hookedPanels[panel] then
        self.hookedPanels[panel]=true
        panel:HookScript("OnShow",function() if P.frame and P.panel==panel and P:Enabled() then P:Open() end end)
        panel:HookScript("OnHide",function() if P.panel==panel then P:Close() end end)
    end
    if not self.slotHook and type(PaperDollItemSlotButton_Update)=="function" then
        self.slotHook=true
        hooksecurefunc(_G,"PaperDollItemSlotButton_Update",function() if P:Enabled() then P:Queue(true) end end)
    end
end
function P:Apply()
    if not self:Enabled() then self:Close();return end
    if not self.frame then
        self.frame=CreateFrame("Frame")
        self.frame:SetScript("OnEvent",function(_,event,arg)
            if event=="ADDON_LOADED" then P:Bind();if P:Visible() then P:Open() end
            elseif event=="GET_ITEM_INFO_RECEIVED" or event=="ITEM_DATA_LOAD_RESULT" then
                local id=number(arg);if id and P.pendingIDs[id] then P:Queue(true) end
            elseif event=="UNIT_INVENTORY_CHANGED" then
                if K.Plain(arg) and arg=="player" then P:Queue(true) end
            else P:Queue(event~="UPDATE_INVENTORY_DURABILITY") end
        end)
    end
    self.frame:RegisterEvent("ADDON_LOADED")
    self:Bind()
    if self:Visible() then self:Open() else self:Close() end
end
K:RegisterModule("CharacterPanel",function()
    K:On("ADDON_LOADED",P,function(_,name)
        if name=="EllesmereUI" then P:Apply();K:Signal("SETTINGS") end
    end)
end,function() P:Apply() end)
