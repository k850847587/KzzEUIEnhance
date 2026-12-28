local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.37
2026-12-28

• 新增可交任务问号。任务完成后，在对应友方 NPC 姓名板上方显示黄色大问号，交付后自动消失。
• 在「易用性 → 姓名板」调整问号大小、水平和垂直偏移。选中友方 NPC 可预览 10 秒，也可一键恢复默认位置和大小。
• 默认开启。请启用友方 NPC 姓名板和 QuestieDB，区域切换及姓名板重新出现时自动更新。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.37
December 28, 2026

• A large yellow question mark appears above friendly NPCs who accept your completed quests. It disappears when you turn them in.
• Under Convenience > Nameplates, adjust marker size and X/Y offsets. Target a friendly NPC for a 10-second preview or reset the size and position to defaults.
• Enabled by default. Enable friendly NPC nameplates and QuestieDB for automatic markers. Markers refresh when changing zones and when nameplates reappear.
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
