# Studio testing notes

How to test each system in Studio, debug switches, playtest history and known limits. Add a section with every
feature; after each playtest, a dated line with the owner's notes and what was fixed.

## First run

1. `rojo serve`, open a new place (Baseplate), Rojo plugin → **Connect**. `Workspace.Desert` and
   `ReplicatedStorage.Assets` appear. The Baseplate's own `Baseplate` and `SpawnLocation` can go (Output reminds you):
   they're buried under the desert ground and turned off, so they do no harm. Delete any old `Workspace.Town` or
   `Workspace.Lobby` left in the place (Rojo doesn't remove them).
2. **Save the place** once (keeps the TextChatService and lighting switches).
3. File → Publish to Roblox, then Game Settings → Security → **Allow Studio Access to API Services** (saving).
4. Play: no loading screen (not even Roblox's): you spawn on a sand pad in the open center. Output
   should have no red errors. If data can't load (place not published, or API access off) you are kicked with "Your
   progress could not be loaded": publish + enable API access, or set `Config.Data.UseMockInStudio = true`.

## Base systems

- **Input:** press M / D-pad Up (Menu). With `Config.Dev.LogInput = true`, Output prints each action and device.
- **Saving:** change a setting (once a Settings screen exists), leave, rejoin: it stays (not with
  `UseMockInStudio`, which forgets everything when the test ends).
- **Notices:** the server's `Notify` remote shows a short message at the top (e.g. `Data.LoadFailed`).
- **Two players:** Test → Clients and Servers → 2 players.

## Desert map

- Restart `rojo serve` after map files are added or removed. If the sky looks plain, check `Lighting` has
  `Atmosphere`, `ColorCorrection` and `SunRays` and `ClockTime` 14.5; set them by hand if Rojo didn't.
- The center is open sand: two dirt roads cross in the middle, 4 spawn pads between them, no buildings or walls.
- Fly the Studio camera out: roads with poles, ring road, mesas, blocky cacti, cliffs on every edge — no signs and
  no ramps; you can't leave the map. Nothing should flicker
  (`maps.spec` checks every top surface).

## Car

- On foot, the **Spawn car** button (bottom; C / D-pad Down) puts your Rusty Pickup on open ground beside you. Next
  to a mesa or another car it tries another side; with no room at all you get "No room for your car here". Pressing
  again within 15 s shows a wait notice; a new spawn replaces your old car.
- Walk to the driver's door (the car's left): the **Drive** prompt (E / B / tap). Other players don't see it.
- Drive with W A S D / arrows (gamepad: RT gas, LT brake, left stick; phone: thumbstick): forward on W, turns the
  right way, tight turns at low speed work, brakes then reverses on S, rolls to a stop when you let go. Space does
  nothing while driving. **E / B / Get out** puts you beside the driver's door.
- Roll it over on a mesa slope: when it stops, the Flip hint (R / Y) or Flip button shows; after 1 s it's on its wheels.
- Two players: each spawns their own car and can't drive the other's.
- Feel (2026-12-18, weighty off-road sim-cade): driving on dirt roads feels faster and firmer than loose sand (higher
  MPH and less coasting drag); sharp turns lean the body with controlled roll; **Space / A** (handbrake) kicks the
  rear out into a drift; **Left Shift / X** (Boost) surges speed (+35%) and burns fuel 3× faster; **TailLight** glows
  bright red while braking/handbraking and warm white in reverse; **Dash** shows live MPH, surface (`DIRT ROAD` /
  `SAND` / `ROCK` / `AIRBORNE`), and `BOOST` / `DRIFT` / `STALLED`; **Camera** widens FOV with speed/boost, stays
  orbitable with mouse/stick, and shakes on sand bumps, hard landings and wall crashes (respects Settings > Camera
  Shake).
- Tuning (all in `Config.Cars.Models.RustyPickup`): slides → raise `Grip` or `RearTireFriction`; turns too sharp /
  spins out → lower `TurnBoost`, `TurnResponse` or `SteerAngle`; turns too slowly → raise `TurnBoost` /
  `TurnLimit` or lower `RearTireFriction`; flips in turns → raise
  `Downforce` or lower `SteerAngleAtTopSpeed`; floaty in jumps → raise `AirLevel` (0 turns it off); too bouncy →
  raise `DampingRatio`; slow off the line → raise `Acceleration`.

## Fuel and oil

- Drive: the FUEL bar shows at the bottom and drains as you drive (~2,500 studs on a full tank). Below a fifth it
  turns red and a "Low fuel" notice shows once.
- Oil barrels float, bob and turn above the sand with a warm glow — plenty (up to 60 on the whole map, 45 at the
  start, up to 3 more every 2 s), at random places, never in the center or by the cliffs, never in rocks. Drive through one: "+30 fuel" and the
  bar jumps. With a full tank you pass through and it stays. An untouched barrel moves elsewhere after 4 minutes.
- Run dry: "Out of fuel" notice, the car rolls to a stop and won't drive. Getting oil into it starts it again; or
  Spawn car (new car with your old fuel, at least 25).
- Quick tests: `Config.Fuel.BurnPerStud` = 1 (empty in 100 studs); `Config.Oil.SpawnEvery` = 1 and
  `MaxBarrels` = 60 to find barrels fast. Put them back after.

## Dev panel

- Studio playtests only (`Config.Dev`): a **Dev** button shows under **Cars** on the left (it never shows in a live
  server unless your UserId is in `Config.Dev.AllowedUserIds`). Press it (or M, then pick it): three rows of buttons.
- **Your car** (press Spawn car first, else "Dev: you have no car"): *Fill tank* / *Empty tank* (the FUEL bar jumps; an
  empty tank stalls the car and shows STALLED, filling it starts it again), *Repair car* (HEALTH bar full), *Hurt car*
  (-25 health; the 4th press wrecks a full starter car), *Wreck car* (explosion, driver stands beside it, press Spawn car).
- **Oil barrels:** *Drop barrel* (one floats 14 studs in front of you; drive into it with a part-empty tank to refuel),
  *Clear oil* (every barrel gone), *Oil spawning: ON / OFF* (OFF = no new barrels, so Clear oil stays clear).
- **Chaos → Blast:** a wreck-sized explosion 25 studs in front of you (see Wrecks and explosions below).
- **Teleport:** Center / Scrublands / Mesa Flats / Badlands put you (and your car, upright, at rest) on open ground
  in that zone — also while you drive. Nothing should be inside you, no crash damage on arrival, no "Dev: no open
  ground" unless a try really finds no room (press again).
- Every press shows a short "Dev: …" notice at the top.
- Checked in Studio by Claude (2026-12-19, one player): every button, a teleport to each zone with and without a
  driver, the wreck and the 4-hit Damage wreck, no-car notice, pause / resume oil.

## Front wheels (fixed 2026-12-19)

- Drive each car (Cars menu, Spawn car) and floor W on open sand: the front wheels stay **straight** the whole way, from
  a standstill through the push to top speed — no flapping, no shimmy, no jumping at the launch. Steer left and right
  and tap A / D: the wheels follow smoothly and settle back straight.
- All three cars are heavier than before (pickup 296, buggy 186, Hauler 594); speed and pull should feel the same.
- If a wheel looks crooked at a standstill or the car feels different, tell Claude which car and what you did.
- How it was measured (for Claude, in Studio): log `Wheels.FL.Steer.CurrentAngle` against `TargetAngle` per speed bin
  while holding W (see LESSONS.md); every car must stay under about 1° with the target at 0.

## Wrecks and explosions (2026-12-21)

- Wreck a car (hit things until health is 0, or Dev panel → **Wreck car**): a loud flash of fire, a ring of dust racing
  out along the sand, embers, then a tall column of dark smoke. The car **flies apart**: tires bounce away, panels
  and chunks scatter 40–100 studs, the hull flips through the air and lands scorched and burning; flames and smoke
  burn on the hull and on two pieces for about 18 s, the pieces vanish after about 24 s. The camera shakes if you are
  near (Settings → Camera Shake must be on). You stand beside it, unhurt; **Spawn car** works at once.
- Dev panel → **Chaos → Blast**: the same explosion 25 studs in front of you with no car wrecked. A car within about 55
  studs is shoved away and loses health (about 17 at 25 studs). **Not** in the spawn center and not for 3 s after spawning.
- With **2 players** (Test → Clients and Servers): park near each other, wreck one: the other car should be thrown
  and hurt a little; nearly dead cars can chain-wreck.
- Performance: wreck several cars in a row (Dev panel): at most 4 wrecks stay (the oldest vanishes at once); frame rate
  should stay fine on your PC; tell Claude if it stutters.
- If it is too much or too little: `Config.Damage.Wreck` (flight speeds, how many chunks, burn / life time, blast
  radius / damage / push) and `Config.Damage.Explosion` (flash light, camera shake). The look of the particles lives in
  `assets/vfx/CarExplosion.luau` / `WreckFire.luau` (run `lune run assets/build` after editing).

## Crash chaos (2026-12-21)

- Ram a rock or another car hard (or Dev panel → **Hurt car**, 25 each): sparks, flecks and dust fly where the car was
  hit, the camera jolts, and **chunks of body tear off** — a bumper, a fender, the tailgate, a toolbox — and lie on the
  sand a while (they vanish after about 30 s; the car keeps driving the same).
- Below **half health** the hood smokes (thicker and darker as health drops); in the **last quarter** it burns with an
  orange glow. Repair car (Dev) clears it. Wreck it: the usual big explosion, and the sheared pieces go with it.
- Tune: `Config.Damage.Shear` (what counts as a hard hit, how many chunks, how they fly, how many lie around),
  `Config.Damage.Hit` (the camera jolt), `Config.Damage.Smoke` (where smoke starts, how thick, where it comes from).

## Playtests

- **2026-11-19 (owner):** 1. front of the car glitches (flickers), 2. hard to turn and sometimes stuck, 3. cab a
  bit small. Fixed: 1. the windshield glass overlapped the pillars' slopes and the headlights overlapped the grille —
  now side by side (a cars spec checks wedges); 2. all four wheels were forced to the same speed and fought every
  turn — now each wheel gets its own speed for the turn, steering 40° (18° at top speed), more motor push;
  3. cab wider, longer and 4 studs of headroom (roof 8.2). **Re-check:** tight turns at low speed, U-turn on a dirt
  road, climbing curbs, no flicker at the windshield and lights, your avatar's head clears the roof.
- **2026-11-23 (owner):** delete the town (motel, gas station etc.), spawn the car with a UI button, no coin system,
  oil rare, random and floating instead of on the fixed oil-spot circles. Done in one PR (see DECISIONS). **Check:**
  spawn pads in the center, Spawn car beside you, barrels floating and refuelling.
- **2026-11-23 (owner):** "fix, improve, polish car" → driving feel + looks. Added grip, downforce, turn assist and
  air levelling; detail pass on the pickup. **Check:** no sliding in turns, crisp steering, stable at top speed,
  level landings; the new details look right and nothing flickers (grille, lights, wheels, roof).
- **2026-11-23 (owner):** the black CAROFF loading screen still showed after it was deleted — the old script stayed
  in the place because Rojo no longer managed `ReplicatedFirst`. Now Rojo manages it again (unknown children
  removed) and its only script hides Roblox's default loading screen. **Check:** reconnect Rojo, `ReplicatedFirst`
  holds just `LoadingScreen` (the small one), Play shows no loading screen. Republish if testing the live game.
- **2026-11-23 (owner):** 1. car too hard to turn, 2. remodel it a bit longer with the front end lifted (it looked
  flat), 3. delete all signs and ramps. Done: 1. rear tires grip less than the front (turn in), front wheels 45° /
  26° and faster, turn assist much stronger (response 10, limit 18) aiming 1.35× tighter; 2. wheelbase 11.4 (~2
  studs longer), raised hood with a beveled nose, tall grille, high headlights, higher cab belt line; 3. zone
  signposts and jump ramps removed. **Check:** tight U-turns at low speed and sharp turns at speed without spinning
  out; the new long, tall-nosed pickup looks right; spawning it still finds room.
- **2026-11-23 (owner):** "why it stuck sometime". Cause: the steered front wheels hit the car's own chassis / front
  body past ~7° of steering and jammed. Fixed with no-collision between each wheel and its own car. **Check:** full
  lock turns forward and in reverse, U-turns, turning while climbing a slope — the car never stops dead; the wheels
  still hit rocks and other cars. If it still stops: look for the "Out of fuel" notice (empty tank) first.
- **2026-12-18:** Overhauled car physical experience (weighty off-road sim-cade physics, 4-wheel surface detection for
  Road/Sand/Rock, anti-roll, Spacebar handbrake drift, Left Shift Boost with 3× fuel burn, dynamic orbitable camera
  with FOV + G-force lag + landing/crash/terrain shake, working brake/reverse/head lights, and MPH + surface dash)
  plus rebuilt `CarKit` and `RustyPickup` (open wheel arches, visible springs/shocks/control arms/calipers/rotors,
  treaded tires, 6-spoke deep-dish rims, bull bar, skid plate, roof light bar, full interior with live `Motor6D`
  steering wheel, `SpotLight`/`PointLight` lights, boost exhaust glow, rear tire skid trails). **Important:** run
  `lune run assets/build` before `rojo serve` so `Assets.rbxmx` updates. **Check:** steering wheel turns with A/D,
  coil springs/shocks compress over bumps, tire treads spin cleanly, headlight SpotLights + roof bar + brake/reverse
  lights + exhaust boost flames + rear tire trails, road vs sand feel, Spacebar drift, Shift boost, and camera shake.

- **2026-12-19:** The 2026-12-18 car overhaul above was never shipped and was red (a steering-wheel weld bug, two type
  errors, formatting). Fixed and merged as #17. **Check:** the steering wheel (hub + spokes) sits in the cab and turns
  with A / D; nothing floats or drops off the car when it spawns.

- **2026-12-19:** More oil + tap-turn fix (PR #18). **Check:** (1) press Play: about 45 barrels are out within a second
  or two and there is always one in view within a short drive; after you spawn a car, new ones keep appearing 120–450
  studs around it; the Output / server stays smooth during the first fill. (2) Drive through a barrel while boosting
  past it at an angle: it is always picked up. (3) Tap A or D for a very short click at low and high speed: the front
  wheels turn a little and settle back with **no wiggle**; the steering wheel and camera look-ahead are smooth too.
  If a tap feels sluggish raise `SteerResponse` (14) in `Config.Cars.Models.RustyPickup`; if it still rings lower
  `SteerResponse` / `SteerRelease`. If it feels too many barrels lower `Config.Oil.MaxBarrels` or `NearCarShare`.

- **2026-12-19:** Ramming + wrecks (PR #19). Not driven in Studio by the code side — please check:
  (1) Spawn car, drive out of the middle (the center is safe) and crash a boosting car into a mesa: the HEALTH bar
  drops (about 10 at full speed, 20 boosting), flashes white, turns red below 30 %. Slow bumps do nothing.
  (2) **Test → Clients and Servers → 2 Players:** ram the other player's car at speed: the car that is hit loses more
  than the rammer (about 70 / 30), nothing happens in the middle of the map, and a new car is safe for ~3 s.
  (3) Keep ramming until health is 0: a blocky explosion (flash, fireball, smoke, flying shards), the car is gone,
  the driver stands beside it, "Your car was wrecked!" shows, the wrecker sees "You wrecked <name>'s car!", and
  Spawn car works immediately with full health.
  If hits don't register or hurt twice, tune `Config.Damage.MinJolt` (12), `ContactDistance` (24) and `HitCooldown`
  (0.8); if hits are too strong lower `RamFactor` / `MaxHit`.

- **2026-12-19:** More cars (PR #20) — built from numbers, not yet seen in Studio, so please look carefully:
  (1) Open the **Cars** menu (left button, or M): three rows with name, one line and speed / health / fuel; the picked
  one is highlighted; a notice says "Next car: …". Pick the Dune Buggy, press **Spawn car** (15 s cooldown): it appears
  beside you and is fast and twitchy; the Heavy Hauler is slow, steady and big (its stats should feel clearly different).
  (2) **Look:** wheels and suspension move, nothing floats or falls off, the steering wheel turns, head / tail / reverse
  lights and the boost flame work, you don't clip the roof or cage, the Drive prompt shows by the driver's door.
  (3) A big truck needs room: spawning may say "No room" next to a mesa (move to open sand).
  (4) Health / fuel bars follow the car (buggy 70 / 70, truck 160 / 140). Tuning: `Config.Cars.Models.<Name>`.

- **2026-12-19:** Automatic localization upload (PR #21). **Check:** `lune run tools/upload-localization -- --dry-run`
  prints the string count. After adding the two secrets (docs/LAUNCH.md), run **Actions → Upload localization → Run
  workflow** once and open the game's localization table in the Creator Dashboard: the new keys (Hud.Health, Damage.*,
  Car.*, Menu.Cars) and their English text are there, with no duplicates of old rows. If it duplicates or rejects
  rows, tell me the message the run printed.

- **2026-12-19:** Dev panel (PR #22) plus a fix found while testing it: **no oil barrel ever spawned** in the owner's
  place. Cause: Studio's leftover `Workspace.Baseplate` (top at Y = 0) lay inside every barrel's clear sphere, so
  every spot looked blocked. Fixed in `MapService` (the Baseplate and stray SpawnLocations are switched off at run
  time; nothing is deleted — you can still delete them by hand). **Check:** press Play: about 45 barrels are out
  within a second or two and the Output line about the Baseplate is still there (harmless). Use the Dev panel as above.
  One thing not explained: in the first test run a car vanished a few seconds after a server-side `Sit`; three
  replays didn't repeat it. If a car ever disappears while you sit in it, tell Claude what you did just before.

- **2026-12-19 (owner):** "still have drive problem in front wheel". Measured in Studio: the front wheels shook 9–21°
  (peaks 44–52°) while accelerating because the steering parts were far too light (cause in DECISIONS.md / LESSONS.md).
  Fixed in `CarKit` (PR #23); all three cars now stay within 0.7° of straight. **Check:** the Front wheels section above.
  If a different wheel problem is meant (a wheel that sticks, the wrong turn direction, looks bent), tell Claude exactly
  what you see and when.

- **2026-12-21 (owner):** "rn look to cartoon and i want it to be more realistic, more wild, more exaggerated bomb, more
  chaos like physics, no AI slop look". Chosen with the owner: Wreckfest-style demolition, explosions + crash chaos
  first (PR #24, see DECISIONS.md). Claude checked it in Studio with one player: the blast in slow motion and real time,
  a car wrecked while parked and while driving at speed, respawn while a wreck still burns, the blast shoving / hurting
  a car (Blast button), cleanup after 24 s, no script errors. **Please check:** the Wrecks and explosions section above,
  and tell Claude what feels weak or too much (bigger / smaller blast, more or fewer flying pieces, smoke too dark ...).
  The map and the cars still have the old look: that comes next, one step per PR.

- **2026-12-21 (owner: "do all step"):** step 2 of the realistic look, crash chaos on every hit (PR #25). Claude checked in
  Studio with one player: three hurts (each tore off 2 chunks, CarHit arrived), smoke at 25% health, flames at 8%, sheared
  pieces gone after 30 s, a wreck right after, no script errors. **Please check:** the Crash chaos section above, by
  really ramming things; say if chunks come off too often / too rarely or the smoke is too much.

- **2026-12-21 (owner: "do all step"):** step 3, lighting + ground (PR #26). **First restart `rojo serve` and reconnect
  the Rojo plugin** (new MaterialService entry). Then Play: warm low sun with long shadows, dusty haze, muted colours,
  pebbled cracked sand, gravel roads, red strata on the mesas; driving feel unchanged. Claude saw an earlier version in
  Studio (too orange, then a murky sky; both tuned) but **not the final colours**: tell Claude if the sand is too orange
  / too grey, the haze too thick or the shadows too dark. Tune in `Config.World.Lighting` and `maps/lib/Palette.luau`
  (`lune run maps/build`).
