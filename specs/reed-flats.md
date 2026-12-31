# The reed flats (mission 4)

The fourth mission of the [ten-mission campaign](world-and-story.md#campaign), the second survey job with a choice of base mark. The fishing families of a drained marsh need a fence along the willow ditch before the water rises. This time the register offers **three candidate base marks**, a ladder from shelter to sky, and the reed beds on the causeway must be cut to reach the farthest. Like [the old quarry](quarry.md) it reveals nothing new beyond its clues ([Q20](open-questions.md)).

The definition is [specs/fixtures/flats-04.json](fixtures/flats-04.json). It uses the same schema and rules as [the old quarry](quarry.md), with its base candidates and patrol species; only the rule naming the unchosen mark is new. Its numbers are prototype defaults. "The reed flats" / "Os juncais" is a working name, as is the territory itself ([Q20](open-questions.md)).

## Layout

The flats are an east-north-up frame (`flats-enu`) centred on B41, beside the fishing hut on a sandbank. The sandbank is the refuge: full sunlight within 18 m of B41, penumbra to 22 m. The ground is nearly level: open water and mud just under the sandbank's height, a levee road from the south-west, and a willow ditch running north-east where the fence will go. A causeway runs from the sandbank north-east through two reed beds to B43. The rest of the flats are at sun level 5, the mist over the water like Relay Valley's forest.

| Place | Position (m, E N U) | Cover | From B41 (hut) | From B42 (pump house) | From B43 (causeway) |
| --- | --- | --- | --- | --- | --- |
| Spawn on the levee road | −40, −60, 1 | — | — | — | — |
| B41 hut mark (refuge centre) | 0, 0, 0 | — | — | — | — |
| B42 pump house mark | 40, 40, 1 | — | — | — | — |
| B43 causeway mark | 150, 128, 0.5 | — | — | — | — |
| M01 control, west levee | −60, 40, 1.5 | 0 | GOOD · H 0.57 mm (72 m) | GOOD · H 0.64 mm (100 m) | GOOD · H 0.95 mm (228 m) |
| M02 fence corner, willow ditch | 35, 75, −0.5 | 1 | USABLE · H 1.08 mm (83 m) | GOOD · H 0.96 mm (35 m) | USABLE · H 1.18 mm (127 m) |
| M03 fence corner, willow ditch | 115, 160, −0.5 | 1 | USABLE · H 1.35 mm (197 m) | USABLE · H 1.22 mm (141 m) | GOOD · H 0.99 mm (47 m) |
| M04 fence corner, willow ditch | 175, 165, −0.3 | 1 | USABLE · H 1.46 mm (240 m) | USABLE · H 1.32 mm (184 m) | GOOD · H 0.99 mm (45 m) |
| M05 control, east bank | 200, 30, 1 | 0 | GOOD · H 0.88 mm (202 m) | GOOD · H 0.78 mm (160 m) | GOOD · H 0.66 mm (110 m) |
| Beyond the range | 251 m from the base | — | OUT_OF_RANGE | OUT_OF_RANGE | OUT_OF_RANGE |

The willows along the ditch (the `WILLOWS` cover region) are cover class 1: their crowns hide part of the sky over M02 to M04. Every candidate stands in the open. The fence line M02–M03–M04 is 176.9 m from reduced coordinates. The register gives B41 at (3800, 1200, 4), B42 at (3840, 1240, 5) and B43 at (3950, 1328, 4.5), in one frame, so a point reduces to the same ground from any mark: M01 reduces to (3740, 1240, 5.5). These values are the definition's golden, reduction and base-choice cases, and the domain tests check them.

## The choice of base

The register lists three candidates (`BC.compare`):

| Mark | Setup | Grades | Fence worst H |
| --- | --- | --- | --- |
| B41 · the fishing hut | In the light: installation, setup and submission inside the refuge. | 2 of 5 GOOD; the three fence corners USABLE | 1.46 mm |
| B42 · the pump house | In the open, 35 m beyond the bright ring: a short run back to the light. | 3 of 5 GOOD; M03 and M04 USABLE | 1.32 mm |
| B43 · the causeway | In the open, 175 m beyond the bright ring, past the two reed beds, beside the willows where the winged mutant walks. | 4 of 5 GOOD; M02 USABLE | 1.18 mm |

Each step farther from the light grades one more mark GOOD and the fence better, and no mark grades all five: the willow corners lie too far apart for any one base to reach all three within 50 m, the distance at which a cover 1 point stays GOOD. Every choice completes the mission: USABLE points are accepted. The quarry's rules hold:
- the choice is made at the register and kept in the campaign record;
- the mission runs from the chosen mark;
- the stairs refuse without a choice.

The window's rows are picked with the mouse or the keys 1 to 3.

**The unchosen mark.** With three candidates, the debrief compares the chosen mark with one other (`BC.unchosen`): of the marks not chosen, the one with the most GOOD points, then the better fence worst H, then the first in register order. From B41 or B42 the debrief names B43; from B43 it names B42. With two candidates, as in the quarry, it is simply the other one.

## The reed beds

Two reed beds, BR41 and BR42, stand on the causeway between B42 and B43 (`layout.brushPatches`, as Relay Valley's BR01): dense reeds that block the way until the facão cuts them, one cut each, a noise heard 12 m off. The way to B43 is through them or round by the east bank, longer and nearer the ant's ground. They lie more than 20 m from every mark, so no setup or occupation happens inside one.

## Perils

| Level | Creatures | Pursuit | Hit | Snares |
| --- | --- | --- | --- | --- |
| Easy | none | — | — | none |
| Medium | 7: a winged mutant (W1) along the willow ditch, a [pack](bestiary.md#the-ant) of three ants (A1) in the reeds east of the causeway, two [ladybugs](bestiary.md#the-ladybug), round M05 (L41) and north of the reeds by M04 (L42), a [fly](bestiary.md#the-fly) (F41) at the drain's outfall | ant 4.6 m/s, winged 4.0 m/s, ladybug 3.2 m/s, fly 1.2 m/s | ant 15, winged and ladybug 25, the fly's smell 5 a second | none |
| Hard | 10: those of Medium, a second winged mutant (W2) on the east bank, an ant alone (A2) on the west levee, a third ladybug (L43) south of the causeway | ant 4.8 m/s, winged 4.5 m/s, ladybug 3.6 m/s, fly 1.4 m/s | ant 20, winged and ladybug 34, the fly's smell 5 a second | none |
| Survival | as Hard | as Hard | as Hard | 4 of eight sites, out of sight ([Q09](open-questions.md)) |

On every level, Easy included, a [mantis](bestiary.md#the-mantis) (M41) dances in the reeds north of the clearing, between M01 and M02. It harms no one, and only the noise of a shot at it can.

The levels' other values are the quarry's. W1's walk passes within 25 m of B43, M03 and M04. A1 walks the reeds between the causeway and the east bank, by the duster wreck. On the ground the creatures follow [the quarry's rules](quarry.md#crooked-winged-mutants): groundbound, never into the refuge or past the bright ring, the rattle as the winged mutants' cue.

## Clues

| ID | Kind | Where | What it hints |
| --- | --- | --- | --- |
| K41 · Drain outfall | mystery | −45, 95, 0.5, where the plantation's drain meets the reeds | Poisoned water: a milky, sweet-smelling outflow, dead reeds and a drift of husks where it slows. |
| K42 · Duster wreck | mystery | 165, 75, 0, in the reeds east of the causeway | Insects killed by spraying: a crop-sprayer nose-down in the reeds, nothing growing in a ring around it, its booms packed with winged husks. |
| K43 · Tally board | world | −6, 8, 0, on the fishing hut's wall | The fishers' catches falling to nothing, and a chalked warning: the pump has stopped, and nobody goes past the willows after dark. |

They follow the [clue-writing rule](world-and-story.md#the-mystery): hints that the creatures were insects killed by poison, never the whole cause, which is mission 7's. The husks in the duster's booms were flying when they died; what rose from them walks.

## Ground and engine placement

C2.7a built the ground in the engine ([results](openmw.md#c27a-the-reed-flats-16-december-2026)) with these values: cells x 40 to 45, y −2 to 3, B41 at `E.FLATS_ORIGIN`, 1.2 m above the engine's water plane.

- **Generation.** A `tools/gen_flats.py` with a block of exterior cells of its own (region `reed_flats`, foggy), written into `content/datum.omwaddon` beside the quarry.
- **Time.** The mission runs at 10:30.
- **Water.** Nearly level ground, with the open water as the engine's water plane just under the mud.
- **The routes.** The levee road (`layout.pathM`) and the causeway (`layout.causewayM`), each raised above the water.
- **The ditch.** Its line (`layout.ditchEN`) is lined with willows; their crowns over M02 to M04 make the cover.
- **Props.**
  - The fishing hut on the sandbank, with the tally board on its wall.
  - The pump house, its tower beside B42.
  - The duster wreck and the drain's culvert.
  - Reed beds and reed tufts in the shallows, clear of every pad, path and patrol leg, except the two that block the causeway.
- **The map.** Its backdrop is `textures/datum/map_flats.png`, within `layout.mapBoundsEN`.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| RF01 · Commission | After the quarry's debrief the basement hands over the reed flats' briefing. | The briefing reads in both languages and names the three candidate marks. |
| RF02 · Choice | At the register the Surveyor compares the three marks and chooses one. | Three rows, as `BC.compare` gives them: setup, GOOD count and fence worst H. Keys 1 to 3 pick them. The choice survives a reload. |
| RF03 · From the hut | Choose B41: install and set up in the refuge, measure the five marks. | M01 and M05 GOOD, M02 to M04 USABLE; the fence worst H is 1.46 mm. |
| RF04 · From the pump house | Choose B42: set up 35 m beyond the bright ring. | M01, M02 and M05 GOOD; the fence worst H is 1.32 mm. |
| RF05 · From the causeway | Choose B43: cut through the reed beds, set up on the causeway. | All but M02 GOOD; the fence worst H is 1.18 mm. BR41 and BR42 block the causeway until cut. |
| RF06 · Unchosen mark | Read the debrief. | It names B43 after B41 or B42, and B42 after B43, with its grades, as a choice and not a lost mark. |
| RF07 · Creatures | On Medium, W1 walks the willow ditch and A1's pack the reeds. | All stay on the ground and out of the refuge, W1 rattles on sighting and in its wind-up, and both can be dodged. |
| RF08 · Clues | Find K41 to K43. | Each is added to the journal; the report shows clues found out of three. |
| RF09 · Spoilers | Nothing early is told. | No mission 4 text names the Surveyor or Kauê, or explains the Waking or why sunlight works, in either language. |

## Delivery

Mission 4 was built in milestone C2 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C2.6 (this spec):** the definition with its three candidates and species, the unchosen-mark rule for three candidates (`BC.unchosen`), the texts in both languages and the domain tests (`tests/flats_spec.lua`: the golden and base-choice cases, the ladder, the unchosen mark, a complete run from each mark with its debrief, and RF09). Mission 4 is listed in `Campaign.MISSIONS` with `built = false`, so the basement after the quarry does not hand it over yet.
- **C2.7a (done):** the flats' ground in the engine: `tools/gen_flats.py` (the marsh, its pools and ditch, the props and their five meshes, `map_flats.png`), `E.FLATS_ORIGIN`, the 10:30 foggy setting, `DATUM_TERRAIN_FLATS` and four views.
- **C2.7b (done):** mission 4 joining the campaign after the quarry (`built` removed), and the probes for RF01 to RF08 ([results](openmw.md#c27b-into-the-reed-flats-16-december-2026)): `omw_probe.sh --flats B41|B42|B43 [--level medium]`, the campaign probe's `--load` run through the flats and home, and four `quarry` CI jobs for the flats. RF09 is `tests/flats_spec.lua`'s.
