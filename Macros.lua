local addonName, A = ...
local eui = EllesmereUI

A.title = "KZZ Ellesmere 增强"
A.page = "宏拓展"
A.dimensions = {
    width = { min = 338, max = 860, default = 560 },
    height = { min = 424, max = 800, default = 600 },
    tabFontSize = { min = 9, max = 22, default = 11 },
}

local savedLayout, hookedFrame, queued

local function dimension(value, bounds)
    value = tonumber(value)
    if not value or value ~= value then return bounds.default end
    return math.max(bounds.min, math.min(bounds.max, math.floor(value + .5)))
end

function A.Settings()
    if type(KzzEUIEnhanceDB) ~= "table" then KzzEUIEnhanceDB = {} end
    if type(KzzEUIEnhanceDB.macroWindow) ~= "table" then KzzEUIEnhanceDB.macroWindow = {} end
    local db = KzzEUIEnhanceDB.macroWindow
    if type(db.enabled) ~= "boolean" then db.enabled = true end
    db.width = dimension(db.width, A.dimensions.width)
    db.height = dimension(db.height, A.dimensions.height)
    db.tabFontSize = dimension(db.tabFontSize, A.dimensions.tabFontSize)
    if type(db.tabFont) ~= "string" or db.tabFont == "" then db.tabFont = "__global" end
    return db
end

local slots, selectors, tabStyles = setmetatable({}, { __mode = "k" }),
    setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local styleActive, previewFrame, styledPopup, previewBackdrop, previewBackdropAlpha

local function canStyle()
    return styleActive and not InCombatLockdown()
end

local function eachSlot(selector, callback)
    local box = selector and selector.ScrollBox
    if box and box.ForEachFrame and box:GetView() then box:ForEachFrame(callback) end
end

local selectedBorder = { .76, .74, .71, .95 }
local emptyBorder = { .24, .23, .22, .68 }

local function paintSlotBorder(state, filled, selected)
    if filled and not selected then
        if state.border then state.border:Hide() end
        return
    end

    local pp = eui.PP
    if not pp or not pp.CreateBorder or not pp.SetBorderColor then return end
    local color = selected and selectedBorder or emptyBorder
    if state.border then
        pp.SetBorderColor(state.art, unpack(color))
    else
        state.border = pp.CreateBorder(state.art, color[1], color[2], color[3], color[4], 1)
    end
    state.border:Show()
end

local function createSlotArt(button, icon)
    local art = CreateFrame("Frame", nil, button)
    art:EnableMouse(false)
    art:SetAllPoints(icon)
    local empty = art:CreateTexture(nil, "BACKGROUND")
    empty:SetAllPoints(art)
    empty:SetColorTexture(.065, .062, .06, .88)
    local hover = art:CreateTexture(nil, "ARTWORK")
    hover:SetAllPoints(art)
    hover:SetColorTexture(1, 1, 1, .10)
    hover:Hide()
    button:HookScript("OnEnter", function(self)
        local state = slots[self]
        if canStyle() and state and state.original and state.filled then state.hover:Show() end
    end)
    button:HookScript("OnLeave", function() hover:Hide() end)
    return { art = art, empty = empty, hover = hover }
end

local function styleSlot(button)
    local icon = button and button.Icon
    if not icon or not icon.GetTexCoord or (button.IsForbidden and button:IsForbidden()) then return end
    local state = slots[button]
    if not state then
        state = createSlotArt(button, icon)
        slots[button] = state
    end
    if not state.original then
        local original = { crop = { icon:GetTexCoord() }, backgrounds = {} }
        for _, region in ipairs({button:GetRegions()}) do
            if region ~= icon and region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" then
                original.backgrounds[region] = region:IsShown()
            end
        end
        original.hover = button.Highlight and button.Highlight:GetAlpha()
        original.selected = button.SelectedTexture and button.SelectedTexture:GetAlpha()
        state.original = original
    end
    for region in pairs(state.original.backgrounds) do region:Hide() end
    if button.Highlight then button.Highlight:SetAlpha(0) end
    if button.SelectedTexture then button.SelectedTexture:SetAlpha(0) end

    -- WA's 30% zoom keeps 85% of the original art in each direction.
    icon:SetTexCoord(.075, .925, .075, .925)
    local texture = icon:GetTexture()
    local filled = texture ~= nil and texture ~= "" and texture ~= 0
    state.filled = filled
    state.empty:SetShown(not filled)
    state.hover:SetShown(filled and button.IsMouseOver and button:IsMouseOver() or false)
    paintSlotBorder(state, filled, filled and button.SelectedTexture and button.SelectedTexture:IsShown())
    state.art:Show()
