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
-- Access is gated by your Cloudflare key-worker. The public loader passes the user's
-- key + HWID; after each server teleport this script re-fetches ITSELF through the same
-- gate (so auto execute keeps working and stays key-locked).
-- Set WORKER_URL to your deployed Worker (see keysystem/SETUP.md).
local WORKER_URL="https://turbofist-keys.CHANGE-ME.workers.dev"
local KEY=(getgenv and getgenv().Key) or (_G and _G.Key) or ""
-- Testing fallback: while WORKER_URL is still CHANGE-ME (or no key is supplied), auto
-- execute re-downloads straight from this public raw URL instead of the key gate.
local PUBLIC_URL="https://raw.githubusercontent.com/Bublos/farm/main/RecoFarm.lua"
-- Optional UI background image. Host the PNG at BG_URL (same repo as this script); it is
-- downloaded once and shown via getcustomasset. Or paste a Roblox asset id into BG_IMAGE
-- (e.g. "rbxassetid://123"). If neither works, the UI falls back to the plain dark panel.
local BG_IMAGE=""
local BG_URL="https://raw.githubusercontent.com/Bublos/farm/main/bg.png"
local BG_W,BG_H=415,737   -- source pixel size of bg.png (used to crop with the face higher)
local resolveBG
do
local function bgDownload(u)
    local out
    pcall(function() out=game:HttpGet(u,true) end)
    if not out then pcall(function() out=game:HttpGetAsync(u) end) end
    if (not out) and syn and syn.request then pcall(function() out=syn.request({Url=u}).Body end) end
    if (not out) and type(request)=="function" then pcall(function() out=request({Url=u}).Body end) end
    return out
