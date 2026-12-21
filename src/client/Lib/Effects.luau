--!strict
--[[
	Effects — helpers shared by the effect controllers (WreckController, CrashController): find a template in
	ReplicatedStorage.Assets, tween a property, and fire an emitter's burst.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Effects = {}

-- A template from ReplicatedStorage.Assets.<group>.<name>, or nil if it isn't there.
function Effects.asset(group: string, name: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild(group)
	return folder and folder:FindFirstChild(name)
end

function Effects.tween(instance: Instance, seconds: number, goal: { [string]: any })
	TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

--[[
	Emits an emitter's burst: its Count attribute of particles, times its Repeats attribute (default 1) Interval seconds
	apart (a rising plume, not one ball). `scale` (default 1) multiplies the count. Emitters without a Count are left alone.
]]
function Effects.burst(emitter: ParticleEmitter, scale: number?)
	local count = emitter:GetAttribute("Count")
	if type(count) ~= "number" then
		return
	end
	local amount = math.max(1, math.floor(count * (scale or 1) + 0.5))
	local repeats = emitter:GetAttribute("Repeats")
	local interval = emitter:GetAttribute("Interval")
	emitter:Emit(amount)
	if type(repeats) == "number" and type(interval) == "number" then
		for index = 1, repeats - 1 do
			task.delay(interval * index, function()
				if emitter.Parent then
					emitter:Emit(amount)
				end
			end)
		end
	end
end

return Effects
