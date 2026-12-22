local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.29

「易用性」新增「姓名板」页，可调整所有、敌方、友方、友方 NPC 和屏幕外姓名板，并保留已有的显示距离设置。
「单位框体增强 > 德鲁伊法力条」在猎豹、熊和巨熊形态自动显示。支持 EUI 材质、颜色、长度和厚度。长度默认随玩家框体，调整设置时会短暂预览。原有偏移和文字设置继续生效。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.29

The Nameplates page under Convenience groups the game's always-show, enemy, friendly player, friendly NPC and offscreen controls with the existing nameplate distance setting.
The Druid Mana Bar appears automatically in Cat, Bear and Dire Bear Form. It supports EUI textures, color, length and thickness. Its length matches the player frame by default, and changes briefly preview the bar. Existing offsets and text settings carry over.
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
