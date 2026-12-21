-- Action Button Glow adapted from LibCustomGlow-1.0 (Benjamin Staneck),
-- containing work by Hendrick "nevcairiel" Leppkes. MIT license:
-- Licenses/LibCustomGlow-1.0.txt. Uses the same classic sprites as WA.
local _,A=...
if not A.engine or A.shared then return end
local K=A.engine
local G={}
K.ButtonGlow=G
local function scale(group,key,duration,x,y,delay)
    local animation=group:CreateAnimation("Scale")
    animation:SetChildKey(key);animation:SetOrder(1);animation:SetDuration(duration)
    animation:SetScale(x,y);if delay then animation:SetStartDelay(delay) end
end
local function alpha(group,key,duration,from,to,delay)
    local animation=group:CreateAnimation("Alpha")
    animation:SetChildKey(key);animation:SetOrder(1);animation:SetDuration(duration)
    animation:SetFromAlpha(from);animation:SetToAlpha(to)
    if delay then animation:SetStartDelay(delay) end
end
local function settled(frame)
    local w,h=frame:GetWidth(),frame:GetHeight()
    frame.spark:SetAlpha(0);frame.innerGlow:SetAlpha(0);frame.innerGlowOver:SetAlpha(0)
    frame.outerGlow:SetSize(w,h);frame.outerGlow:SetAlpha(1)
    frame.outerGlowOver:SetSize(w,h);frame.outerGlowOver:SetAlpha(0)
    frame.ants:SetSize(w*.85,h*.85);frame.ants:SetAlpha(1)
end
local function update(frame,elapsed)
    frame.age=frame.age+elapsed
    local index=math.floor(frame.age/.01)%22
    if index==frame.index then return end
    frame.index=index
    local x,y=(index%5)*48/256,math.floor(index/5)*48/256
    frame.ants:SetTexCoord(x,x+48/256,y,y+48/256)
end
local function create(owner)
    local frame=CreateFrame("Frame",nil,owner)
    owner.kzzButtonGlow=frame
    frame:EnableMouse(false);frame:SetFrameLevel(owner:GetFrameLevel()+8)
    frame:SetPoint("CENTER",owner,"CENTER");frame:Hide()
    local entries={
        {key="spark",layer="BACKGROUND",coords={.0078125,.6171875,.00390625,.26953125}},
        {key="innerGlow",coords={.0078125,.5078125,.27734375,.52734375}},
        {key="innerGlowOver",coords={.0078125,.5078125,.53515625,.78515625}},
        {key="outerGlow",coords={.0078125,.5078125,.27734375,.52734375}},
        {key="outerGlowOver",coords={.0078125,.5078125,.53515625,.78515625}},
        {key="ants",layer="OVERLAY"},
    }
    for _,entry in ipairs(entries) do
        local texture=frame:CreateTexture(nil,entry.layer or "ARTWORK")
        frame[entry.key]=texture;texture:SetPoint("CENTER");texture:SetAlpha(0)
        texture:SetTexture("Interface\\SpellActivationOverlay\\"..(entry.key=="ants" and "IconAlertAnts" or "IconAlert"))
        if entry.coords then texture:SetTexCoord(unpack(entry.coords)) end
    end
    frame.innerGlowOver:ClearAllPoints();frame.innerGlowOver:SetAllPoints(frame.innerGlow)
    frame.outerGlowOver:ClearAllPoints();frame.outerGlowOver:SetAllPoints(frame.outerGlow)
    frame.intro=frame:CreateAnimationGroup()
    local intro=frame.intro
    scale(intro,"spark",.2,1.5,1.5);alpha(intro,"spark",.2,0,1)
    scale(intro,"innerGlow",.3,2,2);scale(intro,"innerGlowOver",.3,2,2)
    alpha(intro,"innerGlowOver",.3,1,0)
    scale(intro,"outerGlow",.3,.5,.5);scale(intro,"outerGlowOver",.3,.5,.5)
    alpha(intro,"outerGlowOver",.3,1,0)
    scale(intro,"spark",.2,2/3,2/3,.2);alpha(intro,"spark",.2,1,0,.2)
    alpha(intro,"innerGlow",.2,1,0,.3);alpha(intro,"ants",.2,0,1,.3)
    intro:SetScript("OnPlay",function()
        local w,h=frame:GetWidth(),frame:GetHeight()
        frame.spark:SetSize(w,h);frame.spark:SetAlpha(1)
        frame.innerGlow:SetSize(w/2,h/2);frame.innerGlow:SetAlpha(1);frame.innerGlowOver:SetAlpha(1)
        frame.outerGlow:SetSize(w*2,h*2);frame.outerGlow:SetAlpha(1);frame.outerGlowOver:SetAlpha(1)
        frame.ants:SetSize(w*.85,h*.85);frame.ants:SetAlpha(0)
    end)
    intro:SetScript("OnFinished",function() settled(frame) end)
    frame:SetScript("OnHide",function() G:Stop(owner) end)
    owner:HookScript("OnHide",function() G:Stop(owner) end)
    return frame
end
function G:Start(owner)
    local frame=owner.kzzButtonGlow or create(owner)
    local w,h=owner:GetWidth(),owner:GetHeight()
    local resized=frame.width~=w or frame.height~=h
    if resized then
        -- Alert sprites have transparent margins. Keep the bright edge outside the icon.
        frame.width,frame.height=w,h;frame:SetSize(w*1.75,h*1.75)
    end
    if frame.active then
        if resized then frame.intro:Stop();settled(frame) end
        return
    end
    frame.active=true;frame.age,frame.index=0,-1
    frame:Show();frame:SetScript("OnUpdate",update);frame.intro:Play()
end
function G:Stop(owner)
    local frame=owner.kzzButtonGlow
    if not frame or not frame.active then return end
    frame.active=false;frame:SetScript("OnUpdate",nil);frame.intro:Stop();frame:Hide()
end
