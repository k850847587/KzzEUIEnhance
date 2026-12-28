local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.36
2026-12-28

• 新增「界面工具」，宏拓展、光环优化、数据条和次要属性显示增强集中在同一菜单，点击上方页签切换。
• 「属性面板」更名为「装备列表」，保留装备管理和未知附魔页签。
• 移除单位框体增强和德鲁伊法力条。
• 移除掷骰详情、结果浮窗、聊天快捷条骰子按钮和对应的布局编辑项。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.36
December 28, 2026

• Interface Tools now groups Macro Expansion, Auras, Data Bars and Secondary Stat Enhancements into four tabs.
• Renamed Character Panel to Equipment List. Equipment Manager and Unknown Enchants remain in the same section.
• Removed Unit Frame Enhancements and the druid mana bar.
• Removed Roll Details, its results window, the dice button on the chat shortcut bar and its layout editor entry.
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
