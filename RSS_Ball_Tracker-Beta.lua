-- RSS Ball Tracker
task.spawn(function()
    if _G.BallTrackerRunning then _G.BallTrackerRunning=false task.wait(0.6) end
    _G.BallTrackerRunning=true

    local Players=game:GetService("Players")
    local RunService=game:GetService("RunService")
    local Workspace=game.Workspace
    local lp=Players.LocalPlayer
    local camera=Workspace.CurrentCamera
    local function getBall() return Workspace:FindFirstChild("ball") end
    local ball=getBall()
    if not ball then notify("Parabola","No ball at Workspace.ball",5) return end
    local BALL_RADIUS=ball.Size.X*0.5
    local function clamp(v,a,b) if v<a then return a elseif v>b then return b else return v end end
    local function lerp(a,b,t) return a + (b-a)*t end

    -- Hardcoded Parameters (simHz added)
    local P={
        gravity = 111, 
        bounce = 0.65, 
        friction = 0.7, 
        airDrag = 1, 
        smoothing = 0.95,
        groundY = 0.21, 
        simHz = 120, -- Default simulation tick rate
        
        time = 3.5, 
        segments = 70, 
        useRaycast = 1, 
        showPred = 1
    }

    local sliderDefs={
        {key="time", label="Time (s)", min=0.5,max=6,fmt="%.1f"},
        {key="segments", label="Line Resolution", min=20,max=120,fmt="%.0f"},
        {key="simHz", label="Simulation Hz", min=30,max=240,fmt="%.0f"} -- New Slider
    }
    
    local PX,PY,PW=18,18,280
    local PH=28 + #sliderDefs*36 + 72
    local SLX,SLW,SLH=PX+14,PW-28,6
    local HIT_H=18

    local MAX_LINES=120
    local pool={}
    for i=1,MAX_LINES do local l=Drawing.new("Line") l.Thickness=3 l.Transparency=.6 l.Visible=false l.ZIndex=50 l.Color=Color3.fromRGB(80,220,255) pool[i]=l end
    local dots={}
    for i=1,12 do local c=Drawing.new("Circle") c.Radius=12 c.Filled=false c.Thickness=2 c.NumSides=16 c.Color=Color3.fromRGB(255,60,60) c.Visible=false c.ZIndex=51 dots[i]=c end

    local panelBg=Drawing.new("Square") panelBg.Position=Vector2.new(PX,PY) panelBg.Size=Vector2.new(PW,PH) panelBg.Filled=true panelBg.Color=Color3.fromRGB(18,18,22) panelBg.Transparency=0.18 panelBg.Visible=true panelBg.ZIndex=10
    local panelBorder=Drawing.new("Square") panelBorder.Position=Vector2.new(PX,PY) panelBorder.Size=Vector2.new(PW,PH) panelBorder.Filled=false panelBorder.Thickness=1 panelBorder.Color=Color3.fromRGB(60,60,70) panelBorder.Visible=true panelBorder.ZIndex=10
    local title=Drawing.new("Text") title.Text="True Physics Path Tracker" title.Position=Vector2.new(PX+10,PY+7) title.Size=14 title.Color=Color3.fromRGB(255,255,255) title.Outline=true title.Visible=true title.ZIndex=11

    local sliders={}
    for i,def in ipairs(sliderDefs) do
        local y=PY+28+(i-1)*36
        local lab=Drawing.new("Text") lab.Text=def.label lab.Position=Vector2.new(SLX,y-14) lab.Size=12 lab.Color=Color3.fromRGB(200,200,210) lab.Outline=true lab.Visible=true lab.ZIndex=11
        local val=Drawing.new("Text") val.Text=string.format(def.fmt,P[def.key]) val.Position=Vector2.new(SLX+SLW-38,y-14) val.Size=12 val.Color=Color3.fromRGB(120,220,255) val.Outline=true val.Visible=true val.ZIndex=11
        local track=Drawing.new("Square") track.Position=Vector2.new(SLX,y) track.Size=Vector2.new(SLW,SLH) track.Filled=true track.Color=Color3.fromRGB(45,45,55) track.Visible=true track.ZIndex=11
        local fill=Drawing.new("Square") fill.Position=Vector2.new(SLX,y) fill.Filled=true fill.Color=Color3.fromRGB(80,180,255) fill.Visible=true fill.ZIndex=12
        local knob=Drawing.new("Circle") knob.Radius=7 knob.Filled=true knob.NumSides=16 knob.Color=Color3.fromRGB(220,240,255) knob.Visible=true knob.ZIndex=13
        sliders[i]={def=def,label=lab,valText=val,track=track,fill=fill,knob=knob,y=y,x=SLX,w=SLW}
    end
    
    local function updSlider(s) 
        local t=(P[s.def.key]-s.def.min)/(s.def.max-s.def.min) 
        t=clamp(t,0,1) 
        s.fill.Size=Vector2.new(t*s.w,SLH) 
        s.knob.Position=Vector2.new(s.x+t*s.w, s.y+SLH*0.5) 
        s.valText.Text=string.format(s.def.fmt,P[s.def.key]) 
        s.fill.Color=Color3.fromRGB(80,180,255) 
    end
    for _,s in ipairs(sliders) do updSlider(s) end

    local btnPred=Drawing.new("Square") btnPred.Position=Vector2.new(PX+14,PY+28+#sliderDefs*36+8) btnPred.Size=Vector2.new(125,22) btnPred.Filled=true btnPred.Color=Color3.fromRGB(40,120,80) btnPred.Visible=true btnPred.ZIndex=11
    local btnPredTxt=Drawing.new("Text") btnPredTxt.Text="Paths: ON" btnPredTxt.Position=Vector2.new(PX+22,PY+28+#sliderDefs*36+12) btnPredTxt.Size=12 btnPredTxt.Color=Color3.fromRGB(255,255,255) btnPredTxt.Outline=true btnPredTxt.Visible=true btnPredTxt.ZIndex=12
    local btnRay=Drawing.new("Square") btnRay.Position=Vector2.new(PX+PW-139,PY+28+#sliderDefs*36+8) btnRay.Size=Vector2.new(125,22) btnRay.Filled=true btnRay.Color=Color3.fromRGB(70,90,160) btnRay.Visible=true btnRay.ZIndex=11
    local btnRayTxt=Drawing.new("Text") btnRayTxt.Text="Wall Rays: ON" btnRayTxt.Position=Vector2.new(PX+PW-131,PY+28+#sliderDefs*36+12) btnRayTxt.Size=12 btnRayTxt.Color=Color3.fromRGB(255,255,255) btnRayTxt.Outline=true btnRayTxt.Visible=true btnRayTxt.ZIndex=12

    local infoBg=Drawing.new("Square") infoBg.Position=Vector2.new(PX, PY+PH+10) infoBg.Size=Vector2.new(360,70) infoBg.Filled=true infoBg.Color=Color3.fromRGB(10,14,20) infoBg.Transparency=0.2 infoBg.Visible=true infoBg.ZIndex=30
    local info1=Drawing.new("Text") info1.Position=Vector2.new(PX+8, PY+PH+16) info1.Size=13 info1.Color=Color3.fromRGB(255,255,255) info1.Outline=true info1.Visible=true info1.ZIndex=31
    local info2=Drawing.new("Text") info2.Position=Vector2.new(PX+8, PY+PH+34) info2.Size=13 info2.Color=Color3.fromRGB(140,255,140) info2.Outline=true info2.Visible=true info2.ZIndex=31
    local info3=Drawing.new("Text") info3.Position=Vector2.new(PX+8, PY+PH+52) info3.Size=12 info3.Color=Color3.fromRGB(140,200,255) info3.Outline=true info3.Visible=true info3.ZIndex=31

    local function predictBounces(pos, vel, steps, visualDt, params, radius)
        local simHz = math.clamp(math.floor(params.simHz + 0.5), 30, 240)
        local fixedDt = 1 / simHz
        local totalSimTime = steps * visualDt
        local totalSimSteps = math.floor(totalSimTime / fixedDt)
        
        local recordInterval = math.max(1, math.floor(totalSimSteps / steps))
        
        local bounces = {} 
        local path = {pos}
        local curPos = pos 
        local curVel = vel
        
        local rayParams 
        if params.useRaycast == 1 then 
            rayParams = RaycastParams.new() 
            rayParams.FilterDescendantsInstances = {getBall(), lp.Character} 
            rayParams.FilterType = Enum.RaycastFilterType.Exclude 
            rayParams.IgnoreWater = true 
        end
        
        for i = 1, totalSimSteps do
            curVel = curVel - Vector3.new(0, params.gravity * fixedDt, 0)
            curVel = curVel * params.airDrag 
            
            local nextPos = curPos + curVel * fixedDt
            local bounced = false
            
            -- 1. Wall Detection (Raycast)
            if params.useRaycast == 1 then
                local dir = nextPos - curPos
                if dir.Magnitude > 0.001 then
                    local res = Workspace:Raycast(curPos, dir, rayParams)
                    -- Ignore rays that land at or below the Ground Y plane
                    if res and res.Position.Y > params.groundY + 0.05 then
                        nextPos = res.Position + res.Normal * 0.12
                        bounces[#bounces + 1] = nextPos
                        bounced = true
                        
                        local n = res.Normal 
                        local dot = curVel:Dot(n) 
                        local refl = curVel - n*(2*dot)
                        refl = refl * params.bounce
                        curVel = refl
                        if #bounces > 8 then break end
                    end
                end
            end
            
            -- 2. Floor Detection (Ground Y)
            if nextPos.Y < params.groundY + radius then
                nextPos = Vector3.new(nextPos.X, params.groundY + radius, nextPos.Z)
                bounces[#bounces + 1] = nextPos
                bounced = true
                if #bounces > 8 then break end
                
                curVel = Vector3.new(curVel.X * params.friction, -curVel.Y * params.bounce, curVel.Z * params.friction)
                if math.abs(curVel.Y) < 1 and curVel.Magnitude < 3 then break end
            end
            
            curPos = nextPos 
            
            if i % recordInterval == 0 or bounced then
                path[#path + 1] = curPos
            end
            
            if curVel.Magnitude < 0.5 then break end
        end
        
        return path, bounces
    end
    
    local function pointInRect(px,py,rx,ry,rw,rh) return px>=rx and px<=rx+rw and py>=ry and py<=ry+rh end
    local function refreshBtns()
        btnPred.Color=P.showPred==1 and Color3.fromRGB(40,120,80) or Color3.fromRGB(90,40,40)
        btnPredTxt.Text=P.showPred==1 and "Paths: ON" or "Paths: OFF"
        btnRay.Color=P.useRaycast==1 and Color3.fromRGB(70,90,160) or Color3.fromRGB(80,80,80)
        btnRayTxt.Text=P.useRaycast==1 and "Wall Rays: ON" or "Wall Rays: OFF"
    end
    refreshBtns()
    
    local draggingIdx=nil; local lastDown=false; local frame=0
    local conn
    conn=RunService.RenderStepped:Connect(function()
        if not _G.BallTrackerRunning then return end
        frame+=1
        local b=getBall()
        if not b then
            info1.Text="Ball: NOT FOUND" info2.Text="" info3.Text=""
            for i=1,MAX_LINES do pool[i].Visible=false end for _,d in ipairs(dots) do d.Visible=false end return
        end
        local mx,my=0,0 pcall(function() local m=lp:GetMouse() mx=m.X my=m.Y end)
        local down=false pcall(function() down=ismouse1pressed() end)
        
        if down and not lastDown then
            if pointInRect(mx,my, btnPred.Position.X, btnPred.Position.Y,125,22) then P.showPred=1-P.showPred refreshBtns()
            elseif pointInRect(mx,my, btnRay.Position.X, btnRay.Position.Y,125,22) then P.useRaycast=1-P.useRaycast refreshBtns()
            else for i,s in ipairs(sliders) do if pointInRect(mx,my,s.x,s.y-6,s.w,HIT_H) then draggingIdx=i break end end end
        end
        if not down then draggingIdx=nil end lastDown=down
        
        if draggingIdx and down then
            local s=sliders[draggingIdx] local t=(mx - s.x)/s.w t=clamp(t,0,1)
            local v=s.def.min + t*(s.def.max-s.def.min) if s.def.key=="segments" or s.def.key=="simHz" then v=math.floor(v+0.5) end
            P[s.def.key]=v updSlider(s)
        end
        
        local pos=b.Position local vel=b.AssemblyLinearVelocity if vel.Magnitude<0.01 then vel=b.Velocity end
        local speed=vel.Magnitude local kmh=speed*1.008 local mph=kmh*0.621371
        
        infoBg.Visible=true info1.Visible=true info2.Visible=true info3.Visible=true
        info1.Text=string.format("POS (%.1f,%.1f,%.1f)  Ground %.2f",pos.X,pos.Y,pos.Z,P.groundY)
        info2.Text=string.format("VEL (%.1f,%.1f,%.1f)  %.1f stud/s (%.0f km/h)",vel.X,vel.Y,vel.Z,speed,kmh)
        info3.Text=string.format("PRED Hz=%.0f T=%.1fs %s",P.simHz,P.time, P.showPred==1 and "ON" or "OFF")
        
        if P.showPred==0 then for i=1,MAX_LINES do pool[i].Visible=false end for _,d in ipairs(dots) do d.Visible=false end return end
        
        local steps=clamp(math.floor(P.segments+0.5),20,MAX_LINES) local dt=P.time/steps if dt<0.01 then dt=0.01 end
        local path, bounces = predictBounces(pos, vel, steps, dt, P, BALL_RADIUS)

        for _,d in ipairs(dots) do d.Visible=false end
        for i,bp in ipairs(bounces) do 
            if i<=#dots then 
                local sp,vis=WorldToScreen(bp) 
                if vis then 
                    local camPos = camera.CFrame.Position
                    local distance = (bp - camPos).Magnitude
                    local viewportSize = camera.ViewportSize
                    local scale = (viewportSize.Y * 0.5) / (distance * math.tan(math.rad(camera.FieldOfView * 0.5)))
                    local screenRadius = math.max(2, BALL_RADIUS * scale)
                    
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
                ln.ZIndex = 50 
                ln.Thickness = 3
				ln.Transparency = .6
                ln.Color = Color3.fromRGB(60,230,255)
            end
        end
    end)
    
    task.spawn(function()
        while _G.BallTrackerRunning do task.wait(0.2) end
        if conn then conn:Disconnect() end
        for _,l in ipairs(pool) do pcall(function() l:Remove() end) end for _,d in ipairs(dots) do pcall(function() d:Remove() end) end
        pcall(function() panelBg:Remove() end) pcall(function() panelBorder:Remove() end) pcall(function() title:Remove() end)
        for _,s in ipairs(sliders) do pcall(function() s.label:Remove() end) pcall(function() s.valText:Remove() end) pcall(function() s.track:Remove() end) pcall(function() s.fill:Remove() end) pcall(function() s.knob:Remove() end) end
        pcall(function() btnPred:Remove() end) pcall(function() btnPredTxt:Remove() end) pcall(function() btnRay:Remove() end) pcall(function() btnRayTxt:Remove() end) pcall(function() hint:Remove() end)
        pcall(function() infoBg:Remove() end) pcall(function() info1:Remove() end) pcall(function() info2:Remove() end) pcall(function() info3:Remove() end)
        notify("Stopped",1)
    end)
    
    notify("RSS Ball Tracker Launched!","LuaU")
    _G.BallTrackerP=P
end)