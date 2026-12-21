local addonName, K = ...
if not EllesmereUI.IS_FOREVER or K.engine then return end
K.engine=_G.KzzToolbox or {}
K.shared=_G.KzzToolbox~=nil
if K.shared then return end
K=K.engine
K.name, K.version = addonName, "1.0.23"
K.icon = "Interface\\AddOns\\KzzEUIEnhance\\Media\\KzzEUIIcon"
-- Current KZZ layout is the zero point for the user-facing bar offsets.
K.chatOrigin = {x=0, y=28}
K.modules, K.listeners, K.signals = {}, {}, {}
K.defaults = {
    schema = 4,
    minimap = {shown = true, angle = 215},
    chat = {
        enabled = true, quickBar = true, altArrows = true,
        tab = true, sticky = true, autoBigfoot = false,
        barX = 0, barY = 0, barPosition = "TOP", buttonSize = 24,
        barFontSize = 19, barSpacing = 0, quickOrder = {},
        tabChannels = {SAY=true, YELL=false, PARTY=true, RAID=true, GUILD=true, INSTANCE_CHAT=true},
        quickChannels = {},
        stickyChannels = {SAY=true,YELL=false,PARTY=true,RAID=true,GUILD=true,
            OFFICER=true,INSTANCE_CHAT=true,WHISPER=true,BN_WHISPER=true,CHANNEL=true},
    },
    whispers = {enabled=true,sound=false,scale=100,listTransparency=8,recordTransparency=8,characters={},window={}},
    shout = {message="MLD 来DPS/N 清全任务",
        channels={GENERAL=true,TRADE=true,LFG=true,WORLD=true}},
    action = {cooldowns = true, combatPage = true, petTaunt = true, rangeColor = true},
    talentSwitch = {enabled=false,size=40,point="CENTER",relative="CENTER",x=-220,y=-100,
        defaultSets={"野性战斗","恢复"},characters={}},
    quest = {bestPrice = true, autoCollapseZones = false, nativeQuestLinks = true, zoneRestore = {},
        completionVoice = true},
    stats = {enabled = false, mode = "auto", fontSize = 18, bold = false, spacing = 2,
        fields = {ilvl=true,crit=true,haste=true,hit=true,ap=true,expertise=true,arp=true,
            spell=true,heal=true,spirit=true,regen=true},
        point = "TOPLEFT", relative = "CENTER", x = -430, y = -170},
    characterPanel = {durability=true,itemLevel=true,bottomTabs=true},
    equipmentPanel = {enabled=true,width=265,fontSize=14,enchants=true,sources=true,unknown={}},
    shortcuts = {enabled=false,meeting=true,journal=true,fontSize=14,spacing=4,
        point="TOP",relative="TOP",x=0,y=-14},
    experience = {enabled=false,announce=true,
        icons={enabled=true,size=40,spacing=2,growth="LEFT",
            point="RIGHT",relative="CENTER",x=-236.8694458007813,y=465.2272338867188},
        bars={enabled=true,width=200,height=30,spacing=2,growth="UP",direction="RIGHT",
            point="BOTTOM",relative="CENTER",x=-2.0030517578125,y=246.3853149414063,
            colors={camp={1,.5137255191802979,.4941176474094391,1},
                sleep={.3,.72,.86,1}}}},
    legacyPointsReminder = {enabled=true},
    gatheringTracking = {enabled=true},
    professionCooldowns = {arcanite=true,saltShaker=true},
    lootRoll = {results=true,resultDuration=3,width=370,fontSize=14,backgroundTransparency=0},
    lootRollResults = {point="CENTER",relative="CENTER",x=0,y=145},
    itemHints = {lootSparkles=false,knownRecipes=false,sparklesMigrated=false},
    cvars = {values = {}, autoEase = false, minimapZoomOut = true,
        game={enabled=true,smartApply=true,notifyOnApply=false,disableAddonProfiler=true,
            notifyAddonProfiler=false,repairDeathRecap=true,migrated=false}},
    latency = {managed = false, dynamic = false, manual = 400, classes = {}},
    errors = {enabled = true, locals = false, blizzardPopup = false, records = {}},
    window = {},
    editor = {selected="stats",step=1},
}

function K.Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = K.Copy(item) end
    return copy
end
function K.Merge(target, defaults)
    for key, value in pairs(defaults) do
        if target[key] == nil then target[key] = K.Copy(value)
        elseif type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            K.Merge(target[key], value)
        end
    end
    return target
