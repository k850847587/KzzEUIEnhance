local L=select(2,...).L
local _,A=...
if not A.engine or (A.shared and GetLocale()~="enUS") then return end
local K=A.engine
local P=A.shared and getmetatable(K.EquipmentPanel).__index or {}
local function instance(inspect)
    return setmetatable({rows={},records={},pending={},requested={},bound={},foreign={},foreignHooks={},isInspect=inspect,
        hostName=inspect and "InspectFrame" or "CharacterFrame",pageName=inspect and "InspectPaperDollFrame" or "PaperDollFrame",
        timerKey=inspect and "equipment-inspect" or "equipment-panel"}, {__index=P})
end
local M=K.EquipmentPanel
if not M then
    M=instance(false);M.inspect=instance(true)
    M.comparison=instance(false);M.comparison.isComparison=true
    M.comparison.hostName,M.comparison.pageName="InspectFrame","InspectPaperDollFrame"
    M.comparison.anchorPanel=M.inspect;M.inspect.comparisonView=M.comparison
    K.EquipmentPanel=M
end
local D=K.EquipmentInfo
local call,number,text=D.Call,D.Number,D.Text
local enchantedIcon=136243 -- Interface\\Icons\\Trade_Engineering, shared gear marker.
local function color(quality)
    local value=quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    return value and number(value.r) or .95,value and number(value.g) or .95,value and number(value.b) or .95
end
local function font(parent,size)
    local f=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    f:SetFont(GameFontNormal:GetFont(),size,"OUTLINE");f:SetWordWrap(false);f:SetJustifyH("LEFT")
    return f
end
function P:MigrateDefaults()
    local db=K.db.equipmentPanel
    if db.layoutDefaultsVersion==1 then return end
    if db.width==310 then db.width=265 end
    if db.fontSize==13 then db.fontSize=14 end
    db.layoutDefaultsVersion=1
end
function P:Host() return _G[self.hostName] end
function P:Page() return _G[self.pageName] end
function P:Visible()
    local host,page=self:Host(),self:Page()
    local visible=K.db.equipmentPanel.enabled and host and host:IsShown() and page and page:IsShown()
    if self.isComparison then
        local anchor=self.anchorPanel
        return visible and anchor.open and anchor.window and anchor.window:IsShown()
    end
    return visible
end
function P:Active()
    return self:Visible() or self.comparison and self.comparison:Visible()
end
function P:SyncComparison()
    local view=self.comparison
    if not view then return end
    if not view:Visible() then
        view.open=false;if view.window then view.window:Hide() end;return
    end
    view:Create();view.open=true
    view.records,view.header=self.records,self.header
    view:Background();view:Layout();view:Paint();view.window:Show()
end
function P:QuietForeign()
    local host,page=self:Host(),self:Page()
    for _,f in pairs({page and page.ZBLsit,page and page.inspectFrame,host and host.ZBLsit,
        host and host.inspectFrame,self.isInspect and host and host.ZBLsit_C}) do
        if f and f~=self.window and type(f.Hide)=="function" then
            if self.foreign[f]==nil then self.foreign[f]=f:IsShown() and true or false end
            if not self.foreignHooks[f] then
                self.foreignHooks[f]=true
                f:HookScript("OnShow",function(owner)
                    if self.open and self:Visible() then self.foreign[owner]=true;owner:Hide() end
                end)
            end
            f:Hide()
        end
    end
end
function P:RestoreForeign()
    local previous=self.foreign;self.foreign={}
    for f,shown in pairs(previous) do if shown then f:Show() end end
end
function P:FindBackground()
    local host=self:Host()
    for _,f in pairs({host.bg,host.backdrop}) do
        local backdrop=f and call(f.GetBackdrop,f)
        if type(backdrop)=="table" and backdrop.bgFile then return f,backdrop end
    end
    local ok,children=pcall(function() return {host:GetChildren()} end)
    if ok then
        local level=number(call(host.GetFrameLevel,host)) or 1
        for _,f in ipairs(children) do
            if f~=self.window then
                local backdrop=call(f.GetBackdrop,f)
                local childLevel=number(call(f.GetFrameLevel,f))
                if type(backdrop)=="table" and backdrop.bgFile and childLevel and childLevel<=level then return f,backdrop end
            end
        end
    end
