local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.32
2026-12-26

• 当前穿戴套装的数字和边框默认显示暴雪黄。可单独调整这两处的颜色，或一键恢复暴雪黄。背景继续使用 EUI 强调色。
• 次要属性改用 EUI 原生选项。点击「选择属性」打开 EUI 勾选面板，数值、排序、颜色和排版由 EUI 处理。
• 属性方案可按天赋自动切换，也可手动选择。关闭方案后恢复原来的 EUI 勾选项。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.32
December 26, 2026

• The equipped set number and border now use Blizzard yellow by default. Customize their shared color or reset it with one click. The background still follows the EUI accent color.
• Choose stats opens EUI’s native picker. EUI handles stat values, order, colors and layout.
• Switch stat selections by talent build or choose a profile manually. Turning profiles off restores your prior EUI selection.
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
