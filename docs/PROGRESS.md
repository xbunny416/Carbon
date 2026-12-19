# Progress log

One row per merged PR, newest last. Add a row with every PR (see [CLAUDE.md](../CLAUDE.md)).

| Date | Change | PR |
| --- | --- | --- |
| 2026-11-19 | Project start from the owner's game template (made from Brawl Arena): Rojo project, toolchain, CI + auto-merge, Lune specs, strict type-check, Loader, Config, Net, player data, localization, analytics, settings, policy checks, UI Kit, menu, input, notices, loading screen, starter lobby, map + asset generators, launch check, store-art renderer, CLAUDE.md memory, docs, skills | — |
| 2026-11-19 | Removed the template's floating starter lobby (layout, generated model, Rojo entry, `Config.World.LobbyOrigin`, its spec); the map generator stays for the real maps | #2 |
| 2026-11-19 | Kickoff: CarOff bible (pitch, loop, look, controls, systems, economy) and the approved 3-phase build order | #3 |
| 2026-11-19 | 1.1 Desert map: 2048 square on the ground (town + 3 zone rings + edge cliffs), detailed motel, gas station, garage, water tower, roads, 94 oil spots, 12 car spawn bays, 6 pump bays, desert lighting, MapService hides markers | #4 |
| 2026-11-19 | 1.2 Starter car: Rusty Pickup built in code (sprung 4-wheel drive, front steering), spawns in a free bay, Drive prompt, Get out, Flip, Car menu with Reset car; controls Flip (R / Y) + Interact | #5 |
| 2026-11-19 | Fix: flickering ground — map raised 1 stud above a leftover Studio Baseplate, road tracks inlaid, overlays 0.2+ apart, cliff tops never level, stray spawns off, flicker spec | #6 |
| 2026-11-19 | Skill: `roblox-blocky-parts-style` (owner's blocky-realism style guide for part-built models) | #7 |
| 2026-11-19 | Look: blocky-parts style — muted palette, town buildings and props rebuilt in blocks, Rusty Pickup restyled, soft hazy lighting | #8 |
| 2026-11-19 | 1.3 Fuel: server-measured burn, free refill at the pumps, low-fuel notice, stall + Tow home, fuel gauge, barrel-burn rule ready for 1.4 | #9 |
| 2026-11-19 | Playtest fixes: car front flicker, easier turning (per-wheel speeds, more steering and push), bigger cab | #10 |
| 2026-11-23 | Owner reshape: town deleted (open sand center + spawn pads, roads cross in the middle), Spawn car button (beside you, cooldown, fuel rules), coin system removed (data migration 2), floating random oil barrels as the only fuel, pumps / tow / reset / oil spots removed | #11 |
| 2026-11-23 | Car polish: arcade driving helpers (grip, downforce, turn assist, air levelling) and a detail pass on the Rusty Pickup | #12 |
| 2026-11-23 | Custom startup loading screen deleted (Roblox's default shows instead); its Config, strings and spec removed | #13 |
| 2026-11-23 | No loading screen at all: Rojo manages ReplicatedFirst again (replaces the leftover script) with a one-line script that hides Roblox's default loading screen | #14 |
| 2026-11-23 | Easier turning (rear tires less grip, wider / faster steering, stronger turn assist with a 1.35× boost), longer pickup with a raised front end, spawn room from the car's real size; desert signposts and jump ramps deleted | #15 |
| 2026-11-23 | Fix: car stuck / jammed in turns — the steered wheels hit their own chassis; NoCollisionConstraints between each wheel and its own car (spec'd) | #16 |
| 2026-12-18 | Full car physical experience: weighty off-road sim-cade physics (PreSimulation, 4-wheel surface rays for Road/Sand/Rock, anti-roll, handbrake drift), Boost (3x fuel burn), dynamic orbitable FOV/shake camera, working brake/head/reverse lights, and speedometer/surface/state dash | #17 |
| 2026-12-18 | Car model & mechanical overhaul: sculpted wheel arches/flares, visible coil springs/shocks/control arms/calipers/rotors, treaded tires + 6-spoke rims, bull bar/skid plate/roof light bar/rock sliders/full interior/roll bar/jerry can, live Motor6D steering wheel, SpotLight/PointLight beams, exhaust boost glow, and rear tire skid trails | #17 |
| 2026-12-19 | Shipping the overhaul: fixed the steering wheel hub and spokes never being welded (they would have fallen off the car), two strict type errors, and formatting; specs and generated assets green | #17 |
| 2026-12-19 | More fuel: up to 60 oil barrels (was 18), 45 out at start, 3 more every 2 s (was 1 per 8 s), half placed 120–450 studs around a car, pickup radius 11 + checks every 0.05 s so a boosting car cannot skip one. Fix: front wheels wiggled on a short tap-turn — steering input is now smoothed (`CarRules.steerFollow`, `SteerResponse` / `SteerRelease`) before the servo and turn assist | #18 |
| 2026-12-19 | Ramming + wrecks (bible §5.5): `DamageService` hurts cars from replicated velocities (ram (closing − 20) × 1.5, rammer 30%, world (speed − 40) × 0.5, caps, safe center, spawn protection), `CarService.wreck`, health bar, blocky explosion VFX + `CarWrecked` event, `Damage.*` / `Hud.Health` strings, `CarWreck` sound slot, `damage.spec` | #19 |
| 2026-12-19 | More cars: **Dune Buggy** (74 speed, 70 health, 70 fuel, open wheels + roll cage) and **Heavy Hauler** (50 speed, 160 health, 140 fuel, flatbed) beside the Rusty Pickup; shared `CarParts` helpers; saved `SelectedCar` + validated `SelectCar` remote; Cars menu screen; `Car.*` strings; specs over every car (order, lights, strings, roles) | #20 |
| 2026-12-19 | Automatic localization upload: `tools/upload-localization` (add / update only, `--dry-run`), pure `tools/localization` + specs, `.github/workflows/localization.yml` (runs when the CSV changes on main once the `ROBLOX_API_KEY` / `LOCALIZATION_TABLE_ID` secrets are set) | #21 |
