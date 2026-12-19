--!strict
--[[
	CarParts — small helpers every car body uses (assets/cars/<Name>.luau), on top of the Props frame `F` (front = -Z):
	boxes between two corners, wedges, bars of a given thickness, and the working lights and exhaust that
	Controllers/CarController looks for by name (Headlight + SpotLight, TailLight + PointLight, ReverseLight,
	ExhaustFlame). Everything it makes is non-colliding unless an `extra` says otherwise.
]]
local B = require("../../maps/lib/Builder")

local roblox = B.roblox
local Instance = roblox.Instance
local Enum = B.Enum

local CarParts = {}

export type Parts = {
	box: (name: string, from: { number }, to: { number }, color: string, extra: { [string]: any }?) -> any,
	wedge: (
		name: string,
		size: { number },
		position: { number },
		yaw: number?,
		color: string,
		extra: { [string]: any }?
	) -> any,
	bar: (name: string, from: { number }, to: { number }, thickness: number, color: string) -> any,
	headlight: (from: { number }, to: { number }) -> any,
	taillight: (from: { number }, to: { number }) -> any,
	reverseLight: (from: { number }, to: { number }) -> any,
	exhaust: (x: number, y: number, z: number, vertical: boolean?) -> any,
}

function CarParts.new(F: any): Parts
	local P = {} :: Parts

	function P.box(name, from, to, color, extra)
		local spec: { [string]: any } = { Name = name, From = from, To = to, Color = color }
		for key, value in extra or {} do
			spec[key] = value
		end
		return F.box(spec)
	end

	function P.wedge(name, size, position, yaw, color, extra)
		local spec: { [string]: any } =
			{ Name = name, Shape = "Wedge", Size = size, Position = position, Yaw = yaw, Color = color }
		for key, value in extra or {} do
			spec[key] = value
		end
		return F.part(spec)
	end

	-- A straight tube along one axis (the two points differ in only one coordinate), `thickness` studs square.
	function P.bar(name, from, to, thickness, color)
		local half = thickness / 2
		local low =
			{ math.min(from[1], to[1]) - half, math.min(from[2], to[2]) - half, math.min(from[3], to[3]) - half }
		local high =
			{ math.max(from[1], to[1]) + half, math.max(from[2], to[2]) + half, math.max(from[3], to[3]) + half }
		return P.box(name, low, high, color, { Material = "Metal", CanCollide = false })
	end

	-- A headlight facing the front; CarController turns its SpotLight on while the car runs.
	function P.headlight(from, to)
		local part = P.box("Headlight", from, to, "HeadLight", { CanCollide = false })
		local spot = Instance.new("SpotLight")
		spot.Name = "Beam"
		spot.Face = Enum.NormalId.Front
		spot.Color = part.Color
		spot.Range = 65
		spot.Angle = 55
		spot.Brightness = 1.6
		spot.Enabled = false
		spot.Parent = part
		return part
	end

	-- A tail light; CarController makes it brake-bright and lights its PointLight.
	function P.taillight(from, to)
		local part = P.box("TailLight", from, to, "TailLight", { CanCollide = false })
		local glow = Instance.new("PointLight")
		glow.Name = "Glow"
		glow.Color = part.Color
		glow.Range = 10
		glow.Brightness = 1.2
		glow.Enabled = false
		glow.Parent = part
		return part
	end

	function P.reverseLight(from, to)
		return P.box("ReverseLight", from, to, "OffWhite", { CanCollide = false })
	end

	-- A chrome tailpipe ending at (x, y, z) with the ExhaustFlame that glows while boosting. `vertical` stands it up
	-- (a truck's stack) instead of pointing it back.
	function P.exhaust(x, y, z, vertical)
		local pipe = F.part({
			Name = "ExhaustPipe",
			Shape = "Cylinder",
			Size = if vertical then { 3.2, 0.5, 0.5 } else { 1.4, 0.42, 0.42 },
			Position = { x, y, z },
			Yaw = if vertical then nil else 90,
			Rotation = if vertical then { 0, 0, 90 } else { 0, 0, 0 },
			Color = "Chrome",
			Material = "Metal",
			CanCollide = false,
		})
		F.part({
			Name = "ExhaustFlame",
			Shape = "Cylinder",
			Size = { 0.6, 0.34, 0.34 },
			Position = if vertical then { x, y + 1.9, z } else { x, y, z + 1.0 },
			Yaw = if vertical then nil else 90,
			Rotation = if vertical then { 0, 0, 90 } else { 0, 0, 0 },
			Color = "Orange",
			Transparency = 1,
			CanCollide = false,
		})
		return pipe
	end

	return P
end

return CarParts
