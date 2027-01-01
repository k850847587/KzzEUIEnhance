local L=select(2,...).L
local addonName, A = ...

local buffCasterCVar = "tooltipShowAuraCasterNames"

local function auraSettings()
    if type(KzzEUIEnhanceDB) ~= "table" then KzzEUIEnhanceDB = {} end
    local db = KzzEUIEnhanceDB
    if type(db.auras) ~= "table" then db.auras = {} end
    local raid = db.raidFrames
    if type(raid) == "table" then
        if type(raid.showBuffProvider) == "boolean" and type(db.auras.showBuffProvider) ~= "boolean" then
            db.auras.showBuffProvider = raid.showBuffProvider
        end
        raid.showBuffProvider = nil
        raid.battlegroundBuffs = nil
        raid.battlegroundMark = nil
        if not next(raid) then db.raidFrames = nil end
    end
    return db.auras
end

local function getBuffProviderSetting()
    if not (C_CVar and C_CVar.GetCVar and C_CVar.SetCVar) then return end
    local ok, value = pcall(C_CVar.GetCVar, buffCasterCVar)
    if not ok or (issecretvalue and issecretvalue(value)) then return end
    if value == "0" or value == "1" then return value end
end

local function setBuffProviderShown(shown)
    local current = getBuffProviderSetting()
    if not current then return false end
    local value = shown and "1" or "0"
    if current == value then return true end
    local ok = pcall(C_CVar.SetCVar, buffCasterCVar, value)
    return ok and getBuffProviderSetting() == value
end

local function openMacro()
    if InCombatLockdown() then
        print(A.title .. L["：脱战后可以打开宏窗口。"])
    elseif not (_G.MacroFrame and _G.MacroFrame:IsShown()) then
        if ShowMacroFrame then
            ShowMacroFrame()
        elseif SlashCmdList.MACRO then
            SlashCmdList.MACRO("")
        end
    end
end

local function buildPage(_, parent, y)
    local eui = EllesmereUI
    local W = eui.Widgets
    local db = A.Settings()
    local function sizeControl(key, label)
        local bounds = A.dimensions[key]
        return {
            type = "slider", text = label, min = bounds.min, max = bounds.max, step = 1,
            getValue = function() return db[key] end,
            setValue = function(value) db[key] = value; A.QueueLayout() end,
            disabled = function() return not db.enabled end,
        }
    end
    local _, height = W:DualRow(parent, y, {
        type = "toggle", text = L["扩展宏编辑窗口"],
        tooltip = L["扩大游戏宏窗口和正文输入区，宏图标随窗口宽度重新排列。"],
        getValue = function() return db.enabled end,
        setValue = function(value)
            db.enabled = value
            A.QueueLayout()
            eui:RefreshPage()
        end,
    })
    y = y - height
    _, height = W:DualRow(parent, y, sizeControl("width", L["窗口宽度"]), sizeControl("height", L["窗口高度"]))
    y = y - height
    local fonts, order
    if eui.BuildFontDropdownData then fonts, order = eui.BuildFontDropdownData() end
    fonts, order = fonts or {}, order or { "__global" }
    fonts.__global = { text = L["跟随 Ellesmere 窗口字体"] }
    if eui.LOCALE_FONT_FALLBACK and eui.EXPRESSWAY_FORCED_KEY then
        local latinOnly = eui.EXPRESSWAY_FORCED_KEY
        fonts[latinOnly] = nil
        for i = #order, 1, -1 do
            if order[i] == latinOnly then table.remove(order, i) end
        end
    end
    _, height = W:DualRow(parent, y, {
        type = "dropdown", text = L["页签字体"], values = fonts, order = order,
        tooltip = L["同时调整通用宏和角色专用宏页签的字体。"],
        getValue = function() return fonts[db.tabFont] and db.tabFont or "__global" end,
        setValue = function(value) db.tabFont = value; A.QueueLayout() end,
        disabled = function() return not db.enabled end,
    }, sizeControl("tabFontSize", L["页签字号"]))
    y = y - height
    _, height = W:WideDualButton(parent, L["打开宏窗口"], L["恢复默认尺寸"], y, openMacro, function()
        db.width = A.dimensions.width.default
        db.height = A.dimensions.height.default
        A.QueueLayout()
        eui:RefreshPage()
    end, 160)
    return math.abs(y) + height + 12
