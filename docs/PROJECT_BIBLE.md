# CarOff — project bible

The design spec. Written in the kickoff (2026-11-19) from the owner's answers and reshaped by the owner on
2026-11-23 (no town, no coins, oil is fuel only, car spawn button). Every number here is a value in
`src/shared/Config` (keep both in sync). Numbers marked *(tune)* are Claude's first guesses — change them after
playtests. Sections with *TBD* are still open — ask before building them.

## 1. Pitch

- **One line:** Spawn your car in the middle of a huge desert, hunt the floating oil barrels that keep your tank
  alive, and ram rival cars out of the way before you run dry.
- **Genre:** car survival / scavenging in an open desert. Oil is the only fuel; there is no money.
- **Players per server:** 12 (`Config.World.MaxPlayers`), all PvP, everyone in the same open map.
- **Session shape:** open roam, no rounds or timer; new players join and drive at once.
- **Platforms:** PC, phone, tablet, console (every control on keyboard/mouse, touch and gamepad).

## 2. Core loop

- **First 10 seconds:** spawn on a sand pad in the open center, press **Spawn car**, hop in, drive out.
- **Minute to minute:** drive the desert → spot a glowing barrel floating over the sand → drive through it for fuel
  → watch the fuel gauge, because driving burns it → beat other cars to the next barrel, or ram them.
- **The tension:** barrels appear at random places and a tank burns fast, so you have to keep moving and choose: chase a far
  barrel on a low tank, or stay near where they tend to be found. Running dry stalls your car; spawning it again
  gives only a little fuel and has a cooldown.
- **Long term:** *TBD* (owner, 2026-11-23: no coins; progression to be decided).

## 3. Look and feel

- **Art direction (owner, 2026-12-21): realistic Wreckfest-style demolition** — "less cartoon, more realistic, more
  wild, bigger bombs, more chaos like physics, no AI-slop look". It replaces the blocky-parts style of 2026-11-19
  (skill `.claude/skills/roblox-blocky-parts-style` no longer drives new work). Gritty and dirty, not clean: scorched
  and rusted metal, dust, real fire and smoke, things breaking and flying apart with real physics. Built in code
  from parts plus Studio-generated PBR materials, and free Creator Store meshes the owner approves first; never the
  generic bright / neon / flat-pastel look. **Done so far:** explosions and wrecks (§5.5). **Still the old look, to be
  redone in order:** lighting and ground, then the car models, then the map props. Subject unchanged: open desert,
  mesas, dirt roads, edge cliffs. Maps and cars stay built in code (`maps/layouts`, `assets/`).
- **Map palette:** `maps/lib/Palette.luau` — the muted palette from the skill.
- **UI:** dark slate `#1E1E24` + the sunset orange accent `#FF7A1A` (`Ui/Kit.Colors`).
- **Audio:** free Creator Store only (`Config/Audio.luau`): desert-rock music, engine loop, boost, crash, wreck,
  oil pickup (`OilPickup` slot).

## 4. Controls

Driving uses Roblox's own vehicle controls (VehicleSeat), so it works on every device. Jumping is off while driving
(it would throw you out of the seat).

| Action | Keyboard / mouse | Gamepad | Touch |
| --- | --- | --- | --- |
| Drive / steer | W A S D or arrows | Left stick, RT gas, LT brake | Thumbstick |
| Spawn car (on foot) | C | D-pad Down | Spawn car button (bottom) |
| Enter / exit car | E | B | Prompt / Get out button |
| Handbrake / drift (while driving) | Space | A | Drift button |
| Boost (hold, while driving) | Left Shift | X | Boost button |
| Flip car (when upside down) | R | Y | Flip button (shows only when flipped) |
| Menu | M | D-pad Up | Menu button |

`Config.Controls`. On touch, Get out, Boost and Drift show only while you drive and Flip only while your stopped car is
upside down. Shift Lock uses Right Shift so Left Shift stays dedicated to Boost.

## 5. Systems

### 5.1 Map (`maps/layouts/Desert.luau`)

- One huge square, **2048 × 2048 studs**, ground top at Y = 1 (`Config.World.Map.Origin = {0, 1, 0}`, so a leftover
  Studio Baseplate hides under it). **No town** (owner, 2026-11-23): the middle is open sand.
- **Center** (`CenterHalfSize` 60): plain sand where two dirt roads cross; 4 spawn pads between the roads; nothing
  else stands there.
- **Zones** by distance from the center (square rings, `max(|x|, |z|)`), each its own sand color: Scrublands
  60–500, Mesa Flats 500–800, Badlands 800–1024 (cliffs take the last ~125 studs).
