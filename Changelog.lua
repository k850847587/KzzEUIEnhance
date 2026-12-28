local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.38
2026-12-28

• 「可交任务问号」改为「任务图标放大」。可接任务显示叹号，可交任务优先显示问号。
• 在「易用性 → 姓名板」点击开关旁的竖三点，可调整大小和位置、预览或重置图标。
• 新增「屏蔽低等级可接任务」，默认关闭。开启后隐藏低等级叹号，保留交任务问号。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.38
December 28, 2026

• Quest turn-in markers is now Larger quest markers. Available quests show an exclamation mark. Turn-ins take priority and show a question mark.
• Open the three-dot menu under Convenience > Nameplates to adjust size and offsets, preview or reset the markers.
• Added an option to hide low-level quest offers. It defaults to off and keeps all turn-in markers visible.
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
