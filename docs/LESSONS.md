# Lessons learned

Traps already hit once (most in Brawl Arena, 2026-10/11). Read the matching section before touching that area; add a
line whenever a new one costs time.

## Roblox

- **Shift Lock:** a LocalScript can't set `Player.DevEnableMouseLock` (the controller's Init errors and everything after
  it in that Init never runs). The server sets `StarterPlayer.EnableMouseLockOption` (SettingsService).
- **A failed `Init` hides other bugs:** one error in a controller's Init silently disabled camera shake for days.
  When something "doesn't feel right", read Output for red errors first.
- **Lighting:** `Lighting.Technology` is replaced by `LightingStyle` (Realistic = the old Future look). Set it in
  `default.project.json`; if Rojo doesn't change it in an open place, set it by hand once.
- **Chat:** use TextChatService (`ChatVersion` in the project). Legacy chat's ChatScript errors in Studio. Save the
  place once after Rojo syncs it.
- **DataStores** only work in a published place with Studio Access to API Services on. Otherwise players are kicked
  with Data.LoadFailed; `Config.Data.UseMockInStudio = true` plays without saving.
- **Scripted animations** (poses in code): drive `Motor6D.C0` (or an `AnimationConstraint`'s `Attachment0`), never
  `Transform` (Roblox's Animate script overwrites it every frame). Detect R6 / R15 / AnimationConstraint rigs.
  Angles tuned without seeing them usually need flipping — ask for a playtest early.
- **Builder directions:** North = +Z, East = +X is a mirror of a compass. Tell the owner left / right as they face +Z.
- **Streaming:** big maps stream in by distance; anything gameplay needs everywhere (platforms, movers) must be a
  Model with `ModelStreamingMode = Persistent`. Listen for instances leaving (`GetInstanceRemovedSignal`).
- **Paid random items** need exact odds before paying, `PolicyService` checks (some countries forbid them) and the
  maturity questionnaire. **Never reward likes** (Roblox rules); group-join rewards are allowed.
- **Asset warnings** for ids that aren't in `src/`, `maps/` or the place are usually from an avatar item — not ours.
- **Mover hazards:** parts moved only on clients stay still on the server; server hit checks must read the mover's
  rules (time-based position), not the server part.
- **Rojo:** restart `rojo serve` after adding a file to `default.project.json`, or the new model never syncs.

- **Raw key steering wiggles a servo:** a keyboard gives steering as -1 / 0 / 1, so a short tap sent the fast steering
  servo (280°/s, huge torque) from 0 to full lock and back within a few frames, and the front wheels rang for a
  moment (owner, 2026-12-19: "front wheel always wiggle when short click turn"). Smooth the input before the servo
  and the turn assist (`CarRules.steerFollow`: exponential, builds at `SteerResponse`, eases back at `SteerRelease`).
- **Pickup checks can skip fast cars:** a car moving more than the pickup radius between two checks can pass through
  a barrel without being seen. `fuel.spec` keeps `top speed × boost × Tick` below `PickupRadius`.

- **Crash damage from replicated velocities:** cars are simulated by their drivers' clients, so the server can't use
  Touched. A car-vs-car hit shows up as a speed change a check or two *after* the contact, and would count again as a
  "wall crash" — a car hit blocks world damage for the cooldown (`DamageService`). Hard turns and braking also change
  velocity, which is why a hit needs a real jolt (`Config.Damage.MinJolt`) as well as a closing speed.

## Tooling

- **Cloud sessions:** Rokit can't run (api.github.com is blocked) but GitHub release downloads work —
  `scripts/cloud-setup.sh` installs everything in seconds. Don't `cargo install` the tools (15+ minutes).
- **Selene's Roblox std** is downloaded by Selene itself, which fails behind the cloud proxy; the script seeds
  `~/.cache/selene/roblox.yml` from `tools/selene/roblox.yml.gz` (refresh that file now and then from a machine
  with normal internet: `selene generate-roblox-std`, gzip the result). CI downloads a fresh one.
- **StyLua** must have Luau support (the release binaries do; a plain `cargo install stylua` doesn't, and then
  `stylua --check` disagrees with CI on Luau syntax like `(require :: any)`). Install with `--features luau`.
- **luau-lsp strict mode:** `pcall` on a function returning nothing → use `xpcall` with a handler; attribute values
  are `any`/unknown → read them through small typed helpers; literal types widen → annotate tables; a generic
  vendored type (ProfileStore) → narrow it to a local type with the fields you use.
- **Lune fake DataModel** (`tests/roblox.luau`) is built from `default.project.json`: a new `$path` that's a file
  (like the CSV) needs a class mapping there.
- **The localization spec** scans code for literal `Text = "..."` and `Localization.format("key")`: doc comments that
  look like those get flagged — reword them.
- **CI waits:** check PR status with the GitHub MCP `pull_request_read`, not a script polling a short SHA.
- **LF endings:** CRLF files fail StyLua's check and the generator `--check`s (`.gitattributes` forces LF).
- **Lune parts:** `part.Position` can't be read in Lune (it isn't a saved property) — use `part.CFrame.Position` in
  specs. Roblox caps a part at 2048 studs per side: split anything bigger (the desert ground is ring strips).
- **Generated maps must match on every OS:** `CFrame.Angles` (and raw `math.sin` / `math.cos`) can differ in the last
  bit between Windows and Linux, so a map with many odd angles passed `--check` locally and failed on CI. The Builder
  builds rotations from sine / cosine rounded to 1e-6; round any other trig you put in a position too.
- **Flicker (z-fighting):** two surfaces at the same height flicker, and so do ones only ~0.05 studs apart once you
  look from far away. Keep the map ground off Y = 0 (Studio's Baseplate lives there), lay stripes beside each other
  instead of on top, and keep overlays 0.1–0.2+ studs above what they cover. `maps.spec` checks top surfaces.
  Wedges with the same slope side by side must not overlap either (the car's windshield / pillars; `cars.spec`).
- **Constraint cars:** motor hinges forced to one speed on every wheel fight each turn (hard steering, stuck at
  low speed). Give each wheel its own speed from the turn radius (`CarRules.wheelFactor`).
- **Steered wheels hit their own car:** a wheel is its own assembly, so it collides with the car's chassis and body
  like any other part. Turning a front wheel swings its inner edge inward (`R·sinθ + W/2·cosθ`): on the pickup it
  reached the chassis past ~7° of steering, so the wheels jammed (hard to turn, stuck sometimes) for weeks of
  playtests. CarKit puts a NoCollisionConstraint between every wheel and the car's own solid parts
  (`cars.spec` checks it).

- **Asset builders: a model isn't there yet inside its own callback:** `swModel = B.model("X", function() ... end)`
  assigns `swModel` only after the callback returns, so `weld(swModel, ...)` inside it got `nil`, made welds with no
  parent, and the steering wheel's hub and spokes were never attached (they would have dropped off the car).
  `cars.spec` ("all welded") caught it. Collect the parts in the callback and weld them after the model exists.
- **Luau strict quirks that cost a CI round (2026-12-19):** `local a, b = f()` where `f` returns a union of string
  literals (`DriveMode`) can be widened to `string` and then fail a typed `return` — annotate the locals
  (`local a: number, b: DriveMode = f()`). A local that is `nil` after an early `return` (`local x = cache[k]; if x
  then return x end`) stays `nil` after `x = {...}` — build the value in a new typed local instead.

- **Lune 0.11 JSON and HTTP:** JSON is `serde.encode("json", v)` / `serde.decode("json", s)` from `@lune/serde` —
  `net.jsonEncode` / `net.jsonDecode` are gone (the first dry run died with "attempt to call a nil value"). Always
  run a new tool once (`--dry-run`, or against a fake `net.serve` server) before trusting it. `ServeHandle:stop()` is a
  method (colon).
- **Roblox localization API (Open Cloud, Experimental):** table PATCH needs the `legacy-universe:manage` scope, takes
  `entries[{ identifier{key,context,source}, metadata{example}, translations[] }]`, and the limit per request is read
  from `GET .../localization-table/limits`. There is no endpoint that lists a universe's tables; `delete` and the locale
  format are undocumented, so `tools/upload-localization` only adds / updates.

- **A leftover Studio Baseplate silently blocked every oil barrel (2026-12-19):** the Baseplate template's part is
  2048 x 16 x 2048 with its top at Y = 0. The map's ground is 1 stud up so it doesn't flicker (2026-11-19), but a
  spatial query (`GetPartBoundsInRadius`) doesn't care about "buried": a barrel floats at Y = 4.5 and checks a 5-stud
  sphere, which reaches down to -0.5 — inside the Baseplate. `OilService.findSpot` rejected every spot, so zero barrels
  spawned (no error, no warning) in any place that still had it. Found only by counting `Workspace.Oil` in a real
  playtest. Rule: leftover template parts must stop colliding **and** stop being found by queries (`MapService`
  switches off `CanCollide`, `CanQuery`, `CanTouch`); whenever a clearance check "never finds room", test it in Studio
  and look at what the query actually touches (`GetPartBoundsInRadius` result names) before changing numbers.

- **A hinge between a feather-light part and a strong motor shakes (2026-12-19):** `Strut` (0.5) and `Knuckle` (0.4)
  held a 14-mass tire that the motor pushed with thousands of N·studs. The steer hinge's real angle jumped 9–50° around
  its 0° target while accelerating (calm at top speed), which looked like "the front wheels wiggle / drive problem in
  the front wheel" for weeks; tuning the servo (torque 6k–87k) changed nothing, and a car's body once got flung out of
  the world. Constraint parts that carry a motor need real weight **and spin inertia** (a bigger cube of the same weight
  fixed the heavy truck): `CarKit` sizes them from the wheel. Find this kind of bug by logging `CurrentAngle` against
  `TargetAngle` per speed bin while driving, not by looking at it; and always change one thing per test run (the first
  runs here were confounded by the car's speed and showed the wrong "fix").
- **Studio MCP driving tests:** `VehicleSeat.Throttle` can't be set from a script (the controller resets it every
  frame); press keys with `user_keyboard_input` (a wait is at most 10 s) while a `Heartbeat` logger in `execute_luau`
  records into a Workspace attribute, then read it back. Pick a start heading with a ray scan first: a rock 240 studs out
  ended two runs. Re-position a car with `PivotTo` on the server and zero its velocities.

- **Particle smoke is a black ball unless you stagger it and thin it (2026-12-21):** 30 big smoke sprites emitted in
  one burst with nearly zero transparency overlap into one solid black sphere (soft edge, no billows) and look
  like cartoon ink. Emit the plume in several bursts a fraction of a second apart (`Repeats` / `Interval` attributes,
  `WreckController.burst`), start it at transparency 0.5, add smaller lighter puffs, and keep the dust ring thin. Judge
  explosions in slow motion (`ParticleEmitter.TimeScale` ~0.12 on a clone) **and** real time from 60–80 studs: a
  screenshot taken by the MCP lands ~1–1.5 s after the call, so the first half second is only visible in slow motion.
- **A flash PointLight on pale sand blows out to flat yellow:** Brightness 18 / Range 100 over a pale sand floor
  (plus Bloom) turned half the screen flat. 4 / 55 reads as a flash. Test lights on the real ground, not a dark scene.
- **`require` from `execute_luau` is not the game's module:** a ModuleScript required from the MCP command context
  is a separate copy with its own empty state (`CarService.all()` was empty, so a blast hit nothing). Test server logic
  through the real game (a dev button, a remote), not by requiring services from `execute_luau`.
- **Find parts by what the builder really made:** the weld folder of every car is `Chassis.Welds`, not `Car.Welds`; the
  first `WreckService` looked in the wrong place, cut nothing, and the wreck landed almost intact (a screenshot showed
  it, the specs did not). `cars.spec` now checks that folder. When an effect "works" but looks weak, count the parts afterwards.
- **A chunk of a car needs a non-massless root to be a body:** body parts are `Massless`; once re-welded around the
  biggest part of a chunk, that root is made non-massless and collidable so the chunk has weight and lands. Hidden or
  tiny parts stay non-colliding (`SmallPart`).

- **A MaterialVariant's BaseMaterial can't be set by a game script (2026-12-21):** "lacking capability Plugin". Ship the
  variants as files Rojo syncs into MaterialService (generated by `assets/build`), and only call
  `MaterialService:SetBaseMaterialOverride` from a LocalScript. Studio's `generate_material` gives four candidate colour
  images (asset ids) and does not leave a MaterialVariant in the place.
- **Changing `default.project.json` needs a `rojo serve` restart:** new files in a mapped folder sync live, a new
  project entry does not. Create the instances by hand in the open place to test meanwhile.

## Store art

- Headless Chromium needs software GL (`--use-gl=angle --use-angle=swiftshader`) for three.js.
- Bloom + fog + a strong sun wash everything out; keep bloom low, light the faces, avoid a hard horizon band, keep
  every character fully in frame and facing the camera (turn the head group, not just the body).
