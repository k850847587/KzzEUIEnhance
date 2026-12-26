local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.31
2026-12-26

• 装备切换按钮的背景更紧凑，可单独调整背景大小，保留原有字号。
• 换装按钮组可固定左侧或右侧。增减套装时，数字始终从左到右排列，「脱」固定排在最后。
• 自己和观察对象的装备列表在主天赋名称前显示对应图标。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.31
December 26, 2026

• Equipment buttons now have a more compact background. Resize it independently of the current text size.
• Anchor the equipment bar to its left or right edge. Numbers always run from left to right with Off at the end, even when you add or remove sets.
• Character and inspection equipment lists now show the primary talent tree icon before its name.
]=],
}

function A.GetChangelog()
    local metadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local version = metadata and metadata(addon, "Version")
    return changelog[GetLocale()] or changelog.enUS, version or changelog.enUS:match("%d+%.%d+%.%d+")
end

function A.BuildChangelog(_, parent, y)
    local E = EllesmereUI
    local content, version = A.GetChangelog()
    y = E.BuildNoteRow(parent, y, A.L["已安装版本 %s"]:format(version), {banner = true, size = 14})
    for line in content:gmatch("[^\n]+") do
        y = E.BuildNoteRow(parent, y, line, {banner = true, maxLines = 3, size = 13})
    end
    return math.abs(y) + 12
end
