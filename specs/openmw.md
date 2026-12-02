# OpenMW feasibility and adoption decision

**Decision, 2 December 2026.** Proceed to a bounded OpenMW 0.51.0 greybox spike. A standalone boot and a player Lua update in third person have run. Production architecture remains provisional until the field interactions, original assets and protection boundary below pass on the same release.

## Runtime evidence

On Linux x86-64, a clean user configuration loaded only the engine's built-in scripts, the upstream game template and the repository's player probe. The release reported revision `f4bec41444`. The template came from Example Suite revision `5cfb3cf53db4e744ef7a2f0b37f59e53719f2ad9`. The template master SHA-256 was `376ed9ee516e26f05a95aae247eaaff49b5f1e51b8bbd0c334994c22ecb29116`. The archive must contain real Git LFS objects. A pointer file makes esmtool report an invalid format.

| Observed | Interpretation |
| --- | --- |
| esmtool parsed template.omwgame and found the exterior cell Island at (0,0). The runtime loaded that cell and advanced simulation updates. | A standalone content root works without Morrowind.esm or its archives. |
| After a player script requested third person, the camera reported thirdPerson=true. The Controls and Combat interfaces were visible to the player script. | The camera request and script context work. Animation quality, weapon behavior and the appearance of the rendered character need separate tests. |
| Mesa llvmpipe rendered offscreen with audio disabled. The log reported missing energy-bar textures, hu_male.dds and ash, blight, snow and blizzard meshes. | This test checks boot and Lua execution. Validate every asset actually referenced in the shipping profile, including UI/character defaults. Supply original replacements or point unused effects to appropriate licensed resources. |

### Reproduce the smoke check

