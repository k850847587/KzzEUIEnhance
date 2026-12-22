local addon, A = ...
local K, E, L = A.engine, EllesmereUI, A.L
local D = K and K.CharacterStats
if not D then return end

local S = {}
A.SecondaryStats = S
local defaults = {enabled = false, auto = true, characters = {}}
-- The same roles that CharacterStats:Detect supports for each Forever class.
local classModes = {
    WARRIOR = {"melee"}, ROGUE = {"melee"}, DEATHKNIGHT = {"melee"},
    HUNTER = {"ranged", "melee"}, PALADIN = {"melee", "heal"},
    SHAMAN = {"spell", "melee", "heal"}, PRIEST = {"heal", "spell"},
    DRUID = {"spell", "melee", "heal"}, MAGE = {"spell"}, WARLOCK = {"spell"},
}
local titles = {
    ilvl = "物品等级", ap = "攻击强度", spell = "法术强度", heal = "治疗加成",
    crit = "暴击", haste = "急速", hit = "命中", expertise = "精准",
    arp = "护甲穿透", spirit = "精神", regen = "战斗中每 5 秒回蓝",
}
local short = {
    ilvl = "装等", ap = "攻强", spell = "法强", heal = "治疗", crit = "暴击", haste = "急速",
    hit = "命中", expertise = "精准", arp = "破甲", spirit = "精神", regen = "回蓝",
}

function S:Settings()
    KzzEUIEnhanceDB = KzzEUIEnhanceDB or {}
    local db = KzzEUIEnhanceDB
    if type(db.secondaryStats) ~= "table" then db.secondaryStats = {} end
    return K.Merge(db.secondaryStats, defaults)
end

local function characterKey()
    local guid = UnitGUID and UnitGUID("player")
    if K.Plain(guid) and type(guid) == "string" and guid ~= "" then return guid end
end

local function talentSlot()
    local api = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup
    local slot = api and K.Number(api())
    return slot and slot > 0 and slot or 0
end

function S:Selection()
    local settings = self:Settings()
    local profile = D:GetProfile()
    local modes = classModes[profile.class]
    local id = characterKey()
    if not modes then return nil, nil, nil, nil, id end
    local character = id and settings.characters[id]
    local mode = profile.autoMode
    if not settings.auto and type(character) == "table" then
        for _, allowed in ipairs(modes) do
            if character.mode == allowed then mode = allowed; break end
        end
    end
    profile = D:GetProfile(mode)
    local bucket = settings.auto and ("talent:" .. talentSlot() .. ":" .. (profile.tree or "unknown") .. ":" .. mode)
        or ("manual:" .. mode)
    local fields = type(character) == "table" and type(character.fields) == "table" and character.fields[bucket]
    return profile, modes, bucket, type(fields) == "table" and fields or nil, id
end

function S:Label(key)
    return L[titles[key]]
end

function S:TalentLabel(profile)
    if not profile then return L["天赋未识别"] end
    local specIDs = E.ForeverClassSpecIDs and E.ForeverClassSpecIDs(profile.class)
    local id = specIDs and profile.tree and specIDs[profile.tree]
    if id and GetSpecializationInfoByID then
        local _, name = GetSpecializationInfoByID(id)
        if K.Plain(name) and type(name) == "string" and name ~= "" then return name end
    end
    return profile.tree and L["天赋 %d"]:format(profile.tree) or L["天赋未识别"]
end

function S:SetChoice(id, bucket, key, value)
    if not id then return end
    local characters = self:Settings().characters
    if type(characters[id]) ~= "table" then characters[id] = {} end
    local character = characters[id]
    if not bucket then
        character.mode = value
    else
        if type(character.fields) ~= "table" then character.fields = {} end
        if type(character.fields[bucket]) ~= "table" then character.fields[bucket] = {} end
        if value then character.fields[bucket][key] = nil else character.fields[bucket][key] = false end
    end
    self:Refresh()
end