- **Desert:** the two crossing dirt roads out to the cliffs with telephone poles, a ring road at 500, mesas,
  boulders, saguaros, bushes and dead trees. **No signs and no jump ramps** (owner, 2026-11-23).
- **Edge:** a ring of tall cliffs plus an invisible wall so no car leaves the map.
- Streaming: min radius 256, target 1024 *(tune in the performance pass)*; the ground is Persistent, mesas and
  cliffs show as low-detail meshes when far away.

### 5.2 Cars

- Built in code (`assets/cars/` → `ReplicatedStorage.Assets.Models.Cars`): a heavy chassis with the massless body
  welded on, a VehicleSeat, 4 wheels on sliding struts with springs, motor hinges on all 4 wheels (4-wheel drive) and
  servo steering on the front two. The driver's client owns the car's physics and runs the motors; the server owns
  fuel and health, and owns a parked car (its motors hold it like a parking brake).
- **Three cars** (owner, 2026-12-19: "more cars"), picked in the **Cars** menu (left-edge button, saved as
  `SelectedCar`) and built by the Spawn car button — a new pick applies the next time you spawn:
  | Car | Top speed | Health | Tank | Character |
  | --- | --- | --- | --- | --- |
  | **Rusty Pickup** (starter) | 62 | 100 | 100 | the all-rounder |
  | **Dune Buggy** (`DesertBuggy`) | 74 | 70 | 70 | light, quick, twitchy, best on sand; open wheels and a roll cage |
  | **Heavy Hauler** (`HeavyTruck`) | 50 | 160 | 140 | slow and tough, strong pull off the line, heavy in sand; flatbed |
  Each is `Config.Cars.Models.<Name>` (same stats, one builder in `assets/cars/` on the shared `CarKit` + `CarParts`).
  Fuel burn, damage, boost and the camera work the same for all; everything below describes the Rusty Pickup unless
  it says otherwise.
- Driving (`Config.Cars.Models.RustyPickup`, weighty off-road sim-cade): top speed 62 (on packed dirt roads; ~55 in
  loose sand), reverse 22, acceleration 26 (with 1.25× low-end launch torque), braking 52, coasting 5 (1.5× rolling
  drag in sand, 0.8× on roads); front wheels turn 42° standing still, 24° at top speed (280°/s); springs sag 0.65
  studs, damping ratio 0.45. Tires grip 1.4 in front and 0.9 at the rear. In a turn each wheel spins at its own speed
  (`CarRules.wheelFactor`).
- **Physical driving helpers** (run on `PreSimulation` by the driver's client through `Assist` and `TurnAssist`,
  scaled by how many wheels touch the ground via 4-wheel raycasts): **surface feel** (Road vs Sand vs Rock speed,
  grip and rolling drag), **grip** (rate 3.8/s, cap 1.05 g), **downforce** (0.55 studs/s² per stud/s), **anti-roll**
  sway bar (`AntiRoll` 0.55 from left/right compression), **turn assist** (1.25× bicycle rate, response 8.5/s, cap
  15 rad/s²), and **air levelling** (4.5/s²). **Handbrake** (Space / A) cuts lateral grip (0.28×), locks rear wheels
  and boosts turn-in (1.45×) for drifting.
- **Camera & HUD** (`CarCameraController`, `FuelController`): orbitable custom chase camera with speed/boost FOV
  (70° → 84° → 92°), turn look-ahead, G-force lag, terrain rumble and landing/crash shake (respects `CameraShake`);
  working head/tail/brake/reverse lights on all cars; bottom dash showing MPH, surface (`DIRT ROAD`/`SAND`/`ROCK`/`AIRBORNE`),
  `BOOST`/`DRIFT`/`STALLED` badge and the FUEL bar.
- **Look (Rusty Pickup):** a rugged off-road pickup (`Wheelbase` 11.8, `37"` treaded tires on deep-dish 6-spoke rims with
  brake rotors and calipers, visible coil springs, shocks and control arms) with sculpted open wheel wells and
  3-piece fender flares; front steel skid plate, tubular bull bar, recovery hooks and fog lights; dual headlights
  (`SpotLight`s) and roof off-road light bar; sloped power-bulge hood with cowl vents and wipers; rock sliders,
  twin-arm mirrors with glass, full cab interior (contoured bench, headrests, gauge hood, glowing dial strip, shifter,
  live `Motor6D`-animated steering wheel); ribbed pickup bed with wheel tubs, headache roll bar, slanted spare tire,
  toolbox and jerry can; dual exhaust with boost glow, multi-lens tail/reverse lights (`PointLight`s) and rear tire
  skid trails.
