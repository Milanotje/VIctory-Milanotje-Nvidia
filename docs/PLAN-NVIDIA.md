# Plan: VIctory op NVIDIA (RTX 3070, 8 GB) — werkpakketten

Bijgewerkt op 2026-11-26 na drie runs. Elk werkpakket (WP) hieronder is zo geschreven dat een nieuwe
Claude Opus-sessie het zelfstandig kan uitvoeren: wat het doel is, wat er gemeten is, waar het in de code
zit, hoe je het aanpakt, hoe je het meet en wanneer het klaar is.

De pc: Ryzen 7 5800X (8 cores, 16 threads), 32 GB RAM, GeForce RTX 3070 8 GB (driver 621.40), 1080p,
Windows 11. De fork is ontwikkeld op een i9-12900K met 64 GB en een Radeon RX 7900 XTX (24 GB).

Bij elk feit staat of het **gemeten** is (in een run hier), **gelezen** (in de code) of een **vermoeden**.
Ruwe gegevens: `out\runs\<tijdstip>\`. Losse bevindingen: `out\PROBLEMEN.md`.

---

## 0. Spelregels voor elke sessie die hieraan werkt

### Zo geef je een werkpakket aan Opus

Open een nieuwe sessie in deze map en plak:

> Lees `docs/PLAN-NVIDIA.md`, sectie 0 en werkpakket **<ID>**, en voer dat werkpakket uit. Houd je aan
> de spelregels in sectie 0. Lees ook `out/PROBLEMEN.md` voor de context van de runs. Als je een run nodig
> hebt, zet dan alles klaar en vraag mij de game te starten; start hem nooit zelf.

### Regels

1. **De game start de gebruiker zelf.** `C:\Games\CTA6-CL\game_scarlett_master.exe` is een niet-ondertekende
   download van onbekende herkomst. Een sessie voert die exe nooit uit (`victory run ... --execute` of
   `scripts\play*.ps1` dus niet). Wel toegestaan, want daarbij draait er geen code van de game:
   `victory config`, `inspect`, `shaders`, `translate`, `warm`, `replay` en `run` zonder `--execute`.
   Zet een run klaar (commando, schakelaars, wat de gebruiker moet doen) en lees daarna de logs.
2. **Bouwen**: `cargo build --locked --profile diag -p victory --features diagnostics`
   (uitvoer `target\diag\victory.exe`, ongeveer 1,5 minuut).
3. **Testen vóór elke commit**: `cargo test --workspace` (heeft geen gamebestanden nodig) en
   `cargo xtask policy` (de asset-policy, `docs/asset-policy.md`). **Niets van de game wordt ooit
   gecommit**; korte bytepatronen zoals in `crates/victory-loader/src/descriptor_sites.rs` alleen als
   `docs/asset-policy.md` dat toestaat.
4. **Eén wijziging per run**, dezelfde plek in het spel, twee minuten stilstaan. Verschillen onder
   ongeveer 5% tellen niet (zo meet `docs/findings.md` ook).
5. **Nieuw gedrag achter een schakelaar** `VICTORY_...`, eerst standaard uit, met een commentaar waar hij
   gelezen wordt (de conventie van deze repo). Pas als een run winst laat zien: standaard aan voor NVIDIA
   of kleine kaarten.
6. **Schakelaars die de vertaling van shaders veranderen** moeten in de sleutel van de shadercache
   (`crates/victory-gpu/src/shader_cache.rs`, rond regel 86 tot 150). Let op: zo'n wijziging maakt de
   shadercache én de pipeline-bibliotheek koud (de namen in de bibliotheek bevatten de shaderbytes).
   Kosten daarna: `victory shaders` (ongeveer 2,5 minuut) en een kwartier pipelines maken. Bundel zulke
   wijzigingen.
7. **Per werkpakket een eigen branch** en een commit met de meting in het bericht, zoals de fork dat al
   doet. Bevindingen bijwerken in `out/PROBLEMEN.md` en, als ze blijvend zijn, in `docs/findings.md`.
8. Caches staan in `%LOCALAPPDATA%\victory\cache\` (`shaders`, `pipelines`, `images`); de config in
   `victory.toml` (git-ignored, wijst naar `C:\Games\CTA6-CL`).

### Zo lees je een run

Elke run van `scripts\play-logged.ps1` schrijft `out\runs\<tijdstip>\` met `victory.log`, `stats.csv`,
`settings.txt`, `summary.txt` en `frames\`. De belangrijkste logregels (elke ongeveer 5 seconden):

| Wat | Herkenbaar aan |
|---|---|
| Frame | `<fps> fps, <ms> ms/frame (<prep> preparing ...; <gpu> on the GPU; <back> copying back ...), <n> draws/frame, dropped <d> without a host pipeline (<m> being made) and <i> indirect` |
| Lijst-aanroepen | `list calls translated by threads of ours per frame (VICTORY_THIN): <n> in <ms> ms (all threads)` |
| Kaart | `the card's clock per frame: ... (the card about <p>% busy ...) ... the submitting thread stood waiting for the card <ms> ms` |
| Wachten van de game | `submissions prepared by a thread of ours ... that thread worked <ms> ms; threads of the title waited ... <ms> ms at presents` |
| Heap-pass | `the pass over the heap's views per frame: <ms> ms looking at slots` |
| Patch 2 | `renderer port 2 (VICTORY_PORT_DESCRIPTORS=1) per frame: ... <n> view records no store told of ... their writers: ...` |
| Geheugen | `copystat: memory: <n> MB private ... made so far: <a> upload buffers ..., <b> shared buffers ..., <c> card buffers` |
| Texturen | `memory of textures: ... <n> let go <MB> and <m> made again ...; passes that made none for lack of room: <k>` |
| Wat wegvalt | `dropped <n>/frame without a host pipeline: <reden>` |

Een wereldframe is een frame met 500 draws of meer. Meet alleen wereldframes met `being made 0`.

---

## 1. Waar we staan

### Runs

| | Run 1 (20:37) | Run 2 (20:52) | Run 3 (21:07) |
|---|---|---|---|
| Voorbereiding | – | – | `victory warm --used` (1846 pipelines) |
| Menu's | 30 fps | 30 fps | 30 fps |
| Wereld | niet geladen | zwart, 0,6 tot 3,5 fps | beeld compleet (`frames\frame-2048.png`), 4,0 fps stilstaand |
| Pipelines in de wachtrij | – | 1353, na 100 s nog 934 | ruim 600, leeg na ongeveer 7 minuten |
| Privégeheugen | 6,3 GB | 20,6 GB | 22,0 GB |
| Crashes | geen | geen | geen |

### De meetbasis: run 3, stilstaand, wachtrij leeg (21:18:47 tot 21:20:48, 21 frameregels)

