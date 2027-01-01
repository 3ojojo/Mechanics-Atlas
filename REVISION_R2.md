Revision R2 addresses the first Studio playtest on December 31, 2026.

- Signs now store concrete font sizes in the place file. On Play, the server rebuilds the labels and measures each string to fit its panel, including changing status boards.
- Cliff planting stays below the walking decks. A separate geometry check includes noncolliding foliage, which the earlier walking-clearance check missed.
- GROW and LIGHT occupy separate paved courts. The GROW desk is over fifteen studs from the entrance INFO desk. The planting plan reserves room around desks, paths and existing trees.
- The navigation yard has a central gate between two walls. SEND ROBOT orders a delivery from START to GOAL. Opening the gate permits a direct route. Closing it forces a detour. The green route uses waypoints returned by PathfindingService, and a completed requested delivery earns the stamp.
- The barrier checks for players and the robot before closing and again after its animation. Changing the gate invalidates the current path. Requests and failed paths clean up their connections.
- Body shots deal 25 damage. Head and visor hits deal 50. All four health lights update after either hit, and headshots show a gold notice. Repeated hits on a disabled target cannot pay duplicate rewards.
- The file explicitly selects ShadowMap and Soft lighting. The previous export relied on the default legacy setting, which caused a migration prompt in the supplied screenshot.

The static AI arena has a 44-stud direct grid route when open and a 108-stud route when closed. This is a clearance check on the exported obstacles. Roblox computes the live path separately and may choose a different length.

Automated checks exercise the actual combat handler and navigation lifecycle using controlled stand-ins for engine services. The existing account, storage and interface tests also pass. Two hundred garden seeds produced 2,687 placements with the required clearances. This revision still needs a Roblox Studio playtest for rendering, physics and navigation behavior.
