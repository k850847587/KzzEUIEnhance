local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.39
2026-12-28

• 修复切换天赋后次要属性列表与下方数据条错位的问题。属性行数变化时，按原来的位置和增长方向重新对齐，无需重载界面。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.39
December 28, 2026

• Fixed the gap between secondary stats and the data bar after switching talents. When the number of rows changes, the list realigns using your saved position and growth direction without a UI reload.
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