end

local function buildAuraPage(_, parent, y)
    local _, height = EllesmereUI.Widgets:DualRow(parent, y, {
        type = "toggle", text = L["显示 Buff 提供者"],
        tooltip = L["鼠标指向 Buff 图标时，在客户端光环提示框中显示施放者。"],
        disabled = function() return getBuffProviderSetting() == nil end,
        disabledTooltip = L["需要客户端支持显示施放者。"],
        getValue = function() return getBuffProviderSetting() == "1" end,
        setValue = function(value)
            if setBuffProviderShown(value) then
                auraSettings().showBuffProvider = value
            else
                print(A.title .. L["  当前无法更改 Buff 提供者显示。"])
                EllesmereUI:RefreshPage()
            end
        end,
    })
    return math.abs(y) + height + 12
end

local function buildDataBarPage(_, parent, y)
    local db = A.DataBarSettings()
    local _, height = EllesmereUI.Widgets:DualRow(parent, y, {
        type = "toggle", text = L["点击耐久度打开人物属性"],
        tooltip = L["左键点击数据条上的铁砧或耐久度百分比，打开或关闭人物属性。战斗中重载界面后，首次绑定会等到脱战。"],
        getValue = function() return db.durabilityClick end,
        setValue = function(value)
            db.durabilityClick = value
            A.RefreshDurabilityClick()
        end,
    })
    return math.abs(y) + height + 12
end

local function register()
    local eui = _G.EllesmereUI
    if not eui or not eui.RegisterPlugin then return false end
    if eui.IsPluginRegistered and eui.IsPluginRegistered(addonName) then return true end
    -- Keep the existing module key so /kzzeui and saved links still open the macro tab.
    local pages, builders = {A.page}, {[A.page] = buildPage}
    local function addTool(label, build)
        pages[#pages + 1] = label
        builders[label] = build
    end
    if eui.IS_FOREVER then
        addTool(L["光环优化"], buildAuraPage)
        addTool(L["数据条"], buildDataBarPage)
        if A.controls and A.controls.BuildSecondaryStats then
            addTool(L["次要属性显示增强"], function(_, parent, y)
                if not A.engine.db then return 0 end
                return math.abs(A.controls:BuildSecondaryStats(parent, y)) + 12
            end)
        end
    end
    local modules = {
        {
            key = "Macros", title = L["界面工具"], pages = pages,
            searchPrebuild = false,
            buildPage = function(page, parent, y)
                return (builders[page] or buildPage)(page, parent, y)
            end,
        },
    }
    if A.AddPages then A.AddPages(modules) end
    modules[#modules + 1] = {
        key = "Changelog", title = L["更新日志"], pages = {L["更新日志"]},
        description = L["查看已安装版本的更新内容。"], buildPage = A.BuildChangelog,
    }
    return eui.RegisterPlugin(addonName, { label = A.title, modules = modules })
end

local event = CreateFrame("Frame")
event:RegisterEvent("ADDON_LOADED")
event:RegisterEvent("PLAYER_LOGIN")
if EllesmereUI.IS_FOREVER then event:RegisterEvent("PLAYER_ENTERING_WORLD") end
event:SetScript("OnEvent", function(self, signal, name)
    if signal == "PLAYER_ENTERING_WORLD" then
        local shown = auraSettings().showBuffProvider
        if type(shown) == "boolean" then setBuffProviderShown(shown) end
        return
    end
    if name and name ~= addonName and name ~= "EllesmereUI" then return end
    if register() then
        self:UnregisterEvent("ADDON_LOADED")
        self:UnregisterEvent("PLAYER_LOGIN")
    end
end)

SLASH_KZZEUIENHANCE1 = "/kzzeui"
SlashCmdList.KZZEUIENHANCE = function(message)
    if A.engine and A.engine.Whispers and (message or ""):lower():match("^%s*whispers%s*$") then
        A.engine.Whispers:Open()
        return
    end
    if InCombatLockdown() then
        print(A.title .. L["：脱战后可以打开设置。"])
    elseif not register() or not EllesmereUI.OpenPlugin(addonName, "Macros", A.page) then
        print(A.title .. L["：当前 EllesmereUI 未提供插件设置入口。"])
    end
end
