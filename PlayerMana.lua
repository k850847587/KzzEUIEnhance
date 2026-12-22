local _, A = ...
local K, E = A.engine, EllesmereUI
if not K then return end

local power = Enum and Enum.PowerType
local mana, energy = power and power.Mana or 0, power and power.Energy or 3
local smooth = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
-- The Forever form IDs used by EUI's resource bars, including Dire Bear.
local forms = {[1] = true, [5] = true, [8] = true}
local formSpells = {[768] = true, [5487] = true, [9634] = true}
local previewKey = "KzzEUIPlayerManaPreview"
local flat = "Interface\\Buttons\\WHITE8X8"
local bar, preview, layoutDirty, queuedPreview
local options = {x = 0, y = -3, textFormat = "percent", fontSize = 9, texture = "none", length = 0, thickness = 4}
A.manaFontBounds = {min = 8, max = 24}
A.manaSizeBounds = {length = 500, thickness = 40}

local textures, textureNames, textureOrder = {}, {none = "None"}, {"none"}
if E.BuildBarTextureTables then textures, textureNames, textureOrder = E.BuildBarTextureTables(true) end

function A.PlayerManaTextures()
    if E.AppendSharedMediaTextures then E.AppendSharedMediaTextures(textureNames, textureOrder, nil, textures) end
    local values = K.Copy(textureNames)
    values._menuOpts = {itemHeight = 28, background = function(key) return textures[key] end}
    return values, K.Copy(textureOrder)
end

function A.PlayerManaSettings()
    KzzEUIEnhanceDB = KzzEUIEnhanceDB or {}
    -- Keep the existing offsets and text. The retired width was a length.
    local saved = KzzEUIEnhanceDB
    if type(saved.playerEnergy) ~= "table" then saved.playerEnergy = {} end
    local db = K.Merge(saved.playerEnergy, options)
    db.enabled, db.width = nil, nil
    if db.textFormat ~= "value" then db.textFormat = "percent" end
    return db
end

local function playerFrame()
    local frame = _G.EllesmereUIUnitFrames_Player
    if frame and (not frame.IsForbidden or not frame:IsForbidden()) then return frame end
end

local function isDruid()
    local _, class = UnitClass("player")
    return K.Plain(class) and class == "DRUID"
end

local function animalForm()
    if not isDruid() then return false end
    local form = GetShapeshiftFormID and GetShapeshiftFormID()
    if not K.Plain(form) then return false end
    if form and form ~= 0 then return forms[form] == true end
    local slot = GetShapeshiftForm and GetShapeshiftForm()
    if K.Plain(slot) and type(slot) == "number" and slot > 0 and GetShapeshiftFormInfo then
        local _, active, _, spell = GetShapeshiftFormInfo(slot)
        if K.Plain(active) and active and K.Plain(spell) and spell then
            return formSpells[spell] == true
        end
    end
    -- The Forever Cat powershift can briefly expose Energy with no form ID.
    local primary = UnitPowerType("player")
    return K.Plain(primary) and primary == energy
end

local function paint(db, current, maximum, sample)
    bar:SetMinMaxValues(0, maximum)
    if sample or not K.Plain(current) then bar:SetValue(current)
    else bar:SetValue(current, smooth) end

    if db.textFormat == "value" then
        bar.text:SetFormattedText("%d", current)
    else
        local percent
        if K.Plain(current) and K.Plain(maximum) then
            percent = math.floor(K.Clamp(current * 100 / maximum, 0, 100) + 0.5)
        elseif UnitPowerPercent and CurveConstants and CurveConstants.ScaleTo100 then
            percent = UnitPowerPercent("player", mana, false, CurveConstants.ScaleTo100)
        end
        if not K.Plain(percent) or type(percent) == "number" then bar.text:SetFormattedText("%d%%", percent)
        else bar.text:SetText("") end
    end
    bar:Show()
end

local function update()
    if not bar then return end
    if bar:GetParent() ~= playerFrame() then bar:Hide(); return end
    local db = A.PlayerManaSettings()
    if animalForm() then
        local current, maximum = UnitPower("player", mana), UnitPowerMax("player", mana)
        local currentOK = not K.Plain(current) or type(current) == "number"
        local maximumOK = not K.Plain(maximum) or type(maximum) == "number" and maximum > 0
        if currentOK and maximumOK then
            paint(db, current, maximum)
            return
        end
    end
    if preview then paint(db, 650, 1000, true)
    else bar:Hide() end
end

