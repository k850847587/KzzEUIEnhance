local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.28

「单位框体增强」的德鲁伊法力条在猎豹、熊和巨熊形态显示，宽度随 EUI 玩家框体，支持设置文字格式和大小。原有开关、偏移及位置预览继续可用。
「次要属性显示增强」新增向上和向下增长，方向保存在 EUI 的原生布局中。
「易用性 > 游戏设置」新增姓名板显示距离，可查看和调整客户端当前的码数。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.28

The Druid Mana Bar in Unit Frame Enhancements shows mana in Cat, Bear and Dire Bear Form. It matches the EUI player frame width and offers text format and size controls. The existing toggle, offsets and placement preview carry over.
Secondary Stat Enhancements adds upward and downward growth. The direction is saved in the native EUI layout.
Game Settings under Convenience adds a nameplate distance slider that reads and adjusts the client's active distance in yards.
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
