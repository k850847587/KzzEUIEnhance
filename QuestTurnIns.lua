local addonName, A = ...
local K = A.engine
if not K then return end
local L = A.L
local M = {}
A.QuestTurnIns = M

local plates, ready, finishers = {}, {}, {}
local markers = setmetatable({}, {__mode = "k"})
local binding, libDB, previewGUID, pending, active
local offers, known = {}, {}
local refreshKey = addonName.."QuestTurnIns"
local previewKey = refreshKey.."Preview"

function M:Settings()
    KzzEUIEnhanceDB = KzzEUIEnhanceDB or {}
    local root = KzzEUIEnhanceDB
    if type(root.questTurnIns) ~= "table" then root.questTurnIns = {} end
    local db = root.questTurnIns
    if db.enabled == nil then db.enabled = true end
    if db.hideLow == nil then db.hideLow = false end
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
            binding, libDB = lib.Quest.finishedBy, lib
        end
    end
    return binding
end

function M:Hint()
    if not database() then return L["未检测到兼容的 QuestieDB，请在插件列表中启用或更新 QuestieDB 后重载。"] end
    return L["友方 NPC 姓名板上方显示可接任务叹号和可交任务问号。普通任务为黄色，可重复任务为蓝色。问号优先，低等级过滤只影响叹号。点击右侧三个点调整图标。"]
end

-- QuestieDB specialFlags: repeatable. questFlags: daily, weekly, monthly.
local function isRepeatable(id)
    local q=libDB.Quest
    if q.specialFlags and bit.band(q.specialFlags(id) or 0,1)~=0 then return true end
    if q.questFlags and bit.band(q.questFlags(id) or 0,4096+32768+65536)~=0 then return true end
    if C_QuestLog.IsRepeatableQuest then
        local ok,value=pcall(C_QuestLog.IsRepeatableQuest,id)
        return ok and K.Plain(value) and value==true
    end
    return false
end

local function scanLog()
    local result, retry = {}, false
    local lookup = database()
    if not lookup or not C_QuestLog or not C_QuestLog.GetNumQuestLogEntries then return result end
    for index = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and not info.isHidden then
            local id = info.questID
            if K.Plain(id) and type(id)=="number" and id>0 then known[id]=true end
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
                local sign = isRepeatable(id) and "blueTurnIn" or "?"
                for _, npcID in ipairs(ids or {}) do
                    if not result[npcID] or sign=="blueTurnIn" then result[npcID]=sign end
                end
            end
        end
    end
    return result, retry
end

-- Evaluate only the visible NPCs' quests. The cache expires with the quest log.
local function matchesMask(mask, index)
    return not mask or mask<=0 or index and bit.band(mask, bit.lshift(1,index-1))~=0
end
local function canAccept(q,id,level)
    if known[id] or C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) then return false end
    if C_QuestLog.IsQuestFlaggedCompleted(id) and not (C_QuestLog.IsRepeatableQuest and C_QuestLog.IsRepeatableQuest(id)) then return false end
    if (q.requiredLevel(id) or 0)>level then return false end
    -- When Questie is running, use its live chain, reputation and profession checks.
    local loader = _G.QuestieLoader
    if loader and type(loader.ImportModule)=="function" then
        local ok, api = pcall(loader.ImportModule,loader,"QuestieDB")
        if ok and api and type(api.IsDoable)=="function" then
            local success, eligible = pcall(api.IsDoable,id)
            if success and type(eligible)=="boolean" then return eligible end
        end
    end
    local _,_,race=UnitRace("player")
    local _,_,class=UnitClass("player")
    if not matchesMask(q.requiredRaces(id),race) or not matchesMask(q.requiredClasses(id),class) then return false end
    local done=C_QuestLog.IsQuestFlaggedCompleted
    for _,prev in ipairs(q.preQuestGroup(id) or {}) do
        if prev>0 and not done(prev) then return false end
    end
    local options=q.preQuestSingle(id)
    if options and #options>0 then
        local met=false
        for _,prev in ipairs(options) do
            if prev>0 and done(prev) or prev<0 and known[-prev] then met=true;break end
        end
        if not met then return false end
    end
    for _,other in ipairs(q.exclusiveTo(id) or {}) do
        if known[other] or done(other) then return false end
    end
    return true
end

local function findOffer(npc)
    if not libDB or not libDB.Npc or not C_QuestLog or not C_QuestLog.IsQuestFlaggedCompleted then return end
    local ids=libDB.Npc.questStarts(npc)
    if not ids then return end
    local level=UnitLevel("player")
    local range=C_QuestLog.GetTrivialRange and C_QuestLog.GetTrivialRange() or GetQuestGreenRange and GetQuestGreenRange() or 5
    local offer,low
    for _,id in ipairs(ids) do
        if canAccept(libDB.Quest,id,level) then
            local qLevel=libDB.Quest.questLevel(id) or 0
            if qLevel<=0 or qLevel>=level-range then
                if isRepeatable(id) then return "blueOffer" end
                offer="!"
            elseif not offer and low~="lowBlue" then
                low=isRepeatable(id) and "lowBlue" or "low"
            end
        end
    end
    return offer or low
end
local function offerFor(id)
    if offers[id]==nil then
        local ok, sign=pcall(findOffer,id)
        offers[id]=ok and sign or false
    end
    if (offers[id]=="low" or offers[id]=="lowBlue") and M:Settings().hideLow then return end
    return offers[id]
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
    if not previewGUID and not next(ready) and not libDB then
        if marker then marker:Hide() end
        return
    end
    local guid, id = friendly(unit)
    local sign = id and (ready[id] or offerFor(id))
    if guid and guid == previewGUID and not sign then sign = "?" end
    if not sign then
        if marker then marker:Hide() end
        return
    end
    if not marker then
        marker = CreateFrame("Frame", nil, plate)
        marker:EnableMouse(false)
        marker:SetFrameLevel(plate:GetFrameLevel() + 15)
        local glyph = marker:CreateFontString(nil, "OVERLAY")
        glyph:SetShadowColor(0, 0, 0, 1);glyph:SetShadowOffset(1, -2)
        glyph:SetPoint("CENTER")
        marker.glyph = glyph
        markers[plate] = marker
    end
    local db = M:Settings()
    marker.unit = unit
    marker:SetSize(db.size, db.size)
    marker.glyph:SetFont(STANDARD_TEXT_FONT, db.size, "THICKOUTLINE")
    marker.glyph:SetText((sign=="?" or sign=="blueTurnIn") and "?" or "!")
    if sign=="blueOffer" or sign=="blueTurnIn" or sign=="lowBlue" then
        marker.glyph:SetTextColor(.04, .62, 1)
    elseif sign=="low" then
        marker.glyph:SetTextColor(.72, .72, .72)
    else
        marker.glyph:SetTextColor(1, .83, .08)
    end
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
    offers, known = {}, {}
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
        offers, known = {}, {}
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
    if not self:Settings().enabled then K:Print(L["请先开启任务图标放大。"]);return end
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

for _,event in ipairs({"PLAYER_LEVEL_UP","SKILL_LINES_CHANGED","UPDATE_FACTION","QUEST_ACCEPTED"}) do
    K:On(event,M,queue)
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
    if name=="QuestieDB" or name=="Questie" then finishers={};queue() end
end)