Use the [Linux release](https://github.com/OpenMW/openmw/releases/tag/openmw-0.51.0) and the [pinned template tree](https://gitlab.com/OpenMW/example-suite/-/tree/5cfb3cf53db4e744ef7a2f0b37f59e53719f2ad9). Extract the release into its own directory. Check out the template revision and fetch its LFS objects under game_template/data, or use a source archive with LFS blobs included. From the root of this repository run the shell fragment below with the two absolute paths filled in. It writes only to a fresh temporary profile.

```sh
engine=/absolute/path/to/openmw-0.51.0-Linux-64Bit
suite=/absolute/path/to/example-suite
run=$(mktemp -d)
mkdir -p "$run/config/openmw" "$run/data"
cp "$suite/settings.cfg" "$run/config/openmw/settings.cfg"
cat > "$run/config/openmw/openmw.cfg" <<CFG
data="$suite/game_template/data"
data="$PWD/specs/probe"
content=template.omwgame
content=probe.omwscripts
CFG
sha256sum "$suite/game_template/data/template.omwgame"
"$engine/esmtool" -t CELL dump "$suite/game_template/data/template.omwgame"
XDG_CONFIG_HOME="$run/config" XDG_DATA_HOME="$run/data" \
  SDL_VIDEODRIVER=offscreen LIBGL_ALWAYS_SOFTWARE=1 \
  timeout -k 2 45 "$engine/openmw" --skip-menu --no-sound --no-grab > "$run/boot.log" 2>&1
grep -E 'Loading content file|Loading cell Island|DATUM_PROBE|Failed to load|Failed to open image' "$run/boot.log"
```

The timeout closes the interactive process. Inspect the marker in the log; timeout alone says nothing about success. On a workstation use the normal display driver and audio for the manual checks. The observed marker was `DATUM_PROBE cell=exterior(0, 0, "sys::default") thirdPerson=true controls=userdata combat=userdata`. The probe belongs to the test profile only.

## Candidate interfaces and required proofs

| Capability and evidence | Smallest runtime experiment | Decision if it fails |
| --- | --- | --- |
| Standalone world and assets. OpenMW-CS supports world records. The upstream docs describe static and animated COLLADA imports. The template includes implicit model settings. | Create one original exterior landmark, collidable survey prop, brush patch, rigged surveyor with backpack and animated creature. Import them into a clean profile and walk around them. Inspect textures, orientation, scale, animation keys, collision and log. | Change export preset or rig and repeat on a single asset. Keep greyboxes until repeatable. |
| Input, inventory, activation and HUD. The release documents global Activation, player Controls/Camera, item use and UI. | Walk and run, toggle kit, place a receiver once, sample position, hold a timed occupation and show one reason on the HUD. Verify metre calibration, pause and a normal save/load. Calibration passes when each axis scale is within 1 % over a displacement of at least 20 m and east, north and up map to the expected engine axes with right-handed orientation. | Isolate missing functionality behind one adapter. Test an explicit interaction prompt if native activation cannot select the point reliably. |
| Dodge and disabled jump. No native dodge exists. | Script a 2.5 m, 0.35 s dodge with a 0.25 s window in which creature hits are ignored, in third person with collision. Disable jump through the Controls interface. Check it against walls, slopes and the setup radius. | Use a short scripted impulse without an animation. Keep invulnerability project-owned in the damage decision. |
| Saving only inside the refuge. It is unverified whether a script can refuse a native save. | Try to block quicksave and menu save while exposed and show the refusal message. Save while protected and confirm success. | On load, if the restored position is exposed and the save was not a checkpoint autosave, restore the newest refuge save or checkpoint instead, with a message. Record the chosen path. |
| Creature AI and the refuge. The release exposes actor-local AI and Combat hit handlers. Handler ordering and the effect on native damage need verification. | Cross the refuge boundary during pursuit and again during an attack already in progress. Check player health before/after, AI targeting, the retreat out of sight, save/load and boundary re-entry. Confirm a weak ant (tolerance 5) stops at the 22 m ring edge and a strong ant (tolerance 6) reaches the 18 m edge. | Prototype a project-owned creature damage decision and patrol leash. Require zero hostile damage in the refuge before adoption. |
| Modern pistol and facão. Melee/ranged combat and nearby spatial queries are documented. A working pistol, suitable aiming and original animations are unverified. A native marksman weapon with ammunition, reskinned as the pistol, is the first candidate. | Equip both original placeholders. Clear the brush once, exercise melee defense and spend one game round against the creature with the pistol. Confirm occlusion, an empty action, ammo persistence, input arbitration and third-person feedback. | Compare native ranged behavior with a small scripted interaction on the pinned build. Keep the pistol requirement. Record a blocker if both paths fail. |
| Runtime population for difficulty. Global scripts are documented as able to create and remove objects. Live stat changes on actors need verification. | Spawn two creatures from a global script at nodes out of sight, change their health and damage while they pursue, make one non-hostile and remove it out of sight. Save and load in between. | Pre-place four disabled creatures per level and enable or disable them instead of creating them. |
| Traps and the hunch arc. Proximity checks and custom UI elements are documented. | Place a trap trigger on a slope, trigger it at walk and run speed, immobilise the player for 2 s, and draw a directional edge arc with chevrons that follows camera yaw. Measure the warning distance in log output. | Use a per-update distance check in the player script instead of a collision trigger. Keep the arc as a simple rotated image. |
| Bilingual text. OpenMW documents Lua localization with per-context YAML files and ICU MessageFormat. Runtime language switching, `select` for gender and the template font's coverage of Portuguese characters need verification. | Show one HUD message, one gendered pt-BR line and one decimal-comma number in en and pt-BR. Switch language from settings and note whether a restart is needed. Render “ÁÀÂÃÉÊÍÓÔÕÚÇ áàâãéêíóôõúç” in every UI font. | Use a project-owned Lua string table with the same keys and a small formatter. Replace any font that lacks the characters. |
| Persistence. Lua onSave/onLoad can serialize script state. onLoad can run while an object is inactive. | Save at 29 s, during occupation, after an acceptance and after delivery. Restore without relying on nearby objects during load. Compare records and retry checkpoint against expected state. | Restore plain domain data first, reconnect scene objects when active, then retry all four cases. |

**Asset provenance.** Record path, source URL or author, revision, license, attribution, modifications and redistributable source/export for each shipped item. For AI-assisted originals record the tool, source inputs and review outcome. Verify the exact files being packaged. The upstream template guide singles out a font, and the pinned tree has its own LICENSE and AUTHORS. Audit the engine resources and notices separately. Keep the upstream example weapons and hub out of the game package.

**Provisional boundary.** Mission definitions, fixtures and unit tests use ordinary data and pure survey rules. A thin global coordinator would own mission progress and consume validated commands. A player-local adapter would handle input, HUD and camera, and creature-local code would handle perception and damage. Pass IDs, positions and typed events across contexts. Verify event ordering and inactive-object behavior in the spike. If an essential check remains blocked, document the smallest failing scene, alternatives tested, and their cost. Revisit the engine decision before setting up production content or switching engines.

### Primary references

- [OpenMW 0.51.0 release](https://openmw.org/2026/openmw-0-51-0-released/) and [versioned Lua interfaces](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/index_interfaces.html)
- [Standalone game template](https://openmw.readthedocs.io/en/stable/reference/modding/openmw-game-template.html) (the `stable` page; pin it to the 0.51.0 docs once a versioned copy is confirmed) and [upstream files at the tested revision](https://gitlab.com/OpenMW/example-suite/-/tree/5cfb3cf53db4e744ef7a2f0b37f59e53719f2ad9)
- [Combat hit interface](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/interface_combat.html), [nearby spatial queries](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/openmw_nearby.html) and [engine lifecycle handlers](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/engine_handlers.html)
