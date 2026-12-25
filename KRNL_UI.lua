local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
assert(player, "KRNL must be opened on the client")
local parent = player:WaitForChild("PlayerGui")
local life={closed=false}
local function retire(old)
    if not old or not old:IsA("ScreenGui") then return end
    local hook=old:FindFirstChild("KRNLShutdown")
    if hook and hook:IsA("BindableFunction") then
        local done,ok,result=false,false,nil
        task.spawn(function()
            ok,result=pcall(function() return hook:Invoke() end)
            done=true
        end)
        local deadline=os.clock()+6
        while not done and os.clock()<deadline do task.wait() end
        if not done or not ok or result==false then
            warn("[KRNL] Old window was not saved safely; keeping the original window")
            return false
        end
    end
    old:Destroy()
    return true
end

local storage={
    settings="KRNL/Settings.json", tabs="KRNL/Tabs.json",
    legacy="KRNL/LegacySavedScripts.json", index="KRNL/ScriptState.json",
    cache="KRNL/Cache/", timestamp="KRNL/timestamp.txt"
}
storage.old={
    [storage.settings]="KRNL_Settings.json",
    [storage.tabs]="KRNL_Tabs.json",
    [storage.legacy]="KRNL_SavedScripts.json",
}
function storage.folder(path)
    if type(isfolder)=="function" then
        local ok,yes=pcall(isfolder,path)
        if ok and yes then return end
    end
    if type(makefolder)=="function" then pcall(makefolder,path) end
end
function storage.start()
    storage.folder("KRNL")
    if type(writefile)=="function" then
        local ok,err=pcall(function()
            local stamp=string.format("%.0f",DateTime.now().UnixTimestampMillis)
            assert(writefile(storage.timestamp,stamp)~=false,"Write failed")
            if type(readfile)=="function" then
                assert(readfile(storage.timestamp)==stamp,"Read-back mismatch")
            end
        end)
        if not ok then warn("[KRNL] Failed to update startup timestamp: "..tostring(err)) end
    end
    storage.folder("KRNL/Cache")