end
function P:Background()
    if InCombatLockdown() then return end
    local reference,backdrop=self:FindBackground()
    local r,g,b,a=0,0,0,.75
    local br,bg,bb,ba=0,0,0,1
    if reference then
        r,g,b,a=call(reference.GetBackdropColor,reference)
        br,bg,bb,ba=call(reference.GetBackdropBorderColor,reference)
    end
    local ok=pcall(self.window.SetBackdrop,self.window,backdrop or
        {bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    if not ok then self.window:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1}) end
    self.window:SetBackdropColor(number(r) or 0,number(g) or 0,number(b) or 0,number(a) or .75)
    self.window:SetBackdropBorderColor(number(br) or 0,number(bg) or 0,number(bb) or 0,number(ba) or 1)
    local pattern=reference and reference.__bgTex
    local texture=pattern and call(pattern.GetTexture,pattern)
    if K.Plain(texture) and (type(texture)=="string" or type(texture)=="number") then
        self.pattern:SetTexture(texture);self.pattern:SetBlendMode(text(call(pattern.GetBlendMode,pattern)) or "ADD")
        local tr,tg,tb,ta=call(pattern.GetVertexColor,pattern)
        self.pattern:SetVertexColor(number(tr) or 1,number(tg) or 1,number(tb) or 1,number(ta) or 1)
        self.pattern:SetAlpha(number(call(pattern.GetAlpha,pattern)) or 1);self.pattern:Show()
    else self.pattern:Hide() end