- **Spawn car** (owner, 2026-11-23): there is no automatic car. On foot, the Spawn car button (C / D-pad Down) puts
  your car on clear flat ground beside you (right, left, front or back), facing your way, replacing your old one.
  Once every 15 s. The first car has a full tank; a car spawned again keeps the old car's fuel but at least 25 — a
  way out when stranded, not a free refill. Leaving the game removes your car.
- **Enter:** the Drive prompt on the driver's door (E / B / tap), shown only to the owner; only the owner drives.
  **Exit:** Interact (E / B / Get out button) puts you beside the driver's door.
- **Flip:** when the car is upside down and slower than 5 studs/s, Flip (from the seat or within 30 studs) rights
  it after 1 s, lifted 4 studs.
- **Boost** (hold Left Shift / X): +35% top speed and +45% torque, burns fuel 3× as fast (`FuelService` via
  `SetDriveState`). No cooldown — fuel is the limit.

### 5.3 Fuel

- Tank 100 (starter, `Config.Cars.Models[...].Tank`). Driving burns **1 fuel per 25 studs** (range ~2,500 studs),
  boosting 3× (from 1.5). *(tune)* The server measures the distance the car really moved while its owner drives
  (capped at 120 studs/s) — `Config.Fuel`, `Services/FuelService`.
- **Refuel only from oil barrels** (owner, 2026-11-23) — no pumps.
- Tank empty → the car **stalls** (the server takes its physics, it rolls to a stop) with a notice; it starts again
  as soon as oil gets in. Otherwise: Spawn car (≥ 25 fuel, 15 s cooldown).
- **Gauge:** a FUEL bar at the bottom while you drive; turns red below 20 %, with a "Low fuel" notice.

### 5.4 Oil barrels (`Config.Oil`, `Services/OilService`)

- **Plenty, and random** (owner: "rarely random" 2026-11-23, then "make fuel spawn more" 2026-12-19): up to **60** on the
  map, **45** out when the server starts, then up to 3 more every 2 s while there are fewer. Half of the new ones
  appear 120–450 studs from a random car (so fuel is never far away), the rest anywhere; each at a
  random spot of open desert ground (not in the center, not by the cliffs, never inside rocks or under a mesa) —
  there are no fixed oil spots. An untouched barrel disappears after 4 minutes, so they keep moving around.
- **Floating:** each hovers 3.5 studs above the sand, bobbing and turning (client-side), with a warm glow — a dark
  steel drum with orange bands (`assets/props/OilBarrel.luau`).
