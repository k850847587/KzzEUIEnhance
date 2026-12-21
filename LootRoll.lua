local _,A=...
if not A.engine or A.shared then return end
local K=A.engine
local R={entries={},byID={},pending={}}
K.LootRoll=R
local results=K.LootRollResults

local function result(ok,...) if ok then return ... end end
local function call(fn,...)
    if type(fn)=="function" then return result(pcall(fn,...)) end
end
local function number(value)
    if K.Plain(value) and type(value)=="number" and value==value and math.abs(value)<math.huge then return value end
end
local function text(value)
    if K.Plain(value) and type(value)=="string" and value~="" then return value end
end
local function flag(value)
    if not K.Plain(value) then return end
    if type(value)=="boolean" then return value end
    if value==1 then return true end
    if value==0 then return false end
end
local function list(value)
    if K.Plain(value) and type(value)=="table" and (not canaccesstable or canaccesstable(value)) then return value end
end
local function keyFor(link)
    if not text(link) then return end
    local key=link:match("|H(item:%d+[^|]*)|h") or link:match("^(item:%d+[%d:%-]*)$")
    if key then return (key:gsub(":[0:]*$","")) end
end

local function readItem(entry)
    local icon,name,_,quality=call(GetLootRollItemInfo,entry.id)
    local key=keyFor(call(GetLootRollItemLink,entry.id))
    if not key or not text(name) or not (number(icon) or text(icon)) then return end
    entry.icon,entry.name,entry.quality=icon,name,number(quality) or 1
    entry.key,entry.itemKey=key,key:match("^item:%d+")
    return true
end

local function current(info,now)
    local start,span=number(info.startTime),number(info.duration)
    return not (now and start and span and span>0 and now>=start+span+1)
end

local states=Enum and Enum.EncounterLootDropRollState or {}
local voteFields={
    [states.NeedMainSpec or 0]="need",[states.NeedOffSpec or 1]="need",
    [states.Greed or 3]="greed",[states.Transmog or 2]="transmog",
    [states.Pass or 5]="pass",[states.NoRoll or 4]="waiting",
}

local resultOrder={need=1,greed=2,transmog=3,disenchant=4,pass=5,waiting=6}
local function finalResult(entry,drop,rolls)
    local winner=list(drop.winner)
    local winnerName=winner and text(winner.playerName)
    local allPassed=flag(drop.allPassed)==true
    local final=winner~=nil or allPassed
    local rows={}
    for _,info in ipairs(rolls) do
        if list(info) then
            local name=text(info.playerName)
            local choice=voteFields[number(info.state)]
            local won=flag(info.isWinner)==true or (winnerName and winnerName==name)
            if won then final=true;winnerName=winnerName or name end
            if name and choice then
                local points=number(info.roll)
                rows[#rows+1]={name=name,choice=choice,roll=points and points>0 and points or nil,
                    class=text(info.playerClass) or text(info.classFilename),winner=won}
            end
        end
    end
    if not final then return end
    table.sort(rows,function(a,b)
        local aWon,bWon=a.winner==true,b.winner==true
        if aWon~=bWon then return aWon end
        if a.choice~=b.choice then return resultOrder[a.choice]<resultOrder[b.choice] end
        if a.roll~=b.roll then return (a.roll or 0)>(b.roll or 0) end
        return a.name<b.name
    end)
    return {name=entry.name,icon=entry.icon,quality=entry.quality,winner=winnerName,allPassed=allPassed,rows=rows}
end

local function matchScore(entry,candidate,now)
    if candidate.item~=entry.itemKey then return end
    local exact=candidate.key==entry.key
    if not exact and entry.key~=entry.itemKey and candidate.key~=candidate.item then return end
    local drop=candidate.drop
    local difference=entry.historyStart and candidate.start and math.abs(entry.historyStart-candidate.start)
    if difference and difference>6 then return end
    if not difference and (not current(drop,now) or list(drop.winner) or flag(drop.allPassed)==true) then return end
    return (exact and 20 or 10)-(difference or 0)
end

