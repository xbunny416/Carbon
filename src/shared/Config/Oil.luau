--!strict
--[[
	Oil (bible §5.4): barrels float above random open ground across the desert and are the only fuel. Driving a car
	through one adds its fuel to the tank (a full tank leaves it for someone else). Plenty of them since the owner asked
	for more (2026-12-19), and half of every new round turns up near a car so fuel is never far away.
	Services/OilService places and removes them; Controllers/OilController makes them bob and spin.
]]
return {
	MaxBarrels = 60, -- barrels on the whole map at once
	InitialBarrels = 45, -- barrels the server puts out when it starts (a few per frame), before the normal rounds
	WarmupPerFrame = 4, -- barrels placed per frame during that first fill, so it doesn't freeze the server
	SpawnEvery = 2, -- seconds between spawn rounds while there are fewer than MaxBarrels
	SpawnBurst = 3, -- barrels one round may add
	NearCarShare = 0.5, -- share of new barrels placed in a ring around a random car (the rest are anywhere)
	NearMin = 120, -- studs from that car the ring starts (not on top of it)...
	NearMax = 450, -- ...and ends
	Lifetime = 240, -- seconds before an untouched barrel disappears (and a new one turns up somewhere else)
	FuelPerBarrel = 30, -- fuel one barrel adds
	PickupRadius = 11, -- studs from a car's middle to a barrel to pick it up (a boosting car moves ~8 studs per Tick)
	HoverHeight = 3.5, -- studs above the ground a barrel floats
	BobHeight = 0.6, -- studs it bobs up and down (client only)
	SpinSpeed = 1.2, -- radians per second it turns (client only)
	EdgeMargin = 140, -- studs from the map border kept clear (the edge cliffs)
	CenterClear = 80, -- studs from the middle kept clear (the spawn area)
	Clearance = 5, -- studs around a barrel that must be free of rocks, cacti and buildings
	Tick = 0.05, -- seconds between pickup checks on the server
}
