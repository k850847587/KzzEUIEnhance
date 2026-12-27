local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.33
2026-12-27

• 次要属性自动方案按当前角色的专精保存，切换天赋时自动应用。猫德、熊德、奶德、鸟德分别记录，变形时沿用当前方案。
• 首次识别新专精时沿用原天赋栏的勾选记录。猫德与熊德可以分别修改，手动方案继续按类别保存。
• 自己和观察对象的装备列表使用现代边框，专精图标缩放 30%。观察数据不足时，野性天赋保留通用名称。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.33
December 27, 2026

• Automatic secondary stat selections are now saved per character and spec. Cat, Bear, Restoration and Balance have separate selections. Shapeshifting keeps the active selection.
• Each spec starts with a copy of its previous talent slot settings when available. Manual profiles still use the selected category.
• Player and inspect equipment panels use modern spec icon borders and 30% icon zoom. Incomplete inspect data keeps the generic Feral label.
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