function S:NativeReady()
    local qol = E._ModuleNS and E._ModuleNS.EllesmereUIQoL
    local catalog = qol and qol.FvStats
    if catalog and type(catalog.order) == "table" and type(catalog.byKey) == "table" and E.QoLExtrasGet and E.QoLExtrasSet
        and E._applySecondaryStats and E._secondaryStatsOrder then return catalog end
end

function S:GetGrowth()
    local pos = E.QoLExtrasGet and E.QoLExtrasGet("secondaryStatsPos")
    local point = type(pos) == "table" and pos.point
    return type(point) == "string" and point:find("^BOTTOM") and "up" or "down"
end

function S:CanSetGrowth()
    return self:Settings().enabled and self:NativeReady() and E.QoLExtrasGet("showSecondaryStats")
        and E._getSecondaryStatsFrame and not E._unlockActive
end

function S:SetGrowth(direction)
    if (direction ~= "up" and direction ~= "down") or not self:CanSetGrowth() or self:GetGrowth() == direction then return end
    local frame = E._getSecondaryStatsFrame()
    if not frame then return end
    local saved = E.QoLExtrasGet("secondaryStatsPos")
    local pos = type(saved) == "table" and K.Copy(saved) or {}
    if not pos.point then
        local point, _, relPoint, x, y = frame:GetPoint()
        if not point then return end
        pos.point, pos.relPoint, pos.x, pos.y = point, relPoint, x, y
    end
    local height = K.Number(frame:GetHeight())
    if not height then return end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local oldPoint = pos.point
    local horizontal = oldPoint:find("LEFT", 1, true) and "LEFT" or oldPoint:find("RIGHT", 1, true) and "RIGHT" or ""
    local oldEdge = oldPoint:find("^TOP") and 1 or oldPoint:find("^BOTTOM") and 0 or 0.5
    local newEdge = direction == "up" and 0 or 1
    -- Keep the block in place while changing which edge height grows from.
    pos.relPoint = pos.relPoint or oldPoint
    pos.point = (direction == "up" and "BOTTOM" or "TOP") .. horizontal
    pos.y = K.Number(pos.y, 0) + (newEdge - oldEdge) * height * scale
    E.QoLExtrasSet("secondaryStatsPos", pos)
    if E._secondaryStatsPin then E._secondaryStatsPin() else E._applySecondaryStats() end
end

local function replace(target, source)
    for key in pairs(target) do target[key] = nil end
    for key, value in pairs(source) do target[key] = value end
end

