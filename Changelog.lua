local addon, A = ...

-- package.py receives these same two texts when releasing this version.
local changelog = {
    zhCN = [=[KZZ Ellesmere 增强 1.0.30
2026-12-26

• 友方姓名板和友方玩家名字可分别设置显示范围。点各自的三点菜单，选择野外、5人本、团队副本和战场。
• 专业提醒新增「潜心研究」。点出传承天赋后，技能冷却就绪时显示提醒。
• 角色和观察装备列表按天赋投入点数显示主天赋名称，修复专精一栏显示职业名或未识别的问题。
• 装备管理新增换装按钮，点数字切换对应套装，点「脱」将装备放入背包。战斗中自动隐藏，支持分场景显示和 EUI 解锁移动。
• 换装按钮默认白字，可调整字号、文字颜色和背景透明度。背景跟随 EUI 强调色，字体、阴影和轮廓跟随 EUI 全局设置。
]=],
    enUS = [=[KZZ Ellesmere Enhancements 1.0.30
December 26, 2026

• Friendly nameplates and friendly player names have separate three-dot menus for the open world, five-player dungeons, raids and battlegrounds.
• Profession Reminders now shows Dedicated Study when the legacy talent is learned and its cooldown is ready.
• Character and inspection equipment panels now use talent points to identify the primary talent tree, fixing missing or class-only labels.
• Click a number to equip the corresponding saved set or Off to move worn gear into your bags. The bar hides in combat, supports per-zone visibility and can be moved in EUI Unlock Mode.
• Equipment buttons default to white text. Adjust text size, text color and background transparency. The bar follows EUI's accent color, global font, shadow and outline.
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
