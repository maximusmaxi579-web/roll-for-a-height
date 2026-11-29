--!strict
-- generationId: 1ee8d848-694d-4457-b0ef-f3eb7331195e
local CSG = require(script.Dependencies.ConstructiveSolidGeometry)
local GP = require(script.Dependencies.GeometryPrimitives)
local SO = require(script.Dependencies.SmartObject)
local MU = require(script.Dependencies.MathUtils)


local StylizedMech = {}

type Parameters = {
	Size: Vector3,
	Attributes: {
		ColorPrimary: Color3?,
		ColorSecondary: Color3?,
		ColorAccent: Color3?,
		ColorVisor: Color3?,
		ColorJoints: Color3?,
	},
}
local startTime = 0
local timerThread : thread = task.spawn(function()
while true do
	if not script:IsDescendantOf(game) then
		startTime = 0
		return
	end
	if startTime > 0 then
		local elapsed = tick() - startTime
		print("[ProceduralModel] " .. script:GetFullName() .. " rendering... " .. string.format("%.0f", elapsed) .. " seconds")
	end
	task.wait(3)
end
end)
script.Destroying:Connect(function()
	task.cancel(timerThread)
end)

StylizedMech.OnGenerate = function(parameters: Parameters, targetContainer: Instance)
	-- Timer setup
	startTime = tick()

	-- GP, CSG, and SO are automatically imported
	
	local mech = GP.model("StylizedMech", nil)-- Fix orientation of the model
	mech.WorldPivot = CFrame.identity
	
	
	-- REQUIRED: Smart Dimensions
	local smartWidth = parameters.Size.X
	local smartHeight = parameters.Size.Y
	local smartDepth = parameters.Size.Z
	
	-- Derived scaling factors
	local scaleX = smartWidth / 10
	local scaleY = smartHeight / 10
	local scaleZ = smartDepth / 10
	
	-- Semantic Parameters
	local colorRed = parameters.Attributes.ColorPrimary or Color3.fromRGB(210, 35, 45)
	local colorDark = parameters.Attributes.ColorSecondary or Color3.fromRGB(45, 45, 50)
	local colorGold = parameters.Attributes.ColorAccent or Color3.fromRGB(220, 170, 40)
	local colorCyan = parameters.Attributes.ColorVisor or Color3.fromRGB(0, 220, 255)
	local colorSilver = parameters.Attributes.ColorJoints or Color3.fromRGB(120, 125, 130)
	
	local matBody = "SmoothPlastic"
	local matNeon = "Neon"
	
	-- ==========================================
	-- Layout Variables (Scaled)
	-- ==========================================
	local groundY = 0
	local footTopY = 0.8 * scaleY
	local ankleY = 1.1 * scaleY
	local kneeY = 4.0 * scaleY
	local hipY = 6.0 * scaleY
	local waistY = 6.8 * scaleY
	local chestY = 8.0 * scaleY
	local shoulderY = 8.5 * scaleY
	local headY = 9.2 * scaleY
	
	local legX = 1.6 * scaleX
	local armX = 3.8 * scaleX
	
	local bodyZ = 0
	local frontZ = -1.5 * scaleZ
	local backZ = 1.0 * scaleZ
	
	-- ==========================================
	-- TORSO & HEAD
	-- ==========================================
	local torso = GP.model("Torso", mech)
	
	-- Pelvis/Groin (Red)
	local pelvisWidth = 3.0 * scaleX
	GP.axisAlignedBlockFromCorners("PelvisMain",
	    Vector3.new(-pelvisWidth/2, hipY - 1.0 * scaleY, frontZ + 0.5 * scaleZ),
	    Vector3.new(pelvisWidth/2, hipY + 0.8 * scaleY, backZ),
	    colorRed, matBody, torso)
	
	-- Pelvis Front Point
	GP.triangularPrismFromThreePoints("PelvisFront",
	    Vector3.new(pelvisWidth/2, hipY - 1.0 * scaleY, frontZ + 0.5 * scaleZ),
	    Vector3.new(-pelvisWidth/2, hipY - 1.0 * scaleY, frontZ + 0.5 * scaleZ),
	    Vector3.new(0, hipY - 1.5 * scaleY, frontZ),
	    0.8 * scaleY, Vector3.new(0, 1, 0), colorRed, matBody, torso)
	
	-- Midsection (Dark Grey)
	local midWidth = 2.4 * scaleX
	GP.axisAlignedBlockFromCorners("Midsection",
	    Vector3.new(-midWidth/2, hipY + 0.5 * scaleY, frontZ + 0.6 * scaleZ),
	    Vector3.new(midWidth/2, waistY + 0.8 * scaleY, backZ - 0.2 * scaleZ),
	    colorDark, matBody, torso)
	
	-- Chest Core (Red)
	local chestWidth = 4.2 * scaleX
	GP.axisAlignedBlockFromCorners("ChestCore",
	    Vector3.new(-chestWidth/2, waistY + 0.5 * scaleY, frontZ + 0.2 * scaleZ),
	    Vector3.new(chestWidth/2, chestY + 1.5 * scaleY, backZ + 0.5 * scaleZ),
	    colorRed, matBody, torso)
	
	-- Chest Center Plate (Silver/Grey detail under the neck)
	GP.axisAlignedBlockFromCorners("ChestCenterDetail",
	    Vector3.new(-1.2 * scaleX, chestY - 0.5 * scaleY, frontZ - 0.1 * scaleZ),
	    Vector3.new(1.2 * scaleX, chestY + 0.5 * scaleY, frontZ + 0.3 * scaleZ),
	    colorSilver, matBody, torso)
	
	-- Chest Cyan Accents (Lines below the black V-plates)
	GP.axisAlignedBlockFromCorners("CyanLineLeft",
	    Vector3.new(-1.8 * scaleX, chestY - 0.1 * scaleY, frontZ - 0.15 * scaleZ),
	    Vector3.new(-0.8 * scaleX, chestY + 0.1 * scaleY, frontZ + 0.2 * scaleZ),
	    colorCyan, matNeon, torso)
	GP.axisAlignedBlockFromCorners("CyanLineRight",
	    Vector3.new(0.8 * scaleX, chestY - 0.1 * scaleY, frontZ - 0.15 * scaleZ),
	    Vector3.new(1.8 * scaleX, chestY + 0.1 * scaleY, frontZ + 0.2 * scaleZ),
	    colorCyan, matNeon, torso)
	
	-- Black V-Plates (Wing-like chest armor)
	local function buildChestPlate(name, xSign)
	    local innerX = 0.5 * scaleX * xSign
	    local outerX = 3.5 * scaleX * xSign
	    local topY = chestY + 1.8 * scaleY
	    local botY = chestY + 0.2 * scaleY
	    local plateZ = frontZ - 0.4 * scaleZ
	    
	    GP.triangularPrismFromThreePoints(name,
	        Vector3.new(innerX, botY, plateZ),
	        Vector3.new(innerX, topY - 0.5 * scaleY, plateZ),
	        Vector3.new(outerX, topY, plateZ),
	        0.5 * scaleZ, Vector3.new(0, 0, 1), colorDark, matBody, torso)
	end
	buildChestPlate("ChestPlateLeft", -1)
	buildChestPlate("ChestPlateRight", 1)
	
	-- Head
	local headModel = GP.model("Head", mech)
	GP.sphere("HeadDome", Vector3.new(0, headY, bodyZ - 0.2 * scaleZ), 0.8 * scaleX, colorRed, matBody, headModel)
	
	-- Face/Visor
	GP.axisAlignedBlockFromCorners("Visor",
	    Vector3.new(-0.5 * scaleX, headY - 0.1 * scaleY, frontZ - 0.2 * scaleZ),
	    Vector3.new(0.5 * scaleX, headY + 0.3 * scaleY, frontZ + 0.2 * scaleZ),
	    colorCyan, matNeon, headModel)
	GP.axisAlignedBlockFromCorners("FacePlate",
	    Vector3.new(-0.6 * scaleX, headY - 0.4 * scaleY, frontZ - 0.1 * scaleZ),
	    Vector3.new(0.6 * scaleX, headY, frontZ + 0.3 * scaleZ),
	    colorSilver, matBody, headModel)
	
	
	-- ==========================================
	-- LIMBS
	-- ==========================================
	
	local function buildArm(name, xSign)
	    local arm = GP.model(name, mech)
	    local cx = armX * xSign
	    local armZ = bodyZ
	    
	    -- Shoulder Joint
	    GP.sphere("ShoulderJoint", Vector3.new(chestWidth/2 * xSign, shoulderY, armZ), 0.8 * math.min(scaleX, scaleY), colorDark, matBody, arm)
	    
	    -- Pauldron (Large dark grey shoulder armor)
	    local pWidth = 2.4 * scaleX
	    local pHeight = 2.8 * scaleY
	    local pDepth = 2.4 * scaleZ
	    local pY = shoulderY + 0.5 * scaleY
	    
	    local pauldron = GP.roundedBox("Pauldron",
	        Vector3.new(cx, pY, armZ),
	        Vector3.new(pWidth, pHeight, pDepth),
	        0.5 * math.min(scaleX, scaleY, scaleZ),
	        colorDark, matBody, arm)
	        
	    -- Emblem on RIGHT shoulder (+X)
	    if xSign == 1 then
	        local emblemDepth = 0.1 * scaleZ
	        local eW = 1.4 * scaleX
	        local eH = 1.8 * scaleY
	        GP.axisAlignedBlockFromCorners("ShoulderEmblem",
	            Vector3.new(cx + pWidth/2, pY - eH/2, armZ - eW/2),
	            Vector3.new(cx + pWidth/2 + emblemDepth, pY + eH/2, armZ + eW/2),
	            colorGold, matBody, arm)
	    end
	    
	    -- Upper Arm (Red)
	    local elbowY = shoulderY - 2.5 * scaleY
	    GP.cylinder("UpperArm",
	        Vector3.new(cx, shoulderY - 0.5 * scaleY, armZ),
	        Vector3.new(cx, elbowY, armZ),
	        0.7 * scaleX, colorRed, matBody, arm)
	        
	    -- Elbow Joint
	    GP.sphere("Elbow", Vector3.new(cx, elbowY, armZ), 0.75 * scaleX, colorDark, matBody, arm)
	    
	    -- Forearm (Dark Grey)
	    local wristY = elbowY - 2.5 * scaleY
	    local faRadiusTop = 0.8 * scaleX
	    local faRadiusBot = 1.0 * scaleX
	    GP.taperedCylinder("Forearm",
	        Vector3.new(cx, elbowY - 0.2 * scaleY, armZ),
	        Vector3.new(cx, wristY, armZ),
	        faRadiusTop, faRadiusBot, colorDark, matBody, arm)
	        
	    -- Fist
	    GP.sphere("Fist", Vector3.new(cx, wristY - 0.5 * scaleY, armZ), 0.9 * scaleX, colorDark, matBody, arm)
	end
	
	local function buildLeg(name, xSign)
	    local leg = GP.model(name, mech)
	    local cx = legX * xSign
	    local legZ = bodyZ
	    
	    -- Hip Joint
	    GP.sphere("HipJoint", Vector3.new(cx, hipY, legZ), 1.0 * scaleX, colorDark, matBody, leg)
	    
	    -- Thigh (Red)
	    GP.cylinder("Thigh",
	        Vector3.new(cx, hipY, legZ),
	        Vector3.new(cx, kneeY + 0.5 * scaleY, legZ),
	        1.2 * scaleX, colorRed, matBody, leg)
	        
	    -- Knee Joint / Guard (Dark Grey)
	    GP.sphere("KneeJoint", Vector3.new(cx, kneeY, legZ), 1.1 * scaleX, colorDark, matBody, leg)
	    
	    local kneeGuardW = 1.8 * scaleX
	    local kneeGuardH = 1.6 * scaleY
	    local kneeGuardD = 1.5 * scaleZ
	    GP.axisAlignedBlockFromCorners("KneeGuard",
	        Vector3.new(cx - kneeGuardW/2, kneeY - kneeGuardH/2, legZ - kneeGuardD),
	        Vector3.new(cx + kneeGuardW/2, kneeY + kneeGuardH/2, legZ),
	        colorDark, matBody, leg)
	        
	    -- Lower Leg (Flared Red Bell-Bottom)
	    local calfTopRad = 1.2 * scaleX
	    local calfBotRad = 2.0 * scaleX
	    GP.taperedCylinder("LowerLeg",
	        Vector3.new(cx, kneeY - 0.5 * scaleY, legZ),
	        Vector3.new(cx, ankleY + 0.5 * scaleY, legZ),
	        calfTopRad, calfBotRad, colorRed, matBody, leg)
	        
	    -- Dark Grey front stripe on lower leg
	    GP.axisAlignedBlockFromCorners("LegFrontStripe",
	        Vector3.new(cx - 0.6 * scaleX, ankleY + 0.5 * scaleY, legZ - calfBotRad - 0.1 * scaleZ),
	        Vector3.new(cx + 0.6 * scaleX, kneeY - 0.5 * scaleY, legZ - calfTopRad + 0.5 * scaleZ),
	        colorDark, matBody, leg)
	        
	    -- Ankle Ring (Gold)
	    local ringRad = calfBotRad + 0.1 * scaleX
	    GP.cylinder("AnkleRing",
	        Vector3.new(cx, ankleY, legZ),
	        Vector3.new(cx, ankleY + 0.4 * scaleY, legZ),
	        ringRad, colorGold, matBody, leg)
	        
	    -- Foot (Red base, grey toe)
	    local footW = 2.4 * scaleX
	    local footFrontZ = legZ - 2.5 * scaleZ
	    local footBackZ = legZ + 1.5 * scaleZ
	    
	    GP.axisAlignedBlockFromCorners("FootMain",
	        Vector3.new(cx - footW/2, groundY, legZ - 1.0 * scaleZ),
	        Vector3.new(cx + footW/2, footTopY, footBackZ),
	        colorRed, matBody, leg)
	        
	    -- Sloped toe
	    GP.triangularPrismFromThreePoints("FootToeSlope",
	        Vector3.new(cx - footW/2, groundY, footFrontZ),
	        Vector3.new(cx - footW/2, footTopY, legZ - 1.0 * scaleZ),
	        Vector3.new(cx - footW/2, groundY, legZ - 1.0 * scaleZ),
	        footW, Vector3.new(1, 0, 0), colorRed, matBody, leg)
	        
	    -- Toe tip detail (Silver/Grey)
	    GP.axisAlignedBlockFromCorners("ToeTip",
	        Vector3.new(cx - footW/2 + 0.2 * scaleX, groundY - 2e-3, footFrontZ - 0.2 * scaleZ),
	        Vector3.new(cx + footW/2 - 0.2 * scaleX, footTopY * 0.4, footFrontZ + 0.2 * scaleZ),
	        colorSilver, matBody, leg) -- zf-prevention: vector3_component
	end
	
	buildArm("LeftArm", -1)
	buildArm("RightArm", 1)
	
	buildLeg("LeftLeg", -1)
	buildLeg("RightLeg", 1)
	
	mech.Parent = targetContainer
	-- reposition
	for _, part in targetContainer:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame -= Vector3.yAxis * parameters.Size.Y / 2
		end
	end
	for _, model in targetContainer:GetDescendants() do
		if model:IsA("Model") then
			model.WorldPivot -= Vector3.yAxis * parameters.Size.Y / 2
		end
	end

	-- Stop timer when generation completes
	local timeElapsed = tick() - startTime
	startTime = 0
	if timeElapsed > 3 and script:IsDescendantOf(game) then
		print("[ProceduralModel] " .. script:GetFullName() .. " rendering completed")
	end

end

return StylizedMech