- **Pickup:** drive within 11 studs of one (checked every 0.05 s, so a boosting car can't skip it): **+30 fuel** (up to a full tank) and a "+30 fuel" notice. A car with a
  full tank leaves it for someone else. Oil is fuel only — nothing to carry, sell or bank.

### 5.5 Ramming and wrecks (build order 1.5 — built 2026-12-19)

- Car health 100 (starter). When two cars hit with a closing speed over 20 studs/s, the car that is hit takes
  **(speed − 20) × 1.5** damage and the rammer takes 30% of that. Hitting the world over 40 studs/s does
  **(speed − 40) × 0.5**. *(tune)* The server works this out from replicated velocities, with sanity caps.
- **Wreck** at 0 health: a big explosion, and the car **blows apart and burns on the ground** (below); spawn a new one
  (Spawn car rules above).
- **Spawn center is safe:** no damage within `CenterHalfSize`.
- **How it works** (`Config.Damage`, `Services/DamageService`, `Shared/DamageRules`): every 0.05 s the server looks at
  each car's velocity. Two cars within 24 studs that were closing in over 20 studs/s **and** whose speed really changed
  (≥ 12 studs/s, so near misses and hard turns don't count) have collided; the car driving at the other faster is the
  rammer. A car that loses over 40 studs/s in one check (and wasn't in a car hit) hit the world. Sanity caps: one hit
  does at most **60** (a full car survives any single hit), speeds count up to 140, damage under 1 is ignored, the same
  pair / car can only be hurt again after 0.8 s, and a new car is safe for 3 s.
- **On a wreck** (2026-12-21, owner: "more exaggerated bomb, more chaos like physics"): the driver is put beside the
  car unhurt and everyone sees a real particle explosion — a fireball and hot core, a ground dust ring, a rising plume
  of dark smoke with lighter puffs, streaks of embers, a flash of light — and the camera shakes by how near you are
  (`Assets.VFX.CarExplosion`, `Controllers/WreckController`, `Config.Damage.Explosion`). The car itself is **blown
  apart with real physics** (`Services/WreckService`, `Shared/WreckRules`, `Config.Damage.Wreck`): the drive parts go
  so every tire comes off; the body is cut into 3 x 2 x 4 chunks by where its parts sit; each chunk but the one
  around the hull flies off sideways and up, the hull is thrown ~23 studs up and tumbles; everything is scorched
  toward soot; the hull and the two biggest chunks burn (`Assets.VFX.WreckFire`: flames, smoke, a flickering light)
  for 18 s; the wreck lies there 24 s, at most 4 at once (the oldest goes first).
  **Chain blast:** 0.2 s later the blast hits every other car within 55 studs: shoved away (up to 70 studs/s) and
  hurt (up to 32 health, less with distance; never in the spawn center, never within 3 s of spawning), so a wreck next
  to others can wreck them too. Whoever wrecked it gets "You wrecked Sam's car!" (blast kills credit nobody). The
  owner may press Spawn car straight away (no cooldown; the new car has at least 25 fuel and **full health**).
  There is no repair: a fresh car is the repair.
- **Crash chaos on every hit** (2026-12-21): a hit that takes 8+ health but doesn't wreck the car shears 1–3 chunks of
  body off it (more with harder hits, likelier from the outside), which fly away and lie 30 s; sparks, flecks and dust
  are thrown where it happened and the camera jolts by distance (`Config.Damage.Shear / Hit`, `WreckService.shear`,
  `Controllers/CrashController`). A car smokes from the hood below half health and burns below a quarter
  (`Config.Damage.Smoke`, `Assets.VFX.DamageFx`). It still drives the same.
- **HUD:** a HEALTH bar above the key hints while driving (green, red below 30 %, flashes when hit). A `CarWreck` sound
  slot exists in `Config.Audio` (silent until an id is set).

### 5.6 Dev panel (Studio-only — built 2026-12-19)

Fill or empty the tank, damage or wreck your car, teleport to a zone, drop an oil barrel next to you, clear all oil,
and (2026-12-21) **Blast**: a wreck-sized explosion 25 studs in front of you that shoves and hurts the cars near it.

- **Who:** inside Studio playtests (`Config.Dev.AllowInStudio`); in live servers only `Config.Dev.AllowedUserIds`
  (empty). A **Dev** button in the left menu, shown only to allowed players; `Services/DevService` checks every
  command again on the server.
- **Buttons** (`Config.Dev.Panel`): *Your car* — Fill tank, Empty tank, Repair car, Hurt car (`DamageAmount` 25),
  Wreck car; *Oil barrels* — Drop barrel (`DropDistance` 14 studs ahead), Clear oil, Oil spawning ON / OFF;
  *Teleport* — Center, Scrublands, Mesa Flats, Badlands (random open ground in the zone, your car comes along).

## 6. Economy and progression

- **No currency** (owner, 2026-11-23: no coin system). Coins were removed from the data (migration 1 → 2).
- **Levels / XP:** the template's level system is still there but nothing gives XP. *TBD*.
- **Retention:** *TBD*. No rewards for likes; group-join rewards are fine. Private servers earn nothing.

## 7. Monetization

*TBD* — the owner decides before Phase 3. Rules: no pay-to-win unless the owner says so; paid random items show every
outcome and its exact odds and respect `PlayerPolicyService`; no rewards for likes.

## 8. Build order

Each item is one PR, testable in Studio, tracked in `docs/PROGRESS.md`. Reshaped 2026-11-23 (no town, selling,
coins or garage).

**Phase 1 — playable core**

1. **1.1 Desert map** — done (town removed 2026-11-23).
2. **1.2 Starter car** — done (now spawned with the Spawn car button).
3. **1.3 Fuel** — done (pumps removed 2026-11-23).
4. **1.4 Floating oil + car spawn button + open center** — done 2026-11-23.
5. **1.5 Ramming + Boost:** car health, crash damage, safe center, wrecks; Boost action — done 2026-12-19 (Boost
   2026-12-18, ramming + wrecks PR #19).
6. **1.6 Dev panel** (Studio-only) for testing all of the above — done 2026-12-19.

**Phase 2 — polish**

1. **2.1 HUD polish:** speedometer, compass arrow to the nearest barrel / the center, zone name banner.
2. **2.2 First-drive guide:** spawn your car, find your first barrel.
3. **2.3 Map detail pass:** ranch, ruins, derricks, more props, music and sounds.
4. **2.4 Progression** — *TBD* (owner decides).

**Phase 3 — launch**

1. **3.1 Monetization** (owner decides what first).
2. **3.2 Performance pass** on low-end phones (streaming, part counts, car physics).
3. **3.3 Store art:** icon and thumbnails (many styles to pick from).
4. **3.4 Launch check** (`docs/LAUNCH.md`).

## 9. Launch checklist

See `docs/LAUNCH.md` and `lune run tools/launch-check`.