local function create(player)
    local frame = CreateFrame("StatusBar", nil, player)
    frame:EnableMouse(false)
    frame.track = frame:CreateTexture(nil, "BACKGROUND")
    frame.track:SetAllPoints()
    frame.text = E.MakeFont(frame, options.fontSize, "OUTLINE", 1, 1, 1)
    frame.text:SetPoint("CENTER")
    return frame
end

local function nativeManaColor()
    local color = E.GetPowerColor and E.GetPowerColor("MANA") or PowerBarColor and (PowerBarColor.MANA or PowerBarColor[mana])
    if color then return color.r, color.g, color.b end
    return 0, 0.45, 1
end

function A.PlayerManaColor()
    local color = A.PlayerManaSettings().color
    if type(color) == "table" and type(color.r) == "number" and type(color.g) == "number" and type(color.b) == "number" then
        return color.r, color.g, color.b
    end
    return nativeManaColor()
end

local function manaColor()
    if not bar then return end
    local r, g, b = A.PlayerManaColor()
    bar:SetStatusBarColor(r, g, b)
    bar.track:SetVertexColor(r * 0.25, g * 0.25, b * 0.25, 0.85)
end

function A.SetPlayerManaColor(r, g, b)
    local dr, dg, db = nativeManaColor()
    local settings = A.PlayerManaSettings()
    if r == dr and g == dg and b == db then settings.color = nil
    else settings.color = {r = r, g = g, b = b} end
    A.ApplyPlayerMana(true)
end

local function style(db)
    local path = E.ResolveTexturePath and E.ResolveTexturePath(textures, db.texture, flat) or textures[db.texture] or flat
    if path ~= bar.texture then
        bar:SetStatusBarTexture(path)
        bar.track:SetTexture(path)
        bar.texture = path
    end
    manaColor()
    local font, current, flags = bar.text:GetFont()
    local size = K.Clamp(db.fontSize, A.manaFontBounds.min, A.manaFontBounds.max)
    if font and current ~= size then bar.text:SetFont(font, size, flags) end
end

if E.InvalidateColorCache then hooksecurefunc(E, "InvalidateColorCache", manaColor) end

function A.ApplyPlayerMana(previewOffset)
    local db = A.PlayerManaSettings()
    local player = playerFrame()
    local wantsPreview = previewOffset or queuedPreview
    if not player or not (isDruid() or preview or wantsPreview) then
        update()
        return
    end
    if InCombatLockdown() then
        layoutDirty, queuedPreview = true, wantsPreview
        update()
        return
    end
    if wantsPreview then
        preview = true
        K:After(previewKey, 3, function()
            preview = nil
            update()
        end)
    end
    if not bar then bar = create(player) end
    if bar:GetParent() ~= player then bar:SetParent(player) end
    local x, y = K.Clamp(db.x, -200, 200), K.Clamp(db.y, -200, 200)
    local length = K.Clamp(db.length, 0, A.manaSizeBounds.length)
    bar:SetHeight(K.Clamp(db.thickness, 1, A.manaSizeBounds.thickness))
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", player, "BOTTOMLEFT", x, y)
    if length == 0 then
        bar:SetPoint("TOPRIGHT", player, "BOTTOMRIGHT", x, y)
    else
        bar:SetPoint("TOPRIGHT", player, "BOTTOMLEFT", x + length, y)
    end
    layoutDirty, queuedPreview = nil, nil
    style(db)
    update()
end

local function login()
    A.ApplyPlayerMana()
    -- EUI can defer spawning its player frame until after world entry.
    if isDruid() and not playerFrame() then
        K:After("KzzEUIPlayerManaAttach", 0.75, A.ApplyPlayerMana)
    end
end

local listener = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ADDON_LOADED", "PLAYER_REGEN_ENABLED",
    "UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS"}) do listener:RegisterEvent(event) end
for _, event in ipairs({"UNIT_DISPLAYPOWER", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER"}) do
    listener:RegisterUnitEvent(event, "player")
end
listener:SetScript("OnEvent", function(_, event, unit, token)
    if event == "ADDON_LOADED" then
        if unit == "EllesmereUIUnitFrames" and IsLoggedIn() then login() end
    elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        login()
    elseif event == "PLAYER_REGEN_ENABLED" and (layoutDirty or not bar) then
        login()
    elseif event == "UNIT_DISPLAYPOWER" or event == "UPDATE_SHAPESHIFT_FORM" or event == "UPDATE_SHAPESHIFT_FORMS" then
        if isDruid() and (not bar or bar:GetParent() ~= playerFrame()) then A.ApplyPlayerMana()
        else update() end
    elseif bar and (not K.Plain(token) or not token or token == "MANA") then
        update()
    end
end)
