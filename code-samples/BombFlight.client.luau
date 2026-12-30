-- Draws flying bombs smoothly on each client. The server only sends the launch: start point, velocity and time.
-- Both sides use the same formula (start + velocity * t + gravity) on the shared server clock,
-- so no position updates travel over the network.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local template = ReplicatedStorage:WaitForChild("BoogieBombGorsel")
local BombaGorselEvent = ReplicatedStorage:WaitForChild("BombaGorselEvent")
local Efekt = require(ReplicatedStorage:WaitForChild("Efekt"))
local Sesler = require(ReplicatedStorage:WaitForChild("Sesler"))

local SPIN = 12 -- spin speed in the air (rad/s)
local bombs = {}

local function rotOf(cf) return cf - cf.Position end
local baseRot = rotOf(template:GetPivot())
local BOMB_SKINS = ReplicatedStorage:WaitForChild("Skinler"):WaitForChild("Bomba")
-- the thrower's bomb skin, or the default bomb
local function makeModel(skin)
	local src = skin and skin ~= "" and BOMB_SKINS:FindFirstChild(skin)
	if not src then return template:Clone(), baseRot end
	local m = src:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true d.CanCollide = false d.CanQuery = false d.CanTouch = false end
	end
	return m, CFrame.identity
end

BombaGorselEvent.OnClientEvent:Connect(function(kind, id, a, b, c, d)
	if kind == "launch" then
		local origin, velocity, t0, skin = a, b, c, d
		local model, rot0 = makeModel(skin)
		model:PivotTo(CFrame.new(origin) * rot0)
		model.Parent = workspace
		local axis = velocity:Cross(Vector3.yAxis)
		axis = axis.Magnitude > 0.01 and -axis.Unit or Vector3.xAxis
		bombs[id] = { model = model, origin = origin, velocity = velocity, t0 = t0, axis = axis, rot0 = rot0 }
	elseif kind == "stick" then
		if Efekt.macta() then Efekt.calGenel(Sesler.BombaYapisma) end -- sticking sound, only during a match
		local s = bombs[id]
		if s then
			s.stickPos, s.hit, s.offset = a, b, c
			s.rot = rotOf(s.model:GetPivot())
		end
	elseif kind == "explode" then
		local s = bombs[id]
		if s then
			s.model:Destroy()
			bombs[id] = nil
		end
	end
end)

RunService.RenderStepped:Connect(function()
	if next(bombs) == nil then return end
	local now = workspace:GetServerTimeNow()
	local g = Vector3.new(0, -workspace.Gravity, 0)
	for id, s in pairs(bombs) do
		if s.stickPos then
			-- stuck: move together with whatever it hit
			local p = s.stickPos
			if s.hit and s.hit.Parent and not s.hit.Anchored then
				p = (s.hit.CFrame * s.offset).Position
			end
			s.model:PivotTo(CFrame.new(p) * s.rot)
		else
			local t = now - s.t0
			if t > 6 then
				s.model:Destroy()
				bombs[id] = nil
			else
				local p = s.origin + s.velocity * t + 0.5 * g * t * t
				s.model:PivotTo(CFrame.new(p) * CFrame.fromAxisAngle(s.axis, SPIN * t) * (s.rot0 or baseRot))
			end
		end
	end
end)
