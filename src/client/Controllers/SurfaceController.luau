--!strict
--[[
	SurfaceController — switches the desert's sand, dirt and rock over to the realistic textures
	(Config.World.Surfaces): once Services/SurfaceService's MaterialVariants have arrived, every part of that base
	material is drawn with the variant (MaterialService:SetBaseMaterialOverride). Only the look changes, not the
	physics: cars still see Sand / Ground / Sandstone.
]]
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local SurfaceController = {}

local WAIT = 30 -- seconds to wait for a variant to arrive before giving up on it

function SurfaceController.Start(_self: any)
	for _, surface in Config.World.Surfaces do
		task.spawn(function()
			local variant = MaterialService:WaitForChild(surface.Name, WAIT)
			if not variant then
				warn(`[Surfaces] {surface.Name} never arrived`)
				return
			end
			-- The textures are loaded in by the time the variant is used; a failure only costs the look.
			local ok, err = pcall(function()
				MaterialService:SetBaseMaterialOverride((Enum.Material :: any)[surface.Base], surface.Name)
			end)
			if not ok then
				warn(`[Surfaces] {surface.Base} -> {surface.Name}: {err}`)
			end
		end)
	end
end

return SurfaceController
