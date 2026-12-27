local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.35
2026-12-27

• 角色、观察和自身对比面板的专精图标固定为 18 像素。调整装备列表字号时，图标大小保持一致。
• 头部、颈部、肩部等装备部位文字跟随 EUI 强调色，修改主题颜色后即时更新。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.35
December 27, 2026

• Spec icons stay at 18 pixels in the character, inspect and self-comparison panels across all equipment font sizes.
• Equipment slot labels such as Head, Neck and Shoulders now follow the live EUI accent color.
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