end
function K.Plain(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then return false end
    end
    return true
end
function K.IsMouseOver(frame)
    -- Forever exposes this on the region; the old global helper is unavailable.
    if not frame or not K.Plain(frame) or type(frame.IsMouseOver)~="function" then return false end
    local ok,over=pcall(frame.IsMouseOver,frame)
    return ok and K.Plain(over) and over==true
end
function K.Number(value, fallback)
    if not K.Plain(value) then return fallback end
    return tonumber(value) or fallback
end
function K.Clamp(value, lo, hi)
    return math.max(lo, math.min(hi, K.Number(value, lo)))
end
function K.Text(value, fallback)
    if not K.Plain(value) then return fallback or "<受限信息>" end
    local ok, text = pcall(tostring, value)
    if ok and K.Plain(text) and type(text)=="string" then return text end
    return fallback or "<无法读取>"
end
function K:Print(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff62c9ffKZZ Ellesmere 增强|r  " .. K.Text(text)) end
end
function K:On(event, owner, callback)
    if not self.listeners[event] then
        self.listeners[event] = {}
        local ok = pcall(self.frame.RegisterEvent, self.frame, event)
        if not ok then self.listeners[event] = nil; return false end
    end
    self.listeners[event][owner] = callback
    return true
end
function K:Signal(event, ...)
    for _, callback in pairs(self.signals[event] or {}) do callback(...) end
end
function K:Subscribe(event, owner, callback)
    self.signals[event] = self.signals[event] or {}
    self.signals[event][owner] = callback
end
function K:RegisterModule(name, init, apply)
    self.modules[#self.modules + 1] = {name=name, init=init, apply=apply}
end
function K:Apply()
    for _, module in ipairs(self.modules) do if module.apply then module.apply() end end
    self:Signal("SETTINGS")
end
local jobs,jobTimers = {},{}
function K:CancelAfter(key)
    jobs[key]=(jobs[key] or 0)+1
    if jobTimers[key] then jobTimers[key]:Cancel();jobTimers[key]=nil end
end
function K:After(key, seconds, callback)
    if jobTimers[key] then jobTimers[key]:Cancel();jobTimers[key]=nil end
    local generation = (jobs[key] or 0) + 1
    jobs[key] = generation
    local function run()
        if jobs[key] == generation then jobTimers[key]=nil;callback() end
    end
    if C_Timer.NewTimer then jobTimers[key]=C_Timer.NewTimer(seconds or 0,run)
    else C_Timer.After(seconds or 0,run) end
end
function K:Open(page)
    if self.UI then self.UI:Open(page) end
end
function K:EllesmereActive()
    return type(_G.EllesmereUI)=="table" and not _G.EUI_CLIENT_BLOCKED
end
function K:CanConfigure()
    return not InCombatLockdown()
end

K.frame = CreateFrame("Frame")
K.frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" and ... == addonName and not K.db then
        KzzEUIEnhanceDB = type(KzzEUIEnhanceDB) == "table" and KzzEUIEnhanceDB or {}
        local previousSchema=K.Number(KzzEUIEnhanceDB.schema,0)
        local previousChat=type(KzzEUIEnhanceDB.chat)=="table" and KzzEUIEnhanceDB.chat
        local previousX=previousChat and K.Number(previousChat.barX,0)
        local previousY=previousChat and K.Number(previousChat.barY,4)
        local quest=KzzEUIEnhanceDB.quest
        if type(quest)=="table" and quest.completionVoice==nil and quest.completionSound~=nil then
            local previousVoice=quest.completionSound
            quest.completionVoice=previousVoice=="work" or previousVoice=="quest" or previousVoice=="bingo"
        end
        K.db = K.Merge(KzzEUIEnhanceDB, K.defaults)
        K.db.quest.completionSound=nil
        K.db.quest.completionCooldown=nil
        K.db.whispers.flash = nil
        K.db.characterPanel.rightTabs = nil
        K.db.shout.loop = nil
        K.db.shout.interval = nil
        if previousChat and previousSchema<4 then
            -- Convert the old anchor offsets once, preserving the visible position.
            K.db.chat.barX=previousX-K.chatOrigin.x
            K.db.chat.barY=previousY-K.chatOrigin.y
        end
        -- These options were removed together with the additional-ease section.
        for _, key in ipairs({"auraSize", "customAuraSize", "fastLoot", "shamanBlue"}) do K.db.cvars[key] = nil end
        -- The status-text control and its login preset have both been retired.
        K.db.cvars.values.statusText = nil
        K.db.cvars.autoStatus = nil
        -- Countdown bars now always show remaining time.
        K.db.experience.bars.elapsed = nil
        K.db.experience.levelOnly = nil
        local sparkle=K.db.cvars.values.outlineModeShowLootEffectWhenDisabled
        if not K.db.itemHints.sparklesMigrated then
            if sparkle~=nil then K.db.itemHints.lootSparkles=tostring(sparkle)=="1" end
            K.db.itemHints.sparklesMigrated=true
        end
        K.db.cvars.values.outlineModeShowLootEffectWhenDisabled=nil
        K.db.schema = 4
        for _, module in ipairs(K.modules) do if module.init then module.init() end end
    end
    for _, callback in pairs(K.listeners[event] or {}) do callback(event, ...) end
    if event == "PLAYER_LOGIN" then
        K:After("startup", 0.5, function()
            K:Apply()
            K.ready = true
        end)
    end
end)
K.frame:RegisterEvent("ADDON_LOADED")
K.frame:RegisterEvent("PLAYER_LOGIN")

