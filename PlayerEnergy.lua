local _, A = ...
local K, E = A.engine, EllesmereUI
if not K then return end

local energy = Enum and Enum.PowerType and Enum.PowerType.Energy or 3
local smooth = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
local catForm = DRUID_CAT_FORM or CAT_FORM or 1
local previewKey = "KzzEUIPlayerEnergyPreview"
local bar, preview, layoutDirty
local options = { enabled = false, width = 0, x = 0, y = -3 }

function A.PlayerEnergySettings()
    KzzEUIEnhanceDB = KzzEUIEnhanceDB or {}
    local db = KzzEUIEnhanceDB
    if type(db.playerEnergy) ~= "table" then db.playerEnergy = {} end
    return K.Merge(db.playerEnergy, options)
end

function A.IsDruid()
    local _, class = UnitClass("player")
    return K.Plain(class) and class == "DRUID"
end

local function update()
    if not bar then return end
    local powerType = UnitPowerType("player")
    local form = GetShapeshiftFormID and GetShapeshiftFormID()
    -- As in native EUI, a Forever Cat powershift may report only Energy.
    local inCat = K.Plain(powerType) and powerType == energy and K.Plain(form) and (not form or form == catForm)
    if preview and not inCat then
        bar:SetMinMaxValues(0, 100)
        bar:SetValue(65)
        bar.text:SetText("65%")
    elseif inCat then
        local maximum = UnitPowerMax("player", energy)
        if K.Plain(maximum) and (type(maximum) ~= "number" or maximum <= 0) then
            bar:Hide()
            return
        end
        local value = UnitPower("player", energy)
        bar:SetMinMaxValues(0, maximum)
        bar:SetValue(value, smooth)
        if UnitPowerPercent and CurveConstants and CurveConstants.ScaleTo100 then
            local percent = UnitPowerPercent("player", energy, false, CurveConstants.ScaleTo100)
            if not K.Plain(percent) or type(percent) == "number" then
                bar.text:SetFormattedText("%d%%", percent)
            else
                bar.text:SetText("")
            end
        elseif K.Plain(maximum) and K.Plain(value) and type(value) == "number" then
            bar.text:SetFormattedText("%d%%", math.floor(value * 100 / maximum + 0.5))
        else
            bar.text:SetText("")
        end
    end
    bar:SetShown((inCat or preview) and A.PlayerEnergySettings().enabled)
end

local function create(player)
    local frame = CreateFrame("StatusBar", nil, player)
    frame:EnableMouse(false)
    frame:SetHeight(4)
    frame:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    local color = PowerBarColor and (PowerBarColor.ENERGY or PowerBarColor[energy])
    local r, g, b = 1, 1, 0
    if color then r, g, b = color.r, color.g, color.b end
    frame:SetStatusBarColor(r, g, b)
    local track = frame:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(r * 0.25, g * 0.25, b * 0.25, 0.85)
    frame.text = E.MakeFont(frame, 9, "OUTLINE", 1, 1, 1)
    frame.text:SetPoint("CENTER")
    return frame
end

function A.ApplyPlayerEnergy(previewOffset)
    local db = A.PlayerEnergySettings()
    if not db.enabled or not A.IsDruid() then
        preview = nil
        K:CancelAfter(previewKey)
        if bar then bar:Hide() end
        return
    end
    local player = _G.EllesmereUIUnitFrames_Player
    if not player then return end
    if previewOffset then
        preview = true
        K:After(previewKey, 3, function()
            preview = nil
            update()
        end)
    end
    if not InCombatLockdown() then
        if not bar then bar = create(player) end
        if bar:GetParent() ~= player then bar:SetParent(player) end
        local x, y = K.Clamp(db.x, -200, 200), K.Clamp(db.y, -200, 200)
        local width = K.Clamp(db.width, 0, 400)
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", player, "BOTTOMLEFT", x, y)
        if width > 0 then bar:SetWidth(width)
        else bar:SetPoint("TOPRIGHT", player, "BOTTOMRIGHT", x, y) end
        layoutDirty = nil
    else
        layoutDirty = true
    end
    update()
end

local function login()
    A.ApplyPlayerEnergy()
    -- EUI can defer spawning its player frame until after world entry.
    if A.PlayerEnergySettings().enabled and A.IsDruid() and not _G.EllesmereUIUnitFrames_Player then
        K:After("KzzEUIPlayerEnergyAttach", 0.75, A.ApplyPlayerEnergy)
    end
end

local listener = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ADDON_LOADED", "PLAYER_REGEN_ENABLED",
    "UPDATE_SHAPESHIFT_FORM"}) do listener:RegisterEvent(event) end
for _, event in ipairs({"UNIT_DISPLAYPOWER", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER"}) do
    listener:RegisterUnitEvent(event, "player")
end
listener:SetScript("OnEvent", function(_, event, unit, token)
    if event == "ADDON_LOADED" then
        if unit == "EllesmereUIUnitFrames" and IsLoggedIn() then login() end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        login()
    elseif event == "PLAYER_REGEN_ENABLED" and (layoutDirty or not bar) then
        login()
    elseif bar and (not token or token == "ENERGY") then
        update()
    end
end)
