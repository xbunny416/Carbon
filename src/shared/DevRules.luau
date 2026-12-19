--!strict
--[[
	DevRules — the pure rules behind the dev panel (bible §5.6, Services/DevService): who may use it and where a
	teleport to a zone can land.
]]
export type Zone = { Id: string, Inner: number, Outer: number }

export type Map = {
	CenterHalfSize: number,
	Zones: { { Id: string, MaxDistance: number } },
}

local DevRules = {}

DevRules.Center = "Center" -- the open sand center, the zone before the first ring

-- Whether a player may use the dev tools: anyone inside Studio when `allowInStudio`, otherwise only listed UserIds.
function DevRules.allowed(
	userId: number,
	inStudio: boolean,
	allowInStudio: boolean,
	allowedUserIds: { number }
): boolean
	if inStudio and allowInStudio then
		return true
	end
	return table.find(allowedUserIds, userId) ~= nil
end

-- Every place a teleport can go, center first, then each ring from the middle out. A zone covers the distances
-- Inner to Outer from the map's middle, where distance = max(|x|, |z|) (the same way the map builds its rings).
function DevRules.zones(map: Map): { Zone }
	local list: { Zone } = { { Id = DevRules.Center, Inner = 0, Outer = map.CenterHalfSize } }
	local inner = map.CenterHalfSize
	for _, zone in map.Zones do
		table.insert(list, { Id = zone.Id, Inner = inner, Outer = zone.MaxDistance })
		inner = zone.MaxDistance
	end
	return list
end

function DevRules.findZone(zones: { Zone }, id: string): Zone?
	for _, zone in zones do
		if zone.Id == id then
			return zone
		end
	end
	return nil
end

--[[
	A random point (x, z) in studs from the map's middle inside `zone`, no further out than `limit` (keeps the cliffs at
	the map border clear). `distanceUnit` and `angleUnit` are random numbers from 0 to 1. The point's distance
	max(|x|, |z|) is always between the zone's Inner edge and its Outer edge (or `limit`).
]]
function DevRules.zonePoint(zone: Zone, limit: number, distanceUnit: number, angleUnit: number): (number, number)
	local outer = math.min(zone.Outer, limit)
	local inner = math.min(zone.Inner, outer)
	local distance = inner + (outer - inner) * distanceUnit
	local angle = angleUnit * math.pi * 2
	local c, s = math.cos(angle), math.sin(angle)
	local scale = distance / math.max(math.abs(c), math.abs(s))
	return c * scale, s * scale
end

return DevRules
