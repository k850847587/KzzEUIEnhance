local L=select(2,...).L
local _,A=...
if not A.engine then return end
local K=A.engine
local U={}
if not A.shared then K.UI=U end
A.controls=U

local E = EllesmereUI

function A.UseAccent(paint)
    E.RegAccent({ type = "callback", fn = paint })
    paint(E.GetAccentColor())
end

function A.StylePopup(frame, title)
    local dark = E.DARK_BG
    local background = E.SolidTex(frame, "BACKGROUND", dark.r, dark.g, dark.b, 0.98)
    background:SetAllPoints()
    local border = E.MakeRoundedBorder(frame, 1, 1, 1, 0.45, background)
    local opacity = 1
    local function paint(r, g, b)
        title:SetTextColor(r, g, b)
        border:SetColor(r, g, b, 0.58 * opacity)
    end
    function frame:SetPopupOpacity(alpha)
        opacity = alpha
        background:SetColorTexture(dark.r, dark.g, dark.b, alpha)
        paint(E.GetAccentColor())
    end
    A.UseAccent(paint)
end

function A.PopupButton(parent, text, width, height, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    local base = E.WB_COLOURS
    local colors = K.Copy(base)
    local bg, border = E.MakeStyledButton(button, text, 14, colors, onClick)

    local hovered
    local function paint(r, g, b)
        local selected = button.selected
        local alpha = button.backgroundAlpha or 1
        colors[1], colors[2], colors[3], colors[4] = unpack(base, 1, 4)
        if selected then colors[1], colors[2], colors[3], colors[4] = r, g, b, 0.18 end
        colors[5], colors[6], colors[7], colors[8] = r, g, b, 0.25
        colors[9], colors[10], colors[11], colors[12] = r, g, b, selected and 0.9 or 0.42
        colors[13], colors[14], colors[15], colors[16] = r, g, b, 1
        colors[4], colors[8] = colors[4] * alpha, colors[8] * alpha
        colors[12], colors[16] = colors[12] * alpha, colors[16] * alpha
        local bgIndex, borderIndex = 1, 9
        if hovered then bgIndex, borderIndex = 5, 13 end
        bg:SetColorTexture(unpack(colors, bgIndex, bgIndex + 3))
        border:SetColor(unpack(colors, borderIndex, borderIndex + 3))
    end

    function button:RefreshStyle() paint(E.GetAccentColor()) end
    button:HookScript("OnEnter", function() hovered = true end)
    button:HookScript("OnLeave", function() hovered = false end)
    button:HookScript("OnHide", function() hovered = false; button:RefreshStyle() end)
    A.UseAccent(paint)
    return button
end

function A.PopupCheckbox(parent, text, width, getValue, setValue)
    local button = CreateFrame("CheckButton", nil, parent)
    button:SetSize(20, 20)
    button:EnableMouse(true)
    button:SetHitRectInsets(0, -width, 0, 0)
    local bg = E.SolidTex(button, "BACKGROUND", E.SL_INPUT_R, E.SL_INPUT_G, E.SL_INPUT_B, 0.7)
    bg:SetAllPoints()
    local border = E.MakeRoundedBorder(button, 1, 1, 1, 0.4, bg)
    local mark = button:CreateTexture(nil, "OVERLAY")
    mark:SetPoint("TOPLEFT", 5, -5)
    mark:SetPoint("BOTTOMRIGHT", -5, 5)
    local label = E.MakeFont(button, 14)
    label:SetPoint("LEFT", button, "RIGHT", 8, 0)
    label:SetWidth(width - 8)
    label:SetWordWrap(false)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    button.label = label

    local hovered
    local function paint(r, g, b)
        local checked = button:GetChecked()
        mark:SetColorTexture(r, g, b, 0.95)
        mark:SetShown(checked)
        border:SetColor(r, g, b, (checked or hovered) and 0.95 or 0.42)
    end
    function button:Refresh()
        button:SetChecked(getValue() == true)
        paint(E.GetAccentColor())
    end
    button:SetScript("OnClick", function()
        setValue(button:GetChecked() == true)
        button:Refresh()
    end)
    button:SetScript("OnEnter", function() hovered = true; paint(E.GetAccentColor()) end)
    button:SetScript("OnLeave", function() hovered = false; paint(E.GetAccentColor()) end)
    button:Refresh()
    A.UseAccent(paint)
    return button
end

-- The settings log and the shout editor use the same field style as an EUI value box.
function A.StyleInput(box, viewport, accentFocus)
    if box.kzzEUIInput then return end
    box.kzzEUIInput = true
    if box.SetBackdrop then box:SetBackdrop(nil) end
    local field = viewport or box
    local bg = E.SolidTex(field, "BACKGROUND", E.SL_INPUT_R, E.SL_INPUT_G, E.SL_INPUT_B,
        math.min(1, E.SL_INPUT_A + E.MW_INPUT_ALPHA_BOOST))
    bg:SetAllPoints()
    local border = E.MakeRoundedBorder(field, E.BORDER_R, E.BORDER_G, E.BORDER_B, E.SL_INPUT_BRD_A, bg)
    box:SetFont(E.EXPRESSWAY, 13, "")
    local function paint(r, g, b)
        local focused = box:HasFocus()
        if focused then box:SetTextColor(1, 1, 1, 1)
        else box:SetTextColor(E.TEXT_DIM_R, E.TEXT_DIM_G, E.TEXT_DIM_B, E.TEXT_DIM_A) end
        if accentFocus then border:SetColor(r, g, b, focused and 0.95 or 0.4) end
    end
    local function refresh() paint(E.GetAccentColor()) end
    box:HookScript("OnEditFocusGained", refresh)
    box:HookScript("OnEditFocusLost", refresh)
    if accentFocus then A.UseAccent(paint) else refresh() end
end

local function row(parent, y, left, right)
    local frame, height = E.Widgets:DualRow(parent, y, left, right)
    return y - height, frame
end

local function note(parent, y, text)
    return E.BuildNoteRow(parent, y, text, { banner = true })
end

local function setting(kind, text, db, key, apply)
    return {
        type = kind, text = text,
        getValue = function() return db[key] end,
        setValue = function(value)
            db[key] = value
            if apply then apply() end
        end,
    }
end

local function toggle(text, db, key, apply, tooltip)
    local cfg = setting("toggle", text, db, key, apply)
    cfg.tooltip = tooltip
    return cfg
end

local function slider(text, db, key, min, max, apply, disabled)
    local cfg = setting("slider", text, db, key, apply)
    cfg.min, cfg.max, cfg.step, cfg.disabled = min, max, 1, disabled
    return cfg
end

local function applyChat()
    K.Chat:Apply()
end

function U:BuildChatInput(parent, y)
    local db = K.db.chat
    y = row(parent, y, toggle(L["启用聊天增强"], db, "enabled", applyChat))
    y = row(parent, y,
        toggle(L["免 Alt 移动光标／上下查看输入记录"], db, "altArrows", applyChat,
            L["普通聊天使用免 Alt 历史；斜杠命令请用原生 Alt＋上下键历史。"]),
        toggle(L["Tab 切频道，Shift＋Tab 反向切换"], db, "tab", applyChat))
    return row(parent, y,
        toggle(L["记住上一次发言频道（频道粘连）"], db, "sticky", applyChat),
        toggle(L["自动加入大脚频道"], db, "autoBigfoot", applyChat,
            L["启用后自动加入“大脚世界频道”。关闭只停止自动加入，不会退出已加入的频道。"]))
end

function U:BuildChatBar(parent, y)
    local db = K.db.chat
    local function refreshBar() K.Chat:RefreshBar() end
    y = row(parent, y, toggle(L["显示聊天快捷条"], db, "quickBar", applyChat))
    y = row(parent, y,
        slider(L["快捷条字号"], db, "barFontSize", 12, 30, refreshBar),
        slider(L["按钮宽度"], db, "buttonSize", 18, 40, refreshBar))
    y = row(parent, y, slider(L["文字间距"], db, "barSpacing", -8, 15, refreshBar))
    if K.Whispers then
        local _, height = E.Widgets:WideButton(parent, L["打开密语记录"], y, function() K.Whispers:Open() end, 160)
        y = y - height
        y = note(parent, y, L["左键查看密语记录，右键打开记录设置。"])
    end
    y = note(parent, y, L["频道顺序在「频道选择」里调整。"])
    return note(parent, y, L["通过 EUI 解锁模式移动聊天快捷条。"])
end

function U:BuildChatShout(parent, y)
    y = note(parent, y,
        L["填写喊话内容，选择综合、交易、寻求组队或大脚世界频道。启用聊天快捷条后，左键「喊话」可单发。"])
    local anchor
    local shout = K.Shout
    local frame, height = E.Widgets:WideButton(parent, L["编辑喊话"], y, function() shout:Open(anchor) end, 160)
    if not E.IsSearchPrebuild() then
        anchor = frame:GetChildren()
        anchor:HookScript("OnHide", function(owner)
            if shout.anchor == owner and shout.window then shout.window:Hide() end
        end)
    end
    return y - height
end

-- Channel rows keep the three related switches and both reorder actions together.
function U:BuildChannels(parent, y)
    if E.IsSearchPrebuild() then return y end
    y = note(parent, y, L["勾选要显示的快捷字，用右侧箭头调整顺序；“宏”也能排序。公共频道使用当前已加入的编号，换地图后无需重设。"])
    local db = K.db.chat
    local entries = K.Chat:QuickEntries()
    local rows = {}
    local firstY = y

    for _, entry in ipairs(entries) do
        local key = entry.key
        local stickyKey = entry.type or key
        local frame, rowY = nil, y
        y, frame = row(parent, y, { type = "label", text = L[entry.label] .. " · " .. L[entry.name] })
        local region = frame._leftRegion

        local function switch(text, x, get, set)
            local control, _, refresh = E.BuildToggleControl(region, frame:GetFrameLevel() + 2, get, set)
            E.PanelPP.Point(control, "RIGHT", region, "RIGHT", x, 0)
            local label = E.MakeFont(region, 13)
            label:SetPoint("RIGHT", control, "LEFT", -8, 0)
            label:SetText(text)
            E.RegisterWidgetRefresh(refresh)
        end

        switch(L["快捷条"], -330, function() return db.quickChannels[key] ~= false end, function(value)
            db.quickChannels[key] = value
            applyChat()
        end)
        if not entry.macro and not entry.layer and not entry.action then
            switch("Tab", -225, function() return db.tabChannels[key] end, function(value)
                db.tabChannels[key] = value
                applyChat()
            end)
            switch(L["粘连"], -120, function() return db.stickyChannels[stickyKey] end, function(value)
                db.stickyChannels[stickyKey] = value
                applyChat()
                E:RefreshPage()
            end)
        end

        local function arrow(text, x, direction, tooltip)
            local button = CreateFrame("Button", nil, region)
            E.PanelPP.Size(button, 32, 26)
            E.PanelPP.Point(button, "RIGHT", region, "RIGHT", x, 0)
            E.MakeStyledButton(button, text, 13, E.WB_COLOURS, function()
                if K.Chat:MoveQuick(key, direction) then E:RefreshPage() end
            end)
            button:HookScript("OnEnter", function() E.ShowWidgetTooltip(button, tooltip) end)
            button:HookScript("OnLeave", E.HideWidgetTooltip)
            return button
        end

        rows[key] = {
            frame = frame, y = rowY, height = rowY - y,
            up = arrow("↑", -56, -1, L["在快捷条中向前移一位"]),
            down = arrow("↓", -20, 1, L["在快捷条中向后移一位"]),
        }
    end

    local function refreshOrder()
        local offset = firstY
        for index, item in ipairs(K.Chat:QuickEntries()) do
            local key = item.key
            local entry = rows[key]
            if entry then
                local frame = entry.frame
                if entry.y ~= offset then
                    entry.y = offset
                    E.PanelPP.Point(frame, "TOPLEFT", parent, "TOPLEFT", E.CONTENT_PAD, offset)
                    if frame._origAnchor then frame._origAnchor[5] = offset end
                end
                local canMoveUp, canMoveDown = index > 1, index < #entries
                entry.up:SetEnabled(canMoveUp)
                entry.up:SetAlpha(canMoveUp and 1 or 0.35)
                entry.down:SetEnabled(canMoveDown)
                entry.down:SetAlpha(canMoveDown and 1 or 0.35)
                offset = offset - entry.height
            end
        end
    end
    refreshOrder()
    E.RegisterWidgetRefresh(refreshOrder)
    return note(parent, y,
        L["未加入或不在对应队伍时，点击只提示当前不可用。“世”对应大脚世界频道／世界频道；公共频道共用粘连设置。私聊和 / 命令保留 Tab 补全。"])
end

function U:BuildCharacterPanel(parent, y)
    if not K.EquipmentPanel then return note(parent, y, L["请完整退出游戏后重新进入，再打开此页面。"]) end
    local db = K.db.equipmentPanel
    local function apply() K.EquipmentPanel:Apply() end
    y = row(parent, y, toggle(L["显示角色装备展示"], db, "enabled", apply))
    y = row(parent, y,
        slider(L["面板宽度"], db, "width", 240, 520, apply),
        slider(L["文字大小"], db, "fontSize", 10, 18, apply))
    y = row(parent, y,
        toggle(L["显示附魔图标"], db, "enchants", apply),
        toggle(L["显示装备来源"], db, "sources", apply))
    return note(parent, y, L["贴在人物或观察窗口右侧；观察时，对方装备右边并排显示自己的装备。高度和背景跟随对应窗口。"])
end

function U:BuildUnknownEnchants(parent, y)
    local info = K.EquipmentInfo
    if not info then return note(parent, y, L["请完整退出游戏后重新进入，再打开此页面。"]) end
    y = note(parent, y, L["未收录的附魔使用齿轮图标，保留实际效果和 ID。下方记录可选中复制。"])
    local draft, message = "", L["按「ID | 部位 | 效果」输入。"]
    local input, refresh, addedID
    local controls
    y, controls = row(parent, y, {
        type = "input", text = L["附魔记录"], inputStyle = "popup", inputWidth = 260,
        placeholder = L["ID | 部位 | 效果"], noCapture = true,
        getValue = function() return draft end,
        setValue = function(value) draft = value end,
    }, {
        type = "button", text = L["添加"], width = 105,
        onClick = function()
            draft = input:GetText()
            local added, result = info:AddUnknown(draft)
            if added then
                input:ClearFocus()
                draft = ""
                input:SetText("")
                message = L["已添加附魔 ID "] .. result
                addedID = result
                refresh(true)
            else
                message = result
            end
            E:RefreshPage()
        end,
    })
    y = note(parent, y, function() return message end)
    if E.IsSearchPrebuild() then return y - 152 end
    input = controls._leftRegion._control

    local scroll = CreateFrame("ScrollFrame", nil, parent)
    local width = parent:GetWidth() - 2 * (E.CONTENT_PAD + 20)
    E.PanelPP.Size(scroll, width, 140)
    E.PanelPP.Point(scroll, "TOPLEFT", parent, "TOPLEFT", E.CONTENT_PAD + 20, y - 4)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetSize(width - 12, 140)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetTextInsets(10, 8, 7, 7)
    scroll:SetScrollChild(box)
    A.StyleInput(box, scroll)
    local _, scrollTo = E.AttachSmoothScrollbar(scroll, { child = box, panelWheel = true, passWheel = true })
    box:EnableMouseWheel(true)
    box:SetScript("OnMouseWheel", function(_, delta) scroll:GetScript("OnMouseWheel")(scroll, delta) end)
    box:SetScript("OnEscapePressed", function(owner) owner:ClearFocus() end)
    box:SetScript("OnEditFocusGained", function(owner) owner:HighlightText() end)
    box:SetScript("OnTextChanged", function(owner, userInput)
        if userInput then
            owner:SetText(owner.recordText)
            owner:HighlightText()
        end
    end)

    refresh = function(showAdded)
        if showAdded and box:HasFocus() then box:ClearFocus() end
        if box:HasFocus() then return end
        local value = info:UnknownText(addedID)
        if box.recordText == value then return end
        box.recordText = value
        box:SetText(value)
        local lineHeight = box.GetLineHeight and box:GetLineHeight() or 18
        box:SetHeight(math.max(140, box:GetNumLines() * lineHeight + 14))
        scroll:UpdateScrollChildRect()
        scrollTo(showAdded and 0 or scroll:GetVerticalScroll())
    end
    refresh()
    box:HookScript("OnEditFocusLost", function() refresh() end)
    E.RegisterWidgetRefresh(refresh)
    return y - 152
end

function U:BuildShortcuts(parent, y)
    local db = K.db.shortcuts
    local function apply() K.Shortcuts:Apply() end
    y = row(parent, y, toggle(L["启用快捷按钮"], db, "enabled", apply))
    y = row(parent, y,
        toggle(L["显示集结号"], db, "meeting", apply),
        toggle(L["显示副本手册"], db, "journal", apply))
    y = row(parent, y,
        slider(L["按钮字号"], db, "fontSize", 10, 24, apply),
        slider(L["按钮间隔"], db, "spacing", 0, 60, apply))
    return note(parent, y,
        L["集结号左键优先打开荔枝组队，其次打开集合石。右键打开官方队伍查找器。副本手册左键打开手册，右键开关 Polestar。"])
end

function U:BuildLatency(parent, y)
    local db = K.db.latency
    local function apply()
        K.Latency:Apply()
        E:RefreshPage()
    end
    y = row(parent, y,
        toggle(L["保存并应用延迟容限"], db, "managed", apply),
        toggle(L["按登录时职业／天赋选择"], db, "dynamic", apply))
    y = row(parent, y,
        slider(L["通用值（毫秒）"], db, "manual", 10, 400, apply,
            function() return not db.managed or db.dynamic end))
    local _, height = E.Widgets:WideButton(parent, L["填入世界延迟＋150"], y, function()
        db.manual = K.Latency:FromNetwork()
        apply()
    end, 160)
    y = note(parent, y - height, function()
        local actual = K.CVars:Get("SpellQueueWindow") or L["不可读取"]
        local spec = K.Latency.treeName
        return L["客户端当前值："] .. actual .. " ms" .. (spec and "   " .. L["当前天赋："] .. L[spec] or "")
    end)
    return note(parent, y,
        L["控制技能队列窗口 SpellQueueWindow。数值范围 10～400 毫秒，客户端通常默认 400。这里只设置施法队列，不修改实际网络延迟。"])
end

function U:BuildClasses(parent, y)
    local latency = K.Latency
    local indexOnly = E.IsSearchPrebuild()
    if not indexOnly then latency:Detect() end
    y = note(parent, y,
        L["每个职业可选“通用”或“天赋”。只在角色登录时自动选择并应用；识别不到主要天赋时采用职业通用值。手动修改时即时生效。"])

    local modes = { general = L["通用"], talent = L["天赋"] }
    local order = { "general", "talent" }
    for _, class in ipairs(latency.classes) do
        local db = indexOnly and (K.db.latency.classes[class.id] or {}) or latency:ClassSettings(class.id)
        local function apply() latency:Apply() end
        y = row(parent, y, {
            type = "dropdown", text = L[class.name], values = modes, order = order,
            getValue = function() return db.mode == "talent" and "talent" or "general" end,
            setValue = function(value)
                if value == db.mode then return end
                db.mode = value
                apply()
                E:RefreshPage(true)
            end,
        })
        if db.mode == "talent" then
            local names = class.id == latency.classID and #latency.treeNames > 0 and latency.treeNames or class.trees
            local function talent(index)
                if not names[index] then return end
                local cfg = slider(L[names[index]], db.talents or {}, index, 10, 400, apply)
                local get = cfg.getValue
                cfg.getValue = function() return get() or db.general or 400 end
                return cfg
            end
            for index = 1, #names, 2 do y = row(parent, y, talent(index), talent(index + 1)) end
        else
            y = row(parent, y, slider(L["该职业通用值"], db, "general", 10, 400, apply))
        end
    end
    return y
end

function U:BuildRaidEnhancement(parent, y)
    local raid = A.HealingRaid
    local db = raid:Settings()
    y = row(parent, y,
        toggle(L["治疗职责独立团队框体位置"], db, "healingRaidEnabled", function()
            raid:Update()
            E:RefreshPage(true)
        end),
        {type="button", text=L["编辑治疗位置"], width=144,
            disabled=function() return not db.healingRaidEnabled or not E.OpenUnlockMode or InCombatLockdown() end,
            onClick=function()
                if db.healingRaidEnabled and not InCombatLockdown() then E:OpenUnlockMode() end
            end})
    if db.healingRaidEnabled then
        if raid:TotemSettings() then
            y = row(parent, y, toggle(L["治疗职责独立图腾增益位置"], db, "healingTotemsEnabled", function()
                raid:Update()
                E:RefreshPage(true)
            end))
            if db.healingTotemsEnabled then
                y = note(parent, y, L["在 EUI 解锁模式中拖动「治疗图腾增益」并保存。预览只显示一个法力之泉图腾，未启用治疗布局时沿用打本工具箱的位置。"])
            end
        end
        y = note(parent, y, raid:Status())
    end
    return note(parent, y, L["在 EUI 解锁模式中拖动「治疗团队框体」并保存。战场按当前天赋判断，其他场景按队伍职责判断。两种情况共用同一套治疗位置。"])
end

function U:BuildEaseOptions(parent, y)
    local function cvar(key, text)
        return {
            type = "toggle", text = text,
            getValue = function() return K.CVars:Get(key) == "1" end,
            setValue = function(on) K.CVars:Set(key, on and "1" or "0") end,
        }
    end
    y = row(parent, y, cvar("lootUnderMouse", L["拾取窗口跟随鼠标"]),
        cvar("instantQuestText", L["任务文本立即显示"]))
    local game = K.GameSettings
    local db = game:Profile()
    y = row(parent, y,
        toggle(L["关闭插件性能分析"], db, "disableAddonProfiler", function()
            if db.disableAddonProfiler then game:DisableProfiler() end
        end, L["登录时尝试关闭。战斗中推迟到脱战，取消勾选不会重新开启分析。"]),
        toggle(L["关闭时提示"], db, "notifyAddonProfiler", nil,
            L["确认插件性能分析处于关闭状态后，在默认聊天窗口显示提示。"]))
    if not game:Enabled() then y = note(parent, y, L["请先在工具箱中启用游戏设置。"]) end
    return y
end

local sceneLabels = {{"outdoor", L["野外"]}, {"party", L["5人本"]},
    {"raid", L["团队副本"]}, {"pvp", L["战场"]}}
local function sceneMenu(region, title, get, set)
    if not region then return end
    local rows = {}
    for _, entry in ipairs(sceneLabels) do
        local key = entry[1]
        rows[#rows+1] = {type = "toggle", label = entry[2],
            get = function() return get(key) end,
            set = function(value) set(key, value) end}
    end
    E.BuildInlineCog(region, {title = title, rows = rows})
end

function U:BuildEquipmentSets(parent, y)
    local sets = A.EquipmentSets
    local db = sets:Settings()
    local function apply() sets:Apply() end
    local line
    y, line = row(parent, y,
        toggle(L["显示装备切换按钮"], db, "enabled", apply),
        slider(L["按钮文字大小"], db, "fontSize", 9, 24, apply))
    sceneMenu(line and line._leftRegion, L["装备切换显示场景"],
        function(key) return db.areas[key] ~= false end,
        function(key, value) db.areas[key] = value; apply() end)
    y = row(parent, y,
        {type="colorpicker", text=L["按钮文字颜色"],
            getValue=function() return db.textColor.r, db.textColor.g, db.textColor.b end,
            setValue=function(r, g, b) db.textColor={r=r, g=g, b=b}; apply() end},
        slider(L["背景透明度（%）"], db, "backgroundTransparency", 0, 100, apply))
    local anchor = setting("dropdown", L["锚点位置"], db, "anchor", apply)
    anchor.values = {left = L["左侧固定"], right = L["右侧固定"]}
    anchor.order = {"left", "right"}
    anchor.tooltip = L["切换锚点时按钮组保持原位。套装增减时，选中的一侧固定，数字始终从左向右排列。"]
    local size = slider(L["背景大小"], db, "backgroundSize", 14, 48, apply)
    size.tooltip = L["背景最小会留出容纳文字的空间，调整时字号不变。"]
    y = row(parent, y, size, anchor)
    y = row(parent, y, {type="colorpicker", text=L["已穿戴套装文字与边框颜色"],
        getValue=function() return db.activeColor.r, db.activeColor.g, db.activeColor.b end,
        setValue=function(r,g,b) db.activeColor={r=r,g=g,b=b}; apply() end},
        {type="button", text=L["恢复暴雪黄"], width=128, onClick=function()
            db.activeColor={r=1,g=.82,b=0}
            apply()
            E:RefreshPage(true)
        end})
    return note(parent, y, L["数字按装备管理中的套装顺序排列，悬停查看名称，点击换装。「脱」将穿戴的装备放入背包。可在 EUI 解锁模式移动按钮组。"])
end

local function questIconMenu(region)
    if not region then return end
    local marks=A.QuestTurnIns
    local db=marks:Settings()
    local function adjust(label,key,min,max)
        return {type="slider",label=label,min=min,max=max,step=1,
            get=function() return db[key] end,
            set=function(v) db[key]=v;marks:Apply() end}
    end
    E.BuildInlineCog(region,{title=L["任务图标放大"],rows={
        {type="toggle",label=L["屏蔽低等级可接任务"],get=function() return db.hideLow end,
            set=function(v) db.hideLow=v;marks:Apply() end},
        adjust(L["图标大小"],"size",16,96),
        adjust(L["水平偏移"],"x",-100,100),
        adjust(L["垂直偏移"],"y",-60,150),
        {type="button",label=L["预览任务图标（10 秒）"],action=function() marks:Preview() end},
        {type="button",label=L["重置图标大小和位置"],action=function()
            db.size,db.x,db.y=40,0,6
            marks:Apply();E:RefreshPage()
        end},
    }})
end
function U:BuildNameplates(parent, y)
    local function visibility(key, text, tooltip)
        return {type = "toggle", text = text, tooltip = tooltip,
            getValue = function() return A.NameplateVisibility(key) == true end,
            setValue = function(value) A.SetNameplateVisibility(key, value) end,
            disabled = function() return A.NameplateVisibilityBlock(key) ~= nil end,
            disabledTooltip = function() return A.NameplateVisibilityBlock(key) end}
    end
    y = row(parent, y,
        visibility("all", L["显示所有姓名板"], L["始终显示已启用类别的姓名板，具体可见范围由客户端决定。"]),
        visibility("enemy", L["敌方姓名板"]))
    local line
    y, line = row(parent, y,
        visibility("friendly", L["友方姓名板"], L["控制友方玩家姓名板。"]),
        visibility("friendlyNames", L["显示友方玩家名字"], L["控制游戏内友方玩家头顶的名字。"]))
    local function friendlyMenu(region, key, title)
        sceneMenu(region, title, function(area) return A.FriendlyArea(key, area) end,
            function(area, value) A.SetFriendlyArea(key, area, value) end)
    end
    friendlyMenu(line and line._leftRegion, "friendly", L["友方姓名板显示场景"])
    friendlyMenu(line and line._rightRegion, "friendlyNames", L["友方玩家名字显示场景"])
    local marks=A.QuestTurnIns
    y, line = row(parent, y, visibility("npc", L["友方 NPC 姓名板"]),
        toggle(L["任务图标放大"], marks:Settings(), "enabled", function() marks:Apply() end))
    questIconMenu(line and line._rightRegion)
    local limit = A.NameplateDistanceLimit()
    y = row(parent, y,
        visibility("offscreen", L["显示屏幕外的姓名板"], L["显示与你或队伍成员交战的屏幕外单位的姓名板。"]),
        {type = "slider", text = L["姓名板显示距离（码）"], min = 1, max = limit, step = 1,
            getValue = function() return A.NameplateDistance() or limit end,
            setValue = A.SetNameplateDistance,
            disabled = function() return not A.NameplateDistance() end,
            disabledTooltip = L["客户端未提供该 CVar"],
            tooltip = L["调整客户端的姓名板显示距离，数值为当前生效的码数。"]})
    return note(parent, y, A.QuestTurnIns:Hint())
end

function U:BuildCooldowns(parent, y)
    local db = K.db.professionCooldowns
    local function apply() K.ProfessionCooldowns:Apply() end
    y = row(parent, y,
        toggle(L["转化奥金"], db, "arcanite", apply, L["炼金达到 275 且已学配方时提醒。"]),
        toggle(L["筛盐器"], db, "saltShaker", apply, L["制皮达到 250 时提醒，背包缺少筛盐器时标记缺。"]))
    y = row(parent, y, toggle(L["潜心研究"], db, "diligentStudy", apply, L["传承天赋点出潜心研究后，技能冷却就绪时提醒。"]))
    local tracking = K.db.gatheringTracking
    local function update() K.GatheringTracking:Apply() end
    y = row(parent, y, toggle(L["采集追踪提醒"], tracking, "enabled", function()
        update()
        E:RefreshPage()
    end, L["已学对应专业且确认未开启追踪时提示。追踪由你手动切换。"]))
    local function choice(key, text)
        return {type = "toggle", text = text, disabled = function() return not tracking.enabled end,
            getValue = function() return tracking[key] ~= false end,
            setValue = function(value) tracking[key] = value; update() end}
    end
    return row(parent, y, choice("mining", L["寻找矿脉"]), choice("herbalism", L["寻找草药"]))
end

function U:BuildIcons(parent, y)
    local db = A.IconSettings()
    return row(parent, y, slider(L["图标大小"], db, "size", 16, 100, A.DrawProfession))
end

function U:BuildSecondaryStats(parent, y)
    local stats, D = A.SecondaryStats, K.CharacterStats
    if not stats then return y end
    local db = stats:Settings()
    if not stats:NativeReady() then
        return note(parent, y, L["请先启用 EllesmereUIQoL 的次要属性功能。"])
    end
    local profile, modes, _, _, id = stats:Selection()
    local function apply()
        stats:Apply()
        E:RefreshPage(true)
    end
    local pickerRow
    y, pickerRow = row(parent, y,
        {type="toggle", text=L["显示 EUI 次要属性"],
            getValue=function() return E.QoLExtrasGet("showSecondaryStats") == true end,
            setValue=function(value) stats:SetDisplay(value); E:RefreshPage(true) end},
        {type="button", text=L["选择属性"], width=128,
            disabled=function() return not E._ShowStatPicker end,
            onClick=function() if E._ShowStatPicker then E._ShowStatPicker(pickerRow._rightRegion) end end})
    local auto = toggle(L["按天赋自动选择"], db, "auto", apply,
        L["按专精分别保存勾选项。猫德、熊德独立保存，变形不切换方案。"])
    auto.disabled = function() return not db.enabled or not profile end
    y = row(parent, y, toggle(L["启用属性方案"], db, "enabled", apply, L["关闭后恢复启用前的 EUI 属性勾选。"]), auto)
    y = row(parent, y, {type = "dropdown", text = L["增长方向"], order = {"up", "down"},
        values = {up = L["向上增长"], down = L["向下增长"]},
        tooltip = L["增长方向保存在 EUI 当前配置中，并随其原生布局生效。"],
        getValue = function() return stats:GetGrowth() end,
        setValue = function(value) stats:SetGrowth(value) end,
        disabled = function() return not stats:CanSetGrowth() end})
    if not profile then return y end

    local labels = {}
    for _, mode in ipairs(D.modes) do labels[mode.key] = L[mode.name] end
    if db.auto then
        y = note(parent, y, L["当前天赋："] .. stats:TalentLabel(profile))
    else
        y = row(parent, y, {type = "dropdown", text = L["属性方案"], values = labels, order = modes,
            getValue = function() return profile.mode end,
            setValue = function(value) stats:SetMode(id, value); E:RefreshPage(true) end,
            disabled = function() return not db.enabled or not id or #modes < 2 end})
    end
    return note(parent, y, L["「选择属性」打开 EUI 原生面板。开启属性方案后，勾选项随天赋或手动方案保存，排序和样式沿用 EUI 设置。"])
end
