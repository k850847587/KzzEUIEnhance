local addonName, A = ...
local eui = EllesmereUI
if not (eui and eui.IS_FOREVER) then return end

local bars
local active, spare = {}, {}

function A.DataBarSettings()
    if type(KzzEUIEnhanceDB) ~= "table" then KzzEUIEnhanceDB = {} end
    local db = KzzEUIEnhanceDB
    if type(db.dataBars) ~= "table" then db.dataBars = {} end
    if db.dataBars.durabilityClick == nil then db.dataBars.durabilityClick = true end
    return db.dataBars
end

-- Stats.lua puts the anvil and the text on the same unnamed hover button.
-- Limit discovery to the durability block, and leave any native click handler alone.
local function statButton(content)
    for _, child in ipairs({content:GetChildren()}) do
        if child:IsObjectType("Button") and child:GetScript("OnEnter") and not child:GetScript("OnClick") then
            return child
        end
    end
end

-- EUI can hide a protected bar with alpha alone in combat. Mirror its visibility
-- conditions on the click target so a hidden durability block cannot open the sheet.
local function visibilityDriver(cfg)
    if not cfg then return end
    local modes = eui.GetActiveVisibilityModes and eui.GetActiveVisibilityModes(cfg, "visibility")
    if cfg.visibilityMatch == "any" and eui.BuildAnyMatchTail then
        local driver, _, axes = eui.BuildAnyMatchTail(cfg, "visibility", modes)
        if axes and axes > 0 then return driver end
    elseif modes and eui.BuildVisibilityDriverString then
        return eui.BuildVisibilityDriverString("", modes)
    elseif cfg.visibility == "out_of_combat" then
        return "[combat] hide; show"
    end
end

local function attach(button, micro)
    local proxy = table.remove(spare)
    if proxy then
        proxy:SetParent(button)
    else
        proxy = CreateFrame("Button", nil, button, "SecureActionButtonTemplate")
        proxy:RegisterForClicks("LeftButtonUp")
        proxy:EnableMouse(true)
        proxy:SetAttribute("useOnKeyDown", false)
        proxy:SetAttribute("*type1", "click")
    end
    -- Only a real left click triggers Blizzard's own character button. Never
    -- call ToggleCharacter from an addon OnClick or rebind during lockdown.
    proxy:SetAttribute("*clickbutton1", micro)
    proxy:SetAllPoints(button)
    proxy:SetScript("OnEnter", button:GetScript("OnEnter"))
    proxy:SetScript("OnLeave", button:GetScript("OnLeave"))
    proxy:Show()
    active[button] = proxy
    return proxy
end

local function release(button, proxy)
    if proxy.kzzDriver then
        UnregisterStateDriver(proxy, "visibility")
        proxy.kzzDriver = nil
    end
    proxy:Hide()
    proxy:SetScript("OnEnter", nil)
    proxy:SetScript("OnLeave", nil)
    proxy:ClearAllPoints()
    proxy:SetParent(UIParent)
    active[button] = nil
    spare[#spare + 1] = proxy
end

function A.RefreshDurabilityClick()
    if not bars then return end
    if InCombatLockdown() then
        bars.DeferUntilOOC(addonName .. ":durability", A.RefreshDurabilityClick)
        return
    end

    local wanted = {}
    local micro = _G.CharacterMicroButton
    if micro and A.DataBarSettings().durabilityClick then
        for _, rec in pairs(bars._live) do
            if rec.enabled then
                for _, inst in pairs(rec.insts) do
                    if inst._edbType == "durability" and inst.content then
                        local button = statButton(inst.content)
                        if button then wanted[button] = rec end
                    end
                end
            end
        end
    end

    for button, proxy in pairs(active) do
        if not wanted[button] then release(button, proxy) end
    end
    for button, rec in pairs(wanted) do
        local proxy = active[button] or attach(button, micro)
        local driver = visibilityDriver(rec.ctx and rec.ctx.cfg)
        if driver ~= proxy.kzzDriver then
            if driver then
                RegisterStateDriver(proxy, "visibility", driver)
            else
                UnregisterStateDriver(proxy, "visibility")
                proxy:Show()
            end
            proxy.kzzDriver = driver
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" and name ~= addonName and name ~= "EllesmereUIDataBars" then return end
    local ns = eui._ModuleNS and eui._ModuleNS.EllesmereUIDataBars
    if not (ns and ns._live and ns.ApplyBar and ns.DeferUntilOOC) then return end
    if not bars then
        bars = ns
        hooksecurefunc(bars, "ApplyBar", A.RefreshDurabilityClick)
        if bars.DeleteBar then hooksecurefunc(bars, "DeleteBar", A.RefreshDurabilityClick) end
        self:UnregisterEvent("ADDON_LOADED")
    end
    A.RefreshDurabilityClick()
end)
