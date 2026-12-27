local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.34
2026-12-27

• 角色、观察和自身对比面板的专精图标放大 4 像素，保留 30% 缩放，现代边框颜色跟随 EUI 强调色。
• 增加标题区间距，窄面板优先保留专精图标和天赋名称。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.34
December 27, 2026

• Enlarged the specialization icons by 4 pixels in the character, inspect and self-comparison panels. The modern border follows the live EUI accent color, and icon zoom remains at 30%.
• Added header spacing and prioritized the spec icon and name in narrow panels.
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
