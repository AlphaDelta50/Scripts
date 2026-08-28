-- RSS Ball Tracker
task.spawn(function()
    if _G.BallTrackerRunning then _G.BallTrackerRunning=false task.wait(0.6) end
    _G.BallTrackerRunning=true

    local Players=game:GetService("Players")
    local RunService=game:GetService("RunService")
    local Workspace=game.Workspace
    local lp=Players.LocalPlayer
    local camera=Workspace.CurrentCamera
    
    -- Optimized Instance Caching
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
    
    -- Localized globals for micro-optimizations
    local mFloor = math.floor
    local mClamp = math.clamp
    local mAbs = math.abs
    local mMax = math.max

    -- Hardcoded Parameters
    local P={
        gravity = 111, -- Defaults to 4v4 mode
        bounce = 0.6, 
        friction = 0.7, 
        smoothing = .985,
        groundY = 0.21, 
        simHz = 120, 
        
        time = 4, 
        segments = 70, 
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

    -- Floating Statistics Window Setup
    local FX, FY, FW, FH = 350, 40, 310, 85
    local floatBg = Drawing.new("Square") floatBg.Position = Vector2.new(FX, FY) floatBg.Size = Vector2.new(FW, FH) floatBg.Filled = true floatBg.Color = Color3.fromRGB(15, 18, 24) floatBg.Transparency = 0.35 floatBg.Visible = true floatBg.ZIndex = 30
    local floatBorder = Drawing.new("Square") floatBorder.Position = Vector2.new(FX, FY) floatBorder.Size = Vector2.new(FW, FH) floatBorder.Filled = false floatBorder.Thickness = 1 floatBorder.Color = Color3.fromRGB(50, 60, 80) floatBorder.Visible = true floatBorder.ZIndex = 31
    local floatTitle = Drawing.new("Text") floatTitle.Text = "RSS Telemetry" floatTitle.Position = Vector2.new(FX + 10, FY + 6) floatTitle.Size = 13 floatTitle.Color = Color3.fromRGB(200, 220, 255) floatTitle.Outline = true floatTitle.Visible = true floatTitle.ZIndex = 32
    
    local stat1 = Drawing.new("Text") stat1.Position = Vector2.new(FX + 10, FY + 26) stat1.Size = 12 stat1.Color = Color3.fromRGB(255, 255, 255) stat1.Outline = true stat1.Visible = true stat1.ZIndex = 32
    local stat2 = Drawing.new("Text") stat2.Position = Vector2.new(FX + 10, FY + 44) stat2.Size = 12 stat2.Color = Color3.fromRGB(140, 255, 140) stat2.Outline = true stat2.Visible = true stat2.ZIndex = 32
    local stat3 = Drawing.new("Text") stat3.Position = Vector2.new(FX + 10, FY + 62) stat3.Size = 12 stat3.Color = Color3.fromRGB(140, 200, 255) stat3.Outline = true stat3.Visible = true stat3.ZIndex = 32

    -- Matcha UI Implementation (Settings Only)
    UI.AddTab("RSS Ball Tracker", function(tab)
        local sec = tab:Section("Prediction Settings", "Left")
        
        -- New Game Mode Toggle
        sec:Toggle("game_mode_7v7", "Enable 7v7 Mode", false, function(state)
            P.gravity = state and 85 or 111
        end)
        local modeKb = sec:Keybind("mode_kb", 0x00, "toggle")
        modeKb:AddToHotkey("7v7 Mode", "game_mode_7v7")
        
        sec:Toggle("paths_on", "Show Paths", P.showPred == 1, function(state)
            P.showPred = state and 1 or 0
        end)
        local pathsKb = sec:Keybind("paths_kb", 0x00, "toggle")
        pathsKb:AddToHotkey("Paths", "paths_on")
        
        sec:Toggle("rays_on", "Wall Rays", P.useRaycast == 1, function(state)
            P.useRaycast = state and 1 or 0
        end)
        local raysKb = sec:Keybind("rays_kb", 0x00, "toggle")
        raysKb:AddToHotkey("Wall Rays", "rays_on")

        sec:SliderFloat("time_sec", "Time (s)", 0.5, 6.0, P.time, "%.1f", function(val)
            P.time = val
        end)

        sec:SliderInt("segments_res", "Line Resolution", 20, 120, P.segments, function(val)
            P.segments = val
        end)

        sec:SliderInt("sim_hz", "Simulation Hz", 60, 240, P.simHz, function(val)
            P.simHz = val
        end)
    end)

    -- Pre-allocate RaycastParams outside the loop
    local sharedRayParams = RaycastParams.new()
    sharedRayParams.FilterType = Enum.RaycastFilterType.Exclude
    sharedRayParams.IgnoreWater = true

    local function predictBounces(pos, vel, steps, visualDt, params, radius, currentBall)
        local simHz = mClamp(mFloor(params.simHz + 0.5), 60, 240)
        local fixedDt = 3 / simHz
        local totalSimTime = steps * visualDt
        local totalSimSteps = mFloor(totalSimTime / fixedDt)
        
        local recordInterval = mMax(1, mFloor(totalSimSteps / steps))
        
        local bounces = {} 
        local path = {pos}
        local curPos = pos 
        local curVel = vel
        
        -- Update filter only when necessary
        if params.useRaycast == 1 and currentBall then
            sharedRayParams.FilterDescendantsInstances = {currentBall, lp.Character}
        end
        
        -- Pre-allocate gravity vector to avoid loop allocation
        local gravityStep = Vector3.new(0, params.gravity * fixedDt, 0)
        
        for i = 1, totalSimSteps do
            curVel = curVel - gravityStep
            
            local nextPos = curPos + curVel * fixedDt
            local bounced = false
            
            if params.useRaycast == 1 then
                local dir = nextPos - curPos
                if dir.Magnitude > 0.001 then
                    local res = Workspace:Raycast(curPos, dir, sharedRayParams)
                    if res and res.Position.Y > params.groundY + 0.05 then
                        nextPos = res.Position + res.Normal * BALL_RADIUS
                        bounces[#bounces + 1] = nextPos
                        bounced = true
                        
                        local n = res.Normal 
                        local dot = curVel:Dot(n) 
                        local refl = curVel - n*(2*dot)
                        refl = refl * params.bounce
                        curVel = refl
                        if #bounces > 4 then break end
                    end
                end
            end
            
            if nextPos.Y < params.groundY + radius then
                nextPos = Vector3.new(nextPos.X, params.groundY + radius, nextPos.Z)
                bounces[#bounces + 1] = nextPos
                bounced = true
                if #bounces > 4 then break end
                
                curVel = Vector3.new(curVel.X * params.friction, -curVel.Y * params.bounce, curVel.Z * params.friction)
                if mAbs(curVel.Y) < 1 and curVel.Magnitude < 3 then break end
            end
            
            curPos = nextPos 
            
            if i % recordInterval == 0 or bounced then
                path[#path + 1] = curPos
            end
            
            if curVel.Magnitude < 0.5 then break end
        end
        
        return path, bounces
    end
    
    local frame=0
    local conn
    conn=RunService.RenderStepped:Connect(function()
        if not _G.BallTrackerRunning then return end
        frame+=1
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
        
        -- Update Floating Window Telemetry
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
        local path, bounces = predictBounces(pos, vel, steps, dt, P, BALL_RADIUS, b)

        for _,d in ipairs(dots) do d.Visible=false end
        for i,bp in ipairs(bounces) do 
            if i<=#dots then 
                local sp,vis=WorldToScreen(bp) 
                if vis then 
                    local camPos = camera.CFrame.Position
                    local distance = (bp - camPos).Magnitude
                    local viewportSize = camera.ViewportSize
                    local scale = (viewportSize.Y * 0.5) / (distance * math.tan(math.rad(camera.FieldOfView * 0.5)))
                    local screenRadius = mMax(2, BALL_RADIUS * scale)
                    
                    dots[i].Position = sp 
                    dots[i].Radius = screenRadius
                    dots[i].Visible = true 
                end 
            end 
        end
        
        for i=1,MAX_LINES do pool[i].Visible=false end
        
        local lineIdx=0
        for i=1, #path-1 do
            if lineIdx >= MAX_LINES then break end
            
            local p0 = path[i]
            local p1 = path[i+1]
            local s0, v0 = WorldToScreen(p0)
            local s1, v1 = WorldToScreen(p1)
            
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
