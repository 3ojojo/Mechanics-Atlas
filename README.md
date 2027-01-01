# Mechanics Atlas | Roblox development showcase

[Play Mechanics Atlas on Roblox](https://www.roblox.com/games/118817509787585) · [Publisher profile (@Mrgoatsty)](https://www.roblox.com/users/322516766/profile/)

Released December 31, 2026 for eligible players ages 16+. Mechanics Atlas is a playable portfolio project developed with AI tools. Project direction, creative feedback, Studio playtesting and publication: @Mrgoatsty. AI tools assisted with the underlying implementation, environment geometry, tests and documentation.

Meridian Plaza sits at the center of eight islands. Each island combines a playable objective with an INFO console explaining its implementation. The project demonstrates movement, server-side combat, NPC pathfinding, inventory and crafting, physics, puzzle logic, procedural generation and data handling.

[Play the live experience](https://www.roblox.com/games/118817509787585) or download the included Studio place to inspect it locally.

![Meridian Plaza, rendered from the scene data in Blender](previews/hero.jpg)

## Open in Roblox Studio

1. Open `MechanicsAtlas.rbxlx` and press **Play**. The editor shows the built environment. Play adds the robots, interactions, live displays, garden planting, local animation and interface.
2. Press **V** for the optional 40-second flyover. It starts at the plaza, visits all eight islands and ends in the air above the coast. Press V again, move or use Exit to return early. Your character stays in place during the tour.
3. Press **M** to choose a destination. Each bridge also has a route number matching the map. Use the INFO terminal just inside each entrance for the technical explanation.
4. Talk to Wayfinder for the five-island contract. Completing an island lights one of the eight diamonds on the sign below the globe. Collect every stamp to unlock the multicolor Meridian trail in Gear.

The previews in this folder are Blender renders of the exported part geometry. They use approximate materials, lighting and fonts. Studio adds runtime objects and draws the final UI. See `STUDIO_TESTS.md` for pending in-engine checks.

**R3 startup check.** Press Play and look for **R3 / READY** in the plaza. Hold Shift while moving, tap Q and watch the stamina bar. Tap E next to Wayfinder to open the tour. Use M to visit Combat Range and tap E at BLASTER. If the HUD remains on STARTING, check the first red line in Studio Output.

The navigation startup regression, where a field shadowed the robot’s startup method, is fixed in this release. The yard initializes after player controls and interactions, so a failure in its startup no longer disables all other exhibits. See [the revision notes](REVISION_R2.md).

## Island guide

| Number | Landmark | What to try |
| --- | --- | --- |
| 01 | Traversal Lab | Start at the left staircase. Sprint, jump and dash through five gates. Falling returns you to your last checkpoint. |
| 02 | Combat Range | Get a blaster from the kiosk. Body hits remove one health light and headshots remove two. A body shot deals 25 damage and a headshot deals 50. |
| 03 | Navigation Yard | Use SEND ROBOT to order a trip from START to GOAL. Toggle BARRIER to open the center gap or force a detour, and watch the green computed path. |
| 04 | Fabrication Works | Gather three gold ore and one cyan circuit. Use CRAFT for a stamina charge or TRAILS to buy a cosmetic. |
| 05 | Physics Lab | Ride the yellow lift to the upper terminal. Try the pendulum, crate and low-gravity field below the turbine. |
| 06 | Logic Vault | Read the numerals over the door and activate the three switches in order. |
| 07 | Procedural Garden | Use GROW to change the planting, then LIGHT to compare the same garden at night. |
| 08 | Systems Observatory | Check the display below the telescope and record a checkpoint at SAVE. |

## Controls

| Action | Keyboard and mouse | Controller or touch |
| --- | --- | --- |
| Walk, look and jump | Standard Roblox controls | Standard Roblox controls |
| Interact | Tap E | X or tap the prompt |
| Sprint | Hold either Shift while moving | Hold L3 or Sprint |
| Dash | Q | Y or Dash |
| Map | M | D-pad up or Map |
| Gear | I | D-pad down or Gear |
| Journal | J | D-pad right or Journal |
| Flyover | V or the map button | Map, then Watch the island flyover |
| Leave flyover | Move, Space, V or Exit | Move, B or Exit |
| Toggle the Atlas HUD | H | — |
| Fire | Click the target | Activate the blaster with the target centered |

## What the code does

- `src/client/Main.client.lua` draws the HUD, travel grid and journal. It handles input, the optional flyover, menu focus, robot animation and the client’s aiming ray.
- `src/client/Coast.client.lua` runs the brass rings, balloons, turbine, garden petals, resource animation, prompt highlighting, personal stamp lights and impact effects. Animated scenery has no collision. A player can earn a stamp only through the server.
- `src/server/Gameplay.server.lua` handles spawning, server-side movement rules, travel destinations, interactions, checkpoints and account state. `Account.lua` contains the standalone inventory, trial, quest, puzzle and reward rules.
- `Combat.lua` checks the tool, shot rate, range and aim before raycasting. The server identifies head hits and updates all four health lights. Its blaster damages only training targets. `Rig.lua` and `Navigator.lua` create the robots and run patrols and requested deliveries. The barrier triggers replanning and the route lines come from the returned waypoints.
- `WorldSystems.lua` runs the lift, local gravity, pendulum, vault, seeded planting and lighting. `GardenPlan.lua` reserves planting space around the terminal courts and existing trees. `Signage.lua` fits sign text using measured engine font bounds. The door, lighting and garden state are shared. Switch progress, inventory and stamps belong to individual players.
- `LeaseStore.lua` and `RateLimiter.lua` handle cloud profile leases and request limits. The main account logic runs in session memory by default.
- `world/layout.json` defines the islands. `scripts/coast.py` builds the terrain, architecture, signs, lights and moving assemblies. `scripts/build.py` packages the scene and scripts for Studio.

## Saving and multiplayer

Each first completion pays ten demo credits. Wayfinder pays sixty more once for finishing five islands. The credits have no cash value. The observatory checkpoint copies your account to server memory. The copy is discarded when you leave. The supplied place file does not publish itself or enable paid features. The linked Roblox experience was published separately.

The optional cloud path uses a versioned record, an exclusive lease and guarded writes. To exercise it, use a separate published development place and development store. Set `PersistenceEnabled` in `src/server/Config.lua` to true and enable Studio API access only in that test place. Test concurrent joins, outages and shutdown before using cloud storage publicly.

## Rebuild and validate

From the repository root, use Python 3 with NumPy and Matplotlib (install with `python3 -m pip install -r requirements.txt`). The standalone tests also require the Lua 5.4 shared library. On Debian/Ubuntu, the library is available as `liblua5.4-0`; on macOS, a compatible Lua 5.4 installation must be discoverable by Python.

```sh
python3 scripts/build.py
python3 scripts/check_lua.py
python3 scripts/verify_project.py
python3 scripts/verify_coast.py
```

The startup test reads the built place file. Rebuild first so it exercises your latest edits. It runs the embedded server and client scripts with simulated Roblox services, including one pass with an intentional navigation failure. See `tests/boot.test.lua` for the scenarios.

The build rewrites the place, shared zone table, scene manifest, reusable world model and map diagram. Keep changes to generated geometry in the Python builder. If you edit the place directly in Studio, save that work under another filename before rebuilding. The included Rojo map is an optional source workflow. The standalone place includes the authored lighting and editor view.

To reproduce an off-engine camera study with Blender 4.3, use `blender -b -P scripts/render.py -- hero,arrival,atlas 1552 32`. The script writes PNGs beside the project folder. The full-resolution stills in `previews/` are JPEG exports. The static studies omit player avatars, animated effects, the HUD and server-spawned objects.

See [verification record](VALIDATION.md) for completed local checks, [reviewer tour](REVIEWER_TOUR.md) for a walking route, and [Studio test checklist](STUDIO_TESTS.md) for remaining engine-specific playtests. The included tests do not replace Roblox Studio, networked multiplayer or live storage validation.

## Repository layout

| Path | Contents |
| --- | --- |
| `src/client/` | Local input, navigation UI, flyover and visual effects |
| `src/server/` | Server-authoritative gameplay, combat, navigation, physics, rewards and session data |
| `src/shared/` | Catalogs, generated island metadata and deterministic garden rules |
| `world/` | Reusable world model, authored layout and generated scene data |
| `scripts/` | Python place builder, validation scripts and Blender render utility |
| `tests/` | Lua-compatible unit and integration tests with simulated Roblox services |
| `MechanicsAtlas.rbxlx` | Ready-to-open Roblox Studio place |
| `previews/` | Off-engine scene renders |

No external assets or software are required to open the place in Roblox Studio. Rebuilding from source requires the listed development dependencies. No open-source license has been selected; the public repository is provided for portfolio review.