| | Mediaan | Op AMD (README en `docs/findings.md`) |
|---|---|---|
| Frame | **248,6 ms (4,0 fps)**, p95 297 ms | 45 ms (22 fps) |
| Draws per frame | 3608, waarvan 266 weggelaten | – |
| Lijst-aanroepen | 34.185 in **1635 ms threadtijd** | 36.000 in 230 ms |
| Heap-pass | 52 ms | – |
| De game wacht bij het presenteren | 174 ms | – |
| Versturende thread | werkt 124,5 ms, waarvan 66,8 ms wachten op de kaart | ongeveer 40 ms |
| Kaart | 65% bezet, ongeveer 62 ms | ongeveer 36 ms |
| Processor | 28% van 16 threads; het proces zelf ongeveer 6 threads in gebruikersmodus en 1,4 in de kernel | – |
| Paginafouten van het proces | ongeveer 6600 per seconde (harde: ongeveer 120) | – |
| Nieuwe kleine GPU-buffers ("shared buffers") | ongeveer **1400 per seconde**, gemiddeld 1,5 KB | – |
| Tabellen opnieuw gemaakt | 8910 per frame | – |
| Constant buffers gekopieerd | 9780 per frame | – |
| Geheugen | 22,0 GB privé, 3,2 GB RAM vrij, commit 38,8 van 41,9 GB | – |
| Kaartgeheugen | 6,0 GB van een budget van 6,96 GB; render targets 1,6 GB; 76.621 texturen zonder plek | – |

### Wat dat zegt

- **Het is vooral wachten, geen rekenen.** De lijst-threads zijn samen 1635 ms per frame bezig terwijl
  de processor maar 28% gebruikt. Ongeveer een vijfde van de processortijd van het proces zit in de
  kernel (vermoedelijk geheugen aanmaken, beschermingen omzetten en paginafouten).
- **De kaart is niet de rem**: hij staat een derde van de tijd stil.
- **Het geheugen is te krap** voor de manier waarop de laag nu werkt: texturen en buffers worden
  voortdurend losgelaten en opnieuw gemaakt (91.212 texturen en 1898 "windows" van samen 8,6 GB
  losgelaten in twintig minuten, daarna weer gemaakt).

### Wat blijvend ontbreekt in beeld (gemeten in run 3)

| Wat | Aantal | WP |
|---|---|---|
| Compute-shaders die niet vertalen (golven van 32) | 3: `17af85f170e66f30`, `477b52e73ddeb6f2`, `8b437ab61d8008fe` | G1 |
| Compute-pipelines die de driver weigert (`E_INVALIDARG`) | 7: `02384a60fda6f2d0`, `2da4beb386509b77`, `369cbe906ea72764`, `5dc3b25986622949`, `6b82bc7d22016cb5`, `6f225b641c5b0708`, `926c46bab3b86bd6` | G2 |
| Pipelines via device-methodes `0x1c8` en `0x218` die niet bestaan | ten minste 16.384 en 2048 aanroepen | G3 |
| De bouwer van de ray-tracing-structuren (staat uit) | ongeveer 320 draws per frame | geen; zo bedoeld |

---

## 2. Overzicht en volgorde

| ID | Werkpakket | Soort | Grootte | Hangt af van | Wat het moet opleveren |
|---|---|---|---|---|---|
| **A1** | Runs vergelijken (`scripts\compare-runs.ps1`) | script | klein | – | Elke wijziging is meetbaar |
| **A2** | Startscript: controle vooraf, profiler, menu en wereld apart | script | klein | – | Minder mislukte runs |
| **A3** | Profiel-run en stacks leesbaar maken | script, meten | middel | A2 | Weten waarop de threads wachten |
| **B1** | Wisselbestand groter (de gebruiker) | instelling | klein | – | Geen crash door commit |
| **B2** | Kaartgeheugen-instellingen | instellingen | klein | A1 | Minder texturen heen en weer |
| **B3** | Threadaantallen | instellingen | klein | A3 | Minder wachten |
| **C1** | Pipelines: eerst meten of de drivercache werkt | meten | klein | – | Juiste keuze voor C2 |
| **C2** | `victory warm` schrijft in de eigen pipeline-bibliotheek | code | middel | C1 | Geen zwarte fase na laden |
| **C3** | Meer workers voor trage pipelines als er niets wacht | code | klein | – | Wachtrij sneller leeg |
| **D1** | Reserves van het kaartgeheugen afstemmen op 8 GB | code | middel | B2 | Instellingen van B2 als standaard |
| **D2** | Grootste textuurniveau overslaan op kleine kaarten | code | middel | D1 | Plaats voor alle texturen |
| **E1** | Geheugenbeleid voor 32 GB | code | middel | B1 | Minder losgelaten en opnieuw gemaakt |
| **F1** | Kleine GPU-buffers uit een pool (1400 per seconde) | code | middel | A3 | Minder kerneltijd en wachten |
| **F2** | Patch 2: de gemiste schrijvers | code | middel | – | Terugval en heap-pass kleiner |
| **F3** | De heap-pass (52 tot 121 ms) | code | middel | F2 | Lijsten sluiten sneller |
| **F4** | Patch 5 werkend maken op een heap van 1.000.000 | code | groot | F2 | 9780 kopieën per frame minder |
| **F5** | Wat het profiel verder aanwijst | code | ? | A3 | – |
| **G1** | De drie shaders voor golven van 64 | code (vertaler) | middel tot groot | – | Ontbrekend werk terug |
| **G2** | De zeven geweigerde pipelines | onderzoek, code | middel | – | Ontbrekend werk terug |
| **G3** | Device-methodes `0x1c8` en `0x218` | onderzoek, code | groot | – | Ontbrekende pipelines terug (alle kaarten) |
| **G4** | Kleine correctheidsmeldingen | code | klein per stuk | – | – |
| **H1** | PS4- en PS5-controller rechtstreeks | code | middel | – | Geen DS4Windows nodig |

**Aanbevolen volgorde**: A1 → A2 → B1 → B2 → C1 → A3 → F1 → C3 → C2 → F2 → F3 → G1 → G2 → D1 → E1 →
F4 → G3 → D2 → H1. A-, B- en C1-pakketten zijn klein en leveren de meetbasis; F1 is het sterkste spoor
voor de framerate; C2 en C3 halen de zwarte fase na het laden weg; G-pakketten zijn correctheid.

---

## 2a. Voortgang

