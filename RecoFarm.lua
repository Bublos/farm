-- S0ftKillz | Zombie Castle Defense v9 - combat reliability (Max 4.7k+ RPM + Skip All + 0.5s Gong)
local selfSource, transferredSettings = ...
if not game:IsLoaded() then game.Loaded:Wait() end
-- Gaara UI. Use only where automation is permitted.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local Tags=game:GetService("CollectionService")
local Http=game:GetService("HttpService")
local me=Players.LocalPlayer
while not me do Players:GetPropertyChangedSignal("LocalPlayer"):Wait(); me=Players.LocalPlayer end
local pg=me:WaitForChild("PlayerGui")
local ID="S0ftKillz_ZCD_v2"
-- Auto execute re-runs this script after each server teleport by re-downloading it.
-- IMPORTANT: set SCRIPT_URL to the RAW link where YOU host THIS file, otherwise
-- auto execute will reload the original script instead of your edited one.
local SCRIPT_URL="https://raw.githubusercontent.com/Bublos/farm/main/RecoFarm.lua"
local env=(getgenv and getgenv()) or _G
if type(env[ID])=="function" then pcall(env[ID]) end
local alive=true
local connections={}
local function connect(signal,fn) local c=signal:Connect(fn); table.insert(connections,c); return c end
local config={speed=32,flySpeed=55,height=22,flyKey="F",quickKey="T",nrPixels=3,nrTiming=15,world="Welt1",level=1,difficulty="Normal",cycle="Next stage",finish="Return to lobby",lobbyPoint=nil}
local enabled={}
local uiReady=false
local pendingWorld,pendingLevel=nil,nil
-- Show the game's internal world id ("Welt3") as plain English ("World 3") in the UI,
-- while keeping the real id as the stored value so the game logic still matches.
local function worldLabel(id)
    local n=tostring(id or ""):match("^Welt(%d+)$")
    return n and ("World "..n) or tostring(id)
end
local configFile="S0ftKillz_ZCD_v2_settings.json"
local cfgKey=ID.."_cfg"   -- in-memory settings cache (survives re-injects even without file access)
local function applySettings(raw,restoreToggles)
    local ok,d=pcall(Http.JSONDecode,Http,raw)
    if not ok or type(d)~="table" then return false end
    for k,v in pairs(d.config or {}) do
        if (config[k]~=nil and type(v)==type(config[k])) or (k=="lobbyPoint" and type(v)=="table") then config[k]=v end
    end
    if restoreToggles and type(d.enabled)=="table" and d.enabled.autoExecute==true then
        for k,v in pairs(d.enabled) do if type(v)=="boolean" then enabled[k]=v end end
    end
    return true
end
local continued=type(transferredSettings)=="string" and applySettings(transferredSettings,true) and enabled.autoExecute==true
local restored=continued
if not continued then
    table.clear(enabled)
    if readfile and isfile then
        pcall(function() if isfile(configFile) then restored=applySettings(readfile(configFile),false) end end)
    end
    -- Fall back to the in-memory cache (last used values) when there is no saved file.
    if not restored and type(env[cfgKey])=="string" then restored=applySettings(env[cfgKey],false) end
end
-- Auto execute + restore configs is ON by default, so settings resume after teleports.
if enabled.autoExecute==nil then enabled.autoExecute=true end
local function snapshot()
    return Http:JSONEncode({config=config,enabled=enabled})
end
local function save()
    if not uiReady then return end
    local snap=snapshot()
    env[cfgKey]=snap   -- always keep the in-memory cache current (remembers last used values)
    if writefile then pcall(function() writefile(configFile,snap) end) end
end
local queueTeleport=queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
local queued=false
local autoExecLabel
local function queueStatus(message)
    if autoExecLabel then autoExecLabel:Set(message) end
end
local function queueNextServer()
    if not alive or not uiReady or enabled.autoExecute~=true or queued then return end
    if type(queueTeleport)~="function" then queueStatus("Auto execute unavailable: executor has no teleport queue"); return end
    local ok,err=pcall(function()
        -- Re-download this script on the next server and hand it the saved settings,
        -- so auto execute works even when the script was launched the normal way.
        local payload="assert(loadstring(game:HttpGet("..string.format("%q",SCRIPT_URL)..")))(nil,"..string.format("%q",snapshot())..")"
        local result=queueTeleport(payload)
        if result==false then error("Teleport queue rejected payload") end
    end)
    queued=ok
    queueStatus(ok and "Auto execute queued | settings included" or "Auto execute failed: "..tostring(err))
end
-- Register before UI initialization so transitions cannot miss this listener.
connect(me.OnTeleport,function(state)
    local name=state.Name
    if name=="Failed" then queued=false; return end
    if name=="RequestedFromServer" or name=="Started" or name=="InProgress" then
        save(); queueNextServer()
    end
end)
local function remote(folder,name)
    local root=RS:FindFirstChild("GameRemotes")
    local f=root and root:FindFirstChild(folder)
    return f and f:FindFirstChild(name)
end
local menuState,endState=nil,nil
local menuAt,menuRevision=0,0
local waitingAction=nil
local startAttempts=0
local lastVoteAt=0
local lobbyReadyAt=nil
local menuMissingAt=nil
local recoveryAt=0
local function menuVisible()
    local menu=pg:FindFirstChild("PlayMenue")
    return menu and menu:IsA("ScreenGui") and menu.Enabled==true
end
local lastAction,lastEntrance=0,0
local voted=false
local endAt=0
local lastSelectedWorld,lastSelectedLevel=nil,nil
local function listen(folder,name,fn)
    local immediate=remote(folder,name)
    if immediate and immediate:IsA("RemoteEvent") then connect(immediate.OnClientEvent,fn); return end
    task.spawn(function()
        while alive do
            local r=remote(folder,name)
            if r and r:IsA("RemoteEvent") then connect(r.OnClientEvent,fn); return end
            task.wait(1)
        end
    end)