end
function P:Tooltip(row,enchant)
    local data=row.data
    if not data or data.empty then return end
    if self.isInspect and not InCombatLockdown() and not self:InspectCurrent() then return end
    GameTooltip:SetOwner(enchant and row.enchant or row.link,"ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    if not data.id then GameTooltip:AddLine(L["装备信息暂不可读取"],.7,.7,.7);GameTooltip:Show();return end
    if InCombatLockdown() then
        GameTooltip:AddLine(data.name or L["装备信息"],color(data.quality))
        if enchant and data.effect then GameTooltip:AddLine(data.effect,1,.82,0,true) end
    elseif enchant then
        local e=data.enchant
        if not e then return end
        if e.state=="missing" then GameTooltip:AddLine(data.slotName..L["未附魔"],1,.3,.3)
        elseif e.state=="pending" then GameTooltip:AddLine(L["附魔信息待读取"],.7,.7,.7)
        else
            local shown
            if e.spell and GameTooltip.SetSpellByID then shown=pcall(GameTooltip.SetSpellByID,GameTooltip,e.spell)
            elseif e.item and GameTooltip.SetItemByID then shown=pcall(GameTooltip.SetItemByID,GameTooltip,e.item) end
            if not shown then GameTooltip:AddLine(e.name or (e.state=="unknown" and L["未知附魔"] or L["装备附魔"]),1,.82,0) end
            if data.effect then GameTooltip:AddLine(data.effect,0,1,.3,true) end
            GameTooltip:AddLine(L["附魔 ID："]..e.id,.7,.7,.7)
            if e.spell then GameTooltip:AddLine(L["法术 ID："]..e.spell,.7,.7,.7) end
            if e.item and K.db.equipmentPanel.sources then
                local source=D:Source(e.item)
                if source then GameTooltip:AddLine(L["来源："]..source,.6,.85,1,true) end
            end
        end
    else
        local shown=GameTooltip.SetInventoryItem and pcall(GameTooltip.SetInventoryItem,GameTooltip,data.unit or "player",data.slot)
        if not shown and data.link then pcall(GameTooltip.SetHyperlink,GameTooltip,data.link) end
        if K.db.equipmentPanel.sources then
            local source=D:Source(data.id)
            GameTooltip:AddLine(L["来源："]..(source or L["暂无来源资料"]),.6,.85,1,true)
        end
    end
    GameTooltip:Show()
end
function P:Create()
    if self.window then return end
    local host=self:Host()
    local name=self.isComparison and "KzzToolboxCompareEquipmentPanel" or self.isInspect and "KzzToolboxInspectEquipmentPanel" or "KzzToolboxEquipmentPanel"
    local f=CreateFrame("Frame",name,host,"BackdropTemplate")
    self.window=f;f:Hide();f:SetFrameLevel(host:GetFrameLevel()+5)
    self.pattern=f:CreateTexture(nil,"BACKGROUND",nil,1);self.pattern:SetAllPoints(f)
    self.pattern:SetHorizTile(true);self.pattern:SetVertTile(true);self.pattern:Hide()
    local title=CreateFrame("Frame",nil,f)
    title:SetFrameLevel(f:GetFrameLevel()+1)
    title:SetPoint("TOPLEFT",f,"TOPLEFT",0,0)
    title:SetPoint("TOPRIGHT",f,"TOPRIGHT",0,0)
    title:SetHeight(34)
    self.classIcon=title:CreateTexture(nil,"ARTWORK")
    self.classIcon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
    self.classIcon:SetSize(22,22)
    self.classIcon:SetPoint("TOPLEFT",title,"TOPLEFT",6,-6)
    self.name=font(title,15)
    self.name:SetHeight(22)
    self.name:SetPoint("TOPLEFT",title,"TOPLEFT",31,-6)
    self.level=font(f,13);self.spec=font(f,13);self.spec:SetJustifyH("RIGHT")
    self.specTitle=font(f,13)
    self.specTitle:SetText(L["|cffffff00专精：|r"])
    self.specArt=f:CreateTexture(nil,"ARTWORK")
    self.specArt:SetPoint("RIGHT",self.spec,"LEFT",-3,0)
    self.specArt:SetTexCoord(.075,.925,.075,.925)
    self.specArt:Hide()
    local eui=EllesmereUI
    local atlas="UI-HUD-ActionBar-IconFrame"
    local getInfo=eui.StockAtlasInfo or (C_Texture and C_Texture.GetAtlasInfo)
    local maskInfo=call(getInfo,atlas.."-Mask")
    if maskInfo and call(getInfo,atlas) then
        local mask=f:CreateMaskTexture()
        if eui.StockMask then eui.StockMask(mask,atlas.."-Mask") else mask:SetAtlas(atlas.."-Mask") end
        mask:SetPoint("CENTER",self.specArt)
        self.specArt:AddMaskTexture(mask)
        self.specMask,self.specMaskInfo=mask,maskInfo
        local ring=f:CreateTexture(nil,"OVERLAY",nil,2)
        if eui.StockAtlas then eui.StockAtlas(ring,atlas) else ring:SetAtlas(atlas) end
        ring:SetVertexColor(eui.GetAccentColor())
        if eui.RegAccent then eui.RegAccent({type="vertex",obj=ring}) end
        ring:SetPoint("TOPLEFT",self.specArt)
        ring:Hide()
        self.specRing=ring
    end
    self.line=f:CreateTexture(nil,"BORDER");self.line:SetColorTexture(.3,.3,.3,.55)
    self.footerLine=f:CreateTexture(nil,"BORDER");self.footerLine:SetColorTexture(.3,.3,.3,.55)
    self.footer=font(f,12);self.footer:SetTextColor(.65,.7,.76)
    for _,slot in ipairs(D.slots) do
        local row=CreateFrame("Frame",nil,f);row.slot=slot[1];row.label=slot[2]
        row.tag=CreateFrame("Frame",nil,row,"BackdropTemplate")
        row.tag:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        row.tag:SetBackdropColor(0,.12,.13,.2);row.tag:SetBackdropBorderColor(0,.8,.85,.5)
        row.tag.text=font(row.tag,13);row.tag.text:SetPoint("CENTER");row.tag.text:SetText(row.label)
        row.link=CreateFrame("Button",nil,row);row.level=font(row.link,13);row.name=font(row.link,13)
        row.name:SetJustifyH("LEFT")
        row.link:SetScript("OnEnter",function() self:Tooltip(row) end)
        row.link:SetScript("OnLeave",function() GameTooltip:Hide() end)
        row.link:SetScript("OnClick",function()
            if row.data and row.data.link and HandleModifiedItemClick then HandleModifiedItemClick(row.data.link) end
        end)
        row.enchant=CreateFrame("Button",nil,row,"BackdropTemplate")
        row.enchant:SetBackdrop({edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        row.enchant.icon=row.enchant:CreateTexture(nil,"ARTWORK");row.enchant.icon:SetPoint("TOPLEFT",1,-1)
        row.enchant.icon:SetPoint("BOTTOMRIGHT",-1,1);row.enchant.icon:SetTexCoord(.08,.92,.08,.92)
        row.enchant:SetScript("OnEnter",function() self:Tooltip(row,true) end)
        row.enchant:SetScript("OnLeave",function() GameTooltip:Hide() end)
        self.rows[slot[1]]=row
    end
    local function tintSlots(r,g,b)
        for _,row in pairs(self.rows) do row.tag.text:SetTextColor(r,g,b,.9) end
    end
    tintSlots(eui.GetAccentColor())
    if eui.RegAccent then eui.RegAccent({type="callback",fn=tintSlots}) end
    f:HookScript("OnSizeChanged",function() if self.open and not self.layoutBusy then self:Layout() end end)
end
local function stringWidth(label)
    return math.max(0,number(call(label.GetUnboundedStringWidth or label.GetStringWidth,label)) or 0)
end
function P:PlaceRow(row)
    if not row.available then return end
    local levelWidth=row.level:GetText()~="" and math.max(1,stringWidth(row.level)) or 1
    local nameGap=row.level:GetText()~="" and 2 or 0
    local reserve=row.showEnchant and (row.iconSize+4) or 0
    local nameWidth=math.max(1,math.min(stringWidth(row.name),row.available-levelWidth-nameGap-reserve))
    row.level:ClearAllPoints();row.level:SetPoint("LEFT",row.link,"LEFT",0,0);row.level:SetWidth(levelWidth)
    row.name:ClearAllPoints();row.name:SetPoint("LEFT",row.level,"RIGHT",nameGap,0);row.name:SetWidth(nameWidth)
    row.link:SetSize(levelWidth+nameGap+nameWidth,row.height)
    row.enchant:ClearAllPoints();row.enchant:SetPoint("LEFT",row.name,"RIGHT",4,0)
    row.enchant:SetSize(row.iconSize,row.iconSize)
end
function P:Layout()
    if not self.window or self.layoutBusy then return end
    self.layoutBusy=true
    local db=K.db.equipmentPanel;local host=self:Host()
    local anchor=self.anchorPanel and self.anchorPanel.window or host
    local width=K.Clamp(db.width,240,520);local height=math.max(180,number(call(host.GetHeight,host)) or 500)
    self.window:ClearAllPoints();self.window:SetPoint("TOPLEFT",anchor,"TOPRIGHT",4,0)
    self.window:SetPoint("BOTTOMLEFT",anchor,"BOTTOMRIGHT",4,0);self.window:SetWidth(width)
    local headerBottom=56
    local bodyTop,footerSpace=headerBottom+5,33
    local rowHeight=math.max(6,(height-bodyTop-footerSpace)/#D.slots)
    local fs=math.max(9,math.min(K.Clamp(db.fontSize,10,18),rowHeight-4))
    local path=GameFontNormal:GetFont()
    self.name:SetFont(path,fs+2,"OUTLINE");self.name:SetWidth(width-40)
    self.line:SetPoint("TOPLEFT",4,-headerBottom);self.line:SetPoint("TOPRIGHT",-4,-headerBottom);self.line:SetHeight(1)
    self.level:SetFont(path,fs,"OUTLINE");self.level:ClearAllPoints()
    self.level:SetPoint("BOTTOMLEFT",self.line,"TOPLEFT",2,5);self.level:SetWidth(width*.5)
    self.spec:SetFont(path,fs,"OUTLINE");self.spec:ClearAllPoints()
    self.spec:SetPoint("BOTTOMRIGHT",self.line,"TOPRIGHT",-2,5)
    self.headerWidth=width-16
    self.specSize=18
    self.specTitle:SetFont(path,fs,"OUTLINE")
    self.specArt:SetSize(self.specSize,self.specSize)
    if self.specRing then
        local scale=self.specSize/45
        self.specRing:SetSize(46*scale,45*scale)
        local info=self.specMaskInfo
        self.specMask:SetSize((info.width or 45)*scale,(info.height or 45)*scale)
    end
    self.footerLine:SetPoint("BOTTOMLEFT",4,footerSpace-2);self.footerLine:SetPoint("BOTTOMRIGHT",-4,footerSpace-2);self.footerLine:SetHeight(1)
    self.footer:SetFont(path,fs,"OUTLINE");self.footer:ClearAllPoints()
    self.footer:SetPoint("LEFT",self.window,"BOTTOMLEFT",6,(footerSpace-2)/2);self.footer:SetWidth(width-12)
    local tagWidth=math.max(34,fs*2+10);local tagGap,icon=2,fs
    for i,slot in ipairs(D.slots) do
        local row=self.rows[slot[1]];row:ClearAllPoints();row:SetPoint("TOPLEFT",4,-bodyTop-(i-1)*rowHeight)
        row:SetSize(width-8,rowHeight)
        row.tag:SetPoint("LEFT",row,"LEFT",0,0);row.tag:SetSize(tagWidth,rowHeight-2)
        row.tag.text:SetFont(path,fs,"OUTLINE")
        row.available,row.height,row.iconSize=math.max(30,width-8-tagWidth-tagGap-4),rowHeight,icon
        row.link:ClearAllPoints();row.link:SetPoint("LEFT",row.tag,"RIGHT",tagGap,0)
        row.level:SetFont(path,fs,"OUTLINE");row.name:SetFont(path,fs,"OUTLINE")
        self:PlaceRow(row)
    end
    self.layoutBusy=false
    if self.comparisonView and self.comparisonView.open then self.comparisonView:Layout() end
end
function P:Paint()
    if not self.window then return end
    local h=self.header or {name=self.isComparison and L["自己"] or L["装备信息"],spec=self.isInspect and L["待读取"] or L["待脱战读取"]}
    local class=h.class and ((CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[h.class]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[h.class]))
    self.name:SetText(h.name..(h.level and " ("..h.level..")" or ""))
    self.name:SetTextColor(class and class.r or 1,class and class.g or .82,class and class.b or 0)
    self.level:SetText(L["|cffffff00装等：|r"]..(h.ilevel and string.format("%.2f",h.ilevel) or "—"))
    local available=math.max(1,(self.headerWidth or 224)-stringWidth(self.level))
    local hasArt=h.specIcon~=nil and available>self.specSize+32
    self.specArt:SetShown(hasArt)
    if self.specRing then self.specRing:SetShown(hasArt) end
    if hasArt then
        self.specArt:SetTexture(h.specIcon)
        available=available-self.specSize-6
    end
    self.spec:SetWidth(available)
    self.spec:SetText(h.spec)
    local width=math.max(1,stringWidth(self.spec))
    self.spec:SetWidth(math.min(width,available))
    self.specTitle:ClearAllPoints()
    self.specTitle:SetPoint("RIGHT",hasArt and self.specArt or self.spec,"LEFT",hasArt and -3 or 0,0)
    self.specTitle:SetShown(width+stringWidth(self.specTitle)<=available)
    local coords=h.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[h.class]
    self.classIcon:SetShown(coords~=nil);if coords then self.classIcon:SetTexCoord(unpack(coords)) end
    local sets,seen={},{}
    for _,slot in ipairs(D.slots) do
        local row=self.rows[slot[1]];local data=self.records[slot[1]];row.data=data
        local empty=data and data.empty
        row.level:SetText(data and data.level and tostring(math.floor(data.level+.5)) or "")
        row.level:SetTextColor(1,1,1)
        row.name:SetText(empty and "" or data and data.name and ("["..data.name.."]") or "—")
        row.name:SetTextColor(color(data and data.quality))
        local e=data and data.enchant
        row.showEnchant=K.db.equipmentPanel.enchants and not empty and e and e.state~="none" and e.state~="pending" or false
        row.enchant:SetShown(row.showEnchant)
        if e then
            row.enchant.icon:SetTexture((e.state=="present" or e.state=="unknown") and enchantedIcon or e.icon)
            row.enchant.icon:SetDesaturated(e.state=="missing")
            if e.state=="missing" or e.state=="pending" then row.enchant:SetBackdropBorderColor(.5,.5,.5,1)
            else row.enchant:SetBackdropBorderColor(1,.843,0,.8) end
        end
        self:PlaceRow(row)
        if data and data.set and not seen[data.set] then seen[data.set]=true;sets[#sets+1]=data.set end
    end
    self.footer:SetText(L["套装："]..(self.isInspect and not self.header and "—" or #sets>0 and table.concat(sets,L["，"]) or L["无"]))
end
local inspectIdentityEvents={"PLAYER_TARGET_CHANGED","GROUP_ROSTER_UPDATE"}
function P:ReadInspectIdentity()
    local host=self:Host();local unit=host and host.unit
    if not K.Plain(unit) then return false end
    if unit==nil then return true end
    unit=text(unit);if not unit or type(UnitGUID)~="function" then return false end
    local ok,guid=pcall(UnitGUID,unit)
    if not ok or not K.Plain(guid) then return false end
    if guid==nil then return true,nil,unit end
    guid=text(guid);return guid~=nil,guid,unit
end
function P:ReleaseInspectGuard()
    local guard=self.inspectGuard
    self.inspectGuard,self.inspectIdentityPending=nil,nil
    if guard then
        for event in pairs(guard.events) do pcall(guard.host.RegisterEvent,guard.host,event) end
    end
end
function P:SyncInspectGuard()
    if not self.isInspect then return end
    local host=self:Host()
    if self.inspectGuard and (self.inspectGuard.host~=host or not K.db.equipmentPanel.enabled or not host:IsShown()) then
        self:ReleaseInspectGuard()
    end
    if self.inspectGuard or not K.db.equipmentPanel.enabled or not host or not host:IsShown() then return end
    if type(host.IsEventRegistered)~="function" or type(host.UnregisterEvent)~="function" then return end
    -- Keep Blizzard's original OnEvent (including INSPECT_READY) untouched.
    -- Its identity events close by token alone; own only those registrations while shown.
    local guard={host=host,events={}}
    for _,event in ipairs(inspectIdentityEvents) do
        if call(host.IsEventRegistered,host,event)==true and pcall(host.UnregisterEvent,host,event) then guard.events[event]=true end
    end
    if not next(guard.events) then return end
    self.inspectGuard=guard
    if InCombatLockdown() then self.inspectIdentityPending=true;return end
    local known,guid=self:ReadInspectIdentity()
    guard.guid=guid;self.inspectIdentityPending=not known or nil
end
function P:CheckInspectIdentity()
    local guard=self.inspectGuard
    if not guard then return end
    if InCombatLockdown() then
        self.inspectIdentityPending=true;K:CancelAfter(self.timerKey);self.queued=false;return
    end
    local known,guid,unit=self:ReadInspectIdentity()
    if not known then
        self.inspectIdentityPending=true;K:CancelAfter(self.timerKey);self.queued=false;return
    end
    self.inspectIdentityPending=nil
    if not guid or guard.guid and guid~=guard.guid then
        self.pendingInspectGUID=nil
        if type(HideUIPanel)=="function" then HideUIPanel(guard.host) else guard.host:Hide() end
        return
    end
    guard.guid=guid
    if self.unit~=unit then self.unit=unit;self:ConfigureEvents() end
end
function P:InspectCurrent()
    if not self.isInspect or InCombatLockdown() or self.inspectIdentityPending then return false end
    local host=self:Host();local unit=host and text(host.unit)
    local guid=unit and text(call(UnitGUID,unit))
    if self.guid~=guid then
        self.talentRetries=nil
        K:CancelAfter(self.timerKey);self.queued=false
        self.records,self.pending,self.requested={},{},{}
        self.header,self.readyGUID=nil,nil;self.guid=guid
        if self.window then self:Paint() end
    end
    if self.unit~=unit and unit and self.open then self.events:RegisterUnitEvent("UNIT_INVENTORY_CHANGED",unit) end
    self.unit=unit
    return guid~=nil and self.readyGUID==guid
end
function P:InspectReady(value)
    if not K.db.equipmentPanel.enabled or not text(value) then return end
    if InCombatLockdown() then
        self.pendingInspectGUID=value;self.events:RegisterEvent("PLAYER_REGEN_ENABLED");return
    end
    local host=self:Host();local unit=host and text(host.unit)
    local guid=unit and text(call(UnitGUID,unit))
    if not guid or guid~=value then return end
    self.inspectIdentityPending=nil
    if self.inspectGuard then self.inspectGuard.guid=guid end
    self:InspectCurrent();self.readyGUID=guid;self.pendingInspectGUID=nil
    self.talentRetries=0
    if self:Visible() and not self.open then self:Open() else self:Queue() end
end
function P:Refresh()
    self.queued=false
    if not self.open or not self:Active() or InCombatLockdown() then return end
    if self.isInspect and not self:InspectCurrent() then return end
    local changed=false;self.pending={}
    local unit=self.isInspect and self.unit or "player"
    for _,slot in ipairs(D.slots) do
        local record=D:Read(slot[1],slot[2],unit);self.records[slot[1]]=record
        if record and record.pending then
            self.pending[record.id]=true
            if not self.requested[record.id] and C_Item and C_Item.RequestLoadItemDataByID then
                self.requested[record.id]=true;call(C_Item.RequestLoadItemDataByID,record.id)
            end
        elseif record and record.id then self.pending[record.id]=nil end
        if record and record.enchant and record.enchant.recordChanged then changed=true end
    end
    self.header=D:Header(unit)
    if self.isInspect and self.header and self.header.spec==L["天赋待读取"] and (self.talentRetries or 0)<3 then
        local guid=self.readyGUID
        self.talentRetries=(self.talentRetries or 0)+1
        K:After(self.timerKey.."-talent",.3*self.talentRetries,function()
            if self.open and self.readyGUID==guid then self:Queue() end
        end)
    end
    if self:Visible() then self:Background();self:Layout();self:Paint();self:QuietForeign() end
    self:SyncComparison()
    if changed then K:Signal("EQUIPMENT_UNKNOWN") end
end
function P:Queue()
    if not self.open or not self:Active() or InCombatLockdown() or self.queued or self.inspectIdentityPending then return end
    self.queued=true;K:After(self.timerKey,.1,function() self:Refresh() end)
end
function P:Close()
    K:CancelAfter(self.timerKey.."-talent")
    self:SyncInspectGuard()
    self.open=false;K:CancelAfter(self.timerKey);self.queued=false
    self.pending,self.requested={},{}
    if self.window then self.window:Hide() end
    self:RestoreForeign()
    local host=self:Host()
    if self.isInspect and (not host or not host:IsShown()) then
        self.records={};self.header,self.unit,self.guid,self.readyGUID,self.pendingInspectGUID=nil,nil,nil,nil,nil
    end
    self:ConfigureEvents()
    self:SyncComparison()
    if self.isInspect then M:ApplyPanel() end
end
function P:Open()
    self:SyncInspectGuard()
    if not self:Active() then self:Close();return end
    if self.isInspect then self:InspectCurrent() end
    self.open=true
    if self:Visible() then
        self:Create();self:Layout();self:Paint();self.window:Show();self:QuietForeign()
    else
        if self.window then self.window:Hide() end
        self:RestoreForeign()
    end
    self:SyncComparison()
    self:ConfigureEvents()
    self:Queue()
    if self.isInspect then M:ApplyPanel() end
end
function P:ConfigureEvents()
    if not self.events then return end
    local events=self.events;events:UnregisterAllEvents()
    if not K.db.equipmentPanel.enabled then return end
    events:RegisterEvent("ADDON_LOADED")
    if self.isInspect then
        events:RegisterEvent("INSPECT_READY")
        if self.inspectGuard then
            for event in pairs(self.inspectGuard.events) do events:RegisterEvent(event) end
            events:RegisterEvent("PLAYER_REGEN_ENABLED")
        end
    end
    if not self.open then
        if self.pendingInspectGUID then events:RegisterEvent("PLAYER_REGEN_ENABLED") end
        return
    end
    for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT"}) do
        pcall(events.RegisterEvent,events,event)
    end
    local relevant=self.isInspect and {"PLAYER_TARGET_CHANGED","GROUP_ROSTER_UPDATE"} or
        {"PLAYER_EQUIPMENT_CHANGED","PLAYER_AVG_ITEM_LEVEL_UPDATE","PLAYER_LEVEL_UP","PLAYER_TALENT_UPDATE",
        "ACTIVE_TALENT_GROUP_CHANGED","PLAYER_SPECIALIZATION_CHANGED","TRAIT_CONFIG_UPDATED",
        "ACTIVE_COMBAT_CONFIG_CHANGED","TRAIT_CONFIG_LIST_UPDATED"}
    for _,event in ipairs(relevant) do pcall(events.RegisterEvent,events,event) end
    local unit=self.isInspect and self.unit or "player"
    if unit then events:RegisterUnitEvent("UNIT_INVENTORY_CHANGED",unit) end
end
function P:Bind()
    for _,panel in pairs({self:Host(),self:Page()}) do
        if not self.bound[panel] then
            self.bound[panel]=true
            panel:HookScript("OnShow",function() if K.db.equipmentPanel.enabled then self:Open() end end)
            panel:HookScript("OnHide",function() self:ApplyPanel() end)
        end
    end
end
function P:HandleEvent(event,arg,success)
    if self.inspectGuard and self.inspectGuard.events[event] then self:CheckInspectIdentity();return end
    if event=="ADDON_LOADED" then
        if arg=="Blizzard_UIPanels_Game" or arg=="Blizzard_InspectUI" or arg=="NDui" or arg=="!Pig" or arg=="TinyInspect-Remake" then
            self:Bind();self:SyncInspectGuard();if self:Active() then self:Open() else self:ConfigureEvents() end
        end
    elseif event=="INSPECT_READY" then self:InspectReady(arg)
    elseif event=="PLAYER_REGEN_DISABLED" then K:CancelAfter(self.timerKey);self.queued=false
    elseif event=="PLAYER_REGEN_ENABLED" then
        if self.pendingInspectGUID then local guid=self.pendingInspectGUID;self.pendingInspectGUID=nil;self:InspectReady(guid) end
        if self.inspectGuard then self:CheckInspectIdentity() end
        if self.open then self:Queue() else self:ConfigureEvents() end
    elseif event=="GET_ITEM_INFO_RECEIVED" or event=="ITEM_DATA_LOAD_RESULT" then
        if number(arg) and self.pending[arg] and K.Plain(success) and success==true then self:Queue() end
    elseif event=="UNIT_INVENTORY_CHANGED" or event=="PLAYER_SPECIALIZATION_CHANGED" then
        if K.Plain(arg) and arg==(self.unit or "player") then self:Queue() end
    elseif self.isInspect then
        if InCombatLockdown() then
            K:CancelAfter(self.timerKey);self.queued=false
            self.records={};self.header,self.guid,self.readyGUID=nil,nil,nil
            if self.window then self:Paint() end
        else self:InspectCurrent();self:Queue() end
    else self:Queue() end
end
function P:ApplyPanel()
    if not self.events then
        self.events=CreateFrame("Frame")
        self.events:SetScript("OnEvent",function(_,event,arg,success)
            self:HandleEvent(event,arg,success)
        end)
    end
    self:Bind();self:SyncInspectGuard()
    if self:Active() then self:Open() else self:Close() end
end
function P:Apply()
    self:MigrateDefaults();self:ApplyPanel()
    if self.inspect then self.inspect:ApplyPanel() end
end
-- The Toolbox instance already owns the event subscriptions.
if A.shared then return end
K:RegisterModule("EquipmentPanel",nil,function() M:Apply() end)