end
function storage.move(old,target,raw)
    if type(writefile)~="function" or type(readfile)~="function" then return false end
    local ok,result=pcall(writefile,target,raw)
    local checked,copy=pcall(readfile,target)
    if not checked or copy~=raw then
        if ok and result~=false and checked and type(copy)=="string" and #copy<#raw
            and raw:sub(1,#copy)==copy and type(delfile)=="function" then
            local again,current=pcall(readfile,target)
            if again and current==copy then pcall(delfile,target) end
        end
        return false
    end
    if type(delfile)=="function" then
        local found,current=pcall(readfile,old)
        if found and current==raw then pcall(delfile,old) end
    end
    return true
end
function storage.cleanCache(name,data)
    if type(delfile)~="function" or type(readfile)~="function" then return end
    local ok,old=pcall(readfile,name)
    if not ok or old~=data then return end
    local valid,current=pcall(readfile,storage.cache..name)
    if valid and current==data then pcall(delfile,name) end
end

local C = {
    bg = Color3.fromRGB(24, 14, 42), panel = Color3.fromRGB(18, 12, 34),
    panel2 = Color3.fromRGB(26, 18, 44), border = Color3.fromRGB(58, 40, 84),
    text = Color3.fromRGB(231, 229, 242), muted = Color3.fromRGB(125, 122, 139),
    purple = Color3.fromRGB(168, 98, 244), purple2 = Color3.fromRGB(138, 62, 242),
    selected = Color3.fromRGB(38, 20, 60), input = Color3.fromRGB(38, 26, 54),
    green = Color3.fromRGB(119, 228, 173), red = Color3.fromRGB(255, 104, 138),
    white = Color3.fromRGB(250, 248, 255), dim = Color3.fromRGB(96, 78, 122),
}
local function make(class, props, p)
    local obj = Instance.new(class)
    for k,v in pairs(props or {}) do obj[k] = v end
    obj.Parent = p
    if life.onExitControl and (class=="TextButton" or class=="TextBox" or class=="ScrollingFrame") then
        life.onExitControl(obj)
    end
    return obj
end
local function pos(x,y) return UDim2.fromOffset(x,y) end
local function size(w,h) return UDim2.fromOffset(w,h) end
local function round(p,r) return make("UICorner", {CornerRadius=UDim.new(0,r)},p) end
local function stroke(p,c,t,a)
    return make("UIStroke", {Color=c,Thickness=t or 1,Transparency=a or 0,ApplyStrokeMode=Enum.ApplyStrokeMode.Border},p)
end
local function frame(p,x,y,w,h,c,r,z)
    local f=make("Frame",{Position=pos(x,y),Size=size(w,h),BackgroundColor3=c or C.panel,
        BorderSizePixel=0,ZIndex=z or 1},p)
    if r then round(f,r) end
    return f
end
local function text(p,s,x,y,w,h,sz,c,font,align,z)
    return make("TextLabel",{Position=pos(x,y),Size=size(w,h),BackgroundTransparency=1,
        Text=s,TextColor3=c or C.text,TextSize=sz or 26,Font=font or Enum.Font.GothamMedium,
        TextXAlignment=align or Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,
        ZIndex=z or 2},p)
end
local function hit(p,x,y,w,h,z)
    return make("TextButton",{Position=pos(x,y),Size=size(w,h),BackgroundTransparency=1,
        Text="",AutoButtonColor=false,ZIndex=z or 8},p)
end
local MOTION={
    tap      ={.08,Enum.EasingStyle.Quad,  Enum.EasingDirection.Out},
    spring   ={.24,Enum.EasingStyle.Back,  Enum.EasingDirection.Out},
    enter    ={.16,Enum.EasingStyle.Quad,  Enum.EasingDirection.Out},
    exit     ={.15,Enum.EasingStyle.Quad,  Enum.EasingDirection.Out},
    slide    ={.20,Enum.EasingStyle.Quint, Enum.EasingDirection.Out},
    pop      ={.20,Enum.EasingStyle.Back,  Enum.EasingDirection.Out},
    state    ={.18,Enum.EasingStyle.Quad,  Enum.EasingDirection.Out},
    progress ={nil,Enum.EasingStyle.Linear,Enum.EasingDirection.Out},
    morph    ={nil,Enum.EasingStyle.Linear,Enum.EasingDirection.Out},
}
local PULSE={ period=2.6, items={} }
local pulseClock=0
local function pulse(obj,prop,base,amp,speed)
    if not obj then return end
    PULSE.items[#PULSE.items+1]={obj=obj,prop=prop,base=base,amp=amp or .5,speed=speed or 1}
end
local function clearPulses(root)
    for i=#PULSE.items,1,-1 do
        local o=PULSE.items[i].obj
        if not o.Parent or (root and o:IsDescendantOf(root)) then table.remove(PULSE.items,i) end
    end
end
local function tickPulse(dt)
    if #PULSE.items==0 then return end
    pulseClock=(pulseClock+dt)%PULSE.period
    local phase=2*math.pi*pulseClock/PULSE.period
    for i=#PULSE.items,1,-1 do
        local it=PULSE.items[i]
        local o=it.obj
        if not o.Parent then PULSE.items[i]=nil
        else
            local wave=math.sin(phase*it.speed)
            o[it.prop]=it.base+it.amp*wave
        end
    end
end
local PRESS_FACTOR=.9
local function tween(o,token,props,duration)
    local m=MOTION[token] or token
    local tw=TweenService:Create(o,TweenInfo.new(duration or m[1],m[2],m[3]),props)
    tw:Play(); return tw
end
local function pressMotion(button, visual, factor, releaseToken)
    local sc=make("UIScale",{Scale=1},visual)
    local active
    local function animate(value,token)
        if active then active:Cancel() end
        active=tween(sc,token,{Scale=value})
    end
    button.InputBegan:Connect(function(i)
        if life.passive then return end
        if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
            animate(factor or PRESS_FACTOR,"tap")
        end
    end)
    button.InputEnded:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then
            animate(1,releaseToken or "spring")
        end
    end)
    button.MouseLeave:Connect(function() animate(1,"state") end)
end
local function gradient(p, a,b,rot)
    return make("UIGradient",{Color=ColorSequence.new(a,b),Rotation=rot or 0},p)
end
local function line(p,x1,y1,x2,y2,c,t)
    local dx,dy=x2-x1,y2-y1
    local f=frame(p,(x1+x2)/2,(y1+y2)/2,math.sqrt(dx*dx+dy*dy),t or 2,c,2,3)
    f.AnchorPoint=Vector2.new(.5,.5); f.Rotation=math.deg(math.atan2(dy,dx)); return f
end
local function outline(p,x,y,w,h,c,r,t)
    local f=frame(p,x,y,w,h,c,r or 4,3); f.BackgroundTransparency=1; stroke(f,c,t or 2); return f
end
local function path(p,points,c,t)
    for i=1,#points-1 do line(p,points[i][1],points[i][2],points[i+1][1],points[i+1][2],c,t) end
end
-- 扫描线填充任意多边形（用于实心星标：收藏后把星填满）
local function fillPoly(p,pts,c,step)
    step=step or 1.6
    local minY,maxY=math.huge,-math.huge
    for _,pt in ipairs(pts) do
        if pt[2]<minY then minY=pt[2] end
        if pt[2]>maxY then maxY=pt[2] end
    end
    local y=minY+step*.5
    while y<=maxY do
        local xs={}; local n=#pts
        for i=1,n do
            local a=pts[i]; local b=pts[i%n+1]
            if (a[2]<=y and b[2]>y) or (b[2]<=y and a[2]>y) then
                xs[#xs+1]=a[1]+(y-a[2])*(b[1]-a[1])/(b[2]-a[2])
            end
        end
        table.sort(xs)
        for i=1,#xs-1,2 do
            if xs[i+1] then line(p,xs[i],y,xs[i+1],y,c,step) end
        end
        y=y+step
    end
end
local renderLogo, releaseLogo
local decodeImage
do
    local png64 = table.concat({
        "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",
        "SBvjAJCa8QrgDOCP1SHqhMMz85HVEdKGeLGK1KDM3BS4H7AUOADYj8nFYRqfnwEPjIirqkOkdXEASC3KzCXA3kzGwFJgD/xzNyZviIiXVkdI6+IXImmGMnN7",
        "JkcFDgAOBu5cW6SWrQQOiIjzq0OktTkApEKZuQuTMXAAcBCTC8g0LBcCD4uIFdUh0pocAFJHZOZmwO6svn7gIcDmlU1qzHER8cbqCGlNDgCpozJza+BBrL5+",
        "YM/SIC3GcmDviLi4OkS6kQNA6onMvAOwD5NB8CjAm830y2ci4tDqCOlGDgCpp9a6fuBg4JalQZqLp0TEh6sjJHAASIOQmbcAHszq0wX3xxt9ddGlwF4RcXl1",
        "iOQAkAYoM28LPIzJIDgQ2Lm2SGt4Z0Q8pzpCcgBII7DW6YKlwG0qe0YugUMi4qzqEI2bA0AamXXcrnhfYMvKphG6CNgnIq6pDtF4OQCkkfN2xWVOjIhXVUdo",
        "vPxDLukmMvP2TG5CdADwcOAutUWDdR2wX0R8tzpE4+QAkLRBa10/cCBwq9KgYfki8KiIyOoQjY8DQNKc+bjjVjw7It5VHaHxcQBIWjCvH2jEFcADIuKX1SEa",
        "F/+gSmrMWo87fgRwp9qi3vhQRDy1OkLj4gCQ1Jq1rh94OLBNaVC3PSEiPlkdofFwAEiaCR93vFE/Ax4YEVdVh2gcHACSSvi443V6Q0S8tDpC4+AAkNQJazzu",
        "+NHAI4HtaotKrAQOiIjzq0M0fA4ASZ2TmZsweaLhUiZHCPYBtqpsmqELgYdFxIrqEA2bA0BS543wccfHRcQbqyM0bA4ASb2z1uOODwJ2qi1q3HJg74i4uDpE",
        "w+UAkNR7a33c8ADg1qVBzfhMRBxaHaHhcgBIGpSBPe74KRHx4eoIDZMDQNKgTT9u+BBgfyaj4L7052vfr5ncJvjy6hANT1/+EEhSIzLzdsBDWf3pgt1qizbq",
        "nRHxnOoIDY8DQNKoZeaOrP6EwSOBO9YW3UwCh0TEWdUhGhYHgCStYa0LCg8EblUaNHERsE9EXFMdouFwAEjSekyfX/AAJk843IfJBYVVDzQ6MSJeVfTeGiAH",
        "gCTN0fQTBvdlMgT2BR7I7B55vBy4X0T8ekbvp4FzAEjSImTmDkweZLTX9P/uAezQ0MtfBpwDfAI4IyIua+h1JQeAJDUtM28F7ArcC7gHsDOTUbDd9Ndtmdyb",
        "YDlw3fS3/RL44Rq/vgZ8OyJumGm8JEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmS",
        "JEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmS",
        "JEmSJEmSJEmSJEmSJEmSJEl1/n+/Tq94CF/JRgAAAABJRU5ErkJggg==",
    })
    local alpha64 = table.concat({
        "/wD/AP8A/wD/ALkAAQIBAwEBgAABAgEEAQIBAXcAAQIBAAE4AVABFAQAAQMBBAECAQFzAAEEAQABfAH/AeABsgFyATYBCQQAAgMBAlwAAQETAAEEAQABcgH8",
        "AfMC/wH4AdcBoQFiASoBAgMAAQEBBAEDAQFsAAEEAQABdAH/Ae4B8AHvAfIB+gL/AfMBzAGTAVQBHQQAAQIBBAECAQFSAAECAQABKgERAQABARAAAQQBAAF0",
        "Af8B7wPzAfEB8AHvAfMB/AL/AeoBvwGDAUIBEQQAAQMBBAECTwABAQEAAYMBFwEAAQEQAAEEAQABdAH/Ae8H8wHxAe8B8AH1Af4B/wH8AeABrAFuATIBBwQA",
        "AgMBAUoAAQEBAAEWAcEBDAEAAQEQAAEEAQABdAH/Ae8K8wHyAfEB7wHxAfgC/wH3AdQBngFfAScEAAEBAQQBAkcAAQMBAAFOAeABBQEAAQEQAAEEAQABdAH/",
        "Ae8O8wHyAfAB7wHyAfoC/wHwAccBjwFQARtKAAEEAQABjwHlAQMBAAEBEAABBAEAAXQB/wHvEvMB8QLwAfQB/AL/AekBuAF8AT4BAAEBRQACAQHMAd4BBQEA",
        "AQEQAAEEAQABdAH/Ae8V8wHyAfEB7wHwAfUB/QH/AWgBAAECRAABAgEAASEB9wHVAQcBAAEBEAABBAEAAXQB/wHvGPMB8gHvAf8BawEAAQJFAAEEAQABXQH/",
        "AdEBBwEAAQEQAAEEAQABdAH/Ae8Y8wHwAf8BfwEAAQRGAAEDAQABnQH/AdEBBwEAAQEQAAEEAQABdAH/Ae8X8wHvAf8BjwEAAQQBAUUAAQEBAAEIAdQB/wHT",
        "AQcBAAEBEAABBAEAAXQB/wHvFvMB7gH/AZ4BAAEDAQEYAAEBAQMBASsAAQIBAAEzAfcB+QHUAQcBAAEBEAABBAEAAXQB/wHvFfMB7wH/Aa4BAwECAQEYAAEB",
        "AwABAyoAAQQBAAFwAf8B9gHUAQcBAAEBEAABBAEAAXQB/wHvFPMB7gH/AbwBCQEBAQIYAAECAQABGQFSAQYBAAIBKAABAgEAAa8B/gH3AdQBBwEAAQEQAAEE",
        "AQABdAH/Ae8T8wHvAf8BygERAQABAhgAAQIBAAERAcgB/wHQAV8CAAEBJgABAQEAARAB4QH2AfkB1AEHAQABARAAAQQBAAF0Af8B7xLzAe8B/AHWARkBAAED",
        "GAABAgEAAQ0BwQH/Ae4B+gH/AaIBBwIBJQABAwEAAUIB/QHvAfoB1AEHAQABARAAAQQBAAF0Af8B7xHzAfAB+gHhASQBAAEDGAABAgEAAQoBugH/Ae4B8wHx",
        "Ae4B/wGoAQEBAyUAAQQBAAGBAf8B7gH6AdQBBwEAAQEQAAEEAQABdAH/Ae8Q8wHwAfgB6gEvAQABAxgAAQIBAQEGAbMB/wHuBPMB7QH/AXYBAAEDJAABAQEA",
        "Ab4B/QHvAfoB1AEHAQABARAAAQQBAAF0Af8B7w/zAfEB9gHyATwBAAEEGAABAgEBAQMBqwH/Ae4F8wHyAfQB8AEiAQABAiIAAQIBAAEbAesB9QHxAfoB1AEH",
        "AQABARAAAQQBAAF0Af8B7w7zAfEB9AH4AUoBAAEEGAABAQECAQEBowH/Ae4H8wHvAf8BigEAAQMiAAEEAQABUwH/AfAB8QH6AdQBBwEAAQEQAAEEAQABdAH/",
        "Ae8N8wLyAf0BWQEAAQQYAAEBAQMBAAGcAf8B7gjzAfEB+gHUAQcBAAEBIQABBAEAAZIB/wHvAfEB+gHUAQcBAAEBEAABBAEAAXQB/wHvDPMB8gHxAf8BaQEA",
        "AQQYAAEBAQMBAAGUAf8B7wvzAfQBKgEAAQIiAAEEAcwB/ALxAfoB1AEHAQABARAAAQQBAAF0Af8B7wzzAfAB/wF4AQABBBgAAQEBAwEAAYwB/wHvC/MB8QH+",
        "AUEBAAEDIAABAgEAASkB9ALzAfEB+gHUAQcBAAEBEAABBAEAAXQB/wHvC/MB7wH/AYkBAAEEAQEXAAEBAQQBAAGEAf8B8AzzAfEB/QFAAQABAyAAAQQBAAFk",
        "Af8B7wHzAfEB+gHUAQcBAAEBEAABBAEAAXQB/wHvCvMB7wH/AZkBAAEDAQEXAAEBAQQBAAF8Af8B8A7zAfUBLwEAAQIgAAEDAQABowH/AfAB8wHxAfoB1AEH",
        "AQABARAAAQQBAAF0Af8B7wnzAe4B/wGoAQEBAgEBGAABBAEAAXMB/wHwAfIM8wHyAfcB5AETAQABAR8AAQEBAAEKAdkB+QHxAfMB8QH6AdQBBwEAAQEQAAEE",
        "AQABdAH/Ae8I8wHuAf8BtwEHAgIYAAEEAQABawH/AfEB8g3zAfEB/gHCAgEgAAEDAQABNwH5AfIC8wHxAfoB1AEHAQABARAAAQQBAAF0Af8B7wfzAe8B/wHF",
        "AQ4BAAECGAABBAEAAWQB/wLyDvMB7wH/AZEBAAEEIAABBAEAAXUB/wHvAvMB8QH6AdQBBwEAAQEQAAEEAQABdAH/Ae8G8wHvAf0B0gEWAQABAhgAAQQBAAFc",
        "Af0B8wHyD/MB8AH/AVcBAAEEIAABAgEAAbMB/gHwAvMB8QH6AdQBBwEAAQEQAAEEAQABdAH/Ae8F8wHvAfsB3QEgAQABAxgAAQUBAAFUAfsB8wHxD/MB8gH1",
        "Ae8BIAEAAQIfAAEBAQABEwHkAfcB8gLzAfEB+gHUAQcBAAEBEAABBAEAAXQB/wHvBPMB8AH5AecBKwEAAQMYAAEEAQABTAH4AfQB8RDzAfEB/QHFAgEgAAED",
        "AQABRwH9AfAD8wHxAfoB1AEHAQABARAAAQQBAAF0Af8B7wPzAfEB9gHwATcBAAEDGAABBAEAAUUC9QHxEfMB7wH/AYsBAAEEIAABBAEAAYYB/wHvA/MB8QH6",
        "AdQBBwEAAQEQAAEEAQABdAH/Ae8C8wHxAfQB9gFEAQABBBgAAQQBAAE+AfIB9gHxEvMB8AH+AUwBAAEDIAACAQHCAf0B8QPzAfEB+gHUAQcBAAEBEAABBAEA",
        "AXQB/wHvAfMC8gH8AVQBAAEEGAABBAEAATcB7gH4AfAS8wHyAfYB6AEXAQABAh8AAQIBAAEfAe4B9QHyA/MB8QH6AdQBBwEAAQEQAAEEAQABdAH/Ae8B8gHx",
        "Af8BYwEAAQQYAAEEAQABMQHpAfkB8BPzAfAB/gG4AQABASAAAQQBAAFXAf8B8ATzAfEB+gHUAQcBAAEBEAABBAEAAXQB/wHuAfAB/wFzAQABBBgAAQQBAAEr",
        "AeUB+gHwFPMB7wH/AXsBAAEEIAABAwEAAZcB/wHvBPMB8QH6AdQBBwEAAQEQAAEEAQABdAH/AesB/wGDAQABBAEBFwABAwEAASUB3wH7Ae8V8wHxAfsBPQEA",
        "AQMfAAEBAQABBQHQAfsB8QTzAfEB+gHUAQcBAAEBEAABBAEAAXQB/QH/AZMBAAEEAQEXAAEDAQABIAHaAfwB7xXzAfEB+AHdAQ0BAAEBHwABAgEAASwB9Qbz",
        "AfEB+gHUAQcBAAEBEAABBAEAAW8B/wGeAQABAwEBFwABAwEAARoB1QH9Ae8W8wHwAf8BqQEAAQIgAAEEAQABaAH/Ae8F8wHxAfoB1AEHAQABARAAAQQBAAGE",
        "AcIBAwECAQEXAAECAQABFgHPAf8B7xfzAe8B/wFpAQABBCAAAQIBAAGnAf8B8AXzAfEB+gHUAQcBAAEBEAABAgEAAUMBFwEAAQIXAAEBAQABEQHIAf8B7xnz",
        "AfUBLgEAAQIfAAEBAQABDAHcAfkB8QXzAfEB+gHUAQcBAAEBFAABARcAAgEBFgHEAf8B7xjzAfEB+wHRAQUBAAEBHwABAwEAATwB+gHxBvMB8QH6AdQBBwEA",
        "AQESAAIBGAABAgEAARsB6AH1AfIY8wHvAf8BmAEAAQMgAAEEAQABeQH/Ae8G8wHxAfoB1AEHAQABAS0AAQMBAAFVAf8B8BjzAfAB/wFYAQABBCAAAQEBAAG3",
        "Af4B8AbzAfEB+gHUAQcBAAEBLgABAwEAAa4B/wHvFvMB8gH1Ae8BIAEAAQIfAAECAQABFgHnAfYB8gbzAfEB+gHUAQcBAAEBLgABAgEBASEB7QH1AfIV8wHx",
        "Af0BwwIBIAABAwEAAUsB/gHwB/MB8QH6AdQBBwEAAQEvAAEEAQABbQH/Ae8V8wHvAf8BhwEAAQQgAAEEAQABigH/Ae8H8wHxAfoB1AEHAQABAS8AAQECAwHC",
        "Af0B8BTzAfAB/QFIAQABAyAAAQEBAgHGAf0B8QfzAfEB+gHUAQcBAAEBMAABAwEAATIB9gLyEvMB8gH3AeUBFAEAAQEfAAECAQABIgHwAfQB8gfzAfEB+gHU",
        "AQcBAAEBMQABAwEAAYQB/wHvEvMB8AH+AbQBAAECIAABBAEAAVwB/wHwCPMB8QH6AdQBBwEAAQExAAEBAQIBCwHUAfoB8RHzAe8B/wF2AQABBCAAAQMBAAGb",
        "Af8B7wjzAfEB+gHUAQcBAAEBMgABAwEAAUUB/AHxEfMB8QH6ATgBAAEDHwABAQEAAQcB0wH7AfEI8wHxAfoB1AEHAQABATMAAQMBAAGbAf8B7w/zAfEB+QHa",
        "AQoBAAEBHwABAgEAATAB9wHyCfMB8QH6AdQBBwEAAQEzAAICARYB4gH3AfEO8wHwAf8BpQEAAQMgAAEEAQABbQH/Ae8J8wHxAfoB1AEHAQABATQAAQMBAAFa",
        "Af8B8A7zAe8B/wFlAQABBCAAAQIBAAGsAf8B8AnzAfEB+gHUAQcBAAEBHwABAhUAAQMBAAGwAf8B8A7zAfQBKgEAAQIfAAEBAQABDgHfAfgB8gnzAfEB+gHU",
        "AQcBAAEBHgABAhYAAQIBAQEjAe4B9AHyC/MB8QH8Ac0BBCEAAQMBAAE/AfwB8QrzAfEB+gHUAQcBAAEBHQABAwEAASgBBAEBFAABBAEAAXAB/wHvC/MB7wH/",
        "AZQBAAEEIAABBAEAAX4B/wHvCvMB8QH6AdQBBwEAAQEcAAEEAQABPQHvAVEBAAEDEwABAQEDAQUBxAH8AfAK8wHwAf8BVAEAAQQgAAEBAQABuwH+AfAK8wHx",
        "AfoB1AEHAQABARsAAQQBAAE4AewB+wHYAQ8BAgEBEwABAwEAATQB9wHyCfMB8gH1AewBHAEAAQIfAAECAQABGQHqAfYB8grzAfEB+gHUAQcBAAEBGgABBAEA",
        "ATIB6gH5Ae0B/wGOAQABAxQAAQMBAAGHAf8B7wjzAfEB/QG/AQABASAAAQMBAAFQAf8B8AvzAfEB+gHUAQcBAAEBGQABBAEAASwB5QH5AfAB8wHyAfkBOQEA",
        "AQMTAAEBAQIBDAHWAfkB8QfzAe8B/wGDAQABBCAAAQQBAAGOAf8B7wvzAfEB+gHUAQcBAAEBGAABAwEAASYB4AH7Ae8C8wHwAfwByAEGAQMBARMAAQMBAAFH",
        "Af0B8QfzAfEB/AFEAQABAyAAAQEBAgHIAfwB8QvzAfEB+gHUAQcBAAEBFwABAwEAASAB2wH8Ae8E8wHvAf8BdAEAAQMUAAEDAQABngH/Ae8F8wHyAfgB4gER",
        "AQABAR8AAQIBAAEjAfEB9AHyC/MB8QH6AdQBBwEAAQEWAAEDAQABGwHVAf0B7wXzAfIB9AHvASUBAAECEwABAgEBARgB5AH3AfEE8wHwAf4BsAEAAQIgAAEE",
        "AQABWwH/AfAM8wHxAfoB1AEHAQABARUAAQMBAAEWAdAB/gHvB/MB8AH/AbIBAAEDFAABAwEAAV0B/wHvBPMB7wH/AXEBAAEEIAABBAEAAZUB/wHvDPMB8QH6",
        "AdQBBwEAAQEUAAECAQABEgHJAf8B7wnzAe8B/wFbAQABAxQAAQMBAAG0Af8B8APzAfIB+QE0AQABAiAAAgEBxQH9AfEM8wHxAfoB1AEHAQABARMAAQIBAAEO",
        "AcIB/wHuCvMB8QH3AeIBFgICEwABAgEAASUB7wH0AfIB8wHxAfoB1wEJAQABAR8AAQEBAAEVAeUB9gHyDPMB8QH6AdQBBwEAAQESAAECAQABCgG8Af8B7wzz",
        "Ae8B/wGaAQABAxQAAQMBAAF0Af8B7wHzAe8B/wGgAQABAyAAAQMBAAExAfYO8wHxAfoB1AEHAQABAREAAQEBAAEHAbQB/wHuDvMB8QH8AUMBAAEDEwABAQED",
        "AQUBxwH8AfAB7wH/AWABAAEEIAABAwEAAUEB/gHxDfMB8QH6AdQBBwEAAQEQAAEBAQIBCwGsAf8B7g/zAfEB+gHSAQoBAgEBEwABAwEAATcB+AHxAfMB8gEm",
        "AQABAiAAAQMBAAFBAf4B8Q3zAfEB+gHUAQcBAAEBEAABBAEAAWsB/wHtEfMB7wH/AYEBAAEDFAABAwEAAYsB/wH5AcoBAyIAAQIBAAEpD/MB8QH6AdQBBwEA",
        "AQEQAAEEAQABdgH9Ae8R8wHyAfMB9AEuAQABAxMAAQEBAgENAdQB/wGNAQABBCEAAQEBAAEGAdIB+gHxDPMB8QH6AdQBBwEAAQEQAAEEAQABcwH/Ae8S8wHw",
        "Af0BvgECAQMBARMAAQMBAAFIAf8BTgEAAQMiAAEEAQABhAH/Ae8M8wHxAfoB1AEHAQABARAAAQQBAAF0Af8B7xPzAe8B/wFnAQABAxQAAQIBAAGUAScBAAEB",
        "IgABAgEBAR4B7AH1AfIL8wHxAfoB1AEHAQABARAAAQQBAAF0Af8B7xPzAfIB9QHpAR0BAQECFAABAQIEJQABAwEAAW4B/wHuC/MB8QH6AdQBBwEAAQEQAAEE",
        "AQABdAH/Ae8U8wHvAf8BpwEAAQM9AAEDAQABngH/Ae8B8AnzAfEB+gHUAQcBAAEBEAABBAEAAXQB/wHvFfMB8AH/AU8BAAEDFAABAScAAgEBAwGWAf8B/AHx",
        "Ae8B8gbzAfEB+gHUAQcBAAEBEAABBAEAAXQB/wHvFfMB8QH4AdoBDwECAQE8AAEBAgABUQHHAf0B/wH5AfEB7wHxAfIC8wHxAfoB1AEHAQABARAAAQQBAAF0",
        "Af8B7xbzAe8B/wGOAQABAz0AAQEBAgEAAQEBRgGYAdoB/AH/Af4B9QHwAu8B+gHUAQcBAAEBEAABBAEAAXQB/wHvF/MB8gH5ATgBAAEDPgABAwMAAQwBQQGE",
        "AcAB7AL/AfkB+gHRAQcBAAEBEAABBAEAAXQB/wHvF/MB8AH8AcgBBgEDAQE+AAEBAgMEAAEgAVoBmAHOAfsB4gEIAQABARAAAQQBAAF0Af8B7xjzAe8B/wF0",
        "AQABA0EAAQEBAwEEAQEDAAEDAS4BVwEGAQABARAAAQQBAAF0Af8B7xjzAfIB9AHvASUBAAECRAABAgIDFgABBAEAAXQB/wHvGfMB8AH/AbIBAAEDRwABAQEC",
        "AQMTAAEEAQABdAH/Ae8a8wHvAf8BWwEAAQNcAAEEAQABdAH/Ae8a8wHxAfcB4gEWAgJbAAEEAQABcgH7Ae0B8hrzAe8B/wGaAQABA1sAAQQBAAF7Af8B+AH0",
        "AvAB8RjzAfEB/AFDAQABA1oAAQIBAQEvAZMByAHxAv8B+gHyAe8B8AHyFPMB8QH6AdEBCgECAQFdAAEBAScBYAGeAdUB9wL/AfcB8QHvAfEB8hHzAe8B/wGB",
        "AQABA1sAAQIBBAQAAQcBMgFwAbEB4gH9Af8B/gH1AfAB7wHxDvMB8gHzAfQBLgEAAQNcAAEBAQIBBAEDBAABEwFFAYQBwAHrAv8B/AHzAe8B8AHyC/MB8AH9",
        "Ab4BAgEDAQFfAAEBAQIBBAECBAABHwFVAZQBzQHzAv8B+QHyAe8B8AHyCPMB7wH/AWcBAAEDYwABAQEDAQQBAQMAAQIBKgFjAaIB2QH6Av8B9wHxAe8B8QHy",
        "BPMB8gH1AekBHQEBAQJmAAECAgMEAAELAToBdwG1AeQB/gH/Af4B9QHwAe8B8AHyAfMB7wH/AaYBAAECaQABAQECAQQBAwQAARYBSgGIAcEB6wL/Af4B+AHz",
        "AfEB7gH/AVgBAAEDbAABAQEDAQQBAgQAAR8BVQGOAb8B4QHzAfwB+gH4AbIBBQEBcAABAQEDAQQBAQQAARABKgE7ATwBJAEGAQF1AAECAQMBBAEBgAABAQEC",
        "AgMBAgEB/wD/AP8A/wD/AP8AKwA=",
    })
    decodeImage=function(s)
        local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        local map={}
        for i=1,#alphabet do map[alphabet:byte(i)]=i-1 end
        local out={}
        for i=1,#s,4 do
            local a,b,c,d=s:byte(i,i+3)
            local v=map[a]*262144+map[b]*4096+(map[c] or 0)*64+(map[d] or 0)
            out[#out+1]=string.char(math.floor(v/65536)%256)
            if c~=61 then out[#out+1]=string.char(math.floor(v/256)%256) end
            if d~=61 then out[#out+1]=string.char(v%256) end
        end
        return table.concat(out)
    end
    local uri, editable, warned, released
    local function getLocalImage()
        if uri then return uri end
        if released then return end

        if type(writefile)~="function" or type(getcustomasset)~="function" then return end
        local ok,result=pcall(function()
            local filename=storage.cache.."KRNL_Logo_512.png"
            local data=decodeImage(png64); local cached=false
            if type(readfile)=="function" then local readOk,old=pcall(readfile,filename); cached=readOk and old==data end
            if not cached and writefile(filename,data)==false then error("Logo write failed") end
            storage.cleanCache("KRNL_Logo_512.png",data)
            return getcustomasset(filename)
        end)
        if ok and type(result)=="string" and result~="" then uri=result end
        return uri
    end
    local function getEditableImage()
        if released or editable then return editable end

        local candidate
        local ok=pcall(function()
            local n=128
            candidate=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(n,n)})
            if not candidate then return end
            local runs=decodeImage(alpha64)
            local pixels=buffer.create(n*n*4)
            local p=0
            for i=1,#runs,2 do
                local count,a=runs:byte(i,i+1)
                for j=1,count do
                    buffer.writeu32(pixels,p,16777215+a*16777216)
                    p=p+4
                end
            end
            assert(p==n*n*4,"Invalid logo pixel data")
            candidate:WritePixelsBuffer(Vector2.new(0,0),Vector2.new(n,n),pixels)
            editable=candidate
        end)
        if not ok and candidate then candidate:Destroy() end
        return editable
    end
    local function useEditable(label)
        if released or not label.Parent then return end
        local image=getEditableImage()
        if image then
            local ok=pcall(function() label.ImageContent=Content.fromObject(image) end)
            if ok then
                local fallback=label:FindFirstChild("FallbackLogo"); if fallback then fallback:Destroy() end
                return
            end
        end
        label.Image=""
        if not label:FindFirstChild("FallbackLogo") then
            local fallback=make("TextLabel",{Name="FallbackLogo",Size=UDim2.fromScale(1,1),BackgroundTransparency=1,
                Text="K",TextScaled=true,Font=Enum.Font.GothamBold,TextColor3=Color3.new(1,1,1),ZIndex=4},label)
        end
        if not warned then
            warned=true
            warn("[KRNL] Logo failed to load: current environment does not support local PNG or EditableImage.")
        end
    end
    renderLogo=function(root,c)
        local label=make("ImageLabel",{
            Name="OriginalLogo",BackgroundTransparency=1,BorderSizePixel=0,
            Size=UDim2.fromScale(1,1),ImageColor3=Color3.fromRGB(255,255,255),
            ScaleType=Enum.ScaleType.Fit,ZIndex=3,
        },root)
        local asset=getLocalImage()
        if asset then
            local ok=pcall(function() label.Image=asset end)
            if ok then
                task.delay(3,function()
                    if not released and label.Parent and not label.IsLoaded then
                        useEditable(label)
                        if label:FindFirstChild("FallbackLogo") then
                            uri=nil
                            local retry=getLocalImage()
                            if retry then
                                pcall(function() label.Image=retry end)
                                task.delay(2,function()
                                    if released or not label.Parent then return end
                                    local fallback=label:FindFirstChild("FallbackLogo")
                                    if label.IsLoaded then if fallback then fallback:Destroy() end else useEditable(label) end
                                end)
                            end
                        end
                    end
                end)
                return
            end
        end
        useEditable(label)
        task.delay(1,function()
            if released or not label.Parent or not label:FindFirstChild("FallbackLogo") then return end
            local asset=getLocalImage()
            if asset then pcall(function() label.Image=asset end) end
            task.delay(2,function()
                if released or not label.Parent then return end
                local fallback=label:FindFirstChild("FallbackLogo")
                if label.IsLoaded then if fallback then fallback:Destroy() end
                else useEditable(label) end
            end)
        end)
    end
    releaseLogo=function()
        released=true
        if editable then editable:Destroy(); editable=nil end
    end
end

local attachArt,releaseArt,roundOrb
do
    local png64=table.concat({
        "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",
    })
    local rgba64=table.concat({
        "/wD/AP8A/wD/AP8A/wD/AP8A/wD/AP8A/wBJAAEBAQQBCAILAQgBBAEBeAABAQEEAQgCCwEIAQQBAf8AcQABAwEMARYBIAEqATMBOgE+CD8BPgE6ATMBKQEg",
        "ARYBDAEDaAABAwEMARYBIAEqATMBOgE+CD8BPgE6ATMBKQEgARYBDAED/wBlAAECAREBIAEuAT4WPwE+ATIBJAEVAQRgAAECAREBIAEuAT4WPwE+ATIBJAEV",
        "AQT/AF4AAQYBHQEwAT4ePwE+ATABHQEGWgABBgEdATABPh4/AT4BMAEdAQb/AFgAAQIBFQEsAT4lPwEwARkBA1QAAQIBFQEsAT4lPwEwARkBA/8AUwABCAEl",
        "ATwqPwE8ASUBCFAAAQgBJQE8Kj8BPAElAQj/AE8AAQkBJgE+Lz8BKgEKTAABCQEmAT4vPwEqAQr/AEsAAQsBKjQ/ASoBC0gAAQsBKjQ/ASoBC/8ARwABAwEg",
        "AT42PwE+ASQBA0QAAQMBIAE+Nj8BPgEkAQP/AEQAARMBODo/ATkBF0IAARMBODo/ATkBF/8AQQABCAEuPj8BLgEHPgABCAEuPj8BLgEH/wA+AAETATsXPwE+",
        "ATYBLAEiARsBGAEVARECDgERARUBGAEbASMBLAE2AT4XPwE7ARM8AAETATsXPwE+ATYBLAEiARsBGAEVARECDgERARUBGAEbASMBLAE2AT4XPwE7ARP/ADsA",
        "AQEBIxU/AToBKgEaAQsBARAAAQEBCwEbASsBOhU/ASMBATgAAQEBIxU/AToBKgEaAQsBARAAAQEBCwEbASsBOhU/ASMBAf8AOAABCAEyEz8BNwEgAQwaAAEM",
        "ASABNxM/ATEBBzYAAQgBMhM/ATcBIAEMGgABDAEgATcTPwExAQdYAAEBAQ4CFwEOAQHXAAEMATkRPwE8ASYBDyAAAQ8BJgE8ET8BOQEMNAABDAE5ET8BPAEm",
        "AQ8gAAEPASYBPBE/ATkBDFUAAQIBHwE6BD8BOgEfAQLUAAEQATsQPwE6ASABBCQAAQMBGwE5ED8BPAERMgABEAE7ED8BOgEgAQQkAAEDARsBORA/ATwBEVMA",
        "AQYBMwg/ATMBBtIAARQBPQ8/ATkBHAEDKAABAwEcATkPPwE9ARQwAAEUAT0PPwE5ARwBAygAAQMBHAE5Dz8BPQEUUQABAgEzCj8BMwEC0AABGAE+Dj8BPgEj",
        "AQMsAAEEASQBPg4/AT4BGC4AARgBPg4/AT4BIwEDLAABBAEkAT4OPwE+ARhQAAEfDD8BH88AARQBPg4/ATIBDTAAAQwBMQ4/AT4BFSwAARQBPg4/ATIBDTAA",
        "AQwBMQ4/AT4BFU4AAQEBOgw/AToBAc0AARABPQ0/AT4BGzQAARwBPg0/AT0BECoAARABPQ0/AT4BGzQAARwBPg0/AT0BEE0AAQ4OPwEOzAABCwE7DT8BOAEO",
        "NgABDQE2DT8BPAEMKAABCwE7DT8BOAEONgABDQE2DT8BPAEMTAABFw4/ARfLAAEIATkNPwEqAQQ4AAEEASsNPwE5AQcmAAEIATkNPwEqAQQ4AAEEASsNPwE5",
        "AQdLAAEZDj8BGcoAAQEBMQ0/ASQ8AAEiDT8BMgEBJAABAQExDT8BJDwAASINPwEyAQFKAAEZDj8BGcoAASMNPwEdPgABGw0/ASIkAAEjDT8BHT4AARsNPwEi",
        "SgABGQ4/ARnJAAETDD8BPgEXQAABFwE+DD8BEyIAARMMPwE+ARdAAAEXAT4MPwETSQABGQ4/ARnIAAEHAToMPwEYQgABFgw/ATsBCCAAAQcBOgw/ARhCAAEW",
        "DD8BOwEISAABGQ4/ARldAAEKARsCJAEbAQoqAAEKARsCJAEbAQo1AAEtDD8BHUQAAR0MPwEuIAABLQw/AR1EAAEdDD8BLkgAARkOPwEZWwABCQEtBj8BLQEJ",
        "JgABCQEtBj8BLQEJMgABFQw/ASJGAAEjDD8BFR4AARUMPwEiRgABIww/ARVHAAEZDj8BGVoAAREBPAg/ATwBESQAAREBPAg/ATwBETAAAQMBOAs/ASpIAAEr",
        "Cz8BOAEDHAABAwE4Cz8BKiAAAQIBGwExAj0BMQEbAQIgAAErCz8BOAEDRgABGQ4/ARlZAAEJATwKPwE9ARIiAAESAT0KPwE8AQkvAAEjCz8BNwEESAABBAE3",
        "Cz8BIhwAASMLPwE3AQQfAAEGATMGPwEzAQYfAAEEATcLPwEiRgABGQ4/ARlZAAEtDD8BPQESIAABEgE9DD8BLS4AAQsBPgo/AT4BDUoAAQ0BPgo/AT4BChoA",
        "AQsBPgo/AT4BDR8AAQIBMwg/ATMBAh8AAQ0BPgo/AT4BCkUAARkOPwEZWAABCg4/AT0BEh4AARIBPQ4/AQotAAEqCz8BG0wAARwLPwEqGgABKgs/ARsgAAEb",
        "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",
        "AQMBOAs/AStIAAEsCz8BOAEDHAABAwE4Cz8BKyAAAQIBGwExAj0BMQEbAQIgAAEsCz8BOAEDRgABGQ4/ARlbAAEJAS0GPwEtAQkmAAEJAS0GPwEtAQkyAAEV",
        "DD8BJEYAASMMPwEUHgABFQw/ASRGAAEjDD8BFEcAARkOPwEZXQABCgEbAiQBGwEKKgABCgEbAiQBGwEKNQABLQw/AR1EAAEeDD8BLSAAAS0MPwEdRAABHgw/",
        "AS1IAAEZDj8BGcgAAQcBOgw/ARhCAAEXDD8BOwEIIAABBwE6DD8BGEIAARcMPwE7AQhIAAEZDj8BGckAARMMPwE+ARdAAAEYAT4MPwESIgABEww/AT4BF0AA",
        "ARgBPgw/ARJJAAEZDj8BGcoAASMNPwEgPgABGw0/ASIkAAEjDT8BID4AARsNPwEiSgABGQ4/ARnKAAEBATENPwEkPAABIg0/ATEBASQAAQEBMQ0/ASQ8AAEi",
        "DT8BMQEBSgABFw4/ARbLAAEHATkNPwErAQQ4AAEEASwNPwE5AQcmAAEHATkNPwErAQQ4AAEEASwNPwE5AQdLAAEODj8BDswAAQsBOw0/ATgBDjYAAQ0BNw0/",
        "ATwBDCgAAQsBOw0/ATgBDjYAAQ0BNw0/ATwBDEwAAQEBOgw/AToBAc0AARABPQ0/AT4BHDQAARwBPg0/AT0BDyoAARABPQ0/AT4BHDQAARwBPg0/AT0BD04A",
        "AR8MPwEfzwABEwE+Dj8BMwENMAABDAExDj8BPgEVLAABEwE+Dj8BMwENMAABDAExDj8BPgEVTwABAgEzCj8BMwEC0AABGAE+Dj8BPgEkAQQsAAEEASQBPg4/",
        "AT4BGC4AARgBPg4/AT4BJAEELAABBAEkAT4OPwE+ARhRAAEGATMIPwEzAQbSAAEUAT0PPwE6AR0BAygAAQMBHQE6Dz8BPQEUMAABFAE9Dz8BOgEdAQMoAAED",
        "AR0BOg8/AT0BFFMAAQIBHwE6BD8BOgEfAQLUAAEQATsQPwE8ASIBBCQAAQMBHQE7ED8BOwEPMgABEAE7ED8BPAEiAQQkAAEDAR0BOxA/ATsBD1YAAQEBDgIX",
        "AQ4BAdcAAQwBORE/ATwBJwEQIAABEAEnATwRPwE5AQs0AAEMATkRPwE8AScBECAAARABJwE8ET8BOQEL/wA2AAEHATETPwE4ASEBDQEBGAABAQENASEBOBM/",
        "ATEBBzYAAQcBMRM/ATgBIQENAQEYAAEBAQ0BIQE4Ez8BMQEH/wA4AAEBASIVPwE7ASsBGwELAQEQAAEBAQwBGwErATsVPwEiAQE4AAEBASIVPwE7ASsBGwEL",
        "AQEQAAEBAQwBGwErATsVPwEiAQH/ADsAARMBOhc/AT4BNgEtASMBGwEYARUBEQIOAREBFQEYARsBIwEtATYBPhc/AToBEjwAARMBOhc/AT4BNgEtASMBGwEY",
        "ARUBEQIOAREBFQEYARsBIwEtATYBPhc/AToBEv8APgABBwEtPj8BLQEHPgABBwEtPj8BLQEH/wBBAAETATc6PwE5ARdCAAETATc6PwE5ARf/AEQAAQIBIAE+",
        "Nj8BPgEkAQNEAAECASABPjY/AT4BJAED/wBHAAEKASozPwE+ASkBCkgAAQoBKjM/AT4BKQEK/wBLAAEIASQBPS4/AT4BKAEKTAABCAEkAT0uPwE+ASgBCv8A",
        "TwABCAElATwqPwE7ASUBCFAAAQgBJQE8Kj8BOwElAQj/AFMAAQIBEwEqAT4kPwE+AS4BFwEDVAABAgETASoBPiQ/AT4BLgEXAQP/AFgAAQYBGwEvAT0ePwE9",
        "AS8BGwEGWgABBgEbAS8BPR4/AT0BLwEbAQb/AF4AAQIBDwEdAS4BPhY/AT4BMgEiARMBA2AAAQIBDwEdAS4BPhY/AT4BMgEiARMBA/8AZQABAgEMARUBHwEp",
        "ATIBOgE9CD8BPQE6ATIBKQEfARUBDAECaAABAgEMARUBHwEpATIBOgE9CD8BPQE6ATIBKQEfARUBDAEC/wBxAAEBAQQBCAILAQgBBAEBeAABAQEEAQgCCwEI",
        "AQQBAf8A/wD/AP8A/wD/AP8A/wD/AP8A/wD/AP8A/wD/AP8A/wD/AGcAAQgBFAEeAScBLAEvQjIBLgEsAScBHgEUAQj/AFUAAQoBFwEhASYCKgEmASEBFgEJ",
        "UAABAQESAScBN04/ATcBJwESAQEqAAEGARYBJAEuATYBOwE+SD8BPgE7ATYBLgEkARYBBs0AARABJQE6Cj8BOgElAQ9LAAEGASIBOVQ/ATkBIgEGJQABBQEb",
        "ATJWPwEyARsBBcgAARMBMxA/ATQBFwEBRgABBgElAT1YPwE9ASUBBiEAAQcBJAE9Wj8BPAEjAQfEAAETATYUPwE2ARNEAAEZATtcPwE7ARsBAR0AAQEBGwE8",
        "Xj8BPQEgAQLAAAEKAS0YPwEvAQxAAAEHATFgPwEwAQcbAAEKATNiPwEzAQm9AAEFASQBPhs/ASgBBj0AARIBO2I/AToBEhkAARUBPGQ/ATwBFLoAAQEBGwE7",
        "Hj8BPAEgAQI6AAEXAT5kPwE+ARkXAAEYAT5mPwE+ARq4AAEUATYiPwE2ARQ4AAEcaD8BHBUAARlqPwEbtQABCgEtJj8BLwEMNQABF2o/ARgTAAEVAT5qPwE+",
        "ARSyAAEFASQBPik/ASgBBjIAARIBPmo/AT4BEhEAAQkBPGw/ATwBCq8AAQIBHgE8FT8COxU/ATwBHgECLwABBwE6bD8BOwEIDwABAQEzbj8BMwEBHQABBAEN",
        "ARQBFhUZAhs1GQEWARQBDQEEPAABFQE3Ez8BOwEkARABAwIAAQMBEAEkATsTPwE3ARUtAAEBATERPwE9AS4BIAEWARFCDQEQARYBIAEuAT0RPwEwAQEOAAEe",
        "cD8BHRkAAQQBGAEoAThUPwE4ASgBFwEENgABDQEwEz8BPAEfAQMIAAEDAR8BPBM/ATABDSsAARsQPwE0ARgBA0oAAQMBGAE0ED8BGw0AAQcBPHA/ATwBBhYA",
        "AQ8BKgE9Wj8BPQEqAQ4yAAEGASYBPhM/ASgBBgwAAQUBJAE+Ez8BKgEHKAABBgE8Dj8BOQEWUAABFgE5Dj8BOwEGDAABJHI/ASMUAAENATBgPwEvAQ0uAAEB",
        "ARsBPBM/ATEBDhAAAQwBLxM/AT0BIAECJgABJQ4/ASsBBFIAAQQBKw4/ASULAAEFAT1yPwE8AQURAAEDASVjPwE+ASUBAysAARMBNxM/ATgBFxQAARMBNhM/",
        "ATgBFyQAAQYBPQ0/ASRWAAEiDT8BPQEGCgABG3Q/ARoQAAELATRmPwE1AQwoAAENATATPwE8ASABAhYAAQEBGwE7Ez8BMgEOIgABIg0/ASJYAAEjDT8BIgoA",
        "ATJ0PwEyDwABEwE9aD8BPQETJQABBgEmFD8BKAEGGgABBQEkAT4TPwEqAQgfAAEBATkMPwErWgABKww/ATkBAQgAAQZ2PwEGDQABFgE+aj8BPgEWIgABAgEd",
        "ATwTPwEvAQweAAEKAS0TPwE9ASIBAx0AARIMPwE5AQRaAAEEATkMPwESCAABFnY/ARUMAAETAT5sPwE+ARQgAAEVATcTPwE2ARUiAAERATUTPwE4ARkcAAEn",
        "DD8BFVwAARYMPwEmCAABJHY/ASMLAAEMAT1uPwE9AQsdAAENATATPwE8ASABAiQAAQEBGwE7Ez8BMgEPGgABNws/ATReAAE0Cz8BNggAAS52PwEtCgABAwE1",
        "cD8BNgEDGgABBwEmFD8BKAEGKAABBAEkAT4TPwEqAQgXAAEIDD8BGF4AARgMPwEHBwABN3Y/ATYKAAElDz8BPAEuASIBHBAZAR0KPwEdMBkBHAEiAS4BPQ8/",
        "ASQYAAECASABPRM/AS4BCywAAQsBLhM/AT0BIAECFQABFAs/AT0BA14AAQMBPQs/ARQHAAE7dj8BOgkAAQ0OPwEzARcBAhMAAQYKPwEGMwABAgEXATMNPwE+",
        "AQwWAAENATUTPwE2ARUwAAERATQTPwE3AQ8UAAEeCz8BLmAAAS8LPwEdBwABPnY/AT0JAAEvDD8BPAEYFgABBgo/AQY2AAEZATwMPwEuFQABHQE+Ej8BOwEc",
        "AQEyAAEBARwBOxI/AT4BHRMAAScLPwEgYAABIAs/AScHAHg/CAABDww/ATYBCRcAAQYKPwEGNwABCQE2DD8BDhMAASMSPwE+ASYBBTYAAQQBIgE+Ej8BJBIA",
        "ASwLPwEWYAABFgs/ASsHAHg/CAABKgs/ATYBBRgAAQYKPwEGOAABBgE2Cz8BKhIAASYSPwEtAQo6AAEKAS0SPwElEQABLws/ARBgAAEQCz8BLwcAeD8HAAEE",
        "AT0KPwE7AQkZAAEGCj8BBjkAAQkBPAo/AT0BBBAAARwRPwE1ARI+AAESATURPwEbEAABMgs/AQ1gAAENCz8BMgcAeD8HAAEYCz8BGBoAAQYKPwEGOgABGQs/",
        "ARcPAAEPAT4PPwE7ARsBAUAAAQEBGwE7Dz8BPgEODwABMgs/AQ1gAAENCz8BMgcAeD8HAAEoCj8BMxsAAQYKPwEGOwABNAo/ASgOAAEBATUOPwE+ASYBBUQA",
        "AQQBIgE9Dj8BNAEBDgABMgs/AQ1gAAENCz8BMgcAeD8HAAE4Cj8BFxsAAQYKPwEGOwABFwo/ATgOAAEdDj8BLQEKSAABCgEtDj8BHA4AATILPwENYAABDQs/",
        "ATIHAHg/BgABBAo/ATwBAhsAAQYKPwEGOwABAwE9Cj8BAwwAAQIBOQw/ATUBEkwAARIBNQw/ATgBAQ0AATILPwENYAABDQs/ATIHAHg/BgABDQo/AS4cAAEG",
        "Cj8BBjwAAS4KPwENDAABGAw/ASEBAU4AAQEBIQw/ARcNAAEyCz8BDWAAAQ0LPwEyBwB4PwYAARQKPwEiHAABBgo/AQY8AAEjCj8BEwwAAS4LPwEXUgABGAs/",
        "AS0NAAEyCz8BDWAAAQ0LPwEyBwB4PwYAARYKPwEcHAABBgo/AQY8AAEcCj8BFgsAAQMBPgo/ASBUAAEhCj8BPQEDDAABMgs/AQ1gAAENCz8BMgcAeD8GAAEZ",
        "Cj8BGRwAAQYKPwEGPAABGQo/ARkLAAETCj8BNgEBVAABAgE3Cj8BEwwAATILPwENYAABDQs/ATIHAHg/BgABGQo/ARkcAAEGCj8BBjwAARkKPwEZCwABHgo/",
        "ARtWAAEcCj8BHgwAATILPwENYAABDQs/ATIHAC0/AcYB2QLjAdkBxhI/AcYB2QLjAdkBxi0/BgABGQo/ARkcAAEGCj8BBjwAARkKPwEZCwABKQo/AQckAAEC",
        "AQ8BHQEnATABNAI3ATQBMAEnAR0BDwEBJAABCAo/ASgMAAEyCz8BDSEAAQMBFwIkARcBAxIAAQMBFwIkARcBAyEAAQ0LPwEyBwArPwHBAeEB/QT/Af0B4QHB",
        "Dj8BwQHhAf0E/wH9AeEBwSs/BgABGQo/ARkcAAEGCj8BBjwAARkKPwEZCwABMQk/ATkiAAECARQBKwE9DD8BPQErARQBASIAAToJPwEwDAABMgs/AQ0gAAES",
        "ATkEPwE5ARIQAAESATkEPwE5ARIgAAENCz8BMgcAKj8BwgHsCP8B6wHBDD8BwQHrCP8B7AHCKj8GAAEZCj8BGRwAAQYKPwEGPAABGQo/ARkLAAE0CT8BMSAA",
        "AQMBGwE4Ej8BOgEgAQQgAAExCT8BNAwAATILPwENHwABFQE+Bj8BPgEQDgABEAE+Bj8BPgEVHwABDQs/ATIHACk/AcEB7Ar/Ad0MPwHdCv8B7AHBKT8GAAEZ",
        "Cj8BGRwAAQYKPwEGPAABGQo/ARkLAAE3CT8BLR8AARMBOBY/ATkBFx8AAS4JPwE3DAABMgs/AQ0eAAEUAT4IPwE1DgABNQg/AT4BFB4AAQ0LPwEyBwAoPwHB",
        "AesL/wH6AcIKPwHCAfoL/wHrAcEoPwYAARkKPwEZHAABBgo/AQY8AAEZCj8BGQsAATkJPwEsHQABBQEtGj8BLAEFHQABLAk/ATkMAAEyCz8BDR0AARMBPgo/",
        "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",
        "AcEoPwYAARkKPwEZHAABBgo/AQY8AAEZCj8BGQsAATkJPwEsHQABBQEsGj8BLAEFHQABLAk/ATkMAAEyCz8BDR8AARUBPgY/AT4BEA4AARABPgY/AT4BFR8A",
        "AQ0LPwEyBwApPwHBAewK/wHdDD8B3Qr/AewBwSk/BgABGQo/ARkcAAEGCj8BBjwAARkKPwEZCwABNwk/AS4fAAETATgWPwE5ARcfAAEuCT8BNwwAATILPwEN",
        "IAABEgE5BD8BOQESEAABEgE5BD8BOQESIAABDQs/ATIHACo/AcIB7Aj/AesBwQw/AcEB6wj/AewBwio/BgABGQo/ARkcAAEGCj8BBjwAARkKPwEZCwABNAk/",
        "ATEgAAECARkBOBI/ATkBHQECIAABMgk/ATQMAAEyCz8BDSEAAQMBFwIkARcBAxIAAQMBFwIkARcBAyEAAQ0LPwEyBwArPwHBAeEB/QT/Af0B4QHBDj8BwQHh",
        "Af0E/wH9AeEBwSs/BgABGQo/ARkcAAEGCj8BBjwAARkKPwEZCwABMAk/AToiAAEBARQBKgE8DD8BPAEqARMBASIAAToJPwEwDAABMgs/AQ1gAAENCz8BMgcA",
        "LT8BxgHZAuMB2QHGEj8BxgHZAuMB2QHGLT8GAAEZCj8BGRwAAQYKPwEGPAABGQo/ARkLAAEpCj8BCCQAAQEBDwEdASYBMAE0AjcBNAEwASYBHQEPAQEkAAEJ",
        "Cj8BKAwAATILPwENYAABDQs/ATIHAHg/BgABGQo/ARkcAAEGCj8BBjwAARkKPwEZCwABHgo/AR1WAAEeCj8BHQwAATILPwENYAABDQs/ATIHAHg/BgABGQo/",
        "ARkcAAEGCj8BBjwAARkKPwEZCwABEgo/ATgBAlQAAQIBOAo/ARIMAAEyCz8BDWAAAQ0LPwEyBwB4PwYAARYKPwEcHAABBgo/AQY8AAEcCj8BFgsAAQMBPQo/",
        "ASRUAAElCj8BPQECDAABMgs/AQ1gAAENCz8BMgcAeD8GAAEUCj8BIhwAAQYKPwEGPAABIwo/ARMMAAEsCz8BHFIAAR0LPwErDQABMgs/AQ1gAAENCz8BMgcA",
        "eD8GAAENCj8BLhwAAQYKPwEGPAABLwo/AQ0MAAEWDD8BJgEDTgABAwEmDD8BFg0AATILPwENYAABDQs/ATIHAHg/BgABBAo/AT0BAhsAAQYKPwEGOwABAwE9",
        "Cj8BAwwAAQEBNww/ATgBFUwAARUBOAw/ATcBAQ0AATILPwENYAABDQs/ATIHAHg/BwABOAo/ARcbAAEGCj8BBjsAARgKPwE3DgABGg4/ATABDEgAAQwBMA4/",
        "ARkOAAEyCz8BDWAAAQ0LPwEyBwB4PwcAASgKPwE0GwABBgo/AQY7AAE0Cj8BKA4AAQEBMg8/ASgBBkQAAQUBJAE+Dj8BMwEBDgABMgs/AQ1gAAENCz8BMgcA",
        "eD8HAAEXCz8BGRoAAQYKPwEGOgABGgs/ARcPAAEKAT0PPwE8ASABAkAAAQEBGwE8Dz8BPQELDwABLws/ARBgAAERCz8BLwcAeD8HAAEEAT0KPwE8AQkZAAEG",
        "Cj8BBjkAAQoBPAo/AT0BAxAAARkRPwE3ARU+AAEVATcRPwEZEAABLAs/ARZgAAEWCz8BKwcAeD8IAAEqCz8BNgEGGAABBgo/AQY4AAEGATYLPwEpEgABHxI/",
        "ATEBDjoAAQwBMBI/AR4RAAEnCz8BIGAAASALPwEnBwB4PwgAAQ4MPwE2AQkXAAEGCj8BBjcAAQoBNww/AQ4TAAEgEz8BJwEGNgABBgEnEz8BIBIAAR4LPwEu",
        "YAABLws/AR0HAAE+dj8BPQkAAS8MPwE8ARkWAAEGCj8BBjYAARoBPAw/AS4VAAEVAT0SPwE8ASABAjIAAQEBGwE8Ej8BPQEXEwABFAs/AT0BA14AAQQBPQs/",
        "ARQHAAE7dj8BOgkAAQ0BPg0/ATQBFwEDEwABBgo/AQYzAAEDARcBNA0/AT4BDBYAAQwBMhM/ATcBFTAAARUBNxM/ATEBCxQAAQgMPwEYXgABGQw/AQcHAAE2",
        "dj8BNgoAASUPPwE9AS8BIwEcEBkBHQo/AR0wGQEcASMBLwE9Dz8BJBkAARsBOxM/ATABDCwAAQwBMBM/ATsBGxcAATcLPwE1XgABNAs/ATYIAAEudj8BLQoA",
        "AQMBNXA/ATUBAhoAAQQBJAE+Ez8BKgEHKAABBgEmAT4TPwEoAQUYAAEnDD8BFlwAARcMPwEmCAABJHY/ASMLAAELATxuPwE8AQsdAAEKAS0TPwE8ASABAiQA",
        "AQEBGwE8Ez8BLwELGgABEgw/ATkBBFoAAQQBOQw/AREIAAEWdj8BFQwAAREBPmw/AT4BEiAAAREBNBM/ATgBFyIAARMBNxM/ATYBFRwAAQEBOQw/AStaAAEs",
        "DD8BOQEBCAABBnY/AQYNAAEWAT5qPwE+ARUiAAEBARkBOhM/ATEBDh4AAQwBMBM/ATsBHQECHgABIg0/ASNYAAEjDT8BIQoAATJ0PwExDwABEgE8aD8BPAES",
        "JQABBAEkAT4TPwEqAQcaAAEGASYBPhM/ASgBBSAAAQYBPQ0/ASRWAAEiDT8BPQEGCgABG3Q/ARoQAAEKATRmPwE1AQsoAAEKAS0TPwE8ASABAhYAAQEBGwE8",
        "Ez8BLwELIwABJQ4/ASsBBFIAAQQBLA4/ASQLAAEFATxyPwE8AQURAAEDASQBPmI/AT4BJAECKwABEQE0Ez8BOAEXFAABEwE3Ez8BNgEVJQABBgE7Dj8BOQEW",
        "UAABFwE5Dj8BOwEFDAABI3I/ASMUAAEMAS5gPwEuAQwuAAEBARkBOhM/ATEBDhAAAQwBMBM/ATsBHQECJwABGxA/ATQBGAEDSgABBAEZATQQPwEaDQABBwE8",
        "cD8BPAEGFgABDgEqAT1aPwE9ASkBDTIAAQQBJAE+Ez8BKgEHDAABBgEmAT4TPwEoAQUpAAEBATARPwE9AS4BIAEWARFCDQERARYBIAEvAT0RPwEwAQEOAAEd",
        "cD8BHBkAAQQBFwEoAThUPwE3ASgBFwEDNgABCwEuEz8BPAEfAQMIAAEDAR8BPBM/AS4BCywAAQcBOmw/ATsBCA8AAQEBM24/ATMBAR0AAQMBDQETARYVGQIb",
        "NRkBFgETAQ0BAzwAARMBNhM/ATsBJAEQAQMCAAEDARABJAE7Ez8BNgETLwABEgE+aj8BPgEREQABCQE8bD8BPAEKrwABAQEcATsVPwI7FT8BOwEcAQExAAEX",
        "aj8BGBMAARQBPmo/AT4BE7IAAQQBJAE+KT8BKAEFNAABHGg/ARwVAAEZaj8BGbUAAQoBLSY/AS8BCzcAARcBPmQ/AT4BGRcAARgBPmY/AT4BGbgAARMBNiI/",
        "ATYBEzoAARIBOmI/AToBERkAARQBPGQ/ATwBE7oAAQEBGQE6Hj8BOwEdAQI8AAEHATBgPwEwAQcbAAEJATNiPwEzAQm9AAEEASQBPhs/ASgBBUAAARcBOlw/",
        "ATsBGwEBHQABAQEbATxePwE9ASABAcAAAQoBLRg/AS8BC0MAAQYBJQE9WD8BPQEkAQUhAAEGASMBPFo/ATwBIwEGxAABEwE1FD8BNQETRwABBgEiATlUPwE5",
        "ASEBBiUAAQUBGwExVj8BMQEaAQTIAAETATIQPwE0ARcBAUoAAQEBEgEmATZOPwE2ASYBEgEBKgABBQEVASMBLQE1ATsBPkg/AT4BOwE1AS0BIwEVAQXNAAEP",
        "ASUBOQo/ATkBJAEPUQABBwEUAR0BJwErAS5CMgEuASsBJwEdARQBB/8AVQABCQEWASEBJgIqASUBIQEWAQn/AP8A/wD/AP8A/wD/AP8A/wD/AP8A/wD/APkA",
        "AQMBFQEmAS0BMxQ3ATMBLAEmARUBA/8A4QABDAEsAT4cPwE9ASwBDGoAAQIBDgEaASACJAEgARoBDgECcQABAQEEEAgBBAEB4wABBwEpIj8BKQEGZQABAwEX",
        "AS0BPgg/AT4BLQEXAQNpAAEDARUBJwEyAT0UPwE9ATIBJgEVAQPdAAEMATgkPwE5AQ5iAAEFASABOw4/ATwBJAEGZQABBwEmAT0cPwE9ASYBB4gAAQEBCwEW",
        "ARsBHgEdARkBEAEESQABFQE9Jj8BPQEUXwABAQEbATsSPwE8ASABAmIAAR4BPSA/AT0BHYQAAQEBFQEqATwIPwEyAR8BB0UAAQ0BPSg/AT0BDl0AARMBNhY/",
        "ATgBF18AAQMBKiQ/ASoBAoAAAQIBHQE5DT8BPgEqAQlCAAEHATkqPwE5AQZaAAEMAS8aPwEvAQxdAAEsJj8BLQEBfgABEwE3ET8BPQEgAQJAAAEpLD8BKFgA",
        "AQYBJx4/AScBBloAASEoPwEgfAABAwEnFT8BNwERPgABDC4/AQxVAAECAR4BPCA/ATwBHgECVwABCwE+KD8BPgELegABBgEyFz8BPgEdPQABLAw/AT4BOBI3",
        "ATgBPgw/AStUAAEVATckPwE3ARVWAAEsKj8BLHkAAQkBNho/ASYBAToAAQMBPgo/AS8BEAEBFAABAQERAS8KPwE9AQNRAAEMATAoPwExAQ5TAAEILD8BCXcA",
        "AQ8BOxw/AS0BAjkAARUKPwEjGgABIwo/ARVPAAEGASYBPis/ASoBB1EAAR4sPwEddgABDwE8Hj8BLgECOAABJgk/AS8cAAEvCT8BJU0AAQEBGwE8Lj8BPQEg",
        "AQJPAAEyCz8BMwEmEiIBJgEzCz8BMnUAAQ8BPCA/ASsBATcAAS0JPwEQHAABEQk/ASxMAAETATcyPwE4ARdNAAEGCj8BPgESFgABEgE+Cj8BBnMAAQ8BPCI/",
        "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",
        "ASoYAAEBAThYPwE4AQE/AAEBAR0BOyA/ATsBHQEBSAABBgE6Rj8BOQEFIAABKio/AT0BEQ4AAQo4PwEjGQABGVg/ARlCAAEFASYBPhw/AT4BJgEFSwABDwE+",
        "RD8BPgEQIQABEyk/ATwBEBAAATU3PwEPGgABLVY/ASxFAAELAS8aPwEvAQtOAAEcRD8BGyMAATMnPwE6AQ8RAAERNj8BKhsAAQQBNFQ/ATUBBEcAAREBNRY/",
        "ATYBFVEAASBCPwEgJAABCAE6Iz8BOgEyASEBBRMAARYBPDM/ASoBAhwAAQcBNVI/ATQBB0kAAQEBGwE7Ej8BPAEgAQJTAAETATs+PwE8ARQmAAENATUVPwE8",
        "ATcBMgEtASgBIwEeARkBFAEPAQoBBQEBGAABBgEdASkvKgEjAQ8fAAEEAS1QPwEsAQRMAAEDAR0BOw4/ATwBIgEFVgABCgEvPD8BLwEJKAABAgEfATUGPwE+",
        "ATkBNAEvASoBJQEgARsBFgERAQwBBwECegABGQE5TD8BOAEZUAABAwEXAS0BPgg/AT0BLAEXAQNaAAEMASgBPjc/ASwBDi0AAQgBDwERAQ4BCQEDiAABAQEX",
        "ATRIPwE0ARkBAlQAAQIBDQEaAR8BJAEjAR8BGQENAQFfAAEIARgBKAE3MD8BNwEoARgBCMAAAQ4BHAErATpAPwE5ASsBHAEOxAABAwEHAQwBESgVAREBDAEH",
        "AQPIAAEEAQgBDAEROBUBEQEMAQgBBP8A/wD/AP8A/wD/AP8A/wD/AP8A/wD/AP8A/wBYAAFGAVkBaAFuAXQUdwFxAWsBYwFRAUH/AOEAAVMBcR1/AXsBZgFH",
        "/wDdAAFMAXAhfwF9AWIBQlAAAQkBGAEkAioBKAEgARUBBv8AgQABVQF9JH8BcwFITQABEgEuCT8BMwEcAQb/AH0AAV8nfwF5AUxKAAECASQNPwE+ASgBCf8A",
        "egABWCl/AXkBR0gAAQMBMhA/AT4BKAEJ/wB3AAFPAX4qfwFxAUFGAAEBATATPwE+ASIBA/8AdAABQQF0LH8BXEYAASAWPwE4ARX/AHMAAVktfwF7AUREAAEJ",
        "AT4YPwEqAQb/AHEAAXgMfwF9E3cBeQ1/AV9EAAEmGj8BPAEdAQH/AG4AAU8LfwFoAUwVAAFCAVUBdQp/AXRDAAEEATwcPwEyAQz/AG0AAWIKfwFXGQABQwFt",
        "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",
    })
    local palette64=table.concat({
        "////AP///wT///8I////DP///xD///8U////GP///xz///8g////JP///yj///8t////Mf///zX///85////Pf///0H///9F////Sf///03///9R////Vf//",
        "/1n///9d////Yf///2X///9p////bf///3H///91////ef///33///+C////hv///4r///+O////kv///5b///+a////nv///6L///+m////qv///67///+y",
        "////tv///7r///++////wv///8b////K////zv///9L////X////2////9/////j////5////+v////v////8/////f////7/////1FOYQBRTmEEUU5hCFFO",
        "YQxRTmEQUU5hFFFOYRhRTmEcUU5hIFFOYSRRTmEoUU5hLVFOYTFRTmE1UU5hOVFOYT1RTmFBUU5hRVFOYUlRTmFNUU5hUVFOYVVRTmFZUU5hXVFOYWFRTmFl",
        "UU5haVFOYW1RTmFxUU5hdVFOYXlRTmF9UU5hglFOYYZRTmGKUU5hjlFOYZJRTmGWUU5hmlFOYZ5RTmGiUU5hplFOYapRTmGuUU5hslFOYbZRTmG6UU5hvlFO",
        "YcJRTmHGUU5hylFOYc5RTmHSUU5h11FOYdtRTmHfUU5h41FOYedRTmHrUU5h71FOYfNRTmH3UU5h+1FOYf935K0Ad+StBHfkrQh35K0Md+StEHfkrRR35K0Y",
        "d+StHHfkrSB35K0kd+StKHfkrS135K0xd+StNXfkrTl35K09d+StQXfkrUV35K1Jd+StTXfkrVF35K1Vd+StWXfkrV135K1hd+StZXfkrWl35K1td+StcXfk",
        "rXV35K15d+StfXfkrYJ35K2Gd+StinfkrY535K2Sd+StlnfkrZp35K2ed+StonfkraZ35K2qd+StrnfkrbJ35K22d+Stunfkrb535K3Cd+Stxnfkrcp35K3O",
        "d+St0nfkrdd35K3bd+St33fkreN35K3nd+St63fkre935K3zd+St93fkrft35K3///////38///7+f7/+fb+//jz/v/28P7/9O39//Lq/f/w5/3/7uT9/+zh",
        "/P/q3vz/6dv8/+fY/P/l1fv/49L7/+HP+//fzPv/3cn6/9vG+v/aw/r/2MD6/9a9+f/Uuvn/0rf5/9C0+f/Osfj/zK74/8ur+P/JqPj/x6X3/8Wi9//Dnvf/",
        "wZv3/7+Y9v+9lfb/vJL2/7qP9v+4jPX/ton1/7SG9f+yg/X/sID0/6599P+tevT/q3f0/6l08/+ncfP/pW7z/6Nr8/+haPL/n2Xy/55i8v+cX/L/mlzx/5hZ",
        "8f+WVvH/lFPx/5JQ8P+QTfD/j0rw/41H8P+LRO//iUHv/w==",
    })
    local slots={plus=0,close=1,check=2,info=3,code=4,codeActive=5,sidebar=6,settings=7,settingsActive=8,trash=9,edit=10,paste=11,pasteplay=12,play=13}
    local filename=storage.cache.."KRNL_IconAtlas_Line_bca9a535961c.png"
    local state="idle"
    local uri,editable,probe
    local pending={}
    local decode=decodeImage

    local function apply(label,fallback)
        if life.closed or not label.Parent then return end
        local ok=false
        if state=="asset" then ok=pcall(function() label.Image=uri end)
        elseif state=="editable" then ok=pcall(function() label.ImageContent=Content.fromObject(editable) end) end
        if ok then
            label.Visible=true
            if fallback and fallback.Parent then fallback:Destroy() end
        end
        return ok
    end
    local function finish(mode)
        state=mode
        if probe then probe:Destroy(); probe=nil end
        for label,fallback in pairs(pending) do apply(label,fallback) end
        table.clear(pending)
    end
    local function useEditable()
        if life.closed then return end
        local candidate
        local ok=pcall(function()
            candidate=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(512,512)})
            assert(candidate,"Atlas allocation failed")
            local packed=decode(rgba64); local palette=decode(palette64); local pixels=buffer.create(512*512*4); local p=0
            for i=1,#packed,2 do
                local n,index=packed:byte(i,i+1)
                local r,g,b,a=palette:byte(index*4+1,index*4+4)
                local value=r+g*256+b*65536+a*16777216
                for j=1,n do buffer.writeu32(pixels,p,value); p=p+4 end
            end
            assert(p==512*512*4,"Invalid icon atlas")
            candidate:WritePixelsBuffer(Vector2.zero,Vector2.new(512,512),pixels)
            editable=candidate
        end)
        if not ok and candidate then candidate:Destroy() end
        if life.closed then if editable then editable:Destroy(); editable=nil end; return end
        finish(ok and editable and "editable" or "fallback")
    end
    local function start(root)
        state="loading"
        task.spawn(function()
            if life.closed then return end
            if type(getcustomasset)=="function" then
                local ok,value=pcall(function()
                    local data=decode(png64); local valid=false
                    if type(readfile)=="function" then
                        local readOk,old=pcall(readfile,filename); valid=readOk and old==data
                    elseif type(writefile)~="function" and type(isfile)=="function" then
                        local existsOk,exists=pcall(isfile,filename); valid=existsOk and exists
                    end
                    if not valid then
                        assert(type(writefile)=="function","No atlas cache writer")
                        assert(writefile(filename,data)~=false,"Atlas write failed")
                    end
                    storage.cleanCache("KRNL_IconAtlas_Line_bca9a535961c.png",data)
                    return getcustomasset(filename)
                end)
                if life.closed then return end
                if ok and type(value)=="string" and value~="" then
                    uri=value
                    local top=root:FindFirstAncestorOfClass("ScreenGui")
                    if top then
                        probe=make("ImageLabel",{Name="AtlasLoadProbe",Size=size(1,1),BackgroundTransparency=1,ImageTransparency=1,Image=uri},top)
                        for _=1,50 do
                            if life.closed or not probe or not probe.Parent then return end
                            if probe.IsLoaded then finish("asset"); return end
                            task.wait(.05)
                        end
                    end
                end
            end
            useEditable()
        end)
    end
    attachArt=function(root,name,tint,makeFallback,expanded)
        local slot=slots[name]
        if slot==nil then return end
        local label=make("ImageLabel",{Name="CachedAtlasIcon",BackgroundTransparency=1,BorderSizePixel=0,
            Position=UDim2.fromScale(.5,.5),AnchorPoint=Vector2.new(.5,.5),Size=UDim2.fromScale(expanded or 1,expanded or 1),
            ImageRectOffset=Vector2.new(slot%4*128,math.floor(slot/4)*128),ImageRectSize=Vector2.new(128,128),
            ImageColor3=tint or Color3.new(1,1,1),ScaleType=Enum.ScaleType.Stretch,ZIndex=3,Visible=false},root)
        if state=="idle" or state=="loading" then
            pending[label]=makeFallback()
            if state=="idle" then start(root) end
        elseif not apply(label) then makeFallback() end
        return label
    end
    local orbTextures,orbTried={},{}
    local function orbPixel(dx,dy,radius,launcher)
        local r=math.sqrt(dx*dx+dy*dy)
        local d=math.max(0,r-1)
        local cover=math.clamp(.5+(1-r)*radius,0,1)
        local u=math.clamp((1.62-r)/.26,0,1)
        local fog=(launcher and .34 or .43)*math.exp(-(launcher and 13 or 9)*d*d)*u*u*(3-2*u)
        local a=cover+(1-cover)*fog
        local w=cover/math.max(a,.00001)
        local inner=math.max(0,1-r)
        local soft=math.exp(-5.4*inner*inner)
        local lip=math.exp(-200*inner*inner)
        local sideLight=launcher and (.90+.10*dx-.05*dy) or (.87+.13*dy+.06*dx)
        local k=(.76*soft+.24*lip)*sideLight
        local red=(launcher and 71 or 77)+96*k
        local green=(launcher and 22 or 20)+50*k
        local blue=(launcher and 124 or 117)+97*k
        return 156+(red-156)*w,59+(green-59)*w,230+(blue-230)*w,a
    end
    local function orbImage(launcher)
        local key=launcher and 2 or 1
        if orbTried[key] then return orbTextures[key] end
        orbTried[key]=true
        local candidate
        local ok=pcall(function()
            local n=256
            candidate=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(n,n)})
            assert(candidate)
            local pixels=buffer.create(n*n*4)
            local radius=n*54/176
            for y=0,n-1 do
                local dy=(y+.5-n/2)/radius
                for x=0,n-1 do
                    local r,g,b,a=orbPixel((x+.5-n/2)/radius,dy,radius,launcher)
                    local p=(y*n+x)*4
                    buffer.writeu8(pixels,p,math.floor(r+.5))
                    buffer.writeu8(pixels,p+1,math.floor(g+.5))
                    buffer.writeu8(pixels,p+2,math.floor(b+.5))
                    buffer.writeu8(pixels,p+3,math.floor(a*255+.5))
                end
            end
            candidate:WritePixelsBuffer(Vector2.zero,Vector2.new(n,n),pixels)
            orbTextures[key]=candidate
        end)
        if not ok and candidate then candidate:Destroy() end
        return orbTextures[key]
    end
    roundOrb=function(root,launcher)
        root.BackgroundTransparency=1
        local image=orbImage(launcher)
        if image then
            local label=make("ImageLabel",{Name="SmoothOrb",AnchorPoint=Vector2.new(.5,.5),
                Position=UDim2.fromScale(.5,.5),Size=UDim2.fromScale(176/108,176/108),
                BackgroundTransparency=1,ZIndex=2},root)
            if pcall(function() label.ImageContent=Content.fromObject(image) end) then return end
            label:Destroy()
        end
        local field=frame(root,0,0,176,176,C.bg,nil,1)
        field.BackgroundTransparency=1; field.AnchorPoint=Vector2.new(.5,.5)
        field.Position=UDim2.fromScale(.5,.5); field.Size=UDim2.fromScale(176/108,176/108)
        local rows=120
        local strips={}
        for i=1,rows do
            local y=((i-.5)/rows-.5)*176/54
            local keys,colors={},{}
            local edge=math.sqrt(math.max(0,1-y*y))
            local half=88/54
            local distances=edge>.32 and {0,.27*edge,.56*edge,.8*edge,edge-.058,edge-.018,edge+.018,edge+.135,edge+.31,half}
                or {0,.1,.2,.32,.46,.62,.8,1,1.28,half}
            for j=-9,9 do
                local x=math.sign(j)*distances[math.abs(j)+1]
                local t=j==-9 and 0 or j==9 and 1 or .5+x/(2*half)
                local r,g,b,a=orbPixel(x,y,rows*54/176,launcher)
                keys[#keys+1]=NumberSequenceKeypoint.new(t,1-math.clamp(a,0,1))
                colors[#colors+1]=ColorSequenceKeypoint.new(t,Color3.fromRGB(r,g,b))
            end
            local strip=make("Frame",{BorderSizePixel=0,Position=UDim2.fromScale(0,(i-1)/rows),
                Size=UDim2.fromScale(1,1/rows),BackgroundColor3=Color3.new(1,1,1)},field)
            make("UIGradient",{Color=ColorSequence.new(colors),Transparency=NumberSequence.new(keys)},strip)
            strips[i]=strip
        end
        local function alignRows()
            local h=math.max(1,math.floor(field.AbsoluteSize.Y+.5))
            for i,strip in ipairs(strips) do
                local a=math.floor((i-1)*h/rows+.5)
                local b=math.floor(i*h/rows+.5)
                strip.Position=UDim2.fromScale(0,a/h)
                strip.Size=UDim2.fromScale(1,(b-a)/h)
                strip.Visible=b>a
            end
        end
        field:GetPropertyChangedSignal("AbsoluteSize"):Connect(alignRows)
        alignRows()
    end

    releaseArt=function()
        for _,texture in pairs(orbTextures) do texture:Destroy() end
        table.clear(orbTextures)
        table.clear(pending)
        if probe then probe:Destroy(); probe=nil end
        if editable then editable:Destroy(); editable=nil end
        state="fallback"
    end
end

local function icon(p,name,x,y,px,c,z)
    local root=frame(p,x,y,px,px,C.panel,nil,z or 3); root.BackgroundTransparency=1
    if name=="search" then
        -- 搜索框内：空心标准放大镜（圆环 + 柄）
        local v=frame(root,0,0,36,36,C.panel,nil,2); v.BackgroundTransparency=1
        make("UIScale",{Scale=px/36},v)
        outline(v,7,6,15,15,c,9,3.2)
        -- 柄起点移到镜面外缘（圆心14.5,13.5 半径7.5+描边≈9.1）：原先(18,18)距圆心仅5.7，伸进镜里
        -- 保持 45°（斜率1，dx=dy=6.5）与 × 的斜线平行
        line(v,20.5,19.5,27,26,c,3.6)
        return root
    end
    if name=="searchNav" or name=="searchNavActive" then
        -- 导航栏放大镜：未选中=空心环+短柄；选中(searchNavActive)=中心多一个实心圆点（对齐视频）
        local v=frame(root,0,0,36,36,C.panel,nil,2); v.BackgroundTransparency=1
        make("UIScale",{Scale=px/36},v)
        outline(v,7,6,15,15,c,9,3)            -- 外环
        if name=="searchNavActive" then
            frame(v,11.5,10.5,7,7,c,3.5,3)    -- 仅选中态：中心实心圆点
        end
        line(v,19,19,25,25,c,3.2)             -- 右下短柄
        return root
    end
    if name=="logo" then
        renderLogo(root,c)
        return root
    end
    local function makeFallback()
    local v=frame(root,0,0,32,32,C.panel,nil,2); v.BackgroundTransparency=1
    make("UIScale",{Scale=px/32},v)
    local t=2.6
    if name=="back" then
        path(v,{{18,6},{8,16},{18,26}},c,t); line(v,8,16,26,16,c,t)
    elseif name=="plus" then
        line(v,5,16,27,16,c,3.6); line(v,16,5,16,27,c,3.6)
    elseif name=="close" then
        line(v,9,9,23,23,c,3.8); line(v,23,9,9,23,c,3.8)
    elseif name=="check" then
        outline(v,3,3,26,26,c,14,t); path(v,{{9,16},{14,21},{23,11}},c,t)
    elseif name=="info" then
        outline(v,3,3,26,26,c,14,t); line(v,16,14,16,23,c,t); frame(v,14.5,8,3,3,c,2,3)
    elseif name=="code" or name=="codeActive" then
        outline(v,2,2,28,28,c,6,t)
        path(v,{{13,11},{8,16},{13,21}},c,t); path(v,{{19,11},{24,16},{19,21}},c,t)
    elseif name=="sidebar" then
        outline(v,2,5,28,22,c,5,t); line(v,12,5,12,27,c,t)
    elseif name=="settings" or name=="settingsActive" then
        path(v,{{16,3},{27,9},{27,23},{16,29},{5,23},{5,9},{16,3}},c,t)
        outline(v,11,11,10,10,c,6,t)
    elseif name=="trash" then
        path(v,{{8,10},{10,28},{22,28},{24,10}},c,t); line(v,5,9,27,9,c,t)
        path(v,{{12,9},{12,5},{20,5},{20,9}},c,t)
        line(v,14,14,14,23,c,t); line(v,18,14,18,23,c,t)
    elseif name=="edit" then
        path(v,{{3,22},{3,29},{10,29},{29,10},{29,8},{23,3},{3,22}},c,t)
        line(v,17,29,29,29,c,t)
    elseif name=="paste" or name=="pasteplay" then
        outline(v,5,7,21,22,c,4,t); outline(v,11,3,9,7,c,3,t)
        if name=="pasteplay" then
            local bg=frame(v,17,16,15,15,C.panel2,4,4)
            path(bg,{{3,2},{3,13},{12,7},{3,2}},C.green,2.3)
        end
    elseif name=="play" then
        path(v,{{6,5},{6,27},{8,29},{28,17},{28,15},{8,3},{6,5}},c,t)
    elseif name=="star" then
        -- 空心五角星（保存的脚本项图标，对齐视频）
        path(v,{{16,3},{19.2,11.5},{28.4,12},{21.2,17.7},{23.6,26.5},{16,21.5},{8.4,26.5},{10.8,17.7},{3.6,12},{12.8,11.5},{16,3}},c,t)
    end
    return v
    end
    -- star 不在 atlas 图集中，直接走 fallback 绘制
    if name=="star" then makeFallback(); return root end
    local tint=(name=="codeActive" or name=="pasteplay") and Color3.new(1,1,1) or c
    attachArt(root,name,tint,makeFallback)
    return root
end

local gui=make("ScreenGui",{Name="KRNL",IgnoreGuiInset=true,ResetOnSpawn=false,
    DisplayOrder=9,ZIndexBehavior=Enum.ZIndexBehavior.Sibling},nil)
do
    local blurOk,blurErr=pcall(function() gui.OnTopOfCoreBlur=true end)
    if not blurOk then warn("[KRNL] OnTopOfCoreBlur: "..tostring(blurErr)) end
    pcall(function() gui.ScreenInsets=Enum.ScreenInsets.None end)
    pcall(function() gui.ClipToDeviceSafeArea=false end)
    pcall(function() gui.SafeAreaCompatibility=Enum.SafeAreaCompatibility.None end)
    local roots={}
    local function addRoot(root)
        if typeof(root)~="Instance" then return end
        for _,existing in ipairs(roots) do if existing==root then return end end
        roots[#roots+1]=root
    end
    if type(gethui)=="function" then
        local ok,root=pcall(gethui)
        if ok then addRoot(root) end
    end
    local coreOk,core=pcall(function() return game:GetService("CoreGui") end)
    if coreOk then addRoot(core) end
    addRoot(parent)
    for _,root in ipairs(roots) do
        local ok,retired=pcall(function()
            local previous=root:FindFirstChild("KRNL")
            if previous and previous:IsA("ScreenGui") then return retire(previous) end
        end)
        if ok and retired==false then gui:Destroy(); return end
    end
    for _,root in ipairs(roots) do
        local ok=pcall(function() gui.Parent=root end)
        if ok and gui.Parent==root then break end
    end
    if not gui.Parent then gui.Parent=parent end
end
storage.start()
local viewport=make("Frame",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Active=false,ClipsDescendants=true},gui)
local stage=frame(viewport,0,0,1536,704,C.bg,nil,1)
stage.Position=UDim2.fromScale(.5,.5); stage.AnchorPoint=Vector2.new(.5,.5)
stage.BackgroundTransparency=1; stage.Active=true; stage.ClipsDescendants=true
local scale=make("UIScale",{Scale=1},stage)
local W,H=1536,704
local compact=false
local prefs={zoom=1,radius=60,borders=true,glows=true,syntax=true,closeNinjaUI=true,keyVerified=false}
local function journal(path,validate)
    local j={path=path,alternate=path..".bak",seq=0,slot=nil,busy=false,blocked=nil}
    j.memory=type(readfile)~="function" or type(writefile)~="function"
    function j.wait()
        local deadline=os.clock()+2
        while j.busy and os.clock()<deadline do task.wait() end
        return not j.busy
    end
    local json=game:GetService("HttpService")
    local function missing(err)
        local m=tostring(err):lower()
        return m:find("not found",1,true) or m:find("does not exist",1,true)
            or m:find("no such file",1,true) or m:find("file not exist",1,true)
            or m:find("cannot find the file",1,true)
    end
    local function read(pathname)
        if type(readfile)~="function" then return nil,"The current environment does not support readfile" end
        local knownFile=false
        if type(isfile)=="function" then
            local ok,exists=pcall(isfile,pathname)
            knownFile=ok and exists==true
            if ok and exists==false then return nil,nil end
        end
        local ok,raw=pcall(readfile,pathname)
        if not ok then
            if not knownFile and missing(raw) then return nil,nil end
            return nil,tostring(raw)
        end
        if type(raw)~="string" then return nil,"File read returned invalid data" end
        local decoded,data=pcall(function() return json:JSONDecode(raw) end)
        if not decoded or type(data)~="table"  then return nil,"Invalid file format" end
        local checked,valid=pcall(validate,data); if not checked or not valid then return nil,"Invalid file fields" end
        local seq=data._revision or 0
        if type(seq)~="number" or seq<0 or seq%1~=0 or seq>=9007199254740991 then return nil,"Invalid file version" end
        return data,nil,seq,raw
    end
    function j.load()
        if j.busy then return nil,"Saving" end
        j.busy=true
        local a,ae,ar=read(j.path)
        local b,be,br=read(j.alternate)
        local old=storage.old[j.path]
        if old and not (a or b or ae or be) then
            local primary,pe,pr,praw=read(old)
            local backup,qe,qr,qraw=read(old..".bak")
            a,b,ar,br=primary,backup,pr,qr
            if not primary and not backup then
                ae,be=pe,qe
            elseif not j.memory then
                local first,second=old,old..".bak"
                local dst,alt=j.path,j.alternate
                if backup and (not primary or qr>pr) then
                    first,second,dst,alt,praw,qraw=second,first,alt,dst,qraw,praw
                end
                if not storage.move(first,dst,praw) then
                    ae="Migration failed; kept "..first
                    warn("[KRNL] "..ae)
                elseif qraw and not storage.move(second,alt,qraw) then
                    warn("[KRNL] Backup migration failed; kept "..second)
                end
            end
        end
        j.busy=false
        j.blocked=ae or be
        local best
        if a and (not b or ar>=br) then j.seq,j.slot,best=ar,j.path,a
        elseif b then j.seq,j.slot,best=br,j.alternate,b end
        j.loaded=best~=nil
        return best,j.blocked

    end
    function j.write(data)
        if j.memory then return true end
        if j.busy then return false,"Saving, please try again later" end
        if j.uncertain then
            local pending=j.uncertain
            j.busy=true
            local ok,raw=pcall(readfile,pending.target)
            j.busy=false
            if not ok or type(raw)~="string" then return false,"Last write could not be verified for now" end
            if raw==pending.encoded then j.seq,j.slot=pending.seq,pending.target
            else
                j.busy=true
                local other,issue=read(pending.target)
                j.busy=false
                if issue then return false,issue end
                if other and (other._revision or 0)>j.seq then return false,"Another version appeared on disk; overwriting was stopped" end
            end
            j.uncertain=nil
        end
        if j.blocked then return false,j.blocked end
        if j.busy then return false,"Saving, please try again later" end
        if type(writefile)~="function" then return false,"The current environment does not support writefile" end
        j.busy=true
        local target=j.slot==j.path and j.alternate or j.path
        local nextSeq=j.seq+1
        local encoded
        local ok,err=pcall(function()
            data._revision=nextSeq
            encoded=json:JSONEncode(data)
            j.uncertain={target=target,encoded=encoded,seq=nextSeq}
            local written,result=pcall(writefile,target,encoded)
            for _=1,2 do
                local readable,raw=pcall(readfile,target)
                if readable and raw==encoded then j.uncertain=nil; return end
            end
            error(written and "Write result pending verification" or tostring(result))

        end)
        if ok then j.seq,j.slot=nextSeq,target end
        j.busy=false
        return ok,err,j.uncertain~=nil
    end
    return j
end
local config={pending=false,dirty=false,warned=false,revision=0}
config.keys={}
do
    local disk=journal(storage.settings,function(data)
        return data.zoom~=nil or data.radius~=nil or data.borders~=nil or data.glows~=nil or data.syntax~=nil or data.closeNinjaUI~=nil or data.keyVerified~=nil
    end)
    local function storageWarning(reason)
        if not config.warned then
            config.warned=true
            warn("[KRNL] Could not save settings: "..tostring(reason))
        end
    end
    local data,reason=disk.load()
    if data then
        if data.zoom==1 or data.zoom==1.25 or data.zoom==1.5 then prefs.zoom=data.zoom end
        if type(data.radius)=="number" and data.radius==data.radius and math.abs(data.radius)<math.huge then
            prefs.radius=math.clamp(math.floor(data.radius/2+.5)*2,0,90)
        end
        for _,key in ipairs({"borders","glows","syntax","closeNinjaUI"}) do
            if type(data[key])=="boolean" then prefs[key]=data[key] end
        end
    elseif reason then storageWarning(reason) end
    function config.flush()
        if not config.dirty then return true end
        if disk.busy then return false end
        if disk.blocked and not disk.memory then
            local recovered=disk.load()
            if recovered and not disk.blocked then
                for key,value in pairs(prefs) do
                    if key~="keyVerified" then
                    local v=recovered[key]
                    if not config.keys[key] and type(v)==type(value) then
                        if key=="zoom" then
                            if v==1 or v==1.25 or v==1.5 then prefs.zoom=v end
                        elseif key=="radius" then
                            if v==v then prefs.radius=math.clamp(math.floor(v/2+.5)*2,0,90) end
                        else prefs[key]=v end
                    end
                    end
                end
                if config.reapply then task.defer(config.reapply) end
            end
        end
        local rev=config.revision
        local ok,err=disk.write({zoom=prefs.zoom,radius=prefs.radius,borders=prefs.borders,glows=prefs.glows,syntax=prefs.syntax,closeNinjaUI=prefs.closeNinjaUI})
        if ok then
            if rev==config.revision then config.dirty=false; table.clear(config.keys) end
            config.warned=false
            if config.dirty and not life.closed and not config.pending then config.changed(true) end
        else storageWarning(err) end
        return ok
    end
    function config.changed(defer,key)
        if key then config.keys[key]=true end
        config.dirty=true; config.revision=config.revision+1
        if not defer then config.flush() end
        if not config.dirty or config.pending then return end
        config.pending=true
        task.delay(.25,function()
            config.pending=false
            if not life.closed then config.flush() end
        end)
    end
    config.wait=disk.wait
end
do
    local generation=0
    local lastEnabled
    local hidden={}
    local function restore()
        for screen in pairs(hidden) do
            pcall(function()
                if screen.Parent and not screen.Enabled then screen.Enabled=true end
            end)
        end
        table.clear(hidden)
    end
    local function hide(screen)
        if screen~=gui and screen.Enabled then
            screen.Enabled=false
            hidden[screen]=true
        end
    end
    local function findScreens(root)
        local main,launcher
        local candidates=0
        for _,screen in ipairs(root:GetChildren()) do
            if screen~=gui and screen:IsA("ScreenGui") then
                if screen:FindFirstChild("Executor",true) and screen:FindFirstChild("Scripthub",true)
                    and screen:FindFirstChild("Sidebar",true) then
                    main=screen
                elseif screen.Name~="" and not screen.Name:match("^[%w _%-]+$") then
                    local children=screen:GetChildren()
                    if #children==1 and children[1]:IsA("ImageButton") then
                        launcher=screen; candidates+=1
                    end
                end
            end
        end
        return main,candidates==1 and launcher or nil
    end
    function config.restoreNinjaUI()
        generation+=1
        lastEnabled=false
        restore()
    end
    function config.applyNinjaUI()
        local enabled=prefs.closeNinjaUI
        if enabled==lastEnabled then return end
        config.restoreNinjaUI()
        lastEnabled=enabled
        if not enabled or life.closed or type(identifyexecutor)~="function" then return end
        local ok,name=pcall(identifyexecutor)
        if not ok or type(name)~="string" or name:lower()~="delta" then return end
        local token=generation
        local function active()
            return not life.closed and prefs.closeNinjaUI and generation==token
        end
        task.spawn(function()
            local success,err=pcall(function()
                local root
                if type(gethui)=="function" then
                    local found,result=pcall(gethui)
                    if found and typeof(result)=="Instance" then root=result end
                end
                if not root then root=game:GetService("CoreGui") end
                for attempt=1,31 do
                    if not active() then return end
                    local main,launcher=findScreens(root)
                    if main then
                        hide(main)
                        if launcher then hide(launcher); return end
                    end
                    if attempt<31 then task.wait(.2) end
                end
            end)
            if not success and active() then warn("[KRNL] hide executor UI failed: "..tostring(err)) end
        end)
    end
end
local fpsSession={value=nil,warned=false}
-- 执行器常用 0 / 1000 / 10000 / 无限 表示「解锁帧率」；统一归一化为 0（滑块最右 ∞ 档）
local function normFps(v)
    if type(v)~="number" or v~=v or v<0 then return nil end
    if v==0 or v>240 then return 0 end
    return v
end
if type(getfpscap)=="function" then
    local ok,v=pcall(getfpscap)
    if ok then fpsSession.value=normFps(v) end
end
local panelBorders={}
local function registerPanel(p,r)
    if not p:FindFirstChildOfClass("UICorner") then round(p,r or 32) end
    local st=stroke(p,Color3.fromRGB(74,48,108),2,.23)
    local shadow=frame(p.Parent,0,0,1,1,C.bg,nil,1)
    shadow.Name="PanelPenumbra"; shadow.BackgroundTransparency=1
    local function sync()
        shadow.Position=p.Position; shadow.Size=p.Size
        shadow.Visible=p.Visible and p:GetAttribute("HidePanelShadow")~=true
    end
    for _,property in ipairs({"Position","Size","Visible"}) do
        p:GetPropertyChangedSignal(property):Connect(sync)
    end
    p:GetAttributeChangedSignal("HidePanelShadow"):Connect(sync)
    sync()
    for _,sample in ipairs({{20,.954},{14,.938},{9,.93},{5,.91},{3,.87}}) do
        local d=sample[1]
        local layer=make("Frame",{Position=pos(-1,1),Size=UDim2.new(1,2,1,2),
            BorderSizePixel=0,BackgroundTransparency=1},shadow)
        round(layer,r+1)
        stroke(layer,Color3.fromRGB(10,3,26),d,sample[2])
    end
    panelBorders[#panelBorders+1]=st
    return st, shadow
end
local backdrop=make("Frame",{Name="FullscreenTint",Size=UDim2.fromScale(1,1),
    BackgroundColor3=Color3.new(1,1,1),BackgroundTransparency=.16,
    BorderSizePixel=0,Active=true,ZIndex=1},stage)
make("UIGradient",{Rotation=0,Color=ColorSequence.new({
    ColorSequenceKeypoint.new(0,Color3.fromRGB(40,12,72)),
    ColorSequenceKeypoint.new(.08,Color3.fromRGB(34,12,66)),
    ColorSequenceKeypoint.new(.26,Color3.fromRGB(34,14,70)),
    ColorSequenceKeypoint.new(.38,Color3.fromRGB(33,14,71)),
    ColorSequenceKeypoint.new(.54,Color3.fromRGB(34,16,76)),
    ColorSequenceKeypoint.new(.72,Color3.fromRGB(32,19,80)),
    ColorSequenceKeypoint.new(.86,Color3.fromRGB(31,23,86)),
    ColorSequenceKeypoint.new(.96,Color3.fromRGB(35,27,92)),
    ColorSequenceKeypoint.new(1,Color3.fromRGB(37,24,90))
})},backdrop)
local waveLayer=make("Frame",{Name="SunsetWash",Size=UDim2.fromScale(1,1),BackgroundTransparency=1,
    BorderSizePixel=0,Visible=false,ZIndex=1},stage)
local rimLayer=make("Frame",{Name="SpreadingRim",Size=UDim2.fromScale(1,1),Position=UDim2.fromScale(.5,.5),AnchorPoint=Vector2.new(.5,.5),BackgroundTransparency=1,ZIndex=1},stage)
local GLOW_BAND=144
local CORNER_ROWS=64
local glowParts,edges,corners={}, {}, {}
local glowSegments=32
local rimVisibility,glowClock=1,0
local rimRadius=nil
local rimPixels=nil
local function falloff(d)
    if d<=0 then return 1 end
    if d>=GLOW_BAND then return 0 end
    local tail=1-math.clamp((d-76)/(GLOW_BAND-76),0,1)
    tail=tail*tail*(3-2*tail)
    return (.55*math.exp(-(d/12.5)^2)+.33*math.exp(-(d/30)^2)+.12*math.exp(-d/73))*tail
end
local function alphaSequence(sample)
    local keys={}
    for i=0,16 do
        local t=i/16
        keys[#keys+1]=NumberSequenceKeypoint.new(t,1-math.clamp(sample(t),0,1))
    end
    return NumberSequence.new(keys)
end
local function glowPart(p,rotation)
    local f=make("Frame",{BackgroundColor3=Color3.fromRGB(196,72,246),BackgroundTransparency=.09,
        BorderSizePixel=0,ZIndex=1},p)
    local g=make("UIGradient",{Rotation=rotation},f)
    local part={frame=f,gradient=g}
    glowParts[#glowParts+1]=part
    return f,g,part
end
for i,rotation in ipairs({90,-90,0,180}) do
    edges[i]={}
    local seq=alphaSequence(function(t) return falloff(t*GLOW_BAND) end)
    for j=1,glowSegments do
        local f,g,part=glowPart(rimLayer,rotation)
        g.Transparency=seq
        edges[i][j]=part
    end
end
for i=1,4 do
    local container=make("Frame",{BackgroundTransparency=1,BorderSizePixel=0,ZIndex=1},rimLayer)
    local right=i==2 or i==4
    local bottom=i>=3
    local rows,parts={},{}
    for j=1,CORNER_ROWS do
        local f,g,part=glowPart(container,right and 180 or 0)
        parts[j]=part
        f.Position=UDim2.fromScale(0,bottom and 1-j/CORNER_ROWS or (j-1)/CORNER_ROWS)
        f.Size=UDim2.fromScale(1,1/CORNER_ROWS)
        rows[j]=g
    end
    corners[i]={container=container,rows=rows,parts=parts}
end
local function rebuildRim()
    if rimRadius==prefs.radius then return end
    rimRadius=prefs.radius
    local r=math.clamp(rimRadius/(compact and math.sqrt(prefs.zoom) or prefs.zoom),0,GLOW_BAND)
    for j=1,CORNER_ROWS do
        local y=corners[1].parts[j].sampleY or (j-.5)*GLOW_BAND/CORNER_ROWS
        local seq=alphaSequence(function(t)
            local x=t*GLOW_BAND
            local qx,qy=r-x,r-y
            local d=r-(math.sqrt(math.max(qx,0)^2+math.max(qy,0)^2)+math.min(math.max(qx,qy),0))
            return falloff(d)
        end)
        for _,corner in ipairs(corners) do corner.rows[j].Transparency=seq end
    end
end
local function pixelBoundary(i,n,pixels)
    return math.floor(i*pixels/n+.5)/pixels
end
local function tile(f,x0,y0,x1,y1)
    f.Position=UDim2.fromScale(x0,y0)
    f.Size=UDim2.fromScale(x1-x0,y1-y0)
    f.Visible=x1>x0 and y1>y0
end
local function layoutRim(w,h)
    local k=scale.Scale
    local pw=math.max(1,math.floor(w*k+.5))
    local ph=math.max(1,math.floor(h*k+.5))
    local bx=math.min(math.floor(GLOW_BAND*k+.5),math.floor(pw/2))
    local by=math.min(math.floor(GLOW_BAND*k+.5),math.floor(ph/2))
    local mw,mh=pw-2*bx,ph-2*by
    if rimPixels and rimPixels[1]==pw and rimPixels[2]==ph and rimPixels[3]==bx and rimPixels[4]==by then
        rebuildRim(); return
    end
    rimPixels={pw,ph,bx,by}
    local function geometry(part,x0,y0,x1,y1,a,b,c,d)
        tile(part.frame,x0/pw,y0/ph,x1/pw,y1/ph)
        part.x0,part.y0,part.x1,part.y1=a/pw,b/ph,c/pw,d/ph
    end
    for j=1,glowSegments do
        local x0=bx+math.floor((j-1)*mw/glowSegments+.5)
        local x1=bx+math.floor(j*mw/glowSegments+.5)
        local y0=by+math.floor((j-1)*mh/glowSegments+.5)
        local y1=by+math.floor(j*mh/glowSegments+.5)
        local x,y=(x0+x1)/2,(y0+y1)/2
        geometry(edges[1][j],x0,0,x1,by,x,0,x,by)
        geometry(edges[2][j],x0,ph-by,x1,ph,x,ph,x,ph-by)
        geometry(edges[3][j],0,y0,bx,y1,0,y,bx,y)
        geometry(edges[4][j],pw-bx,y0,pw,y1,pw,y,pw-bx,y)
    end
    for i,c in ipairs(corners) do
        local right,bottom=i==2 or i==4,i>=3
        local x0,y0=right and pw-bx or 0,bottom and ph-by or 0
        tile(c.container,x0/pw,y0/ph,(x0+bx)/pw,(y0+by)/ph)
        for j,part in ipairs(c.parts) do
            local lo=pixelBoundary(j-1,CORNER_ROWS,math.max(1,by))
            local hi=pixelBoundary(j,CORNER_ROWS,math.max(1,by))
            tile(part.frame,0,bottom and 1-hi or lo,1,bottom and 1-lo or hi)
            part.sampleY=(lo+hi)*.5*GLOW_BAND
            local y=bottom and ph-(lo+hi)*by/2 or (lo+hi)*by/2
            part.x0,part.y0=(right and pw or 0)/pw,y/ph
            part.x1,part.y1=(right and pw-bx or bx)/pw,y/ph
        end
    end
    rimRadius=nil; rebuildRim()
end
local lastGlowAlpha,lastColorTick
local function palette(t)
    local function c(h,s,v,phase)
        return Color3.fromHSV(h+.024*math.sin(t*.62+phase),s+.032*math.sin(t*.47+phase),v)
    end
    return c(.800,.61,.82,0), c(.818,.70,.81,1.1),
        c(.827,.70,.86,2.9), c(.757,.68,.90,4.1),
        c(.753,.70,.77,2.2), c(.748,.71,.79,3.8),
        c(.762,.70,.86,1.6), c(.741,.69,.90,4.7)
end
local function updateGlows()
    local t=prefs.glows and glowClock or 0
    local breath=.5+.5*math.sin(t*2*math.pi/5.8)
    local alpha=1-rimVisibility*(.94+.055*breath)
    local tick=math.floor(t*12)
    if tick==lastColorTick and alpha==lastGlowAlpha then return end
    local recolor=tick~=lastColorTick
    local tl,tr,bl,br,tc,bc,lc,rc=palette(t)

    local function colorAt(x,y)
        local sx=4*x*(1-x)
        local sy=4*y*(1-y)
        local top=tl:Lerp(tr,x):Lerp(tc,sx*sx)
        local bottom=bl:Lerp(br,x):Lerp(bc,sx*sx)
        return top:Lerp(bottom,y):Lerp(lc:Lerp(rc,x),sy*sy*(1-sx))
    end
    if recolor or alpha~=lastGlowAlpha then
        for _,part in ipairs(glowParts) do
            local f,g=part.frame,part.gradient
            if recolor and part.x0 then
                f.BackgroundColor3=colorAt((part.x0+part.x1)*.5,(part.y0+part.y1)*.5)
            end
            if alpha~=lastGlowAlpha and f.BackgroundTransparency~=alpha then f.BackgroundTransparency=alpha end
        end
        lastGlowAlpha=alpha
        if glowParts[1].x0 then lastColorTick=tick end
    end
end
rebuildRim()
updateGlows()
local layout,layoutPage
local function fit()
    local a=viewport.AbsoluteSize
    if a.X<=0 or a.Y<=0 then return end
    compact=a.Y>a.X
    local k
    if compact then
        k=math.min(a.X/760*math.sqrt(prefs.zoom),a.Y/720,a.X/584)
    else
        k=math.min(a.X/1536,a.Y/704)*prefs.zoom
    end
    scale.Scale=k
    W,H=a.X/k,a.Y/k
    stage.Size=size(W,H)
    rimLayer.Position=UDim2.fromScale(.5,.5)
    rimLayer.Size=UDim2.fromScale(1,1)
    layoutRim(W,H); lastColorTick=nil; updateGlows()
    if layout then layout() end
end
local motionRoot=make("Frame",{Size=size(W,H),Position=UDim2.fromScale(.5,.5),AnchorPoint=Vector2.new(.5,.5),BackgroundTransparency=1,ZIndex=2},stage)
local welcome={}
welcome.deck=make("CanvasGroup",{Name="EditorContent",Size=UDim2.fromScale(1,1),Position=pos(0,0),
    BackgroundTransparency=1,BorderSizePixel=0,GroupTransparency=0,ZIndex=2,Visible=true},motionRoot)
-- 切换标签页时，只让内容区(side+editor)淡出淡入；导航栏 rail 留在 deck 下不参与淡出（对齐视频）。
local contentFade=make("CanvasGroup",{Name="ContentFade",Size=UDim2.fromScale(1,1),Position=pos(0,0),
    BackgroundTransparency=1,BorderSizePixel=0,GroupTransparency=0,ZIndex=1},welcome.deck)
local side=frame(contentFade,109,39,432,632,Color3.fromRGB(14,8,30),32,2); side.BackgroundTransparency=.32
registerPanel(side,32); local sideInner=outline(side,4,4,424,624,Color3.fromRGB(44,28,72),29,1)
panelBorders[#panelBorders+1]=sideInner:FindFirstChildOfClass("UIStroke")
local editor=frame(contentFade,561,39,730,632,Color3.fromRGB(14,8,29),32,2); editor.BackgroundTransparency=.30; editor.ClipsDescendants=true
local editorStroke,editorShadow=registerPanel(editor,32); local editorInner=outline(editor,4,4,722,624,Color3.fromRGB(43,28,73),29,1)
panelBorders[#panelBorders+1]=editorInner:FindFirstChildOfClass("UIStroke")
local rail=frame(welcome.deck,1311,187,115,330,Color3.fromRGB(14,8,29),35,2); rail.BackgroundTransparency=.30; registerPanel(rail,35)
local header=frame(side,0,0,432,108,C.panel,nil,2); header.BackgroundTransparency=1
icon(header,"logo",31,33,46,C.white)
text(header,"Editor",89,26,244,62,27,C.text,Enum.Font.GothamBold).Name="HeaderTitle"
icon(header,"sidebar",355,36,44,C.dim).Name="SidebarIcon"
local sidebarButton=hit(header,340,18,78,78)
local headerLine=frame(side,2,107,428,2,Color3.fromRGB(42,30,68))
local listScroll=make("ScrollingFrame",{Position=pos(21,131),Size=size(390,485),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=4,ScrollBarImageColor3=C.purple,CanvasSize=size(0,0),
    ScrollingDirection=Enum.ScrollingDirection.Y},side)
local listBody=frame(listScroll,0,0,386,480,C.panel); listBody.BackgroundTransparency=1

local softHalo,updateButtonHalos
do
local buttonHalos={}
softHalo=function(parent,x,y,w,h,r,pad,color,opacity,z)
    local ww,hh=w+2*pad,h+2*pad
    local root=frame(parent,x-pad,y-pad,ww,hh,C.bg,nil,z or 2)
    root.BackgroundTransparency=1; root.Name="SoftButtonHalo"
    local gradients={}
    local light=Color3.fromRGB(214,104,255)
    local blue=Color3.fromRGB(132,48,255)
    local sequence=ColorSequence.new({
        ColorSequenceKeypoint.new(0,blue),
        ColorSequenceKeypoint.new(.42,color),
        ColorSequenceKeypoint.new(.78,light),
        ColorSequenceKeypoint.new(1,light)
    })
    local direction=NumberSequence.new({
        NumberSequenceKeypoint.new(0,.78),
        NumberSequenceKeypoint.new(.45,.51),
        NumberSequenceKeypoint.new(.80,.04),
        NumberSequenceKeypoint.new(1,.10)
    })
    local layers=24
    local previous=0
    local phase=(#buttonHalos*57+25)%360
    for i=layers,0,-1 do
        local t=i/layers
        local d=pad*t
        local target=opacity*math.exp(-3.3*t*t)*(1-t*t*(3-2*t))
        local alpha=math.clamp((target-previous)/math.max(1-previous,.001),0,1)
        previous=target
        if alpha>.00001 then
            local f=make("Frame",{
                Position=UDim2.fromScale((pad-d)/ww,(pad-d)/hh),
                Size=UDim2.fromScale((w+2*d)/ww,(h+2*d)/hh),
                BackgroundColor3=Color3.new(1,1,1),BackgroundTransparency=1-alpha,
                BorderSizePixel=0,ZIndex=z or 2
            },root)
            round(f,r+d)
            gradients[#gradients+1]=make("UIGradient",{
                Color=sequence,Transparency=direction,Rotation=phase
            },f)
        end
    end
    buttonHalos[#buttonHalos+1]={root=root,gradients=gradients,phase=phase}
    return root
end
updateButtonHalos=function(t,stageVisible,launcherVisible)
    for i=#buttonHalos,1,-1 do
        local halo=buttonHalos[i]
        if not halo.root.Parent then
            table.remove(buttonHalos,i) -- 已销毁的光晕（如重建的搜索框）清理掉，避免累积
        elseif halo.root.Visible and ((halo.root:IsDescendantOf(stage) and stageVisible)
            or (not halo.root:IsDescendantOf(stage) and launcherVisible)) then
            local angle=(halo.phase+t*72)%360
            for _,g in ipairs(halo.gradients) do g.Rotation=angle end
        end
    end
end
end
local navButtons={}
local function nav(name,y)
    -- 按钮直接坐在 rail 容器上（未选中透明），无独立底板——对齐视频
    local box=frame(rail,10,y,95,95,C.white,25,3); box.BackgroundTransparency=1
    local g=make("UIGradient",{Rotation=84,Color=ColorSequence.new({
        ColorSequenceKeypoint.new(0,Color3.fromRGB(177,92,255)),
        ColorSequenceKeypoint.new(.48,Color3.fromRGB(151,64,254)),
        ColorSequenceKeypoint.new(1,Color3.fromRGB(135,52,247))
    })},box)
    -- 右侧栏选中态为干净的纯紫渐变方块，无外扩光晕（对齐视频）
    local st=stroke(box,Color3.fromRGB(202,118,252),1.6,1)
    local im=icon(box,name=="search" and "searchNav" or name,29,29,37,C.dim)
    local b=hit(box,0,0,95,95)
    navButtons[name]={box=box,stroke=st,im=im,button=b,gradient=g}
    return b
end
local codeNav=nav("code",9)
local searchNav=nav("search",117)
local settingsNav=nav("settings",225)
local railScale=make("UIScale",{Scale=1},rail)
local closeTrack=make("Frame",{Name="CloseTrack",Size=UDim2.fromScale(1,1),
    BackgroundTransparency=1,BorderSizePixel=0,ZIndex=3},stage)
local close=frame(closeTrack,1317,559,108,108,C.white,54,3)
local closeScale=make("UIScale",{Scale=1},close)
roundOrb(close)
local closeIcon=icon(close,"close",32,32,44,C.white); closeIcon.AnchorPoint=Vector2.new(.5,.5); closeIcon.Position=pos(54,54)
local closeButton=hit(close,0,0,108,108); pressMotion(closeButton,closeIcon)

local function initializeEditor()
local codeScroll=make("ScrollingFrame",{Position=pos(24,38),Size=size(686,462),BackgroundTransparency=1,
    BorderSizePixel=0,CanvasSize=size(686,472),ScrollBarThickness=4,ScrollBarImageColor3=C.purple,
    ScrollingDirection=Enum.ScrollingDirection.XY},editor)
local numbers=text(codeScroll,"1",7,5,56,35,25,C.dim,Enum.Font.Code,Enum.TextXAlignment.Right)
numbers.TextYAlignment=Enum.TextYAlignment.Top
local input=make("TextBox",{Position=pos(96,5),Size=size(590,440),BackgroundTransparency=1,
    Text="",TextColor3=C.text,TextSize=25,Font=Enum.Font.Code,TextXAlignment=Enum.TextXAlignment.Left,
    TextYAlignment=Enum.TextYAlignment.Top,ClearTextOnFocus=false,MultiLine=true,TextWrapped=false,
    TextTruncate=Enum.TextTruncate.None,ZIndex=4},codeScroll)
local highlighted=text(codeScroll,"",96,5,590,440,25,C.text,Enum.Font.Code,Enum.TextXAlignment.Left,3)
highlighted.RichText=true; highlighted.TextYAlignment=Enum.TextYAlignment.Top
local function actionBar(parent,dividers)
    local dock=frame(parent,141,506,450,91,C.white,24,3)
    gradient(dock,Color3.fromRGB(30,20,46),Color3.fromRGB(23,16,38),90)
    for _,x in ipairs(dividers) do frame(dock,x,17,2,57,Color3.fromRGB(50,38,70),1,3) end
    return dock
end
local bar=actionBar(editor,{175,351})
local actions={}
for _,v in ipairs({{"trash",5,C.dim,43},{"edit",82,C.dim,42},{"paste",179,C.dim,41},{"pasteplay",267,C.dim,42},{"play",359,C.green,43}}) do
    local im=icon(bar,v[1],v[2]+24,25,v[4],v[3]); im.AnchorPoint=Vector2.new(.5,.5); im.Position=pos(v[2]+45,46)
    local hitX=({trash=5,edit=90,paste=181,pasteplay=269,play=357})[v[1]]
    actions[v[1]]=hit(bar,hitX,3,83,85); pressMotion(actions[v[1]],im)
end

local extra=make("CanvasGroup",{Position=pos(25,22),Size=size(680,587),BackgroundColor3=C.panel,
    BorderSizePixel=0,GroupTransparency=0,ZIndex=4},editor); round(extra,4); extra.BackgroundTransparency=1; extra.Visible=false
local extraTitle=text(extra,"",12,5,640,65,34,C.text,Enum.Font.GothamBold)
local extraContent=frame(extra,10,79,660,495,C.panel); extraContent.BackgroundTransparency=1
local restore=frame(editor,0,0,78,78,C.selected,14,7); restore.BackgroundTransparency=.1; restore.Visible=false
icon(restore,"sidebar",19,19,40,C.purple)
local restoreButton=hit(restore,0,0,78,78,9)
local restoreHalo=softHalo(editor,0,0,78,78,14,13,Color3.fromRGB(123,69,235),.22,6); restoreHalo.Visible=false

local modalShade=frame(stage,0,0,1536,704,Color3.fromRGB(12,6,22),nil,15)
modalShade.Size=UDim2.fromScale(1,1)
modalShade.BackgroundTransparency=.43; modalShade.Visible=false; modalShade.Active=true
local modal=make("CanvasGroup",{Size=size(540,350),BackgroundColor3=C.panel2,BorderSizePixel=0,GroupTransparency=0,ZIndex=3},modalShade); round(modal,30)
modal.AnchorPoint=Vector2.new(.5,.5); modal.Position=UDim2.fromScale(.5,.5)
local toastLayer=make("Frame",{Name="Notifications",AnchorPoint=Vector2.new(.5,0),
    Position=UDim2.fromScale(.5,0),Size=size(W,H),Active=false,BackgroundTransparency=1,
    BorderSizePixel=0,ZIndex=30},viewport)
local notifications={}
local toast
do
    local limit,gap,top,hold=3,13,54,2.65
    local layerScale=make("UIScale",{Scale=1},toastLayer)
    local drawn=0
    local function position(y) return UDim2.new(.5,0,0,y) end
    local function glyph(f,kind,ink)
        local root=frame(f,22,0,40,40,ink,nil,3)
        root.AnchorPoint=Vector2.new(0,.5); root.Position=UDim2.new(0,22,.5,0)
        root.BackgroundTransparency=1
        outline(root,3,3,34,34,ink,17,3.5)
        if kind=="error" then
            line(root,13,13,27,27,ink,3.5); line(root,13,27,27,13,ink,3.5)
        elseif kind=="info" then
            frame(root,18,10,4,4,ink,2,3); frame(root,18,17,4,13,ink,2,3)
        else
            path(root,{{12,20},{18,26},{29,13}},ink,3.8)
        end
        return root
    end
    local function measure(c,width,maxHeight)
        local w=math.min(660,width-24)
        local plain=c.message:gsub("<font[^>]*>",""):gsub("</font>","")
        local bounds=TextService:GetTextSize(plain,27,Enum.Font.GothamMedium,Vector2.new(2000,10000))
        c.w=math.min(w,math.max(266,math.ceil(bounds.X)+104))
        bounds=TextService:GetTextSize(plain,27,Enum.Font.GothamMedium,Vector2.new(c.w-102,10000))
        c.h=math.min(maxHeight,math.max(100,math.ceil(bounds.Y)+34))
    end
    local function paint(c)
        local ink=c.kind=="error" and Color3.fromRGB(255,132,158)
            or c.kind=="info" and Color3.fromRGB(127,202,255) or Color3.fromRGB(118,235,193)
        local bg=c.kind=="error" and Color3.fromRGB(47,18,31)
            or c.kind=="info" and Color3.fromRGB(13,29,47) or Color3.fromRGB(12,34,27)
        c.frame.BackgroundColor3=bg
        c.caption.Text=c.message; c.caption.TextColor3=ink
        c.caption.RichText=c.message:find("<font",1,true)~=nil
        c.progress.BackgroundColor3=ink
        if c.icon then c.icon:Destroy() end
        c.icon=glyph(c.frame,c.kind,ink)
    end
    local function retire(c)
        c.retired=true
        if not c.frame then return end
        if c.timer then c.timer:Cancel() end
        if c.move then c.move:Cancel() end
        local current=c.frame.Position.Y.Offset
        tween(c.frame,"exit",{GroupTransparency=1,Position=position(current-23)})
        tween(c.scale,"exit",{Scale=.94})
        task.delay(MOTION.exit[1]+.01,function()
            if life.closed then return end
            c.frame:Destroy()
            drawn-=1
            notifications.layout(false)
        end)
    end
    local function restart(c)
        if c.timer then c.timer:Cancel() end
        c.revision+=1
        local rev=c.revision
        c.progress.Size=UDim2.new(1,0,0,4)
        c.timer=tween(c.progress,"progress",{Size=size(0,4)},hold)
        task.delay(hold,function()
            if life.closed or c.retired or c.revision~=rev then return end
            local index=table.find(notifications,c)
            if not index then return end
            table.remove(notifications,index)
            retire(c)
            notifications.layout(false)
        end)
    end
    local function enter(c,y)
        drawn+=1
        local from=y==top and y-45 or y+20
        local f=make("CanvasGroup",{Name="Notice",Size=size(c.w,c.h),BorderSizePixel=0,
            AnchorPoint=Vector2.new(.5,0),Position=position(from),GroupTransparency=1,
            ClipsDescendants=true,Active=false,ZIndex=2},toastLayer)
        round(f,22)
        c.frame=f; c.y=y
        c.scale=make("UIScale",{Scale=.92},f)
        c.caption=text(f,"",80,11,c.w-102,c.h-22,27,C.text,Enum.Font.GothamMedium)
        c.caption.TextWrapped=true; c.caption.TextTruncate=Enum.TextTruncate.AtEnd
        c.caption.AutoLocalize=false
        c.progress=frame(f,0,0,c.w,4,C.white,2,4)
        c.progress.Position=UDim2.new(0,0,1,-4)
        paint(c)
        tween(f,"enter",{GroupTransparency=0})
        c.move=tween(f,"slide",{Position=position(y)})
        tween(c.scale,"pop",{Scale=1})
        restart(c)
    end
    function notifications.layout(resized)
        if life.closed or not toastLayer.Parent then return end
        local a=viewport.AbsoluteSize
        local k=math.min(scale.Scale,a.Y/416,a.X/330)
        if k<=0 then return end
        local width,height=a.X/k,a.Y/k
        layerScale.Scale=k
        toastLayer.Size=size(width,height)
        local maxHeight=math.floor((height-top-(limit-1)*gap-16)/limit)
        local y=top
        for _,c in ipairs(notifications) do
            if resized or not c.w then measure(c,width,maxHeight) end
            if c.frame then
                c.frame.Size=size(c.w,c.h)
                c.caption.Size=size(c.w-102,c.h-22)
                if c.y~=y or resized then
                    c.y=y
                    c.move:Cancel()
                    if resized then c.frame.Position=position(y)
                    else c.move=tween(c.frame,"slide",{Position=position(y)}) end
                end
            elseif drawn<limit then
                enter(c,y)
            end
            y+=c.h+gap
        end
    end
    toast=function(message,kind,run)
        if life.closed or not toastLayer.Parent then return end
        message=tostring(message)
        if run then
            for _,c in ipairs(notifications) do
                if c.run==run then
                    c.kind=kind; c.message=message; c.w=nil
                    if c.frame then paint(c); restart(c) end
                    notifications.layout(false)
                    return
                end
            end
        end
        if #notifications==limit then retire(table.remove(notifications,1)) end
        table.insert(notifications,{message=message,kind=kind,run=run,revision=0})
        notifications.layout(false)
    end
end
local keyboard={connections={}}
local function readKeyboard()
    local ok,visible,point,keyboardSize=pcall(function()
        return UserInputService.OnScreenKeyboardVisible,UserInputService.OnScreenKeyboardPosition,UserInputService.OnScreenKeyboardSize
    end)
    if ok and visible then
        local bottom=viewport.AbsolutePosition.Y+viewport.AbsoluteSize.Y
        local overlap=point.Y>0 and bottom-point.Y or keyboardSize.Y
        return math.clamp(overlap/math.max(.01,scale.Scale),0,H-80)
    end
    return 0
end
local function positionModal()
    local available=math.max(80,H-readKeyboard())
    local factor=math.min(1,(W-28)/math.max(1,modal.Size.X.Offset),(available-20)/math.max(1,modal.Size.Y.Offset))
    modal.Position=UDim2.new(.5,0,0,available/2)
    return math.max(.1,factor)
end
local modalSerial=0
local modalOpen=false
local ms=make("UIScale",{Scale=1},modal)
local modalMotion={}
local function cancelModalMotion()
    for _,tw in ipairs(modalMotion) do tw:Cancel() end
    table.clear(modalMotion)
end
local function clearModal()
    for _,v in ipairs(modal:GetChildren()) do if v~=ms and not v:IsA("UICorner") then v:Destroy() end end
end
local function hideModal(immediate)
    if not modalOpen and immediate~=true then return end
    modalSerial=modalSerial+1; local id=modalSerial; modalOpen=false
    cancelModalMotion()
    if immediate==true then modalShade.Visible=false; clearModal(); return end
    modalMotion[1]=tween(modalShade,"exit",{BackgroundTransparency=1})
    modalMotion[2]=tween(modal,"exit",{GroupTransparency=1})
    modalMotion[3]=tween(ms,"exit",{Scale=.92*positionModal()})
    task.delay(MOTION.exit[1]+.03,function()
        if life.closed or id~=modalSerial or not modal.Parent then return end
        modalShade.Visible=false; clearModal()
    end)
end
local function showModal(w,h)
    hideModal(true); modalOpen=true; modal.Size=size(w,h); modalShade.Visible=true
    modalShade.BackgroundTransparency=1; modal.GroupTransparency=1; local target=positionModal(); ms.Scale=.82*target
    modalMotion[1]=tween(modalShade,"enter",{BackgroundTransparency=.43})
    modalMotion[2]=tween(modal,"enter",{GroupTransparency=0})
    modalMotion[3]=tween(ms,"pop",{Scale=target})
    return modalSerial
end
local function pill(p,label,x,y,w,h,bg,fg,fn)
    local f=frame(p,x,y,w,h,bg,15,3)
    local caption=text(f,label,0,0,w,h,25,fg,Enum.Font.GothamMedium,Enum.TextXAlignment.Center)
    caption.AnchorPoint=Vector2.new(.5,.5); caption.Position=pos(w/2,h/2)
    local b=hit(f,0,0,w,h); pressMotion(b,caption); b.Activated:Connect(function() fn() end)
    if not UserInputService.TouchEnabled then
        local hover=Color3.new(
            math.clamp(bg.R+.10,0,1), math.clamp(bg.G+.10,0,1), math.clamp(bg.B+.10,0,1))
        b.MouseEnter:Connect(function() tween(f,"state",{BackgroundColor3=hover}) end)
        b.MouseLeave:Connect(function() tween(f,"state",{BackgroundColor3=bg}) end)
    end
    return f
end
local function clipboardReader()
    if type(getclipboard)=="function" then return getclipboard end
    if type(readclipboard)=="function" then return readclipboard end
    if type(get_clipboard)=="function" then return get_clipboard end
end
local function readPasteText()
    local reader=clipboardReader()
    if not reader then return nil,"The current environment does not support direct reading; please paste manually" end
    local ok,value=pcall(reader)
    if not ok or type(value)~="string" then return nil,"Could not read clipboard; please paste manually" end
    if not value:match("%S") then return nil,"No usable text in clipboard; please paste manually" end
    if value:find("\0",1,true) or not utf8.len(value) then return nil,"Clipboard text encoding is invalid; please paste manually" end
    return value
end
local function askText(title,desc,default,confirm,callback,multi,undo,initialPaste)
    local w,h=multi and 660 or 540,multi and 450 or 350
    local serial=showModal(w,h)
    text(modal,title,30,20,w-100,56,31,C.text,Enum.Font.GothamBold)
    icon(modal,"close",w-57,34,24,C.dim); hit(modal,w-80,10,70,70).Activated:Connect(function() hideModal() end)
    local description=text(modal,desc,30,83,w-60,47,23,C.muted); description.TextWrapped=true
    local box=frame(modal,30,137,w-60,multi and 194 or 77,C.input,14,3)
    local host=box
    local captured
    local parts,total={},0
    if multi then
        host=make("ScrollingFrame",{Position=pos(4,4),Size=UDim2.new(1,-8,1,-8),CanvasSize=size(0,0),
            BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=5,ZIndex=4},box)
    end
    local tb=make("TextBox",{Position=pos(18,8),Size=UDim2.new(1,-36,1,-16),BackgroundTransparency=1,
        Text=default or "",PlaceholderText=multi and "Paste Lua code here" or "New Tab",PlaceholderColor3=C.muted,
        TextColor3=C.text,TextSize=multi and 23 or 27,Font=multi and Enum.Font.Code or Enum.Font.GothamMedium,
        TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=multi and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
        MultiLine=multi or false,TextWrapped=multi or false,ClearTextOnFocus=false,ZIndex=5},host)
    if multi then
        local function take(s)
            if not modalOpen or modalSerial~=serial or not tb.Parent then return end
            if type(s)~="string" or not s:match("%S") then toast("No code was read; please paste manually","error"); return end
            if not utf8.len(s) then toast("The code is not valid UTF-8 text","error"); return end
            captured=s
            tb.TextEditable=false
            if tb:IsFocused() then tb:ReleaseFocus() end
            local last=math.min(#s,1500)
            while last>0 and s:byte(last+1) and s:byte(last+1)>=128 and s:byte(last+1)<192 do last=last-1 end
            tb.Text=s:sub(1,last)..(last<#s and "…" or "")
            description.Text="Read "..tostring(total+#s).." bytes"..(last<#s and " (preview of the beginning only)" or "")
            host.CanvasPosition=Vector2.zero
        end
        tb:GetPropertyChangedSignal("Text"):Connect(function()
            if not captured and #tb.Text>6000 and tb.Text:match("%S") then take(tb.Text) end
        end)
        pill(modal,"Stage Chunk",w-244,23,156,54,C.input,C.purple,function()
            if not modalOpen or modalSerial~=serial then return end
            local part=captured or tb.Text
            if #part==0 or not utf8.len(part) then toast("No valid snippet was read","error"); return end
            parts[#parts+1]=part; total=total+#part
            captured=nil; tb.Text=""; tb.TextEditable=true
            description.Text="Staged "..total.." bytes; you can keep pasting or confirm directly"
            host.CanvasPosition=Vector2.zero
        end)
        local function bounds()
            tb.Size=UDim2.new(1,-36,0,math.max(164,tb.TextBounds.Y+16))
            host.CanvasSize=size(0,tb.Size.Y.Offset+20)
        end
        tb:GetPropertyChangedSignal("TextBounds"):Connect(bounds); bounds()
        if initialPaste then take(initialPaste) end
        if clipboardReader() then
            pill(modal,"Read Clipboard",30,h-108,170,77,C.input,C.text,function()
                local before=tb.Text
                local value,reason=readPasteText()
                if life.closed or not modalOpen or modalSerial~=serial or tb.Text~=before then return end
                if value then take(value) else toast(reason,"error") end
            end)
        end
    elseif undo then
        pill(modal,"Restore",24,h-108,132,77,C.input,C.purple,function()
            if modalOpen and modalSerial==serial then hideModal(); undo() end
        end)
    end
    local function submit()
        if life.closed or not modalOpen or modalSerial~=serial then return end
        if tb:IsFocused() then tb:ReleaseFocus() end
        if not modalOpen or modalSerial~=serial then return end
        local value=captured or tb.Text
        if multi and total>0 then value=table.concat(parts)..value end
        if multi and not value:match("%S") then toast("No code was read; original content was kept","error"); return end
        if multi and not utf8.len(value) then toast("Text encoding is invalid; original content was kept","error"); return end
        if not multi and not value:match("%S") then toast("Please enter a name","error"); return end
        hideModal(); if not life.closed then callback(value) end
    end
    pill(modal,"Dismiss",w-359,h-108,150,77,C.input,C.muted,hideModal)
    local button=pill(modal,confirm,w-189,h-108,159,77,C.white,C.white,submit)
    gradient(button,Color3.fromRGB(140,83,232),Color3.fromRGB(119,69,217),65)
    tb.FocusLost:Connect(function(enter) if enter and not multi and modalShade.Visible and tb.Parent then submit() end end)
end
local function askDelete(title,desc,callback,success)
    local w,h=390,226; local serial=showModal(w,h)
    local titleLabel=text(modal,title,18,18,w-36,63,30,C.text,Enum.Font.GothamBold,Enum.TextXAlignment.Center)
    local x=icon(modal,"close",w-55,30,25,C.dim)
    local xb=hit(modal,w-71,13,64,61); xb.Activated:Connect(function() hideModal() end)
    text(modal,desc,15,78,w-30,40,21,C.muted,Enum.Font.GothamMedium,Enum.TextXAlignment.Center)
    frame(modal,28,131,w-56,2,Color3.fromRGB(54,42,74),1,3)
    local del=text(modal,"Delete",0,141,w,73,30,C.red,Enum.Font.GothamMedium,Enum.TextXAlignment.Center)
    local b=hit(modal,0,137,w,89)
    b.Activated:Connect(function()
        if life.closed or not modalOpen or modalSerial~=serial or not b.Active then return end
        b.Active=false
        life.pendingWrite=false
        if callback()==false then if not life.closed and b.Parent then b.Active=true end; return end
        if life.closed or not b.Parent or modalSerial~=serial then return end
        b.Active=false; b.Visible=false; xb:Destroy(); x:Destroy()
        titleLabel.Text=life.pendingWrite and "Awaiting verification" or "Deleted!"
        titleLabel.TextColor3=life.pendingWrite and C.muted or C.green
        del.Text=life.pendingWrite and "Auto-retry later" or "Delete"; del.TextColor3=titleLabel.TextColor3
        local mark=icon(modal,"check",w-61,25,38,C.green); mark.AnchorPoint=Vector2.new(.5,.5); mark.Position=pos(w-42,44)
        local checkScale=make("UIScale",{Scale=.45},mark); tween(checkScale,"pop",{Scale=1})
        if not life.pendingWrite then toast(success or "Tab deleted!") end
        task.delay(MOTION.pop[1]+.06,function() if not life.closed and modalSerial==serial then hideModal() end end)
    end)
end

-- 通用确认弹窗（对齐视频的 Auto-execute tab? 弹窗：标题 + 说明 + 单按钮 + 成功态）
local function askConfirm(title,desc,confirmLabel,callback,successTitle,noSuccess)
    local w,h=400,220; local serial=showModal(w,h)
    local titleLabel=text(modal,title,16,18,w-70,58,29,C.text,Enum.Font.GothamBold,Enum.TextXAlignment.Center)
    local x=icon(modal,"close",w-52,28,24,C.dim)
    local xb=hit(modal,w-68,12,60,58); xb.Activated:Connect(function() hideModal() end)
    local descLabel=text(modal,desc,16,76,w-32,46,21,C.muted,Enum.Font.GothamMedium,Enum.TextXAlignment.Center)
    descLabel.TextWrapped=true
    frame(modal,26,128,w-52,2,Color3.fromRGB(54,42,74),1,3)
    local btn=text(modal,confirmLabel,0,136,w,70,28,C.purple,Enum.Font.GothamMedium,Enum.TextXAlignment.Center)
    local b=hit(modal,0,132,w,80)
    b.Activated:Connect(function()
        if life.closed or not modalOpen or modalSerial~=serial or not b.Active then return end
        b.Active=false
        if callback()==false then if not life.closed and b.Parent then b.Active=true end; return end
        if life.closed or not b.Parent or modalSerial~=serial then return end
        if noSuccess then hideModal(); return end
        b.Visible=false; xb:Destroy(); x:Destroy()
        titleLabel.Text=successTitle or "Success!"; titleLabel.TextColor3=C.green
        btn.Text=confirmLabel; btn.TextColor3=C.green
        local mark=icon(modal,"check",w-60,24,36,C.green); mark.AnchorPoint=Vector2.new(.5,.5); mark.Position=pos(w-40,42)
        local cs=make("UIScale",{Scale=.45},mark); tween(cs,"pop",{Scale=1})
        task.delay(MOTION.pop[1]+.06,function() if not life.closed and modalSerial==serial then hideModal() end end)
    end)
end

local refreshList,refreshPage,toggleSide
local tabs={}
local DEFAULT_SOURCE=table.concat({
    "-- Join our Discord server to stay updated!",
    "-- https://discord.gg/qu8W94v67q",
    "-- Paste code here, or browse the search page.",
    "",
    'print("Hello, world!")',
    "",
},"\n")
local tabNames={}
function tabNames.allocator()
    local used={}
    for _,tab in ipairs(tabs) do
        local digits=tab.name:match("^%s*New Tab%s*(%d+)%s*$")
        local n=digits and tonumber(digits)
        if n and n>=1 then used[n]=true end
    end
    local candidate=1
    return function()
        while used[candidate] do candidate+=1 end
        local label="New Tab "..tostring(candidate)
        candidate+=1
        return label
    end
end
function tabNames.next()
    local allocate=tabNames.allocator()
    return allocate()
end
local saved={}
local selected
local selectionTime=0
local memoryOnly=type(readfile)~="function" or type(writefile)~="function"
local switching=false
local scriptFiles={dir="KRNL/Scripts",history="KRNL/History/"}
function scriptFiles.stem(leaf)
    return (leaf:match("^(.+)%.[^%.]+$") or leaf)
end
function scriptFiles.validLeaf(leaf)
    if type(leaf)~="string" or #leaf==0 or #leaf>240 or not utf8.len(leaf)
        or leaf:find('[%c/\\:*?"<>|]') or leaf:match("^[%.%s]") or leaf:match("[%.%s]$") then return false end
    local first=leaf:match("^[^.]+"):upper()
    return first~="CON" and first~="PRN" and first~="AUX" and first~="NUL"
        and not first:match("^COM%d$") and not first:match("^LPT%d$")
end
function scriptFiles.name(value,except)
    local leaf=value:match("^%s*(.-)%s*$")
    if except and leaf==except.name then return except.file end
    if not scriptFiles.validLeaf(leaf) then toast("Invalid file name; please remove paths and special characters","error"); return end
    if leaf==scriptFiles.stem(leaf) then
        leaf=leaf..(except and except.file:match("(%.[^%.]+)$") or ".lua")
    end
    if not scriptFiles.validLeaf(leaf) then toast("Invalid file name; please remove paths and special characters","error"); return end
    for _,item in ipairs(saved) do
        if item~=except and item.name:lower()==scriptFiles.stem(leaf):lower() then
            toast("A script with the same name already exists; please choose another name","error"); return
        end
    end
    return leaf
end
function scriptFiles.open(legacyPath,validate)
    local dir=scriptFiles.dir
    local prefix=dir.."/"
    local disk={memory=memoryOnly or type(listfiles)~="function",busy=false,seq=0}
    local legacy=journal(legacyPath,validate)
    local index=journal(storage.index,function(t)
        return t.version==1 and type(t.entries)=="table"
    end)
    local source,undo={},{}
    local imported=false
    local function list()
        local ok,paths=pcall(listfiles,dir)
        if not ok or type(paths)~="table" then error("Cannot list "..dir,0) end
        local files,used={},{}
        for _,path in pairs(paths) do
            local leaf=type(path)=="string" and path:gsub("\\","/"):match("([^/]+)$")
            if leaf then
                used[leaf:lower()]=true
                if scriptFiles.validLeaf(leaf) then
                    local isDir=false
                    if type(isfolder)=="function" then
                        local checked,yes=pcall(isfolder,prefix..leaf)
                        isDir=checked and yes
                    end
                    if not isDir then files[leaf]=true end
                end
            end
        end
        return files,used
    end
    local function read(path)
        if type(readfile)~="function" then return end
        local ok,text=pcall(readfile,path)
        if ok and type(text)=="string" then return text end
    end
    local function verified(path,text)
        local ok,result=pcall(writefile,path,text)
        for _=1,2 do if read(path)==text then return true end end
        return false,ok and ("Write verification failed: "..path) or tostring(result)
    end
    local function writeScript(leaf,text)
        local path=prefix..leaf
        local previous=source[leaf]
        local ok,reason=verified(path,text)
        if ok then return true end
        local partial=read(path)
        if partial==text then return true end
        if partial~=nil and partial~=previous and #partial<#text and text:sub(1,#partial)==partial then
            if previous~=nil then
                if not verified(path,previous) then
                    return false,"Could not restore the original file; please save your edits as: "..leaf
                end
            elseif type(delfile)=="function" and read(path)==partial then
                pcall(delfile,path)
            end
        end
        return false,reason
    end
    local function exists(leaf,used)
        if used[leaf:lower()] then return true end
        if type(isfile)=="function" then
            local ok,yes=pcall(isfile,prefix..leaf)
            if ok and type(yes)=="boolean" then return yes end
        end
        local value=read(prefix..leaf)
        return value~=nil and value~=""
    end
    local function saveIndex(data)
        local entries={}
        for i,v in ipairs(data.scripts) do
            entries[i]={file=v.file,x=v.x,y=v.y,page=v.page,history=undo[v.file]~=nil}
        end
        local ok,reason=index.write({version=1,imported=imported,entries=entries,
            selected=data.selected and entries[data.selected] and entries[data.selected].file,
            selectionTime=data.selectionTime})
        if not ok and not disk.indexWarned then
            disk.indexWarned=true
            warn("[KRNL] Could not save script list state: "..tostring(reason))
        end
    end
    local function history(leaf,text)
        if text==nil or undo[leaf]==text then return end
        storage.folder("KRNL/History")
        local ok,err=verified(scriptFiles.history..leaf..".bak",text)
        if ok then undo[leaf]=text else warn("[KRNL] Could not keep the undo copy: "..tostring(err)) end
    end
    local function importOld(data,used)
        local old,issue=legacy.load()
        if not old then return issue end
        local claimed,occupied={},{}
        for leaf in pairs(source) do occupied[scriptFiles.stem(leaf):lower()]=true end
        local complete=true
        for i,v in ipairs(old.scripts) do
            local leaf=v.name:match("^%s*(.-)%s*$")
            if not scriptFiles.validLeaf(leaf) or #leaf>200 then leaf="Imported script "..i end
            local stem=scriptFiles.stem(leaf)
            local ext=leaf:sub(#stem+1)
            if ext=="" then ext=".lua" end
            local n=1
            while true do
                leaf=stem..(n==1 and "" or " ("..n..")")..ext
                local key=leaf:lower()
                if not claimed[key] and source[leaf]==v.source then break end
                if n>10000 then complete=false; issue="Too many files with the same name"; leaf=nil; break end
                if not claimed[key] and not occupied[scriptFiles.stem(leaf):lower()] and not exists(leaf,used) then
                    local ok,err=writeScript(leaf,v.source)
                    if not ok then complete=false; issue=err; leaf=nil; break end
                    source[leaf]=v.source; used[key]=true
                    break
                end
                n+=1
            end
            if leaf then
                claimed[leaf:lower()]=true
                occupied[scriptFiles.stem(leaf):lower()]=true
                if type(v.undo)=="string" then history(leaf,v.undo) end
                data.entries[#data.entries+1]={file=leaf,page=v.page,x=v.x,y=v.y,history=undo[leaf]~=nil}
                if i==old.selected and not data.selected then data.selected=leaf; data.selectionTime=old.selectionTime end
            end
        end
        imported=complete
        return issue
    end
    local function loadFolder()
        storage.folder(dir)
        local files,used=list()
        local meta,problem=index.load()
        meta=meta or {entries={}}
        imported=meta.imported==true
        local skipped=0
        for leaf in pairs(files) do
            local text=read(prefix..leaf)
            if text and utf8.len(text) and not text:find("%z") then source[leaf]=text
            else skipped+=1 end
        end
        local migrating=not imported and not index.blocked
        if migrating then
            local issue=importOld(meta,used)
            problem=problem or issue
        elseif imported and storage.old[legacyPath] then
            local old=storage.old[legacyPath]
            local function existsOld(p)
                if type(isfile)~="function" then return pcall(readfile,p) end
                local ok,yes=pcall(isfile,p)
                return ok and yes
            end
            if existsOld(old) or existsOld(old..".bak") then legacy.load() end
        end
        local result={scripts={},selectionTime=meta.selectionTime}
        local seen={}
        local function add(v)
            if type(v)~="table" or type(v.file)~="string" then return end
            local leaf=v.file
            if seen[leaf] or not source[leaf] then return end
            seen[leaf]=true
            if v.history then undo[leaf]=read(scriptFiles.history..leaf..".bak") end
            table.insert(result.scripts,{name=scriptFiles.stem(leaf),file=leaf,source=source[leaf],
                undo=undo[leaf],page=v.page,x=v.x,y=v.y})
            if leaf==meta.selected then result.selected=#result.scripts end
        end
        for _,v in ipairs(meta.entries) do add(v) end
        local extra={}
        for leaf in pairs(source) do if not seen[leaf] then table.insert(extra,leaf) end end
        table.sort(extra)
        for _,leaf in ipairs(extra) do add({file=leaf}) end
        if migrating and imported then saveIndex(result) end
        if skipped>0 then problem=problem or ("There are "..skipped.." files could not be read or are not UTF-8 text") end
        return result,problem
    end
    function disk.load()
        if disk.memory then
            local old=legacy.load()
            if old then
                for _,v in ipairs(old.scripts) do
                    v.file=scriptFiles.stem(v.name)==v.name and v.name..".lua" or v.name
                    v.name=scriptFiles.stem(v.file)
                end
            end
            return old
        end
        disk.busy=true
        local ok,data,issue=pcall(loadFolder)
        disk.busy=false
        if not ok then disk.fault=tostring(data); return nil,disk.fault end
        return data,issue
    end
    local function unchanged(leaf)
        if not source[leaf] or read(prefix..leaf)~=source[leaf] then
            error("File was modified externally or cannot be read: "..leaf.."; please save as",0)
        end
    end
    local function persist(data,change)
        if disk.fault then error(disk.fault,0) end
        local addition,updates=nil,{}
        if change then
            if type(delfile)~="function" then error("The current environment cannot delete or rename files",0) end
            unchanged(change.old)
        end
        for _,v in ipairs(data.scripts) do
            local leaf=v.file
            if not scriptFiles.validLeaf(leaf) then error("Invalid file name",0) end
            if source[leaf]==nil then
                if addition then error("The file list has changed; please reload",0) end
                addition=v
            elseif source[leaf]~=v.source then
                unchanged(leaf)
                table.insert(updates,v)
            end
        end
        for _,v in ipairs(updates) do
            local leaf=v.file
            history(leaf,v.undo or source[leaf])
            unchanged(leaf)
            local ok,err=writeScript(leaf,v.source)
            if not ok then error(err,0) end
            source[leaf]=v.source
        end
        if addition then
            local leaf=addition.file
            local current,used=list()
            if exists(leaf,used) then error("File already exists: "..leaf,0) end
            for other in pairs(current) do
                if (not change or other~=change.old) and scriptFiles.stem(other):lower()==scriptFiles.stem(leaf):lower() then
                    error("A script with the same name already exists: "..other,0)
                end
            end
            local ok,err=writeScript(leaf,addition.source)
            if not ok then error(err,0) end
        end
        if change then
            local leaf=change.old
            unchanged(leaf)
            local ok,result=pcall(delfile,prefix..leaf)
            local remaining=list()
            if not ok or result==false or remaining[leaf] or exists(leaf,{}) then
                if addition and read(prefix..leaf)==source[leaf] and read(prefix..addition.file)==addition.source then
                    pcall(delfile,prefix..addition.file)
                end
                error("Failed to delete the original file: "..leaf,0)
            end
            source[leaf]=nil
            if undo[leaf] then pcall(delfile,scriptFiles.history..leaf..".bak"); undo[leaf]=nil end
        end
        if addition then
            source[addition.file]=addition.source
            history(addition.file,addition.undo)
        end
        saveIndex(data)
    end
    function disk.write(data,change)
        disk.busy=true
        local ok,err=pcall(persist,data,change)
        disk.busy=false
        return ok,err
    end
    return disk
end
local function makeLibrary(items,path,isSaved)
    local state={dirty=false,pending=false,warned=false,revision=0,transaction=false,flushing=false}
    local function valid(data)
        if data.version~=1 or type(data.scripts)~="table" then return false end
        local n=0
        for k,v in pairs(data.scripts) do
            if type(k)~="number" or k<1 or k%1~=0 or k>#data.scripts or type(v)~="table"
                or type(v.name)~="string" or type(v.source)~="string" then return false end
            n=n+1
        end
        return n==#data.scripts
    end
    local disk=isSaved and scriptFiles.open(path,valid) or journal(path,valid)
    local function append(data,replace)
        if not data then return end
        if replace then table.clear(items) end
        local first=#items+1
        for _,v in ipairs(data.scripts) do
            local item={name=v.name,source=v.source,file=isSaved and v.file or nil,isSaved=isSaved or nil}
            if type(v.undo)=="string" then item.undo=v.undo end
            if type(v.page)=="number" and v.page>=1 and v.page<1e8 then item.page=math.floor(v.page) end
            if type(v.x)=="number" and type(v.y)=="number" and v.x>=0 and v.y>=0 and v.x<math.huge and v.y<math.huge then
                item.scroll=Vector2.new(v.x,v.y)
            end
            items[#items+1]=item
        end
        if not isSaved and not data.numberedTabs and data.lastTabNumber==nil then
            local allocate=tabNames.allocator()
            for i=#items,first,-1 do
                local t=items[i]
                if t.name=="New Tab" or t.name=="New Tab" then
                    t.name=allocate()
                    state.dirty=true
                end
            end
        end
        if replace then
            local index=data.selected
            local stamp=type(data.selectionTime)=="number" and data.selectionTime<9e15 and data.selectionTime or 0
            if type(index)=="number" and index%1==0 and items[index] and (not selected or stamp>selectionTime) then
                selected=items[index]; selectionTime=stamp
            end
        end
    end
    local data,reason=disk.load()
    if data then append(data,true) end
    state.loadIssue=reason
    local baseRevision=disk.seq
    local hadData=data~=nil
    state.memory=disk.memory
    if disk.memory then state.loadIssue=nil end
    function state.recover()
        if disk.memory then return true end
        if state.conflict then return false,state.conflict end
        if not disk.blocked then return true end
        local recovered,err=disk.load()
        if disk.blocked then return false,err end
        if hadData and (not recovered or disk.seq~=baseRevision) then
            state.conflict="A different disk version was found; overwriting was paused. Please keep your current edits first."
            return false,state.conflict
        end
        if recovered and not hadData then
            local seen={}
            for _,v in ipairs(items) do
                seen[v.name]=seen[v.name] or {}
                seen[v.name][v.source]=true
            end
            local missing={}
            for _,v in ipairs(recovered.scripts) do
                if not (seen[v.name] and seen[v.name][v.source]) then table.insert(missing,v) end
            end
            append({scripts=missing,numberedTabs=recovered.numberedTabs or recovered.lastTabNumber~=nil},false)
            hadData=true; baseRevision=disk.seq
            state.mark()
            task.defer(function() if not life.closed and refreshList then refreshList() end end)
        end
        state.loadIssue=nil

        return true
    end
    function state.flush(inTransaction)
        if state.transaction and not inTransaction then return false,"Saving" end
        if not state.dirty then return true end
        if disk.memory then state.dirty=false; return true end
        if disk.busy or state.flushing then return false,"Saving" end
        state.flushing=true
        local ready,err=state.recover()
        if not ready then state.flushing=false; return false,err end
        local rev=state.revision
        local records={}
        local activeIndex
        for i,item in ipairs(items) do
            records[i]={name=item.name,file=isSaved and item.file or nil,source=item.source,undo=item.undo,page=item.page,x=item.scroll and item.scroll.X or 0,y=item.scroll and item.scroll.Y or 0}
            if selected==item then activeIndex=i end
        end
        local ok,result,uncertain=disk.write({version=1,scripts=records,numberedTabs=not isSaved or nil,selected=activeIndex,selectionTime=selectionTime},state.operation)
        state.flushing=false
        if ok then
            if rev==state.revision then state.dirty=false end
            state.warned=false
            if state.dirty and not life.closed and not state.pending then state.changed() end
        end
        return ok,result,uncertain
    end
    function state.report(force,inTransaction)
        local ok,err,uncertain=state.flush(inTransaction)
        if not ok and (force or not state.warned) and err~="Saving" then
            state.warned=true
            warn("[KRNL] "..(isSaved and scriptFiles.dir or path).." save failed: "..tostring(err))
            if not life.closed then toast((isSaved and "Script Library" or "Tab").."Save failed: "..tostring(err),"error") end
        end
        return ok,uncertain
    end
    function state.mark()
        state.dirty=true; state.revision=state.revision+1
    end
    function state.changed()
        state.mark()
        state.lastEdit=os.clock()
        if disk.memory or state.pending or life.closed then return end
        state.pending=true
        task.spawn(function()
            local deadline=os.clock()+4
            repeat task.wait(.3) until life.closed or os.clock()-state.lastEdit>=.55 or os.clock()>=deadline
            state.pending=false
            if not life.closed and not state.transaction then state.report() end
        end)

    end
    function state.commit(apply,rollback,operation)
        if state.transaction or state.flushing or disk.busy then toast("Saving, please try again later","info"); return false end
        state.transaction=true
        local ready,err=state.recover()
        if not ready then
            state.transaction=false
            toast("Could not read the original file: "..tostring(err),"error"); return false
        end
        local previousDirty=state.dirty
        apply(); state.mark()
        local revision=state.revision
        state.operation=operation
        local ok,uncertain=state.report(true,true)
        state.operation=nil
        if not ok and not uncertain then
            rollback()
            state.dirty=previousDirty or state.revision~=revision
            state.revision=state.revision+1
        end
        state.transaction=false
        if uncertain then
            life.pendingWrite=true
            state.changed()
            return true,"pending"
        end
        return ok
    end
    function state.wait()
        local deadline=os.clock()+2
        while (state.transaction or state.flushing or disk.busy) and os.clock()<deadline do task.wait() end
        return not (state.transaction or state.flushing or disk.busy)
    end
    return state
end
local libraries={}
libraries.draft=makeLibrary(tabs,storage.tabs,false)
libraries.saved=makeLibrary(saved,storage.legacy,true)
if #tabs==0 then tabs[1]={name=tabNames.next(),source=DEFAULT_SOURCE} end
selected=selected or tabs[1]
local function libraryFor(item) return item and item.isSaved and libraries.saved or libraries.draft end
local pages={limit=4800,rows=110,starts={},lines={},index=1,text="",owner=nil}
pages.bar=frame(editor,24,0,300,50,C.panel2,12,5)
pages.bar.Visible=false
pages.caption=text(pages.bar,"",65,0,170,50,20,C.text,Enum.Font.Code,Enum.TextXAlignment.Center)
pages.caption.TextScaled=true
make("UITextSizeConstraint",{MaxTextSize=22,MinTextSize=10},pages.caption)
pages.prev=hit(pages.bar,0,0,64,50)
pages.next=hit(pages.bar,0,0,64,50)
pages.jump=hit(pages.bar,65,0,170,50)
for b,label in pairs({[pages.prev]="‹",[pages.next]="›"}) do
    b.Text=label; b.TextColor3=C.purple; b.TextSize=36
end
function pages.split(s)
    local starts,lines={1},{1}
    local start,line,n=1,1,#s
    while start<=n do
        local stop=math.min(n,start+pages.limit-1)
        while stop<n and s:byte(stop+1)>=128 and s:byte(stop+1)<192 do stop=stop-1 end
        if stop<n and s:sub(stop,stop+1)=="\r\n" then stop=stop-1 end
        local part=s:sub(start,stop)
        local last,count=nil,0
        for at in part:gmatch("()\n") do
            count=count+1; last=at
            if count>=pages.rows then break end
        end
        if last and (stop<n or count>=pages.rows) then stop=start+last-1 end
        if stop>=n then break end
        start=stop+1; line=line+count
        starts[#starts+1]=start; lines[#lines+1]=line
    end
    return starts,lines
end
function life.setControl(o,key,value)
    local saved=life.passive and life.passive[o]
    if saved and saved[key]~=nil then saved[key]=value else o[key]=value end
end
function pages.assign(item,index,reuse)
    local s=item and item.source or ""
    if not reuse or pages.owner~=item then pages.starts,pages.lines=pages.split(s) end
    index=math.clamp(index or 1,1,#pages.starts)
    pages.index=index; pages.owner=item
    if item then item.page=index end
    local raw=s:sub(pages.starts[index],(pages.starts[index+1] or #s+1)-1)
    switching=true
    -- 内容相同就不再写 TextBox：在 Text 变化回调里重复赋值会清空原生 undo 栈
    local success=true
    if input.Text~=raw then success=pcall(function() input.Text=raw end) end
    -- 引擎对个别字符的规范化不算错误，以 TextBox 实际内容为准；
    -- 否则一次微小差异就会把编辑器永久锁在报错/不可编辑状态
    pages.valid=success
    pages.text=input.Text
    life.setControl(input,"TextEditable",item~=nil)
    -- 编辑阶段只静默降级：不用提示文本覆盖用户内容，也不弹 error toast。
    -- 代码本身的错误只在执行时由 loadstring 检查并报告
    switching=false
    pages.richReady=false; input.TextTransparency=pages.fade or 0; highlighted.Visible=false; highlighted.TextTransparency=1
    pages.caption.Text=index.." / "..#pages.starts.."  ·  "..#s.." B"
    life.setControl(pages.prev,"Active",index>1); life.setControl(pages.next,"Active",index<#pages.starts)
    pages.prev.TextTransparency=index>1 and 0 or .7
    pages.next.TextTransparency=index<#pages.starts and 0 or .7
    if pages.layout then pages.layout() end
    return pages.valid
end
function pages.replace(item,s,remember)
    if item.source~=s then
        if remember then item.undo=item.source end
        item.source=s; item.scroll=Vector2.zero; item.page=1
        item.editSession=true
        libraryFor(item).changed()
    end
    local first=s:find("%S") or 1
    if first>1 then
        pages.starts,pages.lines=pages.split(s)
        local at=1
        while pages.starts[at+1] and pages.starts[at+1]<=first do at=at+1 end
        pages.assign(item,at,true)
    else pages.assign(item,1) end
    codeScroll.CanvasPosition=Vector2.zero
    if pages.refresh then pages.refresh() end
end
local function syncEditorSource()
    if switching or not selected or pages.owner~=selected or not pages.valid then return end
    local value=input.Text
    if value==pages.text then return end
    if type(value)~="string" then return end
    local item=selected
    if not utf8.len(value) then
        -- 输入法组合、粘贴半个字符都会产生临时的非法字节：静默跳过本次同步，
        -- 保留 TextBox 文本与原生 undo 栈，等文本恢复有效后再同步。
        -- 代码是否合法只在执行时由 loadstring 判断
        return
    end
    local from=pages.starts[pages.index]
    local old=item.source
    if not item.editSession or (#value>pages.limit and #value-#pages.text>100) then item.undo=old; item.editSession=true end
    item.source=old:sub(1,from-1)..value..old:sub(from+#pages.text)
    local delta=#value-#pages.text
    local _,before=pages.text:gsub("\n","")
    local _,after=value:gsub("\n","")
    pages.text=value
    for k=pages.index+1,#pages.starts do
        pages.starts[k]=pages.starts[k]+delta
        pages.lines[k]=pages.lines[k]+after-before
    end
    pages.caption.Text=pages.index.." / "..#pages.starts.."  ·  "..#item.source.." B"
    libraryFor(item).changed()
    if (#value>pages.limit or after>pages.rows) and not pages.repaginating then
        local byte=from+math.max(0,input.CursorPosition-1)
        -- 分页会重设 input.Text：必须推迟到 Text 变化回调之外，
        -- 否则每次长文本输入都会清空原生 undo 栈，撤回就再也用不了
        pages.repaginating=true
        task.defer(function()
            pages.repaginating=false
            if life.closed or switching or selected~=item or pages.owner~=item then return end
            local starts,lines=pages.split(item.source)
            pages.starts,pages.lines=starts,lines
            local index=1
            while starts[index+1] and starts[index+1]<=byte do index=index+1 end
            pages.assign(item,index,true)
            if input:IsFocused() then input.CursorPosition=math.clamp(byte-pages.starts[index]+1,1,#pages.text+1) end
            if pages.refresh then pages.refresh() end
        end)
    end
end

local function flushLibraries()
    local a=libraries.draft.report()
    local b=libraries.saved.report()
    return a and b
end

local currentPage="code"
local collapsed=false
local function escape(s) return (s:gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;")) end
local keywords={}
for k in ("and break do else elseif end false for function if in local nil not or repeat return then true until while continue"):gmatch("%S+") do keywords[k]=true end
local builtins={}
for word in ("print warn pairs ipairs next require loadstring game task Instance Vector2 Vector3 Color3 CFrame Enum math string table utf8 bit32 buffer coroutine os debug assert error pcall xpcall select tonumber tostring type typeof rawget rawset rawequal setmetatable getmetatable unpack wait tick time"):gmatch("%S+") do builtins[word]=true end
local function tint(s,c) return '<font color="'..c..'">'..escape(s)..'</font>' end
local function highlight(source)
    local out,i,n={},1,#source
    local function emit(j,color)
        local token=source:sub(i,j-1)
        out[#out+1]=color and tint(token,color) or escape(token)
        i=j
    end
    local function longEnd(at)
        local eq=source:match("^%[(=*)%[",at)
        if eq==nil then return nil end
        local _,last=source:find("]"..eq.."]",at+#eq+2,true)
        return last and last+1 or n+1
    end
    local function quotedEnd(q)
        local j=i+1
        while j<=n do
            local ch=source:sub(j,j)
            if ch=="\\" then
                if source:sub(j+1,j+1)=="z" then
                    j=j+2; while j<=n and source:sub(j,j):match("%s") do j=j+1 end
                elseif source:sub(j+1,j+2)=="\r\n" then j=j+3 else j=j+2 end
            elseif ch==q then return j+1
            elseif ch=="\n" or ch=="\r" then return j
            else j=j+1 end
        end
        return n+1
    end
    local function numberEnd()
        local j=i
        local function digits(pattern)
            while j<=n and source:sub(j,j):match(pattern) do j=j+1 end
        end
        local prefix=source:sub(i,i+1):lower()
        if prefix=="0x" then
            j=j+2; digits("[%da-fA-F_]")
            if source:sub(j,j)=="." and source:sub(j,j+1)~=".." then j=j+1; digits("[%da-fA-F_]") end
            if source:sub(j,j):match("[pP]") then
                local exponent=j; j=j+1
                if source:sub(j,j):match("[+-]") then j=j+1 end
                local start=j; digits("[%d_]"); if start==j then j=exponent end
            end
        elseif prefix=="0b" then
            j=j+2; digits("[01_]")
        else
            digits("[%d_]")
            if source:sub(j,j)=="." and source:sub(j,j+1)~=".." then j=j+1; digits("[%d_]") end
            if source:sub(j,j):match("[eE]") then
                local exponent=j; j=j+1
                if source:sub(j,j):match("[+-]") then j=j+1 end
                local start=j; digits("[%d_]")
                if start==j then j=exponent end
            end
        end
        return math.max(i+1,j)
    end
    local scan
    local function interpolated(depth)
        emit(i+1,"#A9D7A8")
        while i<=n do
            local j=i
            while j<=n do
                local c=source:sub(j,j)
                if c=="\\" then
                    local last=source:match("^\\u{%x+}()",j)
                    j=last or math.min(n+1,j+2)
                elseif c=="`" or c=="{" then break else j=j+1 end
            end
            if j>i then emit(j,"#A9D7A8") end
            if i>n then break end
            local c=source:sub(i,i)
            emit(i+1,"#A9D7A8")
            if c=="`" then return end
            scan(true,depth+1)
        end
    end
    scan=function(interpolation,depth)
        if depth>64 then error("interpolation nesting limit") end
        local braces=0
        while i<=n do
            local c,two=source:sub(i,i),source:sub(i,i+1)
            if interpolation and c=="}" and braces==0 then emit(i+1,"#A9D7A8"); return end
            if two=="--" then
                emit(longEnd(i+2) or source:find("\n",i,true) or n+1,"#918D9E")
            elseif c=="[" then
                local j=longEnd(i); emit(j or i+1,j and "#A9D7A8" or nil)
            elseif c=='"' or c=="'" then emit(quotedEnd(c),"#A9D7A8")
            elseif c=="`" then interpolated(depth)
            elseif c:match("[%a_]") then
                local j=i+1; while j<=n and source:sub(j,j):match("[%w_]") do j=j+1 end
                local word=source:sub(i,j-1)
                local keyword=keywords[word] or (word=="type" and source:match("^%s+[%a_]",j)) or
                    (word=="export" and source:match("^%s+type%s+",j))
                emit(j,keyword and "#C39AFA" or builtins[word] and "#9CC9F4" or nil)
            elseif c:match("%d") or (c=="." and source:sub(i+1,i+1):match("%d") and source:sub(i-1,i-1)~=".") then emit(numberEnd(),"#E6C38C")
            else
                if interpolation then
                    if c=="{" then braces=braces+1 elseif c=="}" then braces=braces-1 end
                end
                emit(i+1)
            end
        end
    end
    scan(false,0)
    return table.concat(out)
end
local updateEditor,requestEditor
local editorState={revision=0,pending=false,cache={},source=nil,nums="1",count=1,maxWidth=0}
do
    local function showPlainEditor()
        editorState.revision=editorState.revision+1
        pages.richReady=false; input.TextTransparency=pages.fade or 0; highlighted.Visible=false; highlighted.TextTransparency=1
    end
    local function available()
        return not life.closed and currentPage=="code" and stage.Visible and selected~=nil and codeScroll.Visible
    end
    updateEditor=function()
        if life.closed then return end
        syncEditorSource()
        if not available() then return end
        local source=input.Text
        local changed=editorState.source~=source or editorState.first~=pages.lines[pages.index]
        local fontSize=25
        if changed then
            local cache,nextCache=editorState.cache,{}
            local maxWidth,count,nums=0,0,{}
            for line in (source.."\n"):gmatch("([^\n]*)\n") do
                count=count+1; nums[count]=tostring(count+pages.lines[pages.index]-1)
                if #line>0 then
                    local width=nextCache[line] or cache[line]
                    if not width then
                        local ok,bounds=pcall(function() return TextService:GetTextSize(line,fontSize,Enum.Font.Code,Vector2.new(100000,1000)) end)
                        width=ok and bounds.X or (#line*fontSize*.65)
                    end
                    nextCache[line]=width; maxWidth=math.max(maxWidth,width)
                end
            end
            editorState.cache=nextCache; editorState.source=source; editorState.count=count
            editorState.first=pages.lines[pages.index]
            editorState.nums=table.concat(nums,"\n"); editorState.maxWidth=maxWidth
        end
        local count=editorState.count
        local sized,bounds=pcall(function()
            return TextService:GetTextSize(tostring(count+editorState.first-1),fontSize,Enum.Font.Code,Vector2.new(10000,1000))
        end)
        local gutter=math.max(56,(sized and bounds and bounds.X or 56)+12)
        local left=gutter+40
        local viewWidth=codeScroll.Size.X.Offset
        local height=math.max(1,codeScroll.Size.Y.Offset-10,count*pages.lineHeight+10)
        local width=math.max(1,viewWidth-left-10,editorState.maxWidth+12)
        input.Position=pos(left,5); highlighted.Position=input.Position
        input.Size=size(width,height); highlighted.Size=input.Size; numbers.Size=size(gutter,height)
        codeScroll.CanvasSize=size(math.max(viewWidth,left+width+10),math.max(codeScroll.Size.Y.Offset,height+10))
        if numbers.Text~=editorState.nums then numbers.Text=editorState.nums end
        if not pages.valid or not prefs.syntax or not source:match("%S") then showPlainEditor(); return end
        if editorState.richSource==source and highlighted.Visible and pages.richReady
            and highlighted.ContentText==source and highlighted.TextFits then return end
        showPlainEditor()
        local revision=editorState.revision
        if #source>pages.limit then return end
        local ok,rich=pcall(highlight,source)
        if not ok or #rich>100000 then return end
        local assigned=pcall(function() highlighted.Text=rich end)
        if not assigned then return end
        highlighted.Visible=true
        local function check(attempt)
            if life.closed or revision~=editorState.revision or not input.Parent or not highlighted.Parent then return end
            if not available() or not prefs.syntax or input.Text~=source then showPlainEditor(); return end
            local ready,valid=pcall(function()
                return highlighted.ContentText==source and highlighted.TextBounds.X>0 and highlighted.TextBounds.Y>0 and highlighted.TextFits
            end)
            if ready and valid then
                pages.richReady=true; highlighted.TextTransparency=pages.fade or 0; input.TextTransparency=1; editorState.richSource=source
            elseif attempt<8 then task.delay(.05,function() check(attempt+1) end)
            else showPlainEditor() end
        end
        task.defer(function() check(1) end)
    end
    requestEditor=function()
        if life.closed then return end
        if editorState.pending then return end
        editorState.pending=true
        task.delay(.04,function()
            editorState.pending=false
            if not life.closed then updateEditor() end
        end)
    end
    input:GetPropertyChangedSignal("Text"):Connect(function()
        if life.closed or switching then return end
        syncEditorSource(); showPlainEditor(); requestEditor(); pages.follow()
    end)
    input.Focused:Connect(function() requestEditor(); pages.follow() end)
    input.FocusLost:Connect(function()
        if life.closed then return end
        syncEditorSource(); requestEditor()
        if selected then
            local store=libraryFor(selected)
            task.defer(function() if not life.closed then store.report() end end)
        end
    end)
end
pages.lineHeight=30
do
    local function measure(t) return TextService:GetTextSize(t,25,Enum.Font.Code,Vector2.new(100000,2000)) end
    local ok,h=pcall(function() return (measure("X"..string.rep("\nX",10)).Y-measure("X").Y)/10 end)
    if ok and h>0 then pages.lineHeight=h end
    function pages.follow()
        if pages.scheduled or not input:IsFocused() or life.closed then return end
        pages.scheduled=true
        task.delay(.055,function()
            pages.scheduled=false
            if life.closed or not input:IsFocused() or input.CursorPosition<1 or not pages.valid then return end
            local prefix=input.Text:sub(1,input.CursorPosition-1)
            local _,n=prefix:gsub("\n","")
            local line=prefix:sub((prefix:match(".*()\n") or 0)+1)
            local good,w=pcall(measure,line)
            local k=math.max(.01,scale.Scale)
            local x=(input.Position.X.Offset+(good and w.X or 0))*k
            local y=(5+n*pages.lineHeight)*k
            local offset=codeScroll.CanvasPosition
            local window=codeScroll.AbsoluteWindowSize
            local function reveal(p,v,extent,pad)
                if p<v then return math.max(0,p-pad) end
                if p+pad>v+extent then return math.max(0,p+pad-extent) end
                return v
            end
            codeScroll.CanvasPosition=Vector2.new(reveal(x,offset.X,window.X,16*k),reveal(y,offset.Y,window.Y,(pages.lineHeight+4)*k))
        end)
    end
    input:GetPropertyChangedSignal("CursorPosition"):Connect(pages.follow)
    pages.refresh=updateEditor
    local function turn(delta)
        if life.closed or not selected then return end
        if input:IsFocused() then input:ReleaseFocus() end
        syncEditorSource()
        local at=pages.index+delta
        if at<1 or at>#pages.starts then return end
        pages.assign(selected,at,true)
        updateEditor(); codeScroll.CanvasPosition=Vector2.zero
    end
    pages.prev.Activated:Connect(function() turn(-1) end)
    pages.next.Activated:Connect(function() turn(1) end)
    pages.jump.Activated:Connect(function()
        local item=selected
        askText("Go to Page","Total "..#pages.starts.." pages; saving and running always use the full text",tostring(pages.index),"Go",function(value)
            if item~=selected then return end
            local n=tonumber(value)
            if not n or n%1~=0 or n<1 or n>#pages.starts then toast("Page number out of range","error"); return end
            turn(n-pages.index)
        end)
    end)
end
local tabMotion
local selectionSerial=0
local function selectTab(tab,inserted)
    selectionSerial=selectionSerial+1; local serial=selectionSerial
    if life.closed then return end
    local changed=selected~=tab
    if changed and selected then
        syncEditorSource()
        selected.scroll=codeScroll.CanvasPosition
        local previous=libraryFor(selected)
        if previous.dirty then previous.changed() end
        if input:IsFocused() then input:ReleaseFocus() end
        syncEditorSource()
        task.defer(function() if not life.closed then previous.report() end end)
    end
    selected=tab
    if tab and changed then tab.editSession=false end
    pages.assign(tab,tab and tab.page)
    pages.richReady=false; input.TextTransparency=pages.fade or 0; highlighted.Visible=false; highlighted.TextTransparency=1
    editorState.revision=editorState.revision+1
    codeScroll.Visible=currentPage=="code" and tab~=nil; bar.Visible=currentPage=="code" and tab~=nil
    if changed and tab then
        selectionTime=math.max(selectionTime+1,DateTime.now().UnixTimestampMillis)
        libraryFor(tab).changed()
    end
    if tab then
        local target=tab.scroll or Vector2.zero
        updateEditor()
        codeScroll.CanvasPosition=target
        task.defer(function() if not life.closed and selectionSerial==serial and selected==tab then codeScroll.CanvasPosition=target end end)
    end
    if refreshList then refreshList(inserted and tab or nil) end
    if changed and tab and currentPage=="code" then
        if tabMotion then tabMotion:Cancel() end
        local baseY=pages.codeY or 38
        codeScroll.Position=pos(24,baseY+12)
        tabMotion=tween(codeScroll,"slide",{Position=pos(24,baseY)})
    end
end
local console={collapsed=false}
do
    local categories={"All","Print","Warning","Error"}
    local inks={C.purple,C.text,Color3.fromRGB(250,195,105),C.red}
    local entries,groups={},{ {},{},{},{} }
    local filter,anchor=1,nil
    local window=32
    local view,queued,connection
    local mirrored={}
    local function stamp(ts)
        if type(ts)~="number" or ts<1 or ts~=ts or ts>=1e12 then ts=os.time() end
        local ok,value=pcall(os.date,"%H:%M:%S",math.floor(ts))
        return ok and value or "--:--:--"
    end
    local function schedule()
        if not view or queued or not stage.Visible or life.closed then return end
        queued=true
        task.delay(.12,function()
            queued=false
            if not life.closed and view and stage.Visible then console.draw(false) end
        end)
    end
    local function append(kind,message,ts,tag)
        if life.closed then return end
        local body=tostring(message)
        if not utf8.len(body) then body=body:gsub("[\128-\255]",function(c) return string.format("\\x%02X",c:byte()) end) end
        body=body:gsub("%z","\\0")
        local item={time=stamp(ts),kind=kind,body=body,tag=tag or categories[kind]}
        entries[#entries+1]=item
        groups[1][#groups[1]+1]=item
        if kind==1 then
            if view and stage.Visible then console.draw(false) end
        else
            groups[kind][#groups[kind]+1]=item
            schedule()
        end
    end
    function console.execution(name,elapsed,run)
        if life.closed then return end
        if elapsed==nil then
            -- 视频里点击运行就立即弹绿色 Code executed!（代码已提交执行），
            -- 不等脚本跑完；这样 yield / 循环 / 报错的脚本也能看到提示
            append(1,"Started running "..name,nil,"Run")
            toast("Code executed!",nil,run)
            return
        end
        local ticks=math.floor(math.max(0,elapsed)*100+.5)
        local minutes=math.floor(ticks/6000)
        local duration=string.format("%d.%02ds",math.floor(ticks/100)%60,ticks%100)
        if minutes>0 then duration=minutes.."min "..duration end
        append(1,name.." finished in "..duration,nil,"Run")
        -- 完成时只记日志，不重复弹 Code executed!（开始时已弹）；
        -- 脚本若报错，runSource 会用同一 notice 句柄把这条通知转成红色 error
    end
    local function receive(message,kind,ts)
        if life.closed then return end
        if kind==Enum.MessageType.MessageWarning and mirrored[message] then
            local count=mirrored[message]
            mirrored[message]=count>1 and count-1 or nil
            return
        end
        local category=kind==Enum.MessageType.MessageError and 4 or kind==Enum.MessageType.MessageWarning and 3 or 2
        append(category,message,ts,category==4 and "Client" or nil)
    end
    function console.start()
        local ok,service=pcall(function() return game:GetService("LogService") end)
        if not ok or not service then return end
        local read,history=pcall(function() return service:GetLogHistory() end)
        if read and type(history)=="table" then
            for _,entry in ipairs(history) do
                if type(entry)=="table" and entry.message~=nil then
                    receive(entry.message,entry.messageType,entry.timestamp or entry.time)
                end
            end
        end
        pcall(function()
            connection=service.MessageOut:Connect(function(message,kind) receive(message,kind) end)
        end)
    end
    function console.stop()
        if connection then connection:Disconnect(); connection=nil end
        view=nil
        table.clear(entries); table.clear(mirrored)
        for _,list in ipairs(groups) do table.clear(list) end
    end
    function console.failure(phase,origin,detail,run)
        if life.closed then return end
        local message="["..origin.."] "..tostring(detail)
        if phase=="Compile Error" or phase=="Runtime Error" then
            message="[Run "..origin.."] "..tostring(detail)
        end
        append(4,message,nil,phase)
        local line="[KRNL] "..phase.." "..message
        if connection then
            mirrored[line]=(mirrored[line] or 0)+1
            task.delay(3,function() mirrored[line]=nil end)
        end
        warn(line)
        toast(phase.."; see the console for details","error",run)
    end
    local function formatted(item)
        return "["..item.time.."] ["..item.tag.."] "..item.body
    end
    local function manualCopy(content)
        local id=showModal(650,415)
        local starts=pages.split(content)
        local at=1
        text(modal,"Copy Log Manually",26,12,380,55,29,C.text,Enum.Font.GothamBold)
        local caption=text(modal,"",26,68,598,37,21,C.muted)
        local box=make("TextBox",{Position=pos(26,112),Size=size(598,198),BackgroundColor3=C.input,
            BorderSizePixel=0,ClearTextOnFocus=false,MultiLine=true,TextWrapped=true,TextSize=20,
            TextColor3=C.text,Font=Enum.Font.Code,TextXAlignment=Enum.TextXAlignment.Left,
            TextYAlignment=Enum.TextYAlignment.Top,Text="",ZIndex=4},modal)
        round(box,9)
        local function page(delta)
            if not modalOpen or id~=modalSerial then return end
            at=math.clamp(at+delta,1,#starts)
            box.Text=content:sub(starts[at],(starts[at+1] or #content+1)-1)
            caption.Text="Cannot write to clipboard directly; please copy part "..at.." / "..#starts.." part"
            pcall(function() box:CaptureFocus(); box.CursorPosition=#box.Text+1; box.SelectionStart=1 end)
        end
        pill(modal,"Previous",26,332,168,59,C.input,C.text,function() page(-1) end)
        pill(modal,"Next",208,332,168,59,C.input,C.text,function() page(1) end)
        pill(modal,"Close",459,332,165,59,C.purple2,C.white,hideModal)
        page(0)
    end
    function console.copy()
        local count=#entries
        if count==0 then toast("No logs","info"); return end
        local lines=table.create(count)
        for i=1,count do lines[i]=formatted(entries[i]) end
        local content=table.concat(lines,"\n")
        local writer=type(setclipboard)=="function" and setclipboard
            or type(toclipboard)=="function" and toclipboard
            or type(set_clipboard)=="function" and set_clipboard
        local serial=modalSerial
        if writer then
            local ok,result=pcall(writer,content)
            if ok and result~=false then toast("Copied all "..count.." log entries"); return end
        end
        if not life.closed and serial==modalSerial and view and stage.Visible then manualCopy(content) end
    end
    local function chunks(item)
        if item.parts then return item.parts end
        local body=item.body
        local parts={}
        local from=1
        repeat
            local stop=math.min(from+959,#body)
            while stop<#body and body:byte(stop+1)>=128 and body:byte(stop+1)<192 do stop-=1 end
            local segment=body:sub(from,stop)
            local count=0
            for pos in segment:gmatch("()\n") do
                count+=1
                if count==18 then stop=from+pos-1; break end
            end
            parts[#parts+1]=body:sub(from,stop)
            from=stop+1
        until from>#body
        item.parts=parts
        return parts
    end
    local function glyph(root,kind,x,y,px,color)
        local g=frame(root,x,y,px,px,C.bg,nil,3)
        g.BackgroundTransparency=1
        local v=frame(g,0,0,32,32,C.bg,nil,2)
        v.BackgroundTransparency=1
        make("UIScale",{Scale=px/32},v)
        local function pen(x1,y1,x2,y2)
            line(v,x1,y1,x2,y2,color,2.7)
        end
        if kind=="all" then
            for _,a in ipairs({7,16,25}) do
                frame(v,2,a-2,4,4,color,2,3)
                pen(10,a,30,a)
            end
        elseif kind=="print" then
            path(v,{{5,6},{15,16},{5,26}},color,3)
            pen(17,26,30,26)
        elseif kind=="warning" then
            path(v,{{14,4},{18,4},{30,25},{28,28},{4,28},{2,25},{14,4}},color,2.6)
            pen(16,11,16,18); frame(v,14,21,4,4,color,2,3)
        elseif kind=="error" then
            outline(v,3,3,26,26,color,13,2.6)
            pen(11,11,21,21); pen(21,11,11,21)
        elseif kind=="prev" then
            path(v,{{21,5},{10,16},{21,27}},color,3)
        elseif kind=="next" then
            path(v,{{11,5},{22,16},{11,27}},color,3)
        elseif kind=="latest" then
            pen(16,3,16,21)
            path(v,{{6,12},{16,22},{26,12}},color,2.8)
            pen(5,28,27,28)
        elseif kind=="copy" then
            outline(v,11,10,18,19,color,4,2.6)
            path(v,{{7,22},{5,22},{3,20},{3,6},{6,3},{19,3},{21,5},{21,6}},color,2.6)
        end
        return g
    end
    local function smallCount(n)
        if n<1000 then return tostring(n) end
        return string.format("%.1fk",n/1000)
    end
    local function refreshControls(v,first,last,count)
        v.summary.Text=categories[filter].."  ·  "..count.." entries"..(connection and "" or "  ·  listener unavailable")
        local range=last==0 and "0 / 0" or first.."–"..last.." / "..count
        if #range>15 then range=math.ceil(last/window).."/"..math.ceil(count/window) end
        v.range.Text=range
        v.range.TextSize=math.clamp(math.floor(165/(utf8.len(range) or #range)),11,20)
        for i,row in ipairs(v.filters) do
            local active=i==filter
            row.count.Text=smallCount(#groups[i])
            if row.active~=active then
                row.active=active
                row.root.BackgroundColor3=active and C.selected or C.panel
                row.root.BackgroundTransparency=active and .08 or 1
                row.label.TextColor3=active and C.purple or C.text
                row.count.TextColor3=active and C.purple or C.muted
                row.selected.Visible=active
                row.normal.Visible=not active
                row.accent.Visible=active
            end
        end
        local function enable(action,on)
            life.setControl(action.button,"Active",on)
            action.on.Visible=on
            action.off.Visible=not on
        end
        enable(v.prev,first>1)
        enable(v.next,last<count)
        enable(v.latest,count>0)
        enable(v.copy,#entries>0)
    end
    function console.draw(reset)
        local v=view
        if not v or not v.scroll.Parent then return end
        local list=groups[filter]
        local last=math.min(anchor or #list,#list)
        local first=math.max(1,last-window+1)
        local scroll=v.scroll
        local old=scroll.CanvasPosition.Y
        local nearEnd=old>=math.max(0,scroll.AbsoluteCanvasSize.Y-scroll.AbsoluteWindowSize.Y)-12
        if not reset and not anchor and not nearEnd and v.last and v.last>=window and #list>v.last then
            anchor=v.last; last=anchor; first=math.max(1,last-window+1)
        end
        local bottom=not anchor and (reset or nearEnd)
        refreshControls(v,first,last,#list)
        if not reset and v.last==last then return end
        v.last=last
        local y,used=5,0
        local usedBar=0
        local function bar(by,bh,color)
            usedBar+=1
            local o=v.bars[usedBar]
            if not o then
                o=frame(scroll,0,0,3,1,color,nil,3); v.bars[usedBar]=o
            end
            o.Position=pos(0,by); o.Size=size(3,math.max(8,bh))
            o.BackgroundColor3=color; o.Visible=true
        end
        local function label(value,x,w,h,sz,color,font)
            used+=1
            local o=v.pool[used]
            if not o then
                o=text(scroll,"",0,0,1,1,sz,color,font,Enum.TextXAlignment.Left,3)
                o.TextYAlignment=Enum.TextYAlignment.Top
                o.TextWrapped=true; o.RichText=false; o.AutoLocalize=false
                v.pool[used]=o
            end
            o.Position=pos(x,y); o.Size=size(w,h)
            o.TextSize=sz; o.Font=font; o.TextColor3=color; o.Text=value; o.Visible=true
        end
        v.empty.Visible=last==0
        v.emptyText.Text=not connection and "Listener unavailable" or filter==1 and "Waiting for client output" or "No "..categories[filter].." logs"
        local narrow=v.width<590
        local x=narrow and 12 or 236
        local width=v.width-x-18
        for i=first,last do
            local item=list[i]
            local ink=inks[item.kind]
            local startY=y
            label(item.time,9,112,33,21,C.muted,Enum.Font.Code)
            label(item.tag,128,103,33,21,item.kind==2 and Color3.fromRGB(155,152,178) or ink,Enum.Font.GothamMedium)
            if narrow then y+=31 end
            for _,part in ipairs(chunks(item)) do
                local bounds=TextService:GetTextSize(part,23,Enum.Font.Code,Vector2.new(width-5,100000))
                local h=math.max(31,math.ceil(bounds.Y)+6)
                label(part,x,width,h,23,ink,Enum.Font.Code)
                y+=h
            end
            bar(startY,y-startY-10,item.kind==4 and C.red or item.kind==3 and Color3.fromRGB(250,195,105) or item.kind==1 and C.purple or C.purple2)
            y+=narrow and 19 or 13
        end
        for i=used+1,#v.pool do v.pool[i].Visible=false end
        for i=usedBar+1,#v.bars do v.bars[i].Visible=false end
        scroll.CanvasSize=size(0,y+5)
        v.revision+=1
        if bottom then
            local rev=v.revision
            task.defer(function()
                if view==v and rev==v.revision and scroll.Parent then
                    scroll.CanvasPosition=Vector2.new(0,math.max(0,scroll.AbsoluteCanvasSize.Y-scroll.AbsoluteWindowSize.Y))
                end
            end)
        elseif reset then scroll.CanvasPosition=Vector2.zero end
    end
    function console.unmount()
        if view then
            if view.entry then view.entry:Cancel() end
            clearPulses(view.drawer)
            view.drawer:Destroy()
            view=nil
        end
    end
    function console.layout()
        local v=view
        if not v then return end
        local w,h=extra.Size.X.Offset,extra.Size.Y.Offset
        extraContent.Position=pos(0,0); extraContent.Size=size(w,h)
        if v.entry then v.entry:Cancel(); v.entry=nil end
        v.drawer.Size=listScroll.Size
        local top=console.collapsed and (compact and 66 or 109) or 18
        local barScale=math.min(1,(w+12)/450)
        local barY=h-15-91*barScale
        v.barScale.Scale=barScale
        v.toolbar.Position=pos((w-450*barScale)/2,barY)
        v.summary.Visible=console.collapsed
        v.summary.Position=pos(10,compact and 0 or 19)
        v.summary.Size=size(w-(compact and 22 or 143),52)
        v.width=w
        local sh=math.max(50,barY-top-19)
        v.scroll.Position=pos(0,top)
        v.scroll.Size=size(w,sh)
        v.empty.Position=pos((w-280)/2,top+(sh-100)/2)
        console.draw(true)
    end
    function console.mount(animate)
        extraTitle.Visible=false
        local v={filters={},pool={},bars={},revision=0}
        view=v
        local drawer=make("ScrollingFrame",{Name="LogCategories",Position=listScroll.Position,Size=listScroll.Size,
            BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=4,ScrollBarImageColor3=C.purple,
            ScrollingDirection=Enum.ScrollingDirection.Y,CanvasSize=size(0,70+4*73)},side)
        v.drawer=drawer
        local width=listScroll.Size.X.Offset-4
        text(drawer,"KRNL Console",12,2,width-24,34,26,C.text,Enum.Font.GothamBold)
        text(drawer,"LOG STREAM",13,34,width-24,22,15,C.purple,Enum.Font.GothamMedium)
        local shapes={"all","print","warning","error"}
        for i=1,4 do
            local row=frame(drawer,7,70+(i-1)*73,width-14,64,C.panel,14,2)
            local accent=frame(row,0,14,4,36,C.purple,2,2); accent.Visible=false
            local label=text(row,i==1 and width>=276 and "All Logs" or categories[i],59,0,width-153,64,26,C.text)
            label.TextTruncate=Enum.TextTruncate.AtEnd
            local count=text(row,"",width-98,0,66,64,22,C.muted,Enum.Font.Code,Enum.TextXAlignment.Right)
            count.TextScaled=false; count.TextWrapped=false; count.TextSize=20
            local normal=glyph(row,shapes[i],16,18,28,C.muted)
            local selectedIcon=glyph(row,shapes[i],16,18,28,C.purple)
            v.filters[i]={root=row,label=label,count=count,normal=normal,selected=selectedIcon,accent=accent}
            local b=hit(row,0,0,width-14,64)
            b.Name="Filter"..i
            pressMotion(b,row)
            b.Activated:Connect(function()
                if view~=v or life.closed then return end
                filter=i; anchor=nil
                if compact and not console.collapsed then toggleSide()
                else console.draw(true) end
            end)
        end
        v.summary=text(extraContent,"",10,19,260,52,26,C.text)
        v.summary.TextTruncate=Enum.TextTruncate.AtEnd
        v.scroll=make("ScrollingFrame",{Name="ClientLogs",BackgroundTransparency=1,BorderSizePixel=0,
            ScrollBarThickness=4,ScrollBarImageColor3=C.purple,ScrollingDirection=Enum.ScrollingDirection.Y,
            CanvasSize=size(0,0)},extraContent)
        local empty=frame(extraContent,0,0,280,100,C.panel,nil,2)
        empty.BackgroundTransparency=1; v.empty=empty
        local eBadge=frame(empty,110,0,60,60,Color3.fromRGB(24,18,40),30,2)
        stroke(eBadge,Color3.fromRGB(52,38,84),2,.5)
        icon(eBadge,"code",11,11,38,C.purple)
        v.emptyText=text(empty,"",0,66,280,34,21,C.muted,Enum.Font.GothamMedium,Enum.TextXAlignment.Center)
        local dock=actionBar(extraContent,{261,351})
        local dockEdge=frame(dock,16,0,418,2,C.purple,nil,4); dockEdge.BackgroundTransparency=.55
        v.toolbar=dock
        v.barScale=make("UIScale",{Scale=1},dock)
        local function tool(kind,title,cx,tint,fn)
            local holder=frame(dock,0,0,41,41,C.panel,nil,3)
            holder.BackgroundTransparency=1; holder.AnchorPoint=Vector2.new(.5,.5); holder.Position=pos(cx,46)
            local on=glyph(holder,kind,0,0,41,tint)
            local off=glyph(holder,kind,0,0,41,C.dim)
            local b=hit(dock,cx-40,3,80,85)
            b.Name=title
            pressMotion(b,holder)
            local hint=frame(dock,math.clamp(cx-65,0,320),-55,130,46,C.selected,12,12)
            hint.Visible=false
            text(hint,title,0,0,130,46,21,C.text,Enum.Font.GothamMedium,Enum.TextXAlignment.Center)
            b.MouseEnter:Connect(function() if not UserInputService.TouchEnabled then hint.Visible=true end end)
            b.MouseLeave:Connect(function() hint.Visible=false end)
            b.Activated:Connect(function()
                if life.closed or view~=v or not b.Active then return end
                hint.Visible=false; fn()
            end)
            return {button=b,on=on,off=off}
        end
        v.range=text(dock,"",78,0,112,91,20,C.text,Enum.Font.Code,Enum.TextXAlignment.Center)
        v.range.TextScaled=false; v.range.TextWrapped=false
        v.prev=tool("prev","Previous Page",43,C.muted,function()
            local last=anchor or #groups[filter]
            if last>window then anchor=last-window; console.draw(true) end
        end)
        v.next=tool("next","Next Page",219,C.muted,function()
            if not anchor then return end
            anchor+=window
            if anchor>=#groups[filter] then anchor=nil end
            console.draw(true)
        end)
        v.latest=tool("latest","Jump to Latest",307,C.purple,function() anchor=nil; console.draw(true) end)
        v.copy=tool("copy","Copy All",403,C.green,console.copy)
        console.layout()
        if animate then
            local goal=v.scroll.Position
            v.scroll.Position=pos(0,goal.Y.Offset+12)
            v.entry=tween(v.scroll,"slide",{Position=goal})
        end
    end
end
console.start()
local function runSource(source,origin)
    if type(source)~="string" or not source:match("%S") then toast("No code to run","error"); return end
    origin=origin or (selected and selected.name) or "Editor"
    if type(loadstring)~="function" then
        console.failure("Compile Error",origin,"The current environment does not support loadstring"); return
    end
    local ok,fn,err=pcall(loadstring,source)
    if not ok or type(fn)~="function" then
        local detail=err
        if not ok then detail=fn end
        console.failure("Compile Error",origin,detail or "The compiler returned no error details")
        return
    end
    task.spawn(function()
        local notice={}
        console.execution(origin,nil,notice)
        local started=os.clock()
        local success,result=xpcall(fn,function(reason)
            local message=tostring(reason)
            if debug and type(debug.traceback)=="function" then
                local traced,stack=pcall(debug.traceback,message,2)
                if traced and type(stack)=="string" then return stack end
            end
            return message
        end)
        local elapsed=os.clock()-started
        if success then
            console.execution(origin,elapsed,notice)
        else
            -- 用同一 notice 句柄把开始时的绿色 Code executed! 转成红色错误通知
            console.failure("Runtime Error",origin,result,notice)
        end
    end)
end
local function newTab(name,source)
    local tab={name=name or tabNames.next(),source=source or DEFAULT_SOURCE}
    table.insert(tabs,1,tab); libraries.draft.changed(); selectTab(tab,true); return tab
end
local function removeItem(items,item)
    for i,v in ipairs(items) do if v==item then table.remove(items,i); return i end end
end
local function removeTab(tab)
    askDelete("Close this tab?","This will permanently delete it!",function()
        syncEditorSource()
        local idx
        local replacement
        if not libraries.draft.commit(function()
            idx=removeItem(tabs,tab)
            if #tabs==0 then replacement={name=tabNames.next(),source=DEFAULT_SOURCE}; tabs[1]=replacement end
        end,function()
            if replacement then removeItem(tabs,replacement) end
            if idx then table.insert(tabs,idx,tab) end
        end) then return false end
        if selected==tab then selected=nil; selectTab(tabs[math.min(idx or 1,#tabs)]) else refreshList() end
    end,"Tab deleted")
end
local function renameTab()
    if not selected then toast("Please select a tab or script first","error"); return end
    syncEditorSource()
    local tab=selected
    askText(tab.isSaved and "Rename script" or "Rename tab",tab.undo and "Can rename, or restore the previous version" or ("Enter a new "..(tab.isSaved and "script" or "tab").." name"),tab.name,"Rename",function(value)
        life.pendingWrite=false
        if tab.isSaved then
            local leaf=scriptFiles.name(value,tab)
            if not leaf or leaf==tab.file then return end
            local previous,old=tab.name,tab.file
            if not libraries.saved.commit(function()
                tab.file=leaf; tab.name=scriptFiles.stem(leaf)
            end,function()
                tab.file=old; tab.name=previous
            end,{old=old}) then return end
        else
            local previous=tab.name
            if not libraries.draft.commit(function() tab.name=value end,function() tab.name=previous end) then return end
        end
        if not life.closed then refreshList(); if not life.pendingWrite then toast(tab.isSaved and "Script renamed!" or "Tab renamed!") end end
    end,false,tab.undo and function()
        if selected~=tab then return end
        syncEditorSource()
        pages.replace(tab,tab.undo,true)
        toast("Restored the previous version; you can restore again")
    end)
end
local function saveTo(items)
    if not selected then toast("Please select a tab or script first","error"); return end
    if input:IsFocused() then input:ReleaseFocus() end
    syncEditorSource()
    local origin=selected
    local source,name=origin.source,origin.name
    askText("Save Script",libraries.saved.memory and "Kept in this session only" or "Save to KRNL/Scripts, default extension .lua",
        origin.isSaved and (name.." copy.lua") or name,"Save",function(value)
        local leaf=scriptFiles.name(value)
        if not leaf then return end
        if selected==origin then
            syncEditorSource()
            source=origin.source

        end
        local item={name=scriptFiles.stem(leaf),file=leaf,source=source,isSaved=true}
        local ok,status=libraries.saved.commit(function() table.insert(items,1,item) end,function() removeItem(items,item) end)
        if ok then
            if not life.closed then if compact and not collapsed then toggleSide() end; selectTab(item); if not status then toast(libraries.saved.memory and "Saved in this session only" or ("Saved "..item.file)) end end
        end
    end)
end
local listState={rows={},headers={},contentHeight=0}
local function settleRow(r)
    if r.fade then
        for _,entry in ipairs(r.fade) do
            entry[4]:Cancel()
            if entry[1].Parent then entry[1][entry[2]]=entry[3] end
        end
        r.fade=nil
    end
end
refreshList=function(inserted)
    if life.closed then return end
    local y=0
    local live={}
    local w=math.max(200,listScroll.Size.X.Offset-4)
    local function heading(key,label,onAdd)
        local h=listState.headers[key]
        if not h then
            h={title=text(listBody,label,8,y,w-56,56,30,C.text,Enum.Font.GothamMedium),plus=icon(listBody,"plus",w-37,y+15,28,C.text),button=hit(listBody,w-54,y,54,56)}
            h.button.Activated:Connect(onAdd); listState.headers[key]=h
        end
        h.title.Position=pos(8,y); h.title.Size=size(w-56,56)
        h.plus.Position=pos(w-37,y+15); h.button.Position=pos(w-54,y)
        y=y+(key=="tabs" and 70 or 64)
    end
    local function itemRow(item,items,isTab)
        live[item]=true
        local active=selected==item
        local r=listState.rows[item]
        if not r then
            local row=frame(listBody,7,y,w-14,64,C.panel,14,2)
            local iconName=isTab and "code" or "star"
            local iconColor=isTab and C.purple2 or Color3.fromRGB(198,158,88)
            r={row=row,icon=icon(row,iconName,16,18,28,iconColor),label=text(row,item.name,59,0,w-108,64,26,C.text),click=hit(row,0,0,w-60,64,7)}
            r.label.TextTruncate=Enum.TextTruncate.AtEnd
            r.click.Activated:Connect(function() if compact and not collapsed then toggleSide() end; if selected~=item then selectTab(item) end end)
            r.close=icon(row,"close",w-59,17,30,Color3.fromRGB(103,78,144))
            r.remove=hit(row,w-66,0,52,64,9)
            r.remove.Activated:Connect(function()
                if isTab then removeTab(item) else
                    askDelete("Delete this script?",libraries.saved.memory and "The script will be removed from this session" or ("Will delete file "..item.file),function()
                        syncEditorSource()
                        local idx
                        if not libraries.saved.commit(function() idx=removeItem(items,item) end,function()
                            if idx then table.insert(items,idx,item) end
                        end,{old=item.file}) then return false end
                        if selected==item then
                            selected=nil; selectTab(items[math.min(idx or 1,#items)] or tabs[1])
                        else refreshList() end
                    end,"Script deleted")
                end
            end)
            listState.rows[item]=r
        end
        settleRow(r)
        r.row.BackgroundColor3=active and C.selected or C.panel; r.row.BackgroundTransparency=active and .08 or 1
        r.row.Size=size(w-14,64); r.label.Text=item.name; r.label.TextColor3=active and C.purple or C.text
        r.label.Size=size(w-108,64); r.click.Size=size(w-60,64)
        r.close.Position=pos(w-59,17); r.remove.Position=pos(w-66,0)
        r.close.Visible=active or not isTab; r.remove.Visible=r.close.Visible
        if r.active~=active then
            r.icon:Destroy()
            if isTab then
                r.icon=icon(r.row,"code",16,18,28,active and Color3.fromRGB(122,81,193) or C.purple2)
            else
                r.icon=icon(r.row,"star",16,18,28,active and Color3.fromRGB(232,196,124) or Color3.fromRGB(198,158,88))
            end
            r.active=active
        end
        if r.motion then r.motion:Cancel(); r.motion=nil end
        local target=pos(7,y)
        if inserted==item then
            r.row.Position=pos(26,y-7); r.motion=tween(r.row,"slide",{Position=target})
            r.fade={}
            local function reveal(o,property)
                local final=o[property]
                if final<1 then
                    o[property]=1
                    r.fade[#r.fade+1]={o,property,final,tween(o,"enter",{[property]=final})}
                end
            end
            reveal(r.row,"BackgroundTransparency")
            for _,o in ipairs(r.row:GetDescendants()) do
                if o:IsA("GuiObject") then
                    reveal(o,"BackgroundTransparency")
                    if o:IsA("TextLabel") or o:IsA("TextButton") then reveal(o,"TextTransparency") end
                    if o:IsA("ImageLabel") or o:IsA("ImageButton") then reveal(o,"ImageTransparency") end
                elseif o:IsA("UIStroke") then reveal(o,"Transparency") end
            end
        elseif inserted and r.row.Position~=target then r.motion=tween(r.row,"slide",{Position=target})
        else r.row.Position=target end
        y=y+73
    end
    heading("tabs","Tabs",function()
        if life.closed or currentPage~="code" then return end
        local ok,err=xpcall(function()
            if compact and not collapsed then toggleSide() end
            newTab()
        end,function(reason)
            local detail=tostring(reason)
            if debug and type(debug.traceback)=="function" then
                local traced,stack=pcall(debug.traceback,detail,2)
                if traced and type(stack)=="string" then return stack end
            end
            return detail
        end)
        if not ok then console.failure("Failed to create","Tab",err) end
    end)
    for _,v in ipairs(tabs) do if not v.auto then itemRow(v,tabs,true) end end
    y=y+7; heading("saved","Saved scripts",function() saveTo(saved) end)
    for _,v in ipairs(saved) do itemRow(v,saved,false) end
    y=y+7; heading("autoexecute","Auto-execute",function()
        if life.closed or currentPage~="code" then return end
        askConfirm("Auto-execute tab?","You can undo this action by pressing the tab's X icon.","Auto-execute",function()
            local tab={name=tabNames.next(),source="",auto=true}
            table.insert(tabs,1,tab); libraries.draft.changed(); selectTab(tab,true)
        end,"Success!")
    end)
    for _,v in ipairs(tabs) do if v.auto then itemRow(v,tabs,true) end end
    for item,r in pairs(listState.rows) do
        if not live[item] then settleRow(r); if r.motion then r.motion:Cancel() end; r.row:Destroy(); listState.rows[item]=nil end
    end
    listState.contentHeight=y
    local height=math.max(listScroll.Size.Y.Offset,y)
    listBody.Size=size(w,height); listScroll.CanvasSize=size(0,height)
end
local function applyPanelShell()
    local bare=currentPage=="search"
    for _,st in ipairs(panelBorders) do
        local isEditor = st==editorStroke or (editorInner and st==editorInner:FindFirstChildOfClass("UIStroke"))
        st.Enabled=prefs.borders and not (bare and isEditor)
    end
    if editor then
        editor:SetAttribute("HidePanelShadow",bare)
        if editorShadow then editorShadow.Visible=not bare end
    end
end
local function applyAppearance()
    applyPanelShell()
end
local rimDirty=false
local function slider(p,x,y,w,value,min,max,step,callback,fmt,opts)
    opts=opts or {}
    local infSlot=opts.infinite==true
    local SENT=opts.sentinel or 0
    local infText=opts.infText or "∞"
    local emax=infSlot and (max+step) or max
    local track=frame(p,x,y+16,w,12,Color3.fromRGB(46,34,68),6,3)
    local fill=frame(track,0,0,0,12,Color3.fromRGB(86,62,255),6,4)
    local knob=frame(track,0,6,19,34,Color3.fromRGB(238,234,255),6,5); knob.AnchorPoint=Vector2.new(.5,.5)
    -- 拖动时滑块下方的数值气泡（对齐视频：只在拖动中显示当前值）
    local bubble,bubbleLabel
    if fmt then
        bubble=frame(p,x,y+58,66,30,Color3.fromRGB(42,34,62),8,7)
        bubble.AnchorPoint=Vector2.new(.5,0); bubble.Visible=false
        stroke(bubble,Color3.fromRGB(72,54,104),1,.22)
        bubbleLabel=text(bubble,"",0,0,66,30,16,C.text,Enum.Font.GothamMedium,Enum.TextXAlignment.Center,8)
    end
    local touch=hit(p,x-10,y-8,w+20,62,8)
    local drag=nil
    local knobSizeTween
    local function knobPress(down)
        if knobSizeTween then knobSizeTween:Cancel() end
        knobSizeTween=tween(knob,down and "tap" or "spring",{Size=down and size(23,39) or size(19,34)})
        if bubble then bubble.Visible=down end
    end
    local function show(v)
        local isInf=infSlot and v==SENT
        local a=math.clamp(((isInf and emax or v)-min)/(emax-min),0,1)
        fill.Size=UDim2.new(a,0,1,0); knob.Position=UDim2.new(a,0,.5,0)
        if bubble then
            bubble.Position=UDim2.new(0,x+a*w,0,y+58)
            bubbleLabel.Text=isInf and infText or fmt(v)
        end
    end
    local function change(px)
        local a=math.clamp((px-track.AbsolutePosition.X)/math.max(1,track.AbsoluteSize.X),0,1)
        local raw=math.clamp(min+math.floor((a*(emax-min))/step+.5)*step,min,emax)
        local v=(infSlot and raw>=emax) and SENT or math.min(raw,max)
        show(v)
        local corrected=callback(v)
        if type(corrected)=="number" then show(corrected) end
    end
    touch.InputBegan:Connect(function(i)
        if life.passive or drag then return end
        if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then drag=i; knobPress(true); change(i.Position.X) end
    end)
    local move=UserInputService.InputChanged:Connect(function(i)
        if life.passive and drag then drag=nil; knobPress(false); return end
        if drag and (i==drag or (drag.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)) then change(i.Position.X) end
    end)
    local stop=UserInputService.InputEnded:Connect(function(i) if i==drag or (drag and i.UserInputType==Enum.UserInputType.MouseButton1) then drag=nil; knobPress(false) end end)
    local blur=UserInputService.WindowFocusReleased:Connect(function() if drag then drag=nil; knobPress(false) end end)
    touch.Destroying:Connect(function() drag=nil; if knobSizeTween then knobSizeTween:Cancel() end; move:Disconnect(); stop:Disconnect(); blur:Disconnect() end)
    show(value)
    return show
end
local function switch(p,x,y,value,fn)
    local f=frame(p,x,y,82,47,value and Color3.fromRGB(78,60,250) or Color3.fromRGB(45,40,57),24,3)
    local knob=frame(f,value and 43 or 6,5,37,37,Color3.fromRGB(235,231,255),19,4)
    hit(f,0,0,82,47,8).Activated:Connect(function()
        value=not value
        tween(f,"state",{BackgroundColor3=value and Color3.fromRGB(78,60,250) or Color3.fromRGB(45,40,57)})
        tween(knob,"spring",{Position=pos(value and 43 or 6,5)})
        fn(value)
    end)
end
local settingsScroll
local settingsY=0
local rejoin={active=false,attempt=0}
do
    local function updateLabel()
        local label=rejoin.label
        if label and label.Parent then label.Text=rejoin.active and "Rejoining…" or "Rejoin" end
    end
    function rejoin.stop()
        rejoin.attempt+=1
        if rejoin.connection then rejoin.connection:Disconnect(); rejoin.connection=nil end
        rejoin.active=false
        if not life.closed then updateLabel() end
    end
    local function failed(message)
        if life.closed then return end
        rejoin.stop()
        warn("[KRNL] Rejoin: "..tostring(message))
        toast("Rejoin failed; see the console for details","error")
    end
    local function request(confirmed)
        if rejoin.active or life.closed then return end
        local placeId,jobId=game.PlaceId,game.JobId
        if type(placeId)~="number" or placeId<=0 then
            toast("No available game place in the current environment","error"); return
        end
        local ok,service=pcall(function() return game:GetService("TeleportService") end)
        if not ok or not service then failed("Could not access the teleport service"); return end
        syncEditorSource()
        if not confirmed and ((libraries.saved.memory and #saved>0) or (memoryOnly and (#tabs>1 or (tabs[1] and (tabs[1].source~="" or tabs[1].undo))))) then
            local serial=showModal(540,268)
            text(modal,"Rejoin the game?",30,18,480,53,31,C.text,Enum.Font.GothamBold)
            local note=text(modal,memoryOnly and "The current environment cannot save files. Rejoining will lose this session's tabs and scripts." or "The current environment does not support script folders; script library changes will be lost after rejoining.",30,77,480,75,24,C.muted)
            note.TextWrapped=true
            pill(modal,"Cancel",112,172,170,66,C.input,C.text,hideModal)
            pill(modal,"Rejoin Anyway",300,172,210,66,C.purple2,C.white,function()
                if not modalOpen or serial~=modalSerial then return end
                hideModal(); request(true)
            end)
            return
        end
        rejoin.active=true
        updateLabel()
        local id=rejoin.attempt
        if not memoryOnly then
            local savedOK,complete=pcall(function()
                if selected then selected.scroll=codeScroll.CanvasPosition; libraryFor(selected).mark() end
                if not (libraries.draft.wait() and libraries.saved.wait() and config.wait()) then return false end
                local flushed=flushLibraries()
                config.flush()
                return flushed and not libraries.draft.dirty and not libraries.saved.dirty
            end)
            if life.closed or id~=rejoin.attempt then return end
            if not savedOK or not complete then
                rejoin.stop()
                toast("Script not saved; rejoin cancelled","error")
                return
            end
        end
        local function attempt(sameServer)
            if life.closed or not rejoin.active then return end
            rejoin.attempt+=1
            local token=rejoin.attempt
            local function onFailure(reason)
                if token~=rejoin.attempt or life.closed then return end
                if sameServer then
                    warn("[KRNL] Could not rejoin the original server, trying to match again: "..tostring(reason))
                    attempt(false)
                else failed(reason) end
            end
            if rejoin.connection then rejoin.connection:Disconnect(); rejoin.connection=nil end
            pcall(function()
                rejoin.connection=service.TeleportInitFailed:Connect(function(who,result,message,destination)
                    if who~=player or (destination and destination~=placeId) then return end
                    onFailure(tostring(result).." "..tostring(message))
                end)
            end)
            task.delay(20,function()
                if not life.closed and rejoin.attempt==token then
                    rejoin.stop()
                    toast("No teleport result received; you can try again","info")
                end
            end)
            local sent,err=pcall(function()
                if sameServer then service:TeleportToPlaceInstance(placeId,jobId,player)
                else service:Teleport(placeId,player) end
            end)
            if not sent then onFailure(err) end
        end
        attempt(type(jobId)=="string" and jobId~="")
    end
    function rejoin.click() request(false) end
end
local searchScroll
local HUB_API="https://scriptblox.com"
local HUB_SITE="https://scriptblox.com"
local http
do
    local reqFn=(type(syn)=="table" and type(syn.request)=="function" and syn.request)
        or (type(http_request)=="function" and http_request) or nil
    function http(url)
        local ok,res=pcall(function()
            if type(game.HttpGet)=="function" then return game:HttpGet(url) end
        end)
        if ok and type(res)=="string" and res~="" then return res end
        if reqFn then
            local ok2,r=pcall(function() return reqFn({Url=url,Method="GET"}) end)
            if ok2 and type(r)=="table" and type(r.Body)=="string" and r.Body~="" then return r.Body end
        end
        return nil
    end
end
local hubJson=game:GetService("HttpService")

local hubThumbCache={}
local function hashName(s)
    local h=5381
    for i=1,#s do h=(h*33+s:byte(i))%1000000007 end
    return string.format("hub_%08x.png",h)
end
local function hubThumb(url)
    if type(url)~="string" or url=="" then return nil end
    local hit=hubThumbCache[url]
    if hit then return hit end
    if type(writefile)~="function" or type(getcustomasset)~="function" then return nil end
    local path=storage.cache..hashName(url)
    local ok,asset=pcall(function()
        local data
        if type(readfile)=="function" then
            local r,existing=pcall(readfile,path)
            if r and type(existing)=="string" and #existing>100 then data=existing end
        end
        if not data then
            local raw=http(url)
            if not raw or #raw<100 then return nil end
            writefile(path,raw)
            data=raw
        end
        return getcustomasset(path)
    end)
    if ok and type(asset)=="string" and asset~="" then
        hubThumbCache[url]=asset
        return asset
    end
    return nil
end

local favPath="KRNL/ScriptFavorites.json"
local starred={}
pcall(function()
    if type(isfile)=="function" and type(readfile)=="function" and isfile(favPath) then
        local ok,d=pcall(function() return hubJson:JSONDecode(readfile(favPath)) end)
        if ok and type(d)=="table" then
            for k,v in pairs(d) do if v==true then starred[k]=true end end
        end
    end
end)
local function saveFavorites()
    pcall(function()
        if type(makefolder)=="function" then makefolder("KRNL") end
        if type(writefile)=="function" then writefile(favPath,hubJson:JSONEncode(starred)) end
    end)
end

-- 常驻悬浮搜索栏：在 search 页内部重建内容时保留，避免输入框被销毁导致失焦/动画中断
local searchDock=nil
local searchField=nil
local searchClearBtn=nil
local searchShowExplore=nil
local searchShowDefault=nil
local searchTyping=0
local searchSuppress=false
local function clearExtraContent(keepDock)
    for _,c in ipairs(extraContent:GetChildren()) do
        if not (keepDock and c==searchDock) then c:Destroy() end
    end
    if not keepDock then searchDock=nil; searchField=nil; searchClearBtn=nil; searchShowExplore=nil end
end
local function setSearchText(q)
    if not searchField then return end
    searchSuppress=true
    searchField.Text=q or ""
    searchSuppress=false
    if searchClearBtn then searchClearBtn.Visible=(q~="" and q~=nil) end
end
local function ensureSearchDock(ew,eh,z)
    local dockY=math.floor(36*z)
    if searchDock and searchDock.Parent then
        -- 尺寸变化时（resize）同步悬浮栏，不重建、不打断输入
        local boxW2=math.floor((ew-24)*.46)
        local boxX2=math.clamp(math.floor(((ew-24)-boxW2)/2+80*z),0,ew-boxW2)
        local boxH2=math.floor(64*z)
        searchDock.Size=size(ew,eh)
        local inner2=searchDock:FindFirstChild("DockInner")
        if inner2 then
            inner2.Size=size(ew,dockY+boxH2+30)
            local dg=inner2:FindFirstChild("DockGlow")
            if dg then dg.Position=pos(boxX2-16,dockY-16); dg.Size=size(boxW2+32,boxH2+32) end
            local cp=inner2:FindFirstChild("DockCapsule")
            if cp then
                cp.Position=pos(boxX2,dockY); cp.Size=size(boxW2,boxH2)
                local cl=cp:FindFirstChild("DockClear")
                if cl then cl.Position=pos(boxW2-46,(boxH2-32)/2+4) end
                local ch=cp:FindFirstChild("DockClearHit")
                if ch then ch.Position=pos(boxW2-52,4); ch.Size=size(46,boxH2-8) end
                local fld=cp:FindFirstChild("SearchField")
                if fld then fld.Position=pos(90,4); fld.Size=size(boxW2-90,boxH2-8) end
            end
        end
        return searchDock
    end
    local boxH=math.floor(64*z)
    local boxW=math.floor((ew-24)*.46)
    local boxX=math.clamp(math.floor(((ew-24)-boxW)/2+80*z),0,ew-boxW)
    local dock=frame(extraContent,0,0,ew,eh,Color3.new(1,1,1),nil,900)
    dock.Name="SearchDock"; dock.BackgroundTransparency=1; dock.Active=false
    local inner=frame(dock,0,0,ew,dockY+boxH+30,Color3.new(1,1,1),nil,900)
    inner.Name="DockInner"; inner.BackgroundTransparency=1; inner.Active=false
    -- 搜索框外扩紫色光晕（原右侧栏选中态的特效，按视频移到此处）
    local dockGlow=softHalo(inner,boxX,dockY,boxW,boxH,boxH/2,16,Color3.fromRGB(170,84,236),.5,901)
    dockGlow.Name="DockGlow"
    -- 紫色磨砂胶囊：视频里可透出后面卡片，透明度比之前更高
    local capsule=frame(inner,boxX,dockY,boxW,boxH,Color3.new(1,1,1),boxH/2,903)
    capsule.Name="DockCapsule"
    capsule.BackgroundTransparency=.30
    gradient(capsule,Color3.fromRGB(156,86,212),Color3.fromRGB(124,62,178),90)
    stroke(capsule,Color3.fromRGB(200,142,246),1.4,.30)
    -- 放大镜与 × 视觉中心统一对齐胶囊中线 boxH/2：内部几何中心分别≈13.3 与 16（相对各自 root 顶）
    icon(capsule,"search",37,(boxH-30)/2+2,30,Color3.fromRGB(230,214,248),904)
    local field=make("TextBox",{Name="SearchField",Position=pos(90,4),Size=size(boxW-90,boxH-8),
        BackgroundTransparency=1,BorderSizePixel=0,Text="",
        PlaceholderColor3=Color3.fromRGB(210,198,232),
        PlaceholderText="Search for scripts",TextColor3=C.text,TextSize=math.floor(22*z),
        Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,ClearTextOnFocus=false,ZIndex=904},capsule)
    -- 清除按钮：有输入时显示，点击清空并回到默认页（对齐视频搜索框右侧的 ×）
    local clearBtn=icon(capsule,"close",boxW-46,(boxH-32)/2,32,Color3.fromRGB(220,204,242),905)
    clearBtn.Name="DockClear"; clearBtn.Visible=false
    local clearHit=hit(capsule,boxW-52,4,46,boxH-8,906); clearHit.Name="DockClearHit"; pressMotion(clearHit,clearBtn)
    clearHit.Activated:Connect(function()
        if life.closed then return end
        setSearchText("")
        if searchShowDefault then searchShowDefault() end
    end)
    searchDock=dock; searchField=field; searchClearBtn=clearBtn
    field:GetPropertyChangedSignal("Text"):Connect(function()
        if life.closed or searchSuppress then return end
        local q=field.Text
        if clearBtn.Visible~=(q~="") then clearBtn.Visible=(q~="") end
        if #q>=2 then
            searchTyping=searchTyping+1; local mine=searchTyping
            task.delay(.4,function()
                if life.closed or mine~=searchTyping or not searchShowExplore then return end
                searchShowExplore(q,"Search results")
            end)
        end
    end)
    -- 搜索框随页面整体淡入出现，本身无独立滑入/缩放/呼吸动画（与视频一致）
    return dock
end

local function buildSearch()
    extraTitle.Visible=false
    local ew,eh=extra.Size.X.Offset,extra.Size.Y.Offset
    local z=1
    local generation=0

    local function absoluteUrl(u)
        if type(u)~="string" or u=="" then return "" end
        if u:sub(1,4)=="http" then return u end
        if u:sub(1,1)=="/" then return HUB_SITE..u end
        return HUB_SITE.."/"..u
    end
    local function viewsStr(n)
        n=type(n)=="number" and n or 0
        if n>=1000000 then return string.format("%.1fm",n/1000000) end
        if n>=1000 then return string.format("%.1fk",n/1000) end
        return tostring(n)
    end
    local function firstLine(s)
        s=tostring(s or "")
        local line=s:match("([^\r\n]+)") or ""
        return (line:gsub("^%s+",""):gsub("%s+$",""))
    end
    local function fetchList(query,category)
        local url
        if query and #query>=2 then
            url=HUB_API.."/api/script/search?q="..hubJson:UrlEncode(query).."&max=12"
        elseif category=="verified" then
            -- 已认证创作者：按浏览量取已认证脚本
            url=HUB_API.."/api/script/fetch?verified=1&max=12&sortBy=views&order=desc"
        elseif category=="liked" then
            -- 最多点赞：按 likeCount 降序
            url=HUB_API.."/api/script/fetch?sortBy=likeCount&order=desc&max=12"
        else
            url=HUB_API.."/api/script/trending?max=12"
        end
        local body=http(url)
        if not body then return nil,"Network unavailable" end
        local ok,dec=pcall(function() return hubJson:JSONDecode(body) end)
        if not ok or type(dec)~="table" or type(dec.result)~="table"
            or type(dec.result.scripts)~="table" then return nil,"Invalid response" end
        local out={}
        for _,v in ipairs(dec.result.scripts) do
            local g=type(v.game)=="table" and v.game or {}
            local title=v.title or "Untitled"
            out[#out+1]={
                title=title, slug=v.slug or "", desc=title,
                gameName=g.name or "Universal",
                thumb=absoluteUrl(g.imageUrl or v.image or ""),
                views=v.views or 0, likes=v.likes or v.upvotes or 0,
                executes=v.executes or 0, code=v.script or "", id=v._id or "",
            }
        end
        return out
    end

    local function loadScript(v)
        local label=v.gameName~="" and v.gameName or v.title
        local scriptName=firstLine(v.title)~="" and firstLine(v.title) or label
        askConfirm("Run this script?","Make sure your code is from a trustworthy, reputable source.","Confirm",function()
            task.spawn(function()
                local body=v.code
                if (not body or body=="") and v.id~="" then
                    body=http(HUB_API.."/api/script/raw/"..v.id)
                end
                if not body or body=="" then
                    if not life.closed then toast("Could not load script code","error") end
                    return
                end
                if life.closed then return end
                newTab(label,body); refreshPage("code")
                toast("Successfully executed '"..scriptName.."'")
            end)
        end,nil,true)
    end

    local function attachThumb(img,url)
        if url=="" then return end
        task.spawn(function()
            local asset=hubThumb(url)
            if asset and not life.closed and img.Parent then
                local ok=pcall(function() img.Image=asset end)
                if ok then tween(img,"state",{ImageTransparency=0}) end
            end
        end)
    end

    -- 星标：真实 PNG 图片（实心/空心两态）。主通道 getcustomasset 加载抗锯齿 PNG，
    -- 回退通道 EditableImage 用 RLE 像素数据内存绘制，两者都不可用才用几何兜底。
    local STAR_COLOR=Color3.fromRGB(255,170,40)
    local STAR_PNG_SOLID=table.concat({
        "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",
        "YII="
    })
    local STAR_PNG_HOLLOW=table.concat({
        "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"
    })
    local STAR_RLE_SOLID=table.concat({
        "XwABBAEIPAABAwEAAUkBeQEAAQQ6AAEEAQABlwHcAQABAjoAAQEBBQHZAf8BJAEAAQI4AAEDAQABNwH9Af4BdAEAAQQ4AAEEAQAB",
        "iwL/AcgBAwECOAABAQEGAdkB/wH+AfUBGgEAAQE2AAEDAQABOAL9AfsB/wFfAQABBDYAAQQBAAGLAf8B+wH8Af8BtQEAAQI2AAEB",
        "AQYB2QH/Af0B/gH/AfEBGAEAAQE0AAEDAQABNgL9Av8B/AH/AWABAAEENAABAwEAAZsB/wH7Av8B/AH/AbUBAAECMwABAQEAAQ0B",
        "6AH/Af4C/wH+Af8B8QEYAQABATIAAQMBAAFLAf8B/QT/AfwB/wFgAQABBDIAAQMBAAGgAf8B+wT/AfwB/wG1AQABAjEAAQEBAAEN",
        "AecB/wH+BP8B/gH/AfEBGgEAAQEwAAEDAQABSwH/Af0G/wH8Af8BTwEAAQMwAAEDAQABoAH/AfsG/wH7Af8BnwEAAQMvAAEBAQAB",
        "DQHnAf8B/gb/Af4B/wHnAQ0BAAEBGgABAhMEAQgBBAFLAf8B/Qj/Af0B/wFLAQQBCBMEAQIcAAGfAf8B+wj/AfsB/wGfGgABAQEA",
        "AUkBjAJ+AYACfw6AAYQB7gH/Af4I/wH+Af8B7gGEDoACfwGAAn4BjAFJAQABAQIAAQEBAgEXAaI2/wGiARcBAgEBBgABQwHhAf8B",
        "9wH6D/sB/gz/Af4P+wH6AfcB/wHhAUMIAAEBAQQBAAEZAbgC/wH9Kv8B/QL/AbgBGQEAAQQBAQgAAQMCAAF/AfsB/wH7KP8B+wH/",
        "AfsBfwIAAQMLAAICAQABOwHaAf8B/AH+JP8B/gH8Af8B2gE7AQACAg4AAQQBAAETAacC/wH8Iv8B/AL/AacBEwEAAQQRAAEDAgAB",
        "ZAHyAf8B+yD/AfsB/wHyAWQCAAEDEwABAQEDAQABMgHOAf8B/AH+HP8B/gH8Af8BzgEyAQABAwEBFgABBAEAAQ0BkgL/Afwa/wH8",
        "Av8BkgENAQABBBkAAQICAAFWAewB/wH7GP8B+wH/AewBVgIAAQIbAAEBAQQBAAEmAcQB/wH9Fv8B/QH/AcQBJgEAAQQBAR4AAQQB",
        "AAEEAYAC/wH+Ev8B/gL/AYABBAEAAQQhAAECAgABTAH4Af4S/wH+AfgBTAIAAQIjAAEEAQMBPwL9Ev8C/QE/AQMBBCQAAQMBAAGj",
        "Af8B+xL/AfsB/wGjAQABAyMAAQEBAAENAecB/wH+Ev8B/gH/AecBDQEAAQEiAAEDAQABSwH/Af0U/wH9Af8BSwEAAQMiAAEDAQAB",
        "nwH/AfsU/wH7Af8BnwEAAQMiAAEBAQYB2QH/Af0J/wH9AfwJ/wH9Af8B2QEGAQEhAAEDAQABOAL9Cf8B/AL/AfwJ/wL9ATgBAAED",
        "IAABBAEAAYsB/wH7B/8B/gH8Af8B1AG7Af8B/gH9B/8B+wH/AYsBAAEEIAABAQEGAdkB/wH9Bv8B/AL/AacBEQEAAYAC/wH7Bv8B",
        "/QH/AdkBBgEBHwABAwEAATgC/Qb/AfsB/wHyAWQCAAEDAQABRwHmAf8B+wH+Bf8C/QE4AQABAx4AAQQBAAGLAf8B+wT/Af4B/AH/",
        "Ac4BMgEAAQMBAQEAAQQBAAEZAakC/wH9BP8B+wH/AYsBAAEEHgABAQEGAdkB/wH9A/8B/AL/AZIBDQEAAQQEAAEDAgABcAH7Af8B",
        "+wP/Af0B/wHZAQYBAR0AAQMBAAE4Av0D/wH7Af8B7AFWAgABAgYAAQIBAwEAATsB2gH/AfsB/gL/Av0BOAEAAQMcAAEEAQABiwH/",
        "AfsB/wL9Af8BuAEmAQABBAEBCQABBAEAARMBqQL/Af0B/wH7Af8BiwEAAQQcAAEBAQYB2AH/Af0B+wL/AYACAAEEDAABAwIAAXAB",
        "+wH/AfsB/QH/AdgBBgEBGwABAgEAAScB+QH9AfsB/wHmAUcBAAICDgABAQEDAQABOwHaAf8B/AH9AfkBJwEAAQIaAAEEAQABdQH9",
        "AfsB/wGpARkBAAEEEgABBAEAARMBpwH/AfwB/QF1AQABBBoAAgIBxAH/AfoBcAIAAQMUAAEDAgABZAHxAf8BxAICGQABAgEAASMB",
        "/wHYAToBAAEDAQIWAAEBAQMBAAExAcwB/wEjAQABAhgAAQQBAAGEAakBDgEAAQQaAAEEAQABDAGpAYQBAAEEGQABAgEzAgABAxwA",
        "AQMCAAEzAQIcAAIBHgACAR0AAQIiAAEC/wBPAA=="
    })
    local STAR_RLE_HOLLOW=table.concat({
        "HAACAQEWAqsBFQIBOAABAwEAAZgC/wG1AgI4AAEBAQYB2wH9AfsB/QEnAQABAjYAAQMBAAE4Av0B+wH/AXUBAAEENgABBAEAAYsB",
        "/wH7AfwB/wHIAQEBAjYAAQEBBgHZAf8B/gH/Af4B+QEoAQABAjQAAQMBAAE4Af0B/wH0AeoB/QH/AXABAAEENAABBAEAAYsC/wG1",
        "AYoC/wGzAQABAjQAAQEBBgHZAv8BZgE5Af8B/gHyARgBAAEBMgABAwEAATgB/QH+AfkBJAEFAekB/gH/AWABAAEEMgABBAEAAYoC",
        "/wHIAQIBAAGgAv8BtQEAAQIxAAIBAQkB2gH+Af8BdQIAAUsB/wH+AfEBGAEAAQEwAAEDAQABSwH/Af0B9gElAQABAQENAecB/gH/",
        "AWABAAEEMAABAwEAAaAC/wG0AQABAwEEAQABoAL/AbUBAAECLwABAQEAAQ0B5wH+Af8BYAEBAQQBAwEAAUsB/wH+AfEBGAEAAQEu",
        "AAEDAQABSwH/Af4B8QEYAQACAQEAAQ0B5wH+Af8BYQEAAQQuAAEDAQABoAL/AbUBAAECAgABAwEAAZ8C/wGwAQABAy0AAQEBAAEN",
        "AecB/gH/AWABAAEEAgABAwEAAU8B/wH+AeUBDQEAAQEZAAEBEgABAwEAAUsB/wH+AfEBGAEAAQECAAEBAQABGgHxAf4B/wFLAQAB",
        "AxIAAQEFAAECAQASAgEGAQABoAL/AbUBAAECBAABAgEAAbUC/wGgAQABBhICAQABAgUAAQ0TAAEHAecB/gH/AWABAAEEBAABBAEA",
        "AWAB/wH+AecBBxMAAQ0DAAECAQEBjQHoAcARvgG9AcwC/gHsARcBAAEBBAABAQEAARcB7AL+AcwBvRG+AcAB6AGNAQEBAgEAATcW",
        "/wH6AfsB6gENAQABAQQAAQEBAAENAeoB+wH6Fv8BNwEAAQEBGwHnAf8B+gH7AvwB+BH/AbsBBgECBgABAgEGAbsR/wH4AvwB+wH6",
        "Af8B5wEbAQEBAgEAASYBngL/AfoB/wG+AT8BOwFFCkEBQgFBAVQBcgEPAQABAQYAAQEBAAEPAXIBVAFBAUIKQQFFATsBPwG+Af8B",
        "+gL/AZ4BJgEAAQIBAAEBAgABRwHlAf8B+gH9AaoBGCoAARgBqgH9AfoB/wHlAUcCAAEBAwABAgEEAQABGQG4Af8B/gH/AfABWQEA",
        "AQQBBQoDAQQBAQoAAQEBBAoDAQUBBAEAAVkB8AH/Af4B/wG4ARkBAAEEAQIGAAEDAgABfwH7Af8B/QH/AY8BBAEAAQMgAAEDAQAB",
        "BAGPAf8B/QH/AfsBfwIAAQMJAAICAQABOwHaAf8B+gH/AcgBMgEAAQMBARwAAQEBAwEAATIByAH/AfoB/wHaATsBAAICDAABBAEA",
        "ARMBpwH/Af0B/wHyAWQCAAEDGgABAwIAAWQB8gH/Af0B/wGnARMBAAEEDwABAwIAAWQB8gH/AfwB/wGnARMBAAEEGAABBAEAARMB",
        "pwH/AfwB/wHyAWQCAAEDEQABAQEDAQABMgHOAf8B+gH/AdoBOwEAAgIUAAICAQABOwHaAf8B+gH/Ac4BMgEAAQMBARQAAQQBAAEN",
        "AZIB/wH9Af8B+wFwAgABAhIAAQICAAFwAfsB/wH9Af8BkgENAQABBBcAAQICAAFWAe0B/wH7Af8BuAErAQABARAAAQEBAAErAbgB",
        "/wH7Af8B7QFWAgABAhkAAQEBBAEAASUBxAH/AfwB/wH6AVcBAAEDDgABAwEAAVcB+gH/AfwB/wHEASUBAAEEAQEcAAEEAQABBAF/",
        "AfUB+AH/AcIBAAEDDgABAwEAAcIB/wH4AfUBfwEEAQABBB8AAQMCAAHlAv8BZgEAAQMOAAEDAQABZgL/AeUCAAEDIAABAwEBAU4B",
        "/wH+AfEBFgEAAQEOAAEBAQABFgHxAf4B/wFOAQEBAyAAAQMBAAGgAv8BtQEAAQIQAAECAQABtQL/AaABAAEDHwABAQEAAQ8B5wH+",
        "Af8BYAEAAQQHAAICBwABBAEAAWAB/wH+AecBDwEAAQEeAAEDAQABQAH/Af4B8AEYAQABAQYAAQICAAEDBgABAQEAARgB8AH+Af8B",
        "QAEAAQMeAAEEAQABiQL/Ab8BAAECBQABAQEDAQACKwEAAQEBAgUAAQIBAAG/Av8BiQEAAQQeAAEBAQYB2QL/AXcBAAEEBAABAgIA",
        "AWUC/AF/AgABAwQAAQQBAAF3Av8B2QEGAQEdAAEDAQABOAH9Af4B+QEmAQABAgMAAQQBAAENAZIB/wH7AfoB/wG4ARkBAAEEAQEC",
        "AAECAQABJgH5Af4B/QE4AQABAxwAAQQBAAGLAv8ByAICAgABAQEDAQABMgHOAf8B+wL/AfoB/wHmAUcCAAECAgACAgHIAv8BiwEA",
        "AQQcAAEBAQYB2QL/AXUBAAEEAQABAwIAAWQB8gH/AfwB/wGgAX8E/wGAAQQBAAEEAQABBAEAAXUC/wHZAQYBARsAAQMBAAE4Af0B",
        "/gH5ASYBAAECAQQBAAETAacB/wH8Af8B8gFkAgABRwHmAf8B+QH/AcQBJQEAAQQBAwEAASYB+QH+Af0BOAEAAQMaAAEEAQABiwL/",
        "AcgBAgEDAQIBAAE7AdoB/wH6Af8BzgEyAQABBAEFAQABGQGpAf8B+gH/Ae0BVgEAAQEBBAECAcgC/wGLAQABBBoAAQEBBgHZAv8B",
        "dQEDAgABcAH7Af8B/QH/AZIBDQEAAQQCAAEDAgABcAH7Af8B/QH/AY8BBQEAAQMBdQL/AdkBBgEBGQABAwEAAToB/QH+AfoBKgEA",
        "ARoBuAH/AfsB/wHtAVYCAAECBAABAgEDAQABOwHaAf8B+QH/AcQBJgEAASsB+gH+Af0BOgEAAQMYAAEEAQABgAL/AcUBAAFJAeYB",
        "/wH6Af8BuAElAQABBAEBBwABBAEAARMBqQH/AfsB/wHtAVgBAAHFAv8BgAEAAQQYAAICAcYB/wH+An4E/wGAAgABBAoAAQMCAAFw",
        "AfsB/wH9Af8CfgH+Af8BxgICFwABAgEAASYB+QH+Af0B7AH/AfsB/wHmAUcBAAICDAABAQEDAQABOwHaAf8B+wH/AewB/QH+AfkB",
        "JgEAAQIWAAEEAQABdQH/AfsC/wH8Af8BqQEZAQABBBAAAQQBAAETAacB/wH+Av8B+wH/AXUBAAEEFgABAgEAAcgB/wL8Af8B+gFw",
        "AgABAxIAAQMCAAFkAfIB/wH7AfwB/wHIAQABAhUAAQMBAAFIAfoB+wH8Af8B2QE7AQABAwECFAABAQEDAQABMgHOAf8B/AH7AfoB",
        "SAEAAQMUAAEEAQABeQP/AZsBDwEAAQQYAAEEAQABDQGcA/8BeQEAAQQUAAIBAREBtwHkAWMCAAEDGgABAwIAAWMB5AG3ARECARgA",
        "AQsBAAECAQEcAAEBAQIBAAELGgACAQEAAQMgAAEDAQACARoAAQEiAAEBzgA="
    })
    local starTex={solid=false,hollow=false}
    local starTexState="idle"
    local starPending={}

    local STAR_FALLBACK={{18,4},{22,14},{33,14},{24,21},{28,32},{18,25},{8,32},{12,21},{3,14},{14,14},{18,4}}
    local function fallbackStar(host,filled)
        for _,ch in ipairs(host:GetChildren()) do ch:Destroy() end
        if filled then fillPoly(host,STAR_FALLBACK,STAR_COLOR,1.2)
        else path(host,STAR_FALLBACK,STAR_COLOR,1.8) end
    end

    local function starEditable(rle)
        local n=64
        local candidate
        local ok=pcall(function()
            candidate=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(n,n)})
            assert(candidate,"EditableImage alloc failed")
            local packed=decodeImage(rle)
            local pixels=buffer.create(n*n*4); local p=0
            for i=1,#packed,2 do
                local count,alpha=packed:byte(i,i+1)
                local value=2665215+alpha*16777216  -- 金色 RGB + alpha
                for j=1,count do buffer.writeu32(pixels,p,value); p=p+4 end
            end
            assert(p==n*n*4,"Invalid star pixels")
            candidate:WritePixelsBuffer(Vector2.zero,Vector2.new(n,n),pixels)
        end)
        if not ok and candidate then pcall(function() candidate:Destroy() end); candidate=nil end
        return ok and candidate or false
    end

    local function starAsset(png,name)
        if type(getcustomasset)~="function" or type(writefile)~="function" then return false end
        local ok,value=pcall(function()
            local data=decodeImage(png)
            local filename=storage.cache..name
            local valid=false
            if type(readfile)=="function" then
                local rok,old=pcall(readfile,filename); valid=rok and old==data
            end
            if not valid then assert(writefile(filename,data)~=false,"Star write failed") end
            storage.cleanCache(name,data)
            return getcustomasset(filename)
        end)
        if ok and type(value)=="string" and value~="" then return value end
        return false
    end

    local function applyStarTex(img,key)
        if not img or not img.Parent then return end
        local tex=starTex[key]
        if not tex then return end
        local ok=pcall(function()
            if type(tex)=="string" then img.Image=tex else img.ImageContent=Content.fromObject(tex) end
        end)
        if ok then img.Visible=true end
    end

    local function ensureStarTex()
        if starTexState~="idle" then return end
        starTexState="loading"
        task.spawn(function()
            if life.closed then return end
            local s=starAsset(STAR_PNG_SOLID,"KRNL_Star_Solid.png")
            local h=starAsset(STAR_PNG_HOLLOW,"KRNL_Star_Hollow.png")
            if s and h then
                starTex.solid=s; starTex.hollow=h
            else
                starTex.solid=starEditable(STAR_RLE_SOLID)
                starTex.hollow=starEditable(STAR_RLE_HOLLOW)
            end
            if life.closed then return end
            starTexState="ready"
            for _,e in ipairs(starPending) do
                if starTex[e.key] then applyStarTex(e.img,e.key)
                elseif e.host.Parent then fallbackStar(e.host,e.filled) end
            end
            table.clear(starPending)
        end)
    end

    local starHosts={}
    local function drawStar(host,slug)
        if not host or not host.Parent then return end
        for _,ch in ipairs(host:GetChildren()) do ch:Destroy() end
        local filled=starred[slug] and true or false
        local key=filled and "solid" or "hollow"
        local tex=starTex[key]
        if starTexState=="ready" and not tex then fallbackStar(host,filled); return end
        local img=make("ImageLabel",{Name="StarIcon",Size=UDim2.fromScale(1,1),BackgroundTransparency=1,
            ImageColor3=Color3.new(1,1,1),ScaleType=Enum.ScaleType.Fit,ZIndex=4,Visible=false},host)
        if tex then applyStarTex(img,key)
        else
            starPending[#starPending+1]={img=img,key=key,host=host,filled=filled}
            ensureStarTex()
        end
    end
    local function redrawStars()
        for host,slug in pairs(starHosts) do
            if host.Parent then drawStar(host,slug) else starHosts[host]=nil end
        end
    end
    local function paintStar(host,slug)
        if not host or not host.Parent then return end
        starHosts[host]=slug
        drawStar(host,slug)
        host.AncestryChanged:Connect(function()
            if not host.Parent then starHosts[host]=nil end
        end)
    end
    local function hubStarFile(v)
        local base=(v.slug~="" and v.slug or v.title)
        base=base:gsub("[^%w%-%_]","")
        if base=="" then base="HubScript" end
        return "KRNL Hub - "..base..".lua"
    end
    local function toggleStar(v,label)
        if life.closed then return end
        local on=not starred[v.slug]
        starred[v.slug]=on
        saveFavorites()
        redrawStars()
        local file=hubStarFile(v)
        if on then
            local body=v.code
            if (not body or body=="") and v.id~="" then
                local raw=http(HUB_API.."/api/script/raw/"..v.id)
                if raw and raw~="" then body=raw end
            end
            if not body or body=="" then body="-- "..label.."\n-- Loaded from ScriptBlox\n" end
            local item={name=scriptFiles.stem(file),file=file,source=body,isSaved=true}
            local ok=libraries.saved.commit(function() table.insert(saved,1,item) end,
                function() removeItem(saved,item) end)
            if ok and not life.closed then refreshList() end
            toast(label.." saved to Saved scripts","info")
        else
            for i=#saved,1,-1 do
                if saved[i].file==file then
                    local item=saved[i]
                    libraries.saved.commit(function() table.remove(saved,i) end,
                        function() table.insert(saved,i,item) end)
                    break
                end
            end
            if not life.closed then refreshList() end
            toast(label.." removed from Saved scripts","info")
        end
    end

    -- 卡片按视频静态显示：直接定位，无逐个浮现/错峰动画
    local revealSeq=0
    local function revealCard(o,px,py)
        o.Position=pos(px,py)
        return o
    end
    -- 透明点击热区的滚动穿透：手指/滚轮落在整卡或星标热区上垂直拖动时，
    -- 手动滚动 searchScroll，避免大面积 Active 按钮吞掉手势（表现为"被空气挡住"）；
    -- 拖动过后抑制本次 Activated，避免滑动误触发运行脚本或误收藏。
    local function allowScrollDrag(btn,onClick)
        if not btn then return end
        local dragging=false
        local startY=0; local startCanvas=0; local moved=false
        local moveConn,endConn
        btn.InputBegan:Connect(function(i)
            if life.closed or life.passive then return end
            local ut=i.UserInputType
            if ut~=Enum.UserInputType.Touch and ut~=Enum.UserInputType.MouseButton1 then return end
            local sc=searchScroll
            if not sc or not sc.Parent then return end
            dragging=true; moved=false
            startY=i.Position.Y; startCanvas=sc.CanvasPosition.Y
            if moveConn then moveConn:Disconnect() end
            if endConn then endConn:Disconnect() end
            moveConn=i.Changed:Connect(function(prop)
                if not dragging or prop~="Position" then return end
                local dy=i.Position.Y-startY
                -- 点击抑制阈值与滚动分离：轻微移动不误判为点击，但滚动从第一像素就跟手
                if math.abs(dy)>8 then moved=true end
                if sc and sc.Parent then
                    local max=math.max(0,sc.AbsoluteCanvasSize.Y-sc.AbsoluteWindowSize.Y)
                    -- 输入位移是屏幕像素，CanvasPosition 是画布像素，必须按 UI 缩放换算，
                    -- 否则小屏缩放后滚动速度失真（动画手感不对的根因）
                    local unit=math.max(.01,scale.Scale)
                    sc.CanvasPosition=Vector2.new(sc.CanvasPosition.X,math.clamp(startCanvas-dy/unit,0,max))
                end
            end)
            endConn=i.Ended:Connect(function()
                dragging=false
                if moveConn then moveConn:Disconnect() end
                if endConn then endConn:Disconnect() end
            end)
        end)
        btn.Activated:Connect(function()
            if life.closed or moved then return end
            if onClick then onClick() end
        end)
    end

    local function bigCard(parent,px,py,pw,ph,v)
        local card=frame(parent,px,py,pw,ph,Color3.new(1,1,1),16,3)
        card.BackgroundTransparency=.08
        gradient(card,Color3.fromRGB(44,30,72),Color3.fromRGB(26,18,46),90)
        stroke(card,Color3.fromRGB(108,78,160),1.2,.35)
        card.ClipsDescendants=true
        local thumbH=math.floor(ph*.72)
        local thumb=frame(card,0,0,pw,thumbH,Color3.fromRGB(44,30,72),16,3)
        thumb.ClipsDescendants=true
        icon(thumb,"code",(pw-44)/2,(thumbH-44)/2,44,Color3.fromRGB(180,168,215),3)
        attachThumb(make("ImageLabel",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,
            ImageTransparency=1,ScaleType=Enum.ScaleType.Crop,ZIndex=3},thumb),v.thumb)
        local star=frame(thumb,pw-46,thumbH-46,36,36,C.panel,8,4); star.BackgroundTransparency=1
        paintStar(star,v.slug)
        local ty=thumbH+8
        local ttl=text(card,firstLine(v.title),10,ty,pw-20,30,math.floor(19*z),C.text,Enum.Font.GothamBold)
        ttl.TextTruncate=Enum.TextTruncate.AtEnd
        local sub=text(card,v.gameName,10,ty+28,pw-110,26,math.floor(15*z),C.muted,Enum.Font.Gotham)
        sub.TextTruncate=Enum.TextTruncate.AtEnd
        local statC=Color3.fromRGB(150,140,180)
        local eye=frame(card,pw-92,ty+32,16,16,C.panel,3,4); eye.BackgroundTransparency=1
        outline(eye,1,5,14,7,statC,4,1.5); frame(eye,6,6,4,4,statC,2,4)
        text(card,viewsStr(v.views),pw-70,ty+30,60,20,math.floor(13*z),statC,Enum.Font.Gotham,Enum.TextXAlignment.Right)
        local oHit=hit(card,0,0,pw,thumbH,6)
        allowScrollDrag(oHit,function() loadScript(v) end)
        -- 星标点击区独立放在 card 层并抬高 ZIndex，避免被整卡点击区吞掉；同时放大热区
        local sHit=hit(card,pw-64,thumbH-64,70,70,12)
        allowScrollDrag(sHit,function()
            toggleStar(v,(v.gameName~="" and v.gameName or v.title))
        end)
        revealCard(card,px,py)
    end

    local function listRow(parent,px,py,pw,ph,v)
        local row=frame(parent,px,py,pw,ph,Color3.new(1,1,1),14,3)
        row.BackgroundTransparency=.10
        gradient(row,Color3.fromRGB(44,30,72),Color3.fromRGB(26,18,46),90)
        stroke(row,Color3.fromRGB(108,78,160),1.2,.35)
        local thumbW=math.floor(ph*.92)
        local thumb=frame(row,4,4,thumbW-8,ph-8,Color3.fromRGB(44,30,72),12,3)
        thumb.ClipsDescendants=true
        icon(thumb,"code",(thumbW-8-36)/2,(ph-8-36)/2,36,Color3.fromRGB(180,168,215),3)
        attachThumb(make("ImageLabel",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,
            ImageTransparency=1,ScaleType=Enum.ScaleType.Crop,ZIndex=3},thumb),v.thumb)
        -- 对齐视频：点赞/浏览量位于标题区右侧、与星标播放键同一水平带（非第三行）
        local tx=thumbW+12; local sy=40
        local likeX=math.floor(pw*.56); local eyeX=math.floor(pw*.68)
        local maxEye=math.floor(pw*.828)-18-70
        if eyeX>maxEye then eyeX=maxEye; likeX=eyeX-60 end
        local tw=math.max(60,likeX-tx-8)
        local label=firstLine(v.title)
        local ttl=text(row,label,tx,12,tw,32,math.floor(20*z),C.text,Enum.Font.GothamBold)
        ttl.TextTruncate=Enum.TextTruncate.AtEnd
        local sub=text(row,v.gameName~="" and v.gameName or "Universal",tx,42,tw,24,math.floor(15*z),C.muted,Enum.Font.Gotham)
        sub.TextTruncate=Enum.TextTruncate.AtEnd
        local statC=Color3.fromRGB(150,140,180)
        local function glyph(gx,kind)
            local g=frame(row,gx,sy,16,16,C.panel,3,4); g.BackgroundTransparency=1
            if kind=="like" then
                path(g,{{3,8},{6,8},{7,4},{10,4},{9,8},{13,8},{13,13},{6,13},{3,8}},statC,1.6)
            else
                outline(g,1,5,14,7,statC,4,1.5); frame(g,6,6,4,4,statC,2,4)
            end
        end
        glyph(likeX,"like")
        text(row,tostring(v.likes or 0),likeX+19,sy-2,30,18,math.floor(13*z),statC,Enum.Font.Gotham)
        glyph(eyeX,"eye")
        text(row,viewsStr(v.views),eyeX+19,sy-2,48,18,math.floor(13*z),statC,Enum.Font.Gotham)
        -- 对齐视频：星标在半透明深灰紫方块内；播放键为深蓝灰方块+亮绿三角（方块比星标略宽）
        -- 两帧交叉验证：视频星标中心在行宽约82.8%、播放中心约93.2%，据此定位（不是贴最右）
        local starX=math.floor(pw*.828)-18
        local playX=math.floor(pw*.932)-24
        local star=frame(row,starX,ph/2-18,36,36,Color3.fromRGB(48,40,47),8,4); star.BackgroundTransparency=.35
        paintStar(star,v.slug)
        local play=frame(row,playX,ph/2-18,48,36,Color3.fromRGB(30,44,58),9,4)
        path(play,{{18,9},{18,27},{33,18},{18,9}},C.green,2.2)
        local oHit=hit(row,0,0,pw,ph,6)
        allowScrollDrag(oHit,function() loadScript(v) end)
        -- 星标热区独立于整行点击区并抬高 ZIndex，避免上滑/点击时被整行吞掉
        local sHit=hit(row,starX-10,ph/2-35,56,56,12)
        allowScrollDrag(sHit,function() toggleStar(v,label) end)
        revealCard(row,px,py)
    end

    local showDefault, showExplore
    showDefault=function()
        generation=generation+1
        revealSeq=0
        searchShowDefault=showDefault
        -- 进入脚本库时提示收藏方式（对齐视频：每次进入都显示 info 通知）
        task.delay(.35,function()
            if not life.closed and currentPage=="search" then
                toast("Save scripts by tapping the <font color=\"rgb(255,170,40)\">\u{2605}</font> star icon.","info")
            end
        end)
        clearExtraContent(true)
        extraContent.Position=pos(0,0); extraContent.Size=size(ew,eh)
        ensureSearchDock(ew,eh,z); setSearchText("")
        searchShowExplore=showExplore
        -- 滚动视口从顶部开始，内容内部留出搜索框高度；这样上滑时卡片能滑到搜索框下面，而不是被视口边缘的空气挡住
        local contentTop=4*z
        local scroll=make("ScrollingFrame",{Position=pos(13,contentTop),Size=size(ew-24,eh-contentTop-6),
            BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=9,
            ScrollBarImageColor3=Color3.fromRGB(75,70,91),ScrollBarImageTransparency=.42,
            CanvasSize=size(0,0),ScrollingDirection=Enum.ScrollingDirection.Y,
            ElasticBehavior=Enum.ElasticBehavior.Never},extraContent)
        searchScroll=scroll
        local bw=ew-56; local lx=12; local y=170*z
        local gen=generation

        local function section(title,subtitle,exploreLabel,category,onExplore)
            text(scroll,title,lx,y,bw-30,44*z,math.floor(30*z),C.text,Enum.Font.GothamBold)
            text(scroll,subtitle,lx,y+42*z,bw-30,34*z,math.floor(19*z),C.muted)
            local link=text(scroll,exploreLabel.." >",lx,y+42*z,bw-30,34*z,math.floor(19*z),C.purple,
                Enum.Font.GothamMedium,Enum.TextXAlignment.Right)
            local lhit=hit(scroll,lx,y+42*z,bw-30,34*z); pressMotion(lhit,link)
            lhit.Activated:Connect(function() if not life.closed then onExplore() end end)
            y=y+90*z
            local holder=frame(scroll,lx,y,bw-10,1,C.panel); holder.BackgroundTransparency=1
            task.spawn(function()
                local list=fetchList("",category)
                if life.closed or gen~=generation or not holder.Parent then return end
                if not list then
                    text(holder,"Could not load scripts",10,12,bw-40,40,math.floor(19*z),C.red)
                    return
                end
                -- 视频里每个分区固定两行、每行两张卡片，共四张
                local show=list; if #show>4 then show={table.unpack(list,1,4)} end
                local cardW=math.floor((bw-10-14)/2); local cardH=math.floor(cardW*.82)
                for i,v in ipairs(show) do
                    bigCard(holder,((i-1)%2)*(cardW+14),math.floor((i-1)/2)*(cardH+14),cardW,cardH,v)
                end
                holder.Size=size(bw-10,#show>0 and (math.ceil(#show/2)*(cardH+14)) or 0)
            end)
            y=y+2*(math.floor((bw-10-14)/2)*.82+14)+26*z
        end
        section("Trending scripts","The top scripts featured for today.","Explore all trending scripts","trending",
            function() showExplore("","Trending scripts","trending") end)
        section("Verified creators","Scripts published by reputable authors.","Explore all verified creators","verified",
            function() showExplore("","Verified creators","verified") end)
        section("Most liked","Scripts with the most likes of all time.","Explore all most liked","liked",
            function() showExplore("","Most liked","liked") end)
        scroll.CanvasSize=size(0,y+20)
    end

    showExplore=function(query,heading,category)
        generation=generation+1
        revealSeq=0
        local gen=generation
        clearExtraContent(true)
        extraContent.Position=pos(0,0); extraContent.Size=size(ew,eh)
        ensureSearchDock(ew,eh,z); setSearchText(query)
        searchShowExplore=showExplore
        -- 滚动视口从顶部开始，标题/列表都放进滚动内容；上滑时卡片能自然滑到搜索框下面
        local contentTop=4*z
        local scroll=make("ScrollingFrame",{Position=pos(13,contentTop),Size=size(ew-24,eh-contentTop-6),
            BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=9,
            ScrollBarImageColor3=Color3.fromRGB(75,70,91),ScrollBarImageTransparency=.42,
            CanvasSize=size(0,eh),ScrollingDirection=Enum.ScrollingDirection.Y,
            ElasticBehavior=Enum.ElasticBehavior.Never},extraContent)
        searchScroll=scroll
        local bw=ew-56; local lx=12
        local holder=frame(scroll,lx,170*z,bw-10,1,C.panel); holder.BackgroundTransparency=1
        text(holder,heading,0,0,bw-60,44,math.floor(28*z),C.text,Enum.Font.GothamBold,nil,61)
        local rf=text(holder,"Remove filter >",0,0,bw-30,44,math.floor(19*z),C.purple,
            Enum.Font.GothamMedium,Enum.TextXAlignment.Right,61)
        local rhit=hit(holder,0,0,bw-30,44,62); pressMotion(rhit,rf)
        rhit.Activated:Connect(function() if not life.closed then showDefault() end end)

        local listHolder=frame(holder,0,72*z,bw-10,1,C.panel); listHolder.BackgroundTransparency=1
        text(listHolder,"Loading scripts...",10,12,bw-40,40,math.floor(20*z),C.muted)
        task.spawn(function()
            local list=fetchList(query,category)
            if life.closed or gen~=generation or not holder.Parent then return end
            for _,ch in ipairs(listHolder:GetChildren()) do if ch:IsA("GuiObject") then ch:Destroy() end end
            if not list then
                text(listHolder,"Network unavailable - tap Remove filter to retry",10,12,bw-40,40,math.floor(20*z),C.red)
                return
            end
            if #list==0 then
                text(listHolder,"No scripts found",10,12,bw-40,40,math.floor(20*z),C.muted)
                return
            end
            -- 对齐视频：搜索结果/Explore 均为单列横向列表（左缩略图 + 标题 + 数据 + 星标 + 绿播放键）
            local rowH=math.floor(96*z); local gap=10*z
            for i,v in ipairs(list) do
                listRow(listHolder,0,(i-1)*(rowH+gap),bw-10,rowH,v)
            end
            listHolder.Size=size(bw-10,#list*(rowH+gap))
            holder.Size=size(bw-10,72*z+listHolder.Size.Y.Offset)
            scroll.CanvasSize=size(0,holder.Position.Y.Offset+holder.Size.Y.Offset+30)
        end)
    end

    showDefault()
end
local function buildSettings()
    extraTitle.Visible=false
    local ew,eh=extra.Size.X.Offset,extra.Size.Y.Offset
    extraContent.Position=pos(0,0); extraContent.Size=size(ew,eh)
    local scroll=make("ScrollingFrame",{Position=pos(13,12),Size=size(ew-24,eh-22),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=9,ScrollBarImageColor3=Color3.fromRGB(75,70,91),ScrollBarImageTransparency=.42,CanvasSize=size(0,0),ScrollingDirection=Enum.ScrollingDirection.Y,ElasticBehavior=Enum.ElasticBehavior.WhenScrollable},extraContent)
    settingsScroll=scroll
    local bw=ew-82; local lx=20; local rx=math.floor(bw*.49); local rw=bw-rx-10
    local z=1; local titleSize=math.floor(27*z); local descSize=math.floor(21*z)
    local y=5
    text(scroll,"Settings",lx,y,bw-30,55*z,math.floor(34*z),C.text,Enum.Font.GothamBold)
    text(scroll,"Customize how the UI looks and behaves.",lx,y+55*z,bw-30,40*z,descSize,C.muted)
    y=y+112*z
    local function divider() frame(scroll,lx,y,bw-10,2,Color3.fromRGB(31,28,43),1,2) end
    local function row(label,desc,h)
        divider(); local yy=y+19*z
        text(scroll,label,lx,yy,rx-lx-18,39*z,titleSize,C.text)
        local d=text(scroll,desc,lx,yy+39*z,rx-lx-23,h-55*z,descSize,C.muted)
        d.TextWrapped=true; d.TextYAlignment=Enum.TextYAlignment.Top
        y=y+h; return yy
    end
    local yy=row("UI scale","Adjust the visual scale of UI elements.",192*z)
    local gap=13; local cw=math.floor((rw-gap*2)/3); local ch=math.min(103*z,cw*.72)
    for i,v in ipairs({1,1.25,1.5}) do
        local x=rx+(i-1)*(cw+gap)
        local card=make("CanvasGroup",{Position=pos(x,yy+6),Size=size(cw,ch),BackgroundTransparency=1,BorderSizePixel=0,ZIndex=3},scroll)
        round(card,20)   -- CanvasGroup 只负责按 UICorner 圆角裁切子内容（放大溢出时四角贴合圆弧）
        -- 紫色渐变必须挂在独立的普通子 Frame 上：UIGradient 若直接挂在 CanvasGroup 上会作用整组、把图标一起染色
        local cardBg=frame(card,0,0,cw,ch,Color3.new(1,1,1),20,1)
        gradient(cardBg,Color3.fromRGB(191,91,250),Color3.fromRGB(117,54,211),90)
        -- 图标固定成一个形状，整体用 UIScale 以「窗口左上角」为锚点等比放大（零件永不错位）。
        -- 全部坐标统一用卡宽 cw 为单位（参考图实测，勿混用 ch）：窗口左上角(0.14cw,0.22cw)，
        -- 圆点中心相对锚点(0.122+j*0.163, 0.134)cw、直径0.102cw，圆角0.077cw，竖线0.71cw。
        -- 放大时窗口左上角固定 → 紫色顶带变薄、圆点右下移、右侧面板被推出卡片裁掉。
        local ax,ay=cw*.14,cw*.22
        local iw,ih=cw*.86,ch-ay+ch*.05   -- 窗口底边略超过卡片底，放大时被 CanvasGroup 圆角裁掉
        local iconRoot=frame(card,ax,ay,0,0,Color3.new(1,1,1),nil,4)
        iconRoot.AnchorPoint=Vector2.new(0,0)
        iconRoot.BackgroundTransparency=1
        local iconScale=make("UIScale",{Scale=1},iconRoot)
        -- 深色窗口 + 双层同心弧线
        local win=frame(iconRoot,0,0,iw,ih,Color3.new(1,1,1),math.floor(cw*.077),4)
        gradient(win,Color3.fromRGB(46,33,78),Color3.fromRGB(24,18,48),90)
        stroke(win,Color3.fromRGB(150,120,205),2.4,.45)
        local pad=math.floor(cw*.018)
        local inner=frame(win,pad,pad,iw-pad*2,ih-pad*2,Color3.new(1,1,1),math.floor(cw*.06),5)
        inner.BackgroundTransparency=1
        stroke(inner,Color3.fromRGB(110,80,165),2,.45)
        -- 右侧竖线分隔 + 侧边栏下半部横线矩形块
        local sx=math.floor((0.71-0.14)*cw)
        local sepV=line(win,sx,0,sx,ih,Color3.fromRGB(64,50,96),2); sepV.ZIndex=5
        local sepH=line(win,sx,ih*.44,iw,ih*.44,Color3.fromRGB(64,50,96),2); sepH.ZIndex=5
        local pane=frame(win,sx+4,ih*.46,iw-sx-8,ih*.5,Color3.fromRGB(40,30,70),6,5)
        stroke(pane,Color3.fromRGB(64,50,96),1,.5)
        -- 红黄绿圆点（基准尺寸，随整体一起缩放）
        local d=cw*.102
        for j,col in ipairs({Color3.fromRGB(255,99,90),Color3.fromRGB(255,201,66),Color3.fromRGB(68,212,94)}) do
            local dot=frame(win,(0.122+(j-1)*0.163)*cw-d/2,0.134*cw-d/2,d,d,col,d/2,6)
            stroke(dot,Color3.new(1,1,1),1.4,.45)
        end
        iconScale.Scale=v
        if prefs.zoom==v then stroke(cardBg,Color3.fromRGB(83,69,255),5,0) end
        text(scroll,tostring(math.floor(v*100)).."%",x,yy+ch+8,cw,37,math.floor(21*z),prefs.zoom==v and C.text or C.muted,Enum.Font.GothamMedium,Enum.TextXAlignment.Center)
        hit(scroll,x,yy,cw,ch+42,9).Activated:Connect(function()
            if prefs.zoom==v then return end
            prefs.zoom=v; config.changed(false,"zoom"); fit()
        end)
    end
    yy=row("Corner radius","Align the UI with your display's corners.",109*z)
    slider(scroll,rx,yy,rw,prefs.radius,0,90,2,function(v) if prefs.radius~=v then prefs.radius=v; rimDirty=true; config.changed(true,"radius") end end,function(v) return tostring(v).." px" end)
    yy=row("Window borders","Whether UI windows use borders to contrast with the background.",130*z)
    switch(scroll,rx,yy,prefs.borders,function(v) prefs.borders=v; config.changed(false,"borders"); applyAppearance() end)
    yy=row("Animate glows","Animate glow and shine effects.",128*z)
    switch(scroll,rx,yy,prefs.glows,function(v) prefs.glows=v; config.changed(false,"glows"); updateGlows() end)
    yy=row("Syntax highlighting","Whether the editor applies syntax highlighting.",154*z)
    switch(scroll,rx,yy,prefs.syntax,function(v) prefs.syntax=v; config.changed(false,"syntax"); requestEditor() end)
    yy=row("Max framerate","Increase or unlock the maximum framerate.",195*z)
    -- 对齐视频：FPS 数值不在右下角常驻，只在拖动时由滑块气泡显示在拖动条下方（与 Corner radius 一致）
    local function knobCap()
        if fpsSession.value==0 then return 0 end  -- 无限态用 sentinel=0：knob 落到最右端、气泡显示 ∞
        return math.clamp(fpsSession.value or 60,30,240)
    end
    local function setCap(v)
        if type(setfpscap)=="function" then
            if fpsSession.value==v then return knobCap() end
            local ok,result=pcall(setfpscap,v)
            if ok and result~=false then
                fpsSession.value=v
                if type(getfpscap)=="function" then
                    local readOk,actual=pcall(getfpscap)
                    if readOk then fpsSession.value=normFps(actual) end
                end
                fpsSession.warned=false
                return knobCap()
            end
        end
        if not fpsSession.warned then
            fpsSession.warned=true
            toast(type(setfpscap)=="function" and "Could not set the FPS cap" or "The current environment does not support FPS control","error")
        end
        return knobCap()
    end
    -- 滑块最大 240fps，最右再加一档=无限（气泡显示 ∞ fps），没有单独的解锁按钮
    slider(scroll,rx,yy,rw,knobCap(),30,240,5,setCap,
        function(v) return tostring(v).." fps" end,
        {infinite=true,sentinel=0,infText="∞ fps"})
    yy=row("Open console","Toggle the Roblox developer console.",130*z)
    pill(scroll,"Open console",rx,yy,math.min(rw,208*z),78*z,Color3.fromRGB(52,120,246),C.text,function()
        local ok=pcall(function()
            local current=StarterGui:GetCore("DevConsoleVisible")
            StarterGui:SetCore("DevConsoleVisible",not current)
        end)
        if not ok then toast("Could not toggle the console","error") end
    end)
    scroll.CanvasSize=size(0,y+22)
end
local layoutMotion={}
local pageSerial=0
local function cancelLayoutMotion()
    for _,tw in ipairs(layoutMotion) do tw:Cancel() end
    table.clear(layoutMotion)
    if tabMotion then tabMotion:Cancel(); tabMotion=nil end
end
pages.layout=function()
    local show=#pages.starts>1 and codeScroll.Visible
    pages.bar.Visible=show
    local w=codeScroll.Size.X.Offset
    local top=codeScroll.Position.Y.Offset
    local bottom=pages.bottom or (editor.Size.Y.Offset-128)
    local h=math.max(45,bottom-top-(show and 58 or 0))
    codeScroll.Size=size(w,h)
    pages.bar.Position=pos(24,top+h+4)
    pages.bar.Size=size(w,50)
    pages.next.Position=pos(w-64,0)
    pages.caption.Size=size(w-130,50); pages.jump.Size=pages.caption.Size
end
layoutPage=function(animate)
    cancelLayoutMotion(); pageSerial=pageSerial+1; local id=pageSerial
    if pages.compact~=compact then
        if compact then pages.previousCollapse=collapsed; collapsed=true
        else collapsed=pages.previousCollapse or false end
        if compact then console.landscapeClosed=console.collapsed; console.collapsed=true
        else console.collapsed=console.landscapeClosed or false end
        pages.compact=compact
    end
    local logs=false
    local hasDrawer=logs or currentPage=="code"
    local tucked=(logs and console.collapsed) or (currentPage=="code" and collapsed)
    local showSide=hasDrawer and not tucked
    listScroll.Visible=not logs
    life.setControl(side,"Active",compact and showSide)
    side.BackgroundTransparency=(logs and compact) and .12 or .32
    local sideWidth=math.min(480,math.max(280,W-760))
    -- 侧边栏与代码区按视频比例排布：搜索页内容区也更靠左、更宽
    local left=showSide and (64+sideWidth+20) or (currentPage=="search" and 64 or 109)
    local right=W-225
    local panelH=H-72
    local top=36
    if compact then
        sideWidth=W-40; left=20; right=W-20; top=130; panelH=H-150
    end
    side.ZIndex=compact and 9 or 2
    local keyboardHeight=readKeyboard()
    if currentPage=="code" and keyboardHeight>0 and input:IsFocused() then
        panelH=math.max(255,math.min(panelH,H-keyboardHeight-top-8))
    end
    local ew=right-left
    local wasSide=side.Visible
    local function place(o,props,allowTween)
        if animate and allowTween then layoutMotion[#layoutMotion+1]=tween(o,"slide",props)
        else for k,v in pairs(props) do o[k]=v end end
    end
    if showSide then
        if not wasSide and animate then side.Position=pos(-sideWidth-8,top) end
        side.Visible=true
    end
    place(side,{Position=pos(showSide and (compact and 20 or 64) or -sideWidth-8,top),Size=size(sideWidth,panelH)},true)
    if not showSide then
        if animate and wasSide then
            task.delay(MOTION.slide[1]+.01,function() if not life.closed and id==pageSerial and side.Parent then side.Visible=false end end)
        else side.Visible=false end
    end
    sideInner.Size=size(sideWidth-8,panelH-8)
    header.Size=size(sideWidth,108); headerLine.Size=size(sideWidth-4,2)
    sidebarButton.Position=pos(sideWidth-92,18)
    local headerTitle=header:FindFirstChild("HeaderTitle")
    if headerTitle then headerTitle.Text=currentPage=="search" and "KRNL Scripts" or (logs and "KRNL Console" or "Editor"); headerTitle.Size=size(math.max(70,sideWidth-181),62); headerTitle.TextTruncate=Enum.TextTruncate.AtEnd end
    local sidebarIcon=header:FindFirstChild("SidebarIcon")
    if sidebarIcon then sidebarIcon.Position=pos(sideWidth-77,36) end
    local listSize=size(sideWidth-42,panelH-154)
    local widthChanged=listScroll.Size.X.Offset~=listSize.X.Offset
    listScroll.Size=listSize
    if refreshList and widthChanged then refreshList()
    else
        local canvasHeight=math.max(listSize.Y.Offset,listState.contentHeight)
        listBody.Size=size(listSize.X.Offset-4,canvasHeight); listScroll.CanvasSize=size(0,canvasHeight)
    end
    place(editor,{Position=pos(left,top),Size=size(ew,panelH)},true)
    place(editorInner,{Size=size(ew-8,panelH-8)},true)
    editor.BackgroundTransparency=(currentPage=="search") and 1 or .30
    applyPanelShell()
    local codeMode=currentPage=="code"
    restore.Visible=tucked; restoreHalo.Visible=tucked
    local rx=compact and 6 or ew-118
    local ry=compact and -118 or 34
    editor.ClipsDescendants=not compact
    place(restore,{Position=pos(rx,ry)},not compact)
    place(restoreHalo,{Position=pos(rx-13,ry-13)},not compact)
    local codeY=(collapsed and not compact and panelH>=400) and 130 or 38
    if codeMode and tucked and not compact and panelH<400 then
        restore.Position=pos(ew-92,panelH-105)
        restoreHalo.Position=pos(ew-105,panelH-118)
    end
    codeScroll.Position=pos(24,codeY)
    pages.codeY=codeY
    pages.bottom=panelH-128
    if keyboardHeight>0 then pages.bottom=math.min(pages.bottom,H-keyboardHeight-top-8) end
    codeScroll.Size=size(ew-44,math.max(45,pages.bottom-codeY))

    codeScroll.Visible=codeMode and selected~=nil
    pages.layout()
    local barScale=bar:FindFirstChildOfClass("UIScale") or make("UIScale",{Scale=1},bar)
    local barWidth=ew-32-((tucked and not compact and panelH<400) and 90 or 0)
    barScale.Scale=math.min(1,barWidth/450)
    bar.Visible=codeMode and selected~=nil
    place(bar,{Position=pos(16+(barWidth-450*barScale.Scale)/2,panelH-126)},true)

    local extraPad=currentPage=="search" and 12 or 24
    extra.Position=pos(extraPad,20); extra.Size=size(ew-extraPad*2,panelH-40)
    extra.Visible=not codeMode and not (logs and compact and showSide)
    local navLength=330
    local k=compact and math.min(1,(W-288)/navLength) or math.min(1,(H-196)/navLength)
    railScale.Scale=k
    if compact then
        rail.Size=size(navLength,115)
        rail.Position=pos((W-navLength*k)/2,8+(115-115*k)/2)
        close.Position=pos(W-132,12)
    else
        rail.Size=size(115,navLength)
        rail.Position=pos(W-225+(115-115*k)/2,math.min((H-navLength*k)/2,H-169-navLength*k))
        close.Position=pos(W-220,H-145)
    end
    for n,name in ipairs({"code","search","settings"}) do
        local at=9+(n-1)*108
        local x,y=compact and at or 10,compact and 10 or at
        navButtons[name].box.Position=pos(x,y)
    end

    requestEditor()
end
layout=function()
    notifications.layout(true)
    if welcome.layout then welcome.layout() end
    motionRoot.Size=size(W,H)
    local y=settingsScroll and settingsScroll.Parent and settingsScroll.CanvasPosition.Y or settingsY
    layoutPage(false)
    if currentPage=="search" then
        clearExtraContent(true)
        buildSearch()
    elseif currentPage=="settings" then
        clearExtraContent(false)
        settingsScroll=nil; buildSettings(); settingsScroll.CanvasPosition=Vector2.new(0,y)
    end
end
config.reapply=function()
    if not life.closed then config.applyNinjaUI(); applyAppearance(); fit(); updateGlows() end
end
local navMotion={}
local deckSwitchToken=0
-- 真正的内容切换：内容淡出到透明时调用。animate=false，布局直接就位（换页发生在透明帧，看不到跳变）。
local function applyPageContent(page,animate)
    settingsY=settingsScroll and settingsScroll.Parent and settingsScroll.CanvasPosition.Y or settingsY
    console.unmount()
    layoutPage(animate)
    clearExtraContent(page=="search")
    settingsScroll=nil
    if page=="search" then
        buildSearch()
    elseif page=="settings" then
        buildSettings()
        settingsScroll.CanvasPosition=Vector2.new(0,settingsY)
        settingsScroll.Position=pos(13,12)
    end
end
refreshPage=function(page)
    local changed=currentPage~=page
    if input:IsFocused() then input:ReleaseFocus() end
    currentPage=page
    for _,tw in ipairs(navMotion) do tw:Cancel() end; table.clear(navMotion)
    for name,v in pairs(navButtons) do
        local active=name==page
        if changed then
            navMotion[#navMotion+1]=tween(v.box,"state",{BackgroundTransparency=active and 0 or 1})
            navMotion[#navMotion+1]=tween(v.stroke,"state",{Transparency=active and .44 or 1})
        else v.box.BackgroundTransparency=active and 0 or 1; v.stroke.Transparency=active and .44 or 1 end
        local iconName=(name=="search") and (active and "searchNavActive" or "searchNav") or (active and (name.."Active") or name)
        v.im:Destroy(); v.im=icon(v.box,iconName,29,29,37,active and C.white or C.dim)
        if active and changed then
            local sc=make("UIScale",{Scale=.73},v.im); tween(sc,"pop",{Scale=1})
        end
    end
    if not changed then
        -- 首次加载/同页：直接切换，不做动画
        contentFade.GroupTransparency=0
        contentFade.Position=pos(0,0)
        applyPageContent(page,false)
        return
    end
    -- 对齐视频：切换标签页时内容区(side+editor+extra)淡出 → 换页 → 从下往上淡入出现，
    -- 而不是单纯的透明度 1→0 淡入。舞台边框、右侧导航栏 rail、X 按钮在 contentFade 外层，全程清晰。
    deckSwitchToken=deckSwitchToken+1
    local token=deckSwitchToken
    -- 清掉上一次上滑动画被取消后残留的位移，避免连续切换时叠加
    contentFade.Position=pos(0,0)
    navMotion[#navMotion+1]=tween(contentFade,"exit",{GroupTransparency=1},.10)
    task.delay(.11,function()
        if life.closed or token~=deckSwitchToken then return end
        applyPageContent(page,false)
        -- 新内容从下方 28px、全透明起步，向上滑到位的同时淡入
        contentFade.GroupTransparency=1
        contentFade.Position=pos(0,28)
        navMotion[#navMotion+1]=tween(contentFade,"slide",{GroupTransparency=0,Position=pos(0,0)},.24)
    end)
end
toggleSide=function()
    if currentPage=="code" then
        collapsed=not collapsed; layoutPage(true)
    end
end
restoreButton.Activated:Connect(toggleSide)
sidebarButton.Activated:Connect(toggleSide)
codeNav.Activated:Connect(function() refreshPage("code") end)
searchNav.Activated:Connect(function() refreshPage("search") end)
settingsNav.Activated:Connect(function() refreshPage("settings") end)
actions.edit.Activated:Connect(renameTab)
actions.trash.Activated:Connect(function()
    if not selected then toast("Please create a tab first","error"); return end
    local item=selected
    askDelete(item.isSaved and "Clear this script?" or "Clear this tab?","This will delete the code inside",function()
        if selected~=item then return false end
        if input:IsFocused() then input:ReleaseFocus() end
        syncEditorSource()
        local previous,undo,oldPage=item.source,item.undo,item.page
        local function replaceSource(value,history,index)
            item.source=value; item.undo=history; item.editSession=true
            if not life.closed and selected==item then
                pages.assign(item,index); editorState.revision=editorState.revision+1; requestEditor()
            end
        end
        if not libraryFor(item).commit(function() replaceSource("",previous,1) end,
            function() replaceSource(previous,undo,oldPage) end) then return false end
        if life.closed or selected~=item then return false end
        codeScroll.CanvasPosition=Vector2.zero
        requestEditor()

    end,"Cleared editor!")
end)
local pasteRequest=0
local function paste(run)
    if life.closed or modalOpen or currentPage~="code" then return end
    if not selected and not run then newTab() end
    if input:IsFocused() then input:ReleaseFocus() end
    syncEditorSource()
    local target=selected
    local before=target and target.source
    local selection,dialog=selectionSerial,modalSerial
    pasteRequest=pasteRequest+1
    local request=pasteRequest
    local function apply(value)
        if life.closed or selected~=target or selection~=selectionSerial then return end
        if run then runSource(value,"Clipboard"); return end
        if not target then return end
        syncEditorSource()
        if target.source~=before then toast("Content has changed; please paste again","info"); return end
        pages.replace(target,value,true)
        if pages.valid then
            toast("Pasted "..#value.." bytes"..(#pages.starts>1 and " (total "..#pages.starts.." page" or "")..
                (target.undo and "; can be restored via Rename" or ""),"info")
        end
        libraryFor(target).report()
    end
    local function finish(value,reason)
        if request~=pasteRequest then return end
        pasteRequest=pasteRequest+1
        if life.closed or not stage.Visible or currentPage~="code" or dialog~=modalSerial
            or selection~=selectionSerial or target~=selected then return end
        syncEditorSource()
        if target and target.source~=before then toast("Content has changed; please paste again","info"); return end
        if value and not run then apply(value); return end
        askText(run and "Paste and Run" or "Paste Code",reason or "Read clipboard","",
            run and "Run" or "Paste",apply,true,nil,value)
    end
    task.delay(15,function() finish(nil,"Read timed out; please paste manually") end)
    finish(readPasteText())
end
actions.paste.Activated:Connect(function() paste(false) end)
actions.pasteplay.Activated:Connect(function() paste(true) end)
actions.play.Activated:Connect(function() syncEditorSource(); if selected then runSource(selected.source) end end)
local reopen=frame(viewport,0,0,108,108,C.bg,nil,5)
reopen.Name="FloatingLauncher"; reopen.BackgroundTransparency=1
reopen.AnchorPoint=Vector2.new(.5,.5); reopen.Position=UDim2.fromScale(.85,.17); reopen.Visible=false
local reopenScale=make("UIScale",{Scale=1},reopen)
local ball=frame(reopen,54,54,108,108,C.white,nil,2)
ball.AnchorPoint=Vector2.new(.5,.5)
roundOrb(ball,true)
local mark=icon(reopen,"logo",54,54,62,C.white,4)
mark.AnchorPoint=Vector2.new(.5,.5)
local markScale=make("UIScale",{Scale=1},mark)
local launcherHit=hit(reopen,0,0,108,108,9)
local launcher={x=0,y=0,tx=0,ty=0,vx=0,vy=0,s=0,sv=0,angle=0,appear=1,av=0,ready=false}
local drag,pressed,moved=nil,false,false
local startX,startY,offsetX,offsetY=0,0,0,0
local transitioning=false
local stageOpening=true
local stageMotion={}
local motion={initial=false}
local backdropFade=0
local fadeEntries={}
local cover=hit(stage,0,0,0,0,100); cover.Size=UDim2.fromScale(1,1); cover.Visible=false
do
    local hasSink=pcall(function()
        stage.InputSink=Enum.InputSink.All
        assert(stage.InputSink==Enum.InputSink.All)
    end)
    local hasInteractable=pcall(function() return cover.Interactable end)
    local function suspend(o)
        if not o:IsDescendantOf(stage) and o~=stage then return end
        local saved={Active=o.Active}
        if hasSink then saved.InputSink=o.InputSink end
        if o:IsA("TextBox") then
            saved.TextEditable=o.TextEditable
            o.TextEditable=false
        elseif o:IsA("ScrollingFrame") then
            saved.ScrollingEnabled=o.ScrollingEnabled
            o.ScrollingEnabled=false
        end
        if hasInteractable and (o:IsA("TextButton") or o:IsA("TextBox") or o:IsA("ScrollingFrame")) then
            saved.Interactable=o.Interactable
            o.Interactable=false
        end
        life.passive[o]=saved
        o.Active=false
        if hasSink then o.InputSink=Enum.InputSink.None end
    end
    function motion.releaseTouches()
        cover.Visible=false
        life.passive={}
        life.onExitControl=suspend
        suspend(stage); suspend(backdrop); suspend(side); suspend(modalShade)
        for _,o in ipairs(stage:GetDescendants()) do
            if o:IsA("TextButton") or o:IsA("TextBox") or o:IsA("ScrollingFrame") then
                suspend(o)
            end
        end
    end
    function motion.restoreTouches()
        local paused=life.passive
        if not paused then return end
        life.onExitControl=nil; life.passive=nil
        for o,saved in pairs(paused) do
            if o.Parent then
                o.Active=saved.Active
                if saved.InputSink~=nil then o.InputSink=saved.InputSink end
                if saved.Interactable~=nil then o.Interactable=saved.Interactable end
                if saved.TextEditable~=nil then o.TextEditable=saved.TextEditable end
                if saved.ScrollingEnabled~=nil then o.ScrollingEnabled=saved.ScrollingEnabled end
            end
        end
    end
end
local function captureFade()
    for _,r in pairs(listState.rows) do settleRow(r) end
    for _,tw in ipairs(navMotion) do tw:Cancel() end; table.clear(navMotion)
    -- 切换动画被打断时，内容区必须回到最终态，否则舞台再次打开会停在半透明/偏移位置
    contentFade.GroupTransparency=0
    contentFade.Position=pos(0,0)
    for name,v in pairs(navButtons) do
        v.box.BackgroundTransparency=name==currentPage and 0 or 1
        v.stroke.Transparency=name==currentPage and .44 or 1
    end
    for _,root in ipairs({backdrop,close,reopen}) do
        local entries={}
        fadeEntries[root]=entries
        local function add(o,property)
            local v=o[property]
            if v<1 then entries[#entries+1]={o,property,v} end
        end
        local function collect(o)
            if o:IsA("GuiObject") then
                add(o,"BackgroundTransparency")
                if o:IsA("ImageLabel") or o:IsA("ImageButton") then add(o,"ImageTransparency") end
            elseif o:IsA("UIStroke") then add(o,"Transparency") end
        end
        collect(root)
        for _,o in ipairs(root:GetDescendants()) do collect(o) end
    end
end
function motion.fade(root,amount)
    local entries=fadeEntries[root]
    if not entries or entries.amount==amount then return end
    entries.amount=amount
    for _,entry in ipairs(entries) do
        local o,property,base=entry[1],entry[2],entry[3]
        if o.Parent then o[property]=base+(1-base)*amount end
    end
end
local function applyFade()
    motion.fade(backdrop,backdropFade)
end
local function resetFade()
    backdropFade=0; applyFade()
    motion.fade(close,0); motion.fade(reopen,0)
    table.clear(fadeEntries); cover.Visible=false
    closeTrack.Position=pos(0,0); closeTrack.Visible=true; closeScale.Scale=1
    ball.Size=size(108,108); markScale.Scale=1; ball.Rotation=0; mark.Rotation=0
    reopen.Position=pos(launcher.x,launcher.y)
end
local function cancelStageMotion()
    for _,tw in ipairs(stageMotion) do tw:Cancel() end; table.clear(stageMotion)
end
local function clampBall(x,y)
    local a=viewport.AbsoluteSize; local pad=math.min(59*reopenScale.Scale,a.X/2,a.Y/2)
    return math.clamp(x,pad,a.X-pad),math.clamp(y,pad,a.Y-pad)
end
local morphValue=make("NumberValue",{Value=1},gui)
local applyStageMorph
local oldW,oldH=0,0
local function resize()
    fit(); reopenScale.Scale=scale.Scale
    local a=viewport.AbsoluteSize
    if a.X<=0 or a.Y<=0 then return end
    if launcher.ready then
        launcher.tx,launcher.ty=clampBall(launcher.tx*a.X/math.max(1,oldW),launcher.ty*a.Y/math.max(1,oldH))
    else launcher.tx,launcher.ty=clampBall(a.X*.85,a.Y*.17); launcher.ready=true end
    oldW,oldH=a.X,a.Y
    launcher.x,launcher.y=launcher.tx,launcher.ty; launcher.vx,launcher.vy=0,0
    drag=nil; pressed=false
    reopen.Position=pos(launcher.x,launcher.y)
    if modalOpen then
        cancelModalMotion(); modalShade.BackgroundTransparency=.43; modal.GroupTransparency=0; ms.Scale=positionModal()
    end
    if transitioning and applyStageMorph then applyStageMorph() end
end
local function smooth(a)
    a=math.clamp(a,0,1)
    return a*a*(3-2*a)
end
local paintWash
 do
    local ROWS=48
    local rows={}
    local lastPixels,lastProgress
    local color=Color3.fromRGB(153,82,221)
    for i=1,ROWS do
        local f=make("Frame",{Position=UDim2.fromScale(0,(i-1)/ROWS),Size=UDim2.fromScale(1,1/ROWS),
            BorderSizePixel=0,BackgroundColor3=color,BackgroundTransparency=1,ZIndex=1},waveLayer)
        local g=make("UIGradient",{Rotation=0,Transparency=NumberSequence.new(1)},f)
        rows[i]={frame=f,gradient=g}
    end
    local function rowSequence(w,cx,dy,rx,ry)
        local keys={}
        for j=0,16 do
            local t=j/16
            local dx=(t*w-cx)/rx
            local v=math.exp(-1.6*(dx*dx+(dy/ry)^2))
            keys[#keys+1]=NumberSequenceKeypoint.new(t,1-v)
        end
        return NumberSequence.new(keys)
    end
    paintWash=function(p,cx,cy)
        local strength=.46*smooth(p/.19)*(1-smooth((p-.32)/.47))
        if strength<=.001 or W<=0 or H<=0 then
            waveLayer.Visible=false; lastProgress=nil; return
        end
        local pixels=math.max(1,math.floor(H*scale.Scale+.5))
        if pixels~=lastPixels then
            lastPixels=pixels; lastProgress=nil
            for i,row in ipairs(rows) do
                local lo=pixelBoundary(i-1,ROWS,pixels)
                local hi=pixelBoundary(i,ROWS,pixels)
                tile(row.frame,0,lo,1,hi)
                row.center=(lo+hi)*.5
            end
        end
        if lastProgress and math.abs(p-lastProgress)<.012 then return end
        lastProgress=p
        local q=1-(1-math.clamp(p/.79,0,1))^2
        local rx=105+(W*.86-105)*q
        local ry=95+(H*1.34-95)*q
        for _,row in ipairs(rows) do
            local dy=row.center*H-cy
            row.frame.BackgroundTransparency=1-strength
            row.gradient.Transparency=rowSequence(W,cx,dy,rx,ry)
        end
        waveLayer.Visible=true
    end
end
local OPEN_TIME,CLOSE_TIME=24/30,17/30
do
    local function track(values)
        local slopes={0}
        for i=2,#values-1 do
            local a,b=values[i]-values[i-1],values[i+1]-values[i]
            slopes[i]=a*b>0 and 2*a*b/(a+b) or 0
        end
        slopes[#values]=0
        return function(t)
            if t<=0 then return values[1] end
            if t>=#values-1 then return values[#values] end
            local i=math.floor(t)+1
            local u=t-(i-1)
            local value=values[i]+(values[i+1]-values[i])*u*u*(3-2*u)
                +u*(1-u)*((1-u)*slopes[i]-u*slopes[i+1])
            return math.clamp(value,math.min(values[i],values[i+1]),math.max(values[i],values[i+1]))
        end
    end
    local rise=track({632,503,391,288,205,144,102,70,47,32,21,16,12,8,5,3,2,1,0})
    local drop=track({0,-9,75,188,291,374,436,479,510,532,547,561,575,592,615,632})
    local bounceX=track({0,-88,-112,-109,-87,-59,-30,-6,12,21,25,21,16,10,5,0})
    local bounceY=track({0,14,33,41,38,31,21,10,2,-4,-8,-7,-7,-4,-2,0})
    local crossX=track({0,31,22,12,4,-3,-6,-8,-8,-6,-3,-1,0,1,2,2,2,2,0})
    local crossY=track({0,5,50,72,75,63,45,26,8,-5,-13,-16,-16,-13,-9,-5,0,2,3,3,3,2,2,0})
    local rimIn=track({0,.04,.10,.19,.31,.46,.60,.72,.83,.89,.94,.97,.99,1})
    local rimOut=track({1,.97,.80,.63,.48,.34,.27,.19,.14,.11,.08,.05,.03,.01,0})
    local dimIn=track({0,.12,.25,.39,.52,.61,.68,.75,.80,.84,.88,.92,.955,.98,.995,1})
    local dimOut=track({1,.89,.68,.49,.33,.22,.15,.095,.055,.03,.01,0})

    local function showLauncher(dx,dy,k,fade)
        reopen.Visible=fade<1
        if not reopen.Visible then return end
        local x,y=clampBall(launcher.x+dx,launcher.y+dy)
        reopen.Position=pos(x,y)
        ball.Size=size(108*k,108*k); markScale.Scale=k
        motion.fade(reopen,fade)
    end
    local function showCross(dx,dy,k,fade)
        closeTrack.Visible=fade<1
        if not closeTrack.Visible then return end
        closeScale.Scale=k
        local center=54*(1-k)
        closeTrack.Position=pos(center+dx,center+dy)
        motion.fade(close,fade)
    end
    applyStageMorph=function()
        if not transitioning then return end
        local p=math.clamp(morphValue.Value,0,1)
        local a=viewport.AbsoluteSize
        if a.X<=0 or a.Y<=0 then return end
        local unit=math.min(W/1280,H/592)
        local pixels=unit*scale.Scale
        local travel
        if stageOpening then
            local t=p*OPEN_TIME*30
            travel=rise(t-5)
            local exit=smooth(t/4.6)
            showLauncher(-32*pixels*smooth(t/2.2),-21*pixels*smooth(t/2.2),
                1-.20*exit,motion.initial and 1 or exit)
            showCross(crossX(t)*unit,crossY(t)*unit,1,0)
            backdropFade=1-dimIn(t)
            rimVisibility=rimIn(t-5)
            paintWash(p,launcher.x/a.X*W,launcher.y/a.Y*H)
            cover.Visible=t<15
        else
            local t=(1-p)*CLOSE_TIME*30
            launcherHit.Visible=p<=.42
            travel=drop(t)
            local exit=smooth((t-1)/4.6)
            showCross(-37*unit*smooth((t-1.8)/2),-19*unit*smooth((t-2)/2),1-.16*exit,exit)
            local sx=launcher.x<a.X*.5 and -1 or 1
            local sy=launcher.y>a.Y*.5 and -1 or 1
            showLauncher(sx*pixels*bounceX(t-2),sy*pixels*bounceY(t-2),1,1-smooth((t-1.2)/.8))
            waveLayer.Visible=false
            rimVisibility=rimOut(t-1)
            backdropFade=1-dimOut(t-1)
        end
        motionRoot.Position=UDim2.new(.5,0,.5,H*travel/592)
        updateGlows()
        applyFade()
    end
end
local morphConnection=morphValue:GetPropertyChangedSignal("Value"):Connect(applyStageMorph)
local function finishMorph(open)
    if not gui.Parent then return end
    morphValue.Value=open and 1 or 0; applyStageMorph()
    if not open then
        stage.Visible=false
        motion.restoreTouches()
    end
    launcherHit.Visible=true
    resetFade()
    stage.Position=UDim2.fromScale(.5,.5); stage.Size=size(W,H)
    motionRoot.Position=UDim2.fromScale(.5,.5)
    rimLayer.Position=UDim2.fromScale(.5,.5); rimLayer.Size=UDim2.fromScale(1,1)
    layoutRim(W,H); rimVisibility=1; updateGlows()
    waveLayer.Visible=false
    transitioning=false
    if open then requestEditor() end
    reopen.Visible=not open
end
local function animateStage(open)
    local tw=tween(morphValue,"morph",{Value=open and 1 or 0},open and OPEN_TIME or CLOSE_TIME)
    stageMotion[1]=tw
    tw.Completed:Connect(function(state)
        if state==Enum.PlaybackState.Completed and gui.Parent and stageMotion[1]==tw then
            table.clear(stageMotion)
            finishMorph(open)
        end
    end)
    tw:Play()
end
local function openStage(initial)
    if transitioning or stage.Visible then return end
    transitioning=true; stageOpening=true; cancelStageMotion()
    motion.initial=initial==true
    ball.Rotation=0; mark.Rotation=0
    captureFade(); cover.Visible=true
    morphValue.Value=0; applyStageMorph()
    stage.Visible=true
    animateStage(true)
end
local function closeStage()
    if transitioning and stageOpening and not cover.Visible then
        cancelStageMotion(); finishMorph(true)
    end
    if transitioning or not stage.Visible then return end
    launcher.x,launcher.y=launcher.tx,launcher.ty
    launcher.vx,launcher.vy,launcher.s,launcher.sv,launcher.angle=0,0,0,0,0
    launcher.appear,launcher.av,launcher.settled=1,0,true
    transitioning=true; stageOpening=false; cancelStageMotion()
    if welcome.release then welcome.release() end
    if input:IsFocused() then input:ReleaseFocus() end
    syncEditorSource()
    if selected then selected.scroll=codeScroll.CanvasPosition; libraryFor(selected).mark() end
    task.defer(function() if not life.closed then flushLibraries(); config.flush() end end)
    hideModal(true)
    motion.releaseTouches()
    captureFade()
    morphValue.Value=1; applyStageMorph()
    animateStage(false)
end
closeButton.Activated:Connect(closeStage)
local function pointer(i)
    local point=i.Position
    if i.UserInputType==Enum.UserInputType.MouseButton1 then point=UserInputService:GetMouseLocation() end
    return point.X-viewport.AbsolutePosition.X,point.Y-viewport.AbsolutePosition.Y
end
launcherHit.InputBegan:Connect(function(i)
    if drag or not reopen.Visible then return end
    if i.UserInputType~=Enum.UserInputType.Touch and i.UserInputType~=Enum.UserInputType.MouseButton1 then return end
    if transitioning then
        if stageOpening or morphValue.Value>.42 then return end
        cancelStageMotion(); finishMorph(false)
    end
    drag=i; pressed=true; moved=false
    startX,startY=pointer(i); offsetX,offsetY=launcher.x-startX,launcher.y-startY
end)
local dragMove=UserInputService.InputChanged:Connect(function(i)
    if not drag then return end
    if i~=drag and not (drag.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement) then return end
    local x,y=pointer(i); local dx,dy=x-startX,y-startY
    if dx*dx+dy*dy>math.max(drag.UserInputType==Enum.UserInputType.Touch and 10 or 5,7*reopenScale.Scale)^2 then moved=true end
    if moved then launcher.tx,launcher.ty=clampBall(x+offsetX,y+offsetY) end
end)
local dragStop=UserInputService.InputEnded:Connect(function(i)
    if not drag or (i~=drag and not (drag.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseButton1)) then return end
    local x,y=pointer(i); local dx,dy=x-startX,y-startY
    if dx*dx+dy*dy>math.max(drag.UserInputType==Enum.UserInputType.Touch and 10 or 5,7*reopenScale.Scale)^2 then moved=true end
    if moved then launcher.tx,launcher.ty=clampBall(x+offsetX,y+offsetY) end
    local tap=not moved and i.UserInputState~=Enum.UserInputState.Cancel
    drag=nil; pressed=false
    if tap then openStage() end
end)
local blurConnection=UserInputService.WindowFocusReleased:Connect(function()
    drag=nil; pressed=false; moved=false
end)
local function spring(x,v,target,k,d,dt)
    v=v+((target-x)*k-v*d)*dt
    return x+v*dt,v
end
local renderConnection
do
local glowTime=0
local haloTime=0
local lastHaloEnabled
renderConnection=RunService.RenderStepped:Connect(function(dt)
    if rimDirty then rimDirty=false; rebuildRim() end
    if prefs.glows and (stage.Visible or reopen.Visible) then
        glowClock=glowClock+dt
        if stage.Visible then
            glowTime=glowTime+dt
            if glowTime>=1/24 then glowTime=glowTime%(1/24); updateGlows() end
        end
    end
    if stage.Visible then tickPulse(dt) end
    haloTime=haloTime+dt
    local visibility=(stage.Visible and 1 or 0)+(reopen.Visible and 2 or 0)
    local stateKey=tostring(prefs.glows)..":"..visibility
    if (prefs.glows and haloTime>=1/30) or lastHaloEnabled~=stateKey then
        haloTime=haloTime%(1/30); lastHaloEnabled=stateKey
        updateButtonHalos(prefs.glows and glowClock or 0,stage.Visible,reopen.Visible)
    end
    if transitioning or not reopen.Visible or not launcher.ready then return end
    local l=launcher; dt=math.min(dt,.065)
    if not pressed and math.abs(l.x-l.tx)+math.abs(l.y-l.ty)<.02 and math.abs(l.vx)+math.abs(l.vy)<.05
        and math.abs(l.s)+math.abs(l.sv)<.001 and math.abs(l.appear-1)+math.abs(l.av)<.001
        and math.abs(l.angle)<.1 then
        if not l.settled then
            l.settled=true; l.x,l.y=l.tx,l.ty; l.vx,l.vy,l.s,l.sv=0,0,0,0; l.appear,l.av=1,0
            reopen.Position=pos(l.x,l.y); ball.Size=size(108,108); markScale.Scale=1; mark.Rotation=0; ball.Rotation=0; l.angle=0
        end
        return
    end
    l.settled=false
    local n=math.max(1,math.ceil(dt/(1/120))); local h=dt/n
    for _=1,n do
        l.x,l.vx=spring(l.x,l.vx,l.tx,780,49,h)
        l.y,l.vy=spring(l.y,l.vy,l.ty,780,49,h)
        local speed=math.sqrt(l.vx*l.vx+l.vy*l.vy)/math.max(.01,reopenScale.Scale)
        local target=pressed and moved and math.clamp(speed/4200,0,.075) or pressed and -.025 or 0
        l.s,l.sv=spring(l.s,l.sv,target,340,29,h)
        l.appear,l.av=spring(l.appear,l.av,1,340,30,h)
        if speed>35 and moved and pressed then
            local a=math.deg(math.atan2(l.vy,l.vx))
            local delta=(a-l.angle+90)%180-90
            l.angle=l.angle+delta*math.min(1,h*17)
        elseif not pressed then
            l.angle=l.angle*math.exp(-h*17)
        end
    end
    local cx,cy=clampBall(l.x,l.y); l.x,l.y=cx,cy
    reopen.Position=pos(cx,cy)
    local stretch=math.clamp(l.s,-.035,.085); local a=math.clamp(l.appear,.80,1.025)
    ball.Size=size(108*a*(1+stretch),108*a*(1-stretch*.65)); ball.Rotation=l.angle
    markScale.Scale=a*(1+math.min(0,stretch)*.6); mark.Rotation=math.clamp(l.vx/math.max(.01,reopenScale.Scale)/280,-4,4)
end)
end
local resizeConnection=viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
local function keyboardChanged()
    if life.closed then return end
    if welcome.layout then welcome.layout(); return end
    if modalOpen then
        cancelModalMotion(); modalShade.BackgroundTransparency=.43; modal.GroupTransparency=0
        ms.Scale=positionModal()
    end
    if currentPage=="code" then
        layoutPage(false)
        pages.follow()

    end
end
for _,property in ipairs({"OnScreenKeyboardVisible","OnScreenKeyboardPosition","OnScreenKeyboardSize"}) do
    local ok,signal=pcall(function() return UserInputService:GetPropertyChangedSignal(property) end)
    if ok then keyboard.connections[#keyboard.connections+1]=signal:Connect(keyboardChanged) end
end
local zoomConnection=scale:GetPropertyChangedSignal("Scale"):Connect(function()
    if not life.closed then
        reopenScale.Scale=scale.Scale
        if launcher.ready then
            launcher.tx,launcher.ty=clampBall(launcher.tx,launcher.ty)
            launcher.x,launcher.y=clampBall(launcher.x,launcher.y)
            launcher.settled=false
        end
    end
end)
local keyConnection=UserInputService.InputBegan:Connect(function(key,processed)
    if processed then return end
    if key.KeyCode==Enum.KeyCode.Escape then
        if modalOpen then hideModal()
        elseif welcome.release and stage.Visible then closeStage() end
    end
end)
local function shutdown(destroying)
    if life.closed then return true end
    if input:IsFocused() then pcall(function() input:ReleaseFocus() end) end
    syncEditorSource()
    if selected then selected.scroll=codeScroll.CanvasPosition; libraryFor(selected).mark() end
    cover.Visible=true
    local ready=libraries.draft.wait() and libraries.saved.wait() and config.wait()
    local savedOK=ready and flushLibraries()
    local configOK=ready and config.flush()
    if not memoryOnly and (libraries.draft.dirty or libraries.saved.dirty or config.dirty) then savedOK=false end
    if not savedOK or not configOK then
        warn("[KRNL] Some changes have not been written yet")
        if not destroying then
            cover.Visible=false
            if not stage.Visible and not transitioning then openStage() end
            toast("Save is not complete; keeping the current window","error")
            return false
        end
    end
    life.closed=true
    if config.restoreNinjaUI then config.restoreNinjaUI() end
    rejoin.stop()
    console.stop()

    table.clear(notifications); modalSerial=modalSerial+1; pageSerial=pageSerial+1

    blurConnection:Disconnect(); keyConnection:Disconnect(); resizeConnection:Disconnect(); dragMove:Disconnect(); dragStop:Disconnect(); renderConnection:Disconnect(); morphConnection:Disconnect()
    for _,connection in ipairs(keyboard.connections) do connection:Disconnect() end
    zoomConnection:Disconnect()
    for _,r in pairs(listState.rows) do settleRow(r); if r.motion then r.motion:Cancel() end end
    cancelStageMotion(); cancelLayoutMotion(); cancelModalMotion()
    for _,tw in ipairs(navMotion) do tw:Cancel() end
    releaseLogo(); releaseArt()
    return savedOK and configOK

end
local shutdownHook=make("BindableFunction",{Name="KRNLShutdown"},gui)
shutdownHook.OnInvoke=shutdown
gui.Destroying:Connect(function() shutdown(true) end)
resize(); selectTab(selected); refreshPage("code"); applyAppearance(); updateGlows(); config.applyNinjaUI()
if launcher.ready then
    stage.Visible=false
    openStage(true)
end
if memoryOnly then
    task.delay(.55,function() toast("Only this session's changes are kept","info") end)
elseif libraries.saved.memory then
    task.delay(.55,function() if not life.closed then toast("Folder API unavailable; the script library is available for this session only","info") end end)
elseif libraries.draft.loadIssue or libraries.saved.loadIssue then
    warn("[KRNL] Storage read notice: "..tostring(libraries.draft.loadIssue or libraries.saved.loadIssue))
    task.delay(.55,function()
        if not life.closed then toast("Read error; original files were protected. Will retry on next save.","error") end
    end)
end

end
initializeEditor()