end

local function refreshSelector(selector)
    if not selector then return end
    if hooksecurefunc and not selectors[selector] then
        selectors[selector] = true
        if selector.RunSetup then
            hooksecurefunc(selector, "RunSetup", function(_, button)
                if canStyle() then styleSlot(button) end
            end)
        end
        if selector.UpdateAllSelectedTextures then
            hooksecurefunc(selector, "UpdateAllSelectedTextures", function(self)
                if canStyle() then eachSlot(self, styleSlot) end
            end)
        end
    end
    eachSlot(selector, styleSlot)
end

local function macroPreview(frame)
    styleSlot(frame.SelectedMacroButton or _G.MacroFrameSelectedMacroButton)
    local backdrop = _G.MacroFrameSelectedMacroBackground
    if backdrop and backdrop ~= previewBackdrop then
        previewBackdrop, previewBackdropAlpha = backdrop, backdrop:GetAlpha()
    end
    if backdrop then backdrop:SetAlpha(0) end
end

local function popupPreview(popup)
    local area = popup.BorderBox and popup.BorderBox.SelectedIconArea
    return area and area.SelectedIconButton
end

-- Ellesmere's skin mirrors the native text onto a visible FontString.
local function tabLabels(tab)
    local native = tab.Text or tab:GetFontString()
    if not native then return {} end
    local labels, text = {native}, native:GetText()
    if text and text ~= "" then
        for _, region in ipairs({tab:GetRegions()}) do
            if region ~= native and region:IsObjectType("FontString") and region:GetText() == text then
                labels[#labels + 1] = region
            end
        end
    end
    return labels
end

local function styleTabs(frame, db)
    local path
    if db.tabFont ~= "__global" and eui.ResolveFontName then
        path = eui.ResolveFontName(db.tabFont)
    end
    path = path or (eui.GetFontPath and eui.GetFontPath("blizzardSkin"))
    local flags = eui.GetFontOutlineFlag and eui.GetFontOutlineFlag("blizzardSkin")
    local shadow = eui.GetFontUseShadow and eui.GetFontUseShadow("blizzardSkin")
    local tabs, totalWidth = {}, 0
    for index = 1, 2 do
        local tab = _G["MacroFrameTab" .. index]
        if tab then
            local state = tabStyles[tab]
            if not state then
                state = { width = tab:GetWidth(), labels = {} }
                tabStyles[tab] = state
            end
            local labels, width = tabLabels(tab), 0
            for _, label in ipairs(labels) do
                if not state.labels[label] then
                    state.labels[label] = {
                        font = {label:GetFont()}, object = label:GetFontObject(), width = label:GetWidth(),
                    }
                end
                local original = state.labels[label].font
                local font = path or original[1]
                if font then
                    if eui.SetFontFamily then
                        eui.SetFontFamily(label, font, db.tabFontSize, flags or original[3], shadow)
                    else
                        label:SetFont(font, db.tabFontSize, flags or original[3])
                    end
                end
                local measure = label.GetUnboundedStringWidth or label.GetStringWidth
                width = math.max(width, measure(label))
            end
            width = math.max(52, math.ceil(width) + 18)
            tabs[#tabs + 1] = { tab = tab, labels = labels, width = width }
            totalWidth = totalWidth + width
        end
    end
    if #tabs == 0 then return end
    local frameLeft, tabLeft = frame:GetLeft(), tabs[1].tab:GetLeft()
    local inset = frameLeft and tabLeft and math.max(0, tabLeft - frameLeft) or 51
    local available = math.max(104, frame:GetWidth() - inset - 20)
    local fit = math.min(1, available / totalWidth)
    for _, info in ipairs(tabs) do
        local width = math.floor(info.width * fit)
        if info.tab:GetWidth() ~= width then info.tab:SetWidth(width) end
        for _, label in ipairs(info.labels) do label:SetWidth(width - 16) end
    end
end

local function restoreAppearance()
    styleActive = false
    for button, state in pairs(slots) do
        local before = state.original
        if before then
            button.Icon:SetTexCoord(unpack(before.crop))
            for region, shown in pairs(before.backgrounds) do region:SetShown(shown) end
            if before.hover then button.Highlight:SetAlpha(before.hover) end
            if before.selected then button.SelectedTexture:SetAlpha(before.selected) end
            state.art:Hide()
            state.original = nil
        end
    end
    for tab, state in pairs(tabStyles) do
        tab:SetWidth(state.width)
        for label, before in pairs(state.labels) do
            local r, g, b, a = label:GetTextColor()
            if before.object then label:SetFontObject(before.object) end
            local path, size, flags = label:GetFont()
            if before.font[1] and (path ~= before.font[1] or size ~= before.font[2] or flags ~= before.font[3]) then
                label:SetFont(unpack(before.font))
            end
            label:SetTextColor(r, g, b, a)
            label:SetWidth(before.width)
        end
        tabStyles[tab] = nil
    end
    if previewBackdrop then
        previewBackdrop:SetAlpha(previewBackdropAlpha)
        previewBackdrop, previewBackdropAlpha = nil, nil
    end
end

local function applyAppearance(frame, db)
    styleActive = true
    refreshSelector(frame.MacroSelector)
    macroPreview(frame)
    if previewFrame ~= frame then
        previewFrame = frame
        if hooksecurefunc and frame.UpdateButtons then
            hooksecurefunc(frame, "UpdateButtons", function(self)
                if canStyle() then macroPreview(self) end
            end)
        end
        if hooksecurefunc and frame.ChangeTab then hooksecurefunc(frame, "ChangeTab", A.QueueLayout) end
    end
    local popup = _G.MacroPopupFrame
    if popup then
        refreshSelector(popup.IconSelector)
        local button = popupPreview(popup)
        if button then styleSlot(button) end
        if styledPopup ~= popup then
            styledPopup = popup
            popup:HookScript("OnShow", A.QueueLayout)
            if hooksecurefunc and button and button.SetIconTexture then
                hooksecurefunc(button, "SetIconTexture", function(self)
                    if canStyle() then styleSlot(self) end
                end)
            end
        end
    end
    styleTabs(frame, db)
end

local function offsetVertically(region, offset)
    if not region then return end
    local points = {}
    for index = 1, region:GetNumPoints() do
        local point, relativeTo, relativePoint, x, y = region:GetPoint(index)
        points[index] = { point, relativeTo, relativePoint, x or 0, (y or 0) + offset }
    end
    region:ClearAllPoints()
    for _, point in ipairs(points) do region:SetPoint(point[1], point[2], point[3], point[4], point[5]) end
end

local function record(frame, scroll, edit)
    local regions = {}
    local function add(region, resizeHeight)
        if region then
            regions[#regions + 1] = { region = region, width = region:GetWidth(),
                height = resizeHeight and region:GetHeight() or nil }
        end
    end
    add(_G.MacroFrameTextBackground, true)
    add(scroll, true)
    add(edit, true)
    add(_G.MacroFrameTextButton, true)
    add(_G.MacroHorizontalBarLeft, false)
    local selector = frame.MacroSelector
    local rowHeight
    if selector then
        local _, _, _, _, _, verticalSpacing = selector:GetPadding()
        rowHeight = selector:GetButtonHeight() + verticalSpacing
    end
    return {
        frame = frame, scroll = scroll, width = frame:GetWidth(), height = frame:GetHeight(),
        selector = selector, selectorWidth = selector and selector:GetWidth(),
        selectorHeight = selector and selector:GetHeight(), rowHeight = rowHeight, editorOffset = 0,
        panelWidth = GetUIPanelAttribute and GetUIPanelAttribute(frame, "width"),
        clamped = frame:IsClampedToScreen(), regions = regions,
    }
end

local function macroIconColumns(selector, width)
    local _, _, left, right, spacing = selector:GetPadding()
    local buttonWidth = selector:GetButtonWidth()
    local scrollbarGutter = 0
    local scrollbar = selector.ScrollBar
    if scrollbar then
        -- The ScrollBox ends at the left edge of the right-aligned scrollbar.
        local _, _, _, offsetX = scrollbar:GetPoint()
        scrollbarGutter = math.max(0, scrollbar:GetWidth() - (offsetX or 0))
    end
    local available = width - scrollbarGutter - left - right
    return math.max(1, math.floor((available + spacing) / (buttonWidth + spacing)))
end

local function resizeMacroIcons(layout, dx, extra)
    local selector = layout.selector
    if not selector then return end
    local width = layout.selectorWidth + dx
    local height = layout.selectorHeight
    if extra > 0 and PanelTemplates_GetSelectedTab(layout.frame) == 1 then height = height + extra end

    local box = selector.ScrollBox
    local view = box and box:GetView()
    local columnsChanged = false
    if view then
        if view ~= layout.iconView then
            layout.iconView = view
            layout.originalStride = view:GetStride()
            layout.originalStrideExtent = view:GetStrideExtent()
        end
        local columns, extent = layout.originalStride, layout.originalStrideExtent
        if dx > 0 then
            -- The scroll target may still be narrow during the native layout pass.
            columns = macroIconColumns(selector, width)
            extent = nil
        end
        if view:GetStrideExtent() ~= extent or view:GetStride() ~= columns then
            view:SetStride(columns)
            view:SetStrideExtent(extent)
            columnsChanged = true
        end
    end

    local sizeChanged = selector:GetWidth() ~= width or selector:GetHeight() ~= height
    if sizeChanged then
        selector:SetSize(width, height)
    end
    if view and (columnsChanged or sizeChanged) then
        box:FullUpdate(ScrollBoxConstants.UpdateQueued)
    end
end

local function resize(layout, width, height, expanded, extra)
    local frame = layout.frame
    frame:SetClampedToScreen(expanded or layout.clamped)
    frame:SetSize(width, height)
    local dx, dy = width - layout.width, height - layout.height - extra
    local offset = layout.editorOffset - extra
    if offset ~= 0 then
        -- Move the roots so the selected macro and its editor follow together.
        offsetVertically(_G.MacroFrameSelectedMacroBackground, offset)
        offsetVertically(_G.MacroFrameTextBackground, offset)
        offsetVertically(_G.MacroHorizontalBarLeft, offset)
        layout.editorOffset = extra
    end
    for _, saved in ipairs(layout.regions) do
        if saved.height then
            saved.region:SetSize(saved.width + dx, saved.height + dy)
        else
            saved.region:SetWidth(saved.width + dx)
        end
    end
    resizeMacroIcons(layout, dx, extra)
    layout.scroll:UpdateScrollChildRect()
    if layout.panelWidth and SetUIPanelAttribute then
        SetUIPanelAttribute(frame, "width", expanded and layout.panelWidth + dx or layout.panelWidth)
        if frame:IsShown() and UpdateUIPanelPositions then UpdateUIPanelPositions(frame) end
    end
end

local function apply()
    if InCombatLockdown() then return end
    local frame = _G.MacroFrame
    if not frame or frame:IsForbidden() then return end
    local db = A.Settings()
    if savedLayout and savedLayout.frame ~= frame then savedLayout = nil end
    if not db.enabled then
        if styleActive then restoreAppearance() end
        if savedLayout then
            local layout = savedLayout
            savedLayout = nil
            resize(layout, layout.width, layout.height, false, 0)
        end
        return
    end
    if not frame:IsShown() then return end
    local scroll = _G.MacroFrameScrollFrame
    local edit = _G.MacroFrameText
    if not (scroll and edit and scroll:GetScrollChild() == edit) then return end
    local layout = savedLayout or record(frame, scroll, edit)
    -- Frame dimensions use its effective scale; the available screen uses UIParent's units.
    local rootUnits = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
    local width = math.max(layout.width, math.min(db.width, math.floor((UIParent:GetWidth() - 32) * rootUnits)))
    local availableHeight = math.floor((UIParent:GetHeight() - 80) * rootUnits)
    local extra = 0
    if layout.rowHeight then
        local room = math.max(0, availableHeight - layout.height)
        extra = math.min(2, math.floor(room / layout.rowHeight)) * layout.rowHeight
    end
    local height = math.max(layout.height + extra, math.min(db.height, availableHeight))
    if width == frame:GetWidth() and height == frame:GetHeight() and extra == layout.editorOffset then
        if savedLayout then resizeMacroIcons(layout, width - layout.width, extra) end
    else
        savedLayout = layout
        resize(layout, width, height, true, extra)
    end
    applyAppearance(frame, db)
end

function A.QueueLayout()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = nil
        apply()
    end)
end

local function watchMacroFrame()
    local frame = _G.MacroFrame
    if frame and frame ~= hookedFrame and not frame:IsForbidden() then
        hookedFrame = frame
        frame:HookScript("OnShow", A.QueueLayout)
    end
    A.QueueLayout()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:SetScript("OnEvent", function(_, event, loaded)
    if event == "ADDON_LOADED" then
        if loaded == addonName or loaded == "Blizzard_MacroUI" then
            watchMacroFrame()
        elseif hookedFrame and loaded == "EllesmereUIBlizzardSkin" then
            A.QueueLayout()
        end
    elseif event == "PLAYER_LOGIN" then
        watchMacroFrame()
    elseif hookedFrame then
        A.QueueLayout()
    end
end)
