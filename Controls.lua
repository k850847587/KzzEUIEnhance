local L=select(2,...).L
local _,A=...
if not A.engine then return end
local K=A.engine
local U={}
if not A.shared then K.UI=U end
A.controls=U
local background={bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1}
local function panel(frame,r,g,b,a)
    frame:SetBackdrop(background)
    frame:SetBackdropColor(r or .035,g or .037,b or .048,a or .98)
    frame:SetBackdropBorderColor(.09,.11,.14,1)
end
local function font(parent,size,color)
    local label=parent:CreateFontString(nil,"OVERLAY","GameFontNormal")
    local path=GameFontNormal:GetFont()
    label:SetFont(path,size or 15,"")
    label:SetTextColor(unpack(color or {.94,.95,.97}))
    label:SetJustifyH("LEFT")
    return label
end
local function paint(b)
    local active=b.selected
    local opacity=b.backgroundAlpha or 1
    if active then b:SetBackdropColor(.075,.17,.23,opacity);b:SetBackdropBorderColor(.18,.47,.6,opacity)
    elseif b.hovered then b:SetBackdropColor(.09,.14,.19,opacity);b:SetBackdropBorderColor(.22,.36,.44,opacity)
    else b:SetBackdropColor(.055,.073,.095,opacity);b:SetBackdropBorderColor(.13,.18,.23,opacity) end
    if b.indicator then b.indicator:SetShown(active and true or false);b.indicator:SetAlpha(opacity) end
end
local function button(parent,text,width,callback)
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:EnableMouse(true)
    b:SetSize(width or 130,30);panel(b,.085,.105,.135,1)
    b.label=font(b,14);b.label:SetPoint("CENTER");b.label:SetText(text)
    b.indicator=b:CreateTexture(nil,"OVERLAY");b.indicator:SetColorTexture(.38,.77,1,1)
    b.indicator:SetPoint("BOTTOMLEFT",1,1);b.indicator:SetPoint("BOTTOMRIGHT",-1,1);b.indicator:SetHeight(2);b.indicator:Hide()
    b:SetScript("OnEnter",function() b.hovered=true;paint(b) end)
    b:SetScript("OnLeave",function() b.hovered=false;paint(b) end)
    b:SetScript("OnClick",callback)
    b:EnableMouseWheel(false);paint(b)
    return b
end
local function checkbox(parent,text,get,set,width)
    local b=CreateFrame("CheckButton",nil,parent,"BackdropTemplate")
    b:EnableMouse(true)
    b:SetSize(20,20);panel(b,.035,.052,.067,1)
    b.mark=b:CreateTexture(nil,"OVERLAY");b.mark:SetColorTexture(.38,.77,1,1)
    b.mark:SetPoint("TOPLEFT",5,-5);b.mark:SetPoint("BOTTOMRIGHT",-5,5)
    b.label=font(b,14);b.label:SetPoint("LEFT",b,"RIGHT",8,0)
    b.label:SetWidth(width or 260)
    b:SetHitRectInsets(0,-(width or 260),0,0)
    b.refresh=function()
        b.sync=true;b:SetChecked(get() and true or false);b.mark:SetShown(b:GetChecked());b.sync=false
    end
    b:SetScript("OnClick",function()
        if not b.sync then b.mark:SetShown(b:GetChecked());set(b:GetChecked() and true or false) end
    end)
    b:SetScript("OnEnter",function() b:SetBackdropBorderColor(.3,.65,.8,1) end)
    b:SetScript("OnLeave",function() b:SetBackdropBorderColor(.13,.18,.23,1) end)
    b:EnableMouseWheel(false)
    b.label:SetText(text);b.refresh()
    return b
end
U.widgets = { panel = panel, font = font, button = button, checkbox = checkbox, paint = paint }

local E = EllesmereUI

