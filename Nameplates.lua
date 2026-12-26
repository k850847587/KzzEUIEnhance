local _, A = ...
local K, E = A.engine, EllesmereUI
if not K then return end

local key = "nameplateMaxDistance"
local job = "KzzEUINameplateSettings"
local pendingDistance, pendingVisibility, owner = nil, {}, {}
local visibility = {
    all = {"nameplateShowAll"},
    enemy = {"nameplateShowEnemies"},
    friendly = {"nameplateShowFriendlyPlayers", "nameplateShowFriends"},
    friendlyNames = {"UnitNameFriendlyPlayerName"},
    npc = {"nameplateShowFriendlyNpcs", "nameplateShowFriendlyNPCs"},
    offscreen = {"nameplateShowOffscreen"},
}
local watched = {[key:lower()] = true}
for _, aliases in pairs(visibility) do
    for _, name in ipairs(aliases) do watched[name:lower()] = true end
end

local function namespace()
    local ns = E._ModuleNS and E._ModuleNS.EllesmereUINameplates
    return ns, ns and ns.db and ns.db.profile
end

local function refreshPage()
    if E.GetActivePage and E:GetActivePage() == A.L["姓名板"] then
        K:After(job .. "Readout", 0, function() E:RefreshPage() end)
    end
end

local function liveVisibility(option)
    for _, name in ipairs(visibility[option] or {}) do
        local value = K.Number(K.CVars:Get(name))
        if value == 0 or value == 1 then return name, value == 1 end
    end
end

function A.DisplayScene()
    local _, kind, _, _, capacity = GetInstanceInfo()
    if not K.Plain(kind) then return end
    if kind == "none" then return "outdoor" end
    if kind == "raid" or kind == "party" and K.Number(capacity, 0) >= 10 then return "raid" end
    if kind == "party" or kind == "scenario" then return "party" end
    if kind == "pvp" then return "pvp" end
end

function A.SceneVisible(settings)
    local scene = A.DisplayScene()
    return settings.enabled and (not scene or settings.areas[scene] ~= false)
end

local function rules(option)
    local db = KzzEUIEnhanceDB
    return db and db.friendlyVisibility and db.friendlyVisibility[option]
end

function A.NameplateVisibility(option)
    local rule = rules(option)
    if rule then return rule.enabled end
    local _, enabled = liveVisibility(option)
    return enabled
end

local instances = {party = true, raid = true, scenario = true, arena = true, pvp = true}
function A.NameplateVisibilityBlock(option)
    if not liveVisibility(option) then return A.L["客户端未提供该 CVar"] end
    local _, profile = namespace()
    if not profile then return end
    if option == "enemy" and profile.hideEnemyPlatesOOC then
        return A.L["由 EUI 的脱战隐藏敌方姓名板设置控制。"]
    end
    if option == "npc" or option == "friendly" and profile.showFriendlyPlayers ~= false then
        local _, instanceType, difficulty = GetInstanceInfo()
        local follower = difficulty == 208 or C_LFGInfo and C_LFGInfo.IsInLFGFollowerDungeon
            and C_LFGInfo.IsInLFGFollowerDungeon()
        if follower or option == "npc" and instances[instanceType] then
            return A.L["当前副本内由 EUI 管理此类友方姓名板。"]
        end
    end
end

local function applyFriendly()
    for _, option in ipairs({"friendly", "friendlyNames"}) do
        local rule = rules(option)
        if rule and not InCombatLockdown() and not A.NameplateVisibilityBlock(option) then
            local name, current = liveVisibility(option)
            local wanted = A.SceneVisible(rule)
            if name and current ~= wanted then K.CVars:Write(name, wanted and "1" or "0", true) end
        end
    end
end

local function savedVisibility(option)
    local db = KzzEUIEnhanceDB
    db.friendlyVisibility = db.friendlyVisibility or {}
    if not db.friendlyVisibility[option] then
        db.friendlyVisibility[option] = {enabled = A.NameplateVisibility(option) == true, areas = {}}
    end
    return db.friendlyVisibility[option]
end

function A.FriendlyArea(option, key)
    local rule = rules(option)
    return not rule or rule.areas[key] ~= false
end

function A.SetFriendlyArea(option, key, value)
    savedVisibility(option).areas[key] = value
    applyFriendly()
end

