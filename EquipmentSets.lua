local _, A = ...
local K, L, E = A.engine, A.L, EllesmereUI
if not K then return end

local B = {buttons = {}}
A.EquipmentSets = B
local defaults = {enabled=true, fontSize=12, anchor="left", activeColor={r=1,g=.82,b=0}, textColor={r=1,g=1,b=1}, backgroundTransparency=20,
    point="CENTER", relative="CENTER", x=0, y=-210}

function B:Settings()
    if type(K.db.equipmentSets) ~= "table" then K.db.equipmentSets = {} end
    local db = K.db.equipmentSets
    K.Merge(db, defaults)
    if db.backgroundSize == nil then
        db.backgroundSize = math.floor(K.Clamp(db.fontSize, 9, 24) + .5) + 5
    end
    if type(db.areas) ~= "table" then db.areas = {} end
    return db
end

function B:Position()
    if not self.frame then return end
    local db = self:Settings()
    -- Convert the mover's saved point to a fixed edge without shifting the bar.
    local edge = db.anchor == "right" and "RIGHT" or "LEFT"
    local point = db.point or defaults.point
    local width = self.frame:GetWidth()
    if width > 0 and not point:find(edge, 1, true) then
        local shift = (edge == "RIGHT" and 1 or -1) * width
        if not point:find("LEFT") and not point:find("RIGHT") then shift = shift / 2 end
        db.x = K.Number(db.x, defaults.x) + shift
        db.point = (point:match("^TOP") or point:match("^BOTTOM") or "") .. edge
    end
    self.frame:ClearAllPoints()
    self.frame:SetPoint(db.point, UIParent, db.relative, K.Number(db.x, defaults.x), K.Number(db.y, defaults.y))
end

function B:ResetPosition()
    local db = self:Settings()
    for _, key in ipairs({"point", "relative", "x", "y"}) do db[key] = defaults[key] end
    self:Position()
end

