local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.41
2027-01-01

• 聊天快捷条新增密语记录，支持角色和战网密语。左键查看记录，右键调整提示音、窗口大小和透明度。窗口颜色跟随 EUI 强调色。
• 启用互助切位面后，聊天条默认显示「位面」并隐藏原悬浮按钮。关闭入口后恢复原插件的显示设置。
• 「频道选择」可单独开关和排序密语、喊话、位面和 K。统一文字间距，默认末尾顺序为宏、喊话、密语、位面、K，保留已有自定义顺序。
• 战场内按当前天赋识别治疗，自动切换团队框体和图腾增益的治疗位置。战场外仍按职责切换。
• 友方 NPC 姓名板用蓝色叹号和问号标记可重复任务，普通任务用黄色，交任务优先。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.41
January 1, 2027

• The chat bar now stores character and Battle.net whispers. Left-click Whisper to view history or right-click to adjust sounds, scale and opacity. The windows follow the EUI accent color.
• When HuZhuLayer is loaded, Layer replaces its floating button by default. Turning off the shortcut restores the original visibility setting.
• Toggle and reorder Whisper, Send, Layer and K in Channel Selection. Spacing now follows text width. The default order ends with Macros, Send, Whisper, Layer and K. Existing custom orders are preserved.
• In battlegrounds, healer raid frame and totem positions follow your active talents. Elsewhere they follow your assigned role.
• Friendly NPC nameplates use blue quest markers for repeatable quests and yellow for regular quests. Turn-ins take priority.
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
