--!strict
-- Developer tools. A developer panel / command service (add one per game) must re-check every command on the
-- server: allowed in Studio playtests when AllowInStudio, in live servers only for AllowedUserIds.
-- The dev panel (bible §5.6, Services/DevService + Controllers/DevController) is built from this.

-- Every command the panel can send (the DevCommand remote only accepts these). Teleport takes a zone id as target.
local commands: { [string]: boolean } = {}
for _, id in
	{ "FuelFull", "FuelEmpty", "Repair", "Damage", "Wreck", "Blast", "DropOil", "ClearOil", "OilSpawning", "Teleport" }
do
	commands[id] = true
end

return {
	-- Roblox UserIds allowed to use developer tools in live servers.
	AllowedUserIds = {} :: { number },
	-- Anyone may use them inside Roblox Studio playtests (never in live servers).
	AllowInStudio = true,
	-- Print every input action and device change to Output in Studio.
	LogInput = false,

	Commands = commands,
	-- The panel's button rows, top to bottom (a Teleport row with one button per zone is added under them). Each
	-- section's title is the string `Dev.Section.<Section>`, each button's text `Dev.<command>`.
	Panel = {
		{ Section = "Car", Commands = { "FuelFull", "FuelEmpty", "Repair", "Damage", "Wreck" } },
		{ Section = "Oil", Commands = { "DropOil", "ClearOil", "OilSpawning" } },
		{ Section = "Chaos", Commands = { "Blast" } },
	},
	DamageAmount = 25, -- health the Damage button takes off (a full starter car survives four)
	DropDistance = 14, -- studs in front of you the Drop barrel button puts a barrel
	BlastDistance = 25, -- studs in front of you the Blast button sets off a wreck-sized explosion
	-- Teleport: the open ground it looks for (a random spot of the zone with this much room, in studs: width, height,
	-- length of a car), how many random spots it tries, and how far it stays from the map border (the cliffs).
	TeleportRoom = { 14, 8, 26 },
	TeleportTries = 40,
	TeleportMargin = 140,
}