| ID | Stand (2026-11-26, 21:50) |
|---|---|
| A1 | Klaar: `scripts\compare-runs.ps1`, ook met wachten op residency en mapping per seconde. `scripts\meekijker.ps1` verplaatst uit `out\`. |
| A2 | Klaar: controle vooraf, `-Profile`, `world.txt` en de wereldmediaan in `summary.txt`, plek voor een profiel per kaart (nog leeg). |
| C1 | Klaar: de drivercache werkt (tweede keer 2 s in plaats van 62 s voor 300 pipelines). C2 is daardoor minder nodig. |
| C3 | Gebouwd: `VICTORY_PIPELINE_SLOW_WORKERS=<n>`. Nog niet gemeten in de game. |
| F1 | Gebouwd: `VICTORY_SHARED_POOL=1`. Oorzaak bevestigd: stilstaand 250 ms per seconde wachten op residency en 139 ms op mapping. Een buffer kost 297 µs zonder en 9,6 µs met de pool. Nog niet gemeten in de game. |
| Run 4 | F1 en C3 gemeten: 249 naar **211 ms** per frame (4,7 fps), p95 297 naar 237 ms. Het wachten van de processor is ongeveer gehalveerd; de kaart staat nu op 94%. Beide schakelaars staan in het NVIDIA-profiel van het startscript. |
| F2 | Onderzocht: de genoemde schrijvers zijn grotendeels geen gemiste descriptor-schrijvers (zie F2). Nieuwe aanpak beschreven. |
| Volgende | Fase 2 hieronder: de kaart is de rem. |

## 2b. Fase 2: de kaart is de rem (na run 4)

### Waar we staan

Run 4, stilstaand: **211 ms per frame (4,7 fps)**. De kaart is 94% bezet en ongeveer 112 ms per frame
bezig (op de RX 7900 XTX ongeveer 36 ms). De versturende thread wacht 122 ms per frame op de kaart.

Wat er bekend is over waarom de kaart zo lang bezig is (**gemeten** in run 4, tenzij anders vermeld):

| Feit | Waarom het ertoe doet |
|---|---|
| Kaartgeheugen: 6,3 GB van een budget van 7,0 GB in gebruik; 39.429 texturen zonder plek; 3763 passes zonder ruimte | De kaart zit vol; texturen wachten en worden heen en weer gezet |
| **7,8 GB "gedeeld" geheugen in gebruik**: geheugen van de pc dat de kaart leest | Wat daar ligt leest de kaart over PCIe, vele malen trager dan uit zijn eigen geheugen |
| Titelbuffers gaan pas naar het kaartgeheugen vanaf 16 MB, tot samen 512 MB (`card buffer limits ... card_buffers_min_kb=16384 card_buffers_max_mb=512`; **gelezen**: `shadow.rs` `default_card_limits_mb`, de klasse voor kaarten tot 12 GB). Op de 24 GB-kaart: vanaf 1 MB, tot ongeveer 6 GB | Op deze kaart leest de kaart bijna alle buffers van de game over PCIe |
| Per frame 239 MB aan titelbuffers op de processor vergeleken, waarvan 207 MB in kopieën van 1 MB of meer; het log zegt zelf `VICTORY_CARD_BUFFERS_MIN_MB=1 would have the card look there` | Processortijd (21 ms "snapshots") die de kaart zou kunnen doen |
| Commit 40,7 van 41,9 GB; wisselbestand 10 GB | Elke extra GB voor de kaart kan de run laten stoppen |

**Vermoeden**: de 112 ms komt voor een groot deel van shaders die titelbuffers uit het geheugen van de pc
lezen. Dat is te meten zonder de game: met een frame-opname en `victory replay --compare --buffers vram`.

### Werkpakketten van fase 2

| ID | Werkpakket | Wie | Hangt af van |
|---|---|---|---|
| **K0** | Wisselbestand vast op 32 tot 48 GB (= B1) | de gebruiker | – |
| **K1** | Eén frame opnemen in de wereld | de gebruiker start, de sessie zet klaar | K0 aanbevolen |
| **K2** | De opname afspelen en meten waar de kaarttijd zit | de sessie, zonder game | K1 |
| **K3** | Titelbuffers naar het kaartgeheugen | runs | K2 |
| **K4** | Ruimte maken op de kaart (= B2) | runs | – |
| **K5** | Wat K2 aanwijst in de shaders | code | K2 |
| **K6** | De pool standaard aan op NVIDIA, en zijn geheugen in de geheugenregel | code | één bevestigende run |

#### K0 — Wisselbestand

Zie B1. Zonder dit is elke run met meer kaartkopieën (K3) een gok: run 4 had nog 1,2 GB commit over.

#### K1 — Eén frame opnemen

- **Waar**: `docs/replay.md` (`VICTORY_RECORD`, `VICTORY_RECORD_AT`, het bestand `go`),
  `crates/victory-gpu/src/replay/record.rs`.
- **Klaarzetten**:
  1. Een map buiten de repo met minstens 15 GB vrij, bijvoorbeeld `C:\victory-capture` (de opname is
     ongeveer 9 GB).
  2. `scripts\play-logged.ps1 -Exe C:\Games\CTA6-CL\game_scarlett_master.exe -More @{VICTORY_RECORD='C:\victory-capture'}`
     (het NVIDIA-profiel zet de pool en de workers al aan).
  3. De gebruiker loopt naar de vaste plek en staat stil; de sessie maakt dan het lege bestand
     `C:\victory-capture\go` aan. De game staat ongeveer 5 seconden stil.
  4. Klaar als het log `frame recorder: the frame is captured` zegt en er `frame.bin` in de map staat.
     Daarna mag de game uit; volgens de README kan de eigen waakhond van de game hem na een opname in de
     wereld beëindigen. De opname is dan al gemaakt.
  5. Lees `notes.txt` in de opname: wat er niet opgenomen kon worden.
- **Let op**: de opname houdt tijdelijk extra geheugen vast (1 GB of meer); doe het na K0.

#### K2 — Afspelen en meten (zonder game)

De sessie mag dit zelf doen: `victory replay` draait geen code van de game. De game moet uit staan.

1. Basis: `target\diag\victory.exe replay C:\victory-capture --loops 5 --timing detailed`: de tijd van
   het frame op de kaart, per lijst, en de duurste pipelines met hun namen.
2. Experimenten, elk met `--compare` (onveranderd en met het experiment om en om):
   - `--buffers vram`: alle buffers in het kaartgeheugen. Grote winst bevestigt het vermoeden.
   - `--buffers vram --only-buffers min=1048576`: alleen buffers van 1 MB en meer; dat is wat K3 kan
     bereiken binnen 8 GB.
   - `--skip-hash-passes`: wat de vergelijkpasses van de laag op de kaart kosten.
   - `--merge-barriers` en `--batch-clamps`: wat barrières en clamps kosten.
   - `--awake` en `--pace 2`: of de kloksnelheid van de kaart meespeelt.
3. Schrijf de uitkomsten als tabel in `out\PROBLEMEN.md` en vul K3 en K5 aan.
- **Klaar als**: bekend is welk deel van de kaarttijd door buffers in het pc-geheugen komt, welk deel
  door de eigen passes van de laag, en welke vijf pipelines het duurst zijn.

#### K3 — Titelbuffers naar het kaartgeheugen

- **Als K2 het bevestigt.** Runs, elk vergeleken met run 4 via `scripts\compare-runs.ps1`:
  1. `VICTORY_CARD_BUFFERS_MIN_MB=1` (zoals op de 24 GB-kaart)
  2. daarbovenop `VICTORY_CARD_BUFFERS_MB=1024`
- **Meten**: ms/frame, kaart bezet, "on the GPU", de snapshots van de processor, kaartgeheugen en texturen
  zonder plek (meer buffers op de kaart betekent minder plek voor texturen; daarom samen met K4).
- **Code, daarna**: een eigen klasse voor kaarten tot 8 GB in `shadow.rs` `default_card_limits_mb`, met de
  waarden die de runs opleveren.

#### K4 — Ruimte maken op de kaart

Zie B2: `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` (render targets waren in run 4 1,4 GB, de reserve is
3 GB), daarna `VICTORY_TEXTURE_ROOM_PERCENT=94`, daarna `VICTORY_LEVELS_ON_DEMAND=1`. Voeg ook D2 toe als
texturen dan nog geen plek hebben.

#### K5 — De duurste shaders

Pas na K2. Wat bekend is over shaders die op NVIDIA meer kosten dan op AMD (**gelezen**, zie sectie 3 in
dit plan): console-programma's voor golven van 64 die hier in twee helften van 32 draaien (met
uitwisseling via groupshared en barrières), de algemene vorm van floats in plaats van de RDNA-vorm, en
constant buffers die gekopieerd worden omdat patch 5 hier niet werkt (F4). Met `victory replay --dump
<naam>` haal je de DXIL van een dure pipeline op, en met `--shaders <map>` en `--compare --shaders-b
<map>` vergelijk je twee vertalingen zonder de game.

#### K6 — De pool standaard aan op NVIDIA

- Na nog één run die de winst van run 4 bevestigt: `VICTORY_SHARED_POOL` standaard aan als de kaart van
  NVIDIA is (of voor alle kaarten, als de gebruiker een AMD-meting heeft), schakelaar `=0` om uit te zetten.
- Voeg de blokken van de pool toe aan de geheugenregel (`copystat.rs`, naast "memory in blocks"), zodat te
  zien is hoeveel geheugen ze vasthouden. In run 4 lag het privégeheugen ongeveer 1 GB hoger dan in run 3;
  niet bekend hoeveel daarvan de pool is.

### Volgorde

K0 → K1 → K2 → (K3 en K4, afhankelijk van K2) → K5 → K6.

## 3. De werkpakketten

### A1 — Runs vergelijken

- **Doel**: één commando dat twee runs naast elkaar zet, zodat elk ander pakket zijn winst kan aantonen.
- **Waar**: nieuw `scripts\compare-runs.ps1`. Verplaats ook `out\meekijker.ps1` naar `scripts\` (`out\`
  is git-ignored).
- **Aanpak**:
  1. Lees `victory.log` van elke run; neem alleen frameregels met 500 draws of meer en `being made 0`.
  2. Optioneel een tijdvenster (`-From 21:18:47 -To 21:20:48`), want de gebruiker meldt wanneer hij
     stilstaat.
  3. Per run: mediaan en p95 van ms/frame; mediaan van preparing, on the GPU, copying back, draws,
     dropped; uit de regels van sectie 0: lijst-aanroepen (aantal, ms), heap-pass, kaart bezet, wachten
     bij present, shared buffers per seconde (verschil van `made so far` gedeeld door de tijd),
     texturen losgelaten per minuut, privégeheugen, commit.
  4. Uitvoer als tabel met het verschil in procenten; verschillen onder 5% grijs of gemarkeerd.
- **Klaar als**: `scripts\compare-runs.ps1 out\runs\2026-11-26_20-52-51 out\runs\2026-11-26_21-07-44
  -From2 21:18:47 -To2 21:20:48` geeft voor run 3 de getallen van de meetbasis in sectie 1.

### A2 — Startscript verbeteren

- **Waar**: `scripts\play-logged.ps1` (nog niet gecommit).
- **Aanpak**:
  1. **Controle vooraf** en een duidelijke waarschuwing (niet stoppen) als: commit-ruimte onder 24 GB,
     vrij RAM onder 16 GB, VRAM in gebruik door andere programma's boven 1 GB (`nvidia-smi
     --query-gpu=memory.used`), wisselbestand kleiner dan 32 GB (`Win32_PageFileUsage`). Noem welke
     programma's het meeste geheugen gebruiken.
  2. **Schakelaar `-Profile <van>,<tot>`** die `VICTORY_PROFILE=<van>,<tot>,2,<run>\profile.txt` zet
     (seconden na de start; zie A3).
  3. **`summary.txt`** apart voor menu en wereld (wereld = 500 draws of meer), met de mediaan van
     ms/frame alleen over frames met `being made 0`.
  4. **Profiel per kaart**: lees de kaart uit (`nvidia-smi` of `Win32_VideoController`) en zet de
     NVIDIA-instellingen die uit B2 en B3 als winst komen.
  5. Optioneel na afloop: `victory warm --used` met dezelfde schakelaars (zie C1 en C2). Dat draait geen
     code van de game.
- **Klaar als**: een proefrun met een nepproces (zoals bij de eerste test van het script, met de
  game-exe vervangen door een PowerShell-proces) alle bestanden goed schrijft.

### A3 — Waarop wachten de threads?

- **Gemeten**: 1635 ms threadtijd voor lijst-aanroepen per frame, processor 28%, kerneltijd ongeveer een
  vijfde van het proces. Wat precies wacht is onbekend.
- **Waar**: `crates/victory-loader/src/profile.rs` (`VICTORY_PROFILE=<van>,<tot>,<ms>,<bestand>`, de
  drukste 28 threads, stacks als `module+rva`); `crates/victory-loader/src/stacks.rs`
  (`VICTORY_STACKS`); `crates/victory-loader/src/crash.rs` (`locate`).
- **Aanpak**:
  1. Zet een run klaar met `-Profile 600,660` (de wereld, na de intro). De gebruiker loopt naar dezelfde
     plek als in run 3 en staat stil.
  2. Maak de stacks leesbaar: kijk eerst of `crash.rs` al namen oplost. Zo niet, schrijf een klein hulpje
     (een `xtask`-commando of PowerShell met `dbghelp`) dat `victory.exe+rva` via
     `target\diag\victory.pdb` en `ntdll`/`nvwgf2umx`/`d3d12` via hun exports naar namen omzet.
  3. Tel per thread-soort (de namen staan in het bestand, bijvoorbeeld `victory-list`) de toppen:
     `NtWaitForSingleObject`, `NtWaitForAlertByThreadId` of `RtlSleepConditionVariable` (wachten op een
     slot), `NtProtectVirtualMemory` (beschermingen), `NtAllocateVirtualMemory` of de driver
     (`nvwgf2umx.dll`, allocaties) en eigen rekenwerk.
  4. Schrijf de top 10 per thread-soort in `out\PROBLEMEN.md` en vul F5 aan.
- **Klaar als**: per thread-soort bekend is waar meer dan de helft van de tijd naartoe gaat.

### B1 — Wisselbestand (de gebruiker doet dit)

- **Gemeten**: commit 41,8 van 41,9 GB tijdens run 3; het wisselbestand is 10 GB en door Windows beheerd.
- **Aanpak**: Instellingen → Systeem → Info → Geavanceerde systeeminstellingen → Prestaties → Geavanceerd
  → Virtueel geheugen: vast 32.768 tot 49.152 MB op C:. Herstarten. Een sessie wijzigt dit niet zelf
  (systeeminstelling).
- **Klaar als**: de commit-limiet in `settings.txt` van de volgende run 64 GB of meer is.
- **Let op**: dit lost de crash-dreiging op, niet de traagheid; vrij RAM blijft 3 GB (zie E1).

### B2 — Kaartgeheugen-instellingen (zonder code)

- **Gemeten (run 3)**: render targets 1,6 GB (889 stuks), maar de laag houdt standaard 3 GB vrij voor
  render targets: `VICTORY_CARD_ROOM_FOR_TARGETS_MB`, standaard 3072
  (`crates/victory-gpu/src/resource.rs`, `targets_room_kept`, rond regel 1805 tot 1835). Dat is ongeveer
  1,5 GB die niemand gebruikt. Daarnaast stoppen texturen bij 90% van het budget
  (`VICTORY_TEXTURE_ROOM_PERCENT`, rond regel 1855). Gevolg: 91.212 texturen losgelaten en 17.344
  opnieuw gemaakt in twintig minuten, en 3511 passes "for lack of room".
- **Aanpak**, elk in een eigen run, met A1 vergeleken met run 3:
  1. `-More @{VICTORY_CARD_ROOM_FOR_TARGETS_MB='1900'}`
  2. daarbovenop `VICTORY_TEXTURE_ROOM_PERCENT='94'`
  3. daarbovenop `VICTORY_LEVELS_ON_DEMAND='1'` (texturen nemen alleen kaartgeheugen voor de niveaus
     die de game vasthoudt; volgens `docs/README-fxceless.md` 2,2 tot 3,0 GB minder; vraagt
     tiled-resources tier 2, de RTX 3070 heeft tier 3; controleer in het log
     `host copies of title textures take the card's memory level by level ... on=true`).