function R:RefreshResults()
    local api=C_LootHistory
    if not self.active then return end
    local tracked={}
    local localNow=GetTime()
    for _,entry in ipairs(self.entries) do if entry.key then tracked[#tracked+1]=entry end end
    for i=#self.pending,1,-1 do
        local entry=self.pending[i]
        if localNow>=entry.retainUntil then table.remove(self.pending,i)
        else tracked[#tracked+1]=entry end
    end
    if #tracked==0 or not api then return end
    local encounters=list(call(api.GetAllEncounterInfos))
    if not encounters then return end
    local now=number(call(api.GetLootHistoryTime))
    local candidates,matched,claims={},{},{}
    local wanted={}
    for _,entry in ipairs(tracked) do
        if entry.historyKey then matched[entry.historyKey]=entry end
        wanted[entry.itemKey]=true
    end
    for _,encounter in ipairs(encounters) do
        local id=list(encounter) and number(encounter.encounterID)
        local drops=id and list(call(api.GetSortedDropsForEncounter,id))
        for _,drop in ipairs(drops or {}) do
            local key=list(drop) and keyFor(drop.itemHyperlink)
            local item=key and key:match("^item:%d+")
            local index=key and (number(drop.lootListKey) or number(drop.lootListID))
            if index and wanted[item] then
                local identity=id..":"..index
                candidates[identity]={drop=drop,key=key,item=item,start=number(drop.startTime)}
            end
        end
    end
    local proposed={}
    for _,entry in ipairs(tracked) do
        if not entry.historyKey then
            local best,bestScore,tie
            for identity,candidate in pairs(candidates) do
                local score=not matched[identity] and matchScore(entry,candidate,now)
                if score and (not bestScore or score>bestScore+.05) then
                    best,bestScore,tie=identity,score,false
                elseif score and bestScore and math.abs(score-bestScore)<=.05 then tie=true end
            end
            if best and not tie then
                proposed[entry]=best
                claims[best]=(claims[best] or 0)+1
            end
        end
    end
    for _,entry in ipairs(tracked) do
        if not entry.historyKey and proposed[entry] and claims[proposed[entry]]==1 then
            entry.historyKey=proposed[entry]
        end
        local candidate=entry.historyKey and candidates[entry.historyKey]
        if candidate then
            local drop=candidate.drop
            local rolls=list(drop.rollInfos) or {}
            if not entry.completed then
                local final=finalResult(entry,drop,rolls)
                if final then
                    entry.completed=true
                    if self.byID[entry.id]==entry then self:Remove(entry.id) end
                    results:Push(final)
                end
            end
        end
    end
end

function R:QueueResults()
    if not self.active or (#self.entries==0 and #self.pending==0) then return end
    K:After("loot-roll-results",.08,function() R:RefreshResults() end)
end

function R:Add(id,rollTime)
    id=number(id)
    if not id or id<=0 or self.byID[id] then return end
    local left=number(call(GetLootRollTimeLeft,id))
    local full=number(rollTime) or number(call(C_Loot and C_Loot.GetLootRollDuration,id))
    local ms=full or left
    if not ms or ms<=0 then return end
    local remaining=math.min(ms,left and left>0 and left or ms)/1000
    local duration=ms/1000
    local historyNow=number(call(C_LootHistory and C_LootHistory.GetLootHistoryTime))
    local entry={id=id,deadline=GetTime()+remaining,
        historyStart=historyNow and historyNow-(duration-remaining)}
    self.byID[id]=entry;self.entries[#self.entries+1]=entry
    readItem(entry)
end

function R:Remove(id)
    local entry=self.byID[id]
    if not entry then return end
    if entry.key and not entry.completed then
        entry.retainUntil=math.max(GetTime(),entry.deadline)+8
        self.pending[#self.pending+1]=entry
    end
    for i,entry in ipairs(self.entries) do
        if entry.id==id then table.remove(self.entries,i);break end
    end
    self.byID[id]=nil
end

function R:ScheduleCheck()
    local nextCheck
    local now=GetTime()
    for _,entry in ipairs(self.entries) do
        local check=entry.key and entry.deadline or math.min(entry.deadline,now+.35)
        nextCheck=math.min(nextCheck or check,check)
    end
    for _,entry in ipairs(self.pending) do
        nextCheck=math.min(nextCheck or entry.retainUntil,entry.retainUntil)
    end
    if not nextCheck then K:CancelAfter("loot-roll-data");return end
    K:After("loot-roll-data",math.max(0,nextCheck-now),function()
        local currentTime=GetTime()
        for i=#R.entries,1,-1 do
            local entry=R.entries[i]
            if not entry.key then readItem(entry) end
            if entry.deadline<=currentTime then R:Remove(entry.id) end
        end
        R:RefreshResults()
        R:ScheduleCheck()
    end)
end

function R:Rehydrate()
    local ids=list(call(GetActiveLootRollIDs or (C_Loot and C_Loot.GetActiveLootRollIDs)))
    for _,id in ipairs(ids or {}) do self:Add(id) end
    self:QueueResults()
    self:ScheduleCheck()
end

local function start(self,id,duration)
    self:Add(id,duration)
    self:QueueResults()
    self:ScheduleCheck()
end

local function finished(self,id)
    id=number(id)
    if id then self:Remove(id) end
    self:QueueResults()
    self:ScheduleCheck()
end

local function clear(self)
    for i=#self.entries,1,-1 do self:Remove(self.entries[i].id) end
    self:QueueResults()
    self:ScheduleCheck()
end

local events={
    START_LOOT_ROLL=start,CANCEL_LOOT_ROLL=finished,CANCEL_ALL_LOOT_ROLLS=clear,
    MAIN_SPEC_NEED_ROLL=finished,LOOT_HISTORY_UPDATE_ENCOUNTER=R.QueueResults,LOOT_HISTORY_UPDATE_DROP=R.QueueResults,
    LOOT_HISTORY_CLEAR_HISTORY=R.QueueResults,PLAYER_ENTERING_WORLD=R.Rehydrate,
}
function R:Apply()
    local enabled=K.db.lootRoll.results==true
    if enabled==self.active then return end
    self.active=enabled
    if enabled then
        if not self.events then
            self.events=CreateFrame("Frame")
            self.events:SetScript("OnEvent",function(_,event,...) events[event](R,...) end)
        end
        for event in pairs(events) do call(self.events.RegisterEvent,self.events,event) end
        self:Rehydrate()
    else
        if self.events then self.events:UnregisterAllEvents() end
        K:CancelAfter("loot-roll-results")
        K:CancelAfter("loot-roll-data")
        self.entries,self.byID,self.pending={},{},{}
        results:Clear()
    end
end

K:RegisterModule("LootRoll",nil,function() R:Apply() end)
