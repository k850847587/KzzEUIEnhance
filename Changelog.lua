local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.40
2026-12-31

• 同时启用 KZZ 打本工具箱和「治疗职责独立团队框体位置」后，可在「团队框体增强」中开启「治疗职责独立图腾增益位置」。
• 在 EUI 解锁模式拖动「治疗图腾增益」并保存。编辑时只预览一个法力之泉图腾。
• 职责为治疗时使用独立位置，切回其他职责后恢复打本工具箱原位置。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.40
December 31, 2026

• With KZZ Raid Toolbox and the separate healer raid frame position enabled, you can now set a healer-only position for Totem Buffs under Raid Frame Enhancements.
• Drag Healer Totem Buffs in EUI Unlock Mode and save. The preview shows a single Mana Spring Totem.
• The separate position follows your assigned healer role. Switching to another role restores the original Raid Toolbox position.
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