- **Meten**: texturen losgelaten en opnieuw gemaakt per minuut, "passes that made none for lack of room",
  wachtende slots, ms/frame, en of er beeldfouten zijn (de gebruiker kijkt; `frames\`).
- **Klaar als**: de winnende combinatie in A2 (profiel per kaart) staat en de getallen in
  `out\PROBLEMEN.md`.

### B3 — Threadaantallen (na A3)

- **Gelezen**: `VICTORY_THIN_THREADS` (standaard 8, `crates/victory-gpu/src/list/thin.rs` regel 308),
  `VICTORY_PIPELINE_WORKERS` (standaard twee derde van de threads: 10,
  `crates/victory-gpu/src/pipeline/make.rs` `worker_count`), landing met 4 threads (`VICTORY_LAND`).
- **Aanpak**: alleen als A3 laat zien dat threads op elkaar wachten (sloten), proberen met 4 en 6
  lijst-threads; meer threads helpen niet zolang de processor maar 28% gebruikt.
- **Klaar als**: gemeten en de beste waarde in het profiel per kaart.

### C1 — Werkt de pipelinecache van de NVIDIA-driver?

- **Gemeten**: na `victory warm --used` (1846 pipelines, mediaan 407 ms, p90 8,1 s, langste 21,8 s per
  stuk) stonden er in run 3 bij het laden toch ruim 600 in de wachtrij. 928 kwamen uit de eigen
  bibliotheek van de laag (`host-pipelines.bin`). **Onbekend** is of de gewarmde pipelines snel uit de
  drivercache kwamen en de 600 nieuwe waren, of dat de drivercache ze niet versnelde.
- **Gelezen**: `crates/victory-gpu/src/pipeline/known.rs` rond regel 260: "the pipeline library is not
  used: what is made here is the driver's to keep". `warm` vult dus alleen de cache van de driver
  (`%LOCALAPPDATA%\NVIDIA\DXCache`).
- **Aanpak** (zonder game, ongeveer 10 minuten):
  1. Met de schakelaars van een run (`settings.txt` van run 3 als omgeving):
     `target\diag\victory.exe warm --used --again --limit 300` twee keer achter elkaar.
  2. Vergelijk de mediaan en p90 van de tijd per pipeline (laatste regel van de uitvoer).
- **Uitkomst**:
  - Tweede keer veel sneller (mediaan onder 50 ms): de drivercache werkt; de wachtrij in run 3 bestond
    uit nieuwe pipelines. Dan is C2 minder belangrijk en C3 de oplossing.
  - Even traag: de drivercache helpt niet; C2 is nodig.
- **Klaar als**: de uitkomst in `out\PROBLEMEN.md` (punt 16) staat.

### C2 — `victory warm` schrijft in de eigen pipeline-bibliotheek

- **Waarom**: wat uit `host-pipelines.bin` komt is er direct (928 in de eerste minuut van run 3).
- **Waar**: `apps/victory/src/warm.rs` (de ouder start werkprocessen, `start_worker` regel 166, `make`
  regel 230); `crates/victory-gpu/src/pipeline/known.rs` (`make`, rond regel 266);
  `crates/victory-gpu/src/pipeline/library.rs` (`pipeline` regel 518 met `StorePipeline`, `save` regel
  583, `folder`, de bestandsnamen).
- **Probleem**: tien werkprocessen kunnen niet tegelijk in één bibliotheekbestand schrijven.
- **Aanpak (aanbevolen)**: losse bibliotheekbestanden.
  1. Elk werkproces opent een eigen bibliotheek `host-pipelines.warm-<n>.bin` en maakt zijn pipelines
     via `library::pipeline`, zodat `StorePipeline` ze vastlegt; bij het einde opslaan.
  2. De run laadt naast `host-pipelines.bin` alle `host-pipelines.warm-*.bin` als alleen-lezen
     bibliotheken; `library::pipeline` probeert eerst de hoofdbibliotheek, dan de andere.
  3. Bij een andere driver of vertaler: zoals de hoofdbibliotheek. `library.rs` `open` (rond regel 463)
     begint met een lege bibliotheek als de driver het bestand weigert; doe hetzelfde per los bestand, en
     gebruik de vingerafdruk van `known::fingerprint` in de bestandsnaam.
  4. Opruimen: losse bestanden van een andere vingerafdruk weggooien.
- **Alternatief**: na `warm` één samenvoegstap in één proces die elke pipeline uit een los bestand laadt
  en in de hoofdbibliotheek opslaat. Eenvoudiger voor de run, maar een extra stap.
- **Let op de grootte**: in run 3 ongeveer 80 KB per pipeline; alle 83.578 bekende pipelines zou
  ongeveer 6,7 GB worden. Houd het bij `--used`.
- **Meten**: in de run na `warm`: `host pipeline library saved ... loaded=<n>` en "being made" bij het
  laden van de wereld (run 3: ruim 600).
- **Klaar als**: bij het laden van de wereld minder dan 50 pipelines in de wachtrij staan en er binnen
  30 seconden geen draws meer wegvallen door ontbrekende pipelines.

### C3 — Meer workers voor trage pipelines als er niets wacht

- **Gemeten**: 718 trage pipelines (meer dan 1 s, gemiddeld 5 s) in `slow-pipelines.txt`; de wachtrij
  van run 3 was pas na ongeveer 7 minuten leeg.
- **Gelezen**: `crates/victory-gpu/src/pipeline/make.rs` rond regel 506 tot 523: trage pipelines waar nog
  geen draw om vroeg krijgen een kwart van de workers (`slow_limit`, hier 2 van de 10).
- **Gebouwd (eerste stap)**: `VICTORY_PIPELINE_SLOW_WORKERS=<n>` zet het aantal in plaats van een kwart
  (trage pipelines worden toch alleen genomen als er geen draw wacht). Eerst meten met 5 van de 10.
- **Daarna eventueel**: als de wachtrij `requested` (pipelines waar een draw op wacht) leeg is, alle
  workers aan trage pipelines; zodra er een draw wacht, terug naar een kwart (een nieuwe schakelaar).
- **Meten**: tijd van het laden van de wereld tot `being made 0`; ms/frame in die periode.
- **Klaar als**: de wachtrij merkbaar sneller leeg is zonder dat frames trager worden.

### D1 — Reserves van het kaartgeheugen voor kaarten tot 8 GB

- **Na B2**: maak de winnende instellingen standaard voor kleine kaarten.
- **Waar**: `crates/victory-gpu/src/resource.rs` (`targets_room_kept`, `room_percent`,
  `texture_floor_bytes`); `crates/victory-gpu/src/shadow.rs` (`default_card_limits_mb` rond regel 179:
  8 GB valt nu in dezelfde klasse als 12 GB).
- **Aanpak**: laat de reserve voor render targets meegroeien met wat er echt aan render targets is
  (bijvoorbeeld de hoogste stand die tot nu toe gezien is plus 20%), in plaats van een vast getal van
  3072 MB; houd de schakelaar als bovengrens.
- **Klaar als**: zonder schakelaars dezelfde winst als B2 en de bestaande tests groen.

### D2 — Grootste textuurniveau overslaan op kleine kaarten

- **Gemeten**: 76.621 texturen zonder plek (25 GB aan game-geheugen); de kaart is te klein voor alles.
- **Gelezen**: de laag kan een host-kopie al vanaf een later niveau maken ("textures from the first level
  viewed", `VICTORY_HELD_LEVELS`, `crates/victory-gpu/src/texture.rs` `upload_from` rond regel 728 en
  `resource.rs` `first_mip` rond regel 1259).
- **Aanpak**: een nieuwe schakelaar (een naam als "texture skip levels") met waarde `n`: bij texturen boven een drempel (bijvoorbeeld
  4 MB) het eerste niveau van de host-kopie `n` hoger leggen; views beginnen bij dat niveau. Eén niveau
  scheelt driekwart van de bytes van zo'n textuur.
- **Risico**: zachter beeld; de gebruiker beoordeelt `frames\`.
- **Klaar als**: geen wachtende texturen meer en het beeld acceptabel.

### E1 — Geheugenbeleid voor 32 GB

- **Gemeten**: 3,2 GB RAM vrij; 1898 windows (8,6 GB) losgelaten in twintig minuten en weer gemaakt.
- **Gelezen**: `crates/victory-gpu/src/host.rs` `ram_idle_for` (rond regel 407): met minder dan 4 GB vrij
  laat de laag windows na 5 s zonder gebruik los (10 s normaal, 300 s bij 12 GB of meer vrij).
  `ram_band` (rond regel 442) zou op deze pc altijd "High" geven (werkgeheugen meer dan de helft van het
  RAM), maar wordt alleen gebruikt met `VICTORY_WINDOW_BUDGET_MB`.
- **Aanpak**:
  1. Eerst meten hoeveel de windows-kringloop kost: hoeveel windows per minuut worden losgelaten en
     opnieuw gemaakt (voeg die teller toe als hij er niet is), en de tijd van het opnieuw kopiëren.
  2. Proberen: `VICTORY_WINDOW_KB` lager (de windows liggen deels dubbel: 3168 MB over 2764 MB
     game-geheugen); de reservebuffers van de lijsten eerder teruggeven (176 van de 262 MB ongebruikt).
  3. Pas daarna het beleid aanpassen, bijvoorbeeld langer vasthouden zolang de commit-ruimte groot is
     (na B1) in plaats van alleen naar vrij RAM te kijken.
- **Klaar als**: minder losgelaten en opnieuw gemaakt zonder dat het privégeheugen stijgt.

### F1 — Kleine GPU-buffers uit een pool

- **Gemeten**: de teller `shared buffers made` liep in run 3 op tot ruim 1.000.000; stilstaand ongeveer
  1400 per seconde (350 tot 560 per frame), gemiddeld ongeveer 1,5 KB. Tegelijk ongeveer een vijfde van
  de processortijd van het proces in de kernel en 6600 paginafouten per seconde.
- **Gelezen**: `crates/victory-gpu/src/host.rs` `shared_buffer` (rond regel 10109) maakt elke keer een
  eigen `CreateCommittedResource` (custom heap, write-back, L0), maakt hem resident en mapt hem. Een
  committed resource neemt minstens 64 KB, ook voor 1,5 KB. De grootste aanroeper is waarschijnlijk de
  host-kopie van titelbuffers in `crates/victory-gpu/src/shadow.rs` (rond regel 5270); verder
  `shadow.rs` rond 375, 492 en 5491. Voor texturen bestaat al een pool: `crates/victory-gpu/src/pool.rs`
  (op AMD: 310 µs per allocatie tegen 6 µs uit een blok).
- **Vermoeden**: deze allocaties (en het loslaten) kosten per stuk tientallen tot honderden µs in de
  driver en de kernel, en houden daarbij sloten vast waar andere threads op wachten.
- **Aanpak**:
  1. Meet eerst wat één `shared_buffer` kost op deze kaart (een test naast de bestaande tests in
     `host.rs` die 1000 buffers van 1,5 KB maakt en loslaat, met tijd per stuk).
  2. Tel per aanroeper hoeveel er per seconde gemaakt worden (een teller per plek, in de geheugenregel).
  3. Bouw een pool voor kleine shared buffers (bijvoorbeeld tot 64 KB): blokken van 16 tot 64 MB als
     `ID3D12Heap` (custom, write-back, L0) met `CreatePlacedResource`, in maatklassen, met een vrije lijst;
     of, als de aanroepers het toelaten, één groot buffer met offsets. Placed resources houden elk hun
     eigen object, dus barrières en views blijven zoals ze zijn. Volg de opzet van `pool.rs`.
  4. Schakelaar `VICTORY_SHARED_POOL=1`, eerst uit.
- **Meten**: shared buffers per seconde, kerneltijd van het proces (`Get-Process victory`:
  `PrivilegedProcessorTime`), paginafouten per seconde, lijst-aanroepen in ms, ms/frame.
- **Klaar als**: de kerneltijd duidelijk daalt en ms/frame minstens 5% beter is, of gemeten is dat het
  niet helpt (dan in `docs/findings.md` onder "Measured and not worth it").

### F2 — Patch 2: de gemiste schrijvers

- **Gemeten (run 3, tot ongeveer 21:25)**: 297.983 view-records die geen gepatchte plek meldde. De
  schrijvers volgens de laag:

  | Schrijver | Aantal | Wat het waarschijnlijk is |
  |---|---|---|
  | `title+0x18849c` | 85.392 | een andere functie van de game die records schrijft |
  | `0x7fffcfeac26f` (niet van de game) | 84.538 | vermoedelijk `memcpy` in een runtime-DLL (`vcruntime140.dll`), aangeroepen door iets anders dan de import van de game |
  | `title+0x4e9b4e2` | 31.511 | een andere functie van de game |
  | `0x7ffef9e80000` (niet van de game) | 26.032 | precies op 64 KB uitgelijnd: vermoedelijk het begin van een stub-pagina van de laag zelf |
  | `0x7fffcfeac2ca` (niet van de game) | 14.337 | zie de tweede regel |
  | `title+0x4d9f25f` | 13.451 | binnen de tabelvuller `+0x4d9efd0`, voorbij de drie gepatchte lussen: vermoedelijk een vierde opslag |

- **Gelezen**: `crates/victory-loader/src/descriptor_sites.rs` (de zes plekken, met bytevensters);
  `crates/victory-gpu/src/port_descriptors.rs` (`import` voor `memcpy`/`memmove` rond regel 344 alleen
  voor de import van de game; `faulted` rond 214; de terugval en de waarschuwing rond 300 tot 331).
- **Aanpak**:
  1. Laat de waarschuwing en de tellers de module noemen bij adressen buiten de game (`crash.rs`
     `locate` geeft `module+rva`).
  2. Disassembleer de plekken in de game: `dumpbin /disasm /range:<start>,<eind>
     C:\Games\CTA6-CL\game_scarlett_master.exe` rond `0x18849c`, `0x4e9b4e2` en `0x4d9f25f` (lokaal; niets
     daarvan committen dan wat de asset-policy toestaat).
  3. Een opslag met dezelfde vorm als de zes: toevoegen aan `SITES` met een bytecontrole. Een andere vorm:
     een nieuwe stub-soort, of de functie als geheel laten melden welke slots hij schreef.
  4. `memcpy` van een runtime-DLL: nagaan wie hem aanroept (stack op het moment van de fout) en de hook
     uitbreiden naar die import (de binding van DLL-imports in de loader).
  5. Als `0x7ffef9e80000` een stub van de laag is: dan is het een wedloop tussen opslag en markering, geen
     gemiste schrijver; laat de terugval de markering na het lezen nog eens controleren.
- **Uitkomst disassembleren (2026-11-26, 22:00)**: de schrijvers in de tabel zijn niet betrouwbaar. De laag
  noemt de laatste schrijffout in hetzelfde blok van 64 KB, niet wie het record schreef.
  - `+0x4d9f25f` ligt in een functie (`+0x4d9f200`) die bij de frame-allocator `n` bytes reserveert
    (`+0x4d9f3e0`), er gegevens in kopieert (128 bytes met vier `vmovups`, andere groottes via de eigen
    `memcpy` van de game op `+0x5f40560`, geen import) en daar dan via device-methode `0x230`
    (`descriptor::create_placed_srv`) een raw buffer-view van maakt (formaat `0x27`, flag RAW). Dat zijn
    buffergegevens in het geheugen van de heap, geen descriptor-records van de tabellen.
  - `+0x18849c` en `+0x4e9b4e2` schrijven knooppunten van de allocator (een vrije lijst), geen records.
  - Gevolg: de zes patches missen waarschijnlijk minder dan het getal zegt. Zulke gegevens die op een
    view-record lijken, maakt de terugval toch als view ("made now").
- **Nieuwe aanpak**:
  1. Eerst zeker weten wat er gemist wordt: bij een gemist record ook kijken of de plek binnen een stuk ligt
     dat de game via `create_placed_srv` als buffer heeft uitgegeven (die adressen kent de laag). Zo ja: het
     zijn gegevens, tel ze apart en sla het maken over.
  2. Als daarna nog echte gemiste records overblijven: een fout-handler die bij de eerste schrijffout op
     een slot de instructie bewaart (niet per blok van 64 KB), en die plekken dan disassembleren.
- **Meten**: "view records no store told of" per frame (run 3: 262), de tijd van de terugval ("9.01 ms
  sorting out"), de heap-pass.
- **Klaar als**: minder dan 10% van de huidige gemiste records over is.

### F3 — De heap-pass

- **Gemeten**: 52 ms per frame (mediaan, stilstaand), tijdens de intro tot 121 ms, waarvan tot 115 ms
  gewacht bij het sluiten van de lijsten.
- **Gelezen**: `crates/victory-gpu/src/host/aside.rs` (de pass over de buffer-views van de heap, op een
  eigen thread naast het opnemen); de regel wordt geschreven in `host.rs` rond regel 7910; het werk zelf
  zit in `crates/victory-gpu/src/draw.rs`.
- **Aanpak**: na F2 eerst opnieuw meten. Daarna: de pass alleen laten kijken naar slots die sinds de
  vorige keer gemarkeerd zijn (patch 2 levert die lijst), of de pass verdelen over meerdere threads.
- **Klaar als**: de heap-pass onder 10 ms per frame en "waited for at the lists' close" bijna nul.

### F4 — Patch 5 op een heap van 1.000.000

- **Gemeten**: patch 5 (`VICTORY_PORT_CBV`) doet hier niets: 0 constant buffers in place, 9780 per frame
  "not on 16 bytes" en 1100 "not in place" gekopieerd; `raw_twins=false`.
- **Gelezen**: `crates/victory-gpu/src/descriptor/host.rs` rond regel 1520 tot 1606: raw twins vragen een
  heap van 2^22; NVIDIA neemt er 1.000.000 (`PORTABLE_VIEWS`). De game heeft 1.245.184 slots; er passen
  er 737.855 (1.000.000 min de nul-slot min 2^18 dynamische). In run 3 verscheen de waarschuwing
  `title slot past the host heap` niet, dus geen enkele draw gebruikte een slot daarboven.
- **Aanpak**:
  1. Zoek de echte grens van NVIDIA: `CreateDescriptorHeap` met een binaire zoektocht tussen 1.000.000 en
     2^21 (in `probe_view_limit`).
  2. Ontwerp twins voor alleen de slots met een constant buffer: een compact gebied achter de dynamische
     slots plus een kleine tabel van slot naar twin, die de vertaalde shader leest. Dat raakt de vertaler
     (`crates/victory-shader/src/emit/lower.rs` `constants_raw` rond regel 7400 en `shader.rs` rond 191 tot
     215), dus regel 6 uit sectie 0 geldt.
  3. Tot dat werkt: meten of `VICTORY_PORT_CBV` uit op NVIDIA iets uitmaakt. Kost een koude cache, dus
     samen met een ander pakket dat de vertaling verandert (G1).
- **Klaar als**: "read by the card in place" groter dan nul en de kopieën per frame fors lager.

### F5 — Wat het profiel verder aanwijst

Na A3 invullen. Kandidaten die al bekend zijn: het omzetten van geheugenbescherming (12,8 ms per frame,
"changing protections"), de 6600 paginafouten per seconde van de schrijfbewaking (`VICTORY_PORT_GUARD`),
de 8910 tabellen per frame die opnieuw gemaakt worden, en de 174 ms die de game bij het presenteren
wacht.

### G1 — De drie compute-shaders voor golven van 64

- **Gemeten**: `17af85f170e66f30`, `477b52e73ddeb6f2` en `8b437ab61d8008fe`: "a lane mask exchanged where
  not every lane runs is not supported"; elk valt één keer per frame weg.
- **Gelezen**: `crates/victory-shader/src/emit/lower.rs` rond regel 4085 tot 4105: op een kaart met golven
  van 32 (NVIDIA) wordt een console-golf van 64 in twee helften gedraaid; een ballot die tussen de helften
  uitgewisseld moet worden waar niet elke lane meedoet, wordt geweigerd. `crates/victory-shader/src/emit/mod.rs`
  rond regel 495 tot 510: de noodvorm met lokale golven (`VICTORY_WAVE_LOCAL`, standaard aan) wordt
  geprobeerd en lukt hier kennelijk ook niet.
- **Aanpak**:
  1. Zoek de shaders op: `victory translate C:\Games\CTA6-CL\shaders.rpf --list` met
     `VICTORY_EMIT_DUMP=<map buiten de repo>`; welke vorm faalt waar, en waarom faalt de lokale vorm.
  2. Zoek uit welke pass het is: een frame-opname (`VICTORY_RECORD`, `docs/replay.md`) en
     `victory replay --timing detailed` noemt pipelines bij naam; of de `first bind`-regels in het log.
  3. Opties, in volgorde van risico: (a) als de ballot alleen geteld wordt of als eerste bit gebruikt
     wordt, de lokale vorm toestaan; (b) de uitwisseling via groupshared en een barrière doen voor alle
     threads van de groep, met de lanes die niet meedoen als "niet actief" in de bits; (c) als laatste:
     het programma als één golf van 32 met dubbele lussen.
  4. Een test toevoegen naast `crates/victory-shader/src/emit/wave64_tests.rs`.
- **Klaar als**: de drie vertalen, de tests groen zijn en het beeld op die plek niet slechter is.

### G2 — De zeven geweigerde compute-pipelines

- **Gemeten**: `host pipeline refused error=The parameter is incorrect. (0x80070057)` voor
  `02384a60fda6f2d0`, `2da4beb386509b77`, `369cbe906ea72764`, `5dc3b25986622949`, `6b82bc7d22016cb5`,
  `6f225b641c5b0708`, `926c46bab3b86bd6`.
- **Gelezen**: `crates/victory-gpu/src/pipeline/host.rs` rond regel 621 tot 633.
- **Aanpak**:
  1. `victory translate C:\Games\CTA6-CL\shaders.rpf --validate --pipelines --list` met
     `VICTORY_D3D12_DEBUG=1`: het debug layer van D3D12 zegt waarom.
  2. Waarschijnlijke oorzaken op NVIDIA: een `WaveSize(64)`-attribuut (`lower.rs` rond regel 1844 zegt
     dat NVIDIA dat weigert), meer dan 32 KB groupshared (de console heeft 64 KB LDS), of een
     root-signature die niet past.
  3. Per oorzaak een vorm die NVIDIA wel neemt; LDS boven 32 KB is het moeilijkst.
- **Klaar als**: elk van de zeven een pipeline heeft, of een vastgelegde reden met een vervolgplan.

### G3 — Device-methodes `0x1c8` en `0x218`

- **Gemeten**: in run 3 ten minste 16.384 aanroepen van `0x1c8` en 2048 van `0x218`; elk keer "the title
  goes without this pipeline". Dit geldt op elke kaart, niet alleen op NVIDIA.
- **Gelezen**: `crates/victory-gpu/src/device.rs` rond regel 349 tot 400 (`unknown_pipeline`), in de
  tabel op regel 452 en 455. De game roept ze aan vanaf `title+0x2477578` en `title+0x24800d5` met
  `(this, description, interface id, out)` en vraagt om een `ID3D12PipelineState`. De eerste aanroepen
  loggen de woorden van de beschrijving.
- **Aanpak**: de beschrijving ontleden (de gelogde woorden in `victory.log`, de aanroepende code met
  `dumpbin /disasm`), vergelijken met wat bekend is van D3D12 op Xbox (pipeline-state-streams,
  `CreatePipelineState` met subobjecten); de methode schrijven met de bestaande pipeline-paden
  (`pipeline::create_compute_x`, de mesh-pipelines). Overleg eerst met de gebruiker: groot, en mogelijk al
  in upstream VIctory opgelost (zie `docs/findings.md`, "The other repositories").
- **Klaar als**: de aanroepen een pipeline opleveren en de waarschuwing verdwijnt.

### G4 — Kleine correctheidsmeldingen

| Melding (run 3) | Aantal | Waar | Wat te doen |
|---|---|---|---|
| `placed unordered texture view not mirrored (null: writes through it are lost)` | 15 | `crates/victory-gpu/src/descriptor/host.rs` | Welke textuur, en waarom geen spiegel |
| `a texture copied back could not be tiled e=Unsupported` | 1 | `crates/victory-gpu/src/texback.rs` rond regel 234 | Welk formaat; de detiler (`victory-formats`) uitbreiden |
| `a texture picked by index changed after its upload with nothing to tell of it` | 200 | `crates/victory-gpu/src/draw.rs` | Welke schrijver dit mist |
| `unordered buffer view not on an element of its host copy` en `buffer view not on an element` | 2 | `descriptor/host.rs` | Laag |
| `a GPU address above 40 bits` | 1 | `resource.rs` | Laag |

### H1 — PS4- en PS5-controller rechtstreeks

- **Waarom**: de laag leest alleen XInput (`crates/victory-hle/src/modules/gameinput.rs` rond regel 1189);
  nu is "DS4Windows Nexus" van een onbekende uitgever nodig.
- **Aanpak**: de DualShock 4 (`VID_054C`, `PID_05C4`/`09CC`) en DualSense (`PID_0CE6`) als HID lezen
  (`hidapi` of `Windows.Gaming.Input`), naar de pad-staat van de game vertalen, en alleen gebruiken als er
  geen XInput-pad is.
- **Klaar als**: de controller zonder extra programma werkt (de gebruiker test).

---

## 4. Wat van de gebruiker nodig is

- **De game starten** bij elke run, met het commando dat de sessie klaarzet, en melden wanneer je
  stilstaat. Gebruik steeds dezelfde plek (de eerste plek na de intro, zoals in run 3).
- **B1**: het wisselbestand groter zetten.
- **Beeld beoordelen** bij B2, D2 en G1.
- **Toestemming** voordat iets gecommit of gepusht wordt.

## 5. Eerste drie stappen

1. **A1 en A2**: vergelijken en de controle vooraf. Klein, en elk volgend pakket heeft ze nodig.
2. **B1, dan B2 stap 1**: wisselbestand, en een run met `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`.
3. **C1, dan A3**: tien minuten zonder game om de drivercache te testen, en een profiel-run die laat zien
   waarop de threads wachten. Daarna F1.
