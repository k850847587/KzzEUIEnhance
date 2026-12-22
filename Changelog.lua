local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.27

新增独立的「更新日志」设置页，显示已安装版本和当前语言的更新内容。插件列表归入 KZZ 分类。
「单位框体增强」可在德鲁伊猎豹形态显示能量条，支持调整长度和相对玩家框体的位置，修改偏移时短暂预览。
「专业提醒」新增寻找矿脉和寻找草药提示，复用图标大小和解锁定位，只在确认学会专业且需要开启追踪时显示。
「次要属性显示增强」可按职业挑选属性，按天赋自动应用各自的选择。沿用已开启的 EUI 次要属性显示，保留 EUI 自己的手动配置。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.27

Added a Changelog settings page with the installed version and localized release notes. The addon is listed under KZZ.
Unit Frame Enhancements adds a Cat Form energy bar with adjustable length and offsets from the EUI player frame. Changing an offset briefly previews the bar.
Profession Reminders adds Find Minerals and Find Herbs reminders. They share the icon size and unlock placement and appear only for confirmed gathering professions with tracking that needs to be enabled.
Secondary Stat Enhancements lets you choose class-appropriate stats and apply each talent build's selection automatically. It uses the existing EUI display when enabled and preserves your manual EUI settings.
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
