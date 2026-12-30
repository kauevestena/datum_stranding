# Relay Valley layout

This page turns the walkthrough in the [field mission](field-mission.md#space-art-and-sound) into placeable coordinates. All positions are ENU metres in `relay-valley-enu`, from the fixture's top level and its `layout` block. The first AI-agent-generated atmospheric landscape (M0a/M3) places these first. Positions are *(provisional)* until a walk through that landscape confirms reachability and scale. If terrain forces a move, update the fixture and rerun the content checks.

## Landmarks and route

| Element | Position | Purpose |
| --- | --- | --- |
| Entry spawn | [-90, -40, 3] | On the exposed service road southwest of the clearing. Entry checkpoint respawn. |
| Rock | [-62, -36, 2], radius 3 m | Collidable obstacle beside the road for the F01 collision check. |
| Broken mast | [22, 14, 1] | Just past the clearing as seen from the spawn, so it frames the clearing from the road. |
| Clearing / refuge | center [0, 0, 0], radius 18 m (horizontal) | Fixed sunlit refuge with stakes at the boundary. Sunlight level 7. |
| Bright ring | 18–22 m from the clearing center | Sunlight level 6. Weak ants (Medium) stop at its outer edge. Strong ants (Hard, Survival) cross it. Light it visibly brighter than the valley. |
| B01 benchmark | [0, 0, 0] | Install, setup and submit site. |
| Checkpoint spawn | [4, -3, 0] | Active-base checkpoint respawn: inside the refuge, 5 m from B01, outside the setup radius. |
| Service road | polyline `roadM`, from [-110, -48] through the clearing to P02 | Open (cover 0). P01 sits beside it. |
| P01 | [30, 40, 0] | Teaches occupation beside the open road. |
| P02 | [60, 80, 0] | Forest edge. The paths split here. |
| Sheltered path | `shelteredPathM`: P02 → [68, 104] → P03 → [108, 112] → rejoin | Winding, under canopy (cover 1), longer. |
| Weed cut | `weedCutPathM`: P02 → brush BR01 → [100, 90] → rejoin | Exposed (cover 0) and quicker. Brush patch BR01 at [84, 84, 2], radius 3 m, blocks it until cut. |
| P03 | [90, 120, 0] | On the sheltered path. |
| Rejoin | [114, 98, 7] | Both paths meet beside the pump house, before the last mark. |
| Pump house | center [118, 95, 8], footprint 6 × 4 m, 4 m tall | Ruin north of P04. Its walls break line of sight for the F07 escape. It stands north of the mark, away from the obstructed patch on the east side. |
| A01 (lost mark) | [105, 100, 5] | Broken, non-interactive monument in the forest. The register lists it, but its monument is destroyed, so no base can be installed there. The debrief's planning comparison uses it. |
| P04 | [120, 90, 8] | In the open pump-house yard (cover 0). |
| P04 obstruction | patch center [120.5, 90, 8], radius 0.2 m (cover 2) | A fallen tank or pipe rack overhangs the east side of the mark. Within tolerance, so one step west gives a clear stance over the same monument. |
| Final leg | `finalLegM`: rejoin → [135, 110] → P05 | Climbs toward the ridge. |
| P05 | [150, 120, 10] | Closes the boundary near the ridge. |
| Ridge | [140, 140, 14] → [200, 150, 16] | Skyline that bounds the playable area to the north. |
| Repeater path | `repeaterPathM`: P05 → [170, 140] → repeater | Optional detour to demonstrate signal loss. |
| Broken repeater | [205, 165, 12] | 263.4 m from B01, beyond the 250 m range: corrections are lost on the way. The domain-only range case `beyondRangeM` [252, 0, 0] stays in the fixture for tests and is not placed in the world. |

The playable area spans roughly east −120 to 230 and north −60 to 190. Terrain outside it is silhouette only: rocks, fog and abandoned utility works. The map (M) covers east −140 to 240 and north −85 to 195 (`layout.mapBoundsEN`), so every anchor, clue and path is on it. Its backdrop is the generated land as shaded relief with the road and paths drawn in (`tools/gen_valley.py`). The base's 250 m range crosses it as the coverage boundary.

## Clues

Four optional clue props (see [world and story](world-and-story.md#relay-valley-story-beats)). Each is at least 4 m from every mark, so it never competes with survey actions:

| ID | Position | Prop | Notes |
| --- | --- | --- | --- |
| K01 | [118, 96, 8] | Old crew's field book | Inside the pump-house ruin, reached through its doorway. 6.3 m from P04. |
| K02 | [204, 164, 12] | Relay logger | At the foot of the broken repeater. |
| K03 | [22, 14, 1] | Rationing notice | Nailed to the broken mast on the approach. |
| K04 | [−12, 10, 0] | Surveyors' memorial plate | Inside the refuge, 15.6 m from B01, near its edge. |

## Cover regions

Cover regions set the class the rover HUD shows away from survey points (horizontal containment, the last listed region wins, untagged is open):

| Region | Shape | Class |
| --- | --- | --- |
| FOREST | rectangle east 45–170, north 60–140 | 1 |
| WEED-CUT | quadrilateral along the weed cut | 0 |
| PUMP-YARD | circle at [120, 90], radius 8 m | 0 |

At each survey point the region class equals the point's own class, so the HUD and the observation agree.

## Creature routes

| Patrol | Levels | Nodes |
| --- | --- | --- |
| C1, a [pack](bestiary.md#the-ant) of three | Medium and up | [70, 108] → [100, 136] → [130, 126] → [104, 100], loops north of the pump house. The two others walk north of the first, away from the Surveyor's way home |
| C2, a pack of two | Medium and up | [140, 130] → [165, 125] → [160, 100] → [135, 105], around P05. The other walks east of the first |
| C3 | Hard and up | [45, 55] → [60, 95] → [40, 110] → [30, 75], forest edge near P01–P02 |
| C4, a pack of two | Hard and up | [180, 150] → [210, 160] → [195, 130], toward the repeater |

Every patrol node is at least 25 m from the clearing center. Spawn nodes for creatures added mid-mission: [100, 140], [175, 95], [20, 120], [215, 175]. Retreat nodes outside the refuge: [42, −38], [−44, 34], [55, 25]. Place each retreat node behind a rock or ruin that hides it from the clearing.

## Trap sites (Survival)

Eight candidate sites lie on the authored paths, and four are armed per attempt (see [difficulty](difficulty.md#traps-survival-only)):

| ID | Position | Path |
| --- | --- | --- |
| T01 | [48, 68, 0] | Road, between P01 and P02 |
| T02 | [73.5, 108, 1] | Sheltered path, before P03 |
| T03 | [99, 116, 2.4] | Sheltered path, after P03 |
| T04 | [76, 82, 2] | Weed cut, before the brush |
| T05 | [100, 90, 4] | Weed cut, after the brush |
| T06 | [131, 108, 9] | Final leg |
| T07 | [170, 140, 12] | Repeater path |
| T08 | [−40, −22, 1] | Service road, approach |

Each path is wide enough at every site to step around the trigger radius.

## Time and weather

Fixed late afternoon (17:30) with no day cycle. Weather varies fog density only: every weather the region draws shares one palette (`content/scripts/datum/bootstrap.lua`). The clearing stays sunlit in every weather, so light and birdsong always identify the refuge.

## Engine placement

B01's mark, the ENU origin, is at engine position (4096, 4096, 2048): the middle of exterior cell (0, 0), 2048 units above the water plane (`VALLEY_ORIGIN` in `content/scripts/datum/enu.lua`). East, north and up are +X, +Y and +Z at 69.99125109 units per metre. The generated land covers cells −2…3 in both directions, about 702 m square. The playable area lies in cells −1…2.

`tools/gen_valley.py` builds the land from this page's fixture data (seed 1907):

- Every anchor is a flat pad at its fixture height: the marks, clues, landmarks, both spawns, brush, trap sites, and patrol, spawn and retreat nodes. The clearing is one flat pad out to the bright ring. The road, paths, final leg and repeater path are flat-across corridors at the heights of their polylines, and their vertices are pads too; a path climbs between the edges of its vertices' pads, so it leaves a pad without a step. Trap sites are small pads, 1 m in radius, at the height of their path. The ridge is a lower-priority crest that a path may cut through. The repeater path's cutting through it is 6 m wide (3 m each side of the line): at 4 m the cutting floor was about 1 m wide between 2–3 m walls, and a player could not run through it (M3.2).
- A harmonic surface fills the space between them. Away from the route, seeded noise roughens the ground and the valley sides rise into mountains, which bound the playable area and fade into the fog as silhouettes.
- Ground textures follow the layout: sunlit grass in the clearing and ring, gravel on the road and paths, forest litter in the FOREST region, rock on steep slopes and far from the route, dry weeds and mud elsewhere. Vertex colours dim the valley and light the refuge and ring.

## Generated props

`tools/gen_props.py` places these props, each under a stable asset ID that is both its static record and its mesh name (`meshes/datum/<id>.dae`). Replacing a mesh keeps the ID, so no record, save or rule changes.

| Asset ID | Placed at | Notes |
| --- | --- | --- |
| `ds_rock` | the rock, and 6.5 m from each retreat node towards the clearing | About 6 m across and 3.5 m high, collidable. The retreat rocks hide the nodes from the clearing. At 4 m an ant reaching its node walked against the rock and stuck there for the rest of the run (M4b.4). |
| `ds_mast`, `ds_notice` | the broken mast and K03 | Pole snapped at 6.5 m. The notice faces the spawn. |
| `ds_pump_house`, `ds_field_book` | the pump house and K01 | Roofless ruin, 6 × 4 m, walls 2.6–4 m. Doorway 1.2 m wide in the south wall, facing the yard. K01 lies on a crate inside. |
| `ds_pipe_rack` | the P04 obstruction patch | Pipes at 2.3 m overhang the east side of P04, posts 1.6 m east of the patch. Overhead pipes have no collision. |
| `ds_repeater`, `ds_logger` | the broken repeater and K02 | Lattice stand, cabinet and a fallen dish. Both face P05. |
| `ds_memorial` | K04 | Faces the clearing centre. |
| `ds_benchmark` | B01 | 0.3 m pillar, collidable. The base station's tripod stands over it. |
| `ds_mark` | P01–P05 | Flush concrete disk with a brass pin. Not collidable. |
| `ds_lost_mark` | A01 | Broken monument. Not collidable or interactive. |
| `ds_stake` | every 15° on the 18 m refuge boundary | 1.2 m, pale ribbon. Not collidable. |

The clue props are static for now. M3 makes them activatable.

## Creature and survey kit

`tools/gen_creature.py` and `tools/gen_kit.py` generate these. Like the props, each asset ID is a record and a mesh, and its sockets and animation groups belong to the asset interface.

| Asset ID | Where | Interface |
| --- | --- | --- |
| `ds_mutant_ant`, `_b`, `_c` | Not placed. Encounter scripts spawn patrols at runtime (M0b, M4a). | Creature record. Root bone `Bip01`. Groups idle, walkforward, walkback, runforward, attack1 (with a hit key), hit1, death1. About 2 m tall, facing +Y. The three are [the ant's looks](bestiary.md#how-they-look), as `ds_winged_mutant` and its two are the wasp's. |
| `ds_ladybug`, `ds_bee`, each with `_b` and `_c`; `ds_fly` | As the ant. | As the ant, on its bone names, 1.8 to 2.0 m tall. The bee's attack1 is the thrust of its sting. The fly's is there for the engine and never plays. |
| `ds_cricket` | As the ant. | As the ant, but on six legs, with its own bones under the biped's trunk and arm names. attack1 is the gathering before a leap; `leap` plays once in 0.7 s and carries the body 1.5 m up while the root stays on the ground. |
| `ds_base_station` | Installed over B01 at runtime (M2). | Tripod, tribrach and smart antenna, with a battery case and cable. `socket_mark` on the mark, `socket_arp` at `rover.antennaHeightM`. A slim central collision column keeps the mark reachable. |
| `ds_rover_pack` | Worn on the animated `Chest` bone. | In bind pose, `socket_wearer` marks the feet and `socket_arp` sits at `rover.antennaHeightM` on the centered mast. The `ds_rover_head.osgt` antenna levels around this moving pivot. [Standing, running and crouching in OpenMW](evidence/m6/rover-pack.jpg). |
| `ds_controller` | Not placed yet. | Handheld controller. `socket_grip` at its handle. |

## Vegetation and light

`tools/gen_flora.py` places vegetation on a seeded 4 m jittered grid:

- Dense conifers, dead trees and logs in the FOREST region where its cover class is 1. The weed cut and the pump yard are class 0 regions and stay open, with a few shrubs at most.
- Sparse dead trees, conifers and shrubs on the open valley sides, more of them higher up.
- Nothing within 27 m of the clearing centre, within 4.2 m of a path inside the forest or 5 m outside it, within 2.5 m of any fixture anchor, or near a landmark. Marks keep 4.5 m and the pump house 7.5 m.
- BR01 (`ds_brush_patch`) at its fixture centre, collidable to its 3 m radius.

`ds_refuge_sun`, a warm light without a model, hangs 9 m above B01 with a 34 m radius.

## Content checks

Before play, content validation confirms: every point is within range, the repeater is beyond it, the P04 patch lies wholly inside P04's occupation tolerance with a clear stance beside it, both respawns are where this page says, each point's region class matches its own class, every trap site meets the exclusion rules and lies on a path, every clue is at least 4 m from every mark and every trap site, and every patrol, spawn, retreat and trap node lies outside the 22 m bright ring. The land puts every anchor and path vertex within 0.1 m of its fixture height: the generator checks its own output and the engine probe checks `core.land.getHeightAt` (`DATUM_TERRAIN`). The probe also walks into the rock and the pump-house west wall and through its doorway, and along the weed cut into BR01 (`DATUM_COLLIDE`). In the generated atmospheric landscape, walk a test actor to each mark, through both paths and around each trap site (M3).
