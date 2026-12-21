local _,A=...
if not A.engine or A.shared then return end
local K=A.engine
local M = { artwork = {} }
K.CharacterTabs = M

local tabHeight, maxWidth, inset, gap = 32, 84, 12, 1
local layoutKey = "character-mode-tabs"

local function capture(frame)
    local points = {}
    for index = 1, frame:GetNumPoints() do
        points[index] = {frame:GetPoint(index)}
    end
    return {points = points, width = frame:GetWidth(), height = frame:GetHeight()}
end

local function restore(frame, geometry)
    frame:ClearAllPoints()
    frame:SetSize(geometry.width, geometry.height)
    for _, point in ipairs(geometry.points) do
        frame:SetPoint(unpack(point, 1, 5))
    end
end

function M:Paint(tab, hovering)
    local visual = self.artwork[tab]
    if not self.original or not visual then return end
    local selected = (self.host.selectedTab or 1) == tab:GetID()
    visual.underline:SetShown(selected)
    local brightness = selected and 1 or .76
    visual.label:SetTextColor(brightness, brightness, brightness)
    if hovering or (hovering == nil and K.IsMouseOver(tab)) then
        visual.background:SetColorTexture(.16, .15, .15, 1)
    else
        visual.background:SetColorTexture(.068, .056, .052, 1)
    end
end

function M:CreateArtwork(tab)
    local visual = CreateFrame("Frame", nil, tab)
    visual:SetAllPoints(tab)
    visual:EnableMouse(false)
    visual:SetIgnoreParentAlpha(true)

    visual.background = visual:CreateTexture(nil, "BACKGROUND")
    visual.background:SetAllPoints()
    visual.label = visual:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    visual.label:SetFont(GameFontNormal:GetFont(), 15, "OUTLINE")
    visual.label:SetPoint("LEFT", 3, 0)
    visual.label:SetPoint("RIGHT", -3, 0)
    visual.label:SetJustifyH("CENTER")
    visual.label:SetWordWrap(false)
    visual.label:SetText(tab.tooltipText)

    local _, class = UnitClass("player")
    local color = RAID_CLASS_COLORS[class] or NORMAL_FONT_COLOR
    visual.underline = visual:CreateTexture(nil, "OVERLAY")
    visual.underline:SetPoint("BOTTOMLEFT")
    visual.underline:SetPoint("BOTTOMRIGHT")
    visual.underline:SetHeight(2)
    visual.underline:SetColorTexture(color.r, color.g, color.b, 1)

    tab:HookScript("OnEnter", function() M:Paint(tab, true) end)
    tab:HookScript("OnLeave", function() M:Paint(tab, false) end)
    self.artwork[tab] = visual
    return visual
end

local function setIndicatorOrientation(indicators, vertical)
    if not indicators then return end
    indicators.isVertical = vertical
    if indicators:IsShown() then indicators:UpdateTabVisibility() end
end

function M:Enabled()
    return not K:EllesmereActive() and K.db.characterPanel.bottomTabs
end

function M:Layout()
    local host = self.host
    if not self:Enabled() or not host or not host:IsShown() then return end
    local row = host.ModeTabs
    local count = 0
    for _, tab in ipairs(row.Tabs) do
        if tab:IsShown() then count = count + 1 end
    end
    if count == 0 then return end
    if not self.original then
        self.original = {geometry = capture(row), vertical = host.TabIndicators and host.TabIndicators.isVertical, tabs = {}}
        for _, tab in ipairs(row.Tabs) do
            self.original.tabs[tab] = {geometry = capture(tab), alpha = tab:GetAlpha()}
        end
    end

    local width = math.max(1, math.min(maxWidth, math.floor((host:GetWidth() - 2 * inset) / count) - gap))
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", host, "BOTTOMLEFT", inset, 0)
    row:SetSize(count * (width + gap) - gap, tabHeight)
    local offset = 0
    for _, tab in ipairs(row.Tabs) do
        if tab:IsShown() then
            local visual = self.artwork[tab] or self:CreateArtwork(tab)
            tab:ClearAllPoints()
            tab:SetPoint("TOPLEFT", row, "TOPLEFT", offset, 0)
            tab:SetSize(width, tabHeight)
            -- Keep the native controls visible for gamepad, mouse and HelpTip anchors.
            tab:SetAlpha(0)
            visual:Show()
            self:Paint(tab)
            offset = offset + width + gap
        end
    end
    setIndicatorOrientation(host.TabIndicators, false)
end

function M:QueueLayout()
    if self.queued or not self:Enabled() or not self.host:IsShown() then return end
    self.queued = true
    -- Apply after native layout and any skin hooks have finished.
    K:After(layoutKey, 0, function()
        self.queued = nil
        self:Layout()
    end)
end

function M:Bind()
    local host = CharacterFrame
    if self.host == host or not (host and host.ModeTabs and host.ModeTabs.Tabs and host.UpdateTabLayout) then return end
    self.host = host
    host:HookScript("OnShow", function() M:QueueLayout() end)
    host:HookScript("OnSizeChanged", function() M:QueueLayout() end)
    host:HookScript("OnHide", function()
        if M.queued then K:CancelAfter(layoutKey); M.queued = nil end
    end)
    for _, tab in ipairs(host.ModeTabs.Tabs) do
        tab:HookScript("OnShow", function() M:QueueLayout() end)
        tab:HookScript("OnHide", function() M:QueueLayout() end)
    end
    hooksecurefunc(host, "UpdateTabLayout", function() M:QueueLayout() end)
    hooksecurefunc(host, "SetSelectedModeTabByFrame", function()
        if not M.original or not host:IsShown() then return end
        for _, tab in ipairs(host.ModeTabs.Tabs) do M:Paint(tab) end
    end)
end

function M:Restore()
    if not self.original then return end
    local original, row = self.original, self.host.ModeTabs
    self.original = nil
    restore(row, original.geometry)
    for tab, state in pairs(original.tabs) do
        if self.artwork[tab] then self.artwork[tab]:Hide() end
        tab:SetAlpha(state.alpha)
        restore(tab, state.geometry)
    end
    self.host:UpdateTabLayout()
    setIndicatorOrientation(self.host.TabIndicators, original.vertical)
end

function M:Apply()
    if not self:Enabled() then
        if self.events then self.events:UnregisterAllEvents() end
        K:CancelAfter(layoutKey)
        self.queued = nil
        self:Restore()
        return
    end
    if not self.events then
        self.events = CreateFrame("Frame")
        self.events:SetScript("OnEvent", function(_, _, name)
            if name == "Blizzard_UIPanels_Game" or name == "TinyInspect-Remake" or name == "NDui" then
                M:Bind()
                if M.host then M:QueueLayout() end
            end
        end)
    end
    self.events:RegisterEvent("ADDON_LOADED")
    self:Bind()
    self:Layout()
end

K:RegisterModule("CharacterTabs",function()
    K:On("ADDON_LOADED",M,function(_,name) if name=="EllesmereUI" then M:Apply() end end)
end,function() M:Apply() end)
