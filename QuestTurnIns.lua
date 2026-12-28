local addonName, A = ...
local K = A.engine
if not K then return end
local L = A.L
local M = {}
A.QuestTurnIns = M

local plates, ready, finishers = {}, {}, {}
local markers = setmetatable({}, {__mode = "k"})
local binding, previewGUID, pending, active
local refreshKey = addonName.."QuestTurnIns"
local previewKey = refreshKey.."Preview"

function M:Settings()
    KzzEUIEnhanceDB = KzzEUIEnhanceDB or {}
    local root = KzzEUIEnhanceDB
    if type(root.questTurnIns) ~= "table" then root.questTurnIns = {} end
    local db = root.questTurnIns
    if db.enabled == nil then db.enabled = true end
    db.size = K.Clamp(db.size or 40, 16, 96)
    db.x = K.Clamp(db.x or 0, -100, 100)
    db.y = K.Clamp(db.y or 6, -60, 150)
    return db
end

-- QuestieDB provides the NPC IDs, never the character's completion state.
local function database()
    if not binding and type(GetLibQuestieDB) == "function" then
        local ok, lib = pcall(GetLibQuestieDB, 7, addonName)
        if ok and lib and lib.Quest and type(lib.Quest.finishedBy) == "function" then
            binding = lib.Quest.finishedBy
        end
    end
    return binding
end

function M:Hint()
    if not database() then return L["未检测到兼容的 QuestieDB，请在插件列表中启用或更新 QuestieDB 后重载。"] end
    return L["开启友方 NPC 姓名板后，黄问号只标记已完成任务的交付人。选中友方 NPC 可以预览。水平正值向右，垂直正值向上。"]
end

local function scanLog()
    local result, retry = {}, false
    local lookup = database()
    if not lookup or not C_QuestLog or not C_QuestLog.GetNumQuestLogEntries then return result end
    for index = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and not info.isHidden then
            local id = info.questID
            if K.Plain(id) and type(id) == "number" and id > 0 and C_QuestLog.IsComplete(id) then
                local ids = finishers[id]
                if not ids then
                    local ok, ends = pcall(lookup, id)
                    if ok and type(ends) == "table" then
                        -- The second list contains world objects, which have no NPC plate.
                        ids = ends[1] or {}
                        finishers[id] = ids
                    else
                        retry = true
                    end
                end
                for _, npcID in ipairs(ids or {}) do result[npcID] = true end
            end
        end
    end
    return result, retry
end

local function friendly(unit)
    if UnitIsPlayer(unit) or UnitPlayerControlled(unit) or UnitIsDeadOrGhost(unit)
        or not UnitIsFriend("player", unit) then return end
    local guid = UnitGUID(unit)
    if not K.Plain(guid) or type(guid) ~= "string" then return end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return guid, tonumber(id) end
end

-- Keep the marker on the plate, independently of EUI's name-only text.
-- Never edit the Blizzard unit button or the EUI overlay.
local function draw(unit, plate)
    local marker = markers[plate]
    if not previewGUID and not next(ready) then
        if marker then marker:Hide() end
        return
    end
    local guid, id = friendly(unit)
    if not id or (not ready[id] and guid ~= previewGUID) then
        if marker then marker:Hide() end
        return
    end
    if not marker then
        marker = CreateFrame("Frame", nil, plate)
        marker:EnableMouse(false)
        marker:SetFrameLevel(plate:GetFrameLevel() + 15)
        local glyph = marker:CreateFontString(nil, "OVERLAY")
        glyph:SetTextColor(1, .83, .08)
        glyph:SetShadowColor(0, 0, 0, 1);glyph:SetShadowOffset(1, -2)
        glyph:SetPoint("CENTER")
        marker.glyph = glyph
        markers[plate] = marker
    end
    local db = M:Settings()
    marker.unit = unit
    marker:SetSize(db.size, db.size)
    marker.glyph:SetFont(STANDARD_TEXT_FONT, db.size, "THICKOUTLINE")
    marker.glyph:SetText("?")
    marker:ClearAllPoints()
    marker:SetPoint("BOTTOM", plate, "TOP", db.x, db.y)
    marker:Show()
end

local function remove(unit)
    local plate = plates[unit]
    plates[unit] = nil
    if plate and not plate:IsForbidden() and markers[plate] and markers[plate].unit == unit then
        markers[plate].unit = nil
        markers[plate]:Hide()
    end
end
local function update(unit)
    if not active or not K.Plain(unit) or type(unit) ~= "string" or not unit:match("^nameplate%d+$") then return end
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not K.Plain(plate) then remove(unit);return end
    if plate ~= plates[unit] then remove(unit) end
    if not plate or plate:IsForbidden() then return end
    plates[unit] = plate
    local ok = pcall(draw, unit, plate)
    if not ok and markers[plate] then markers[plate]:Hide() end
end
local function redraw()
    for unit in pairs(plates) do update(unit) end
end
local function rescan(retry)
    pending = nil
    if not active then return end
    local ok, result, missing = pcall(scanLog)
    ready = ok and result or {}
    redraw()
    if not retry and (not ok or missing) then
        K:After(refreshKey, 1, function() rescan(true) end)
    end
end
local function queue()
    if pending or not active then return end
    pending = true
    K:After(refreshKey, .08, rescan)
end

function M:Apply()
    local db = self:Settings()
    if active == db.enabled then redraw();return end
    active = db.enabled
    if not active then
        K:CancelAfter(refreshKey);K:CancelAfter(previewKey)
        previewGUID, pending, ready = nil, nil, {}
        for unit in pairs(plates) do remove(unit) end
        return
    end
    if C_NamePlate and C_NamePlate.GetNamePlates then
        for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
            if not plate:IsForbidden() then update(plate.namePlateUnitToken) end
        end
    end
    queue()
end

function M:Preview()
    if not self:Settings().enabled then K:Print(L["请先开启可交任务问号。"]);return end
    local ok, guid = pcall(friendly, "target")
    local targetPlate = ok and guid and C_NamePlate.GetNamePlateForUnit("target")
    if not K.Plain(targetPlate) or not targetPlate or targetPlate:IsForbidden() then
        K:Print(L["请选中附近已显示姓名板的友方 NPC。"]);return
    end
    previewGUID = guid
    update(targetPlate.namePlateUnitToken)
    redraw()
    K:After(previewKey, 10, function() previewGUID=nil;redraw() end)
end

K:On("PLAYER_LOGIN", M, function() M:Apply() end)
K:On("NAME_PLATE_UNIT_ADDED", M, function(_, unit) update(unit) end)
K:On("NAME_PLATE_UNIT_REMOVED", M, function(_, unit)
    if K.Plain(unit) and type(unit) == "string" then remove(unit) end
end)
for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_ENTERING_WORLD",
        "PLAYER_REGEN_ENABLED", "QUEST_DATA_LOAD_RESULT"}) do
    K:On(event, M, queue)
end
for _, event in ipairs({"UNIT_FACTION", "UNIT_NAME_UPDATE", "UNIT_FLAGS"}) do
    K:On(event, M, function(_, unit) if K.Plain(unit) and unit and plates[unit] then update(unit) end end)
end
K:On("ADDON_LOADED", M, function(_, name)
    if name == "QuestieDB" then finishers={};queue() end
end)
