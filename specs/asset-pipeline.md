# Asset acquisition, production and replacement

This workstream runs in parallel with the [delivery roadmap](roadmap.md). The first playable mission must never depend on availability of a personal scan, bespoke final art, an AI service, or a future asset pack. Functional assets are required; final visual fidelity is not a gameplay milestone prerequisite.

## Acquisition policy and lifecycle

- Prefer directly downloadable, redistributable assets where suitable. Do not spend time creating temporary duplicates of available assets. Acquire, pin, import, validate and ledger them directly; once those checks pass the acquisition task is fulfilled.
- For bespoke or unavailable assets, provide a usable generic or procedural substitute at the first milestone needing the asset. If a planned download is unavailable, use a suitable alternative or generate a minimal fallback rather than block gameplay. Never silently omit an interactive object or collision.
- Track each logical asset ID as planned, usable substitute, acquired/generated, or validated final. A validated download or procedural asset may be final; replacement is not mandatory merely because it was generated. Distinguish functional readiness from final art readiness. Missing final art remains a parallel backlog item, not a failed gameplay acceptance check.
- Stable IDs, dimensions, pivots, sockets, collision, attachment points and animation contracts belong to the asset interface, not the artwork. Save data, scientific logic, difficulty and mission progress must not depend on a particular mesh or texture. Replacement must not require gameplay code changes beyond the asset mapping.
- No runtime download, external AI service or proprietary game assets. Package validated redistributable substitutes so offline clean builds work. Preserve the existing asset ledger and license gates.

## Workstreams

| ID | Target and preferred method | Initial usable asset / completion |
| --- | --- | --- |
| A01 | Owner likeness: RealityScan neutral canonical head reconstruction, Blender retopology and texture/normal baking | Generic original or redistributable rigged head; retain it as default until explicit approval of a likeness release. |
| A02 | Facial movement: fit a facial rig to the neutral mesh; use offline AI-assisted audio/video animation, e.g. Audio2Face or MediaPipe, and manually review results | Generic blinking, mouth and head movement where supported; neutral face and body animation fallback if facial morphs fail. No live AI dependency. |
| A03 | Human bodies and skeletal animations: acquire suitable openly licensed rigged humans and locomotion clips | Direct acquisition counts as fulfilled after validation; otherwise a generic rig with walk/run and interaction poses. Preserve both protagonist choices. |
| A04 | Vegetation: acquire CC0 trees, shrubs, grasses and deadwood; candidate sources Poly Haven, Kenney, Quaternius; verify individual licenses | Directly acquire suitable vegetation without duplicate placeholders. If unavailable, generate simple procedural trees/brush with collision and LODs. Procedural variants, including Araucaria, optional. |
| A05 | Rocks and ground materials: open photogrammetric assets and textures, e.g. Poly Haven or ambientCG | Direct acquisition; use generated simple rock/ground only if unavailable. |
| A06 | Survey equipment: reproducible Blender/Python parametric models | Generate usable base receiver/antenna, tripod or mount, rover backpack/antenna, monuments, controller and kit from primitives early. Refine only as needed; generated models may be final. Model physical scale, antenna reference point, pole/pack offsets, pivots and attachment sockets. Survey truth remains in domain data. |
| A07 | Terrain: authored ENU greybox, optional licensed DEM and procedural terrain | Greybox terrain is sufficient initially; preserve fixture positions, heights, walkability, cover and survey geometry. |
| A08 | Buildings and infrastructure: original modular models and open packs | Acquire suitable models directly; otherwise simple generated pump house, repeater, mast, fences and ruins with correct collision. |
| A09 | Mutant insects: original rigged creature art, optionally AI-assisted | Generic original articulated insect placeholder with patrol, pursuit, attack and retreat feedback. No copyrighted game creature assets. |
| A10 | Conversion: editable source plus documented engine-neutral interchange (e.g. glTF) and pinned OpenMW export | Use the pinned engine's demonstrated COLLADA path or another validated format; do not assume all morph, skeletal or material features export correctly. |
| A11 | Optimization: LOD, texture and mesh budgets, collision and batching | Measure actual forest traversal under N03; budgets provisional until measured on reference hardware. |
| A12 | Provenance and reproducibility | Ledger every shipped file under engineering conventions; pin source revision, license, checksum, tool/export settings and any AI inputs/review. |

## Facial pipeline and feasibility experiment

Capture one neutral-expression head from multiple calibrated viewpoints (not a single front photograph). Keep raw images, reconstruction and editable personal likeness private by default. Retopologize to consistent animation topology, separate eyes/teeth as needed, bake textures and fit a generic facial rig. Generate or retarget expression clips offline; verify license terms for tools, weights, training/reference inputs and exports. Test generic head first on pinned OpenMW 0.51.0: import, body attachment, head movement, blink, jaw and at least one expression; inspect rendered evidence and log unsupported operations. Test NIF or COLLADA alternatives only as needed. If morph animation fails, use compatible baked or skeletal animation where demonstrated; otherwise ship generic neutral head with body animation. Advanced facial animation and personal likeness are optional art upgrades, never engine adoption blockers.

## Milestone integration and acceptance

- M0a.2: establish stable asset IDs and a small manifest mapping IDs to usable exports, test generic rig and procedural surveying kit, acquire available open vegetation, and demonstrate collision, scale and attachments in third person. Record generic facial feasibility separately; a failed optional face test does not block M0b.
- M2–M5: each gameplay PR supplies directly acquired or usable substitute assets for the interactions it introduces. No milestone waits for personal capture or final bespoke art. Validate interaction, geometry, state and save behavior with substitutes.
- Parallel art PRs: acquire or generate assets, update ledger and mapping, retain fallback until replacement passes, record source and conversion recipe and before/after rendered evidence. A downloaded asset is fulfilled when imported, licensed, visually checked and functional; no second production task is required.
- M6: all shipped assets must be functional, redistributable, audited, present offline and meet gameplay and performance gates. A compliant generic face or procedural instrument can ship. Do not treat pending cosmetic upgrades as release blockers.

Acceptance: demonstrate swapping a generic head and one equipment model without changing mission/domain logic or saved IDs; verify socket alignment, collision and survey results remain unchanged. Validate every packaged file with the asset checker and record visual checks separately from automated tests. No personal images, high-resolution likeness or derived likeness exports may be committed or distributed without explicit owner approval and a separately documented license; this overrides the default original-media license for those assets.
