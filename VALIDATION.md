# Verification record

December 31, 2026 · Tideglass Coast · R3

| Check | Result |
| --- | --- |
| Lua 5.4 syntax loading | All 18 Lua-compatible source files loaded |
| Boot regression | The R2 place stopped at line 109 of Gameplay when it tried to call the robot’s starting position as a method. The same test reached player setup and started the patrol with R3. |
| Integrated run | Both client scripts and the server ran with simulated services. The test used the input callbacks and server handlers for sprint, dash, Wayfinder, map travel, tool equip, shots and quest rewards. All 35 prompts ran. The simulated player earned all eight stamps. A late join and a respawn also passed. |
| Startup failure | An injected error in the robot’s startup method left movement and the other 32 prompts working. Seven stamps and the quest reward remained obtainable. |
| Standalone rules | 180 assertions passed, including the eight-stamp trail, save restoration and duplicate reward prevention |
| Interface handlers with test doubles | All 27 travel selections across three simulated screen sizes passed. All eight info panels, gear, journal, dialogue, diagnostics, controller selection and HUD visibility passed. |
| Camera state with test doubles | The ten-shot sequence completed and restored the saved camera state. Movement and controller exit also restored it. |
| Scene structure | The place and reusable model parsed. All 18 embedded source strings matched the source files. The Rojo project parsed as JSON. |
| Static geometry | 6,253 part names and transforms, 85 signs and eight animated model pivots passed the export checks. |
| Bridge approaches | 5,988 floor samples and 17,964 headroom samples passed across eight routes. Lift travel and gate center samples also passed. |
| Combat handler | Controlled raycasts passed body, head and visor hits, mixed damage, lamp updates, respawn, reward and request-limit checks. |
| Navigation lifecycle | Supplied waypoints, blocked paths, barrier invalidation, request ownership, cleanup and barrier occupancy checks passed with engine stand-ins. |
| Planting | 2,687 placements over 200 seeds passed deterministic placement and reserved-area checks. |
| Visual access | Noncolliding foliage cleared the bridge approaches and both garden-console approaches. The exported AI arena had a 44-stud open route and a 108-stud closed route in the grid clearance check. |
| Signs | All 85 labels have explicit exported font sizes. Runtime fitting is implemented through TextService and still needs Studio rendering verification. |
| Visual review | Blender renders of the exported scene were used to check plaza framing, landmarks and sightlines. |

The logic tests cover inventory limits, crafting, rewards, ownership, quests, puzzles, stamina, dash cooldowns, ordered checkpoints, snapshots, request throttling, seeded randomization and cloud leases. The GUI tests execute the client handlers with simulated events and lightweight substitutes for Roblox objects. They do not draw the interface or run the engine.

The integration test reads the XML tree, part locations and scripts from the built place. The test double supplies events, positions, raycast hits, waypoints and a clock. It checks WalkSpeed, stamina, the dash constraint and its cleanup, and the resulting tool and UI state. It cannot verify the feel of movement or actual pathfinding.

The authoring environment did not have Roblox Studio. The publisher tested the revised place in Studio, said it looked good, and published the experience. A public listing was verified on December 31, 2026. No detailed in-engine pass report was supplied. Device layout, Studio import and runtime behavior, physics, pathfinding, rendering, live storage, Rojo sync and multiplayer still need in-engine validation. See `STUDIO_TESTS.md`.
