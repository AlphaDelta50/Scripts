-- RSS Ball Tracker
task.spawn(function()
    if _G.BallTrackerRunning then _G.BallTrackerRunning=false task.wait(0.6) end
    _G.BallTrackerRunning=true

    local Players=game:GetService("Players")
    local RunService=game:GetService("RunService")
    local Workspace=game.Workspace
    local lp=Players.LocalPlayer
    local camera=Workspace.CurrentCamera
    
    local cachedBall = nil
    local function getBall()
        if not cachedBall or not cachedBall.Parent then
            cachedBall = Workspace:FindFirstChild("ball")
        end
        return cachedBall
    end

    local ball=getBall()
    if not ball then notify("Parabola","No ball at Workspace.ball",5) return end
    local BALL_RADIUS=ball.Size.X*0.5
    
    local mFloor = math.floor
    local mClamp = math.clamp
    local mAbs = math.abs
    local mMax = math.max

    -- Updated Physics Parameters
    local P={
        gravity = 90.0, 
        bounce = 0.6, 
        wallBounce = 0.675, -- Independent multiplier for vertical surfaces
        friction = 0.67, 
        smoothing = 0.9, 
        groundY = 6.945 - BALL_RADIUS, 
        simHz = 60, 
        
        time = 4.5, 
        segments = 35, 
        useRaycast = 1, 
        showPred = 1
    }

    local MAX_LINES=120
    local pool={}
    for i=1,MAX_LINES do 
        local l=Drawing.new("Line") 
        l.Thickness=3 
        l.Transparency=.6 
        l.Visible=false 
        l.ZIndex=50 
        l.Color=Color3.fromRGB(60,230,255) 
        pool[i]=l 
    end
    local dots={}
    for i=1,12 do 
        local c=Drawing.new("Circle") 
        c.Radius=12 
        c.Filled=false 
        c.Thickness=2 
        c.NumSides=16 
        c.Color=Color3.fromRGB(255,60,60) 
        c.Visible=false 
        c.ZIndex=51 
        dots[i]=c 
    end

    local FX, FY, FW, FH = 350, 40, 310, 85
    local floatBg = Drawing.new("Square") floatBg.Position = Vector2.new(FX, FY) floatBg.Size = Vector2.new(FW, FH) floatBg.Filled = true floatBg.Color = Color3.fromRGB(15, 18, 24) floatBg.Transparency = 0.35 floatBg.Visible = true floatBg.ZIndex = 30
    local floatBorder = Drawing.new("Square") floatBorder.Position = Vector2.new(FX, FY) floatBorder.Size = Vector2.new(FW, FH) floatBorder.Filled = false floatBorder.Thickness = 1 floatBorder.Color = Color3.fromRGB(50, 60, 80) floatBorder.Visible = true floatBorder.ZIndex = 31
    local floatTitle = Drawing.new("Text") floatTitle.Text = "RSS Telemetry" floatTitle.Position = Vector2.new(FX + 10, FY + 6) floatTitle.Size = 13 floatTitle.Color = Color3.fromRGB(200, 220, 255) floatTitle.Outline = true floatTitle.Visible = true floatTitle.ZIndex = 32
    
    local stat1 = Drawing.new("Text") stat1.Position = Vector2.new(FX + 10, FY + 26) stat1.Size = 12 stat1.Color = Color3.fromRGB(255, 255, 255) stat1.Outline = true stat1.Visible = true stat1.ZIndex = 32
    local stat2 = Drawing.new("Text") stat2.Position = Vector2.new(FX + 10, FY + 44) stat2.Size = 12 stat2.Color = Color3.fromRGB(140, 255, 140) stat2.Outline = true stat2.Visible = true stat2.ZIndex = 32
    local stat3 = Drawing.new("Text") stat3.Position = Vector2.new(FX + 10, FY + 62) stat3.Size = 12 stat3.Color = Color3.fromRGB(140, 200, 255) stat3.Outline = true stat3.Visible = true stat3.ZIndex = 32

    local W = {}

	local HttpService = game:GetService("HttpService")
	local configFilename = "RSS_Tracker_Binds.json"

	local function SaveConfig()
    	if not writefile then return end
    
    -- Query the current state of the keybind objects
    local config = {
        modeKey = W.modeKb:GetKey(),
        modeType = W.modeKb:GetType(),
        pathsKey = W.pathsKb:GetKey(),
        pathsType = W.pathsKb:GetType(),
        raysKey = W.raysKb:GetKey(),
        raysType = W.raysKb:GetType()
	    }
    
	    writefile(configFilename, HttpService:JSONEncode(config))
	end

	local function LoadConfig()
   	 if not (readfile and isfile and isfile(configFilename)) then return end
    
   	 local success, decoded = pcall(function()
        return HttpService:JSONDecode(readfile(configFilename))
   	 end)
    
    -- Apply the saved settings to the widgets
    if success and decoded then
        if decoded.modeKey then W.modeKb:SetKey(decoded.modeKey) end
        if decoded.modeType then W.modeKb:SetType(decoded.modeType) end

        if decoded.pathsKey then W.pathsKb:SetKey(decoded.pathsKey) end
        if decoded.pathsType then W.pathsKb:SetType(decoded.pathsType) end

        if decoded.raysKey then W.raysKb:SetKey(decoded.raysKey) end
        if decoded.raysType then W.raysKb:SetType(decoded.raysType) end
  	  end
	end

	UI.AddTab("RSS Ball Tracker", function(tab)
    	local sec = tab:Section("Prediction Settings", "Left")
    
    	sec:Toggle("game_mode_7v7", "Enable 7v7 Mode", false, function(state) end)
    	W.modeKb = sec:Keybind("mode_kb", 0x00, "toggle")
    	W.modeKb:AddToHotkey("7v7 Mode", "game_mode_7v7")
    
    	sec:Toggle("paths_on", "Show Paths", P.showPred == 1, function(state) end)
    	W.pathsKb = sec:Keybind("paths_kb", 0x00, "toggle")
    	W.pathsKb:AddToHotkey("Paths", "paths_on")
    
    	sec:Toggle("rays_on", "Wall Rays", P.useRaycast == 1, function(state) end)
    	W.raysKb = sec:Keybind("rays_kb", 0x00, "toggle")
    	W.raysKb:AddToHotkey("Wall Rays", "rays_on")

    	sec:SliderFloat("time_sec", "Time (s)", 0.5, 6.0, P.time, "%.1f", function(val) end)
    	sec:SliderInt("segments_res", "Line Resolution", 20, 120, P.segments, function(val) end)
    	sec:SliderInt("sim_hz", "Simulation Hz", 60, 240, P.simHz, function(val) end)
    
    	-- New Save/Load UI Section
    	local cfgSec = tab:Section("Config", "Right")
    	cfgSec:Button("Save Keybinds", function()
        SaveConfig()
    	end)
    	cfgSec:Button("Load Keybinds", function()
        	LoadConfig()
    	end)
    
    	-- Automatically load binds on startup
    	LoadConfig()
	end)

    local sharedRayParams = RaycastParams.new()
    sharedRayParams.FilterType = Enum.RaycastFilterType.Exclude
    sharedRayParams.IgnoreWater = true

    -- Cache invisible border walls (since CanQuery is false on barrier parts in RSS)
    local cachedBorderWalls = {}
    local function refreshBorderWalls()
        table.clear(cachedBorderWalls)
        local borders = Workspace:FindFirstChild("Ignore") and Workspace.Ignore:FindFirstChild("Borders")
        if not borders then
            borders = Workspace:FindFirstChild("Borders", true)
        end
        if borders then
            for _, child in ipairs(borders:GetChildren()) do
                if child:IsA("BasePart") and child.CanCollide then
                    local nameLower = child.Name:lower()
                    if not string.find(nameLower, "roof") and not string.find(nameLower, "bottom") and not string.find(nameLower, "gklimits") then
                        table.insert(cachedBorderWalls, {
                            part = child,
                            cf = child.CFrame,
                            size = child.Size
                        })
                    end
                end
            end
        end
    end
    refreshBorderWalls()

    -- Fast segment vs Oriented Bounding Box (OBB) intersection for border collision
    local function intersectSegmentOBB(p1, p2, cf, size, radius)
        local l1 = cf:PointToObjectSpace(p1)
        local l2 = cf:PointToObjectSpace(p2)
        local d = l2 - l1
        
        local hx = size.X * 0.5 + radius
        local hy = size.Y * 0.5 + radius
        local hz = size.Z * 0.5 + radius
        
        local tmin, tmax = 0, 1
        local normalLocal = Vector3.zero
        
        -- X slab
        if mAbs(d.X) < 1e-6 then
            if l1.X < -hx or l1.X > hx then return nil end
        else
            local ood = 1 / d.X
            local t1 = (-hx - l1.X) * ood
            local t2 = (hx - l1.X) * ood
            local sign = -1
            if t1 > t2 then t1, t2 = t2, t1 sign = 1 end
            if t1 > tmin then tmin = t1 normalLocal = Vector3.new(sign, 0, 0) end
            if t2 < tmax then tmax = t2 end
            if tmin > tmax then return nil end
        end
        
        -- Y slab
        if mAbs(d.Y) < 1e-6 then
            if l1.Y < -hy or l1.Y > hy then return nil end
        else
            local ood = 1 / d.Y
            local t1 = (-hy - l1.Y) * ood
            local t2 = (hy - l1.Y) * ood
            local sign = -1
            if t1 > t2 then t1, t2 = t2, t1 sign = 1 end
            if t1 > tmin then tmin = t1 normalLocal = Vector3.new(0, sign, 0) end
            if t2 < tmax then tmax = t2 end
            if tmin > tmax then return nil end
        end
        
        -- Z slab
        if mAbs(d.Z) < 1e-6 then
            if l1.Z < -hz or l1.Z > hz then return nil end
        else
            local ood = 1 / d.Z
            local t1 = (-hz - l1.Z) * ood
            local t2 = (hz - l1.Z) * ood
            local sign = -1
            if t1 > t2 then t1, t2 = t2, t1 sign = 1 end
            if t1 > tmin then tmin = t1 normalLocal = Vector3.new(0, 0, sign) end
            if t2 < tmax then tmax = t2 end
            if tmin > tmax then return nil end
        end
        
        if tmin >= 0 and tmin <= 1 then
            local hitLocal = l1 + d * tmin
            local hitWorld = cf:PointToWorldSpace(hitLocal)
            local normalWorld = cf:VectorToWorldSpace(normalLocal)
            return tmin, hitWorld, normalWorld
        end
        return nil
    end

    local function predictBounces(pos, vel, steps, visualDt, params, radius, currentBall)
        local simHz = mClamp(mFloor(params.simHz + 0.5), 60, 240)
        local fixedDt = 1 / simHz
        local totalSimTime = steps * visualDt
        local totalSimSteps = mFloor(totalSimTime / fixedDt)
        local recordInterval = mMax(1, mFloor(totalSimSteps / steps))
        
        local bounces = {} 
        local bounceIndices = {} 
        local path = {pos}
        local curPos = pos 
        local curVel = vel
        
        if params.useRaycast == 1 and currentBall then
            sharedRayParams.FilterDescendantsInstances = {currentBall, lp.Character}
        end
        
        local gravityStep = Vector3.new(0, params.gravity * fixedDt, 0)
        
        for i = 1, totalSimSteps do
            curVel = curVel - gravityStep
            
            local nextPos = curPos + curVel * fixedDt
            local bounced = false
            
            if params.useRaycast == 1 then
                local dir = nextPos - curPos
                if dir.Magnitude > 0.001 then
                    local closestT = 1
                    local hitPos = nil
                    local hitNormal = nil
                    
                    -- 1. Check analytical border walls (immune to CanQuery = false)
                    for bIdx = 1, #cachedBorderWalls do
                        local bw = cachedBorderWalls[bIdx]
                        local t, wPos, wNorm = intersectSegmentOBB(curPos, nextPos, bw.cf, bw.size, radius)
                        if t and t < closestT then
                            closestT = t
                            hitPos = wPos
                            hitNormal = wNorm
                        end
                    end
                    
                    -- 2. Check engine Raycast for other props/goalposts (up to closestT)
                    local rayLimit = dir * closestT
                    local res = Workspace:Raycast(curPos, rayLimit, sharedRayParams)
                    if res and res.Position.Y > params.groundY + 0.05 then
                        local rayDistFrac = (res.Position - curPos).Magnitude / dir.Magnitude
                        if rayDistFrac < closestT then
                            closestT = rayDistFrac
                            hitPos = res.Position
                            hitNormal = res.Normal
                        end
                    end
                    
                    -- Process wall/obstacle bounce if hit occurred above ground
                    if hitPos and hitPos.Y > params.groundY + 0.05 then
                        local n = hitNormal.Unit
                        -- Ensure normal opposes velocity vector
                        local dot = curVel:Dot(n)
                        if dot > 0 then
                            n = -n
                            dot = -dot
                        end
                        
                        nextPos = hitPos + n * radius
                        bounces[#bounces + 1] = nextPos
                        bounced = true
                        
                        local refl = curVel - n * (2 * dot)
                        local isWall = mAbs(n.Y) < 0.7 
                        local bFactor = isWall and params.wallBounce or params.bounce
                        
                        curVel = refl * bFactor
                        if #bounces > 3 then break end
                    end
                end
            end
            
            if nextPos.Y < params.groundY + radius then
                nextPos = Vector3.new(nextPos.X, params.groundY + radius, nextPos.Z)
                bounces[#bounces + 1] = nextPos
                bounced = true
                if #bounces > 3 then break end
                
                curVel = Vector3.new(curVel.X * params.friction, -curVel.Y * params.bounce, curVel.Z * params.friction)
                if mAbs(curVel.Y) < 1 and curVel.Magnitude < 3 then break end
            end
            
            curPos = nextPos 
            
            if i % recordInterval == 0 or bounced then
                path[#path + 1] = curPos
                if bounced then
                    bounceIndices[#bounces] = #path
                end
            end
            
            if curVel.Magnitude < 0.5 then break end
        end
        
        return path, bounces, bounceIndices
    end
    
    local smoothedBounces = {}
    local frame=0
    local conn
    conn=RunService.RenderStepped:Connect(function()
        if not _G.BallTrackerRunning then return end
        frame+=1
        
        if W.modeKb and W.pathsKb and W.raysKb then
            local ui_mode = UI.GetValue("game_mode_7v7")
            if ui_mode ~= nil then 
                local key = W.modeKb:GetKey()
                local isActive = (key == 0 or key == Enum.KeyCode.Unknown) or W.modeKb:IsEnabled()
                P.gravity = (ui_mode and isActive) and 90 or 111 
            end
            
            local ui_paths = UI.GetValue("paths_on")
            if ui_paths ~= nil then 
                local key = W.pathsKb:GetKey()
                local isActive = (key == 0 or key == Enum.KeyCode.Unknown) or W.pathsKb:IsEnabled()
                P.showPred = (ui_paths and isActive) and 1 or 0 
            end
            
            local ui_rays = UI.GetValue("rays_on")
            if ui_rays ~= nil then 
                local key = W.raysKb:GetKey()
                local isActive = (key == 0 or key == Enum.KeyCode.Unknown) or W.raysKb:IsEnabled()
                P.useRaycast = (ui_rays and isActive) and 1 or 0 
            end
        end
        
        local ui_wb = UI.GetValue("wall_bounce")
        if ui_wb ~= nil then P.wallBounce = ui_wb end
        local ui_time = UI.GetValue("time_sec")
        if ui_time ~= nil then P.time = ui_time end
        local ui_seg = UI.GetValue("segments_res")
        if ui_seg ~= nil then P.segments = ui_seg end
        local ui_hz = UI.GetValue("sim_hz")
        if ui_hz ~= nil then P.simHz = ui_hz end
        
        local b=getBall()
        
        if not b then
            floatBg.Visible = true
            floatBorder.Visible = true
            floatTitle.Visible = true
            stat1.Visible = true stat1.Text = "Status: Ball NOT FOUND"
            stat2.Visible = false
            stat3.Visible = false
            for i=1,MAX_LINES do pool[i].Visible=false end 
            for _,d in ipairs(dots) do d.Visible=false end 
            return
        end
        
        local pos=b.Position 
        local vel=b.AssemblyLinearVelocity if vel.Magnitude<0.01 then vel=b.Velocity end
        local speed=vel.Magnitude 
        local kmh=speed*1.008 
        
        floatBg.Visible = true
        floatBorder.Visible = true
        floatTitle.Visible = true
        stat1.Visible = true
        stat2.Visible = true
        stat3.Visible = true
        stat1.Text = string.format("POS: %.1f, %.1f, %.1f", pos.X, pos.Y, pos.Z)
        stat2.Text = string.format("VEL: %.1f stud/s (%.0f km/h)", speed, kmh)
        stat3.Text = string.format("PRED Hz: %.0f | Time: %.1fs | Grav: %.0f", P.simHz, P.time, P.gravity)
        
        if P.showPred==0 then 
            for i=1,MAX_LINES do pool[i].Visible=false end 
            for _,d in ipairs(dots) do d.Visible=false end 
            return 
        end
        
        local steps=mClamp(mFloor(P.segments+0.5),20,MAX_LINES) 
        local dt=P.time/steps if dt<0.01 then dt=0.01 end
        local path, bounces, bounceIndices = predictBounces(pos, vel, steps, dt, P, BALL_RADIUS, b)

        for i, targetBp in ipairs(bounces) do
            if not smoothedBounces[i] then
                smoothedBounces[i] = targetBp
            else
                if (smoothedBounces[i] - targetBp).Magnitude > 15 then
                    smoothedBounces[i] = targetBp
                else
                    smoothedBounces[i] = smoothedBounces[i]:Lerp(targetBp, 1 - P.smoothing)
                end
            end
        end
        for i = #bounces + 1, #smoothedBounces do smoothedBounces[i] = nil end

        local smoothedPath = {path[1]}
        local prevPathIdx = 1
        local prevRawPos = path[1]
        local prevSmoothPos = path[1]
        
        for k = 1, #bounces do
            local currPathIdx = bounceIndices[k]
            local rawPos = bounces[k]
            local smoothPos = smoothedBounces[k]
            
            if currPathIdx and currPathIdx > prevPathIdx then
                for j = prevPathIdx + 1, currPathIdx do
                    local t = (j - prevPathIdx) / (currPathIdx - prevPathIdx)
                    local offsetStart = prevSmoothPos - prevRawPos
                    local offsetEnd = smoothPos - rawPos
                    local currentOffset = offsetStart:Lerp(offsetEnd, t)
                    smoothedPath[j] = path[j] + currentOffset
                end
            end
            
            prevPathIdx = currPathIdx or prevPathIdx
            prevRawPos = rawPos
            prevSmoothPos = smoothPos
        end
        
        local finalOffset = prevSmoothPos - prevRawPos
        for j = prevPathIdx + 1, #path do
            smoothedPath[j] = path[j] + finalOffset
        end

        for _,d in ipairs(dots) do d.Visible=false end
        for i, bp in ipairs(smoothedBounces) do 
            if i<=#dots then 
                local sp,vis=WorldToScreen(bp) 
                if vis then 
                    local camPos = camera.CFrame.Position
                    local distance = (bp - camPos).Magnitude
                    local viewportSize = camera.ViewportSize
                    local scale = (viewportSize.Y * 0.5) / (distance * math.tan(math.rad(camera.FieldOfView * 0.5)))
                    
                    dots[i].Position = sp 
                    dots[i].Radius = mMax(2, BALL_RADIUS * scale)
                    dots[i].Visible = true 
                end 
            end 
        end
        
        for i=1,MAX_LINES do pool[i].Visible=false end
        
        local lineIdx=0
        for i=1, #smoothedPath-1 do
            if lineIdx >= MAX_LINES then break end
            
            local s0, v0 = WorldToScreen(smoothedPath[i])
            local s1, v1 = WorldToScreen(smoothedPath[i+1])
            
            if v0 and v1 then
                lineIdx += 1 
                local ln = pool[lineIdx]
                ln.From = Vector2.new(s0.X, s0.Y) 
                ln.To = Vector2.new(s1.X, s1.Y)
                ln.Visible = true 
            end
        end
    end)
    
    task.spawn(function()
        while _G.BallTrackerRunning do task.wait(0.2) end
        if conn then conn:Disconnect() end
        
        UI.RemoveTab("RSS Tracker")
        for _,l in ipairs(pool) do pcall(function() l:Remove() end) end 
        for _,d in ipairs(dots) do pcall(function() d:Remove() end) end
        
        pcall(function() floatBg:Remove() end)
        pcall(function() floatBorder:Remove() end)
        pcall(function() floatTitle:Remove() end)
        pcall(function() stat1:Remove() end)
        pcall(function() stat2:Remove() end)
        pcall(function() stat3:Remove() end)
        
        notify("Stopped",1)
    end)
    
    notify("RSS Ball Tracker Launched!","LuaU")
    _G.BallTrackerP=P
end)