-- The settings log and the shout editor use the same field style as an EUI value box.
function A.StyleInput(box, viewport)
    if box.kzzEUIInput then return end
    box.kzzEUIInput = true
    if box.SetBackdrop then box:SetBackdrop(nil) end
    local field = viewport or box
    local bg = E.SolidTex(field, "BACKGROUND", E.SL_INPUT_R, E.SL_INPUT_G, E.SL_INPUT_B,
        math.min(1, E.SL_INPUT_A + E.MW_INPUT_ALPHA_BOOST))
    bg:SetAllPoints()
    E.MakeRoundedBorder(field, E.BORDER_R, E.BORDER_G, E.BORDER_B, E.SL_INPUT_BRD_A, bg)
    box:SetFont(E.EXPRESSWAY, 13, "")
    local function dim()
        box:SetTextColor(E.TEXT_DIM_R, E.TEXT_DIM_G, E.TEXT_DIM_B, E.TEXT_DIM_A)
    end
    dim()
    box:HookScript("OnEditFocusGained", function() box:SetTextColor(1, 1, 1, 1) end)
    box:HookScript("OnEditFocusLost", dim)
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
    y = note(parent, y, L["频道顺序在「频道选择」里调整。点击骰子查看 Roll 点详情。"])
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
        if not entry.macro then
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
        for index, key in ipairs(db.quickOrder) do
            local entry = rows[key]
            if entry then
                local frame = entry.frame
                if entry.y ~= offset then
                    entry.y = offset
                    E.PanelPP.Point(frame, "TOPLEFT", parent, "TOPLEFT", E.CONTENT_PAD, offset)
                    if frame._origAnchor then frame._origAnchor[5] = offset end
                end
                local canMoveUp, canMoveDown = index > 1, index < #db.quickOrder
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
    if not K.EquipmentInfo then return note(parent, y, L["请完整退出游戏后重新进入，再打开此页面。"]) end
    y = note(parent, y, L["未收录的附魔使用齿轮图标，保留实际效果和 ID。下方记录可选中复制。"])
    if E.IsSearchPrebuild() then return y - 152 end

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

    local function refresh()
        if box:HasFocus() then return end
        local value = K.EquipmentInfo:UnknownText()
        if box.recordText == value then return end
        box.recordText = value
        box:SetText(value)
        local lineHeight = box.GetLineHeight and box:GetLineHeight() or 18
        box:SetHeight(math.max(140, box:GetNumLines() * lineHeight + 14))
        scroll:UpdateScrollChildRect()
        scrollTo(scroll:GetVerticalScroll())
    end
    refresh()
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
    local _, height = E.Widgets:WideButton(parent, L["重置快捷按钮位置"], y,
        function() K.Shortcuts:ResetPosition() end, 160)
    return note(parent, y - height,
        L["集结号左键优先打开荔枝组队，其次打开集合石。右键打开官方队伍查找器。副本手册左键打开手册，右键开关 Polestar。"])
end

function U:BuildLootRoll(parent, y)
    local db, roll, results = K.db.lootRoll, K.LootRoll, K.LootRollResults
    local function apply() results:Apply() end
    y = row(parent, y, toggle(L["显示掷骰结果"], db, "results", function() roll:Apply() end,
        L["查看队友选择、点数和获胜者。悬停时暂停关闭计时。"]))
    y = row(parent, y,
        slider(L["结果停留时间（秒）"], db, "resultDuration", 1, 15),
        slider(L["窗口宽度"], db, "width", 250, 500, apply))
    y = row(parent, y,
        slider(L["文字大小"], db, "fontSize", 12, 18, apply),
        slider(L["背景透明度（%）"], db, "backgroundTransparency", 0, 100, apply))
    return note(parent, y, L["通过 EUI 解锁模式移动掷骰结果窗口。"])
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

function U:BuildEaseOptions(parent, y)
    local function cvar(key, text)
        return {
            type = "toggle", text = text,
            getValue = function() return K.CVars:Get(key) == "1" end,
            setValue = function(on) K.CVars:Set(key, on and "1" or "0") end,
        }
    end
    return row(parent, y, cvar("lootUnderMouse", L["拾取窗口跟随鼠标"]),
        cvar("instantQuestText", L["任务文本立即显示"]))
end

function U:BuildProfiler(parent, y)
    local game = K.GameSettings
    local db = game:Profile()
    y = row(parent, y,
        toggle(L["关闭插件性能分析"], db, "disableAddonProfiler", function()
            if db.disableAddonProfiler then game:DisableProfiler() end
        end, L["登录时尝试关闭。战斗中推迟到脱战，取消勾选不会重新开启分析。"]),
        toggle(L["关闭时提示"], db, "notifyAddonProfiler"))
    if not game:Enabled() then y = note(parent, y, L["请先在工具箱中启用游戏设置。"]) end
    return y
end

function U:BuildCooldowns(parent, y)
    local db = K.db.professionCooldowns
    local function apply() K.ProfessionCooldowns:Apply() end
    return row(parent, y,
        toggle(L["转化奥金"], db, "arcanite", apply, L["炼金达到 275 且已学配方时提醒。"]),
        toggle(L["筛盐器"], db, "saltShaker", apply, L["制皮达到 250 时提醒，背包缺少筛盐器时标记缺。"]))
end

function U:BuildIcons(parent, y)
    local db = A.IconSettings()
    return row(parent, y, slider(L["图标大小"], db, "size", 16, 100, A.DrawProfession))
end
