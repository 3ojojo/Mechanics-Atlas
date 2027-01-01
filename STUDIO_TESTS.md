# Roblox Studio test record

All rows below are pending for R3. Change a result only after running that test in Studio or a published development server.

| Test | Expected behavior | Result |
| --- | --- | --- |
| Sign import | Entrance names, route numbers and kiosk captions fill their panels before and during Play. The navigation board updates legibly. | Pending |
| Foliage | Bridge approaches contain no cliff trees protruding through their decks. Generated garden plants leave the desks and paths clear. | Pending |
| Lighting import | The file loads with its explicit lighting settings. Record whether Studio still requests a migration. | Pending |
| Open place | The editor opens on the illuminated globe plaza, with bridges and eight island landmarks | Pending |
| Boot | Press Play. The plaza shows R3 / READY, 20 credits and a full stamina bar. Check Output for errors. | Pending |
| Wayfinder | Approach the guide, tap E and select Start the tour. The journal should show Active. | Pending |
| Blaster pickup | Press M and choose Combat Range. Tap E at BLASTER to equip it. Repeat to confirm there is only one tool. Check again after respawning. | Pending |
| Flyover | V and the map control start the ten shots. Movement, Exit, B, V and a respawn restore player camera control. | Pending |
| HUD | H toggles the custom HUD. The dock and credit display stay clear of Roblox controls. | Pending |
| Plaza | The three rings rotate about the globe. Completing an island lights the matching diamond, separately per player. | Pending |
| Scenery | Turbine blades, balloons, petals and floating pickups animate at appropriate distances without blocking movement. | Pending |
| All islands | Seven stamps keep the prize locked. Eight stamps unlock the Meridian trail in Gear and it can be equipped and removed. | Pending |
| Day and night | Both lighting states keep the routes and terminals readable. The lobby and all islands share the switch. | Pending |
| Walk the facility | Each bridge meets an open front entrance and has no unintended gap | Pending |
| Map travel | Each map button brings the player to the correct island with an unobstructed landing | Pending |
| Course | Gates require the correct order; falling recovers the last checkpoint; a finish records a time | Pending |
| Abilities | Hold either Shift while moving. Speed increases from 16 to 25 and stamina falls. Release to recover. Q moves the avatar forward for 25 stamina and the next dash requires a 1.5 second cooldown. | Pending |
| Jump pad | It applies one launch per cooldown and does not repeatedly launch every body part | Pending |
| Blaster | It equips and aims correctly. Body hits deal 25 damage, head and visor hits deal 50, and the four health lights update accurately. | Pending |
| Two-player combat | Simultaneous finishing hits award the kill once; targets respawn once | Pending |
| NPC navigation | SEND ROBOT returns it to START, then it reaches GOAL and awards the requester one stamp. Opening the center gate permits the short route. Closing it forces a detour. | Pending |
| Path obstruction | The green lines match the computed path. A barrier change triggers replanning, and an occupied barrier refuses to close. | Pending |
| Crafting | Missing ingredients and full output stacks reject without partial deductions | Pending |
| Shop | Credits and ownership update once; unowned cosmetics cannot be equipped | Pending |
| Pickup contention | Two players trying the same node receive a combined total of one pickup | Pending |
| Lift | A standing player is carried to the deck without excessive jitter or rotation | Pending |
| Gravity field | The effect applies only inside the volume, scales with character mass and is removed on exit | Pending |
| Crate / pendulum | Impulses produce movement; the crate resets if it leaves the lab | Pending |
| Puzzle isolation | One player's wrong input does not change another player's sequence cursor | Pending |
| Door timer | Solving again before a close timer ends does not cause an early close | Pending |
| Garden regeneration | The generated folder is replaced and instance counts do not grow indefinitely | Pending |
| Quest | Five different completed exhibits enable one reward claim | Pending |
| Respawn / late join | HUD, inventory and progress remain consistent; equipped trails restore | Pending |
| Phone emulator | Prompts, scroll panels, tool activation and touch buttons are usable without critical overlap | Pending |
| Controller | Navigation, interaction, tool activation, sprint and dash can be used with a controller | Pending |
| Memory checkpoint | Save status explicitly says session-only and the snapshot count increments | Pending |
| Optional cloud load / rejoin | Saved data restores and a released lease can be acquired by a new session | Pending |
| Cloud outage | A failed load does not later overwrite existing data with defaults | Pending |
| Shutdown / overlapping save | Final writes finish within the shutdown budget; stale owners cannot overwrite a new lease | Pending |

Cloud tests require the optional mode to be enabled in a separate published development experience. They have not been run here.
