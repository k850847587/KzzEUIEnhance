local _, A = ...
local K, E = A.engine, EllesmereUI
if not K then return end

local key = "nameplateMaxDistance"
local job = "KzzEUINameplateDistance"
local pending, owner = nil, {}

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
        pending = requested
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
    local saved = KzzEUIEnhanceDB and KzzEUIEnhanceDB.nameplateDistance
    if not K.Number(saved) or pending then return end
    A.SetNameplateDistance(saved)
end

K:On("PLAYER_LOGIN", owner, function() K:After(job, 0.5, restore) end)
K:On("PLAYER_REGEN_ENABLED", owner, function()
    local value = pending
    pending = nil
    if value then A.SetNameplateDistance(value) end
end)

-- Reapply only this explicit choice after the native Nameplates module
-- initializes its CVar, including when that module is loaded after us.
if E.SetCVar then
    hooksecurefunc(E, "SetCVar", function(name, _, source)
        if name == key and source == "EllesmereUINameplates" then K:After(job, 0, restore) end
    end)
end

K:Subscribe("CVAR", owner, function(name)
    if type(name) ~= "string" or name:lower() ~= "nameplatemaxdistance" then return end
    if E.GetActivePage and E:GetActivePage() == A.L["游戏设置"] then
        K:After(job .. "Readout", 0, function() E:RefreshPage() end)
    end
end)