end
function resolveBG()
    if BG_IMAGE~="" then return BG_IMAGE end
    local gca=(type(getcustomasset)=="function" and getcustomasset)
        or (type(getsynasset)=="function" and getsynasset)
        or (syn and syn.getcustomasset)
    if not (gca and type(writefile)=="function") then return nil end
    local path="TurboFist_bg.png"
    if not (type(isfile)=="function" and isfile(path)) then
        local data=bgDownload(BG_URL)
        if not (data and #data>8 and data:byte(1)==137 and data:sub(2,4)=="PNG") then return nil end
        if not pcall(writefile,path,data) then return nil end
    end
    local oka,asset=pcall(gca,path)
    if oka and type(asset)=="string" then return asset end
    return nil
end
end
local env=(getgenv and getgenv()) or _G
if type(env[ID])=="function" then pcall(env[ID]) end
local alive=true
local connections={}
local function connect(signal,fn) local c=signal:Connect(fn); table.insert(connections,c); return c end
local config={speed=32,flySpeed=55,height=22,altitude=250,firerate=100,targetmode="Smart",stopWave=0,flyKey="F",quickKey="T",world="Welt1",level=1,difficulty="Normal",cycle="Next stage",finish="Return to lobby",worldMax=8,worldOpts={"Welt1","Welt2","Welt3","Welt4","Welt5","Welt6","Welt7","Welt8"},lobbyPoint=nil}
local enabled={}
local uiReady=false
local pendingWorld,pendingLevel=nil,nil
-- Show the game's internal world id ("Welt3") as plain English ("World 3") in the UI,
-- while keeping the real id as the stored value so the game logic still matches.
local function worldLabel(id)
    local n=tostring(id or ""):match("^Welt(%d+)$")
    return n and ("World "..n) or tostring(id)
end
-- Auto-detected worlds. config.worldMax = highest world seen (starts at the current max, 8);
-- config.worldOpts = the LIVE table the "Starting world" dropdown reads each time it opens, so
-- appending to it in place makes a new world selectable at once. Both live on config so they
-- persist across sessions and cost no extra local (we're at Lua's 200-per-function limit). When
-- a World 9 (etc.) ships, the menu state / lobby banner / round results reveal it and these grow
-- on their own - no code update needed.
local function scanWorlds(t)
    if type(t)~="table" then return end
    local function note(n)
        n=tonumber(n)
        if not n or n<1 or n%1~=0 or n>50 then return end  -- sanity clamp; ignore junk
        if n>config.worldMax then
            for k=config.worldMax+1,n do config.worldOpts[#config.worldOpts+1]="Welt"..k end
            config.worldMax=n
        end
    end
    note(t.WeltNummer); note(t.Nummer)
    if type(t.Welt)=="string" then note(t.Welt:match("Welt(%d+)")) end
    if type(t.Welten)=="table" then
        for _,e in ipairs(t.Welten) do
            if type(e)=="table" then
                local nm=e.Name or e.Welt
                if type(nm)=="string" then note(nm:match("Welt(%d+)")) end
                note(e.Nummer); note(e.WeltNummer)
            end
        end
    end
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
        -- After a teleport, re-run on the next server with the saved settings. Through the
        -- key gate once WORKER_URL + a key are set; otherwise straight from the public URL.
        local payload
        if WORKER_URL:find("CHANGE%-ME") or KEY=="" then
            payload="assert(loadstring(game:HttpGet("..string.format("%q",PUBLIC_URL)..")))(nil,"..string.format("%q",snapshot())..")"
        else
            local hwid=""
            pcall(function() hwid=game:GetService("RbxAnalyticsService"):GetClientId() end)
            local fetchURL=WORKER_URL.."?key="..KEY.."&hwid="..hwid
            payload="getgenv().Key="..string.format("%q",tostring(KEY))..";assert(loadstring(game:HttpGet("..string.format("%q",fetchURL)..")))(nil,"..string.format("%q",snapshot())..")"
        end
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
    scanWorlds(menuState)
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

        -- Optional background wallpaper (loaded from BG_URL/BG_IMAGE); panels go translucent when on.
        local wallOn=false
        do
            local bgId=resolveBG()
            if bgId then
                wallOn=true
                local wall=Instance.new("ImageLabel")
                wall.Name="Wallpaper"; wall.BackgroundTransparency=1; wall.Image=bgId
                wall.Size=UDim2.fromScale(1,1); wall.ZIndex=0; wall.Parent=root
                wall.ScaleType=Enum.ScaleType.Stretch
                local rectH=math.floor(BG_W*520/600+0.5)
                local rectY=math.clamp(math.floor((BG_H-rectH)/2+BG_H*0.11),0,BG_H-rectH)
                wall.ImageRectSize=Vector2.new(BG_W,rectH)
                wall.ImageRectOffset=Vector2.new(0,rectY)
                corner(wall,12)
                local tint=Instance.new("Frame")
                tint.Name="Tint"; tint.BackgroundColor3=Color3.fromRGB(8,6,10)
                tint.BackgroundTransparency=0.42; tint.BorderSizePixel=0
                tint.Size=UDim2.fromScale(1,1); tint.ZIndex=0; tint.Parent=root
                corner(tint,12)
            end
        end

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
            min=not min; content.Visible=not min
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
            f.BackgroundTransparency=(wallOn and 0.42 or 0.1); f.BorderSizePixel=0; f.Parent=parent; corner(f,10); stroke(f,C.accentDim,1); return f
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

        function T:AddInput(o)
            local f=row(page,52)
            local name=Instance.new("TextLabel"); name.BackgroundTransparency=1; name.Position=UDim2.fromOffset(14,0); name.Size=UDim2.new(1,-130,1,0)
            name.Font=Enum.Font.GothamMedium; name.TextSize=15; name.TextColor3=C.text; name.TextXAlignment=Enum.TextXAlignment.Left; name.Text=o.Name or ""; name.Parent=f
            local box=Instance.new("TextBox"); box.Size=UDim2.fromOffset(96,30); box.Position=UDim2.new(1,-110,0.5,-15)
            box.BackgroundColor3=C.track; box.Font=Enum.Font.GothamBold; box.TextSize=15; box.TextColor3=C.accent; box.ClearTextOnFocus=false
            box.PlaceholderText=o.Placeholder or ""; box.PlaceholderColor3=C.sub; box.Text=(o.Default~=nil and tostring(o.Default)) or ""; box.Parent=f; corner(box,8); stroke(box,C.stroke,1)
            local value=o.Default
            local ctl={}
            function ctl:Get() return value end
            function ctl:Set(v,skip) value=v; box.Text=tostring(v); if not skip and o.Callback then o.Callback(v) end end
            box.FocusLost:Connect(function()
                if o.Numeric then
                    local n=tonumber(box.Text); n=n and math.floor(n) or 0
                    if o.Min then n=math.max(n,o.Min) end
                    if o.Max then n=math.min(n,o.Max) end
                    value=n; box.Text=tostring(n)
                else value=box.Text end
                if o.Callback then o.Callback(value) end
            end)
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
local tabs=setmetatable({
    ["Autofarm"]=tabAutofarm, ["Combat"]=tabAutofarm, ["Lobby Loop"]=tabAutofarm, ["Rounds"]=tabAutofarm,
    ["Autoraid"]=tabRaid, ["Aim"]=tabAim, ["Movement"]=tabMove,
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
local function numinput(page,key,name,placeholder,maxv)
    tabs[page]:AddInput({Name=name,Numeric=true,Min=0,Max=maxv,Default=config[key],Placeholder=placeholder,Callback=function(v) config[key]=v; save() end})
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
-- Centre of the current battle area (average of living enemies), cached between waves.
local mapCenter
do
local lastCenter=nil
function mapCenter(root)
    local sum,count=Vector3.zero,0
    for _,src in ipairs({"Zombies","RaidKampf"}) do
        local f=workspace:FindFirstChild(src)
        if f then for _,z in ipairs(f:GetChildren()) do
            if z:IsA("Model") then
                local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head")
                if p and p:IsA("BasePart") and valid(p) then sum=sum+p.Position; count=count+1 end
            end
        end end
    end
    if count==0 then return lastCenter end
    lastCenter=sum/count
    return lastCenter
end
end
-- True geometric middle of the map: the centre of the largest flat "floor" part (the arena
-- ground). Found once and cached. This avoids the enemy-average drifting toward the spawn end.
local mapGeoCenter
do
local geoCenter=nil
function mapGeoCenter()
    if geoCenter then return geoCenter end
    local best,bestArea=nil,0
    for _,p in ipairs(workspace:GetDescendants()) do
        if p:IsA("BasePart") then
            local s=p.Size
            if s.Y<40 and s.X>40 and s.Z>40 then
                local area=s.X*s.Z
                if area>bestArea then best,bestArea=p,area end
            end
        end
    end
    if best then geoCenter=best.Position end
    return geoCenter
end
end
-- Shot-delivery decision. The map-centre perch and the raid boss are hit by silent aim
-- (shot redirect) with NO visible camera lock, when the client supports it.
local silentAvailable=false
local function silentShot()
    if not silentAvailable then return false end
    if farmEngaged() then return true end
    return on("raidaim")
end
-- Smart targeting: a boss (RaidKampf "RaidBoss", or any boss-named / boss-flagged model)
-- is focused first; only when no boss is alive does it drop to the nearest mob. Scans both
-- the normal Zombies folder and the raid RaidKampf folder.
local smartTarget,mapMid,pickTarget
do
local function isCrystal(z)
    -- The healing pillar the boss summons (e.g. "Heilsaeule") carries ZombieType="Boss". It is
    -- NOT the boss and shooting it is wasted, so it is excluded from all targeting. This is the
    -- only thing tagged ZombieType=Boss, so the tag is a reliable crystal marker across worlds.
    local zt=z:GetAttribute("ZombieType")
    return zt~=nil and tostring(zt):lower()=="boss"
end
-- Boss/elite enemies are the only ones that carry the Unverwundbar invuln-phase attribute at
-- all (false while vulnerable, true while shielded). Ordinary mobs don't have it (nil). That is
-- the cross-world, name-free boss marker. The healing crystal is handled separately (isCrystal).
local function isBoss(z)
    return not isCrystal(z) and z:GetAttribute("Unverwundbar")~=nil
end
local function targetable(z)
    -- Crystals must be destroyed to expose the boss, so they are always worth shooting.
    if isCrystal(z) then return true end
    -- Everything else: skip only while it is actually invulnerable.
    return z:GetAttribute("Unverwundbar")~=true
end
-- The base you defend is a Part named "Kern" under a "Marker" folder (<world>/Marker/Kern).
-- Several worlds can be loaded at once, so we pick the Kern NEAREST the live enemies (ref) —
-- that is guaranteed to be the active world's base, never an off-map one. Cached + throttled.
local kernCache,kernNext=nil,0
local function heartPos(ref)
    if kernCache and kernCache.Parent and (not ref or (kernCache.Position-ref).Magnitude<2500) then
        return kernCache.Position
    end
    if os.clock()<kernNext then return kernCache and kernCache.Parent and kernCache.Position or nil end
    kernNext=os.clock()+1
    local best,bestd=nil,math.huge
    for _,o in ipairs(workspace:GetDescendants()) do
        if o:IsA("BasePart") and o.Name=="Kern" and o.Parent and o.Parent.Name=="Marker" then
            local d=ref and (o.Position-ref).Magnitude or 0
            if d<bestd then best,bestd=o,d end
        end
    end
    if best then kernCache=best end
    return kernCache and kernCache.Position
end
-- Nearest living, shootable enemy to refPos whose model satisfies pred(). Crystals have no
-- Humanoid (they are built from "Kern" parts), so the part lookup falls back to any BasePart.
local function nearestOf(refPos,pred)
    local best,bestd=nil,math.huge
    for _,src in ipairs({"RaidKampf","Zombies"}) do
        local f=workspace:FindFirstChild(src)
        if f then for _,z in ipairs(f:GetChildren()) do
            if z:IsA("Model") and targetable(z) and pred(z) then
                local hum=z:FindFirstChildOfClass("Humanoid")
                local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head") or z:FindFirstChildWhichIsA("BasePart",true)
                if (not hum or hum.Health>0) and p and valid(p) then
                    local d=refPos and (p.Position-refPos).Magnitude or 0
                    if d<bestd then best,bestd=z,d end
                end
            end
        end end
    end
    return best
end
local function anyEnemy() return true end
-- Priority: 1) the boss's healing crystals (must die to expose the boss), 2) the boss / elite
-- while it is vulnerable (its invulnerable phase is skipped by targetable), 3) the mob CLOSEST
-- TO THE HEART (the Kern) — the one about to leak. Crystals/boss are picked nearest to you.
function smartTarget(root)
    if not root then return nil end
    local c=nearestOf(root.Position,isCrystal)
    if c then return aimPartLoose(c) end
    local b=nearestOf(root.Position,isBoss)
    if b then return aimPartLoose(b) end
    local m=nearestOf(heartPos(mapCenter(root)) or root.Position,anyEnemy)
    return m and aimPartLoose(m) or nil
end
-- Middle of the map, derived ONLY from live positions so it can never land off-map:
-- the midpoint between where the enemies currently are and the base (Kern) nearest them.
-- Waits for live enemies before anchoring; if no base is found it just stays over the enemies.
function mapMid(root)
    local center=mapCenter(root)           -- live enemy centroid (always on the active map)
    if not center then return nil end       -- no enemies yet -> wait, don't guess
    local heart=heartPos(center)            -- the Kern nearest the enemies = the live base
    if heart then
        local mid=(center+heart)/2
        if (mid-center).Magnitude<2500 then return mid end   -- sanity clamp near the action
    end
    return center
end
-- Target modes. Close = nearest enemy to you. Mouse = enemy nearest your crosshair/mouse.
local function nearestAny(root,refPos)
    refPos=refPos or root.Position
    local best,bestd=nil,math.huge
    for _,src in ipairs({"RaidKampf","Zombies"}) do
        local f=workspace:FindFirstChild(src)
        if f then for _,z in ipairs(f:GetChildren()) do
            if z:IsA("Model") and targetable(z) then
                local hum=z:FindFirstChildOfClass("Humanoid")
                local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head")
                if (not hum or hum.Health>0) and p and p:IsA("BasePart") and valid(p) then
                    local d=(p.Position-refPos).Magnitude
                    if d<bestd then best,bestd=z,d end
                end
            end
        end end
    end
    return best and aimPartLoose(best)
end
local function nearestMouse(root)
    local cam=workspace.CurrentCamera
    if not cam then return nil end
    local ok,mouse=pcall(function() return game:GetService("UserInputService"):GetMouseLocation() end)
    if not ok or not mouse then return nil end
    local inset=game:GetService("GuiService"):GetGuiInset()
    local mx,my=mouse.X-inset.X,mouse.Y-inset.Y
    local best,bestd=nil,math.huge
    for _,src in ipairs({"RaidKampf","Zombies"}) do
        local f=workspace:FindFirstChild(src)
        if f then for _,z in ipairs(f:GetChildren()) do
            if z:IsA("Model") and targetable(z) then
                local hum=z:FindFirstChildOfClass("Humanoid")
                local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head")
                if (not hum or hum.Health>0) and p and p:IsA("BasePart") and valid(p) then
                    local sp,onScreen=cam:WorldToViewportPoint(p.Position)
                    if onScreen and sp.Z>0 then
                        local dx,dy=sp.X-mx,sp.Y-my
                        local d=dx*dx+dy*dy
                        if d<bestd then best,bestd=z,d end
                    end
                end
            end
        end end
    end
    return best and aimPartLoose(best)
end
function pickTarget(root)
    if not root then return nil end
    local m=config.targetmode
    if m=="Close" then return nearestAny(root,root.Position) end
    if m=="Mouse" then return nearestMouse(root) or nearestAny(root,root.Position) end
    return smartTarget(root)   -- Smart (default): boss first, then mobs nearest the heart
end
end
local chosen,locked,farmGoal=nil,nil,nil
local perchAnchor,perchAnchorAlt=nil,nil   -- fixed perch spot, computed once per battle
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
-- Proc-spot (raids): both the <20-stud and >50-stud damage buffs can be up at once because a
-- raid boss is huge - its NEAREST part can be within 20 studs while its FARTHEST part is past
-- 50. The indicator shows this live; auto-park flies you to and holds the nearest such spot.
local raidParkGoal,updateProcIndicator,dodgeNow,safeGoal
do
-- Wrapped in build() so the many helper locals live in their own function scope, not the main
-- chunk (which is near Lua's 200-local-per-function limit).
local function build()
    local bothProcSpot
    local function nearestBoss(myPos)
        local f=workspace:FindFirstChild("RaidKampf"); if not f then return nil end
        local best,bd=nil,math.huge
        for _,z in ipairs(f:GetChildren()) do
            if z:IsA("Model") and string.find(string.lower(z.Name),"boss",1,true) then
                local hum=z:FindFirstChildOfClass("Humanoid")
                local p=z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChildWhichIsA("BasePart",true)
                -- No valid() here: we want the boss's position for distances/parking even while
                -- it is in an invulnerable (Unverwundbar) phase.
                if hum and hum.Health>0 and p and p:IsDescendantOf(workspace) then
                    local d=(p.Position-myPos).Magnitude
                    if d<bd then best,bd=z,d end
                end
            end
        end
        return best
    end
    -- Closest / farthest point ON a part's surface (OBB clamp) to a world point.
    local function closestOnPart(part,point)
        local lp=part.CFrame:PointToObjectSpace(point); local h=part.Size/2
        return part.CFrame:PointToWorldSpace(Vector3.new(
            math.clamp(lp.X,-h.X,h.X),math.clamp(lp.Y,-h.Y,h.Y),math.clamp(lp.Z,-h.Z,h.Z)))
    end
    local function farthestOnPart(part,point)
        local lp=part.CFrame:PointToObjectSpace(point); local h=part.Size/2
        return part.CFrame:PointToWorldSpace(Vector3.new(
            lp.X>=0 and -h.X or h.X, lp.Y>=0 and -h.Y or h.Y, lp.Z>=0 and -h.Z or h.Z))
    end
    -- All candidate distances from you to the boss: nearest/farthest SURFACE and nearest/farthest
    -- part CENTRE. (Boss root/centre distance is computed in the indicator.)
    local function nearFar(boss,myPos)
        local ns,nc,fs,fc=math.huge,math.huge,0,0
        for _,p in ipairs(boss:GetDescendants()) do
            if p:IsA("BasePart") then
                local ds=(closestOnPart(p,myPos)-myPos).Magnitude; if ds<ns then ns=ds end
                local df=(farthestOnPart(p,myPos)-myPos).Magnitude; if df>fs then fs=df end
                local dc=(p.Position-myPos).Magnitude
                if dc<nc then nc=dc end
                if dc>fc then fc=dc end
            end
        end
        return ns,nc,fs,fc
    end
    -- A spot ~14 studs off the near edge of the boss, on the side facing you, level with its
    -- centre: nearest part lands well under 20 and (for a boss wider than ~36 studs) the far
    -- side is past 50, so both windows open.
    -- Park goal = a spot just outside the boss on the bearing you're already standing (the simple,
    -- stable version - the metric-search one jumped around). Distance = boss radius + margin; the
    -- +18 is the old +14 plus the "2-5 studs further" you asked for.
    local function raidParkGoal(myPos)
        local boss=nearestBoss(myPos); if not boss then return nil end
        local rp=boss:FindFirstChild("HumanoidRootPart") or boss.PrimaryPart or boss:FindFirstChildWhichIsA("BasePart",true)
        if not rp then return nil end
        local center=rp.Position
        local ok,size=pcall(function() return boss:GetExtentsSize() end)
        local radius=(ok and size) and math.max(size.X,size.Z)/2 or 20
        local dir=myPos-center; dir=Vector3.new(dir.X,0,dir.Z)
        dir=dir.Magnitude>1 and dir.Unit or Vector3.new(0,0,1)
        return center+dir*(radius+18)+Vector3.new(0,2,0)
    end
    -- Auto-dodge: boss attack telegraphs are models named "Zone*" under workspace.RaidEffekte.
    -- They can be round discs OR long thin star beams, so we work from each telegraph PART's
    -- real geometry (its oriented box), not a circle - otherwise a long beam reads as a giant
    -- disc and we flee the whole arena. A spot is dangerous if it is within BUFFER of any
    -- telegraph part's surface (measured horizontally, at the part's own height).
    local BUFFER=11       -- clearance from a telegraph's edge for the danger test
    local MARGIN=6        -- extra clearance required of a LANDING spot (so we don't hop again)
    local MINPART=3.5     -- ignore decorative bits smaller than this (studs, horizontal)
    local function dangerParts()
        local f=workspace:FindFirstChild("RaidEffekte"); local out={}
        if not f then return out end
        for _,z in ipairs(f:GetChildren()) do
            if type(z.Name)=="string" and string.sub(z.Name,1,4)=="Zone" then
                for _,p in ipairs(z:GetDescendants()) do
                    if p:IsA("BasePart") and math.max(p.Size.X,p.Size.Z)>=MINPART then
                        out[#out+1]=p
                        if #out>=140 then return out end
                    end
                end
            end
        end
        return out
    end
    -- Horizontal distance from (px,pz) to the closest surface point of any telegraph part < reach?
    local function inside(px,pz,ps,extra)
        local reach=BUFFER+(extra or 0); reach=reach*reach
        for _,p in ipairs(ps) do
            if p.Parent then
                local lp=p.CFrame:PointToObjectSpace(Vector3.new(px,p.Position.Y,pz))
                local h=p.Size/2
                local cp=p.CFrame:PointToWorldSpace(Vector3.new(
                    math.clamp(lp.X,-h.X,h.X),math.clamp(lp.Y,-h.Y,h.Y),math.clamp(lp.Z,-h.Z,h.Z)))
                local dx,dz=cp.X-px,cp.Z-pz
                if dx*dx+dz*dz<reach then return true end
            end
        end
        return false
    end
    -- Nearest horizontal point to (px,pz) that clears every telegraph with MARGIN to spare.
    local function nearestSafe(px,pz,ps)
        for radius=8,180,6 do
            for i=0,23 do
                local a=(i/24)*2*math.pi
                local cx,cz=px+math.cos(a)*radius,pz+math.sin(a)*radius
                if not inside(cx,cz,ps,MARGIN) then return cx,cz end
            end
        end
        return px,pz
    end
    -- Ground height at (x,z): cast down past the dynamic stuff so we never land inside terrain.
    local function groundY(x,z,fromY)
        local rp=RaycastParams.new()
        rp.FilterType=Enum.RaycastFilterType.Exclude; rp.IgnoreWater=true
        local excl={me.Character}
        for _,n in ipairs({"RaidEffekte","Zombies","RaidKampf","GeschosseLokal","Schusseffekte"}) do
            local ff=workspace:FindFirstChild(n); if ff then excl[#excl+1]=ff end
        end
        rp.FilterDescendantsInstances=excl
        local hit=workspace:Raycast(Vector3.new(x,fromY+80,z),Vector3.new(0,-600,0),rp)
        return hit and hit.Position.Y
    end
    -- If a telegraph currently covers us, return a safe spot to TP to; else nil. Prefer the
    -- nearest safe point ON the boss's proc ring (same band auto-park uses) so the damage buff is
    -- kept; only if that whole ring is covered do we escape to the nearest safe spot anywhere.
    -- Nearest surface + farthest part-centre of a prebuilt parts list, from a candidate pos.
    local function nsfc(parts,pos)
        local ns,fc=math.huge,0
        for _,p in ipairs(parts) do
            local ds=(closestOnPart(p,pos)-pos).Magnitude; if ds<ns then ns=ds end
            local dc=(p.Position-pos).Magnitude; if dc>fc then fc=dc end
        end
        return ns,fc
    end
    -- Nearest position to myPos that passes BOTH buff checks, evaluated AT myPos's height (the live
    -- buff - and the readout you confirmed - measures from your ground position, not the boss's
    -- centre height, so we must search at the same Y). surface in [2,19] (inside 20, but not
    -- clipping into the body) AND farthest part-centre >=51. We sweep real distances out from the
    -- boss centre rather than guessing from its bounding box. If ps is given the spot must also be
    -- telegraph-clear. nudgeOut>0 pushes the result a few studs further from the boss (auto-park
    -- wants a little margin, not the inner edge) as long as it still passes. nil if none exists.
    function bothProcSpot(myPos,ps,nudgeOut)
        local boss=nearestBoss(myPos); if not boss then return nil end
        local rp=boss:FindFirstChild("HumanoidRootPart") or boss.PrimaryPart or boss:FindFirstChildWhichIsA("BasePart",true)
        if not rp then return nil end
        local center=rp.Position
        local parts={}
        for _,p in ipairs(boss:GetDescendants()) do if p:IsA("BasePart") then parts[#parts+1]=p end end
        if #parts==0 then return nil end
        local y=myPos.Y
        local best,bestD=nil,math.huge
        for i=0,23 do
            local a=(i/24)*2*math.pi
            local dx,dz=math.cos(a),math.sin(a)
            for dist=6,170,5 do
                local cx,cz=center.X+dx*dist,center.Z+dz*dist
                local ns,fc=nsfc(parts,Vector3.new(cx,y,cz))
                if ns>=2 and ns<=19 and fc>=51 and (not ps or not inside(cx,cz,ps,MARGIN)) then
                    local ex,ez=cx-myPos.X,cz-myPos.Z
                    local d=ex*ex+ez*ez
                    if d<bestD then bestD=d; best=Vector3.new(cx,y,cz) end
                end
            end
        end
        if best and nudgeOut and nudgeOut>0 then
            local dir=best-center; dir=Vector3.new(dir.X,0,dir.Z)
            if dir.Magnitude>0.1 then
                local cand=best+dir.Unit*nudgeOut
                local ns,fc=nsfc(parts,cand)
                if ns<=20 and fc>=51 and (not ps or not inside(cand.X,cand.Z,ps,MARGIN)) then best=cand end
            end
        end
        return best
    end
    -- If a telegraph covers us, TP to the nearest both-buff spot that is also telegraph-clear;
    -- only if none exists do we escape to the nearest safe spot (survive, lose the buff briefly).
    local function dodgeNow(myPos)
        local ps=dangerParts()
        if #ps==0 or not inside(myPos.X,myPos.Z,ps,0) then return nil end
        local spot=bothProcSpot(myPos,ps)
        local tx,ty,tz
        if spot then tx,ty,tz=spot.X,spot.Y,spot.Z
        else local sx,sz=nearestSafe(myPos.X,myPos.Z,ps); tx,ty,tz=sx,myPos.Y,sz end
        local gy=groundY(tx,tz,ty)
        if gy and ty<gy+3 then ty=gy+4 end   -- only lift when we'd clip/sink; keep height if flying
        return Vector3.new(tx,ty,tz)
    end
    -- Nudge a desired goal out of any telegraph (keeps auto-park from parking in the fire).
    local function safeGoal(pos)
        local ps=dangerParts()
        if #ps==0 or not inside(pos.X,pos.Z,ps,0) then return pos end
        local sx,sz=nearestSafe(pos.X,pos.Z,ps)
        return Vector3.new(sx,pos.Y,sz)
    end
    local gui,lbl
    local function ensureGui()
        if gui and gui.Parent then return end
        local host=(gethui and gethui()) or game:FindService("CoreGui") or pg
        gui=Instance.new("ScreenGui"); gui.Name=ID.."_Proc"; gui.ResetOnSpawn=false
        gui.IgnoreGuiInset=true; gui.Parent=host
        lbl=Instance.new("TextLabel"); lbl.Parent=gui
        lbl.Size=UDim2.new(0,330,0,96); lbl.Position=UDim2.new(0,20,0,180)
        lbl.BackgroundColor3=Color3.new(0,0,0); lbl.BackgroundTransparency=0.4
        lbl.TextColor3=Color3.new(1,1,1); lbl.Font=Enum.Font.Code; lbl.TextSize=15
        lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.TextYAlignment=Enum.TextYAlignment.Top
    end
    local function updateProcIndicator()
        if not on("procind") then if gui then gui:Destroy(); gui=nil; lbl=nil end return end
        ensureGui()
        local ch=me.Character
        local root=ch and (ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart)
        if not root then lbl.Text="PROC SPOT: no character"; return end
        local boss=nearestBoss(root.Position)
        if not boss then lbl.Text="PROC SPOT: no raid boss"; lbl.TextColor3=Color3.new(1,1,1); return end
        local ns,_,_,fc=nearFar(boss,root.Position)
        local both=ns<=20 and fc>=50
        lbl.Text=string.format("PROC SPOT - %s\nnear surf %.0f  (<20 %s)\nfar cen %.0f  (>50 %s)\n%s",
            boss.Name,ns,ns<=20 and "Y" or "n",fc,fc>=50 and "Y" or "n",
            both and ">> BOTH BUFFS UP <<" or "move to adjust")
        lbl.TextColor3=both and Color3.fromRGB(80,255,120) or Color3.fromRGB(255,220,120)
    end
    return raidParkGoal,updateProcIndicator,dodgeNow,safeGoal
end
raidParkGoal,updateProcIndicator,dodgeNow,safeGoal=build()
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
    -- Auto-dodge: if a red telegraph covers us, TP straight out. Runs whenever in-game (the
    -- telegraphs only exist in raids anyway), so a flickering RaidZustand can't delay the dodge.
    if on("autododge") and inGame() and not endState then
        local safe=dodgeNow(root.Position)
        if safe then
            root.CFrame=CFrame.new(safe)
            root.AssemblyLinearVelocity=Vector3.zero
            velocity(root,Vector3.zero)
            root.AssemblyAngularVelocity=Vector3.zero
            return
        end
    end
    -- Raid auto-park: hold the proc spot (nudged clear of any telegraph when auto-dodge is on).
    if inGame() and raidActive() and not endState then
        if on("procpark") then
            local goal=raidParkGoal(root.Position)
            if goal then
                if on("autododge") then goal=safeGoal(goal) end
                if (root.Position-goal).Magnitude>2 then
                    root.CFrame=CFrame.new(goal)
                    root.AssemblyLinearVelocity=Vector3.zero
                end
                velocity(root,Vector3.zero)
                root.AssemblyAngularVelocity=Vector3.zero
                return
            end
        end
    end
    local perching=farmEngaged() and silentAvailable and farmGoal~=nil
    if farmEngaged() and inGame() and not endState and farmGoal and (valid(locked) or perching) then
        local pos=farmGoal
        local flat=valid(locked) and Vector3.new(locked.Position.X,pos.Y,locked.Position.Z) or (pos+Vector3.new(0,0,-1))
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
    if silentShot() then return end   -- silent aim handles aiming; leave the camera free
    local cam=workspace.CurrentCamera
    if cam and (cam.CFrame.Position-chosen.Position).Magnitude>.1 then
        cam.CFrame=CFrame.lookAt(cam.CFrame.Position,chosen.Position)
    end
end)
local originalShoot=nil
local originalRecoil=nil
local controller=nil
pcall(function()
    controller=require(RS:WaitForChild("Blaster",5):WaitForChild("Scripts",5):WaitForChild("BlasterController",5))
    if type(controller.shoot)~="function" then return end
    if type(controller.recoil)=="function" then
        originalRecoil=controller.recoil
        controller.recoil=function(self,...)
            if on("nospread") then return end   -- no camera kick when pinpoint accuracy is on
            return originalRecoil(self,...)
        end
    end
    -- Silent aim (proven path): redirect the camera to the target for the one frame the shot
    -- is computed, fire, then restore it. Invisible on screen. Covers plain silent, the raid
    -- boss and the high perch. tpshot (below) can additionally relocate the shot origin.
    originalShoot=controller.shoot
    controller.shoot=function(self,...)
        local cam=workspace.CurrentCamera
        if alive and inGame() and (on("silent") or silentShot()) then
            local t=valid(chosen) and chosen or pickTarget(rootPart()) or (on("raidaim") and raidBossTarget()) or target(true)
            if cam and t and (silentShot() or visible(t)) then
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
-- No spread: getRayDirections(aimCF, rayCount, SPREAD, seed) scatters each pellet by
-- Random*SPREAD. Forcing SPREAD(p3)=0 makes every ray follow the aim exactly -> pinpoint,
-- for both normal and silent shots. The game still fires its own Shoot remote, so no
-- signature guessing. Falls back to zeroing the weapon's "spread" attribute if hookfunction
-- is unavailable.
pcall(function()
    local grd=require(RS.Blaster.Utility.getRayDirections)
    local hook=hookfunction or (syn and syn.hookfunction) or replaceclosure
    if hook and type(grd)=="function" then
        local orig
        orig=hook(grd,function(p1,p2,p3,p4)
            if on("nospread") then p3=0 end
            return orig(p1,p2,p3,p4)
        end)
    end
end)
-- Fire-rate boost: raise the equipped blaster's "rateOfFire" attribute. Tested: the server honours
-- up to 135% (anything above is client-visual only), so the slider and clamp stop there.
do
    local plr=game:GetService("Players").LocalPlayer
    local base=setmetatable({},{__mode="k"})   -- base[tool][attr] = original value
    -- This game rolls per-weapon stats and stores them as Rolled_* attributes on the Tool
    -- (Rolled_Spread, Rolled_RateOfFire, Rolled_RecoilMin/Max as Vector2, etc.).
    local function blasterTool()
        local function scan(c) if c then for _,t in ipairs(c:GetChildren()) do
            if t:IsA("Tool") and (t:GetAttribute("Rolled_RateOfFire")~=nil or t:GetAttribute("WeaponId")~=nil) then return t end end end end
        return scan(plr.Character) or scan(plr:FindFirstChild("Backpack"))
    end
    local function remember(t,name)            -- cache (once) and return the weapon's own value
        base[t]=base[t] or {}
        if base[t][name]==nil then base[t][name]=t:GetAttribute(name) end
        return base[t][name]
    end
    local function setAttr(t,name,v) if t:GetAttribute(name)~=v then pcall(function() t:SetAttribute(name,v) end) end end
    local function zeroLike(v)                  -- keep the attribute's own type when zeroing
        local ty=typeof(v)
        if ty=="Vector2" then return Vector2.zero elseif ty=="Vector3" then return Vector3.zero elseif ty=="number" then return 0 end
        return v
    end
    task.spawn(function()
        while task.wait(0.1) do
            local t=uiReady and blasterTool()
            if t then
                -- Fire rate: scale Rolled_RateOfFire up to the 135% the server will honour.
                local rof=remember(t,"Rolled_RateOfFire")
                if type(rof)=="number" and rof>0 then
                    local factor=math.clamp((tonumber(config.firerate) or 100)/100,1,1.35)
                    setAttr(t,"Rolled_RateOfFire", (factor<=1.0001) and rof or rof*factor)
                end
                -- No spread / full accuracy: zero the scatter (Accuracy stat -> 100) and the
                -- recoil range; restore the weapon's own values when turned off.
                local ns=on("nospread")
                for _,name in ipairs({"Rolled_Spread","Rolled_RecoilMin","Rolled_RecoilMax"}) do
                    local orig=remember(t,name)
                    if orig~=nil then setAttr(t,name, ns and zeroLike(orig) or orig) end
                end
            end
        end
    end)
end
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
toggle("Autofarm","loop","Full gameplay loop (teleport + high-perch autofarm)")
toggle("Autofarm","retry","Auto retry on defeat")
toggle("Autofarm","autowave","Auto wave (spam G)")
numinput("Autofarm","stopWave","Stop at wave (0 = off)","0")
slider("Autofarm","altitude","Farm altitude (how high)",80,600)
slider("Autofarm","height","Hover height (no-silent fallback)",10,70)
-- World settings
info("Autofarm","—  World settings  —")
drop("Autofarm","world","Starting world",config.worldOpts)   -- auto-grows as new worlds are detected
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
toggle("Autoraid","raidaim","Raid auto aim + shoot (boss only, silent)")
toggle("Autoraid","raidfarm","Auto raid replay (Play Again on win or defeat)")
toggle("Autoraid","procind","Proc-spot indicator (<20 & >50 dmg windows)")
toggle("Autoraid","procpark","Auto-park at the proc spot (farming raids)")
toggle("Autoraid","autododge","Auto-dodge boss attacks (red zone telegraphs)")
info("Autoraid","Silently shoots the raid boss (no camera lock), then presses Play Again when it dies. Proc-spot parks you where both damage buffs are up. Enter the raid yourself.")
-- ===== Aim folder =====
drop("Aim","targetmode","Target mode",{"Smart","Close","Mouse"})
toggle("Aim","aim","Visible aim lock")
toggle("Aim","silent","Silent aim (normal shot redirect)")
toggle("Aim","nospread","No spread (Accuracy 100, no recoil)")
slider("Aim","firerate","Fire rate boost %",100,135)
info("Aim",silentAvailable and "Shot redirect available; server checks still apply." or "Shot redirect unavailable in this client; use aim lock.")
-- ===== Movement folder =====
toggle("Movement","fly","Fly mode + no clip","WASD / joystick to move, Space up, Shift down. Flies through walls.")
slider("Movement","flySpeed","Fly speed",15,120)
controls.flyKey=tabMove:AddKeybind({Name="Fly toggle key",Default=config.flyKey or "F",Callback=function(k) config.flyKey=k; save() end})
config.flyKey=controls.flyKey:Get()
info("Movement","—  Visuals  —")
toggle("Movement","hidedrops","Hide item drop cards","Hides the new-item popups (PlayerGui.ItemKarten). You still get the items.")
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
    if event=="Start" and type(data)=="table" and not menuVisible() then endState=data; scanWorlds(data); voted=false; endAt=os.clock(); lastVoteAt=0; waitingAction=nil; lobbyReadyAt=nil; menuState=nil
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
    scanWorlds(d)                               -- learn the world count from what the game reports
    local n=tonumber(d.WeltNummer)
    local w=n and n>=1 and n%1==0 and ("Welt"..n) or lastSelectedWorld or config.world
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
            elseif crossWorld and worldNumber and worldNumber<config.worldMax then
                pendingWorld,pendingLevel="Welt"..(worldNumber+1),1
            elseif crossWorld and worldNumber and worldNumber>=config.worldMax then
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
            progressLabel:Set("All "..config.worldMax.." worlds completed | returning to lobby")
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
    scanWorlds(data)   -- the "next world" banner arrow reveals a newly released world exists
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
    perchAnchor,perchAnchorAlt=nil,nil   -- recompute the perch spot for the next battle
    lastPlan=0; lastAmmo=nil; lastAmmoChange=0; rejectedPos=nil; rejectedUntil=0
    release()
end
-- Stop-at-wave: the user types a wave number. pastStopNoSpawn() -> stop calling new waves
-- once we are on/after it; stopWaveHalt() -> stop shooting once that wave is cleared.
local pastStopNoSpawn,stopWaveHalt
do
    local function livingZombies()
        local n=0; local f=workspace:FindFirstChild("Zombies")
        if f then for _,z in ipairs(f:GetChildren()) do if z:IsA("Model") then
            local hum=z:FindFirstChildOfClass("Humanoid"); if (not hum or hum.Health>0) then n=n+1 end end end end
        return n
    end
    local function sw() return tonumber(config.stopWave) or 0 end
    local function cw() local w=workspace:GetAttribute("RundeWelle") return type(w)=="number" and w or nil end
    function pastStopNoSpawn() local s,w=sw(),cw() return s>0 and w~=nil and w>=s end
    function stopWaveHalt()
        local s,w=sw(),cw()
        if s<=0 or w==nil then return false end
        if w>s then return true end                     -- already advanced past the stop wave
        return w==s and livingZombies()==0              -- on the stop wave and it's cleared
    end
end
local function combatTick()
    if not (active("farm") or active("shoot") or on("aim") or on("raidaim") or on("silent") or active("equip")) then
        resetCombat(); combatMessage("Idle | enable autofarm or auto shoot"); return
    end
    if stopWaveHalt() then release(); combatMessage("Reached wave "..(tonumber(config.stopWave) or 0).." | stopped shooting"); return end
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
        if silentAvailable then
            -- Autofarm: teleport to the map-centre high perch ONCE, hold there, and let silent
            -- aim deliver the shots (boss first, then mobs nearest the heart). Anchor is cached
            -- so it never re-jumps; it only recomputes on a new battle or an altitude change.
            if not perchAnchor or perchAnchorAlt~=config.altitude then
                local mid=mapMid(root)              -- middle of the lane (Kern <-> zombie spawn)
                if mid then
                    local center=mapCenter(root)    -- raise height to clear the tallest enemies
                    local baseY=mid.Y
                    if center and center.Y>baseY then baseY=center.Y end
                    perchAnchor=Vector3.new(mid.X,baseY+math.clamp(config.altitude,80,600),mid.Z)
                    perchAnchorAlt=config.altitude
                end
            end
            if not perchAnchor then release(); combatMessage("Perch | locating map centre"); return end
            farmGoal=perchAnchor
            local tpart=pickTarget(root)
            locked=tpart            -- may be nil between waves; the perch is still held below
            chosen=tpart
            if not chosen then release(); combatMessage("Perched | waiting for targets"); return end
        else
            -- Fallback only when this client has no silent aim: old hover-near-mob farming.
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
        end
    else
        locked,farmGoal=nil,nil
        local c
        if on("raidaim") then c=raidBossTarget() or pickTarget(root)       -- raid: boss first (silent)
        else c=pickTarget(root) end                                        -- Smart / Close / Mouse
        if not c and on("aim") then c=target(true) or targetLoose() end
        if not c and on("silent") then c=target(true) end
        chosen=c
    end
    if not chosen then release(); combatMessage("Waiting for visible zombies"); return end
    if not active("shoot") then release(); combatMessage("Tracking "..chosen.Parent.Name.." | auto shoot off"); return end
    if UIS:GetFocusedTextBox() then release(); combatMessage("Paused | text field focused"); return end
    if not silentShot() then
        local delta=chosen.Position-cam.CFrame.Position
        if delta.Magnitude<.2 or not shotHits(cam.CFrame.Position,chosen,tool) then
            release(); combatMessage("Shot obstructed | finding another position"); lastPlan=0; return
        end
        cam.CFrame=CFrame.lookAt(cam.CFrame.Position,chosen.Position)
    end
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
-- Auto wave: fire the wave gong remote every 0.5s in a battle (own toggle, NOT tied to the
-- loop). The gong remote (Runde/GongTreffer) is the authoritative call that spawns the next
-- wave, so no key press is needed and it keeps working while the window is unfocused.
local lastG=0
local function gTick()
    if not on("autowave") or menuVisible() then return end
    if pastStopNoSpawn() then return end   -- stop calling new waves at the chosen wave
    if os.clock()-lastG<0.5 then return end
    lastG=os.clock()
    -- Fire the wave gong remote directly. This is a network call, so it keeps working
    -- even while the Roblox window is unfocused / alt-tabbed (key input does not).
    if not endState and workspace:GetAttribute("RundeGongStumm")==false then
        local g=nearestGong()
        if g then pcall(function() fire("Runde","GongTreffer",g,"Taste") end) end
    end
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
    pcall(function() local g=((gethui and gethui()) or game:FindService("CoreGui") or pg):FindFirstChild(ID.."_Proc"); if g then g:Destroy() end end)
    pcall(function() local ik=pg:FindFirstChild("ItemKarten"); if ik and ik:IsA("LayerCollector") then ik.Enabled=true end end)  -- restore drop cards
    if controller and originalShoot then pcall(function() controller.shoot=originalShoot end) end
    if controller and originalRecoil then pcall(function() controller.recoil=originalRecoil end) end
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
    pcall(updateProcIndicator)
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
-- Auto raid replay: once we've been in a raid fight, press Play Again (Nochmal) when the raid
-- ENDS - whether we won (boss died) or were defeated (we died, boss still up). Keying off the
-- raid ending (RaidZustand leaves "Kampf"), not the boss dying, is what makes defeat replay too.
-- Nothing else - no teleporting, no other buttons, no farming. Wrapped in a function so its state
-- locals live in their own scope, not the main chunk (which is at Lua's 200-local limit).
local raidReplayTick=(function()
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
    return function()
        if not on("raidfarm") then raidArmed=false; raidDeadAt=0; return end
        if raidActive() then                        -- a raid is running
            raidDeadAt=0                            -- fresh retry window for this fight
            if raidBossAlive() then raidArmed=true end  -- we're actually fighting a boss: arm
            return
        end
        -- Raid is NOT active: it ended (victory OR defeat) or we're in the lobby.
        if not raidArmed then return end            -- never fought this cycle: do nothing
        if raidDeadAt==0 then raidDeadAt=os.clock() end
        if os.clock()-raidDeadAt>15 then raidArmed=false; raidDeadAt=0; return end -- give up if stuck
        if os.clock()-lastRaidAgain>=1 then
            lastRaidAgain=os.clock()
            pcall(fire,"Raid","Wahl","Nochmal")     -- Play Again (works for win and defeat screens)
        end
    end
end)()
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
-- Hide new-item drop cards (PlayerGui.ItemKarten). The items are still received server-side; only
-- the on-screen popup is suppressed. ItemKarten is a ScreenGui, so toggling its Enabled hides the
-- whole card layer cleanly (and keeps hiding cards spawned while the toggle is on); if it is ever
-- a plain folder we destroy the card frames instead. No main-chunk locals (stays under the limit).
task.spawn(function()
    while alive do
        local ik=pg:FindFirstChild("ItemKarten")
        if ik then
            if ik:IsA("LayerCollector") then
                local want=not on("hidedrops")
                if ik.Enabled~=want then ik.Enabled=want end
            else
                if not ik:GetAttribute(ID.."_dh") then
                    ik:SetAttribute(ID.."_dh",true)
                    connect(ik.ChildAdded,function(c)
                        if on("hidedrops") and c:IsA("GuiObject") then task.defer(function() if c.Parent then c:Destroy() end end) end
                    end)
                end
                if on("hidedrops") then for _,c in ipairs(ik:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end end
            end
        end
        task.wait(.25)
    end
end)
