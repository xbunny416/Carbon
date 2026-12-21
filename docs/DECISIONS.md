# Decisions and interpretations

In the order they were made; a later entry overrides an earlier one. Add new decisions at the end, with the date and
whether the owner chose it or Claude chose it where the bible is silent. Read the matching entry before changing how
a system behaves.

## Carried over from the template (2026-11-19)

These came with the base systems; each is a default the owner can change.

- **Coins** is the soft currency name on screen and in data (`data.Coins`, `DataService.addCoins/spendCoins`).
- **Saving:** ProfileStore (vendored; session-locked, autosaved, reconciled with the template). Store name and key
  prefix in `Config.Data`. Robux receipts are granted once per PurchaseId (last 100 kept per player).
- **Remotes:** every client → server remote validates its arguments (`Net/Guard`) and is rate-limited per player
  (`Config.Net`); a player over the limit is ignored, not kicked.
- **Settings:** music volume, sound volume, camera shake, low graphics, button layout; each change is checked on the
  server (`Shared/Settings`) before it is saved.
- **Input:** three actions to start (Action, Interact, Menu) with keyboard, gamepad and touch bindings; the touch
  buttons sit in an arc around Roblox's jump button and are at least 64 px on every tested screen.
- **Camera:** zoom 8–30 studs; Shift Lock allowed on Left/Right Shift (`Config.Controls.Camera`). The server sets
  `StarterPlayer.EnableMouseLockOption` (a LocalScript can't set `DevEnableMouseLock`).
- **Lighting:** `LightingStyle = Realistic` + `GlobalShadows` in `default.project.json` (Roblox replaced
  `Lighting.Technology`). Streaming on (min radius 128, target 256).
- **Chat:** TextChatService (`ChatVersion` set in the project; save the place once after Rojo syncs it).
- **Loading screen:** `src/first/LoadingScreen.client.luau` replaces Roblox's default, shows the title and a random
  tip (`Tip.1..TipCount`), and fades out once the game is loaded (min / max time in `Config.World.Loading`).
- **Paid random items, likes, private servers, Studio-only dev tools:** see "Standing owner decisions" in CLAUDE.md.

## Starter lobby removed (2026-11-19, owner)

- The owner asked to remove the template's floating lobby (a 60×60 walled room with spawn pads at `Y = 100`). Gone:
  `maps/layouts/Lobby.luau`, `maps/generated/Lobby.rbxmx`, the `Workspace.Lobby` entry in `default.project.json`,
  `Config.World.LobbyOrigin` and the lobby spec. Kept: `maps/build.luau`, `maps/lib/` (Builder, Palette) for the
  game's real maps, and the `Music.Lobby` audio slot (silent, id 0) as the default music slot.
- Until a map exists, players spawn on the Studio Baseplate (Claude's call).

## Kickoff (2026-11-19)

Owner's answers:

- **Name:** CarOff (repo stays `Carbon`). **Genre:** car extraction — cars roam and compete to scavenge items, only
  oil for now.
- **Map:** one huge square in two parts — the spawn town (motel + gas station) **in the middle**, the desert arena all
  around it. Desert countryside, **sunny Route 66** look.
- **Session:** open roam, no rounds. **PvP:** ram to wreck; a wreck spills its oil. **Oil:** fuel *and* money.
- **Players:** 12 per server. **Cars:** buy cars + upgrade each. **Robux:** decide later (ask before Phase 3).
- Approved the build order in bible §8.

Claude's calls (all *(tune)* in the bible, change freely):

- Map 2048 × 2048 studs (the largest single Part) on the ground at Y = 0; town 400 × 400; zone rings at 200 / 500 / 800
  with 1 / 2 / 3 barrels per spot, so going farther fills cargo faster but costs fuel and time.
- Fuel tank separate from cargo: 1 fuel per 25 studs, Boost 3×; an empty tank auto-burns a cargo barrel (+25);
  empty with no cargo = stall + Tow home. Refill, repair and selling all happen at the gas station pump bays (one
  place to remember), free.
- 25 Coins + 15 XP per barrel; 25 XP for the last hit on a wreck. Crash damage (speed − 20) × 1.5, rammer takes 30%.
- Driving on Roblox's VehicleSeat controls (works on every device); jump off while driving; `Action` → `Boost`
  (Shift / X), new `Flip` (R / Y). Driver's client owns car physics, the server owns fuel, cargo, health and money.
- Five cars (Rusty Pickup, Dune Buggy, Ranch Hauler, Desert Muscle, Armored Rig) with level gates 1 / 3 / 5 / 8 / 12;
  upgrades Engine / Tank / Cargo / Armor, 5 levels, cost `floor(UpgradeBase × 1.6^(n−1))`.
- UI accent stays sunset orange `#FF7A1A` (fits the desert). Streaming radius raised for driving speeds in 1.1.

## 1.1 Desert map (2026-11-19, Claude's calls)

- Two generated files: `Workspace.Desert` (ground, roads, props, cliffs, oil spots) and `Workspace.Town`, so a town
  change doesn't rewrite the big desert file. Both come from `Config.World.Map` (size, town size, zones, spot counts).
- Town corners (Builder +X / +Z = "north-east"): motel + 12 car bays and the pool; gas station + 6 pump bays; garage
  (ready for the Phase 2 garage shop); a trailer yard. The water tower in the roundabout is a landmark you can see from
  the desert and climb (a truss ladder).
- Cars spawn in bays facing the street (out of the lot); players spawn on the motel's welcome mats until cars exist.
- The safe zone is the town square (`TownHalfSize`), not a marker part — the server can check it with plain math.
- Edge cliffs take ~125 studs, so the drivable Badlands band is 800–900; oil spots stay 15 studs inside each zone
  ring and 24 studs off road centers, at least 60 apart.
- The ground is one Persistent model (never streams out under a fast car); mesas and cliffs use
  `LevelOfDetail = StreamingMesh` so the horizon isn't empty.
- Lighting: late afternoon (`ClockTime` 16.6), haze `Atmosphere`, warm `ColorCorrection`, light `SunRays`
  (`default.project.json`). Streaming min 256 / target 1024.
- Map randomness comes from a seeded generator (`maps/lib/Rng.luau`, seeds in the layouts): change the seed for a
  different scatter.

## 1.2 Starter car (2026-11-19, Claude's calls)

- Physics car, not a scripted one: VehicleSeat for the inputs (Roblox's own vehicle controls work on keyboard,
  gamepad and touch with no extra code) and constraints for the wheels — sliding struts with springs, a motor hinge
  on every wheel (4-wheel drive is the most stable on sand and ramps), servo steering on the front ones. The body is
  massless and welded to a dense chassis, so the weight sits low and the pickup doesn't roll over easily.
- The driver's client runs the motors (it owns the car while driving, so there's no input lag); the server sets
  spring and motor strengths from the car's mass and owns a parked car. Server-side speed checks come with the
  hardening work (Known limits).
- Only the owner can drive their car; nobody else sees its prompt. No passengers yet.
- Getting out puts you on the driver's (left) side. Jumping is off while driving.
- The template's `Action` (left click / X) is gone: nothing in CarOff used it. Flip is R / Y; Boost comes in 1.6.
- Flip works from the seat or standing within 30 studs, only when the car is upside down and stopped, after 1 s.
- Reset car lives on a Car menu screen (the first menu button), every 10 s at most, and puts you straight into the
  new car. Cars stay where they are when you die; leaving the game removes your car.

## Flickering ground fix (2026-11-19, owner asked "fix glitch platform")

- Cause: the desert ground's top was at Y = 0, the same height as the Baseplate Studio puts in a new place, so the
  two fought (z-fighting) everywhere; tire tracks sat 0.05 studs on the roads and oil stains 0.05 on the sand, which
  flickers from a distance; a few cliff tops and town trims happened to be level with a neighbour.
- Fix (Claude's calls): the whole map is 1 stud up (`Config.World.Map.Origin`), so a leftover Baseplate is buried;
  any SpawnLocation outside `Workspace.Town` is turned off at runtime (MapService). Road tracks are strips laid
  beside the road strips (flat for cars), every overlay is at least 0.1–0.2 studs above what it covers, neighbouring
  cliffs get height offsets 0.25+ apart. A map spec fails if two differently colored top surfaces overlap within
  0.06 studs.

## Look: blocky-parts style (2026-11-19, owner)

- The owner added the `roblox-blocky-parts-style` skill and chose it as CarOff's look (replacing the "detailed,
  non-blocky" bright Route 66 look), asking to redo the town and the car.
- Done (Claude's calls on how): the palette keeps its color names with the skill's muted values (so the desert
  follows too); the town buildings were rebuilt with the same footprints (bays, pumps and spawns unchanged): brick
  bases, framed windows with ledges, gable roofs on the office, garage and trailers, a beveled motel fascia, a solid
  half-wall balcony railing, a wedge awning; neon tubes, hoses, door knobs and similar tiny bits removed. Props
  (saguaros, barrel cacti, bushes, poles, street lights, old cars, signposts) became blocks. Sign text uses the plain
  Oswald font. The Rusty Pickup follows the skill's vehicle recipe (≈50 body parts). Lighting: soft hazy daylight,
  `ClockTime` 14.5, light blue-grey Atmosphere, slightly desaturated.
- Kept on purpose: cylinders for wheels, tanks, the water tower and drums (the skill allows cylinders); the lit
  MOTEL / VACANCY text and real lamps (deliberate lights). `LightingStyle = Realistic` stays (Roblox replaced the
  skill's `Lighting.Technology`). Mesas and cliffs were already blocky and only changed color.

## 1.3 Fuel (2026-11-19, Claude's calls)

- The server measures the burn from the chassis position every 0.1 s while the owner sits in the driver seat
  (sideways distance only, capped at 120 studs/s), so clients can't fake a full tank. The tank is the car's `Fuel`
  attribute.
- Refill needs the car (almost) stopped within 7 studs of a `PumpBay` marker; it's free and works with or without
  the driver in the seat. Selling (1.5) will use the same bays.
- Stalling hands the car's physics to the server (its motors switch to coasting), so a client can't keep driving
  on an empty tank. Tow home has no cooldown (unlike Reset car) and only works for a stalled car.
- The low-fuel line is 20 % of the tank; the empty-tank barrel rule reads a `Cargo` attribute that 1.4 will fill.

## Car handling fixes (2026-11-19, owner playtest)

- Owner: front of the car glitches, hard to turn / stuck sometimes, cab a bit small.
- Claude's calls: keep 4-wheel drive but give every wheel its own target speed in a turn (an electronic
  differential, `CarRules.wheelFactor`, turn center level with the rear axle); steering 40° standing / 18° at top
  speed (was 34° / 12°); `MotorMargin` 2.2 (was 1.5) so curbs and sand don't stop the car. Cab: full body width,
  longer (windshield moved forward, bed starts 0.5 studs later), roof at 8.2 (4 studs above the seat).

## Owner reshape: no town, no coins, floating oil, car spawn button (2026-11-23)

Owner: "delete motel and gas station etc in center, make player ui car spawn. no coin system, oil rarely random
scatter around and floating not on fuel spawn circle". Answers to the follow-up questions: center = plain sand, no
walls; refuel only from oil you pick up; oil is fuel only; the car appears next to you.

Done (Claude's calls on how):
- Map: `Town.luau`, its generated model and `Buildings.luau` deleted. The center (`CenterHalfSize` 60) is sand with
  4 spawn pads between the two roads, which now cross in the middle. No oil spots or stains; the markers for car bays
  and pumps are gone with the town. Desert props, zones and cliffs unchanged.
- Spawn car: a button at the bottom while on foot (also C / D-pad Down). The car goes on flat, clear ground beside
  you (tries right, left, front, back), replacing your old car; 15 s cooldown. First car full; later spawns keep the
  old car's fuel but at least 25 — so a stranded player is never stuck for good, but respawning isn't a refill.
  Removed: automatic spawning, Reset car (Car menu screen), Tow home.
- Coins: removed from player data (migration 1 → 2 deletes the field), `Config.Economy`, DataService
  addCoins / spendCoins and the coin analytics helpers. Levels / XP stay (template) with no source for now.
- Oil (`Config.Oil`): up to 18 barrels on the map, one more every 8 s, each at a random open spot (raycast to the
  ground; not within 80 of the middle or 140 of the border; no rocks, cacti or overhangs within 5 studs), hovering
  3.5 studs, bobbing and turning on clients, glowing; gone after 4 minutes untouched. Driving within 8 studs adds
  30 fuel (capped; a full tank leaves it). No cargo, selling or barrel-burn any more.
- Build order reshaped (bible §8): ramming + boost is next (1.5), the garage / upgrades / selling items are gone.

## Car polish: driving feel and looks (2026-11-23, owner asked "fix, improve, polish car" → driving feel + looks)

- Driving (Claude's calls): constraint cars feel slidey and slow to turn, so the driver's client adds arcade helpers
  through two zeroed constraints on the chassis (`Assist` VectorForce, `TurnAssist` Torque): grip against sideways
  sliding, speed-based downforce, a turn assist toward the bicycle-model turn rate, and gentle levelling in the air.
  The server never sets them, so a parked or stalled (server-owned) car has none. Numbers per car in Config.
- Looks: a detail pass inside the blocky-parts rules (no tiny bits, faces 0.05+ apart): grille bars, bezels, turn
  signals, bumper guard, rocker stripe, door handles, mirror arms, beveled roof panel, rims, mud flaps, tailgate
  panel / handle, hitch, spare tire and toolbox in the bed. About 70 body parts (the skill suggests 25–60; all of
  them medium-size details).

## No custom loading screen (2026-11-23, owner)

- Owner: "delete that startup loading game". The template's loading screen (`src/first/LoadingScreen.client.luau`,
  title + tip, `Config.World.Loading`, `Loading.*` / `Tip.*` strings) is gone, and `ReplicatedFirst` is no longer
  synced. Roblox shows its own short default loading screen instead (a game can only hide that with a script, which
  is what was deleted). Don't bring a custom loading screen back unless the owner asks.

## No loading screen at all (2026-11-23, owner: "it still shows that loading startup CAROFF black background, remove it")

- Why it still showed: deleting the file also removed `ReplicatedFirst` from the Rojo project, so Rojo stopped
  managing it and the old script stayed in the owner's place.
- Fix (Claude's calls): `ReplicatedFirst` is synced again with `$ignoreUnknownInstances: false` (Rojo removes
  anything else in it), and its one script — named `LoadingScreen` on purpose, so Rojo overwrites the old one — only
  calls `RemoveDefaultLoadingScreen()`. Result: neither the template's screen nor Roblox's default one shows; the
  game appears as it loads in. Replaces the "Roblox's default shows instead" note above.

## Turning, longer pickup, no signs / ramps (2026-11-23, owner)

- Owner: "car too hard to turn", "remodel car bit longer, lift front end up (it's flat)", "delete all signs and ramp".
- Turning (Claude's calls): the tires' grip resisted turning more than the turn assist could push. Now the rear tires
  grip less than the front (1.4 / 0.9 — the classic way to make a car turn in; the grip helper still stops real
  slides), steering 45° standing / 26° at top speed at 320°/s, turn assist response 10/s, limit 18 rad/s², aiming
  1.35× tighter than the front wheels alone (`TurnBoost`). Tire grip is per car in Config and built into the asset.
- Model: wheelbase 11.4 (was 10.4), body ~17.8 long (was ~15.8); a tall front clip with the hood at 5.6 (was 5.0),
  beveled nose and ridge, grille / headlights moved up, taller front flares, the cab's lower body up to 5.0 (side
  glass starts higher). "Lift front end" was read as the model's shape, not a raised suspension — ask if a lifted
  stance was meant.
- Spawn car now checks room for the car's real size (from its template) instead of a fixed 9 × 18 box.
- Map: the zone signposts and the wooden jump ramps are gone (and their builders and the zone-name strings).

## Car stuck sometimes: wheels jammed against their own car (2026-11-23, owner: "why it stuck sometime")

- Cause (found by working out the geometry): a steered front wheel's inner edge swings into the chassis and front
  body once steering passes ~7°, and the wheels (separate assemblies) collided with them — jamming the steering and
  sometimes stopping the car. It also made turning feel heavy.
- Fix: CarKit adds NoCollisionConstraints between each wheel and its own chassis, seat and every solid body part (a
  `NoCollide` folder per wheel). Wheels still collide with the ground, rocks and other cars. Spec'd.
- Other things that stop the car on purpose: an empty tank (stall, "Out of fuel" notice) and being upside down
  (Flip).

## Full car physical experience, camera, HUD & Boost (2026-12-18)

Owner's choices:
- **Scope:** Full driving feel + dynamic camera + speedometer HUD + Boost (before ramming/wrecks).
- **Driving personality:** Weighty Off-Road Sim-cade — stronger body roll, real momentum and sand drag where braking
  and surface choice matter.
- **Camera:** Dynamic chase + orbitable — speed FOV, turn look-ahead, and bump/landing shake while still letting you
  freely orbit with mouse or stick.

Done (Claude's calls on how):
- Physics runs on `RunService.PreSimulation` instead of `Heartbeat` (eliminates the 1-frame force/steer delay) and
  casts 4 per-wheel ground rays (`CarController.sampleWheels`) instead of one center ray: grip, downforce and turn
  assist scale by `groundedCount / 4`, and left/right travel drives an anti-roll sway bar (`CarRules.antiRollTorque`).
- Surface physics (`CarRules.surfaceFromHit` / `surfaceStats`): packed dirt roads (`Road`, `Rut`, `RingRoad`, `Ground`
  material) give 1.0× speed and 1.15× grip with low rolling drag (0.8×); loose desert `Sand` drops speed to 0.88×,
  grip to 0.82× and raises coasting drag to 1.5×; `Rock` sits in between.
- `RustyPickup` tuned for weighty off-road sim-cade: deeper `Sag` (0.65), softer `DampingRatio` (0.45), lower `Grip`
  (3.8 / 1.05 g) and `LowEndTorque` (1.25×) launch pull.
- Handbrake (`Space` / `ButtonA` / touch `Drift`): cuts lateral grip (`0.28×`), locks rear wheel motors (`0.6×` brake
  torque) and boosts turn-in (`1.45×`).
- Boost (`LeftShift` / `ButtonX` / touch `Boost`): +35% speed, +45% torque, 3× fuel burn (`Config.Fuel.BoostBurnMultiplier`).
  Shift Lock moved to `RightShift` only so `LeftShift` stays dedicated to Boost (`input.spec` enforces no overlap).
- Client sends `SetDriveState(boosting, braking)` only when state changes; server validates driving + fuel > 0, burns
  3× fuel in `FuelService`, and replicates `Boosting` / `Braking` attributes so all players see brake/reverse/head lights.
- `CarCameraController` keeps `CameraType = Custom` (full orbit), adds speed/boost FOV (`70° → 84° → 92°`), `CameraOffset`
  look-ahead and G-force lag, and zero-drift additive terrain rumble + landing/crash shake (`CameraShake` setting).
- `FuelController` upgraded with a `Dash` panel above the fuel gauge (MPH speedometer, surface tag, `BOOST`/`DRIFT`/`STALLED`
  badge).
- **Car model & articulated mechanical overhaul (2026-12-18):** Owner asked for a much more realistic car model and
  everything about the car itself to be dramatically better. Rebuilt `CarKit` and `RustyPickup` inside the blocky-parts
  style: sculpted open wheel wells + 3-piece flares, 37" treaded off-road tires (`Tread1..10`) on deep-dish 6-spoke
  rims with brake rotors/calipers, visible coil `SpringConstraint`s + shocks + control arms, rear diff + driveshaft +
  skid plate + bull bar + roof light bar + rock sliders, detailed cab interior with a live `Motor6D` rotating steering
  wheel, `SpotLight` headlights, `PointLight` tail/reverse lights, `ExhaustFlame` boost glow, and suspension-mounted
  rear tire `SkidTrail`s. `cars.spec` updated to accept `Motor6D` as a joint alongside `WeldConstraint`.

- **Shipped 2026-12-19 (PR #17):** the steering column is welded after its model exists (the hub and spokes had no weld,
  so they would have dropped off the car). `cars.spec` already checks that every car part is welded.

## More fuel, steering tap fix, what comes next (2026-12-19)

Owner's choices:
- "Make fuel spawn more" — this replaces the 2026-11-23 "rare" oil. Still random and floating, no fixed spots.
- "Front wheel always wiggle when short click turn" (a playtest bug, see LESSONS.md).
- Next car work, in this order: **ramming + wrecks** (bible §5.5), then **more cars** (a fast buggy and a heavy truck
  beside the Rusty Pickup). Also asked: "improve the entire car 100 times more" — taken as these two plus the fixes.

Done (Claude's calls on how):
- `Config.Oil`: `MaxBarrels` 18 → 60, `SpawnEvery` 8 → 2 s with `SpawnBurst` 3 (the old rate needed 2.4 minutes just to
  reach 18), `InitialBarrels` 45 put out at server start a few per frame (`WarmupPerFrame` 4, gives up after a bounded
  number of frames if there is no ground), `Lifetime` unchanged (240 s).
- Half of new barrels (`NearCarShare` 0.5) go in a ring 120–450 studs (`NearMin` / `NearMax`) around a random car, so
  fuel is always within reach on a 2048-stud map; the other half stay anywhere. Set `NearCarShare` to a tiny number
  (it must stay above 0 for the spec) to make them all random again. Uniform by area (`FuelRules.ringOffset`).
- `PickupRadius` 8 → 11 and `Tick` 0.1 → 0.05 s: a boosting car moves ~8 studs per old tick and could pass through a
  barrel unseen. `fuel.spec` now fails if top speed × boost × `Tick` exceeds `PickupRadius`.
- `FuelPerBarrel` (30) and `BurnPerStud` are unchanged: "more fuel" was read as more barrels, not a bigger refill.
- Steering input is smoothed on the driver's client before it reaches the servo, the turn assist and the camera
  (`CarRules.steerFollow`; `SteerResponse` 14 /s builds up, `SteerRelease` 10 /s eases back, exponential so it can't
  overshoot). Cause: keyboard steering is a raw -1 / 0 / 1 step into a very fast, very strong servo.
  Not verified in Studio from the code side — see STUDIO_TESTING.md for what to check and which numbers to tune.

## Ramming and wrecks (2026-12-19)

Owner's choice: ramming + wrecks is the next car feature (bible §5.5 numbers, unchanged).

Done (Claude's calls on how — the bible was silent):
- **Detection from velocities**, not touch events: cars belong to their drivers' clients, so the server sees only what
  is replicated. Collision = two cars within 24 studs that were closing over 20 studs/s AND one changed speed by ≥ 12
  studs/s in one 0.05 s check. The speed change is what separates a hit from two cars passing close; 12 is above what
  hard braking (2.6) or a full-grip turn (~10) does in a check. World hit = speed lost in one check (capped at the
  speed the car had) over 40. A car-vs-car hit also blocks "world" damage for 0.8 s, because the bounce is replicated
  a check or two later and would otherwise count as a second, wall crash.
- **Sanity caps:** one hit ≤ `MaxHit` 60 (a full 100-health car always survives one hit; two big ones wreck it), speeds
  count up to 140, hits under `MinDamage` 1 are ignored, `HitCooldown` 0.8 s per pair / per car vs the world,
  `SpawnProtection` 3 s. Parked cars can be hit too (they are cars); the owner just spawns another.
- **Wreck:** the driver survives and is put beside the car (no deaths in this game), the car is removed, the owner gets
  a notice and the Spawn car cooldown is cleared (the car is gone, nothing to abuse). The new car has at least
  `RespawnFuel` (25) fuel and **full health**, so spawning again is the only repair. Not a free refill of fuel, but a
  free repair — tell me if the owner wants repairs to cost something (e.g. an oil barrel, or a longer cooldown).
- **Explosion** built from blocky parts, tweened on the client (no particle emitters, so no default textures); the
  flash and fireball are Neon with a real PointLight (Neon only on real lights). Sizes and times in
  `Config.Damage.Explosion`. `Config.Audio.Sfx.CarWreck` is a slot waiting for a free Creator Store sound id.
- Not built (not asked): smoke from a damaged car, repair pickups, assists / kill credit beyond the "You wrecked …"
  notice, the Studio-only dev panel buttons for damage.

## More cars (2026-12-19)

Owner's choice: "more cars" — a fast buggy and a heavy truck beside the Rusty Pickup.

Done (Claude's calls on how):
- **Roster:** Dune Buggy = light, quick, fragile, best on sand (74 speed, 70 health, 70 fuel, wide steering, less rear
  grip); Heavy Hauler = slow, tough, big tank, strong pull off the line, heavy in sand (50 speed, 160 health, 140
  fuel, 1.6x launch torque). Every number is in `Config.Cars.Models` and tuned by feel on paper only — they have not
  been driven in Studio. Names: "Dune Buggy", "Heavy Hauler" (`Car.*` strings).
- **Free to pick, no unlocks** (no coin system): the Cars menu lists them, the choice is saved in player data
  (`SelectedCar`, filled in automatically for existing players) and the Spawn car button builds it. Picking does not
  swap the car you already have; it applies the next spawn (the 15 s cooldown stays). A saved id that no longer
  exists falls back to the starter.
- **Same rules for all cars:** the fuel / oil rules, damage caps and boost-skip guard are checked against every car in
  the specs (a barrel is never more than a whole tank, a single hit never wrecks a full car, a boosting car can't skip
  a barrel). A bigger-tank car keeps `RespawnFuel` 25 minimum; a smaller one is capped at its own tank.
- **Looks:** blocky-parts style on the shared `CarKit` (wheels, suspension, steering joint) with `CarParts` helpers for
  the lights and exhaust the controller looks for by name. Head room above the seat matches the pickup (4.4 studs).
  Built from numbers only — **not seen in Studio**: expect to send screenshots for a polish pass.
- Not built: car unlocks / prices, a preview of the model in the menu, a second seat, per-car engine sounds.

## Automatic localization upload (2026-12-19)

Owner: "run lune and upload csv auto" — run the Lune build and upload the strings CSV without doing it by hand.

Done (Claude's calls on how):
- `lune run assets/build` was already current (rewriting it changed nothing), so there is nothing extra to run; CI's
  `--check` keeps it honest.
- **Upload through Open Cloud** (`PATCH apis.roblox.com/legacy-localization-tables/v1/localization-table/tables/{id}`,
  `x-api-key`): `tools/upload-localization` sends every CSV row as an entry (Key / Source / Context / Example, the same
  columns as the Creator Hub CSV upload) in requests no bigger than the API's own `maxEntriesPerUpdate` (falls back to
  50). **Add / update only: it never sends `delete`** (Roblox does not document what delete does, and a wrong delete
  would wipe live translations). Source-language text only, no translations sent.
- **Needs the owner:** an Open Cloud API key with the `legacy-universe:manage` permission and the game's localization
  table id, as the repository secrets `ROBLOX_API_KEY` and `LOCALIZATION_TABLE_ID`. Secrets never go in the repo or the
  chat. `.github/workflows/localization.yml` skips cleanly while they are unset, so merges are never blocked.
- **Not verified against Roblox itself** (no key here): the whole flow was tried against a fake local server (batching,
  headers, rejected entries, HTTP errors) and `--dry-run` works. The API is marked Experimental and does not document
  how entries are matched (Roblox says no two entries share a Source + Context, or a Key) or where the table id is
  shown; first run it from the Actions tab and look at the Dashboard.

## Dev panel (2026-12-19, build order 1.6)

Bible §5.6 only said what the panel does ("fill or empty the tank, damage or wreck your car, teleport to a zone, drop
an oil barrel next to you, clear all oil"). Claude's calls on how:
- **Who:** the owner's standing rule — Studio playtests only (`Config.Dev.AllowInStudio`), live servers only for
  `Config.Dev.AllowedUserIds` (empty, so nobody). `DevService` decides (`DevRules.allowed`); the Player attribute
  `DevTools` it sets only shows the menu button. Every `DevCommand` is checked again on the server, the remote
  accepts only a known command and a short optional target, 4 per second.
- **Buttons** (Config.Dev.Panel, one row each): Car — Fill tank, Empty tank (the car stalls on FuelService's next
  check), Repair car, Hurt car (25 health, goes through the normal damage code so the last hit wrecks it), Wreck car;
  Oil — Drop barrel (14 studs in front of you), Clear oil, Oil spawning ON / OFF; Teleport — one button per zone.
  **Repair car and Oil spawning are additions** the bible didn't list: with no repair in the game a damage test can't
  be repeated, and "clear all oil" is pointless when 3 new barrels turn up every 2 s (pausing also keeps a barrel
  out of the way while testing a stall).
- **Teleport** puts you on a random open spot of the chosen zone (Center, Scrublands, Mesa Flats, Badlands: the
  rings from `Config.World.Map.Zones`) — flat desert ground with nothing solid in a 14 × 8 × 26 box, so a car fits.
  The last ring stops 140 studs short of the border (the cliffs). Your car comes along (upright, at rest); on foot
  you stand beside it. Without a car only you move. The car's damage tracking is reset, so the sudden stop is not
  counted as a crash and it gets its 3 s spawn protection again.
- **Zone names** are the `Zone.*` strings (Center, Scrublands, Mesa Flats, Badlands), made for the 2.1 zone banner
  to reuse.
- **A dropped barrel** is a normal barrel (picked up, gone after 4 minutes) that doesn't count against `MaxBarrels`.
  The pause switch is the Workspace attribute `OilPaused`, so every client's panel shows ON / OFF.
- **Found while testing it, fixed in the same PR:** Studio's leftover `Workspace.Baseplate` (top at Y = 0) lay inside
  every barrel's 5-stud clear sphere (barrels float at Y = 4.5), so **no oil barrel could spawn at all** in a place
  that still had it. `MapService` now switches the Baseplate and stray SpawnLocations off (no collision, not found by
  queries). Nothing is deleted from the place. Not-yet-explained: in the first test run, one car vanished (chassis
  gone, driver respawned) a few seconds after a server-side `Sit`; three replays of the same steps did not repeat it.
- Not built: spawning a specific car, resetting the Spawn car cooldown, setting an exact fuel or health value,
  god mode, a speed multiplier.

## Front wheel shake while driving (2026-12-19, owner: "still have drive problem in front wheel")

The owner's note was short, so Claude drove the cars in Studio and measured it instead of guessing: with W held and the
steering target at 0 (straight), the logged front-wheel steer angle (`Steer.CurrentAngle`) was far from 0.

- **Measured before:** pickup 9–21° off straight on average while accelerating (peaks 44°), calm only at top speed;
  Heavy Hauler 10–27° (peaks 52°, the hinge limit). Buggy not measured before.
- **Cause:** `Strut` weighed 0.51 and `Knuckle` 0.36 next to a 14-mass tire (Hauler: the same cubes next to a 31-mass
  tire), while the motors push 6–13 thousand N·studs through them. The solver could not hold such light parts under that
  torque, so the steer hinge rang. Not the servo: torque 6,000 / 12,000 / 21,700 / 43,000 / 87,000 (the old value is
  the whole car's mass x gravity x radius) all shook while accelerating; lowering the drive torque and giving the parts
  weight both stopped it.
- **Fix** (`assets/cars/CarKit.luau`): both parts get `HUB_MASS_SHARE` 0.7 of their tire's weight (pickup 9.8 each)
  and are cubes `STRUT_SIDE` 0.9 / `KNUCKLE_SIDE` 0.8 of the wheel radius (pickup 1.7 / 1.5 studs; they are hidden and
  collide with nothing). Tried: weight 3 each (still shook), 6 (small shake left), 10 (clean on the pickup); a lighter
  wheel with 5-mass parts was worse; on the Hauler 31-mass parts in 0.9-stud cubes still shook, the same weight in
  2.2-stud cubes did not — spin inertia matters, so the cubes grow with the wheel.
- **Measured after** (real build, accelerating from a standstill, steering target 0): Rusty Pickup ≤ 0.4°,
  Dune Buggy ≤ 0.7°, Heavy Hauler ≤ 0.5°. Turning still follows (buggy: average 1.4° off at a 22° lock, no sluggishness).
- **Side effects the owner may notice:** the pickup weighs 296 instead of 239 (buggy 186, Hauler 594) — `CarService`
  sets springs and motor torque from the real mass, so top speed and acceleration should feel the same (drive torque
  rose in step: pickup 6.3k -> 7.8k). The car feels a touch heavier over bumps because more of its weight now sits in
  the wheels (unsprung). Tell Claude if it feels wrong; the share is one number.
- **The car that vanished (see the dev panel entry):** it happened a second time in this session's testing, while
  driving cars with the old light hubs (the car's body part was gone, the wheels were left behind). That fits a physics
  blow-up that flings the body out of the world, and it did not happen again in about 25 runs on the heavy hubs; not
  proven. If a car ever disappears, tell Claude.

## Look change: realistic Wreckfest-style demolition (2026-12-21, owner)

Owner: "rn look to cartoon and i want it to be more realistic like more wild, more exaggerate bomb, more chaos like
physic and no AI slop look". Claude looked at the current Studio view first (flat pastel sand, teal blocky cacti, hazy
flat mesas) and asked three things; the owner answered:
- **Which realistic look?** Wreckfest demolition (over Mad Max gritty or a clean racer): mud and dirt, cars that crumple
  and lose parts. **What first?** Explosions + crash chaos (the recommended order). **Where do models and textures come
  from?** "1 + 2": parts built in code with Studio-generated PBR materials, **and** free Creator Store meshes (Claude
  shows candidates and the owner approves before anything is used).
- This **reverses** the blocky-parts style (2026-11-19). CLAUDE.md (Taste, Standing decisions, Status) and bible §3 say
  so; the `roblox-blocky-parts-style` skill is left in the repo but no longer applies. Order of work agreed: (1) this
  PR, explosions and wreck chaos; (2) crash chaos on every hit: parts shear off, damaged cars smoke and burn; (3)
  lighting + ground realism; (4) realistic car models; (5) map props; HUD polish after. Nothing in the map or the cars
  changed yet, so they still look like the old style until their turn.

Done in this PR (Claude's calls on how, where the bible was silent):
- **Real particles, from the engine's own textures** (`rbxasset://textures/particles/fire_main.dds`, `smoke_main.dds`,
  `explosion01_main.dds`; checked in Studio that they render): never the default white sparkle (the owner's asset rule).
  `assets/vfx/Particles` turns plain tables into emitters; the asset builder writes them (Lune supports every property).
- **The blast is layered, not one ball:** Fireball + Core (bright, fast), a dust ring along the ground
  (`Disc` shape, found by a ray under the wreck), a smoke plume emitted in 7 bursts 0.2 s apart so it rises as a column
  with lighter puffs among the dark, embers that streak and fall. First versions were a solid black ball (all smoke
  at once, nearly opaque) and a flash light that blew the sand out to flat yellow; both fixed (see LESSONS).
- **The car is not removed, it is wrecked:** `CarService.wreck` hands the car to `WreckService` (a handler hook, so
  CarService doesn't depend on it), which cuts the body into chunks and flings them. Real physics, server-simulated;
  parts below `SmallPart` studs³ don't collide so ~270 parts stay cheap; lifetime 24 s, at most 4 wrecks. Chunking
  is by position (3 x 2 x 4 cells of the body's extent) so it works for every car without per-car names.
- **Tires come off, the hidden steering cubes are deleted** (with the arms and shocks welded to them) so no loose
  hardware falls through the ground.
- **Chain blast (my call, flagged):** a wreck shoves and hurts cars within 55 studs (up to 32 health, 70 studs/s),
  0.2 s later so it ripples. Safe in the spawn center and for 3 s after a car appears; nobody gets kill credit; one
  blast can never wreck a full car. This is gameplay the owner didn't ask for in so many words ("more chaos like
  physic"): tell Claude if it is too much, every number is in `Config.Damage.Wreck`.
- **Camera shake** now also works on foot (it used to run only while driving), scaled by distance to the blast.
- **Dev panel gets a Blast button** (a wreck-sized explosion 25 studs in front of you): the only way to test the chain
  blast with one player.
- **Sound is still missing:** the `CarWreck` slot is empty. A free Creator Store explosion sound needs the owner's OK
  and an id (ask before anything that isn't clearly free).
- **Not built yet (next PR):** parts shearing off on ordinary hits, damaged cars smoking and burning, wrecks as obstacles
  that can still be rammed, burning oil barrels, scorch marks on the ground. Not checked with two real players
  (chain blast tested by aiming a Blast at the player's own car).

## Crash chaos on every hit (2026-12-21, step 2 of the realistic look)

Step 2 of the order agreed with the owner (see "Look change"): not only a wreck but every hard hit should show it.
Claude's calls on how:
- **Shearing:** a hit that takes 8+ health off a car that survives it tears off chunks of body, one more chunk for every
  14 more damage, at most 3 (a full-speed ram of ~45 damage = 3 chunks). The chunks are the same ones a wreck uses
  (3 x 2 x 4 cells of the body), chosen by weight: the outside cells (bumpers, fenders, tailgate) are 3 times likelier
  than the cab. They fly away at 25–60 studs/s with real physics and lie 30 s (at most 24 lie around; the oldest
  vanishes). The body parts weigh nothing, so a car does not drive differently with a missing hood; it just looks hit.
  The layout of the cells is worked out once from the whole body, so a chunk is the same chunk at the first hit and
  at the wreck, and a wreck only flings what is still on.
- **Hit effects:** the server tells every client where a car was hit and how hard (`CarHit`); they throw sparks (streak
  particles), paint / metal flecks and a puff of dust there, and the camera jolts if it is near (shake up to 90 studs).
- **Damaged cars smoke, then burn:** below half health grey-then-dark smoke from the hood, thicker the lower it goes;
  below a quarter flames and an orange glow. Done on each client from the replicated Health attribute, so no network
  traffic; a wrecked car loses it (the wreck's own fire takes over). The smoke comes from 30% of the chassis length ahead
  of its middle, 2.4 studs up, the same for every car.
- **No gameplay change:** damaged cars don't lose speed or power. Not built (not asked): a damaged car's top speed
  dropping, wheels coming off before the wreck, tires going flat, the hood flying off at low health.

## Realistic look, step 3: lighting and ground (2026-12-21)

Step 3 of the order agreed with the owner ("do all step"). Claude's calls:
- **Light from code:** `LightingService` applies `Config.World.Lighting` at start-up: sun at 15.8 h (long shadows), warm
  tint, low sky fill so shadows are dark, dust haze near the horizon with a dusty-blue sky overhead, desaturated
  (-0.26) higher-contrast grade, weak bloom, no depth of field. It also removes duplicate effects left in the place
  (it had two Atmospheres and two SunRays; only one is effective, so which one won was luck).
- **Textures:** Studio's material generator returns four candidate colour images per request, not a finished
  PBR material, so only colour maps are used: pebbled flat sand, gravelly dirt (roads), red strata (mesas). Ids and tile
  sizes are in `Config.World.Surfaces`; `lune run assets/build` writes one MaterialVariant file each
  (`assets/generated/surfaces`, mapped to MaterialService in `default.project.json`) because a game script cannot
  set a variant's BaseMaterial (plugin-only). `SurfaceController` then calls `SetBaseMaterialOverride` per client (works
  from a LocalScript). Physics is unchanged: cars still see Sand / Ground / Sandstone.
- **Palette made near-neutral** (Sand, Dirt, Mesa, Sandstone) because a part's colour multiplies the picture; the first
  try was Mars-orange. **Not yet re-checked in Studio after that last colour change and the sun-tint change.**
- **Needs the owner:** restart `rojo serve` once (the project file gained a MaterialService entry) and reconnect
  the plugin; until then the three variants only exist where Claude created them by hand in the open place. Not built:
  tire dust, normal / roughness maps, the Rock / Slate / Wood materials (only 3 are textured).
- **Left of "do all step":** step 4, realistic car models (rust, dents, grime; shortlist of free Creator Store
  meshes for the owner to approve first), and step 5, map props (cacti, rocks, poles). Not started.
