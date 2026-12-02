# Glossary

The specs use these terms with one meaning each. Player-facing text may use plainer words.

| Term | Meaning | Avoid |
| --- | --- | --- |
| Mark | A physical survey monument at a fixed ENU position: B01 or P01–P05. | |
| Benchmark | The mark B01, with registered coordinates, where the base is installed and the survey is submitted. | “monument” for B01 specifically |
| Registered coordinate | A mark's coordinate in the survey grid (fixture `registeredM`), which may contain a reference error. | |
| Base (reference station) | The receiver installed on B01. Carried → Deployed → Initializing → Active. | |
| Rover | The self-leveling backpack receiver that the player carries. | |
| Refuge | The sunlit clearing around B01 (horizontal radius 18 m) where the player is protected from all perils. | “safe zone” |
| Protected / exposed | Inside / outside the refuge, by horizontal distance. Protection depends only on position. | |
| Install radius | 3D radius (1 m) around B01 within which Install is accepted. | “install circle” |
| Setup radius | 3D radius (3 m) around B01 that the player must stay inside for 30 s of setup. | “setup circle” |
| Target radius | 3D radius (3 m) around a mark within which survey actions apply to it. | |
| Occupation tolerance | 3D radius (0.75 m) around a point within which a dwell can run. | |
| Coverage | Where an active base's corrections reach: 3D baseline ≤ range (250 m). | “signal” in specs |
| Baseline | 3D distance d from the base mark to the player position X. | |
| Cover class | 0 open, 1 forest with assistance, 2 severe obstruction. | |
| Occupation / dwell | Standing at a point while the pack collects a reading for 2 s. | |
| Observation | A committed, accepted point record in the ledger. | “reading” (one sample during a dwell) |
| Ledger | The set of accepted observations for the current attempt. | |
| Excursion | Time spent outside the refuge between visits. | |
| Checkpoint | Entry (before activation) or active-base (from activation). Restored on incapacitation. | “save” |
| Save | A manual save (only while protected) or an autosave written at a checkpoint. | |
| Attempt epoch | A counter that increases on each checkpoint restore and load. Commands from an older epoch are rejected. | |
| Difficulty | Easy, Medium, Hard or Survival. Changes perils only. | |
| Peril | Anything that can harm the player: creatures and traps. | |
| Trap | A creature-set snare at one of the authored trap sites. Survival only. | |
| Hunch | The player's last-moment warning of a trap's direction and proximity. | “spider sense” |
| Simulation update | One engine step. Rules sample state once at its end. | “frame” |
