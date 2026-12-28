# Localization

The game ships in two languages. **English (`en`) is the main, default and source language. Brazilian Portuguese (`pt-BR`) is the second.** Every player-facing string exists in both. Specs and code comments stay in English.

## Rules

| ID | Rule |
| --- | --- |
| L01 · Default | A fresh profile starts in English. The language selector in settings lists “English” and “Português (Brasil)”, each written in its own language. |
| L02 · Switching | The language can be changed in settings at any time. If the engine can reload strings at runtime, the change applies immediately. Otherwise it applies on restart and the menu says so. M0a decides which. The M0a.1 probe confirmed that the `preferred locales` setting selects the table at start-up. Switching from the in-game settings menu is tested on a workstation in M0a.2. |
| L03 · Keys only | Every player-facing string is looked up by key from a string table. The survey and mission domain never produces text: it returns codes (reason codes, states, IDs, numbers) and the adapters localize them. No player-facing literal may appear in Lua code. |
| L04 · Language-free data | Saves, the ledger and the frozen report store codes and numbers, never rendered text. A report therefore re-renders in the current language, and a save made in one language loads in the other. Checked in the engine both ways, and on the package, since [M6.4](openmw.md#m64-languages-across-saves-11-december-2026). |
| L05 · Identifiers | IDs are never translated: P01–P05, B01, K01–K04, C1–C4, T01–T08 and frame/mission IDs. |
| L06 · Numbers and units | Metric everywhere. English uses a decimal point (0.52 mm, 110.0 m). pt-BR uses a decimal comma (0,52 mm; 110,0 m). There are no thousands separators in the HUD. Display rounding is the same in both: hundredths of a millimetre for H/V (0.52 mm; 0,52 mm; whole millimetres before P1, [survey model](survey-model.md#geometry-and-decision-rules)), so the base-choice rows that differ by a few hundredths still differ on screen, 0.1 m for lengths, whole seconds for timers. |
| L07 · Protagonist gender | pt-BR strings that refer to the Surveyor choose masculine or feminine forms from the save's protagonist choice. English text has no variants, with one exception: the Surveyor's name, Luan or Lua ([the divide](divide.md#the-name), C6.9). |
| L08 · Length budget | HUD message line: at most 48 characters in English and 60 in pt-BR. Other HUD labels: pt-BR may be up to 30 % longer than English. Layout is checked at 1280×720 in both languages (N04, N08). |
| L09 · Fonts | Every UI font must render the pt-BR characters á à â ã é ê í ó ô õ ú ç and their capitals. The asset audit (`tools/check_assets.py`) checks each packaged UI font's character map against this test string and the HUD punctuation (· – — ’ “ ” … °). |
| L10 · Audio | No voice-over in the slice. Sounds carry no words, so audio is shared by both languages. |
| L11 · Titles | English: **DS: Twilight of Surveying**. pt-BR: **DS: Crepúsculo da Agrimensura**. The title screen and the credits name the game alone ([Q34](open-questions.md#decided)). Mission 2: “Relay Valley” / “Vale da Repetidora”. Community: “the White Dovers” / “as Pombas Brancas”. Event: “the Waking” / “o Despertar” ([Q17](open-questions.md)). |

## String format

Strings use ICU MessageFormat, the format OpenMW's Lua localization uses. It was verified in the M0a.1 engine probe, along with the file names below ([results](openmw.md#m0a-engine-probe-results-3-december-2026)). Gender uses `select` on a `gender` argument whose values are `masc` and `fem`. ICU requires an `other` branch, and here it repeats the masculine form; it is never reached in practice.

The tables live in `content/l10n/DS/en.yaml` and `content/l10n/DS/pt_BR.yaml`, one `key: "double-quoted value"` per line. Adapters pass raw numbers, and each string formats its own: `{length, number, ::.0 group-off}` for 0.1 m and `{h, number, ::.00 group-off}` for hundredths of a millimetre and `{t, number, ::precision-integer group-off}` for whole seconds. ICU takes the decimal separator from the locale. Write `'s` freely, but never put an apostrophe directly before a brace, which ICU reads as a quote.

```yaml
# en.yaml
briefing.greeting: "Surveyor,"
hud.reason.OUT_OF_RANGE: "Out of range of {base}. Move closer."

# pt_BR.yaml
briefing.greeting: "{gender, select, masc {Agrimensor,} fem {Agrimensora,} other {Agrimensor,}}"
hud.reason.OUT_OF_RANGE: "Fora do alcance de {base}. Aproxime-se."
```

Keys are dotted, lowercase and grouped by area: `hud.*`, `menu.*`, `report.*`, `journal.*`, `story.*`, `difficulty.*`. Reason and state keys embed their code (`hud.reason.LOW_QUALITY`).

## Workflow

1. Write or change the English string first. English is the source of truth.
2. Add or update the pt-BR string in the same PR. A missing translation fails CI. It never silently falls back to English in a shipping build.
3. `tools/check_l10n.lua` (see [engineering](engineering.md)) fails on missing or extra keys, placeholders that differ between languages, a pt-BR gender string without both forms, an apostrophe before a brace, lines outside the supported YAML subset, and HUD lines over the length budget. The budget check fills placeholders with sample values (`{cause}` with the longest cause in that language). It runs in CI.

The engine ships no pt-BR text for its own contexts (`Interface`, `OMWControls`, ...). The game must supply `l10n/<Context>/pt_BR.yaml` for every engine context the player sees.
The slice ships them for `Interface`, `OMWEngine`, `OMWControls`, `OMWCamera`, `OMWCombat`, `OMWMusic`, `OMWShaders` and `Calendar` (and an English `Calendar` over the engine's Morrowind one), and `tools/check_engine_l10n.py` keeps them in step with the engine's English. The package sets `gmst overrides l10n = false`, so these tables win over the template's English game settings, and leaves out the engine's other languages, so the settings list English and Portuguese only. The engine names them in the current language, not each in its own as L01 says, and stores the choice in lower case (`pt_br`) ([M6.3](openmw.md#m63-engine-menus-in-portuguese-11-december-2026)).
The engine's title screen, menu buttons and credits are images and a video, not strings. Each language has its own set in `content/menu/<locale>/` (`tools/gen_menu.py`), and the launcher loads the one for the language in the settings ([M6.2](openmw.md#m62-title-screen-and-credits-11-december-2026)).
The engine's inventory and spell windows draw their labels from the template's English game settings, which no `l10n` table reaches. The game never shows them: `scripts/datum/plan.lua` replaces both with windows that show nothing, so a right click opens the game's map alone ([L03 in the engine](openmw.md#l03-the-right-click-shows-the-games-map-alone-13-december-2026)).
4. A native pt-BR speaker (the owner) reviews every player-facing string before M6. Mission 1 was reviewed text by text, and the owner approved all the other missions as they stand (28 December 2026). A new or changed text needs approval again.

## Terminology

Use the pt-BR term in the [glossary](glossary.md) for every surveying concept. One collision needs care: **checkpoint** must not be translated as “ponto de controle”, which in surveying means *control point*. Use “ponto de retorno” for checkpoints.

Status labels that describe the player avoid gendered adjectives. For example “NO REFÚGIO” and “SEM PROTEÇÃO” replace “protegido/protegida” and “exposto/exposta” (see [controls and HUD](controls-and-hud.md#feedback-states)).

## Draft pt-BR story texts

Translations of the English drafts in [world and story](world-and-story.md#draft-texts-english-source). Forms in `[masc|fem]` become a `select` on the protagonist's gender. Approved (Q14), with the K01 Day 4 entry later revised to hint at the canon.

The [mission 1](measurement-tutorial.md) texts (its briefing, the six theory panels and the sample report) live only in the string tables, under `story.tutorial.*`, `theory.*` and `report.sample.*`. The owner, a native speaker, approved their pt-BR forms with the rest of the pt-BR text (28 December 2026).

**Briefing.**
> [Agrimensor|Agrimensora],
> As Pombas Brancas têm arame para uma única cerca no Vale da Repetidora, e nem um metro a mais. O registro da antiga equipe lista cinco marcos lá. Coloque a base de novo em operação no B01, meça os cinco e traga os números para casa. Sem eles, cercamos às cegas, e uma cerca no lugar errado é pior que nenhuma.
> Os satélites ainda respondem. Ninguém sabe por quanto tempo.
> — Pombas Brancas

**K01 · Caderneta de campo.**
> Dia 3. Base no B01 de novo. Todos os satélites ainda cantam: sinais limpos, órbitas atualizadas. Foi o chão que ficou em silêncio.
> Dia 4. Nenhuma resposta da repetidora. P04 registrado. Alguma coisa andou pela crista ontem à noite. Ao amanhecer encontrei o que ela deixou para trás: a casca de uma formiga mais alta do que eu. O que quer que esteja dentro dessas coisas já estava morto muito antes de começar a andar. Vou deixar o registro na clareira. A luz lá ainda resiste.

**K02 · Registrador da repetidora.**
> REPETIDORA RV-2 · ENLACE DE CORREÇÕES: FORA DO AR
> ORIGEM: CENTRO DE CONTROLE 7 · MODO: AUTÔNOMO · OPERADORES NO LOCAL: 0
> ATUALIZAÇÃO DA CONSTELAÇÃO: OK
> ÚLTIMA SESSÃO DE USUÁRIO LOCAL: --:--:--

**K03 · Aviso de racionamento.**
> AVISO. O arame está racionado. Nenhum mourão vai para o chão antes que a agrimensura marque a linha. Cada metro economizado é um metro para a próxima família.
> — Pombas Brancas

**K04 · Placa memorial.**
> Aos agrimensores e às agrimensoras do vale. Mediram para que pudéssemos ficar.
> R. Okafor · L. Brandão · M. Sato · J. Ferreira
> *(espaço para mais nomes)*

**Linha de cerca no relatório.**
> Linha de cerca P02–P03–P05: {length} m · pior precisão horizontal {worstH} mm

**Comparação de planejamento.**
> Planejamento: a partir do marco perdido {alt}, os {altGood} pontos teriam sido BONS e sua maior linha de base seria {altLongest} m em vez de {longest} m. Mas o monumento de {alt} não existe mais, e a inicialização teria sido na floresta aberta, fora do refúgio. Escolher a base é trocar precisão por segurança.

**Nota de campo** (M5.2, approved 28 December 2026).
> Prática real: uma estação base sobre um marco conhecido ancora o levantamento, e cada ponto é medido a partir dela. A copa real das árvores pode bloquear ou refletir os sinais dos satélites. O Galileo HAS fornece correções para o posicionamento por ponto preciso (PPP) pelo sinal E6-B ou pela internet.
> Ficção do jogo: esta mochila nivela a antena sozinha e consegue manter uma solução corrigida sob as árvores. Os alcances curtos, as faixas de precisão e as ocupações rápidas são regras do jogo.
> Nesta missão, nossa estação base local fornece o enlace RTK.

**Escolha do protagonista** (M5.2). The two options name the Surveyor in each form; the English ones add the pronoun, the only place English text tells the two apart.
> Quem vai medir o Vale da Repetidora? · 1 · O Agrimensor · 2 · A Agrimensora

**Mensagem final.**
> [Agrimensor|Agrimensora], os números chegaram. As Pombas Brancas podem encomendar {length} m de arame para a linha do vale, na medida certa. As famílias começam a construir ao amanhecer. Obrigado. Mais uma vez.

## Acceptance

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| F16 · Language | The game starts in English. The player can switch to Português (Brasil) in settings and play the whole mission, including the briefing, HUD, messages, journal, clues, map, report and menus, in either language. pt-BR text follows the protagonist choice. | From a fresh profile see English. Switch to pt-BR and complete the mission with no English string visible (IDs excepted). Do it once with each protagonist and confirm the gendered forms. Load a save made in English while in pt-BR and see the report in pt-BR with comma decimals. Check diacritics in every font and that no HUD text overlaps at 1280×720. |
