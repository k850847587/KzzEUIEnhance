local addon, A = ...
local K, E, L = A.engine, EllesmereUI, A.L
local D = K and K.CharacterStats
if not D then return end

local S = {}
A.SecondaryStats = S
local defaults = {enabled = false, auto = true, characters = {}, originals = {}}
-- The same roles that CharacterStats:Detect supports for each Forever class.
local classModes = {
    WARRIOR = {"melee"}, ROGUE = {"melee"}, DEATHKNIGHT = {"melee"},
    HUNTER = {"ranged", "melee"}, PALADIN = {"melee", "heal"},
    SHAMAN = {"spell", "melee", "heal"}, PRIEST = {"heal", "spell"},
    DRUID = {"spell", "melee", "heal"}, MAGE = {"spell"}, WARLOCK = {"spell"},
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
    local spec = A.TalentIdentity:ForProfile(profile)
    local bucket, previous
    if not settings.auto then
        bucket = "manual:" .. mode
    elseif spec then
        bucket = "spec:" .. spec
        previous = "talent:" .. talentSlot() .. ":" .. (profile.tree or "unknown") .. ":" .. mode
    end
    local choices = type(character) == "table" and character.fields
    local fields = type(choices) == "table" and (choices[bucket] or choices[previous])
    return profile, modes, bucket, type(fields) == "table" and fields or nil, id, previous
end

function S:TalentLabel(profile)
    local _, name = A.TalentIdentity:ForProfile(profile)
    return name or L["天赋未识别"]
end

function S:NativeReady()
    local qol = E._ModuleNS and E._ModuleNS.EllesmereUIQoL
    local catalog = qol and qol.FvStats
    if catalog and type(catalog.order) == "table" and type(catalog.byKey) == "table" and E.QoLExtrasGet and E.QoLExtrasSet
        and E._applySecondaryStats then return catalog end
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

-- Map old build choices once. Only keys advertised by this EUI client are eligible.
local presets = {
    melee  = {ap="ap", mcrit="crit", mhaste="haste", mhit="hit"},
    ranged = {rap="ap", rcrit="crit", rhaste="haste", rhit="hit"},
    spell  = {sp="spell", scrit="crit", shaste="haste", shit="hit"},
    heal   = {healing="heal", scrit="crit", shaste="haste", shit="hit", mp5="regen"},
}

local function currentHidden()
    local hidden = E.QoLExtrasGet("secondaryStatsHidden")
    return type(hidden) == "table" and hidden or {}
end

-- EUI owns the rows, their order, all values and the display frame. A false
-- entry explicitly enables a stat that the profile defaults normally hide.
local function applyHidden(hidden, catalog)
    local old = currentHidden()
    local updated
    for _, key in ipairs(catalog.order) do
        if hidden[key] ~= nil and (not not old[key]) ~= hidden[key] then
            updated = updated or K.Copy(old)
            updated[key] = hidden[key]
        end
    end
    if not updated then return end
    E.QoLExtrasSet("secondaryStatsHidden", updated)
    E._applySecondaryStats()
end

-- EUI places the text at TOPLEFT but anchors an upward-growing frame by
-- its bottom. The first measurement can still describe the previous rows.
local layoutPending
local function settleStats()
    if not S.hidden or not S:CanSetGrowth() then layoutPending = nil; return end
    if not K:CanConfigure() then layoutPending = true; return end
    layoutPending = nil
    E._applySecondaryStats()
    if E._secondaryStatsPin then E._secondaryStatsPin() end
end

local function queueLayout()
    -- Coalesce rapid spec changes and catch EUI's trailing stat update (0.5s).
    K:After("stats-layout", 0, settleStats)
    K:After("stats-settle", .65, settleStats)
end

local function snapshot(hidden, catalog)
    local result = {}
    for _, key in ipairs(catalog.order) do result[key] = not not hidden[key] end
    return result
end

function S:SetDisplay(shown)
    if not self:NativeReady() then return end
    E.QoLExtrasSet("showSecondaryStats", shown)
    -- EUI also moves the FPS readout when it is attached to this block.
    if E._applyFPSDisplay then E._applyFPSDisplay() else E._applySecondaryStats() end
end

function S:SetMode(id, value)
    if not id then return end
    local characters = self:Settings().characters
    characters[id] = characters[id] or {}
    characters[id].mode = value
    self:Refresh()
end

local function activeProfile()
    return E.GetActiveProfileName and E.GetActiveProfileName() or "Default"
end

function S:Refresh()
    local catalog = self:NativeReady()
    if not catalog then return end
    local settings = self:Settings()
    local profileName = activeProfile()
    local original = settings.originals[profileName]
    if not settings.enabled then
        self.active, self.hidden, self.profileName = nil, nil, profileName
        if original then
            settings.originals[profileName] = nil
            applyHidden(original, catalog)
        end
        return
    end
    local profile, _, bucket, legacy, id, previous = self:Selection()
    if not id or not profile or not bucket then
        self.active, self.hidden, self.bucket = nil, nil, nil
        return
    end
    if self.active == id and self.bucket == bucket and self.profileName == profileName then return end
    local character = settings.characters[id]
    if type(character) ~= "table" then character = {}; settings.characters[id] = character end
    character.nativeHidden = character.nativeHidden or {}
    local hidden = character.nativeHidden[bucket]
    -- Seed each new spec independently from the old slot. Never alias cat and bear.
    local prior = previous and character.nativeHidden[previous]
    if not hidden and type(prior) == "table" then
        hidden = K.Copy(prior)
        character.nativeHidden[bucket] = hidden
    end
    if not hidden then
        hidden = {}
        local preset = presets[profile.mode]
        for _, key in ipairs(catalog.order) do
            local oldKey = preset and preset[key]
            hidden[key] = not oldKey or (legacy and legacy[oldKey] == false) or false
        end
        character.nativeHidden[bucket] = hidden
    end
    if not original then settings.originals[profileName] = snapshot(currentHidden(), catalog) end
    self.active, self.bucket, self.profileName, self.hidden = id, bucket, profileName, hidden
    applyHidden(hidden, catalog)
    queueLayout()
end

-- Both the native picker and native reset actions write through this setter.
-- Remember their choices for the active build without a second redraw.
local function nativeChanged(key)
    if key ~= "secondaryStatsHidden" or not S.hidden or S.profileName ~= activeProfile() then return end
    local catalog = S:NativeReady()
    if not catalog then return end
    local hidden = currentHidden()
    for _, stat in ipairs(catalog.order) do S.hidden[stat] = not not hidden[stat] end
    queueLayout()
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
            hooksecurefunc(E, "QoLExtrasSet", nativeChanged)
            -- Profile changes can happen without a talent change.
            hooksecurefunc(E, "_applySecondaryStats", function()
                if S.profileName ~= activeProfile() then S:Refresh() end
            end)
        end
    end
    self:Refresh()
end

local listener = CreateFrame("Frame")
listener:RegisterEvent("ADDON_LOADED")
listener:RegisterEvent("PLAYER_LOGIN")
listener:RegisterEvent("PLAYER_REGEN_ENABLED")
listener:RegisterEvent("PLAYER_ENTERING_WORLD")
listener:SetScript("OnEvent", function(_, event, loaded)
    if event == "PLAYER_REGEN_ENABLED" then
        if layoutPending then queueLayout() end
        return
    end
    if event ~= "ADDON_LOADED" or IsLoggedIn() and (loaded == addon or loaded == "EllesmereUIQoL") then
        S:Apply()
    end
end)