-- Only empty, general-purpose bag slots can accept every equipped item.
local function strip()
    local bags = C_Container
    if not (bags and bags.GetContainerFreeSlots and bags.GetContainerNumFreeSlots
        and bags.GetContainerItemID and bags.PickupContainerItem and PickupInventoryItem and GetCursorInfo and ClearCursor) then
        K:Print(L["当前客户端无法卸下装备。"]); return
    end
    if GetCursorInfo() then K:Print(L["请先清空鼠标上的物品。"]); return end
    local slots, free = {}, {}
    for slot = 1, 19 do
        if GetInventoryItemID("player", slot) then
            if IsInventoryItemLocked and IsInventoryItemLocked(slot) then
                K:Print(L["装备正在移动，请稍后再试。"]); return
            end
            slots[#slots+1] = slot
        end
    end
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local count, family = bags.GetContainerNumFreeSlots(bag)
        if count and count > 0 and family == 0 then
            for _, index in ipairs(bags.GetContainerFreeSlots(bag) or {}) do
                free[#free+1] = {bag, index}
            end
        end
    end
    if #free < #slots then
        K:Print(L["背包空位不足，还需要 %d 个普通空位。"]:format(#slots-#free)); return
    end
    for i, slot in ipairs(slots) do
        local bag, index = unpack(free[i])
        if InCombatLockdown() or GetCursorInfo() or bags.GetContainerItemID(bag, index) then
            K:Print(L["卸装中断，请检查装备和背包。"]); return
        end
        local ok = pcall(PickupInventoryItem, slot)
        if not ok or GetCursorInfo() ~= "item" then
            K:Print(L["卸装中断，请检查装备和背包。"]); return
        end
        ok = pcall(bags.PickupContainerItem, bag, index)
        if not ok or GetCursorInfo() then
            ClearCursor()
            K:Print(L["卸装中断，请检查装备和背包。"]); return
        end
    end
end

local function clicked(button)
    if B.unlockEditing then return end
    if InCombatLockdown() then K:Print(L["脱战后才能切换或卸下装备。"]); return end
    if button.strip then strip(); return end
    if not button.id then return end
    if GetCursorInfo and GetCursorInfo() then K:Print(L["请先清空鼠标上的物品。"]); return end
    local api = C_EquipmentSet
    local equip = EquipmentManager_EquipSet or (api and api.UseEquipmentSet)
    if not equip or not api or api.GetEquipmentSetInfo(button.id) ~= button.name then
        B:Apply(); K:Print(L["套装已变更，请重新选择。"]); return
    end
    local ok, result = pcall(equip, button.id)
    if not ok or result == false then K:Print(L["换装失败，请检查套装物品和背包空间。"]) end
end

local function paint(button)
    local r, g, b = E.GetAccentColor()
    button.fill:SetColorTexture(r, g, b, button.opacity or 0)
    local color = button.worn and button.activeColor or button.normalColor
    if color then button.label:SetTextColor(color.r, color.g, color.b, 1) end
    if button.worn then
        button.edge:SetColor(color.r, color.g, color.b, 1)
    else
        button.edge:SetColor(r, g, b, button.hovered and 1 or .58)
    end
end

function B:Button(index)
    if self.buttons[index] then return self.buttons[index] end
    local button = CreateFrame("Button", nil, self.frame)
    self.buttons[index] = button
    button.fill = E.SolidTex(button, "BACKGROUND", 1, 1, 1, 0)
    button.fill:SetAllPoints()
    button.edge = E.MakeRoundedBorder(button, 1, 1, 1, .5, button.fill)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    button.label:SetPoint("CENTER")
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", clicked)
    button:SetScript("OnEnter", function(self)
        self.hovered = true
        paint(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.strip and L["卸下全部装备到背包"] or self.name)
        GameTooltip:Show()
    end)
    local function leave(self)
        self.hovered = nil
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        paint(self)
    end
    button:SetScript("OnLeave", leave)
    button:SetScript("OnHide", leave)
    E.RegAccent({type="callback", fn=function() paint(button) end})
    return button
end

function B:Apply()
    if not K.db then return end
    local db = self:Settings()
    if InCombatLockdown() or not self.unlockEditing and not A.SceneVisible(db) then
        if self.frame then self.frame:Hide() end
        return
    end
    local creating = not self.frame
    if creating then
        self.frame = CreateFrame("Frame", "KzzEUIEnhanceEquipmentSets", UIParent)
        self.frame:SetClampedToScreen(true)
        self.frame:EnableMouse(false)
        self.frame:Hide()
    end
    local api = C_EquipmentSet
    local ids = api and api.GetEquipmentSetIDs and api.GetEquipmentSetInfo and api.GetEquipmentSetIDs() or {}
    local fontSize = math.floor(K.Clamp(db.fontSize or defaults.fontSize, 9, 24) + .5)
    local opacity = 1 - K.Clamp(db.backgroundTransparency, 0, 100) / 100
    local size = math.max(fontSize + 2, math.floor(K.Clamp(db.backgroundSize, 14, 48) + .5))
    local x, count = 0, 0
    local function add(id, name, worn, isStrip)
        count = count + 1
        local button = self:Button(count)
        button.id, button.name, button.worn, button.strip = id, name, worn, isStrip
        button.opacity = opacity
        E.ApplyModuleFont(button.label, nil, fontSize)
        button.normalColor, button.activeColor = db.textColor, db.activeColor
        button.label:SetText(isStrip and L["脱"] or tostring(count))
        local width = math.max(size, math.ceil(button.label:GetStringWidth()) + 2)
        button:SetSize(width, size)
        button:ClearAllPoints()
        button:SetPoint("LEFT", self.frame, "LEFT", x, 0)
        button:EnableMouse(not self.unlockEditing)
        paint(button)
        button:Show()
        x = x + width + 2
    end
    for _, id in ipairs(ids) do
        local name, _, _, worn = api.GetEquipmentSetInfo(id)
        if name and name ~= "" then add(id, name, worn) end
    end
    if self.unlockEditing and count == 0 then
        for i=1,3 do add(nil, L["预览"]) end
    end
    add(nil, nil, false, true)
    for i = count+1, #self.buttons do self.buttons[i]:Hide() end
    self.frame:SetSize(x-2, size)
    if creating or not self.unlockEditing then self:Position() end
    self.frame:Show()
end

if E.InvalidateFontCache then
    hooksecurefunc(E, "InvalidateFontCache", function()
        if B.frame and B.frame:IsShown() then
            K:After("kzz-equipment-sets", 0, function() B:Apply() end)
        end
    end)
end
K:On("PLAYER_REGEN_DISABLED", B, function()
    if B.frame then B.frame:Hide() end
end)
K:On("PLAYER_REGEN_ENABLED", B, function() B:Apply() end)
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "PLAYER_DIFFICULTY_CHANGED",
    "EQUIPMENT_SETS_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SWAP_FINISHED"}) do
    K:On(event, B, function()
        K:After("kzz-equipment-sets", .1, function() B:Apply() end)
    end)
end