local function manualOrder(order, definitions)
    local result, seen = {}, {}
    local saved = E.QoLExtrasGet("secondaryStatsOrder")
    for _, key in ipairs(type(saved) == "table" and saved or {}) do
        if definitions[key] and not seen[key] then
            result[#result + 1] = key
            seen[key] = true
        end
    end
    for _, key in ipairs(order) do
        if not seen[key] then result[#result + 1] = key end
    end
    return result
end

-- Forever's renderer captures these two tables at module load. Its options
-- use the exported catalog and order function on demand. Keep the latter on
-- the user's native selection and substitute rows only in the live renderer.
local function project(catalog, order, definitions)
    local view = S.view
    if not view then
        view = {catalog = catalog, order = catalog.order, definitions = catalog.byKey,
            nativeOrder = E._secondaryStatsOrder, optionsOrder = {}, optionsDefinitions = {}}
        replace(view.optionsOrder, view.order)
        replace(view.optionsDefinitions, view.definitions)
        view.optionsGetOrder = function() return manualOrder(view.optionsOrder, view.optionsDefinitions) end
        catalog.order, catalog.byKey = view.optionsOrder, view.optionsDefinitions
        E._secondaryStatsOrder = view.optionsGetOrder
        S.view = view
    end
    replace(view.order, order)
    replace(view.definitions, definitions)
end

local function restore()
    local view = S.view
    if not view then return end
    replace(view.order, view.optionsOrder)
    replace(view.definitions, view.optionsDefinitions)
    view.catalog.order, view.catalog.byKey = view.order, view.definitions
    if E._secondaryStatsOrder == view.optionsGetOrder then E._secondaryStatsOrder = view.nativeOrder end
    S.view, S.signature = nil, nil
    return true
end

local function selectedRows(profile, fields)
    local order, definitions = {}, {}
    for _, stat in ipairs(D.plans[profile.mode] or {}) do
        if not fields or fields[stat] ~= false then
            local def = D.definitions[stat]
            local key = "kzzEnhance_" .. stat
            local r, g, b = unpack(def.color)
            order[#order + 1] = key
            definitions[key] = {
                label = S:Label(stat), short = L[short[stat]], fmt = def.format,
                hex = ("%02x%02x%02x"):format(math.floor(r * 255 + .5), math.floor(g * 255 + .5), math.floor(b * 255 + .5)),
                get = function() return D:ReadCurrent(stat, S.profile) end,
            }
        end
    end
    return order, definitions
end

function S:Refresh()
    if self.repainting then return end
    local catalog = self:NativeReady()
    local settings = self:Settings()
    local usable = catalog and settings.enabled and E.QoLExtrasGet("showSecondaryStats")
    local changed
    if usable then
        local profile, _, bucket, fields = self:Selection()
        if profile then
            self.profile = profile
            local flags = {profile.class, bucket, profile.school}
            for _, stat in ipairs(D.plans[profile.mode]) do
                if not fields or fields[stat] ~= false then flags[#flags + 1] = stat end
            end
            local signature = table.concat(flags, ":")
            if signature ~= self.signature or not self.view or self.view.catalog ~= catalog then
                if self.view and self.view.catalog ~= catalog then restore() end
                local order, definitions = selectedRows(profile, fields)
                project(catalog, order, definitions)
                self.signature, changed = signature, true
            end
        else
            changed = restore()
        end
    else
        changed = restore()
    end
    if changed and catalog and E.QoLExtrasGet("showSecondaryStats") then
        self.repainting = true
        E._applySecondaryStats()
        self.repainting = nil
    end
end

local function selectionChanged()
    local _, _, bucket = S:Selection()
    if bucket ~= S.optionsBucket then
        S.optionsBucket = bucket
        if E.GetActivePage and E:GetActivePage() == L["次要属性显示增强"] then E:RefreshPage(true) end
    end
    S:Refresh()
end

-- EUI's mover saves a center as a top-left position. Rebase that saved
-- position onto its bottom edge if the user was growing upward.
local unlockGrowth
E:RegisterUnlockModeListener(addon .. "SecondaryStats", function(active, action)
    if active then
        if S:Settings().enabled and E.QoLExtrasGet and E.QoLExtrasGet("showSecondaryStats") then
            unlockGrowth = S:GetGrowth()
        end
    else
        local direction = unlockGrowth
        unlockGrowth = nil
        if action == "save" and direction then S:SetGrowth(direction) end
    end
end)

function S:Apply()
    local settings = self:Settings()
    if settings.enabled and not self.subscribed then
        self.subscribed = true
        D:Subscribe(self, selectionChanged)
    elseif not settings.enabled and self.subscribed then
        self.subscribed = nil
        D:Unsubscribe(self)
    end
    if self:NativeReady() then
        if not self.hooked then
            self.hooked = true
            hooksecurefunc(E, "QoLExtrasSet", function(key)
                if key == "showSecondaryStats" then self:Refresh() end
            end)
            hooksecurefunc(E, "_applySecondaryStats", function() self:Refresh() end)
        end
    end
    self:Refresh()
end

local listener = CreateFrame("Frame")
listener:RegisterEvent("ADDON_LOADED")
listener:RegisterEvent("PLAYER_LOGIN")
listener:RegisterEvent("PLAYER_ENTERING_WORLD")
listener:SetScript("OnEvent", function(_, event, loaded)
    if event ~= "ADDON_LOADED" or IsLoggedIn() and (loaded == addon or loaded == "EllesmereUIQoL") then
        S:Apply()
    end
end)
