# Glossary

The specs use these terms with one meaning each. Player-facing text may use plainer words. The pt-BR column is the required translation in game text (see [localization](localization.md#terminology)).

| Term | pt-BR | Meaning | Avoid |
| --- | --- | --- | --- |
| Mark | marco | A physical survey monument at a fixed ENU position: B01 or P01–P05. | |
| Benchmark | marco de referência | The mark B01, with registered coordinates, where the base is installed and the survey is submitted. | “monument” for B01 specifically |
| Control point | ponto de controle | A point that ties the survey to the reference (P01, P04). | |
| Boundary point | vértice de divisa | A point on a community's fence line (P02, P03, P05). | |
| Fence line | linha de cerca | The line through the boundary points in ID order. Its length is reported in the debrief. | |
| Registered coordinate | coordenada cadastrada | A mark's coordinate in the survey grid (fixture `registeredM`), which may contain a reference error. | |
| Register | registro | The old crew's list of registered coordinates. | |
| Open job | serviço em aberto | The optional survey on the basement's register after mission 7: the last assignment of the Surveyor's uncle, never closed ([the open job](sawmill.md)). | |
| Base (reference station) | estação base | The receiver installed on B01. Carried → Deployed → Initializing → Active. | |
| Rover | rover (receptor móvel) | The backpack receiver that the player carries, with its inertial unit (IMU) and downward-pointed lasers. | |
| Control centre | centro de controle | An automated ground station that keeps the satellites updated. In the fiction it runs without operators. | |
| Refuge | refúgio | The sunlit clearing around B01 (horizontal radius 18 m) where the player is protected from all perils. | “safe zone” |
| Protected / exposed | no refúgio / sem proteção | Inside / outside the refuge, by horizontal distance. Protection depends only on position. | gendered adjectives in pt-BR |
| Install radius | raio de instalação | 3D radius (1 m) around B01 within which Install is accepted. | “install circle” |
| Setup radius | raio de inicialização | 3D radius (3 m) around B01 that the player must stay inside for 30 s of setup. | “setup circle” |
| Target radius | raio de alcance | 3D radius (3 m) around a mark within which survey actions apply to it. | |
| Occupation tolerance | tolerância de ocupação | 3D radius (0.75 m) around a point within which a dwell can run. | |
| Coverage | cobertura | Where an active base's corrections reach: 3D baseline ≤ range (250 m). | “signal” in specs |
| Baseline | linha de base | 3D distance d from the base mark to the player position X. | |
| Cover class | classe de obstrução | 0 open, 1 forest with assistance, 2 severe obstruction. | |
| Occupation / dwell | ocupação / permanência | Standing at a point while the pack collects a reading: 2 s in the open, up to 4 s under trees ([twilight](twilight.md)). | |
| Observation | observação | A committed, accepted point record in the ledger. | “reading” (one sample during a dwell) |
| Ledger | caderneta de observações | The set of accepted observations for the current attempt. | |
| Field book | caderneta de campo | The old crew's notebook, clue K01. | |
| Excursion | incursão | Time spent outside the refuge between visits. | |
| Checkpoint | ponto de retorno | Entry (before activation) or active-base (from activation). Restored on incapacitation. | “save”; “ponto de controle” in pt-BR |
| Save | jogo salvo | A manual save (only while protected) or an autosave written at a checkpoint. | |
| Attempt epoch | (internal) | A counter that increases on each checkpoint restore and load. Commands from an older epoch are rejected. | |
| Difficulty | dificuldade | Easy / Fácil, Medium / Médio, Hard / Difícil, Survival / Sobrevivência. Changes perils only. | |
| Peril | perigo | Anything that can harm the player: creatures and traps. | |
| Trap | armadilha | A snare that somebody has set at one of the authored trap sites; nobody knows who ([Q51](open-questions.md#decided)). Survival only. | |
| Outsiders | forasteiros | The White Dovers' word for everybody who lives beyond their borders: very different peoples, some peaceful communities, some bandits. | the name of one people |
| Spotted trap | armadilha avistada | A trap the hunch has fired for. It shows a faint glint and can be disarmed. | |
| Disarm | desarmar | Make a spotted trap safe, by hand in 5 s or with one pistol hit. | |
| Hunch | pressentimento | The player's last-moment warning of a trap's direction and proximity. | “spider sense” |
| Clue | pista | An optional object that adds a journal entry about the world or the mystery. | |
| Journal | diário | The pack page that keeps the briefing, clues and field notes. | |
| The Surveyor | o Agrimensor / a Agrimensora | The unnamed protagonist, one of the last surveyors on Earth. | |
| The Waking | o Despertar | Survivors' name for the catastrophe, when dead insects rose as mutant creatures. Decided in [Q17](open-questions.md). | |
| Mutant ant | formiga mutante | The only creature type in Relay Valley: a bipedal, man-sized ant zombie. | “zombie” alone, borrowed franchise names |
| The other creatures | joaninha, vespa, abelha, cupim, barata, grilo, mosca, louva-a-deus, borboleta, besouro-rinoceronte | Ladybug, wasp, bee, termite, cockroach, cricket, fly, mantis, butterfly and Rhinoceros Bug: see [the bestiary](bestiary.md). | “infected”, names from other games |
| Sunlight level | nível de luz solar | Design scale 0–5, 6, 6K, 7 for light intensity. Creatures never enter ground brighter than their tolerance. | |
| Bright ring | anel de luz | Level-6 ground from 18 to 22 m around a refuge. | |
| Planning comparison | comparação de planejamento | Debrief panel showing the run's points as measured from the lost mark A01. | |
| White Dovers | Pombas Brancas | The community that sent the Surveyor to Relay Valley. | |
| Simulation update | (internal) | One engine step. Rules sample state once at its end. | “frame” |