function A.SetNameplateVisibility(option, enabled)
    if A.NameplateVisibilityBlock(option) then refreshPage(); return end
    if option == "friendly" or option == "friendlyNames" then
        savedVisibility(option).enabled = enabled
        applyFriendly()
        refreshPage()
        return
    end
    if InCombatLockdown() then
        pendingVisibility[option] = enabled
        refreshPage()
        return
    end

    local name = liveVisibility(option)
    if not name then return end
    local ns, profile = namespace()
    if option == "npc" and profile and ns.UpdateFriendlyNameplateSystem then
        -- EUI's NPC toggle owns this profile field and reasserts it on zone-in.
        local previous = profile.showFriendlyNPCs
        profile.showFriendlyNPCs = enabled
        ns.UpdateFriendlyNameplateSystem()
        if A.NameplateVisibility(option) ~= enabled then profile.showFriendlyNPCs = previous end
    else
        K.CVars:Write(name, enabled and "1" or "0", true)
        if option == "all" and A.NameplateVisibility(option) == enabled then
            KzzEUIEnhanceDB = KzzEUIEnhanceDB or {}
            KzzEUIEnhanceDB.nameplateShowAll = enabled
        end
    end
    refreshPage()
end

function A.NameplateDistance()
    return K.Number(K.CVars:Get(key))
end

function A.NameplateDistanceLimit()
    -- Forever's client default is also its cap. EUI 10.2's nameplate
    -- initialization uses 45, and going beyond the cap can shorten the range.
    return math.max(1, math.floor(K.Number(K.CVars:Default(key), 45)))
end

local function write(value)
    local before = A.NameplateDistance()
    if not before then return end
    local requested = math.floor(K.Clamp(value, 1, A.NameplateDistanceLimit()) + 0.5)
    if InCombatLockdown() then
        pendingDistance = requested
        return
    end
    local accepted, reported = K.CVars:Write(key, requested, true)
    local actual = A.NameplateDistance()
    if actual and (accepted or K.Number(reported) == actual) then return actual end
end

function A.SetNameplateDistance(value)
    local actual = write(value)
    if actual then
        KzzEUIEnhanceDB = KzzEUIEnhanceDB or {}
        KzzEUIEnhanceDB.nameplateDistance = actual
    end
end

local function restore()
    local db = KzzEUIEnhanceDB
    if not db then return end
    if K.Number(db.nameplateDistance) and not pendingDistance then A.SetNameplateDistance(db.nameplateDistance) end
    if type(db.nameplateShowAll) == "boolean" and pendingVisibility.all == nil then
        A.SetNameplateVisibility("all", db.nameplateShowAll)
    end
    applyFriendly()
end

K:On("PLAYER_LOGIN", owner, function() K:After(job, 0.5, restore) end)
K:On("PLAYER_REGEN_ENABLED", owner, function()
    local value = pendingDistance
    pendingDistance = nil
    if value then A.SetNameplateDistance(value) end
    local choices = pendingVisibility
    pendingVisibility = {}
    for option, enabled in pairs(choices) do A.SetNameplateVisibility(option, enabled) end
    applyFriendly()
    refreshPage()
end)
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "PLAYER_DIFFICULTY_CHANGED"}) do
    K:On(event, owner, function()
        K:After(job .. "Area", .15, applyFriendly)
        refreshPage()
    end)
end
K:On("PLAYER_REGEN_DISABLED", owner, refreshPage)
K:On("PLAYER_LOGOUT", owner, function()
    local db = KzzEUIEnhanceDB
    local current = A.NameplateVisibility("all")
    if db and type(db.nameplateShowAll) == "boolean" and pendingVisibility.all == nil and current ~= nil then
        db.nameplateShowAll = current
    end
end)

-- Native EUI may restore names after its own module loads or the zone changes.
if E.SetCVar then
    hooksecurefunc(E, "SetCVar", function(name, _, source)
        if source == "EllesmereUINameplates" and (name == key or name == visibility.all[1]) then
            K:After(job, 0, restore)
        elseif source == "EllesmereUINameplates" and type(name) == "string" and watched[name:lower()] then
            K:After(job .. "Area", 0, applyFriendly)
        end
    end)
end

K:Subscribe("CVAR", owner, function(name)
    if type(name) == "string" and watched[name:lower()] then refreshPage() end
end)