end
listen("PlayMenue","Zustand",function(s)
    local previous=menuState
    menuState=type(s)=="table" and s or nil
    menuRevision=menuRevision+1
    if not previous or not menuState or previous.Welt~=menuState.Welt or previous.Level~=menuState.Level or previous.Schwierigkeit~=menuState.Schwierigkeit then menuAt=os.clock(); startAttempts=0 end
    if not menuState then waitingAction=nil; lobbyReadyAt=nil; startAttempts=0 end
end)
-- ===== Self-contained Gaara UI (replaces the external gaara.lua / Daley library) =====
local function buildUI()
    local TS=game:GetService("TweenService")
    local C={bg=Color3.fromRGB(10,9,12),panel=Color3.fromRGB(22,18,24),track=Color3.fromRGB(42,36,44),
        stroke=Color3.fromRGB(150,38,100),accent=Color3.fromRGB(255,77,166),accentDim=Color3.fromRGB(78,22,50),
        text=Color3.fromRGB(242,238,244),sub=Color3.fromRGB(160,150,160)}
    local function corner(p,r) local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,r or 8); c.Parent=p; return c end
    local function stroke(p,col,th) local s=Instance.new("UIStroke"); s.Color=col or C.stroke; s.Thickness=th or 1; s.Parent=p; return s end
    local lib={}
    function lib:CreateWindow(opts)
        local sg=Instance.new("ScreenGui")
        sg.Name="GaaraUI"; sg.ResetOnSpawn=false; sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; sg.IgnoreGuiInset=true; sg.DisplayOrder=9999
        local ok=pcall(function()
            if gethui then sg.Parent=gethui()
            elseif syn and syn.protect_gui then syn.protect_gui(sg); sg.Parent=game:GetService("CoreGui")
            else sg.Parent=game:GetService("CoreGui") end
        end)
        if not ok or not sg.Parent then pcall(function() sg.Parent=pg end) end

        local root=Instance.new("Frame")
        root.Name="Window"; root.Size=UDim2.fromOffset(600,520); root.Position=UDim2.new(0.5,-300,0.5,-260)
        root.BackgroundColor3=C.bg; root.BorderSizePixel=0; root.Active=true; root.Parent=sg
        corner(root,12); stroke(root,C.stroke,1.5)

        -- Cute pink kitty watermark, drawn from shapes, behind the panels.
        local wm=Instance.new("Frame"); wm.Name="Watermark"; wm.BackgroundTransparency=1
        wm.AnchorPoint=Vector2.new(1,1); wm.Position=UDim2.new(1,-16,1,-12)
        wm.Size=UDim2.fromOffset(210,180); wm.ZIndex=0; wm.Parent=root
        local KP=Color3.fromRGB(255,150,198)   -- kitty pink
        local KO=Color3.fromRGB(70,18,44)      -- outline
        local KT=0.55                          -- watermark faintness
        local function kp(w,h,x,y,color,rad,rot)
            local f=Instance.new("Frame"); f.Size=UDim2.fromOffset(w,h); f.Position=UDim2.fromOffset(x,y)
            f.BackgroundColor3=color; f.BackgroundTransparency=KT; f.BorderSizePixel=0
            f.Rotation=rot or 0; f.ZIndex=0; f.Parent=wm
            if rad then corner(f,rad) end
            return f
        end
        local function kline(f) local s=stroke(f,KO,2); s.Transparency=KT; return f end
        kline(kp(54,54,46,16,KP,12,45))        -- left ear  (drawn before head so head overlaps it)
        kline(kp(54,54,110,16,KP,12,45))       -- right ear
        kline(kp(150,116,30,46,KP,46))         -- head
        kp(15,21,76,96,KO,7)                    -- left eye
        kp(15,21,119,96,KO,7)                   -- right eye
        kp(16,10,97,120,Color3.fromRGB(255,206,110),5)   -- nose
        kp(40,3,2,106,KO,2,8); kp(42,3,0,118,KO,2,0); kp(40,3,2,130,KO,2,-8)       -- left whiskers
        kp(40,3,168,106,KO,2,-8); kp(42,3,168,118,KO,2,0); kp(40,3,168,130,KO,2,8) -- right whiskers
        kline(kp(24,20,120,2,Color3.fromRGB(255,96,164),5,20))   -- bow (right ear)
        kline(kp(24,20,134,2,Color3.fromRGB(255,96,164),5,-20))
        kp(10,10,133,8,Color3.fromRGB(255,120,180),4)            -- bow knot

        local bar=Instance.new("Frame")
        bar.Size=UDim2.new(1,0,0,46); bar.BackgroundColor3=C.panel; bar.BorderSizePixel=0; bar.Active=true; bar.Parent=root
        corner(bar,12)
        local barFix=Instance.new("Frame"); barFix.Size=UDim2.new(1,0,0,14); barFix.Position=UDim2.new(0,0,1,-14); barFix.BackgroundColor3=C.panel; barFix.BorderSizePixel=0; barFix.Parent=bar
        local tick=Instance.new("Frame"); tick.Size=UDim2.fromOffset(3,22); tick.Position=UDim2.fromOffset(10,12); tick.BackgroundColor3=C.accent; tick.BorderSizePixel=0; tick.Parent=bar; corner(tick,2)
        local title=Instance.new("TextLabel")
        title.BackgroundTransparency=1; title.Position=UDim2.fromOffset(22,0); title.Size=UDim2.new(1,-96,1,0)
        title.Font=Enum.Font.GothamBold; title.TextSize=18; title.TextColor3=C.text; title.TextXAlignment=Enum.TextXAlignment.Left
        title.Text=(opts and opts.Name) or "Gaara"; title.Parent=bar
        local closeBtn=Instance.new("TextButton")
        closeBtn.Size=UDim2.fromOffset(32,32); closeBtn.Position=UDim2.new(1,-42,0,7); closeBtn.BackgroundColor3=C.accentDim
        closeBtn.Text="X"; closeBtn.TextColor3=C.text; closeBtn.Font=Enum.Font.GothamBold; closeBtn.TextSize=16; closeBtn.Parent=bar
        corner(closeBtn,8); stroke(closeBtn,C.accent,1)
        local minBtn=Instance.new("TextButton")
        minBtn.Size=UDim2.fromOffset(32,32); minBtn.Position=UDim2.new(1,-80,0,7); minBtn.BackgroundColor3=C.track
        minBtn.Text="-"; minBtn.TextColor3=C.text; minBtn.Font=Enum.Font.GothamBold; minBtn.TextSize=22; minBtn.Parent=bar
        corner(minBtn,8); stroke(minBtn,C.stroke,1)
        -- X fully closes the script (destroying the GUI fires gui.Destroying -> shutdown).
        closeBtn.MouseButton1Click:Connect(function() pcall(function() sg:Destroy() end) end)

        -- Content holds the tab bar + the pages (hidden together when minimized).
        local content=Instance.new("Frame")
        content.Name="Content"; content.Position=UDim2.fromOffset(0,46); content.Size=UDim2.new(1,0,1,-46)
        content.BackgroundTransparency=1; content.Parent=root

        local tabBar=Instance.new("ScrollingFrame")
        tabBar.Name="Tabs"; tabBar.Size=UDim2.new(1,0,0,36); tabBar.BackgroundTransparency=1; tabBar.BorderSizePixel=0
        tabBar.ScrollBarThickness=0; tabBar.ScrollingDirection=Enum.ScrollingDirection.X
        tabBar.CanvasSize=UDim2.new(0,0,0,0); tabBar.AutomaticCanvasSize=Enum.AutomaticSize.X; tabBar.Parent=content
        local tabLayout=Instance.new("UIListLayout"); tabLayout.FillDirection=Enum.FillDirection.Horizontal
        tabLayout.Padding=UDim.new(0,6); tabLayout.VerticalAlignment=Enum.VerticalAlignment.Center
        tabLayout.SortOrder=Enum.SortOrder.LayoutOrder; tabLayout.Parent=tabBar
        local tabPad=Instance.new("UIPadding"); tabPad.PaddingLeft=UDim.new(0,12); tabPad.PaddingRight=UDim.new(0,12); tabPad.Parent=tabBar

        local pages=Instance.new("Frame")
        pages.Name="Pages"; pages.Position=UDim2.fromOffset(0,40); pages.Size=UDim2.new(1,0,1,-40); pages.BackgroundTransparency=1; pages.Parent=content

        local dragging,dragStart,startPos=false,nil,nil
        bar.InputBegan:Connect(function(i)
            if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
                dragging=true; dragStart=i.Position; startPos=root.Position
                i.Changed:Connect(function() if i.UserInputState==Enum.UserInputState.End then dragging=false end end)
            end
        end)
        UIS.InputChanged:Connect(function(i)
            if dragging and root.Parent and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then
                local d=i.Position-dragStart
                root.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y)
            end
        end)
        local min=false
        minBtn.MouseButton1Click:Connect(function()
            min=not min; content.Visible=not min; wm.Visible=not min
            root.Size=min and UDim2.fromOffset(600,46) or UDim2.fromOffset(600,520)
            minBtn.Text=min and "+" or "-"
        end)
        -- Right Shift hides / shows the whole menu.
        UIS.InputBegan:Connect(function(i,gpe)
            if gpe then return end
            if i.KeyCode==Enum.KeyCode.RightShift then root.Visible=not root.Visible end
        end)

        local function row(parent,h)
            local f=Instance.new("Frame"); f.Size=UDim2.new(1,0,0,h or 52); f.BackgroundColor3=C.panel
            f.BackgroundTransparency=0.1; f.BorderSizePixel=0; f.Parent=parent; corner(f,10); stroke(f,C.accentDim,1); return f
        end

        local Window={Gui=sg}
        local tabButtons,tabCount={},0
        local function selectPage(page)
            for p,b in pairs(tabButtons) do
                p.Visible=(p==page)
                b.BackgroundColor3=(p==page) and C.accent or C.track
                b.TextColor3=(p==page) and Color3.fromRGB(18,10,14) or C.text
            end
        end

        local function makeTab(page)
        local T={}
        function T:AddToggle(o)
            local hasDesc=o.Desc~=nil
            local f=row(page,hasDesc and 62 or 52)
            local name=Instance.new("TextLabel"); name.BackgroundTransparency=1
            name.Position=UDim2.fromOffset(14,hasDesc and 9 or 0)
            name.Size=hasDesc and UDim2.new(1,-78,0,22) or UDim2.new(1,-78,1,0)
            name.Font=Enum.Font.GothamMedium; name.TextSize=15; name.TextColor3=C.text; name.TextWrapped=true
            name.TextXAlignment=Enum.TextXAlignment.Left; name.TextYAlignment=Enum.TextYAlignment.Center; name.Text=o.Name or ""; name.Parent=f
            if hasDesc then
                local d=Instance.new("TextLabel"); d.BackgroundTransparency=1; d.Position=UDim2.fromOffset(14,32); d.Size=UDim2.new(1,-78,0,18)
                d.Font=Enum.Font.Gotham; d.TextSize=12; d.TextColor3=C.sub; d.TextXAlignment=Enum.TextXAlignment.Left; d.Text=o.Desc; d.Parent=f
            end
            local sw=Instance.new("TextButton"); sw.Size=UDim2.fromOffset(50,26); sw.Position=UDim2.new(1,-62,0.5,-13)
            sw.AutoButtonColor=false; sw.Text=""; sw.BackgroundColor3=C.track; sw.Parent=f; corner(sw,13)
            local knob=Instance.new("Frame"); knob.Size=UDim2.fromOffset(20,20); knob.Position=UDim2.fromOffset(3,3)
            knob.BackgroundColor3=Color3.fromRGB(235,235,235); knob.BorderSizePixel=0; knob.Parent=sw; corner(knob,10)
            local state=o.Default==true
            local ctl={}
            local function render()
                local ti=TweenInfo.new(0.15,Enum.EasingStyle.Quad)
                TS:Create(sw,ti,{BackgroundColor3=state and C.accent or C.track}):Play()
                TS:Create(knob,ti,{Position=state and UDim2.fromOffset(27,3) or UDim2.fromOffset(3,3)}):Play()
            end
            function ctl:Get() return state end
            function ctl:Set(v,skip) state=v==true; render(); if not skip and o.Callback then o.Callback(state) end end
            sw.MouseButton1Click:Connect(function() ctl:Set(not state) end)
            render(); return ctl
        end

        function T:AddSlider(o)
            local f=row(page,58)
            local name=Instance.new("TextLabel"); name.BackgroundTransparency=1; name.Position=UDim2.fromOffset(14,8); name.Size=UDim2.new(1,-78,0,20)
            name.Font=Enum.Font.GothamMedium; name.TextSize=15; name.TextColor3=C.text; name.TextXAlignment=Enum.TextXAlignment.Left; name.Text=o.Name or ""; name.Parent=f
            local val=Instance.new("TextLabel"); val.BackgroundTransparency=1; val.Position=UDim2.new(1,-58,0,8); val.Size=UDim2.fromOffset(44,20)
            val.Font=Enum.Font.GothamBold; val.TextSize=15; val.TextColor3=C.accent; val.TextXAlignment=Enum.TextXAlignment.Right; val.Parent=f
            local track=Instance.new("Frame"); track.Position=UDim2.fromOffset(14,38); track.Size=UDim2.new(1,-28,0,8); track.BackgroundColor3=C.track; track.BorderSizePixel=0; track.Parent=f; corner(track,4)
            local fill=Instance.new("Frame"); fill.Size=UDim2.new(0,0,1,0); fill.BackgroundColor3=C.accent; fill.BorderSizePixel=0; fill.Parent=track; corner(fill,4)
            local lo,hi=o.Min or 0,o.Max or 100
            local value=math.clamp(o.Default or lo,lo,hi)
            local ctl={}
            local function render(fire)
                fill.Size=UDim2.new((value-lo)/(hi-lo),0,1,0); val.Text=tostring(math.floor(value))
                if fire and o.Callback then o.Callback(math.floor(value)) end
            end
            local function setX(px)
                local a=math.clamp((px-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
                value=lo+a*(hi-lo); render(true)
            end
            function ctl:Set(v,skip) value=math.clamp(v,lo,hi); render(not skip) end
            function ctl:Get() return math.floor(value) end
            local sliding=false
            track.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then sliding=true; setX(i.Position.X) end end)
            UIS.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then sliding=false end end)
            UIS.InputChanged:Connect(function(i) if sliding and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then setX(i.Position.X) end end)
            render(false); return ctl
        end

        function T:AddDropdown(o)
            local f=row(page,52)
            local name=Instance.new("TextLabel"); name.BackgroundTransparency=1; name.Position=UDim2.fromOffset(14,0); name.Size=UDim2.new(0.42,-14,1,0)
            name.Font=Enum.Font.GothamMedium; name.TextSize=15; name.TextColor3=C.text; name.TextXAlignment=Enum.TextXAlignment.Left; name.Text=o.Name or ""; name.Parent=f
            local btn=Instance.new("TextButton"); btn.Size=UDim2.new(0.58,-24,0,32); btn.Position=UDim2.new(0.42,10,0.5,-16) -- dropdown value
            btn.BackgroundColor3=C.track; btn.Font=Enum.Font.GothamMedium; btn.TextSize=14; btn.TextColor3=C.text; btn.AutoButtonColor=true; btn.Parent=f; corner(btn,8); stroke(btn,C.stroke,1)
            local value=o.Default or (o.Options and o.Options[1])
            local ctl={}
            function ctl:Get() return value end
            function ctl:Set(v,skip) value=v; btn.Text=(o.Display and o.Display(v) or tostring(v)).."  v"; if not skip and o.Callback then o.Callback(v) end end
            btn.MouseButton1Click:Connect(function()
                local old=root:FindFirstChild("DropPopup"); if old then old:Destroy(); return end
                local shade=Instance.new("TextButton"); shade.Name="DropPopup"; shade.Text=""; shade.BackgroundTransparency=1; shade.Size=UDim2.fromScale(1,1); shade.ZIndex=60; shade.Parent=root
                local panel=Instance.new("Frame"); panel.BackgroundColor3=C.panel; panel.BorderSizePixel=0; panel.ZIndex=61; panel.Parent=shade
                local rx=f.AbsolutePosition.X-root.AbsolutePosition.X
                local ry=f.AbsolutePosition.Y-root.AbsolutePosition.Y
                panel.Position=UDim2.fromOffset(rx+14,ry+f.AbsoluteSize.Y+2)
                panel.Size=UDim2.fromOffset(f.AbsoluteSize.X-28,math.min(#(o.Options or {}),5)*34+6)
                corner(panel,8); stroke(panel,C.stroke,1)
                local sc=Instance.new("ScrollingFrame"); sc.BackgroundTransparency=1; sc.BorderSizePixel=0; sc.Size=UDim2.fromScale(1,1); sc.ScrollBarThickness=3; sc.ScrollBarImageColor3=C.accent; sc.CanvasSize=UDim2.new(0,0,0,0); sc.AutomaticCanvasSize=Enum.AutomaticSize.Y; sc.ZIndex=62; sc.Parent=panel
                local ll=Instance.new("UIListLayout"); ll.Padding=UDim.new(0,2); ll.Parent=sc
                local pd=Instance.new("UIPadding"); pd.PaddingTop=UDim.new(0,3); pd.PaddingLeft=UDim.new(0,3); pd.PaddingRight=UDim.new(0,3); pd.Parent=sc
                for _,opt in ipairs(o.Options or {}) do
                    local ob=Instance.new("TextButton"); ob.Size=UDim2.new(1,-6,0,30); ob.BackgroundColor3=(opt==value) and C.accentDim or C.track
                    ob.Text=(o.Display and o.Display(opt) or tostring(opt)); ob.TextColor3=C.text; ob.Font=Enum.Font.GothamMedium; ob.TextSize=14; ob.ZIndex=63; ob.Parent=sc; corner(ob,6)
                    ob.MouseButton1Click:Connect(function() ctl:Set(opt); shade:Destroy() end)
                end
                shade.MouseButton1Click:Connect(function() shade:Destroy() end)
            end)
            ctl:Set(value,true); return ctl
        end

        function T:AddKeybind(o)
            local f=row(page,52)
            local name=Instance.new("TextLabel"); name.BackgroundTransparency=1; name.Position=UDim2.fromOffset(14,0); name.Size=UDim2.new(1,-120,1,0)
            name.Font=Enum.Font.GothamMedium; name.TextSize=15; name.TextColor3=C.text; name.TextXAlignment=Enum.TextXAlignment.Left; name.Text=o.Name or ""; name.Parent=f
            local btn=Instance.new("TextButton"); btn.Size=UDim2.fromOffset(86,30); btn.Position=UDim2.new(1,-100,0.5,-15)
            btn.BackgroundColor3=C.track; btn.Font=Enum.Font.GothamBold; btn.TextSize=15; btn.TextColor3=C.accent; btn.AutoButtonColor=true; btn.Parent=f; corner(btn,8); stroke(btn,C.stroke,1)
            local key=o.Default or "F"; btn.Text=key
            local listening=false
            btn.MouseButton1Click:Connect(function() listening=true; btn.Text="..." end)
            UIS.InputBegan:Connect(function(i)
                if listening and i.UserInputType==Enum.UserInputType.Keyboard then
                    listening=false; key=i.KeyCode.Name; btn.Text=key; if o.Callback then o.Callback(key) end
                end
            end)
            local ctl={}
            function ctl:Get() return key end
            function ctl:Set(v) key=v; btn.Text=tostring(v) end
            return ctl
        end

        function T:AddLabel(text)
            local f=row(page,0); f.Size=UDim2.new(1,0,0,0); f.AutomaticSize=Enum.AutomaticSize.Y; f.BackgroundTransparency=0.4
            local lbl=Instance.new("TextLabel"); lbl.BackgroundTransparency=1; lbl.Position=UDim2.fromOffset(12,0); lbl.Size=UDim2.new(1,-24,0,0)
            lbl.AutomaticSize=Enum.AutomaticSize.Y; lbl.Font=Enum.Font.Gotham; lbl.TextSize=13; lbl.TextColor3=C.sub
            lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.TextWrapped=true; lbl.Text=tostring(text or ""); lbl.Parent=f
            local p=Instance.new("UIPadding"); p.PaddingTop=UDim.new(0,8); p.PaddingBottom=UDim.new(0,8); p.Parent=f
            local ctl={}; function ctl:Set(t) lbl.Text=tostring(t) end; return ctl
        end

        function T:AddButton(o)
            local f=row(page,44); f.BackgroundColor3=C.accentDim
            local btn=Instance.new("TextButton"); btn.BackgroundTransparency=1; btn.Size=UDim2.fromScale(1,1); btn.Text=o.Name or ""
            btn.Font=Enum.Font.GothamBold; btn.TextSize=15; btn.TextColor3=C.text; btn.Parent=f
            btn.MouseButton1Click:Connect(function() if o.Callback then o.Callback() end end)
            local ctl={}; function ctl:Set() end; function ctl:SetText(t) btn.Text=tostring(t) end; return ctl
        end
        return T
        end

        function Window:CreateTab(name)
            local page=Instance.new("ScrollingFrame")
            page.Name=tostring(name or "Tab"); page.Size=UDim2.fromScale(1,1); page.BackgroundTransparency=1; page.BorderSizePixel=0
            page.ScrollBarThickness=3; page.ScrollBarImageColor3=C.accent; page.CanvasSize=UDim2.new(0,0,0,0)
            page.AutomaticCanvasSize=Enum.AutomaticSize.Y; page.Visible=false; page.Parent=pages
            local pl=Instance.new("UIListLayout"); pl.Padding=UDim.new(0,9); pl.SortOrder=Enum.SortOrder.LayoutOrder; pl.Parent=page
            local pp=Instance.new("UIPadding"); pp.PaddingLeft=UDim.new(0,12); pp.PaddingRight=UDim.new(0,12); pp.PaddingTop=UDim.new(0,10); pp.PaddingBottom=UDim.new(0,12); pp.Parent=page
            local btn=Instance.new("TextButton"); btn.AutomaticSize=Enum.AutomaticSize.X; btn.Size=UDim2.new(0,0,0,28)
            btn.BackgroundColor3=C.track; btn.TextColor3=C.text; btn.Font=Enum.Font.GothamMedium; btn.TextSize=14; btn.Text=tostring(name or "Tab"); btn.AutoButtonColor=false; btn.Parent=tabBar
            corner(btn,8); stroke(btn,C.accentDim,1)
            local bp=Instance.new("UIPadding"); bp.PaddingLeft=UDim.new(0,14); bp.PaddingRight=UDim.new(0,14); bp.Parent=btn
            tabButtons[page]=btn
            btn.MouseButton1Click:Connect(function() selectPage(page) end)
            tabCount=tabCount+1
            if tabCount==1 then selectPage(page) end
            return makeTab(page)
        end

        local nh=Instance.new("Frame"); nh.AnchorPoint=Vector2.new(1,1); nh.Position=UDim2.new(1,-12,1,-12); nh.Size=UDim2.fromOffset(300,420); nh.BackgroundTransparency=1; nh.Parent=sg
        local nl=Instance.new("UIListLayout"); nl.Padding=UDim.new(0,8); nl.VerticalAlignment=Enum.VerticalAlignment.Bottom; nl.HorizontalAlignment=Enum.HorizontalAlignment.Right; nl.Parent=nh
        function Window:Notify(o)
            local card=Instance.new("Frame"); card.Size=UDim2.new(1,0,0,0); card.AutomaticSize=Enum.AutomaticSize.Y; card.BackgroundColor3=C.panel; card.BorderSizePixel=0; card.Parent=nh
            corner(card,8); stroke(card,C.stroke,1)
            local p=Instance.new("UIPadding"); p.PaddingTop=UDim.new(0,10); p.PaddingBottom=UDim.new(0,10); p.PaddingLeft=UDim.new(0,10); p.PaddingRight=UDim.new(0,10); p.Parent=card
            local l=Instance.new("UIListLayout"); l.Padding=UDim.new(0,2); l.Parent=card
            local t=Instance.new("TextLabel"); t.BackgroundTransparency=1; t.Size=UDim2.new(1,0,0,18); t.Font=Enum.Font.GothamBold; t.TextSize=14; t.TextColor3=C.accent; t.TextXAlignment=Enum.TextXAlignment.Left; t.Text=(o and o.Title) or "Gaara"; t.Parent=card
            local b=Instance.new("TextLabel"); b.BackgroundTransparency=1; b.Size=UDim2.new(1,0,0,0); b.AutomaticSize=Enum.AutomaticSize.Y; b.Font=Enum.Font.Gotham; b.TextSize=13; b.TextColor3=C.text; b.TextWrapped=true; b.TextXAlignment=Enum.TextXAlignment.Left; b.Text=(o and o.Text) or ""; b.Parent=card
            task.delay((o and o.Duration) or 4,function() pcall(function() card:Destroy() end) end)
        end

        return Window
    end
    return lib
end
local Daley=buildUI()
local Window=Daley:CreateWindow({Name="TurboFist"})
local gui=Window.Gui
-- Folders (tabs), created in display order.
local tabAutofarm=Window:CreateTab("Autofarm")
local tabRaid=Window:CreateTab("Autoraid")
local tabAim=Window:CreateTab("Aim")
local tabMove=Window:CreateTab("Movement")
local tabReco=Window:CreateTab("No recoil")
local tabs=setmetatable({
    ["Autofarm"]=tabAutofarm, ["Combat"]=tabAutofarm, ["Lobby Loop"]=tabAutofarm, ["Rounds"]=tabAutofarm,
    ["Autoraid"]=tabRaid, ["Aim"]=tabAim, ["Movement"]=tabMove, ["No recoil"]=tabReco,
},{__index=function() return tabAutofarm end})
local controls={}
local function toggle(page,key,name,desc)
    local initial=enabled[key]==true
    controls[key]=tabs[page]:AddToggle({Name=name,Desc=desc,Flag=key,Default=initial,Callback=function(v) enabled[key]=v; save() end})
    enabled[key]=initial
    if controls[key]:Get()~=initial then controls[key]:Set(initial,true) end
end
local function setToggle(key,v) enabled[key]=v; if controls[key] then controls[key]:Set(v,true) end; save() end
local function on(key) return uiReady and enabled[key]==true end
-- A raid is actually in progress (its own game mode).
local function raidActive() return workspace:GetAttribute("RaidZustand")=="Kampf" end
-- Raid autofarm is active only while a raid is in progress.
local function raidFarming() return on("raidfarm") and raidActive() end
local function active(key)
    return on(key) or (on("loop") and (key=="farm" or key=="shoot" or key=="equip" or key=="gong"))
        or (on("farm") and (key=="shoot" or key=="equip"))
        or (on("raidaim") and raidActive() and (key=="shoot" or key=="equip"))
end
-- The flying hover-farm pipeline engages for normal farming AND raid farming.
local function farmEngaged() return active("farm") end
local function slider(page,key,name,min,max)
    tabs[page]:AddSlider({Name=name,Min=min,Max=max,Default=config[key],Flag=key,Callback=function(v) config[key]=v; if key=="level" then pendingWorld,pendingLevel=nil,nil end; save() end})
end
local function drop(page,key,name,options)
    tabs[page]:AddDropdown({Name=name,Options=options,Default=config[key],Flag=key,Display=(key=="world") and worldLabel or nil,Callback=function(v) config[key]=v; if key=="world" then pendingWorld,pendingLevel=nil,nil end; save() end})
end
local function info(page,text) return tabs[page]:AddLabel(text) end
local function button(page,text,fn) return tabs[page]:AddButton({Name=text,Callback=fn}) end
local status
local function notify(t) Window:Notify({Title="S0ftKillz",Text=t,Duration=4}) end
local function invoke(folder,name,...)
    local r=remote(folder,name)
    if not r or not r:IsA("RemoteFunction") then return nil end
    local ok,result=pcall(r.InvokeServer,r,...)
    if ok then return result end
end
local function fire(folder,name,...)
    local r=remote(folder,name)
    if r and r:IsA("RemoteEvent") then return pcall(r.FireServer,r,...) end
    return false
end
local function inGame() return not menuVisible() and (workspace:GetAttribute("Ingame")==true or workspace:GetAttribute("RaidZustand")=="Kampf") end
local function character()
    local ch=me.Character; local h=ch and ch:FindFirstChildOfClass("Humanoid")
    if h and h.Health>0 then return ch,h end
end
local function isWeapon(v)
    return v:IsA("Tool") and (type(v:GetAttribute("WeaponId"))=="string" or v:GetAttribute("_ammo")~=nil)
end
local function weapon()
    local ch=character()
    if not ch then return nil end
    for _,v in ipairs(ch:GetChildren()) do if isWeapon(v) then return v end end
end
local held
local function release()
    if held then pcall(held.Deactivate,held); held=nil end
end
local function rootPart()
    local ch,h=character()
    return ch and ch:FindFirstChild("HumanoidRootPart"),h,ch
end
local function valid(p)
    local z=p and p.Parent
    local h=z and z:FindFirstChildOfClass("Humanoid")
    return h and h.Health>0 and z:GetAttribute("Unverwundbar")~=true and z:IsDescendantOf(workspace)
end
local castGameRays,weaponConfig
local function combatModules()
    if not castGameRays then
        local blaster=RS:FindFirstChild("Blaster")
        local utility=blaster and blaster:FindFirstChild("Utility")
        local module=utility and utility:FindFirstChild("castRays")
        if module then local ok,v=pcall(require,module); if ok and type(v)=="function" then castGameRays=v end end
    end
    if not weaponConfig then
        local modules=RS:FindFirstChild("GameModules")
        local module=modules and modules:FindFirstChild("WeaponConfig")
        if module then local ok,v=pcall(require,module); if ok and type(v)=="table" then weaponConfig=v end end
    end
end
local function weaponNumber(tool,key,attr,fallback)
    if tool and weaponConfig and type(weaponConfig.Get)=="function" then
        local ok,v=pcall(weaponConfig.Get,tool,key,attr)
        if ok and type(v)=="number" and v>0 then return v end
    end
    local v=tool and tool:GetAttribute(attr)
    return type(v)=="number" and v>0 and v or fallback
end
local function shotParams()
    local rp=RaycastParams.new(); rp.FilterType=Enum.RaycastFilterType.Exclude; rp.IgnoreWater=true
    local excluded=Tags:GetTagged("RayExclude")
    for _,pl in ipairs(Players:GetPlayers()) do if pl.Character then table.insert(excluded,pl.Character) end end
    rp.FilterDescendantsInstances=excluded
    if me.Team and not me.Neutral then pcall(function() rp.CollisionGroup=me.Team.Name end) end
    return rp
end
local function shotHits(origin,p,tool)
    if not valid(p) then return false end
    local delta=p.Position-origin
    local range=weaponNumber(tool,"Range","range",350)
    if delta.Magnitude<.2 or delta.Magnitude>range then return false end
    local radius=weaponNumber(tool,"RayRadius","rayRadius",.4)
    if castGameRays then
        local ok,r=pcall(castGameRays,me,origin,{delta.Unit*math.min(range,delta.Magnitude+2)},radius)
        if ok and type(r)=="table" then
            local hit=r[1]
            return hit~=nil and hit.taggedHumanoid==p.Parent:FindFirstChildOfClass("Humanoid")
        end
    end
    local hit=workspace:Raycast(origin,delta.Unit*math.min(range,delta.Magnitude+2),shotParams())
    return hit~=nil and hit.Instance:IsDescendantOf(p.Parent)
end
local function aimPart(z,origin,tool)
    if not z then return nil end
    for _,name in ipairs({"Head","UpperTorso","Torso","HumanoidRootPart","LowerTorso"}) do
        local p=z:FindFirstChild(name)
        if p and p:IsA("BasePart") and shotHits(origin,p,tool) then return p end
    end
    local p=z.PrimaryPart
    if p and shotHits(origin,p,tool) then return p end
end
local function visible(p)
    local cam=workspace.CurrentCamera
    return cam~=nil and shotHits(cam.CFrame.Position,p,weapon())
end
-- Normal enemies: the regular wave zombies in workspace.Zombies. (Raid bosses live in
-- workspace.RaidKampf and are handled separately by the raid aim feature below.)
local function zombieList(root)
    local folder=workspace:FindFirstChild("Zombies")
    local list={}
    if not (folder and root) then return list end
    for _,z in ipairs(folder:GetChildren()) do
        if z:IsA("Model") then
            local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head")
            if p and p:IsA("BasePart") and valid(p) then table.insert(list,{part=p,distance=(p.Position-root.Position).Magnitude}) end
        end
    end
    table.sort(list,function(a,b) return a.distance<b.distance end)
    return list
end
-- Raid enemies: everything alive in workspace.RaidKampf (boss + its RaidDiener minions),
-- so the raid autofarm can clear the whole raid, not just the boss.
local function raidList(root)
    local folder=workspace:FindFirstChild("RaidKampf")
    local list={}
    if not (folder and root) then return list end
    for _,z in ipairs(folder:GetChildren()) do
        if z:IsA("Model") then
            local hum=z:FindFirstChildOfClass("Humanoid")
            local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head")
            if hum and hum.Health>0 and p and p:IsA("BasePart") and valid(p) then
                table.insert(list,{part=p,distance=(p.Position-root.Position).Magnitude})
            end
        end
    end
    table.sort(list,function(a,b) return a.distance<b.distance end)
    return list
end
-- Raid boss only (models in RaidKampf whose name contains "Boss"; minions excluded).
local function raidBossList(root)
    local folder=workspace:FindFirstChild("RaidKampf")
    local list={}
    if not (folder and root) then return list end
    for _,z in ipairs(folder:GetChildren()) do
        if z:IsA("Model") and string.find(string.lower(z.Name),"boss",1,true) then
            local hum=z:FindFirstChildOfClass("Humanoid")
            local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head")
            if hum and hum.Health>0 and p and p:IsA("BasePart") and valid(p) then
                table.insert(list,{part=p,distance=(p.Position-root.Position).Magnitude})
            end
        end
    end
    table.sort(list,function(a,b) return a.distance<b.distance end)
    return list
end
local function target(requireVisible)
    local root=rootPart(); local cam=workspace.CurrentCamera; local tool=weapon()
    for _,entry in ipairs(zombieList(root)) do
        if not requireVisible then return entry.part end
        if cam then local p=aimPart(entry.part.Parent,cam.CFrame.Position,tool); if p then return p end end
    end
end
-- Geometric aim part (no line-of-sight / shot check). Used as a fallback for the
-- visible aim lock so it still snaps to enemies whose custom rig or collision makes
-- the strict shot test fail - notably raid bosses. Aim lock only points the camera,
-- so it does not need a verified shot the way silent aim / auto-shoot do.
local function aimPartLoose(z)
    if not z then return nil end
    for _,name in ipairs({"Head","UpperTorso","Torso","HumanoidRootPart","LowerTorso"}) do
        local p=z:FindFirstChild(name)
        if p and p:IsA("BasePart") and valid(p) then return p end
    end
    return z.PrimaryPart
end
local function targetLoose()
    local root=rootPart(); if not root then return nil end
    local list=zombieList(root)
    if list[1] then return aimPartLoose(list[1].part.Parent) end
    return nil
end
-- Raid aim: target ONLY the raid boss. Boss models live in workspace.RaidKampf; the boss
-- is the model whose name contains "Boss" (its minions are named "RaidDiener" and are
-- deliberately ignored). Uses the strict shot part if available, else a geometric lock.
local function raidBossTarget()
    local root=rootPart(); if not root then return nil end
    local list=raidBossList(root)
    if not list[1] then return nil end
    local best=list[1].part.Parent
    local cam=workspace.CurrentCamera; local tool=weapon()
    if cam then local p=aimPart(best,cam.CFrame.Position,tool); if p then return p end end
    return aimPartLoose(best)
end
local chosen,locked,farmGoal=nil,nil,nil
local lastPlan=0
local rejectedPos,rejectedUntil=nil,0
local function positionAllowed(pos)
    return not rejectedPos or os.clock()>=rejectedUntil or (pos-rejectedPos).Magnitude>5
end
local function clearAt(pos,root,ch)
    local op=OverlapParams.new(); op.FilterType=Enum.RaycastFilterType.Exclude
    op.FilterDescendantsInstances={ch}; op.RespectCanCollide=true; op.MaxParts=1
    local size=Vector3.new(math.max(root.Size.X+1.5,3.5),math.max(root.Size.Y+3,5.5),math.max(root.Size.Z+1.5,3.5))
    return #workspace:GetPartBoundsInBox(CFrame.new(pos),size,op)==0
end
local function planFor(p,root,ch,tool)
    if not valid(p) then return nil end
    local base=p.Position
    local height=math.clamp(config.height,10,70)
    local head=ch:FindFirstChild("Head")
    local eyeOffset=head and math.clamp(head.Position.Y-root.Position.Y,1,4) or 2
    local cam=workspace.CurrentCamera
    if cam then
        local actual=cam.CFrame.Position-root.Position
        if actual.Magnitude<6 then eyeOffset=math.clamp(actual.Y,.5,5) end
    end
    local near=Vector3.new(root.Position.X-base.X,0,root.Position.Z-base.Z)
    local start=near.Magnitude>1 and math.atan2(near.Z,near.X) or 0
    if farmGoal and locked==p and (farmGoal-base).Magnitude<height+28 and positionAllowed(farmGoal) and clearAt(farmGoal,root,ch) then
        local part=aimPart(p.Parent,farmGoal+Vector3.new(0,eyeOffset,0),tool)
        if part then return farmGoal,part end
    end
    for _,rise in ipairs({0,8,16}) do
        for _,radius in ipairs({8,16}) do
            for i=0,7 do
                local angle=start+i*math.pi/4
                local pos=base+Vector3.new(math.cos(angle)*radius,height+rise,math.sin(angle)*radius)
                if positionAllowed(pos) and clearAt(pos,root,ch) then
                    local part=aimPart(p.Parent,pos+Vector3.new(0,eyeOffset,0),tool)
                    if part then return pos,part end
                end
            end
        end
    end
end
local function selectFarm(root,ch,tool)
    local candidates=zombieList(root)
    if valid(locked) then
        local pos,p=planFor(locked,root,ch,tool)
        if pos then return locked,pos,p end
    end
    for i=1,math.min(#candidates,4) do
        local enemy=candidates[i].part
        if enemy~=locked then
            local pos,p=planFor(enemy,root,ch,tool)
            if pos then return enemy,pos,p end
        end
    end
    return nil,nil,nil
end
local flightPart,flightAttachment,flightVelocity=nil,nil,nil
local hoverY=nil
local speedHumanoid,speedOriginal=nil,nil
local function clearFlight()
    if flightVelocity then flightVelocity:Destroy() end
    if flightAttachment then flightAttachment:Destroy() end
    flightPart,flightAttachment,flightVelocity=nil,nil,nil
    hoverY=nil
end
local function restoreSpeed()
    if speedHumanoid and speedHumanoid.Parent and speedOriginal then speedHumanoid.WalkSpeed=speedOriginal end
    speedHumanoid,speedOriginal=nil,nil
end
local function velocity(root,v)
    if flightPart~=root or not flightVelocity or not flightVelocity.Parent then
        clearFlight(); flightPart=root
        flightAttachment=Instance.new("Attachment"); flightAttachment.Name=ID; flightAttachment.Parent=root
        flightVelocity=Instance.new("LinearVelocity"); flightVelocity.Name=ID; flightVelocity.Attachment0=flightAttachment
        flightVelocity.RelativeTo=Enum.ActuatorRelativeTo.World; flightVelocity.MaxForce=math.huge; flightVelocity.Parent=root
    end
    flightVelocity.VectorVelocity=v
end
local function movementTick()
    local root,h=rootPart()
    if not root then clearFlight(); restoreSpeed(); return end
    local playMenu=pg:FindFirstChild("PlayMenue")
    if not inGame() and playMenu and playMenu:IsA("ScreenGui") and playMenu.Enabled then
        if flightPart then clearFlight() end
        return
    end
    if on("speedMode") then
        if speedHumanoid~=h then restoreSpeed(); speedHumanoid=h; speedOriginal=h.WalkSpeed end
        h.WalkSpeed=config.speed
    elseif speedHumanoid then restoreSpeed() end
    if farmEngaged() and inGame() and not endState and valid(locked) and farmGoal then
        local pos=farmGoal
        local flat=Vector3.new(locked.Position.X,pos.Y,locked.Position.Z)
        if (root.Position-pos).Magnitude>2 then
            if not clearAt(pos,root,root.Parent) then rejectedPos,rejectedUntil=pos,os.clock()+5; farmGoal=nil; locked=nil; chosen=nil; clearFlight(); return end
            root.CFrame=(flat-pos).Magnitude>.1 and CFrame.lookAt(pos,flat) or CFrame.new(pos)
            root.AssemblyLinearVelocity=Vector3.zero
        end
        velocity(root,Vector3.zero)
        root.AssemblyAngularVelocity=Vector3.zero
        return
    end
    if farmEngaged() and inGame() then
        if flightPart then clearFlight() end
        return
    end
    if on("loop") and not inGame() then
        if flightPart then clearFlight() end
        return
    end
    if on("fly") then
        local cam=workspace.CurrentCamera
        local move=h.MoveDirection
        local down=UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.LeftControl)
        local y=(UIS:IsKeyDown(Enum.KeyCode.Space) and 1 or 0)-(down and 1 or 0)
        if cam then velocity(root,Vector3.new(move.X,y,move.Z)*config.flySpeed) end
        return
    end
    if on("hover") then
        if flightPart~=root then clearFlight() end
        local y=hoverY or root.Position.Y
        velocity(root,Vector3.new(h.MoveDirection.X*h.WalkSpeed,math.clamp((y-root.Position.Y)*8,-35,35),h.MoveDirection.Z*h.WalkSpeed)); hoverY=y
        return
    end
    if flightPart then clearFlight() end
end
local renderName=ID.."_Aim"
Run:UnbindFromRenderStep(renderName)
Run:BindToRenderStep(renderName,Enum.RenderPriority.Last.Value-1,function(dt)
    if not alive or not inGame() or not (on("aim") or on("raidaim") or active("farm") or active("shoot")) or not valid(chosen) then return end
    local cam=workspace.CurrentCamera
    if cam and (cam.CFrame.Position-chosen.Position).Magnitude>.1 then
        cam.CFrame=CFrame.lookAt(cam.CFrame.Position,chosen.Position)
    end
end)
-- No recoil (manual): same idea as the external Reco tool — while the fire button is
-- held, pull the view down a few pixels on a timer so the recoil kick is cancelled.
-- Primary path uses the executor's relative mouse move (mousemoverel, like Reco's
-- SendInput). If the executor has no such function, it falls back to tilting the
-- camera down directly so it still works. Does NOT auto-shoot.
local mouseMove=(type(mousemoverel)=="function" and mousemoverel)
    or (syn and syn.mousemoverel) or (Input and Input.mousemoverel) or nil
task.spawn(function()
    while alive do
        if on("norecoil") and not menuVisible()
           and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
           and not UIS:GetFocusedTextBox() then
            local px=math.max(1,math.floor(tonumber(config.nrPixels) or 3))
            if type(mouseMove)=="function" then
                pcall(mouseMove,0,px)
            else
                local cam=workspace.CurrentCamera
                if cam then pcall(function() cam.CFrame=cam.CFrame*CFrame.Angles(-px*0.0016,0,0) end) end
            end
            task.wait(math.max(1,tonumber(config.nrTiming) or 15)/1000)
        else
            task.wait(0.03)
        end
    end
end)
local silentAvailable=false
local originalShoot=nil
local controller=nil
pcall(function()
    controller=require(RS:WaitForChild("Blaster",5):WaitForChild("Scripts",5):WaitForChild("BlasterController",5))
    if type(controller.shoot)~="function" then return end
    originalShoot=controller.shoot
    controller.shoot=function(self,...)
        local cam=workspace.CurrentCamera
        -- Silent aim (unchanged): redirect to the target, fire, restore the camera.
        if alive and on("silent") and inGame() then
            local t=valid(chosen) and chosen or target(true)
            if cam and t and visible(t) then
                local cf=cam.CFrame
                cam.CFrame=CFrame.lookAt(cf.Position,t.Position)
                local results=table.pack(pcall(originalShoot,self,...))
                if cam.Parent then cam.CFrame=cf end
                if not results[1] then error(results[2],0) end
                return table.unpack(results,2,results.n)
            end
        end
        return originalShoot(self,...)
    end
    silentAvailable=true
end)
local combatStatus={Set=function() end}
-- ===== Autofarm folder =====
-- One-tap quick farm: flips Full gameplay loop + Auto retry + Auto wave together.
local quickBtn
local function quickText(v) return v and "Quick farm: ON  (tap to stop)" or "Quick farm: OFF  (tap to start)" end
local function setQuick(v)
    setToggle("loop",v); setToggle("retry",v); setToggle("autowave",v)
    if quickBtn then quickBtn:SetText(quickText(v)) end
end
quickBtn=button("Autofarm","Quick farm: OFF  (tap to start)",function()
    setQuick(not (enabled.loop==true and enabled.retry==true and enabled.autowave==true))
end)
controls.quickKey=tabAutofarm:AddKeybind({Name="Quick farm toggle key",Default=config.quickKey or "T",Callback=function(k) config.quickKey=k; save() end})
config.quickKey=controls.quickKey:Get()
-- Controlled by the Quick farm key (T), shown directly under it:
toggle("Autofarm","loop","Full gameplay loop (teleport + hover autofarm)")
toggle("Autofarm","retry","Auto retry on defeat")
toggle("Autofarm","autowave","Auto wave (spam G)")
slider("Autofarm","height","Hover height",10,70)
-- World settings
info("Autofarm","—  World settings  —")
drop("Autofarm","world","Starting world",{"Welt1","Welt2","Welt3","Welt4","Welt5","Welt6","Welt7","Welt8"})
slider("Autofarm","level","Starting stage",1,10)
drop("Autofarm","difficulty","Difficulty",{"Normal","Hard","Nightmare"})
drop("Autofarm","cycle","After winning",{"Same stage","Next stage","Progress through worlds"})
local progressLabel=info("Autofarm","Progress target: "..worldLabel(config.world).." / Stage "..tostring(config.level))
drop("Autofarm","finish","Transition",{"Return to lobby","Direct replay / next"})
toggle("Autofarm","autoExecute","Auto execute + restore configs")
autoExecLabel=info("Autofarm",type(queueTeleport)=="function" and (continued and "Auto execute | settings resumed" or "Optional | enable to resume after server teleport") or "Auto execute unavailable: executor has no teleport queue")
-- Defeat / victory / lobby
info("Autofarm","—  Defeat / victory / lobby  —")
toggle("Autofarm","lobby","Auto return to lobby")
toggle("Autofarm","replay","Auto replay on victory")
button("Autofarm","Remember lobby entrance position",function()
    if inGame() then notify("Use this at the lobby entrance only."); return end
    local root=rootPart(); if not root then return end
    local p=root.Position; config.lobbyPoint={p.X,p.Y,p.Z}; save(); notify("Lobby entrance saved.")
end)
button("Autofarm","Clear saved lobby entrance",function() config.lobbyPoint=nil; save() end)
status=info("Autofarm",continued and "Resuming your selected settings..." or "Idle | choose settings, then enable Full gameplay loop")
-- ===== Autoraid folder =====
toggle("Autoraid","raidaim","Raid auto lock + shoot (boss only)")
toggle("Autoraid","raidfarm","Auto raid replay (Play Again on boss death)")
info("Autoraid","Locks and shoots the raid boss, then presses Play Again when it dies. Enter the raid yourself.")
-- ===== Aim folder =====
toggle("Aim","aim","Visible aim lock")
toggle("Aim","silent","Silent aim (normal shot redirect)")
info("Aim",silentAvailable and "Shot redirect available; server checks still apply." or "Shot redirect unavailable in this client; use aim lock.")
-- ===== Movement folder =====
toggle("Movement","fly","Fly mode + no clip","WASD / joystick to move, Space up, Shift down. Flies through walls.")
slider("Movement","flySpeed","Fly speed",15,120)
controls.flyKey=tabMove:AddKeybind({Name="Fly toggle key",Default=config.flyKey or "F",Callback=function(k) config.flyKey=k; save() end})
config.flyKey=controls.flyKey:Get()
-- ===== No recoil folder =====
toggle("No recoil","norecoil","No recoil (manual shooting)")
slider("No recoil","nrPixels","No-recoil strength (px down)",1,30)
slider("No recoil","nrTiming","No-recoil step timing (ms)",1,60)
local statWave,statGate,statEnemies,statGold,statBoss,statRaid,statPower
local function stub() return {Set=function() end} end
statWave,statGate,statEnemies,statGold,statBoss,statRaid,statPower=stub(),stub(),stub(),stub(),stub(),stub(),stub()
connect(UIS.InputBegan,function(input,gpe)
    if gpe then return end
    if input.UserInputType~=Enum.UserInputType.Keyboard then return end
    local k=input.KeyCode.Name
    if k==(config.flyKey or "F") then
        setToggle("fly",enabled.fly~=true)
    elseif k==(config.quickKey or "T") then
        setQuick(not (enabled.loop==true and enabled.retry==true and enabled.autowave==true))
    end
end)
listen("PlayMenue","Hinweis",function(message)
    if on("loop") or on("start") then notify(tostring(message)) end
    if waitingAction then waitingAction.retryAfter=os.clock()+5 end
end)
listen("Runde","Ende",function(event,data)
    if event=="Start" and type(data)=="table" and not menuVisible() then endState=data; voted=false; endAt=os.clock(); lastVoteAt=0; waitingAction=nil; lobbyReadyAt=nil; menuState=nil
    elseif event=="Schliessen" then endState=nil; voted=false; waitingAction=nil; lobbyReadyAt=nil end
end)
local function isGuiVisible(obj)
    local node=obj
    while node and node~=pg do
        if node:IsA("LayerCollector") then
            if not node.Enabled then return false end
        elseif node:IsA("GuiObject") then
            if not node.Visible then return false end
        end
        node=node.Parent
    end
    return true
end
local function clickButton(btn)
    if type(firesignal)=="function" then
        for _,sig in ipairs({"Activated","MouseButton1Click","MouseButton1Down","MouseButton1Up"}) do
            local ok,s=pcall(function() return btn[sig] end)
            if ok and s then pcall(firesignal,s) end
        end
    end
    if type(btn.Activate)=="function" then pcall(btn.Activate,btn) end
end
local lastSkipAt=0
local function skipAllTick()
    if not (on("loop") or on("lobby") or on("retry") or on("next") or on("replay")) then return end
    if os.clock()-lastSkipAt<0.5 then return end
    for _,inst in ipairs(pg:GetDescendants()) do
        if inst:IsA("GuiButton") and inst~=gui and not inst:IsDescendantOf(gui) and isGuiVisible(inst) then
            local match=string.lower(inst.Name):find("skip all",1,true)~=nil
            if not match and (inst:IsA("TextButton")) and string.lower(inst.Text):find("skip all",1,true) then
                match=true
            end
            if not match then
                for _,child in ipairs(inst:GetDescendants()) do
                    if child:IsA("TextLabel") and child.Visible and string.lower(child.Text):find("skip all",1,true) then
                        match=true; break
                    end
                end
            end
            if match then
                lastSkipAt=os.clock()
                clickButton(inst)
                return
            end
        end
    end
end
local function roundLocation(d)
    local n=tonumber(d.WeltNummer)
    local w=n and n>=1 and n<=8 and n%1==0 and ("Welt"..n) or lastSelectedWorld or config.world
    local l=tonumber(d.Level) or lastSelectedLevel or config.level
    return w,math.clamp(math.floor(l),1,10)
end
local function finishRound()
    if not endState or voted or os.clock()-endAt<8 then return end
    local results=pg:FindFirstChild("RundenEnde")
    if not results or not results.Enabled then return end
    local lobbyButton=results:FindFirstChild("Lobby",true)
    if not lobbyButton or not lobbyButton:IsA("GuiButton") then return end
    local node=lobbyButton
    while node and node~=results do
        if node:IsA("GuiObject") and not node.Visible then return end
        node=node.Parent
    end
    local d=endState
    local vote=nil
    local stopAtEnd=false
    if on("loop") then
        local w,l=roundLocation(d)
        local worldNumber=tonumber(w:match("^Welt(%d+)$"))
        local progressing=config.cycle~="Same stage"
        local crossWorld=config.cycle=="Progress through worlds"
        pendingWorld,pendingLevel=w,l
        if d.Gewonnen and progressing and not d.Endless and not d.Tutorial then
            if l<10 then
                pendingLevel=l+1
            elseif crossWorld and worldNumber and worldNumber<8 then
                pendingWorld,pendingLevel="Welt"..(worldNumber+1),1
            elseif crossWorld and worldNumber==8 then
                stopAtEnd=true
            end
        end
        local changedWorld=pendingWorld~=w
        local changedLevel=pendingLevel~=l
        if d.NurLobby or config.finish=="Return to lobby" or changedWorld or stopAtEnd then
            vote="Lobby"
        elseif d.Gewonnen and changedLevel and d.NaechstesLevel then
            vote="Next"
        elseif d.Gewonnen and changedLevel then
            vote="Lobby"
        else
            vote="Replay"
        end
        config.world,config.level=pendingWorld,pendingLevel
        progressLabel:Set("Progress target: "..worldLabel(config.world).." / Stage "..tostring(config.level))
        if stopAtEnd then
            progressLabel:Set("All 8 worlds completed | returning to lobby")
            setToggle("loop",false)
            setToggle("start",false)
        end
        save()
    elseif d.NurLobby and (on("lobby") or on("retry") or on("next") or on("replay")) then vote="Lobby"
    elseif not d.Gewonnen and on("retry") then vote="Replay"
    elseif on("lobby") then vote="Lobby"
    elseif d.Gewonnen and on("next") and d.NaechstesLevel then vote="Next"
    elseif d.Gewonnen and on("replay") then vote="Replay" end
    if vote then
        if os.clock()-lastVoteAt<4 then return end
        lastVoteAt=os.clock()
        if fire("Runde","Ende","Stimme",vote) then voted=true end
    end
end
local selectedQueue=nil
local function insideQueue(zone,root)
    local p=zone.CFrame:PointToObjectSpace(root.Position)
    local half=zone.Size/2
    return math.abs(p.X)<=half.X and math.abs(p.Z)<=half.Z and math.abs(p.Y)<=half.Y+2
end
local function queueZones()
    local zones,seen={},{}
    local function add(zone)
        if zone and zone:IsA("BasePart") and zone:IsDescendantOf(workspace) and not seen[zone] then
            seen[zone]=true; table.insert(zones,zone)
        end
    end
    for _,zone in ipairs(Tags:GetTagged("QueuePlatform")) do add(zone) end
    local lobby=workspace:FindFirstChild("Lobby")
    local folder=lobby and lobby:FindFirstChild("QueuePlattformen")
    if folder then
        for _,group in ipairs(folder:GetChildren()) do add(group:FindFirstChild("QueueZone")) end
    end
    return zones
end
local function eligibleQueue(zone)
    if not zone or not zone:IsDescendantOf(workspace) then return false end
    -- Nightmare uses its own entrance pads (tagged Bereich/AnzeigeSchwierigkeit == "Nightmare").
    -- When Nightmare is selected, ONLY those pads are valid; otherwise ONLY non-Nightmare pads.
    local isNightmare=zone:GetAttribute("Bereich")=="Nightmare" or zone:GetAttribute("AnzeigeSchwierigkeit")=="Nightmare"
    if config.difficulty=="Nightmare" then return isNightmare end
    return not isNightmare
end
local function findLobbyEntrance(root)
    local zones=queueZones()
    local best,dist=nil,math.huge
    if eligibleQueue(selectedQueue) then
        if insideQueue(selectedQueue,root) or (tonumber(selectedQueue:GetAttribute("AnzeigeSpieler")) or 0)==0 then
            return selectedQueue,#zones
        end
    end
    for _,zone in ipairs(zones) do
        if eligibleQueue(zone) then
            local occupied=tonumber(zone:GetAttribute("AnzeigeSpieler")) or 0
            if occupied==0 or insideQueue(zone,root) then
                local d=(root.Position-zone.Position).Magnitude
                if d<dist then best,dist=zone,d end
            end
        end
    end
    selectedQueue=best
    return best,#zones
end
local function teleportLobby(root,h,cf)
    clearFlight()
    h:Move(Vector3.zero,false)
    root.CFrame=cf
    root.AssemblyLinearVelocity=Vector3.zero
    root.AssemblyAngularVelocity=Vector3.zero
end
local function readDisplayedMenu()
    if not menuVisible() then return nil end
    local menu=pg:FindFirstChild("PlayMenue")
    local root=menu:FindFirstChild("Root")
    local stage=root and root:FindFirstChild("Stage")
    local banner=stage and stage:FindFirstChild("Banner")
    local worldLabel=banner and banner:FindFirstChild("Welt")
    local selection=stage and stage:FindFirstChild("Auswahl")
    local startButton=stage and stage:FindFirstChild("Start")
    local countdown=stage and stage:FindFirstChild("Countdown")
    if not (worldLabel and worldLabel:IsA("TextLabel") and selection and selection:IsA("TextLabel") and startButton and startButton:IsA("TextButton")) then return nil end
    local number=tonumber(worldLabel.Text:match("^World%s+(%d+)$"))
    local level,difficulty=selection.Text:match("^Level%s+(%d+),%s*(%a+)$")
    if not number or not level then return nil end
    local data={Welt="Welt"..number,Level=tonumber(level),Schwierigkeit=difficulty,IchBinHost=startButton.Visible,Spielbar=startButton.Text=="Start",CountdownBis=countdown and countdown.Visible and true or nil,Modus="Level",Offen=tonumber(level),Welten={},HardFrei={},fromGui=true}
    local blocks={}
    for _,child in ipairs(stage:GetChildren()) do
        if child.Name=="Block" and child:IsA("GuiObject") and child.Visible then table.insert(blocks,child) end
    end
    for _,block in ipairs(blocks) do
        for _,button in ipairs(block:GetChildren()) do
            local index=tonumber(button.Name:match("^Level_(%d+)$"))
            local lock=button:FindFirstChild("Schloss")
            if index and button:IsA("GuiButton") and button.Visible and lock and lock:IsA("GuiObject") and not lock.Visible then data.Offen=math.max(data.Offen,index) end
        end
    end
    for _,entry in ipairs({{"WeltZurueck",-1},{"WeltWeiter",1}}) do
        local arrow=banner:FindFirstChild(entry[1])
        local pic=arrow and arrow:FindFirstChild("Bild")
        if arrow and arrow.Visible and pic and pic:IsA("ImageLabel") and pic.ImageTransparency<0.1 then
            table.insert(data.Welten,{Name="Welt"..(number+entry[2]),Frei=true})
        end
    end
    return data
end
local function lobbyTick()
    local now=os.clock()
    if not (on("loop") or on("start")) then
        selectedQueue=nil; waitingAction=nil; lobbyReadyAt=nil; menuMissingAt=nil; startAttempts=0
        status:Set("Idle | choose settings, then enable Full gameplay loop"); return
    end
    local visibleMenu=menuVisible()
    if not visibleMenu and (inGame() or workspace:GetAttribute("RundeZustand")~=nil) then
        selectedQueue=nil; waitingAction=nil; lobbyReadyAt=nil; menuMissingAt=nil
        status:Set("Waiting for lobby | Ingame="..tostring(workspace:GetAttribute("Ingame")).." / round="..tostring(workspace:GetAttribute("RundeZustand")))
        return
    end
    if endState then
        if menuVisible() or voted then endState=nil; voted=false
        else status:Set("Waiting for round results to close"); return end
    end
    if not lobbyReadyAt then lobbyReadyAt=now end
    if now-lobbyReadyAt<3 then status:Set("Lobby loaded | allowing 3 seconds to settle"); return end
    local s=menuState
    if visibleMenu then
        local display=readDisplayedMenu()
        if type(s)~="table" then s=display
        elseif display and (display.Welt~=s.Welt or display.Level~=tonumber(s.Level) or display.Schwierigkeit~=s.Schwierigkeit or display.CountdownBis and not s.CountdownBis) and now-menuAt>1.5 then s=display end
    end
    if not visibleMenu or type(s)~="table" then
        if menuVisible() then
            menuMissingAt=menuMissingAt or now
            status:Set("Stage menu open | waiting for fresh server state")
            if on("loop") and now-menuMissingAt>8 and now-recoveryAt>12 then
                recoveryAt=now; menuMissingAt=nil; menuState=nil; waitingAction=nil
                fire("PlayMenue","Aktion","Verlassen",nil)
                status:Set("Refreshing stage menu | re-entering PLAY pad")
            end
            return
        end
        menuMissingAt=nil
        if now-recoveryAt<4 then return end
        if not on("loop") then status:Set("Waiting for you to enter a PLAY pad"); return end
        local root,h=rootPart()
        if not root or not h then status:Set("Waiting for character"); return end
        local zone,count=findLobbyEntrance(root)
        if zone then
            local label=tostring(zone:GetAttribute("PlatformId") or zone.Parent.Name)
            if insideQueue(zone,root) then
                status:Set("Inside PLAY pad "..label.." | waiting for server stage menu")
                if recoveryAt>0 and now-recoveryAt>=4 and now-recoveryAt<9 and now-lastEntrance>3 then
                    lastEntrance=now; recoveryAt=0
                    local out=zone.CFrame*CFrame.new(zone.Size.X/2+5,0,0)
                    teleportLobby(root,h,out)
                end
            else
                status:Set("Teleporting to PLAY pad "..label)
                if now-lastEntrance>3 then
                    lastEntrance=now
                    teleportLobby(root,h,CFrame.new(zone.Position)*root.CFrame.Rotation)
                end
            end
        else
            local p=config.lobbyPoint
            if count==0 and type(p)=="table" and type(p[1])=="number" and type(p[2])=="number" and type(p[3])=="number" then
                status:Set("Teleporting to saved entrance | no live queue zones found")
                if now-lastEntrance>3 then lastEntrance=now; teleportLobby(root,h,CFrame.new(p[1],p[2],p[3])*root.CFrame.Rotation) end
            elseif count==0 then status:Set("No PLAY queue zones loaded | waiting")
            else status:Set("All normal PLAY pads occupied | waiting for a free pad") end
        end
        return
    end
    menuMissingAt=nil
    if not s.IchBinHost then status:Set("Waiting for host permissions"); return end
    if s.CountdownBis then waitingAction=nil; startAttempts=0; status:Set("Starting selected stage | countdown confirmed"); return end
    if now-menuAt<1.5 then status:Set("Stage menu updated | allowing server state to settle"); return end
    if waitingAction then
        local a=waitingAction
        local confirmed=(a.name=="Welt" and s.Welt==a.value)
            or (a.name=="Level" and tonumber(s.Level)==a.value and s.Modus~="Endless")
            or (a.name=="Schwierigkeit" and s.Schwierigkeit==a.value)
        if confirmed and (menuRevision>a.revision or s.fromGui) then
            waitingAction=nil; lastAction=now
            status:Set("Confirmed "..a.name.." | waiting before next action"); return
        elseif now<math.max(a.at+8,a.retryAfter or 0) then
            status:Set("Waiting for server to confirm "..a.name.." "..tostring(a.value or "")); return
        else waitingAction=nil end
    end
    if now-lastAction<3 then return end
    local function send(action,value)
        lastAction=now
        waitingAction={name=action,value=value,at=now,revision=menuRevision}
        if not fire("PlayMenue","Aktion",action,value) then
            waitingAction=nil; status:Set("Could not send "..action.." | retrying")
        else status:Set("Requested "..action.." "..tostring(value or "").." | awaiting confirmation") end
    end
    if on("loop") then
        if config.difficulty=="Nightmare" then
            -- Nightmare uses its own entrance and has NO world/stage grid, so skip all the
            -- world/level gating. Just make sure the difficulty reads Nightmare (when the
            -- menu reports one at all), then fall through to pressing Start.
            if type(s.Schwierigkeit)=="string" and s.Schwierigkeit~="Nightmare" then send("Schwierigkeit","Nightmare"); return end
        else
            local wantWorld=pendingWorld or config.world
            local wantLevel=math.max(1,math.floor(tonumber(pendingLevel or config.level) or 1))
            if s.Welt~=wantWorld then
                local allowed=false
                for _,w in pairs(s.Welten or {}) do if w.Name==wantWorld and w.Frei then allowed=true; break end end
                if allowed then send("Welt",wantWorld); return end
                status:Set("Waiting for "..worldLabel(wantWorld).." unlock | target preserved"); return
            end
            local open=tonumber(s.Offen) or 0
            if open<1 then status:Set("Waiting for unlocked stages"); return end
            if wantLevel>open then
                status:Set("Stage "..wantLevel.." not unlocked yet | server allows "..open); return
            end
            if tonumber(s.Level)~=wantLevel or s.Modus=="Endless" then send("Level",wantLevel); return end
            if s.Schwierigkeit~=config.difficulty then
                local canSet=config.difficulty=="Normal"
                    or (config.difficulty=="Hard" and type(s.HardFrei)=="table" and s.HardFrei[wantLevel])
                if canSet then send("Schwierigkeit",config.difficulty); return end
                status:Set("Selected difficulty not confirmed unlocked; choose it manually"); return
            end
        end
    end
    local nightmare=config.difficulty=="Nightmare"
    if s.Spielbar==false and not nightmare then status:Set("Selected stage is not playable"); return end
    local screen=pg:FindFirstChild("PlayMenue")
    local uiRoot=screen and screen:FindFirstChild("Root")
    local stage=uiRoot and uiRoot:FindFirstChild("Stage")
    local startButton=stage and stage:FindFirstChild("Start")
    local startReady=startButton and startButton:IsA("TextButton") and startButton.Visible and startButton.Text=="Start"
    -- Nightmare's menu has no stage grid, so the normal Start-button check can't be found;
    -- fire the Start action anyway (throttled below) instead of waiting forever.
    if not startReady and not nightmare then status:Set("Waiting for enabled Start button"); return end
    lastSelectedWorld,lastSelectedLevel=s.Welt,tonumber(s.Level) or config.level
    if on("loop") then
        pendingWorld,pendingLevel=lastSelectedWorld,lastSelectedLevel
        config.world,config.level=pendingWorld,pendingLevel; save()
    end
    progressLabel:Set("Progress target: "..worldLabel(s.Welt).." / Stage "..tostring(s.Level))
    if startAttempts>=3 then
        status:Set("Start not confirmed after 3 attempts | check game notice; toggle loop off/on to retry")
        return
    end
    startAttempts=startAttempts+1
    send("Start",nil)
end
local function nearestGong()
    local ch=character(); local root=ch and ch:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local best,dist=nil,math.huge
    for _,g in ipairs(Tags:GetTagged("WellenGongModell")) do
        if g:IsA("Model") and g:IsDescendantOf(workspace) then
            local d=(g:GetPivot().Position-root.Position).Magnitude
            if d<dist then best,dist=g,d end
        end
    end
    return best
end
-- Rewards automation (bounty / wheel / starter crate / christmas / castle) removed with its UI.
local lastGong,lastPulse,lastEquip=0,0,0
local lastAmmo,lastAmmoChange=nil,0
local function combatMessage(message) combatStatus:Set(message) end
local function resetCombat()
    chosen,locked,farmGoal=nil,nil,nil
    lastPlan=0; lastAmmo=nil; lastAmmoChange=0; rejectedPos=nil; rejectedUntil=0
    release()
end
local function combatTick()
    if not (active("farm") or active("shoot") or on("aim") or on("raidaim") or on("silent") or active("equip")) then
        resetCombat(); combatMessage("Idle | enable autofarm or auto shoot"); return
    end
    if not inGame() or endState then resetCombat(); combatMessage("Waiting for battle"); return end
    local root,h,ch=rootPart()
    if not root then resetCombat(); combatMessage("Waiting for living character"); return end
    if workspace:GetAttribute("KarteFertig")==false then resetCombat(); combatMessage("Waiting for map loading"); return end
    combatModules()
    local tool=weapon()
    if not tool then
        release()
        if active("equip") and os.clock()-lastEquip>.1 then
            lastEquip=os.clock()
            local bp=me:FindFirstChildOfClass("Backpack")
            if bp then for _,t in ipairs(bp:GetChildren()) do if isWeapon(t) then h:EquipTool(t); break end end end
        end
        combatMessage("Waiting for equipped weapon"); return
    end
    if me:GetAttribute("WaffeBereit")==false then release(); combatMessage("Weapon controller loading"); return end
    local cam=workspace.CurrentCamera
    if not cam then release(); combatMessage("Waiting for camera"); return end
    if farmEngaged() then
        if not valid(locked) or not farmGoal or os.clock()-lastPlan>.01 then
            lastPlan=os.clock()
            locked,farmGoal,chosen=selectFarm(root,ch,tool)
        end
        if valid(locked) and farmGoal then
            chosen=aimPart(locked.Parent,cam.CFrame.Position,tool)
            if not chosen then
                release()
                combatMessage("Repositioning | searching for clear shot")
                if (root.Position-farmGoal).Magnitude<3 then
                    rejectedPos,rejectedUntil=farmGoal,os.clock()+5
                    lastPlan=0; farmGoal=nil
                end
                return
            end
        else
            chosen=target(true)
            if not chosen then release(); combatMessage("No clear hover point or living target | retrying"); return end
        end
    else
        locked,farmGoal=nil,nil
        local c=nil
        if on("raidaim") then c=raidBossTarget() end                       -- raid: boss only
        if not c and on("aim") then c=target(true) or targetLoose() end    -- normal enemies
        if not c and on("silent") then c=target(true) end
        chosen=c
    end
    if not chosen then release(); combatMessage("Waiting for visible zombies"); return end
    if not active("shoot") then release(); combatMessage("Tracking "..chosen.Parent.Name.." | auto shoot off"); return end
    if UIS:GetFocusedTextBox() then release(); combatMessage("Paused | text field focused"); return end
    local delta=chosen.Position-cam.CFrame.Position
    if delta.Magnitude<.2 or not shotHits(cam.CFrame.Position,chosen,tool) then
        release(); combatMessage("Shot obstructed | finding another position"); lastPlan=0; return
    end
    cam.CFrame=CFrame.lookAt(cam.CFrame.Position,chosen.Position)
    local now=os.clock()
    if held~=tool then release(); lastAmmo=nil; lastAmmoChange=now end
    local ammo=tool:GetAttribute("_ammo")
    if ammo~=lastAmmo then lastAmmo=ammo; lastAmmoChange=now end
    if not held then
        local ok,err=pcall(tool.Activate,tool)
        if not ok then combatMessage("Weapon activation failed: "..tostring(err)); return end
        held=tool; lastPulse=now
    elseif tool:GetAttribute("_reloading")~=true and now-lastPulse>.01 then
        lastPulse=now
        pcall(held.Deactivate,held); pcall(held.Activate,held)
    end
    combatMessage((tool:GetAttribute("_reloading")==true and "Reloading | " or "Attacking | ")..chosen.Parent.Name.." | ammo "..tostring(ammo or "?"))
end
local function gongTick()
    if not active("gong") or not inGame() or endState or workspace:GetAttribute("RundeGongStumm")~=false or os.clock()-lastGong<0.5 then return end
    local g=nearestGong()
    if g then
        local root,h=rootPart()
        if not root then return end
        local pos=g:GetPivot().Position
        if (root.Position-pos).Magnitude<=12 then
            lastGong=os.clock(); fire("Runde","GongTreffer",g,"Taste")
        elseif on("loop") and not valid(locked) then
            lastGong=os.clock(); h:MoveTo(pos)
        end
    end
end
-- Auto wave: fire a G tap every 0.5s in a battle (own toggle, NOT tied to the loop).
local lastG=0
local VIM=game:GetService("VirtualInputManager")
-- Real OS-level key functions (same mechanism the external Reco tool uses via SendInput).
-- Virtual-key code for G is 0x47.
local keyDown=keypress or (syn and syn.keypress) or (Input and Input.keypress)
local keyUp=keyrelease or (syn and syn.keyrelease) or (Input and Input.keyrelease)
local function tapG()
    task.spawn(function()
        if type(keyDown)=="function" and type(keyUp)=="function" then
            pcall(keyDown,0x47); task.wait(0.03); pcall(keyUp,0x47)      -- real key, like Reco
        else
            pcall(function()                                            -- engine-level fallback
                VIM:SendKeyEvent(true,Enum.KeyCode.G,false,game)
                task.wait(0.03)
                VIM:SendKeyEvent(false,Enum.KeyCode.G,false,game)
            end)
        end
    end)
end
local function gTick()
    if not on("autowave") or menuVisible() then return end
    if os.clock()-lastG<0.5 then return end
    lastG=os.clock()
    -- Fire the wave gong remote directly. This is a network call, so it keeps working
    -- even while the Roblox window is unfocused / alt-tabbed (key input does not).
    if not endState and workspace:GetAttribute("RundeGongStumm")==false then
        local g=nearestGong()
        if g then pcall(function() fire("Runde","GongTreffer",g,"Taste") end) end
    end
    -- Also tap G (focused case / anything the key does beyond the gong), Reco-style.
    tapG()
end
-- No clip is merged into Fly: while Fly mode is on, the character's collision is dropped
-- so you pass through walls; it is restored the moment Fly turns off.
local noclipParts={}
local function restoreNoclip()
    for p,orig in pairs(noclipParts) do if p and p.Parent then pcall(function() p.CanCollide=orig end) end end
    table.clear(noclipParts)
end
connect(Run.Stepped,function()
    if not alive then return end
    if on("fly") then
        local ch=me.Character
        if ch then
            for _,p in ipairs(ch:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    if noclipParts[p]==nil then noclipParts[p]=true end
                    p.CanCollide=false
                end
            end
        end
    elseif next(noclipParts) then
        restoreNoclip()
    end
end)
local function attr(n) return workspace:GetAttribute(n) end
local function show(v) return v==nil and "—" or tostring(v) end
local function updateStats()
    local wave,waves=attr("RundeWelle"),attr("RundeWellen")
    local hp,max=attr("TorLeben"),attr("TorMaxLeben")
    if (attr("TorAnzahl") or 1)>=2 then hp=(attr("TorLeben_1") or 0)+(attr("TorLeben_2") or 0); max=(attr("TorMaxLeben_1") or 0)+(attr("TorMaxLeben_2") or 0) end
    local total,defeated=attr("RundeGegnerGesamt"),attr("RundeGegnerBesiegt") or 0
    statWave:Set("Wave: "..show(wave).." / "..show(waves))
    statGate:Set("Castle health: "..show(hp).." / "..show(max))
    statEnemies:Set("Remaining enemies: "..show(type(total)=="number" and math.max(0,total-defeated) or nil))
    statGold:Set("Gold: "..show(me:GetAttribute("Gold")))
    statBoss:Set("Boss: "..show(attr("RundeBoss")))
    statRaid:Set("Raid: "..show(attr("RaidZustand")).." | "..show(attr("RaidBoss")))
    statPower:Set("Power: "..show(me:GetAttribute("GesamtPower")))
    if inGame() then status:Set("In battle | Wave "..show(wave).." / "..show(waves)) end
end
local function shutdown()
    if not alive then return end
    alive=false; release(); clearFlight(); restoreSpeed(); restoreNoclip(); Run:UnbindFromRenderStep(renderName)
    if controller and originalShoot then pcall(function() controller.shoot=originalShoot end) end
    for _,c in ipairs(connections) do pcall(c.Disconnect,c) end
end
env[ID]=shutdown
connect(gui.Destroying,shutdown)
connect(me.CharacterRemoving,function() resetCombat(); clearFlight(); restoreSpeed(); table.clear(noclipParts) end)
connect(Run.Heartbeat,function()
    if not alive then return end
    local ok,err=pcall(movementTick)
    if not ok then pcall(function() combatMessage("Movement error: "..tostring(err)) end) end
    local combatOK,combatErr=pcall(combatTick)
    if not combatOK then release(); pcall(function() combatMessage("Combat error: "..tostring(err)) end) end
    pcall(gTick)
end)
uiReady=true
save()
local wasInGame=false
local function stateTick()
    local nowInGame=inGame()
    if nowInGame and not wasInGame and not menuVisible() then
        menuState=nil; endState=nil; voted=false; resetCombat(); selectedQueue=nil; waitingAction=nil; lobbyReadyAt=nil; menuMissingAt=nil
        if pendingWorld then lastSelectedWorld=pendingWorld; lastSelectedLevel=pendingLevel end
    end
    wasInGame=nowInGame
    if nowInGame then
        local w=workspace:GetAttribute("RundeWelt")
        if type(w)=="string" then lastSelectedWorld=w end
        local stage=workspace:GetAttribute("RundeLevel")
        if type(stage)=="number" then lastSelectedLevel=stage end
    end
end
-- Auto raid replay: when a raid boss we were fighting dies, press Play Again (Nochmal)
-- once. Nothing else - no teleporting, no other buttons, no farming.
local raidArmed,raidDeadAt,lastRaidAgain=false,0,0
local function raidBossAlive()
    local folder=workspace:FindFirstChild("RaidKampf")
    if not folder then return false end
    for _,z in ipairs(folder:GetChildren()) do
        if z:IsA("Model") and string.find(string.lower(z.Name),"boss",1,true) then
            local hum=z:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health>0 then return true end
        end
    end
    return false
end
local function raidReplayTick()
    if not on("raidfarm") then raidArmed=false; raidDeadAt=0; return end
    if raidActive() and raidBossAlive() then raidArmed=true; raidDeadAt=0; return end -- fighting
    if not raidArmed then return end           -- never fought a boss this cycle: do nothing
    if raidBossAlive() then return end         -- a boss is up again (new raid): wait
    if raidDeadAt==0 then raidDeadAt=os.clock() end
    if os.clock()-raidDeadAt>15 then raidArmed=false; return end  -- give up if it won't start
    if os.clock()-lastRaidAgain>=1 then
        lastRaidAgain=os.clock()
        pcall(fire,"Raid","Wahl","Nochmal")    -- Play Again
    end
end
task.spawn(function()
    while alive do
        pcall(stateTick)
        pcall(skipAllTick)
        pcall(finishRound)
        local ok,err=pcall(lobbyTick)
        if not ok and (on("loop") or on("start")) then pcall(function() status:Set("Lobby error: "..tostring(err)) end) end
        pcall(gongTick); pcall(raidReplayTick); task.wait(.2)
    end
end)
task.spawn(function() while alive do pcall(updateStats); task.wait(1) end end)
-- S0ftKillz | Zombie Castle Defense v9 - combat reliability (Max 4.7k+ RPM + Skip All + 0.5s Gong)
local selfSource, transferredSettings = ...
if not game:IsLoaded() then game.Loaded:Wait() end
-- Gaara UI. Use only where automation is permitted.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local Tags=game:GetService("CollectionService")
local Http=game:GetService("HttpService")
local me=Players.LocalPlayer
while not me do Players:GetPropertyChangedSignal("LocalPlayer"):Wait(); me=Players.LocalPlayer end
local pg=me:WaitForChild("PlayerGui")
local ID="S0ftKillz_ZCD_v2"
-- Auto execute re-runs this script after each server teleport by re-downloading it.
-- IMPORTANT: set SCRIPT_URL to the RAW link where YOU host THIS file, otherwise
-- auto execute will reload the original script instead of your edited one.
local SCRIPT_URL="https://raw.githubusercontent.com/Bublos/farm/main/RecoFarm.lua"
local env=(getgenv and getgenv()) or _G
if type(env[ID])=="function" then pcall(env[ID]) end
local alive=true
local connections={}
local function connect(signal,fn) local c=signal:Connect(fn); table.insert(connections,c); return c end
local config={speed=32,flySpeed=55,height=22,flyKey="F",quickKey="T",nrPixels=3,nrTiming=15,world="Welt1",level=1,difficulty="Normal",cycle="Next stage",finish="Return to lobby",lobbyPoint=nil}
local enabled={}
local uiReady=false
local pendingWorld,pendingLevel=nil,nil
-- Show the game's internal world id ("Welt3") as plain English ("World 3") in the UI,
-- while keeping the real id as the stored value so the game logic still matches.
local function worldLabel(id)
    local n=tostring(id or ""):match("^Welt(%d+)$")
    return n and ("World "..n) or tostring(id)
end
local configFile="S0ftKillz_ZCD_v2_settings.json"
local cfgKey=ID.."_cfg"   -- in-memory settings cache (survives re-injects even without file access)
local function applySettings(raw,restoreToggles)
    local ok,d=pcall(Http.JSONDecode,Http,raw)
    if not ok or type(d)~="table" then return false end
    for k,v in pairs(d.config or {}) do
        if (config[k]~=nil and type(v)==type(config[k])) or (k=="lobbyPoint" and type(v)=="table") then config[k]=v end
    end
    if restoreToggles and type(d.enabled)=="table" and d.enabled.autoExecute==true then
        for k,v in pairs(d.enabled) do if type(v)=="boolean" then enabled[k]=v end end
    end
    return true
end
local continued=type(transferredSettings)=="string" and applySettings(transferredSettings,true) and enabled.autoExecute==true
local restored=continued
if not continued then
    table.clear(enabled)
    if readfile and isfile then
        pcall(function() if isfile(configFile) then restored=applySettings(readfile(configFile),false) end end)
    end
    -- Fall back to the in-memory cache (last used values) when there is no saved file.
    if not restored and type(env[cfgKey])=="string" then restored=applySettings(env[cfgKey],false) end
end
-- Auto execute + restore configs is ON by default, so settings resume after teleports.
if enabled.autoExecute==nil then enabled.autoExecute=true end
local function snapshot()
    return Http:JSONEncode({config=config,enabled=enabled})
end
local function save()
    if not uiReady then return end
    local snap=snapshot()
    env[cfgKey]=snap   -- always keep the in-memory cache current (remembers last used values)
    if writefile then pcall(function() writefile(configFile,snap) end) end
end
local queueTeleport=queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
local queued=false
local autoExecLabel
local function queueStatus(message)
    if autoExecLabel then autoExecLabel:Set(message) end
end
local function queueNextServer()
    if not alive or not uiReady or enabled.autoExecute~=true or queued then return end
    if type(queueTeleport)~="function" then queueStatus("Auto execute unavailable: executor has no teleport queue"); return end
    local ok,err=pcall(function()
        -- Re-download this script on the next server and hand it the saved settings,
        -- so auto execute works even when the script was launched the normal way.
        local payload="assert(loadstring(game:HttpGet("..string.format("%q",SCRIPT_URL)..")))(nil,"..string.format("%q",snapshot())..")"
        local result=queueTeleport(payload)
        if result==false then error("Teleport queue rejected payload") end
    end)
    queued=ok
    queueStatus(ok and "Auto execute queued | settings included" or "Auto execute failed: "..tostring(err))
end
-- Register before UI initialization so transitions cannot miss this listener.
connect(me.OnTeleport,function(state)
    local name=state.Name
    if name=="Failed" then queued=false; return end
    if name=="RequestedFromServer" or name=="Started" or name=="InProgress" then
        save(); queueNextServer()
    end
end)
local function remote(folder,name)
    local root=RS:FindFirstChild("GameRemotes")
    local f=root and root:FindFirstChild(folder)
    return f and f:FindFirstChild(name)
end
local menuState,endState=nil,nil
local menuAt,menuRevision=0,0
local waitingAction=nil
local startAttempts=0
local lastVoteAt=0
local lobbyReadyAt=nil
local menuMissingAt=nil
local recoveryAt=0
local function menuVisible()
    local menu=pg:FindFirstChild("PlayMenue")
    return menu and menu:IsA("ScreenGui") and menu.Enabled==true
end
local lastAction,lastEntrance=0,0
local voted=false
local endAt=0
local lastSelectedWorld,lastSelectedLevel=nil,nil
local function listen(folder,name,fn)
    local immediate=remote(folder,name)
    if immediate and immediate:IsA("RemoteEvent") then connect(immediate.OnClientEvent,fn); return end
    task.spawn(function()
        while alive do
            local r=remote(folder,name)
            if r and r:IsA("RemoteEvent") then connect(r.OnClientEvent,fn); return end
            task.wait(1)
        end
    end)
end
listen("PlayMenue","Zustand",function(s)
    local previous=menuState
    menuState=type(s)=="table" and s or nil
    menuRevision=menuRevision+1
    if not previous or not menuState or previous.Welt~=menuState.Welt or previous.Level~=menuState.Level or previous.Schwierigkeit~=menuState.Schwierigkeit then menuAt=os.clock(); startAttempts=0 end
    if not menuState then waitingAction=nil; lobbyReadyAt=nil; startAttempts=0 end
end)
-- ===== Self-contained Gaara UI (replaces the external gaara.lua / Daley library) =====
local function buildUI()
    local TS=game:GetService("TweenService")
    local C={bg=Color3.fromRGB(10,9,12),panel=Color3.fromRGB(22,18,24),track=Color3.fromRGB(42,36,44),
        stroke=Color3.fromRGB(150,38,100),accent=Color3.fromRGB(255,77,166),accentDim=Color3.fromRGB(78,22,50),
        text=Color3.fromRGB(242,238,244),sub=Color3.fromRGB(160,150,160)}
    local function corner(p,r) local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,r or 8); c.Parent=p; return c end
    local function stroke(p,col,th) local s=Instance.new("UIStroke"); s.Color=col or C.stroke; s.Thickness=th or 1; s.Parent=p; return s end
    local lib={}
    function lib:CreateWindow(opts)
        local sg=Instance.new("ScreenGui")
        sg.Name="GaaraUI"; sg.ResetOnSpawn=false; sg.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; sg.IgnoreGuiInset=true; sg.DisplayOrder=9999
        local ok=pcall(function()
            if gethui then sg.Parent=gethui()
            elseif syn and syn.protect_gui then syn.protect_gui(sg); sg.Parent=game:GetService("CoreGui")
            else sg.Parent=game:GetService("CoreGui") end
        end)
        if not ok or not sg.Parent then pcall(function() sg.Parent=pg end) end

        local root=Instance.new("Frame")
        root.Name="Window"; root.Size=UDim2.fromOffset(600,520); root.Position=UDim2.new(0.5,-300,0.5,-260)
        root.BackgroundColor3=C.bg; root.BorderSizePixel=0; root.Active=true; root.Parent=sg
        corner(root,12); stroke(root,C.stroke,1.5)

        -- Cute pink kitty watermark, drawn from shapes, behind the panels.
        local wm=Instance.new("Frame"); wm.Name="Watermark"; wm.BackgroundTransparency=1
        wm.AnchorPoint=Vector2.new(1,1); wm.Position=UDim2.new(1,-16,1,-12)
        wm.Size=UDim2.fromOffset(210,180); wm.ZIndex=0; wm.Parent=root
        local KP=Color3.fromRGB(255,150,198)   -- kitty pink
        local KO=Color3.fromRGB(70,18,44)      -- outline
        local KT=0.55                          -- watermark faintness
        local function kp(w,h,x,y,color,rad,rot)
            local f=Instance.new("Frame"); f.Size=UDim2.fromOffset(w,h); f.Position=UDim2.fromOffset(x,y)
            f.BackgroundColor3=color; f.BackgroundTransparency=KT; f.BorderSizePixel=0
            f.Rotation=rot or 0; f.ZIndex=0; f.Parent=wm
            if rad then corner(f,rad) end
            return f
        end
        local function kline(f) local s=stroke(f,KO,2); s.Transparency=KT; return f end
        kline(kp(54,54,46,16,KP,12,45))        -- left ear  (drawn before head so head overlaps it)
        kline(kp(54,54,110,16,KP,12,45))       -- right ear
        kline(kp(150,116,30,46,KP,46))         -- head
        kp(15,21,76,96,KO,7)                    -- left eye
        kp(15,21,119,96,KO,7)                   -- right eye
        kp(16,10,97,120,Color3.fromRGB(255,206,110),5)   -- nose
        kp(40,3,2,106,KO,2,8); kp(42,3,0,118,KO,2,0); kp(40,3,2,130,KO,2,-8)       -- left whiskers
        kp(40,3,168,106,KO,2,-8); kp(42,3,168,118,KO,2,0); kp(40,3,168,130,KO,2,8) -- right whiskers
        kline(kp(24,20,120,2,Color3.fromRGB(255,96,164),5,20))   -- bow (right ear)
        kline(kp(24,20,134,2,Color3.fromRGB(255,96,164),5,-20))
        kp(10,10,133,8,Color3.fromRGB(255,120,180),4)            -- bow knot

        local bar=Instance.new("Frame")
        bar.Size=UDim2.new(1,0,0,46); bar.BackgroundColor3=C.panel; bar.BorderSizePixel=0; bar.Active=true; bar.Parent=root
        corner(bar,12)
        local barFix=Instance.new("Frame"); barFix.Size=UDim2.new(1,0,0,14); barFix.Position=UDim2.new(0,0,1,-14); barFix.BackgroundColor3=C.panel; barFix.BorderSizePixel=0; barFix.Parent=bar
        local tick=Instance.new("Frame"); tick.Size=UDim2.fromOffset(3,22); tick.Position=UDim2.fromOffset(10,12); tick.BackgroundColor3=C.accent; tick.BorderSizePixel=0; tick.Parent=bar; corner(tick,2)
        local title=Instance.new("TextLabel")
        title.BackgroundTransparency=1; title.Position=UDim2.fromOffset(22,0); title.Size=UDim2.new(1,-96,1,0)
        title.Font=Enum.Font.GothamBold; title.TextSize=18; title.TextColor3=C.text; title.TextXAlignment=Enum.TextXAlignment.Left
        title.Text=(opts and opts.Name) or "Gaara"; title.Parent=bar
        local closeBtn=Instance.new("TextButton")
        closeBtn.Size=UDim2.fromOffset(32,32); closeBtn.Position=UDim2.new(1,-42,0,7); closeBtn.BackgroundColor3=C.accentDim
        closeBtn.Text="X"; closeBtn.TextColor3=C.text; closeBtn.Font=Enum.Font.GothamBold; closeBtn.TextSize=16; closeBtn.Parent=bar
        corner(closeBtn,8); stroke(closeBtn,C.accent,1)
        local minBtn=Instance.new("TextButton")
        minBtn.Size=UDim2.fromOffset(32,32); minBtn.Position=UDim2.new(1,-80,0,7); minBtn.BackgroundColor3=C.track
        minBtn.Text="-"; minBtn.TextColor3=C.text; minBtn.Font=Enum.Font.GothamBold; minBtn.TextSize=22; minBtn.Parent=bar
        corner(minBtn,8); stroke(minBtn,C.stroke,1)
        -- X fully closes the script (destroying the GUI fires gui.Destroying -> shutdown).
        closeBtn.MouseButton1Click:Connect(function() pcall(function() sg:Destroy() end) end)

        -- Content holds the tab bar + the pages (hidden together when minimized).
        local content=Instance.new("Frame")
        content.Name="Content"; content.Position=UDim2.fromOffset(0,46); content.Size=UDim2.new(1,0,1,-46)
        content.BackgroundTransparency=1; content.Parent=root

        local tabBar=Instance.new("ScrollingFrame")
        tabBar.Name="Tabs"; tabBar.Size=UDim2.new(1,0,0,36); tabBar.BackgroundTransparency=1; tabBar.BorderSizePixel=0
        tabBar.ScrollBarThickness=0; tabBar.ScrollingDirection=Enum.ScrollingDirection.X
        tabBar.CanvasSize=UDim2.new(0,0,0,0); tabBar.AutomaticCanvasSize=Enum.AutomaticSize.X; tabBar.Parent=content
        local tabLayout=Instance.new("UIListLayout"); tabLayout.FillDirection=Enum.FillDirection.Horizontal
        tabLayout.Padding=UDim.new(0,6); tabLayout.VerticalAlignment=Enum.VerticalAlignment.Center
        tabLayout.SortOrder=Enum.SortOrder.LayoutOrder; tabLayout.Parent=tabBar
        local tabPad=Instance.new("UIPadding"); tabPad.PaddingLeft=UDim.new(0,12); tabPad.PaddingRight=UDim.new(0,12); tabPad.Parent=tabBar

        local pages=Instance.new("Frame")
        pages.Name="Pages"; pages.Position=UDim2.fromOffset(0,40); pages.Size=UDim2.new(1,0,1,-40); pages.BackgroundTransparency=1; pages.Parent=content

        local dragging,dragStart,startPos=false,nil,nil
        bar.InputBegan:Connect(function(i)
            if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
                dragging=true; dragStart=i.Position; startPos=root.Position
                i.Changed:Connect(function() if i.UserInputState==Enum.UserInputState.End then dragging=false end end)
            end
        end)
        UIS.InputChanged:Connect(function(i)
            if dragging and root.Parent and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then
                local d=i.Position-dragStart
                root.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y)
            end
        end)
        local min=false
        minBtn.MouseButton1Click:Connect(function()
            min=not min; content.Visible=not min; wm.Visible=not min
            root.Size=min and UDim2.fromOffset(600,46) or UDim2.fromOffset(600,520)
            minBtn.Text=min and "+" or "-"
        end)
        -- Right Shift hides / shows the whole menu.
        UIS.InputBegan:Connect(function(i,gpe)
            if gpe then return end
            if i.KeyCode==Enum.KeyCode.RightShift then root.Visible=not root.Visible end
        end)

        local function row(parent,h)
            local f=Instance.new("Frame"); f.Size=UDim2.new(1,0,0,h or 52); f.BackgroundColor3=C.panel
            f.BackgroundTransparency=0.1; f.BorderSizePixel=0; f.Parent=parent; corner(f,10); stroke(f,C.accentDim,1); return f
        end

        local Window={Gui=sg}
        local tabButtons,tabCount={},0
        local function selectPage(page)
            for p,b in pairs(tabButtons) do
                p.Visible=(p==page)
                b.BackgroundColor3=(p==page) and C.accent or C.track
                b.TextColor3=(p==page) and Color3.fromRGB(18,10,14) or C.text
            end
        end

        local function makeTab(page)
        local T={}
        function T:AddToggle(o)
            local hasDesc=o.Desc~=nil
            local f=row(page,hasDesc and 62 or 52)
            local name=Instance.new("TextLabel"); name.BackgroundTransparency=1
            name.Position=UDim2.fromOffset(14,hasDesc and 9 or 0)
            name.Size=hasDesc and UDim2.new(1,-78,0,22) or UDim2.new(1,-78,1,0)
            name.Font=Enum.Font.GothamMedium; name.TextSize=15; name.TextColor3=C.text; name.TextWrapped=true
            name.TextXAlignment=Enum.TextXAlignment.Left; name.TextYAlignment=Enum.TextYAlignment.Center; name.Text=o.Name or ""; name.Parent=f
            if hasDesc then
                local d=Instance.new("TextLabel"); d.BackgroundTransparency=1; d.Position=UDim2.fromOffset(14,32); d.Size=UDim2.new(1,-78,0,18)
                d.Font=Enum.Font.Gotham; d.TextSize=12; d.TextColor3=C.sub; d.TextXAlignment=Enum.TextXAlignment.Left; d.Text=o.Desc; d.Parent=f
            end
            local sw=Instance.new("TextButton"); sw.Size=UDim2.fromOffset(50,26); sw.Position=UDim2.new(1,-62,0.5,-13)
            sw.AutoButtonColor=false; sw.Text=""; sw.BackgroundColor3=C.track; sw.Parent=f; corner(sw,13)
            local knob=Instance.new("Frame"); knob.Size=UDim2.fromOffset(20,20); knob.Position=UDim2.fromOffset(3,3)
            knob.BackgroundColor3=Color3.fromRGB(235,235,235); knob.BorderSizePixel=0; knob.Parent=sw; corner(knob,10)
            local state=o.Default==true
            local ctl={}
            local function render()
                local ti=TweenInfo.new(0.15,Enum.EasingStyle.Quad)
                TS:Create(sw,ti,{BackgroundColor3=state and C.accent or C.track}):Play()
                TS:Create(knob,ti,{Position=state and UDim2.fromOffset(27,3) or UDim2.fromOffset(3,3)}):Play()
            end
            function ctl:Get() return state end
            function ctl:Set(v,skip) state=v==true; render(); if not skip and o.Callback then o.Callback(state) end end
            sw.MouseButton1Click:Connect(function() ctl:Set(not state) end)
            render(); return ctl
        end

        function T:AddSlider(o)
            local f=row(page,58)
            local name=Instance.new("TextLabel"); name.BackgroundTransparency=1; name.Position=UDim2.fromOffset(14,8); name.Size=UDim2.new(1,-78,0,20)
            name.Font=Enum.Font.GothamMedium; name.TextSize=15; name.TextColor3=C.text; name.TextXAlignment=Enum.TextXAlignment.Left; name.Text=o.Name or ""; name.Parent=f
            local val=Instance.new("TextLabel"); val.BackgroundTransparency=1; val.Position=UDim2.new(1,-58,0,8); val.Size=UDim2.fromOffset(44,20)
            val.Font=Enum.Font.GothamBold; val.TextSize=15; val.TextColor3=C.accent; val.TextXAlignment=Enum.TextXAlignment.Right; val.Parent=f
            local track=Instance.new("Frame"); track.Position=UDim2.fromOffset(14,38); track.Size=UDim2.new(1,-28,0,8); track.BackgroundColor3=C.track; track.BorderSizePixel=0; track.Parent=f; corner(track,4)
            local fill=Instance.new("Frame"); fill.Size=UDim2.new(0,0,1,0); fill.BackgroundColor3=C.accent; fill.BorderSizePixel=0; fill.Parent=track; corner(fill,4)
            local lo,hi=o.Min or 0,o.Max or 100
            local value=math.clamp(o.Default or lo,lo,hi)
            local ctl={}
            local function render(fire)
                fill.Size=UDim2.new((value-lo)/(hi-lo),0,1,0); val.Text=tostring(math.floor(value))
                if fire and o.Callback then o.Callback(math.floor(value)) end
            end
            local function setX(px)
                local a=math.clamp((px-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
                value=lo+a*(hi-lo); render(true)
            end
            function ctl:Set(v,skip) value=math.clamp(v,lo,hi); render(not skip) end
            function ctl:Get() return math.floor(value) end
            local sliding=false
            track.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then sliding=true; setX(i.Position.X) end end)
            UIS.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then sliding=false end end)
            UIS.InputChanged:Connect(function(i) if sliding and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then setX(i.Position.X) end end)
            render(false); return ctl
        end

        function T:AddDropdown(o)
            local f=row(page,52)
            local name=Instance.new("TextLabel"); name.BackgroundTransparency=1; name.Position=UDim2.fromOffset(14,0); name.Size=UDim2.new(0.42,-14,1,0)
            name.Font=Enum.Font.GothamMedium; name.TextSize=15; name.TextColor3=C.text; name.TextXAlignment=Enum.TextXAlignment.Left; name.Text=o.Name or ""; name.Parent=f
            local btn=Instance.new("TextButton"); btn.Size=UDim2.new(0.58,-24,0,32); btn.Position=UDim2.new(0.42,10,0.5,-16) -- dropdown value
            btn.BackgroundColor3=C.track; btn.Font=Enum.Font.GothamMedium; btn.TextSize=14; btn.TextColor3=C.text; btn.AutoButtonColor=true; btn.Parent=f; corner(btn,8); stroke(btn,C.stroke,1)
            local value=o.Default or (o.Options and o.Options[1])
            local ctl={}
            function ctl:Get() return value end
            function ctl:Set(v,skip) value=v; btn.Text=(o.Display and o.Display(v) or tostring(v)).."  v"; if not skip and o.Callback then o.Callback(v) end end
            btn.MouseButton1Click:Connect(function()
                local old=root:FindFirstChild("DropPopup"); if old then old:Destroy(); return end
                local shade=Instance.new("TextButton"); shade.Name="DropPopup"; shade.Text=""; shade.BackgroundTransparency=1; shade.Size=UDim2.fromScale(1,1); shade.ZIndex=60; shade.Parent=root
                local panel=Instance.new("Frame"); panel.BackgroundColor3=C.panel; panel.BorderSizePixel=0; panel.ZIndex=61; panel.Parent=shade
                local rx=f.AbsolutePosition.X-root.AbsolutePosition.X
                local ry=f.AbsolutePosition.Y-root.AbsolutePosition.Y
                panel.Position=UDim2.fromOffset(rx+14,ry+f.AbsoluteSize.Y+2)
                panel.Size=UDim2.fromOffset(f.AbsoluteSize.X-28,math.min(#(o.Options or {}),5)*34+6)
                corner(panel,8); stroke(panel,C.stroke,1)
                local sc=Instance.new("ScrollingFrame"); sc.BackgroundTransparency=1; sc.BorderSizePixel=0; sc.Size=UDim2.fromScale(1,1); sc.ScrollBarThickness=3; sc.ScrollBarImageColor3=C.accent; sc.CanvasSize=UDim2.new(0,0,0,0); sc.AutomaticCanvasSize=Enum.AutomaticSize.Y; sc.ZIndex=62; sc.Parent=panel
                local ll=Instance.new("UIListLayout"); ll.Padding=UDim.new(0,2); ll.Parent=sc
                local pd=Instance.new("UIPadding"); pd.PaddingTop=UDim.new(0,3); pd.PaddingLeft=UDim.new(0,3); pd.PaddingRight=UDim.new(0,3); pd.Parent=sc
                for _,opt in ipairs(o.Options or {}) do
                    local ob=Instance.new("TextButton"); ob.Size=UDim2.new(1,-6,0,30); ob.BackgroundColor3=(opt==value) and C.accentDim or C.track
                    ob.Text=(o.Display and o.Display(opt) or tostring(opt)); ob.TextColor3=C.text; ob.Font=Enum.Font.GothamMedium; ob.TextSize=14; ob.ZIndex=63; ob.Parent=sc; corner(ob,6)
                    ob.MouseButton1Click:Connect(function() ctl:Set(opt); shade:Destroy() end)
                end
                shade.MouseButton1Click:Connect(function() shade:Destroy() end)
            end)
            ctl:Set(value,true); return ctl
        end

        function T:AddKeybind(o)
            local f=row(page,52)
            local name=Instance.new("TextLabel"); name.BackgroundTransparency=1; name.Position=UDim2.fromOffset(14,0); name.Size=UDim2.new(1,-120,1,0)
            name.Font=Enum.Font.GothamMedium; name.TextSize=15; name.TextColor3=C.text; name.TextXAlignment=Enum.TextXAlignment.Left; name.Text=o.Name or ""; name.Parent=f
            local btn=Instance.new("TextButton"); btn.Size=UDim2.fromOffset(86,30); btn.Position=UDim2.new(1,-100,0.5,-15)
            btn.BackgroundColor3=C.track; btn.Font=Enum.Font.GothamBold; btn.TextSize=15; btn.TextColor3=C.accent; btn.AutoButtonColor=true; btn.Parent=f; corner(btn,8); stroke(btn,C.stroke,1)
            local key=o.Default or "F"; btn.Text=key
            local listening=false
            btn.MouseButton1Click:Connect(function() listening=true; btn.Text="..." end)
            UIS.InputBegan:Connect(function(i)
                if listening and i.UserInputType==Enum.UserInputType.Keyboard then
                    listening=false; key=i.KeyCode.Name; btn.Text=key; if o.Callback then o.Callback(key) end
                end
            end)
            local ctl={}
            function ctl:Get() return key end
            function ctl:Set(v) key=v; btn.Text=tostring(v) end
            return ctl
        end

        function T:AddLabel(text)
            local f=row(page,0); f.Size=UDim2.new(1,0,0,0); f.AutomaticSize=Enum.AutomaticSize.Y; f.BackgroundTransparency=0.4
            local lbl=Instance.new("TextLabel"); lbl.BackgroundTransparency=1; lbl.Position=UDim2.fromOffset(12,0); lbl.Size=UDim2.new(1,-24,0,0)
            lbl.AutomaticSize=Enum.AutomaticSize.Y; lbl.Font=Enum.Font.Gotham; lbl.TextSize=13; lbl.TextColor3=C.sub
            lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.TextWrapped=true; lbl.Text=tostring(text or ""); lbl.Parent=f
            local p=Instance.new("UIPadding"); p.PaddingTop=UDim.new(0,8); p.PaddingBottom=UDim.new(0,8); p.Parent=f
            local ctl={}; function ctl:Set(t) lbl.Text=tostring(t) end; return ctl
        end

        function T:AddButton(o)
            local f=row(page,44); f.BackgroundColor3=C.accentDim
            local btn=Instance.new("TextButton"); btn.BackgroundTransparency=1; btn.Size=UDim2.fromScale(1,1); btn.Text=o.Name or ""
            btn.Font=Enum.Font.GothamBold; btn.TextSize=15; btn.TextColor3=C.text; btn.Parent=f
            btn.MouseButton1Click:Connect(function() if o.Callback then o.Callback() end end)
            local ctl={}; function ctl:Set() end; function ctl:SetText(t) btn.Text=tostring(t) end; return ctl
        end
        return T
        end

        function Window:CreateTab(name)
            local page=Instance.new("ScrollingFrame")
            page.Name=tostring(name or "Tab"); page.Size=UDim2.fromScale(1,1); page.BackgroundTransparency=1; page.BorderSizePixel=0
            page.ScrollBarThickness=3; page.ScrollBarImageColor3=C.accent; page.CanvasSize=UDim2.new(0,0,0,0)
            page.AutomaticCanvasSize=Enum.AutomaticSize.Y; page.Visible=false; page.Parent=pages
            local pl=Instance.new("UIListLayout"); pl.Padding=UDim.new(0,9); pl.SortOrder=Enum.SortOrder.LayoutOrder; pl.Parent=page
            local pp=Instance.new("UIPadding"); pp.PaddingLeft=UDim.new(0,12); pp.PaddingRight=UDim.new(0,12); pp.PaddingTop=UDim.new(0,10); pp.PaddingBottom=UDim.new(0,12); pp.Parent=page
            local btn=Instance.new("TextButton"); btn.AutomaticSize=Enum.AutomaticSize.X; btn.Size=UDim2.new(0,0,0,28)
            btn.BackgroundColor3=C.track; btn.TextColor3=C.text; btn.Font=Enum.Font.GothamMedium; btn.TextSize=14; btn.Text=tostring(name or "Tab"); btn.AutoButtonColor=false; btn.Parent=tabBar
            corner(btn,8); stroke(btn,C.accentDim,1)
            local bp=Instance.new("UIPadding"); bp.PaddingLeft=UDim.new(0,14); bp.PaddingRight=UDim.new(0,14); bp.Parent=btn
            tabButtons[page]=btn
            btn.MouseButton1Click:Connect(function() selectPage(page) end)
            tabCount=tabCount+1
            if tabCount==1 then selectPage(page) end
            return makeTab(page)
        end

        local nh=Instance.new("Frame"); nh.AnchorPoint=Vector2.new(1,1); nh.Position=UDim2.new(1,-12,1,-12); nh.Size=UDim2.fromOffset(300,420); nh.BackgroundTransparency=1; nh.Parent=sg
        local nl=Instance.new("UIListLayout"); nl.Padding=UDim.new(0,8); nl.VerticalAlignment=Enum.VerticalAlignment.Bottom; nl.HorizontalAlignment=Enum.HorizontalAlignment.Right; nl.Parent=nh
        function Window:Notify(o)
            local card=Instance.new("Frame"); card.Size=UDim2.new(1,0,0,0); card.AutomaticSize=Enum.AutomaticSize.Y; card.BackgroundColor3=C.panel; card.BorderSizePixel=0; card.Parent=nh
            corner(card,8); stroke(card,C.stroke,1)
            local p=Instance.new("UIPadding"); p.PaddingTop=UDim.new(0,10); p.PaddingBottom=UDim.new(0,10); p.PaddingLeft=UDim.new(0,10); p.PaddingRight=UDim.new(0,10); p.Parent=card
            local l=Instance.new("UIListLayout"); l.Padding=UDim.new(0,2); l.Parent=card
            local t=Instance.new("TextLabel"); t.BackgroundTransparency=1; t.Size=UDim2.new(1,0,0,18); t.Font=Enum.Font.GothamBold; t.TextSize=14; t.TextColor3=C.accent; t.TextXAlignment=Enum.TextXAlignment.Left; t.Text=(o and o.Title) or "Gaara"; t.Parent=card
            local b=Instance.new("TextLabel"); b.BackgroundTransparency=1; b.Size=UDim2.new(1,0,0,0); b.AutomaticSize=Enum.AutomaticSize.Y; b.Font=Enum.Font.Gotham; b.TextSize=13; b.TextColor3=C.text; b.TextWrapped=true; b.TextXAlignment=Enum.TextXAlignment.Left; b.Text=(o and o.Text) or ""; b.Parent=card
            task.delay((o and o.Duration) or 4,function() pcall(function() card:Destroy() end) end)
        end

        return Window
    end
    return lib
end
local Daley=buildUI()
local Window=Daley:CreateWindow({Name="TurboFist"})
local gui=Window.Gui
-- Folders (tabs), created in display order.
local tabAutofarm=Window:CreateTab("Autofarm")
local tabRaid=Window:CreateTab("Autoraid")
local tabAim=Window:CreateTab("Aim")
local tabMove=Window:CreateTab("Movement")
local tabReco=Window:CreateTab("No recoil")
local tabs=setmetatable({
    ["Autofarm"]=tabAutofarm, ["Combat"]=tabAutofarm, ["Lobby Loop"]=tabAutofarm, ["Rounds"]=tabAutofarm,
    ["Autoraid"]=tabRaid, ["Aim"]=tabAim, ["Movement"]=tabMove, ["No recoil"]=tabReco,
},{__index=function() return tabAutofarm end})
local controls={}
local function toggle(page,key,name,desc)
    local initial=enabled[key]==true
    controls[key]=tabs[page]:AddToggle({Name=name,Desc=desc,Flag=key,Default=initial,Callback=function(v) enabled[key]=v; save() end})
    enabled[key]=initial
    if controls[key]:Get()~=initial then controls[key]:Set(initial,true) end
end
local function setToggle(key,v) enabled[key]=v; if controls[key] then controls[key]:Set(v,true) end; save() end
local function on(key) return uiReady and enabled[key]==true end
-- A raid is actually in progress (its own game mode).
local function raidActive() return workspace:GetAttribute("RaidZustand")=="Kampf" end
-- Raid autofarm is active only while a raid is in progress.
local function raidFarming() return on("raidfarm") and raidActive() end
local function active(key)
    return on(key) or (on("loop") and (key=="farm" or key=="shoot" or key=="equip" or key=="gong"))
        or (on("farm") and (key=="shoot" or key=="equip"))
        or (on("raidaim") and raidActive() and (key=="shoot" or key=="equip"))
end
-- The flying hover-farm pipeline engages for normal farming AND raid farming.
local function farmEngaged() return active("farm") end
local function slider(page,key,name,min,max)
    tabs[page]:AddSlider({Name=name,Min=min,Max=max,Default=config[key],Flag=key,Callback=function(v) config[key]=v; if key=="level" then pendingWorld,pendingLevel=nil,nil end; save() end})
end
local function drop(page,key,name,options)
    tabs[page]:AddDropdown({Name=name,Options=options,Default=config[key],Flag=key,Display=(key=="world") and worldLabel or nil,Callback=function(v) config[key]=v; if key=="world" then pendingWorld,pendingLevel=nil,nil end; save() end})
end
local function info(page,text) return tabs[page]:AddLabel(text) end
local function button(page,text,fn) return tabs[page]:AddButton({Name=text,Callback=fn}) end
local status
local function notify(t) Window:Notify({Title="S0ftKillz",Text=t,Duration=4}) end
local function invoke(folder,name,...)
    local r=remote(folder,name)
    if not r or not r:IsA("RemoteFunction") then return nil end
    local ok,result=pcall(r.InvokeServer,r,...)
    if ok then return result end
end
local function fire(folder,name,...)
    local r=remote(folder,name)
    if r and r:IsA("RemoteEvent") then return pcall(r.FireServer,r,...) end
    return false
end
local function inGame() return not menuVisible() and (workspace:GetAttribute("Ingame")==true or workspace:GetAttribute("RaidZustand")=="Kampf") end
local function character()
    local ch=me.Character; local h=ch and ch:FindFirstChildOfClass("Humanoid")
    if h and h.Health>0 then return ch,h end
end
local function isWeapon(v)
    return v:IsA("Tool") and (type(v:GetAttribute("WeaponId"))=="string" or v:GetAttribute("_ammo")~=nil)
end
local function weapon()
    local ch=character()
    if not ch then return nil end
    for _,v in ipairs(ch:GetChildren()) do if isWeapon(v) then return v end end
end
local held
local function release()
    if held then pcall(held.Deactivate,held); held=nil end
end
local function rootPart()
    local ch,h=character()
    return ch and ch:FindFirstChild("HumanoidRootPart"),h,ch
end
local function valid(p)
    local z=p and p.Parent
    local h=z and z:FindFirstChildOfClass("Humanoid")
    return h and h.Health>0 and z:GetAttribute("Unverwundbar")~=true and z:IsDescendantOf(workspace)
end
local castGameRays,weaponConfig
local function combatModules()
    if not castGameRays then
        local blaster=RS:FindFirstChild("Blaster")
        local utility=blaster and blaster:FindFirstChild("Utility")
        local module=utility and utility:FindFirstChild("castRays")
        if module then local ok,v=pcall(require,module); if ok and type(v)=="function" then castGameRays=v end end
    end
    if not weaponConfig then
        local modules=RS:FindFirstChild("GameModules")
        local module=modules and modules:FindFirstChild("WeaponConfig")
        if module then local ok,v=pcall(require,module); if ok and type(v)=="table" then weaponConfig=v end end
    end
end
local function weaponNumber(tool,key,attr,fallback)
    if tool and weaponConfig and type(weaponConfig.Get)=="function" then
        local ok,v=pcall(weaponConfig.Get,tool,key,attr)
        if ok and type(v)=="number" and v>0 then return v end
    end
    local v=tool and tool:GetAttribute(attr)
    return type(v)=="number" and v>0 and v or fallback
end
local function shotParams()
    local rp=RaycastParams.new(); rp.FilterType=Enum.RaycastFilterType.Exclude; rp.IgnoreWater=true
    local excluded=Tags:GetTagged("RayExclude")
    for _,pl in ipairs(Players:GetPlayers()) do if pl.Character then table.insert(excluded,pl.Character) end end
    rp.FilterDescendantsInstances=excluded
    if me.Team and not me.Neutral then pcall(function() rp.CollisionGroup=me.Team.Name end) end
    return rp
end
local function shotHits(origin,p,tool)
    if not valid(p) then return false end
    local delta=p.Position-origin
    local range=weaponNumber(tool,"Range","range",350)
    if delta.Magnitude<.2 or delta.Magnitude>range then return false end
    local radius=weaponNumber(tool,"RayRadius","rayRadius",.4)
    if castGameRays then
        local ok,r=pcall(castGameRays,me,origin,{delta.Unit*math.min(range,delta.Magnitude+2)},radius)
        if ok and type(r)=="table" then
            local hit=r[1]
            return hit~=nil and hit.taggedHumanoid==p.Parent:FindFirstChildOfClass("Humanoid")
        end
    end
    local hit=workspace:Raycast(origin,delta.Unit*math.min(range,delta.Magnitude+2),shotParams())
    return hit~=nil and hit.Instance:IsDescendantOf(p.Parent)
end
local function aimPart(z,origin,tool)
    if not z then return nil end
    for _,name in ipairs({"Head","UpperTorso","Torso","HumanoidRootPart","LowerTorso"}) do
        local p=z:FindFirstChild(name)
        if p and p:IsA("BasePart") and shotHits(origin,p,tool) then return p end
    end
    local p=z.PrimaryPart
    if p and shotHits(origin,p,tool) then return p end
end
local function visible(p)
    local cam=workspace.CurrentCamera
    return cam~=nil and shotHits(cam.CFrame.Position,p,weapon())
end
-- Normal enemies: the regular wave zombies in workspace.Zombies. (Raid bosses live in
-- workspace.RaidKampf and are handled separately by the raid aim feature below.)
local function zombieList(root)
    local folder=workspace:FindFirstChild("Zombies")
    local list={}
    if not (folder and root) then return list end
    for _,z in ipairs(folder:GetChildren()) do
        if z:IsA("Model") then
            local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head")
            if p and p:IsA("BasePart") and valid(p) then table.insert(list,{part=p,distance=(p.Position-root.Position).Magnitude}) end
        end
    end
    table.sort(list,function(a,b) return a.distance<b.distance end)
    return list
end
-- Raid enemies: everything alive in workspace.RaidKampf (boss + its RaidDiener minions),
-- so the raid autofarm can clear the whole raid, not just the boss.
local function raidList(root)
    local folder=workspace:FindFirstChild("RaidKampf")
    local list={}
    if not (folder and root) then return list end
    for _,z in ipairs(folder:GetChildren()) do
        if z:IsA("Model") then
            local hum=z:FindFirstChildOfClass("Humanoid")
            local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head")
            if hum and hum.Health>0 and p and p:IsA("BasePart") and valid(p) then
                table.insert(list,{part=p,distance=(p.Position-root.Position).Magnitude})
            end
        end
    end
    table.sort(list,function(a,b) return a.distance<b.distance end)
    return list
end
-- Raid boss only (models in RaidKampf whose name contains "Boss"; minions excluded).
local function raidBossList(root)
    local folder=workspace:FindFirstChild("RaidKampf")
    local list={}
    if not (folder and root) then return list end
    for _,z in ipairs(folder:GetChildren()) do
        if z:IsA("Model") and string.find(string.lower(z.Name),"boss",1,true) then
            local hum=z:FindFirstChildOfClass("Humanoid")
            local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head")
            if hum and hum.Health>0 and p and p:IsA("BasePart") and valid(p) then
                table.insert(list,{part=p,distance=(p.Position-root.Position).Magnitude})
            end
        end
    end
    table.sort(list,function(a,b) return a.distance<b.distance end)
    return list
end
local function target(requireVisible)
    local root=rootPart(); local cam=workspace.CurrentCamera; local tool=weapon()
    for _,entry in ipairs(zombieList(root)) do
        if not requireVisible then return entry.part end
        if cam then local p=aimPart(entry.part.Parent,cam.CFrame.Position,tool); if p then return p end end
    end
end
-- Geometric aim part (no line-of-sight / shot check). Used as a fallback for the
-- visible aim lock so it still snaps to enemies whose custom rig or collision makes
-- the strict shot test fail - notably raid bosses. Aim lock only points the camera,
-- so it does not need a verified shot the way silent aim / auto-shoot do.
local function aimPartLoose(z)
    if not z then return nil end
    for _,name in ipairs({"Head","UpperTorso","Torso","HumanoidRootPart","LowerTorso"}) do
        local p=z:FindFirstChild(name)
        if p and p:IsA("BasePart") and valid(p) then return p end
    end
    return z.PrimaryPart
end
local function targetLoose()
    local root=rootPart(); if not root then return nil end
    local list=zombieList(root)
    if list[1] then return aimPartLoose(list[1].part.Parent) end
    return nil
end
-- Raid aim: target ONLY the raid boss. Boss models live in workspace.RaidKampf; the boss
-- is the model whose name contains "Boss" (its minions are named "RaidDiener" and are
-- deliberately ignored). Uses the strict shot part if available, else a geometric lock.
local function raidBossTarget()
    local root=rootPart(); if not root then return nil end
    local list=raidBossList(root)
    if not list[1] then return nil end
    local best=list[1].part.Parent
    local cam=workspace.CurrentCamera; local tool=weapon()
    if cam then local p=aimPart(best,cam.CFrame.Position,tool); if p then return p end end
    return aimPartLoose(best)
end
local chosen,locked,farmGoal=nil,nil,nil
local lastPlan=0
local rejectedPos,rejectedUntil=nil,0
local function positionAllowed(pos)
    return not rejectedPos or os.clock()>=rejectedUntil or (pos-rejectedPos).Magnitude>5
end
local function clearAt(pos,root,ch)
    local op=OverlapParams.new(); op.FilterType=Enum.RaycastFilterType.Exclude
    op.FilterDescendantsInstances={ch}; op.RespectCanCollide=true; op.MaxParts=1
    local size=Vector3.new(math.max(root.Size.X+1.5,3.5),math.max(root.Size.Y+3,5.5),math.max(root.Size.Z+1.5,3.5))
    return #workspace:GetPartBoundsInBox(CFrame.new(pos),size,op)==0
end
local function planFor(p,root,ch,tool)
    if not valid(p) then return nil end
    local base=p.Position
    local height=math.clamp(config.height,10,70)
    local head=ch:FindFirstChild("Head")
    local eyeOffset=head and math.clamp(head.Position.Y-root.Position.Y,1,4) or 2
    local cam=workspace.CurrentCamera
    if cam then
        local actual=cam.CFrame.Position-root.Position
        if actual.Magnitude<6 then eyeOffset=math.clamp(actual.Y,.5,5) end
    end
    local near=Vector3.new(root.Position.X-base.X,0,root.Position.Z-base.Z)
    local start=near.Magnitude>1 and math.atan2(near.Z,near.X) or 0
    if farmGoal and locked==p and (farmGoal-base).Magnitude<height+28 and positionAllowed(farmGoal) and clearAt(farmGoal,root,ch) then
        local part=aimPart(p.Parent,farmGoal+Vector3.new(0,eyeOffset,0),tool)
        if part then return farmGoal,part end
    end
    for _,rise in ipairs({0,8,16}) do
        for _,radius in ipairs({8,16}) do
            for i=0,7 do
                local angle=start+i*math.pi/4
                local pos=base+Vector3.new(math.cos(angle)*radius,height+rise,math.sin(angle)*radius)
                if positionAllowed(pos) and clearAt(pos,root,ch) then
                    local part=aimPart(p.Parent,pos+Vector3.new(0,eyeOffset,0),tool)
                    if part then return pos,part end
                end
            end
        end
    end
end
local function selectFarm(root,ch,tool)
    local candidates=zombieList(root)
    if valid(locked) then
        local pos,p=planFor(locked,root,ch,tool)
        if pos then return locked,pos,p end
    end
    for i=1,math.min(#candidates,4) do
        local enemy=candidates[i].part
        if enemy~=locked then
            local pos,p=planFor(enemy,root,ch,tool)
            if pos then return enemy,pos,p end
        end
    end
    return nil,nil,nil
end
local flightPart,flightAttachment,flightVelocity=nil,nil,nil
local hoverY=nil
local speedHumanoid,speedOriginal=nil,nil
local function clearFlight()
    if flightVelocity then flightVelocity:Destroy() end
    if flightAttachment then flightAttachment:Destroy() end
    flightPart,flightAttachment,flightVelocity=nil,nil,nil
    hoverY=nil
end
local function restoreSpeed()
    if speedHumanoid and speedHumanoid.Parent and speedOriginal then speedHumanoid.WalkSpeed=speedOriginal end
    speedHumanoid,speedOriginal=nil,nil
end
local function velocity(root,v)
    if flightPart~=root or not flightVelocity or not flightVelocity.Parent then
        clearFlight(); flightPart=root
        flightAttachment=Instance.new("Attachment"); flightAttachment.Name=ID; flightAttachment.Parent=root
        flightVelocity=Instance.new("LinearVelocity"); flightVelocity.Name=ID; flightVelocity.Attachment0=flightAttachment
        flightVelocity.RelativeTo=Enum.ActuatorRelativeTo.World; flightVelocity.MaxForce=math.huge; flightVelocity.Parent=root
    end
    flightVelocity.VectorVelocity=v
end
local function movementTick()
    local root,h=rootPart()
    if not root then clearFlight(); restoreSpeed(); return end
    local playMenu=pg:FindFirstChild("PlayMenue")
    if not inGame() and playMenu and playMenu:IsA("ScreenGui") and playMenu.Enabled then
        if flightPart then clearFlight() end
        return
    end
    if on("speedMode") then
        if speedHumanoid~=h then restoreSpeed(); speedHumanoid=h; speedOriginal=h.WalkSpeed end
        h.WalkSpeed=config.speed
    elseif speedHumanoid then restoreSpeed() end
    if farmEngaged() and inGame() and not endState and valid(locked) and farmGoal then
        local pos=farmGoal
        local flat=Vector3.new(locked.Position.X,pos.Y,locked.Position.Z)
        if (root.Position-pos).Magnitude>2 then
            if not clearAt(pos,root,root.Parent) then rejectedPos,rejectedUntil=pos,os.clock()+5; farmGoal=nil; locked=nil; chosen=nil; clearFlight(); return end
            root.CFrame=(flat-pos).Magnitude>.1 and CFrame.lookAt(pos,flat) or CFrame.new(pos)
            root.AssemblyLinearVelocity=Vector3.zero
        end
        velocity(root,Vector3.zero)
        root.AssemblyAngularVelocity=Vector3.zero
        return
    end
    if farmEngaged() and inGame() then
        if flightPart then clearFlight() end
        return
    end
    if on("loop") and not inGame() then
        if flightPart then clearFlight() end
        return
    end
    if on("fly") then
        local cam=workspace.CurrentCamera
        local move=h.MoveDirection
        local down=UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.LeftControl)
        local y=(UIS:IsKeyDown(Enum.KeyCode.Space) and 1 or 0)-(down and 1 or 0)
        if cam then velocity(root,Vector3.new(move.X,y,move.Z)*config.flySpeed) end
        return
    end
    if on("hover") then
        if flightPart~=root then clearFlight() end
        local y=hoverY or root.Position.Y
        velocity(root,Vector3.new(h.MoveDirection.X*h.WalkSpeed,math.clamp((y-root.Position.Y)*8,-35,35),h.MoveDirection.Z*h.WalkSpeed)); hoverY=y
        return
    end
    if flightPart then clearFlight() end
end
local renderName=ID.."_Aim"
Run:UnbindFromRenderStep(renderName)
Run:BindToRenderStep(renderName,Enum.RenderPriority.Last.Value-1,function(dt)
    if not alive or not inGame() or not (on("aim") or on("raidaim") or active("farm") or active("shoot")) or not valid(chosen) then return end
    local cam=workspace.CurrentCamera
    if cam and (cam.CFrame.Position-chosen.Position).Magnitude>.1 then
        cam.CFrame=CFrame.lookAt(cam.CFrame.Position,chosen.Position)
    end
end)
-- No recoil (manual): same idea as the external Reco tool — while the fire button is
-- held, pull the view down a few pixels on a timer so the recoil kick is cancelled.
-- Primary path uses the executor's relative mouse move (mousemoverel, like Reco's
-- SendInput). If the executor has no such function, it falls back to tilting the
-- camera down directly so it still works. Does NOT auto-shoot.
local mouseMove=(type(mousemoverel)=="function" and mousemoverel)
    or (syn and syn.mousemoverel) or (Input and Input.mousemoverel) or nil
task.spawn(function()
    while alive do
        if on("norecoil") and not menuVisible()
           and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
           and not UIS:GetFocusedTextBox() then
            local px=math.max(1,math.floor(tonumber(config.nrPixels) or 3))
            if type(mouseMove)=="function" then
                pcall(mouseMove,0,px)
            else
                local cam=workspace.CurrentCamera
                if cam then pcall(function() cam.CFrame=cam.CFrame*CFrame.Angles(-px*0.0016,0,0) end) end
            end
            task.wait(math.max(1,tonumber(config.nrTiming) or 15)/1000)
        else
            task.wait(0.03)
        end
    end
end)
local silentAvailable=false
local originalShoot=nil
local controller=nil
pcall(function()
    controller=require(RS:WaitForChild("Blaster",5):WaitForChild("Scripts",5):WaitForChild("BlasterController",5))
    if type(controller.shoot)~="function" then return end
    originalShoot=controller.shoot
    controller.shoot=function(self,...)
        local cam=workspace.CurrentCamera
        -- Silent aim (unchanged): redirect to the target, fire, restore the camera.
        if alive and on("silent") and inGame() then
            local t=valid(chosen) and chosen or target(true)
            if cam and t and visible(t) then
                local cf=cam.CFrame
                cam.CFrame=CFrame.lookAt(cf.Position,t.Position)
                local results=table.pack(pcall(originalShoot,self,...))
                if cam.Parent then cam.CFrame=cf end
                if not results[1] then error(results[2],0) end
                return table.unpack(results,2,results.n)
            end
        end
        return originalShoot(self,...)
    end
    silentAvailable=true
end)
local combatStatus={Set=function() end}
-- ===== Autofarm folder =====
-- One-tap quick farm: flips Full gameplay loop + Auto retry + Auto wave together.
local quickBtn
local function quickText(v) return v and "Quick farm: ON  (tap to stop)" or "Quick farm: OFF  (tap to start)" end
local function setQuick(v)
    setToggle("loop",v); setToggle("retry",v); setToggle("autowave",v)
    if quickBtn then quickBtn:SetText(quickText(v)) end
end
quickBtn=button("Autofarm","Quick farm: OFF  (tap to start)",function()
    setQuick(not (enabled.loop==true and enabled.retry==true and enabled.autowave==true))
end)
controls.quickKey=tabAutofarm:AddKeybind({Name="Quick farm toggle key",Default=config.quickKey or "T",Callback=function(k) config.quickKey=k; save() end})
config.quickKey=controls.quickKey:Get()
-- Controlled by the Quick farm key (T), shown directly under it:
toggle("Autofarm","loop","Full gameplay loop (teleport + hover autofarm)")
toggle("Autofarm","retry","Auto retry on defeat")
toggle("Autofarm","autowave","Auto wave (spam G)")
slider("Autofarm","height","Hover height",10,70)
-- World settings
info("Autofarm","—  World settings  —")
drop("Autofarm","world","Starting world",{"Welt1","Welt2","Welt3","Welt4","Welt5","Welt6","Welt7","Welt8"})
slider("Autofarm","level","Starting stage",1,10)
drop("Autofarm","difficulty","Difficulty",{"Normal","Hard","Nightmare"})
drop("Autofarm","cycle","After winning",{"Same stage","Next stage","Progress through worlds"})
local progressLabel=info("Autofarm","Progress target: "..worldLabel(config.world).." / Stage "..tostring(config.level))
drop("Autofarm","finish","Transition",{"Return to lobby","Direct replay / next"})
toggle("Autofarm","autoExecute","Auto execute + restore configs")
autoExecLabel=info("Autofarm",type(queueTeleport)=="function" and (continued and "Auto execute | settings resumed" or "Optional | enable to resume after server teleport") or "Auto execute unavailable: executor has no teleport queue")
-- Defeat / victory / lobby
info("Autofarm","—  Defeat / victory / lobby  —")
toggle("Autofarm","lobby","Auto return to lobby")
toggle("Autofarm","replay","Auto replay on victory")
button("Autofarm","Remember lobby entrance position",function()
    if inGame() then notify("Use this at the lobby entrance only."); return end
    local root=rootPart(); if not root then return end
    local p=root.Position; config.lobbyPoint={p.X,p.Y,p.Z}; save(); notify("Lobby entrance saved.")
end)
button("Autofarm","Clear saved lobby entrance",function() config.lobbyPoint=nil; save() end)
status=info("Autofarm",continued and "Resuming your selected settings..." or "Idle | choose settings, then enable Full gameplay loop")
-- ===== Autoraid folder =====
toggle("Autoraid","raidaim","Raid auto lock + shoot (boss only)")
toggle("Autoraid","raidfarm","Auto raid replay (Play Again on boss death)")
info("Autoraid","Locks and shoots the raid boss, then presses Play Again when it dies. Enter the raid yourself.")
-- ===== Aim folder =====
toggle("Aim","aim","Visible aim lock")
toggle("Aim","silent","Silent aim (normal shot redirect)")
info("Aim",silentAvailable and "Shot redirect available; server checks still apply." or "Shot redirect unavailable in this client; use aim lock.")
-- ===== Movement folder =====
toggle("Movement","fly","Fly mode + no clip","WASD / joystick to move, Space up, Shift down. Flies through walls.")
slider("Movement","flySpeed","Fly speed",15,120)
controls.flyKey=tabMove:AddKeybind({Name="Fly toggle key",Default=config.flyKey or "F",Callback=function(k) config.flyKey=k; save() end})
config.flyKey=controls.flyKey:Get()
-- ===== No recoil folder =====
toggle("No recoil","norecoil","No recoil (manual shooting)")
slider("No recoil","nrPixels","No-recoil strength (px down)",1,30)
slider("No recoil","nrTiming","No-recoil step timing (ms)",1,60)
local statWave,statGate,statEnemies,statGold,statBoss,statRaid,statPower
local function stub() return {Set=function() end} end
statWave,statGate,statEnemies,statGold,statBoss,statRaid,statPower=stub(),stub(),stub(),stub(),stub(),stub(),stub()
connect(UIS.InputBegan,function(input,gpe)
    if gpe then return end
    if input.UserInputType~=Enum.UserInputType.Keyboard then return end
    local k=input.KeyCode.Name
    if k==(config.flyKey or "F") then
        setToggle("fly",enabled.fly~=true)
    elseif k==(config.quickKey or "T") then
        setQuick(not (enabled.loop==true and enabled.retry==true and enabled.autowave==true))
    end
end)
listen("PlayMenue","Hinweis",function(message)
    if on("loop") or on("start") then notify(tostring(message)) end
    if waitingAction then waitingAction.retryAfter=os.clock()+5 end
end)
listen("Runde","Ende",function(event,data)
    if event=="Start" and type(data)=="table" and not menuVisible() then endState=data; voted=false; endAt=os.clock(); lastVoteAt=0; waitingAction=nil; lobbyReadyAt=nil; menuState=nil
    elseif event=="Schliessen" then endState=nil; voted=false; waitingAction=nil; lobbyReadyAt=nil end
end)
local function isGuiVisible(obj)
    local node=obj
    while node and node~=pg do
        if node:IsA("LayerCollector") then
            if not node.Enabled then return false end
        elseif node:IsA("GuiObject") then
            if not node.Visible then return false end
        end
        node=node.Parent
    end
    return true
end
local function clickButton(btn)
    if type(firesignal)=="function" then
        for _,sig in ipairs({"Activated","MouseButton1Click","MouseButton1Down","MouseButton1Up"}) do
            local ok,s=pcall(function() return btn[sig] end)
            if ok and s then pcall(firesignal,s) end
        end
    end
    if type(btn.Activate)=="function" then pcall(btn.Activate,btn) end
end
local lastSkipAt=0
local function skipAllTick()
    if not (on("loop") or on("lobby") or on("retry") or on("next") or on("replay")) then return end
    if os.clock()-lastSkipAt<0.5 then return end
    for _,inst in ipairs(pg:GetDescendants()) do
        if inst:IsA("GuiButton") and inst~=gui and not inst:IsDescendantOf(gui) and isGuiVisible(inst) then
            local match=string.lower(inst.Name):find("skip all",1,true)~=nil
            if not match and (inst:IsA("TextButton")) and string.lower(inst.Text):find("skip all",1,true) then
                match=true
            end
            if not match then
                for _,child in ipairs(inst:GetDescendants()) do
                    if child:IsA("TextLabel") and child.Visible and string.lower(child.Text):find("skip all",1,true) then
                        match=true; break
                    end
                end
            end
            if match then
                lastSkipAt=os.clock()
                clickButton(inst)
                return
            end
        end
    end
end
local function roundLocation(d)
    local n=tonumber(d.WeltNummer)
    local w=n and n>=1 and n<=8 and n%1==0 and ("Welt"..n) or lastSelectedWorld or config.world
    local l=tonumber(d.Level) or lastSelectedLevel or config.level
    return w,math.clamp(math.floor(l),1,10)
end
local function finishRound()
    if not endState or voted or os.clock()-endAt<8 then return end
    local results=pg:FindFirstChild("RundenEnde")
    if not results or not results.Enabled then return end
    local lobbyButton=results:FindFirstChild("Lobby",true)
    if not lobbyButton or not lobbyButton:IsA("GuiButton") then return end
    local node=lobbyButton
    while node and node~=results do
        if node:IsA("GuiObject") and not node.Visible then return end
        node=node.Parent
    end
    local d=endState
    local vote=nil
    local stopAtEnd=false
    if on("loop") then
        local w,l=roundLocation(d)
        local worldNumber=tonumber(w:match("^Welt(%d+)$"))
        local progressing=config.cycle~="Same stage"
        local crossWorld=config.cycle=="Progress through worlds"
        pendingWorld,pendingLevel=w,l
        if d.Gewonnen and progressing and not d.Endless and not d.Tutorial then
            if l<10 then
                pendingLevel=l+1
            elseif crossWorld and worldNumber and worldNumber<8 then
                pendingWorld,pendingLevel="Welt"..(worldNumber+1),1
            elseif crossWorld and worldNumber==8 then
                stopAtEnd=true
            end
        end
        local changedWorld=pendingWorld~=w
        local changedLevel=pendingLevel~=l
        if d.NurLobby or config.finish=="Return to lobby" or changedWorld or stopAtEnd then
            vote="Lobby"
        elseif d.Gewonnen and changedLevel and d.NaechstesLevel then
            vote="Next"
        elseif d.Gewonnen and changedLevel then
            vote="Lobby"
        else
            vote="Replay"
        end
        config.world,config.level=pendingWorld,pendingLevel
        progressLabel:Set("Progress target: "..worldLabel(config.world).." / Stage "..tostring(config.level))
        if stopAtEnd then
            progressLabel:Set("All 8 worlds completed | returning to lobby")
            setToggle("loop",false)
            setToggle("start",false)
        end
        save()
    elseif d.NurLobby and (on("lobby") or on("retry") or on("next") or on("replay")) then vote="Lobby"
    elseif not d.Gewonnen and on("retry") then vote="Replay"
    elseif on("lobby") then vote="Lobby"
    elseif d.Gewonnen and on("next") and d.NaechstesLevel then vote="Next"
    elseif d.Gewonnen and on("replay") then vote="Replay" end
    if vote then
        if os.clock()-lastVoteAt<4 then return end
        lastVoteAt=os.clock()
        if fire("Runde","Ende","Stimme",vote) then voted=true end
    end
end
local selectedQueue=nil
local function insideQueue(zone,root)
    local p=zone.CFrame:PointToObjectSpace(root.Position)
    local half=zone.Size/2
    return math.abs(p.X)<=half.X and math.abs(p.Z)<=half.Z and math.abs(p.Y)<=half.Y+2
end
local function queueZones()
    local zones,seen={},{}
    local function add(zone)
        if zone and zone:IsA("BasePart") and zone:IsDescendantOf(workspace) and not seen[zone] then
            seen[zone]=true; table.insert(zones,zone)
        end
    end
    for _,zone in ipairs(Tags:GetTagged("QueuePlatform")) do add(zone) end
    local lobby=workspace:FindFirstChild("Lobby")
    local folder=lobby and lobby:FindFirstChild("QueuePlattformen")
    if folder then
        for _,group in ipairs(folder:GetChildren()) do add(group:FindFirstChild("QueueZone")) end
    end
    return zones
end
local function eligibleQueue(zone)
    if not zone or not zone:IsDescendantOf(workspace) then return false end
    -- Nightmare uses its own entrance pads (tagged Bereich/AnzeigeSchwierigkeit == "Nightmare").
    -- When Nightmare is selected, ONLY those pads are valid; otherwise ONLY non-Nightmare pads.
    local isNightmare=zone:GetAttribute("Bereich")=="Nightmare" or zone:GetAttribute("AnzeigeSchwierigkeit")=="Nightmare"
    if config.difficulty=="Nightmare" then return isNightmare end
    return not isNightmare
end
local function findLobbyEntrance(root)
    local zones=queueZones()
    local best,dist=nil,math.huge
    if eligibleQueue(selectedQueue) then
        if insideQueue(selectedQueue,root) or (tonumber(selectedQueue:GetAttribute("AnzeigeSpieler")) or 0)==0 then
            return selectedQueue,#zones
        end
    end
    for _,zone in ipairs(zones) do
        if eligibleQueue(zone) then
            local occupied=tonumber(zone:GetAttribute("AnzeigeSpieler")) or 0
            if occupied==0 or insideQueue(zone,root) then
                local d=(root.Position-zone.Position).Magnitude
                if d<dist then best,dist=zone,d end
            end
        end
    end
    selectedQueue=best
    return best,#zones
end
local function teleportLobby(root,h,cf)
    clearFlight()
    h:Move(Vector3.zero,false)
    root.CFrame=cf
    root.AssemblyLinearVelocity=Vector3.zero
    root.AssemblyAngularVelocity=Vector3.zero
end
local function readDisplayedMenu()
    if not menuVisible() then return nil end
    local menu=pg:FindFirstChild("PlayMenue")
    local root=menu:FindFirstChild("Root")
    local stage=root and root:FindFirstChild("Stage")
    local banner=stage and stage:FindFirstChild("Banner")
    local worldLabel=banner and banner:FindFirstChild("Welt")
    local selection=stage and stage:FindFirstChild("Auswahl")
    local startButton=stage and stage:FindFirstChild("Start")
    local countdown=stage and stage:FindFirstChild("Countdown")
    if not (worldLabel and worldLabel:IsA("TextLabel") and selection and selection:IsA("TextLabel") and startButton and startButton:IsA("TextButton")) then return nil end
    local number=tonumber(worldLabel.Text:match("^World%s+(%d+)$"))
    local level,difficulty=selection.Text:match("^Level%s+(%d+),%s*(%a+)$")
    if not number or not level then return nil end
    local data={Welt="Welt"..number,Level=tonumber(level),Schwierigkeit=difficulty,IchBinHost=startButton.Visible,Spielbar=startButton.Text=="Start",CountdownBis=countdown and countdown.Visible and true or nil,Modus="Level",Offen=tonumber(level),Welten={},HardFrei={},fromGui=true}
    local blocks={}
    for _,child in ipairs(stage:GetChildren()) do
        if child.Name=="Block" and child:IsA("GuiObject") and child.Visible then table.insert(blocks,child) end
    end
    for _,block in ipairs(blocks) do
        for _,button in ipairs(block:GetChildren()) do
            local index=tonumber(button.Name:match("^Level_(%d+)$"))
            local lock=button:FindFirstChild("Schloss")
            if index and button:IsA("GuiButton") and button.Visible and lock and lock:IsA("GuiObject") and not lock.Visible then data.Offen=math.max(data.Offen,index) end
        end
    end
    for _,entry in ipairs({{"WeltZurueck",-1},{"WeltWeiter",1}}) do
        local arrow=banner:FindFirstChild(entry[1])
        local pic=arrow and arrow:FindFirstChild("Bild")
        if arrow and arrow.Visible and pic and pic:IsA("ImageLabel") and pic.ImageTransparency<0.1 then
            table.insert(data.Welten,{Name="Welt"..(number+entry[2]),Frei=true})
        end
    end
    return data
end
local function lobbyTick()
    local now=os.clock()
    if not (on("loop") or on("start")) then
        selectedQueue=nil; waitingAction=nil; lobbyReadyAt=nil; menuMissingAt=nil; startAttempts=0
        status:Set("Idle | choose settings, then enable Full gameplay loop"); return
    end
    local visibleMenu=menuVisible()
    if not visibleMenu and (inGame() or workspace:GetAttribute("RundeZustand")~=nil) then
        selectedQueue=nil; waitingAction=nil; lobbyReadyAt=nil; menuMissingAt=nil
        status:Set("Waiting for lobby | Ingame="..tostring(workspace:GetAttribute("Ingame")).." / round="..tostring(workspace:GetAttribute("RundeZustand")))
        return
    end
    if endState then
        if menuVisible() or voted then endState=nil; voted=false
        else status:Set("Waiting for round results to close"); return end
    end
    if not lobbyReadyAt then lobbyReadyAt=now end
    if now-lobbyReadyAt<3 then status:Set("Lobby loaded | allowing 3 seconds to settle"); return end
    local s=menuState
    if visibleMenu then
        local display=readDisplayedMenu()
        if type(s)~="table" then s=display
        elseif display and (display.Welt~=s.Welt or display.Level~=tonumber(s.Level) or display.Schwierigkeit~=s.Schwierigkeit or display.CountdownBis and not s.CountdownBis) and now-menuAt>1.5 then s=display end
    end
    if not visibleMenu or type(s)~="table" then
        if menuVisible() then
            menuMissingAt=menuMissingAt or now
            status:Set("Stage menu open | waiting for fresh server state")
            if on("loop") and now-menuMissingAt>8 and now-recoveryAt>12 then
                recoveryAt=now; menuMissingAt=nil; menuState=nil; waitingAction=nil
                fire("PlayMenue","Aktion","Verlassen",nil)
                status:Set("Refreshing stage menu | re-entering PLAY pad")
            end
            return
        end
        menuMissingAt=nil
        if now-recoveryAt<4 then return end
        if not on("loop") then status:Set("Waiting for you to enter a PLAY pad"); return end
        local root,h=rootPart()
        if not root or not h then status:Set("Waiting for character"); return end
        local zone,count=findLobbyEntrance(root)
        if zone then
            local label=tostring(zone:GetAttribute("PlatformId") or zone.Parent.Name)
            if insideQueue(zone,root) then
                status:Set("Inside PLAY pad "..label.." | waiting for server stage menu")
                if recoveryAt>0 and now-recoveryAt>=4 and now-recoveryAt<9 and now-lastEntrance>3 then
                    lastEntrance=now; recoveryAt=0
                    local out=zone.CFrame*CFrame.new(zone.Size.X/2+5,0,0)
                    teleportLobby(root,h,out)
                end
            else
                status:Set("Teleporting to PLAY pad "..label)
                if now-lastEntrance>3 then
                    lastEntrance=now
                    teleportLobby(root,h,CFrame.new(zone.Position)*root.CFrame.Rotation)
                end
            end
        else
            local p=config.lobbyPoint
            if count==0 and type(p)=="table" and type(p[1])=="number" and type(p[2])=="number" and type(p[3])=="number" then
                status:Set("Teleporting to saved entrance | no live queue zones found")
                if now-lastEntrance>3 then lastEntrance=now; teleportLobby(root,h,CFrame.new(p[1],p[2],p[3])*root.CFrame.Rotation) end
            elseif count==0 then status:Set("No PLAY queue zones loaded | waiting")
            else status:Set("All normal PLAY pads occupied | waiting for a free pad") end
        end
        return
    end
    menuMissingAt=nil
    if not s.IchBinHost then status:Set("Waiting for host permissions"); return end
    if s.CountdownBis then waitingAction=nil; startAttempts=0; status:Set("Starting selected stage | countdown confirmed"); return end
    if now-menuAt<1.5 then status:Set("Stage menu updated | allowing server state to settle"); return end
    if waitingAction then
        local a=waitingAction
        local confirmed=(a.name=="Welt" and s.Welt==a.value)
            or (a.name=="Level" and tonumber(s.Level)==a.value and s.Modus~="Endless")
            or (a.name=="Schwierigkeit" and s.Schwierigkeit==a.value)
        if confirmed and (menuRevision>a.revision or s.fromGui) then
            waitingAction=nil; lastAction=now
            status:Set("Confirmed "..a.name.." | waiting before next action"); return
        elseif now<math.max(a.at+8,a.retryAfter or 0) then
            status:Set("Waiting for server to confirm "..a.name.." "..tostring(a.value or "")); return
        else waitingAction=nil end
    end
    if now-lastAction<3 then return end
    local function send(action,value)
        lastAction=now
        waitingAction={name=action,value=value,at=now,revision=menuRevision}
        if not fire("PlayMenue","Aktion",action,value) then
            waitingAction=nil; status:Set("Could not send "..action.." | retrying")
        else status:Set("Requested "..action.." "..tostring(value or "").." | awaiting confirmation") end
    end
    if on("loop") then
        if config.difficulty=="Nightmare" then
            -- Nightmare uses its own entrance and has NO world/stage grid, so skip all the
            -- world/level gating. Just make sure the difficulty reads Nightmare (when the
            -- menu reports one at all), then fall through to pressing Start.
            if type(s.Schwierigkeit)=="string" and s.Schwierigkeit~="Nightmare" then send("Schwierigkeit","Nightmare"); return end
        else
            local wantWorld=pendingWorld or config.world
            local wantLevel=math.max(1,math.floor(tonumber(pendingLevel or config.level) or 1))
            if s.Welt~=wantWorld then
                local allowed=false
                for _,w in pairs(s.Welten or {}) do if w.Name==wantWorld and w.Frei then allowed=true; break end end
                if allowed then send("Welt",wantWorld); return end
                status:Set("Waiting for "..worldLabel(wantWorld).." unlock | target preserved"); return
            end
            local open=tonumber(s.Offen) or 0
            if open<1 then status:Set("Waiting for unlocked stages"); return end
            if wantLevel>open then
                status:Set("Stage "..wantLevel.." not unlocked yet | server allows "..open); return
            end
            if tonumber(s.Level)~=wantLevel or s.Modus=="Endless" then send("Level",wantLevel); return end
            if s.Schwierigkeit~=config.difficulty then
                local canSet=config.difficulty=="Normal"
                    or (config.difficulty=="Hard" and type(s.HardFrei)=="table" and s.HardFrei[wantLevel])
                if canSet then send("Schwierigkeit",config.difficulty); return end
                status:Set("Selected difficulty not confirmed unlocked; choose it manually"); return
            end
        end
    end
    local nightmare=config.difficulty=="Nightmare"
    if s.Spielbar==false and not nightmare then status:Set("Selected stage is not playable"); return end
    local screen=pg:FindFirstChild("PlayMenue")
    local uiRoot=screen and screen:FindFirstChild("Root")
    local stage=uiRoot and uiRoot:FindFirstChild("Stage")
    local startButton=stage and stage:FindFirstChild("Start")
    local startReady=startButton and startButton:IsA("TextButton") and startButton.Visible and startButton.Text=="Start"
    -- Nightmare's menu has no stage grid, so the normal Start-button check can't be found;
    -- fire the Start action anyway (throttled below) instead of waiting forever.
    if not startReady and not nightmare then status:Set("Waiting for enabled Start button"); return end
    lastSelectedWorld,lastSelectedLevel=s.Welt,tonumber(s.Level) or config.level
    if on("loop") then
        pendingWorld,pendingLevel=lastSelectedWorld,lastSelectedLevel
        config.world,config.level=pendingWorld,pendingLevel; save()
    end
    progressLabel:Set("Progress target: "..worldLabel(s.Welt).." / Stage "..tostring(s.Level))
    if startAttempts>=3 then
        status:Set("Start not confirmed after 3 attempts | check game notice; toggle loop off/on to retry")
        return
    end
    startAttempts=startAttempts+1
    send("Start",nil)
end
local function nearestGong()
    local ch=character(); local root=ch and ch:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local best,dist=nil,math.huge
    for _,g in ipairs(Tags:GetTagged("WellenGongModell")) do
        if g:IsA("Model") and g:IsDescendantOf(workspace) then
            local d=(g:GetPivot().Position-root.Position).Magnitude
            if d<dist then best,dist=g,d end
        end
    end
    return best
end
-- Rewards automation (bounty / wheel / starter crate / christmas / castle) removed with its UI.
local lastGong,lastPulse,lastEquip=0,0,0
local lastAmmo,lastAmmoChange=nil,0
local function combatMessage(message) combatStatus:Set(message) end
local function resetCombat()
    chosen,locked,farmGoal=nil,nil,nil
    lastPlan=0; lastAmmo=nil; lastAmmoChange=0; rejectedPos=nil; rejectedUntil=0
    release()
end
local function combatTick()
    if not (active("farm") or active("shoot") or on("aim") or on("raidaim") or on("silent") or active("equip")) then
        resetCombat(); combatMessage("Idle | enable autofarm or auto shoot"); return
    end
    if not inGame() or endState then resetCombat(); combatMessage("Waiting for battle"); return end
    local root,h,ch=rootPart()
    if not root then resetCombat(); combatMessage("Waiting for living character"); return end
    if workspace:GetAttribute("KarteFertig")==false then resetCombat(); combatMessage("Waiting for map loading"); return end
    combatModules()
    local tool=weapon()
    if not tool then
        release()
        if active("equip") and os.clock()-lastEquip>.1 then
            lastEquip=os.clock()
            local bp=me:FindFirstChildOfClass("Backpack")
            if bp then for _,t in ipairs(bp:GetChildren()) do if isWeapon(t) then h:EquipTool(t); break end end end
        end
        combatMessage("Waiting for equipped weapon"); return
    end
    if me:GetAttribute("WaffeBereit")==false then release(); combatMessage("Weapon controller loading"); return end
    local cam=workspace.CurrentCamera
    if not cam then release(); combatMessage("Waiting for camera"); return end
    if farmEngaged() then
        if not valid(locked) or not farmGoal or os.clock()-lastPlan>.01 then
            lastPlan=os.clock()
            locked,farmGoal,chosen=selectFarm(root,ch,tool)
        end
        if valid(locked) and farmGoal then
            chosen=aimPart(locked.Parent,cam.CFrame.Position,tool)
            if not chosen then
                release()
                combatMessage("Repositioning | searching for clear shot")
                if (root.Position-farmGoal).Magnitude<3 then
                    rejectedPos,rejectedUntil=farmGoal,os.clock()+5
                    lastPlan=0; farmGoal=nil
                end
                return
            end
        else
            chosen=target(true)
            if not chosen then release(); combatMessage("No clear hover point or living target | retrying"); return end
        end
    else
        locked,farmGoal=nil,nil
        local c=nil
        if on("raidaim") then c=raidBossTarget() end                       -- raid: boss only
        if not c and on("aim") then c=target(true) or targetLoose() end    -- normal enemies
        if not c and on("silent") then c=target(true) end
        chosen=c
    end
    if not chosen then release(); combatMessage("Waiting for visible zombies"); return end
    if not active("shoot") then release(); combatMessage("Tracking "..chosen.Parent.Name.." | auto shoot off"); return end
    if UIS:GetFocusedTextBox() then release(); combatMessage("Paused | text field focused"); return end
    local delta=chosen.Position-cam.CFrame.Position
    if delta.Magnitude<.2 or not shotHits(cam.CFrame.Position,chosen,tool) then
        release(); combatMessage("Shot obstructed | finding another position"); lastPlan=0; return
    end
    cam.CFrame=CFrame.lookAt(cam.CFrame.Position,chosen.Position)
    local now=os.clock()
    if held~=tool then release(); lastAmmo=nil; lastAmmoChange=now end
    local ammo=tool:GetAttribute("_ammo")
    if ammo~=lastAmmo then lastAmmo=ammo; lastAmmoChange=now end
    if not held then
        local ok,err=pcall(tool.Activate,tool)
        if not ok then combatMessage("Weapon activation failed: "..tostring(err)); return end
        held=tool; lastPulse=now
    elseif tool:GetAttribute("_reloading")~=true and now-lastPulse>.01 then
        lastPulse=now
        pcall(held.Deactivate,held); pcall(held.Activate,held)
    end
    combatMessage((tool:GetAttribute("_reloading")==true and "Reloading | " or "Attacking | ")..chosen.Parent.Name.." | ammo "..tostring(ammo or "?"))
end
local function gongTick()
    if not active("gong") or not inGame() or endState or workspace:GetAttribute("RundeGongStumm")~=false or os.clock()-lastGong<0.5 then return end
    local g=nearestGong()
    if g then
        local root,h=rootPart()
        if not root then return end
        local pos=g:GetPivot().Position
        if (root.Position-pos).Magnitude<=12 then
            lastGong=os.clock(); fire("Runde","GongTreffer",g,"Taste")
        elseif on("loop") and not valid(locked) then
            lastGong=os.clock(); h:MoveTo(pos)
        end
    end
end
-- Auto wave: fire a G tap every 0.5s in a battle (own toggle, NOT tied to the loop).
local lastG=0
local VIM=game:GetService("VirtualInputManager")
-- Real OS-level key functions (same mechanism the external Reco tool uses via SendInput).
-- Virtual-key code for G is 0x47.
local keyDown=keypress or (syn and syn.keypress) or (Input and Input.keypress)
local keyUp=keyrelease or (syn and syn.keyrelease) or (Input and Input.keyrelease)
local function tapG()
    task.spawn(function()
        if type(keyDown)=="function" and type(keyUp)=="function" then
            pcall(keyDown,0x47); task.wait(0.03); pcall(keyUp,0x47)      -- real key, like Reco
        else
            pcall(function()                                            -- engine-level fallback
                VIM:SendKeyEvent(true,Enum.KeyCode.G,false,game)
                task.wait(0.03)
                VIM:SendKeyEvent(false,Enum.KeyCode.G,false,game)
            end)
        end
    end)
end
local function gTick()
    if not on("autowave") or menuVisible() then return end
    if os.clock()-lastG<0.5 then return end
    lastG=os.clock()
    -- Fire the wave gong remote directly. This is a network call, so it keeps working
    -- even while the Roblox window is unfocused / alt-tabbed (key input does not).
    if not endState and workspace:GetAttribute("RundeGongStumm")==false then
        local g=nearestGong()
        if g then pcall(function() fire("Runde","GongTreffer",g,"Taste") end) end
    end
    -- Also tap G (focused case / anything the key does beyond the gong), Reco-style.
    tapG()
end
-- No clip is merged into Fly: while Fly mode is on, the character's collision is dropped
-- so you pass through walls; it is restored the moment Fly turns off.
local noclipParts={}
local function restoreNoclip()
    for p,orig in pairs(noclipParts) do if p and p.Parent then pcall(function() p.CanCollide=orig end) end end
    table.clear(noclipParts)
end
connect(Run.Stepped,function()
    if not alive then return end
    if on("fly") then
        local ch=me.Character
        if ch then
            for _,p in ipairs(ch:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    if noclipParts[p]==nil then noclipParts[p]=true end
                    p.CanCollide=false
                end
            end
        end
    elseif next(noclipParts) then
        restoreNoclip()
    end
end)
local function attr(n) return workspace:GetAttribute(n) end
local function show(v) return v==nil and "—" or tostring(v) end
local function updateStats()
    local wave,waves=attr("RundeWelle"),attr("RundeWellen")
    local hp,max=attr("TorLeben"),attr("TorMaxLeben")
    if (attr("TorAnzahl") or 1)>=2 then hp=(attr("TorLeben_1") or 0)+(attr("TorLeben_2") or 0); max=(attr("TorMaxLeben_1") or 0)+(attr("TorMaxLeben_2") or 0) end
    local total,defeated=attr("RundeGegnerGesamt"),attr("RundeGegnerBesiegt") or 0
    statWave:Set("Wave: "..show(wave).." / "..show(waves))
    statGate:Set("Castle health: "..show(hp).." / "..show(max))
    statEnemies:Set("Remaining enemies: "..show(type(total)=="number" and math.max(0,total-defeated) or nil))
    statGold:Set("Gold: "..show(me:GetAttribute("Gold")))
    statBoss:Set("Boss: "..show(attr("RundeBoss")))
    statRaid:Set("Raid: "..show(attr("RaidZustand")).." | "..show(attr("RaidBoss")))
    statPower:Set("Power: "..show(me:GetAttribute("GesamtPower")))
    if inGame() then status:Set("In battle | Wave "..show(wave).." / "..show(waves)) end
end
local function shutdown()
    if not alive then return end
    alive=false; release(); clearFlight(); restoreSpeed(); restoreNoclip(); Run:UnbindFromRenderStep(renderName)
    if controller and originalShoot then pcall(function() controller.shoot=originalShoot end) end
    for _,c in ipairs(connections) do pcall(c.Disconnect,c) end
end
env[ID]=shutdown
connect(gui.Destroying,shutdown)
connect(me.CharacterRemoving,function() resetCombat(); clearFlight(); restoreSpeed(); table.clear(noclipParts) end)
connect(Run.Heartbeat,function()
    if not alive then return end
    local ok,err=pcall(movementTick)
    if not ok then pcall(function() combatMessage("Movement error: "..tostring(err)) end) end
    local combatOK,combatErr=pcall(combatTick)
    if not combatOK then release(); pcall(function() combatMessage("Combat error: "..tostring(err)) end) end
    pcall(gTick)
end)
uiReady=true
save()
local wasInGame=false
local function stateTick()
    local nowInGame=inGame()
    if nowInGame and not wasInGame and not menuVisible() then
        menuState=nil; endState=nil; voted=false; resetCombat(); selectedQueue=nil; waitingAction=nil; lobbyReadyAt=nil; menuMissingAt=nil
        if pendingWorld then lastSelectedWorld=pendingWorld; lastSelectedLevel=pendingLevel end
    end
    wasInGame=nowInGame
    if nowInGame then
        local w=workspace:GetAttribute("RundeWelt")
        if type(w)=="string" then lastSelectedWorld=w end
        local stage=workspace:GetAttribute("RundeLevel")
        if type(stage)=="number" then lastSelectedLevel=stage end
    end
end
-- Auto raid replay: when a raid boss we were fighting dies, press Play Again (Nochmal)
-- once. Nothing else - no teleporting, no other buttons, no farming.
local raidArmed,raidDeadAt,lastRaidAgain=false,0,0
local function raidBossAlive()
    local folder=workspace:FindFirstChild("RaidKampf")
    if not folder then return false end
    for _,z in ipairs(folder:GetChildren()) do
        if z:IsA("Model") and string.find(string.lower(z.Name),"boss",1,true) then
            local hum=z:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health>0 then return true end
        end
    end
    return false
end
local function raidReplayTick()
    if not on("raidfarm") then raidArmed=false; raidDeadAt=0; return end
    if raidActive() and raidBossAlive() then raidArmed=true; raidDeadAt=0; return end -- fighting
    if not raidArmed then return end           -- never fought a boss this cycle: do nothing
    if raidBossAlive() then return end         -- a boss is up again (new raid): wait
    if raidDeadAt==0 then raidDeadAt=os.clock() end
    if os.clock()-raidDeadAt>15 then raidArmed=false; return end  -- give up if it won't start
    if os.clock()-lastRaidAgain>=1 then
        lastRaidAgain=os.clock()
        pcall(fire,"Raid","Wahl","Nochmal")    -- Play Again
    end
end
task.spawn(function()
    while alive do
        pcall(stateTick)
        pcall(skipAllTick)
        pcall(finishRound)
        local ok,err=pcall(lobbyTick)
        if not ok and (on("loop") or on("start")) then pcall(function() status:Set("Lobby error: "..tostring(err)) end) end
        pcall(gongTick); pcall(raidReplayTick); task.wait(.2)
    end
end)
task.spawn(function() while alive do pcall(updateStats); task.wait(1) end end)
