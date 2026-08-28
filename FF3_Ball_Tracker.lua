local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local workspace = game:GetService("Workspace")
local lp = Players.LocalPlayer

-- ==========================================
-- CONFIGURATION
-- ==========================================
local CONFIG = {
    Gravity = Vector3.new(0, -28.5, 0), 
    TimeStep = 0.05, 
    LineSegments = 100,
    LineColor = Color3.fromRGB(0, 255, 150),
    LineThickness = 2,
    BallNames = {"Football", "Ball"},
    DisableBelowY = 0 -- Hides the prediction if the ball falls below the map
}

-- ==========================================
-- DRAWING POOL
-- ==========================================
local linePool = {}
for i = 1, CONFIG.LineSegments do
    local line = Drawing.new("Line")
    line.Thickness = CONFIG.LineThickness
    line.Color = CONFIG.LineColor
    line.Visible = false
    linePool[i] = line
end

local function findActiveBall()
    for _, name in ipairs(CONFIG.BallNames) do
        local ball = workspace:FindFirstChild(name)
        if ball and ball:IsA("BasePart") then
            return ball
        end
    end
    return nil
end

local running = true
local conn

local lastBall = nil
local initialPos = Vector3.new()
local initialTime = 0

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude

-- ==========================================
-- MAIN RENDER LOOP
-- ==========================================
conn = RunService.RenderStepped:Connect(function()
    if not running then return end
    
    -- Check Matcha UI Toggle
    if UI.GetValue("esp_on") == false then
        for i = 1, CONFIG.LineSegments do
            linePool[i].Visible = false
        end
        lastBall = nil
        return
    end
    
    local ball = findActiveBall()
    
    if not ball then
        for i = 1, CONFIG.LineSegments do
            linePool[i].Visible = false
        end
        lastBall = nil
        return
    end
    
    -- Anchor a new throw
    if ball ~= lastBall then
        lastBall = ball
        initialPos = ball.Position
        initialTime = os.clock()
    end
    
    local currentPos = ball.Position
    local dt = os.clock() - initialTime
    
    -- Mathematically perfect, zero-jitter velocity tracking
    -- By anchoring to the throw start, we completely ignore micro-stutters in frame replication
    local currentVel = ball.AssemblyLinearVelocity or Vector3.new()
    if dt > 0.1 then
        currentVel = (currentPos - initialPos) / dt + (CONFIG.Gravity * dt * 0.5)
    end
    
    local predictPos = currentPos
    local predictVel = currentVel
    local hitGround = false
    
    -- Set up raycast to ignore the ball and local player
    local ignore = {ball}
    if lp.Character then
        table.insert(ignore, lp.Character)
    end
    raycastParams.FilterDescendantsInstances = ignore
    
    -- Disable prediction if the ball is resting on the ground or fallen into the void
    local isGrounded = workspace:Raycast(currentPos, Vector3.new(0, -1.5, 0), raycastParams)
    if isGrounded or currentPos.Y < CONFIG.DisableBelowY then
        for i = 1, CONFIG.LineSegments do
            linePool[i].Visible = false
        end
        return
    end
    
    local lastScreenPos, lastVisible = WorldToScreen(predictPos)
    
    for i = 1, CONFIG.LineSegments do
        -- If we already hit the ground in a previous segment, hide the rest
        if hitGround then
            linePool[i].Visible = false
            continue
        end
        
        -- Simulate physics step
        local nextVel = predictVel + (CONFIG.Gravity * CONFIG.TimeStep)
        local nextPos = predictPos + (nextVel * CONFIG.TimeStep)
        
        -- Raycast to detect collision with the ground/objects
        local result = workspace:Raycast(predictPos, nextPos - predictPos, raycastParams)
        
        if result then
            nextPos = result.Position
            hitGround = true -- Stop simulating further on the next iterations
        end
        
        local screenPos, isVisible = WorldToScreen(nextPos)
        local line = linePool[i]
        
        -- Draw segment if both ends are on screen
        if lastVisible and isVisible then
            line.From = lastScreenPos
            line.To = screenPos
            line.Visible = true
        else
            line.Visible = false
        end
        
        lastScreenPos = screenPos
        lastVisible = isVisible
        
        predictPos = nextPos
        predictVel = nextVel
    end
end)

-- ==========================================
-- STOP SWITCH
-- ==========================================
_G.StopTrajectoryESP = function()
    running = false
    if conn then conn:Disconnect() end
    for i = 1, #linePool do
        linePool[i]:Remove()
    end
    
    -- Cleanup the UI Tab
    if UI and UI.RemoveTab then
        UI.RemoveTab("Football ESP")
    end
    
    print("Trajectory ESP Stopped.")
end

-- ==========================================
-- MATCHA UI MENU
-- ==========================================
UI.AddTab("Football ESP", function(tab)
    local sec = tab:Section("Settings", "Left")
    
    sec:Toggle("esp_on", "Enable Prediction", true)
    local kb = sec:Keybind("esp_kb", 0x46, "toggle") -- Defaults to 'F'
    kb:AddToHotkey("Trajectory", "esp_on")
    
    sec:Button("Unload Script", function()
        _G.StopTrajectoryESP()
    end)
end)

print("Trajectory ESP Loaded! Check the Matcha menu for settings.")

