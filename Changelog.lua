local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.39
2026-12-30

• 友方 NPC 姓名板上方可放大任务图标，优先显示可交任务问号，可接任务显示叹号，可屏蔽低等级叹号。在「易用性 → 姓名板」点竖三点调整大小、位置或预览。
• 修复切换天赋后次要属性与数据条错位的问题。属性行数变化时自动按原位置和增长方向对齐。
• 「团队框体增强」新增独立治疗位置，可在 EUI 编辑模式拖动保存。职责为治疗时启用，切回坦克、输出或未分配时恢复原位。战斗中变更职责会在脱战后生效。
• 增强的编辑框改用图标同款半透明薄荷绿，标题加上「KZZ EUI增强：」前缀，宽度不足时自动换行。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.39
December 30, 2026

• Enlarge quest markers above friendly NPC nameplates. Question marks for turn-ins take priority over exclamation marks for new quests. You can hide low-level quest offers. Use the three dots in Convenience > Nameplates to resize, move or preview markers.
• Secondary stats realign with the data bar after talent changes, respecting the saved position and growth direction.
• Raid Frame Enhancements lets you save a separate position in EUI Unlock Mode for the assigned healer role. Tanks, damage dealers and unassigned players use the original position. Combat changes apply after combat.
• Enhancement movers use a translucent mint background matching the addon icon. Their labels start with “KZZ EUI Enhancements: ” and wrap when space is limited.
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
