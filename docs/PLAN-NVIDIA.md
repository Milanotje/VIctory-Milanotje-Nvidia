# Plan: VIctory op NVIDIA (RTX 3070, 8 GB) — werkpakketten

Bijgewerkt op 2026-11-26 na vijf runs en een frame-opname. Elk werkpakket (WP) is zo geschreven dat een
nieuwe Claude Opus-sessie het zelfstandig kan uitvoeren: doel, wat er gemeten is, waar het in de code zit,
de aanpak, hoe je het meet en wanneer het klaar is. Sectie 2 zegt per pakket hoe het ervoor staat.

De pc: Ryzen 7 5800X (8 cores, 16 threads), 32 GB RAM, wisselbestand 32 tot 48 GB, GeForce RTX 3070 8 GB
(driver 621.40), 1080p, Windows 11. De fork is ontwikkeld op een i9-12900K met 64 GB en een Radeon
RX 7900 XTX (24 GB).

Bij elk feit staat of het **gemeten** is (in een run hier), **gelezen** (in de code) of een **vermoeden**.
Ruwe gegevens: `out\runs\<tijdstip>\`. Losse bevindingen per run: `out\PROBLEMEN.md` (git-ignored, alleen
lokaal).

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
   (uitvoer `target\diag\victory.exe`, ongeveer 1 minuut). Niet bouwen of zwaar rekenen terwijl de
   gebruiker meet of terwijl `victory replay` loopt: dat verandert de tijden.
3. **Testen vóór elke commit**: `cargo test --workspace` (heeft geen gamebestanden nodig; de test
   `xtask switches::documented_switches_are_read` faalt als een document een `VICTORY_...`-schakelaar
   noemt die de code niet leest) en `cargo xtask policy` (de asset-policy, `docs/asset-policy.md`).
   **Niets van de game wordt ooit gecommit**; korte bytepatronen zoals in
   `crates/victory-loader/src/descriptor_sites.rs` alleen als `docs/asset-policy.md` dat toestaat.
4. **Eén wijziging per run**, dezelfde plek in het spel (de eerste plek na de intro), twee minuten
   stilstaan. Vergelijk met `scripts\compare-runs.ps1`. Verschillen onder ongeveer 5% tellen niet.
5. **Nieuw gedrag achter een schakelaar** `VICTORY_...`, eerst standaard uit, met een commentaar waar hij
   gelezen wordt (de conventie van deze repo). Laat een run winst zien: zet hem in het NVIDIA-profiel van
   `scripts\play-logged.ps1`; na een tweede bevestigende run standaard aan in de code.
6. **Schakelaars die de vertaling van shaders veranderen** moeten in de sleutel van de shadercache
   (`crates/victory-gpu/src/shader_cache.rs`, rond regel 86 tot 150). Zo'n wijziging maakt de shadercache
   én de pipeline-bibliotheek koud (de namen in de bibliotheek bevatten de shaderbytes). Kosten daarna:
   `victory shaders` (ongeveer 2,5 minuut) en een run van een kwartier om pipelines te maken. Bundel zulke
   wijzigingen.
7. **Git**: de gebruiker werkt op de branch `a-publier`; maak geen nieuwe branch tenzij gevraagd. Naam en
   e-mail zijn voor deze repo ingesteld. Een commit per werkpakket, met de meting in het bericht; commit en
   push alleen als de gebruiker dat vraagt. Op Windows PowerShell werkt `git commit -F -` niet: schrijf het
   bericht naar een bestand en gebruik `-F <bestand>`.
8. Caches staan in `%LOCALAPPDATA%\victory\cache\` (`shaders`, `pipelines`, `images`); de config in
   `victory.toml` (git-ignored, wijst naar `C:\Games\CTA6-CL`). De frame-opname staat in
   `C:\victory-capture\capture-1`.

### Zo start de gebruiker een run

```powershell
scripts\play-logged.ps1 -Exe C:\Games\CTA6-CL\game_scarlett_master.exe
```

Het NVIDIA-profiel in het script zet aan wat gemeten winst gaf (nu `VICTORY_SHARED_POOL=1` en
`VICTORY_PIPELINE_SLOW_WORKERS=5`). Extra schakelaars met `-More @{NAAM='waarde'}`; `-NoCardProfile` zet
het profiel uit; `-Profile <van>,<tot>` zet de profiler aan (seconden na de start). Het script waarschuwt
vooraf als geheugen of kaartgeheugen krap is.

### Zo lees je een run

Elke run schrijft `out\runs\<tijdstip>\` met `victory.log`, `stats.csv`, `settings.txt`, `summary.txt`,
`world.txt` (alleen de wereldframes) en `frames\`. Vergelijken:

```powershell
scripts\compare-runs.ps1 out\runs\<run a> out\runs\<run b> -From1 <hh:mm:ss> -To1 <hh:mm:ss> -From2 <hh:mm:ss> -To2 <hh:mm:ss>
```

Een wereldframe is een frameregel met 500 draws of meer en `being made 0`. De belangrijkste logregels
(elke ongeveer 5 seconden):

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
| Rij van texturen | `textures picked by index, the queue: <n> slots, <d> of them due (the oldest written <f> frames ago), <w> waiting for their memory` |
| Wachten op geheugen | `new memory waited for ...` en `new card memory waited for until it is mapped ...` |
| Wat wegvalt | `dropped <n>/frame without a host pipeline: <reden>`; "a stage of the ray-tracing structure builder, which is off" is bewust en geen fout |

---

## 1. Waar we staan

### De runs

| Run | Start | Wat anders | Wereld, stilstaand | Opmerking |
|---|---|---|---|---|
| 1 | 20:37 | – | niet geladen | menu's 30 fps |
| 2 | 20:52 | – | zwart, 0,6 tot 3,5 fps | ruim 1300 pipelines in de wachtrij |
| 3 | 21:07 | `victory warm --used` vooraf | **249 ms (4,0 fps)**, p95 297 | meetbasis; commit 41,8 van 41,9 GB |
| 4 | 21:54 | `VICTORY_SHARED_POOL=1`, `VICTORY_PIPELINE_SLOW_WORKERS=5` | **211 ms (4,7 fps)**, p95 237 | kaart 94% bezet |
| 5 | 22:12 | na herstart, wisselbestand 32 tot 48 GB; frame-opname | 166 tot 191 ms (5,2 tot 5,9 fps) volgens de frameregels | opname `C:\victory-capture\capture-1` |
| 6 | 22:26 | (per ongeluk als run 5) | 170 ms (5,9 fps), p95 181 | bevestigt run 5 |
| 7 | 22:33 | `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` | 165 ms (6,1 fps), p95 188 | geen passes zonder ruimte meer |
| 8 | 22:41 | `VICTORY_CARD_BUFFERS_MIN_MB=1` | **100 ms (10,0 fps), p95 102** | kaart 110 naar 56 ms per frame; kaartgeheugen 7,9 GB, boven het budget |
| 9 | 22:50 | `VICTORY_LEVELS_ON_DEMAND=1` | 2 tot 3 fps | **slechter**: kaartgeheugen 8,7 GB bij een budget van 6,9 GB, texturen ontbreken; niet gebruiken |
| 10 | 22:56 | `VICTORY_TEXTURE_ROOM_PERCENT=80` | 100 ms | texturen wachten, kamer en personages zwart; niet gebruiken |
| 11 | 23:03 | `VICTORY_TEXTURE_MAX=512` | **97 ms (10,3 fps), p95 104** | texturen laden, geen losgelaten texturen, kaart 7,5 GB; in het profiel |

Ter vergelijking: op de RX 7900 XTX met de i9-12900K haalt de fork ongeveer 45 ms (22 fps).

### Wat er nu bekend is

- **Pipelines zijn geen probleem meer** zodra ze één keer gemaakt zijn: in run 5 kwamen er 2755 van de
  2805 uit de eigen bibliotheek van de laag en hoefde er geen enkele gemaakt te worden. Nieuwe scènes vragen
  nieuwe pipelines; daar helpen `VICTORY_PIPELINE_SLOW_WORKERS` en de drivercache (C1).
- **Het wachten aan de processorkant is grotendeels weg** door de pool voor kleine buffers (F1): de laag
  wachtte in run 3 per seconde 250 ms op residency en 139 ms op mapping.
- **De kaart is nu de rem**: 94% bezet, ongeveer 112 tot 130 ms per frame (op de 24 GB-kaart ongeveer
  36 ms). Vermoeden: shaders die buffers van de game over PCIe uit het geheugen van de pc lezen, omdat de
  laag op kaarten tot 12 GB alleen buffers vanaf 16 MB in het kaartgeheugen zet (K2 meet dit).
- **Het zwarte en trage begin** komt door de rij texturen: anderhalve minuut na de start ruim 26.000, de
  oudste 71 frames oud. De kaart zit vol (texturen wachten op ruimte) en bij 0,5 tot 4 fps gaan er weinig
  frames per seconde voorbij (T1, K4).
- **Geheugen**: met het grotere wisselbestand is de commit-limiet 63,9 GB; de game gebruikt ongeveer 23 GB.
  Vrij RAM blijft rond 3 GB (E1).

### Wat blijvend ontbreekt in beeld (gemeten in run 3 tot 5)

| Wat | Aantal | WP |
|---|---|---|
| Compute-shaders die niet vertalen (golven van 32) | 3: `17af85f170e66f30`, `477b52e73ddeb6f2`, `8b437ab61d8008fe` | G1 |
| Compute-pipelines die de driver weigert (`E_INVALIDARG`) | 7: `02384a60fda6f2d0`, `2da4beb386509b77`, `369cbe906ea72764`, `5dc3b25986622949`, `6b82bc7d22016cb5`, `6f225b641c5b0708`, `926c46bab3b86bd6` | G2 |
| Pipelines via device-methodes `0x1c8` en `0x218` die niet bestaan | ten minste 16.384 en 2048 aanroepen | G3 |
| De bouwer van de ray-tracing-structuren (staat uit) | 260 tot 3600 draws per frame | geen; zo bedoeld |

---

## 2. Overzicht, stand en volgorde

| ID | Werkpakket | Stand | Hangt af van |
|---|---|---|---|
| **A1** | Runs vergelijken (`scripts\compare-runs.ps1`) | **klaar** | – |
| **A2** | Startscript: controle vooraf, profiler, wereld apart, NVIDIA-profiel | **klaar** | – |
| **A3** | Profiel-run: waarop wachten de threads | open; minder dringend sinds F1 | – |
| **B1 / K0** | Wisselbestand groter | **klaar**: 32 tot 48 GB, commit-limiet 63,9 GB | – |
| **B2 / K4** | Ruimte op de kaart (instellingen) | stap 1 **klaar** (run 7): `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900` haalt de passes zonder ruimte van 701 per minuut naar 0, framerate gelijk; in het NVIDIA-profiel. Stap 2 en 3 open | – |
| **B3** | Threadaantallen | open | A3 |
| **C1** | Werkt de drivercache? | **klaar**: ja, 62 s naar 2 s voor 300 pipelines | – |
| **C2** | `victory warm` in de eigen bibliotheek | lage prioriteit (C1) | – |
| **C3** | Meer workers voor trage pipelines | **gebouwd** (`VICTORY_PIPELINE_SLOW_WORKERS`), in het NVIDIA-profiel | – |
| **D1** | Reserves van het kaartgeheugen voor 8 GB, als standaard | open | K4 |
| **D2** | Grootste textuurniveau overslaan | **klaar** met de bestaande schakelaar: `VICTORY_TEXTURE_MAX=512` (run 11: 97 ms, geen losgelaten texturen); in het NVIDIA-profiel | – |
| **E1** | Geheugenbeleid voor 32 GB | open | – |
| **F1** | Kleine GPU-buffers uit een pool | **klaar**: run 4 −15% (249 naar 211 ms), in het NVIDIA-profiel | – |
| **F2** | Patch 2: gemiste schrijvers | **onderzocht**: de meeste zijn geen gemiste descriptor-schrijvers; nieuwe aanpak | – |
| **F3** | De heap-pass | deels: 52 naar 29 ms door F1 | F2 |
| **F4** | Patch 5 op een heap van 1.000.000 | open, groot | – |
| **F5** | Wat het profiel aanwijst | open | A3 |
| **G1** | De drie shaders voor golven van 64 | open | – |
| **G2** | De zeven geweigerde pipelines | open | – |
| **G3** | Device-methodes `0x1c8` en `0x218` | open, groot | – |
| **G4** | Kleine correctheidsmeldingen | open | – |
| **H1** | PS4- en PS5-controller rechtstreeks | open | – |
| **K1** | Eén frame opnemen | **klaar**: `C:\victory-capture\capture-1` | – |
| **K2** | De opname afspelen en meten | **vastgelopen**: de kaart hing twee keer; diagnose nodig | K1 |
| **K3** | Buffers van de game naar het kaartgeheugen | stap 1 **klaar** (run 8): `VICTORY_CARD_BUFFERS_MIN_MB=1` geeft **165 naar 100 ms** per frame (10 fps), de kaart 110 naar 56 ms; in het NVIDIA-profiel. Kaart weer vol: texturen worden losgelaten. Stap 2 (`VICTORY_CARD_BUFFERS_MB`) en de code (klasse voor 8 GB) open | – |
| **K5** | De duurste shaders | open | K2 |
| **K6** | De pool standaard aan, en in de geheugenregel | open | één bevestigende run |
| **T1** | Het zwarte begin: de rij texturen tijdens het laden | **nieuw**, open | K4 |
| **V1** | Zwart glas en zwarte schermen: shader-schrijfacties naar texturen die de game zelf plaatste gaan verloren | **nieuw**, open; beeldfout die de gebruiker ziet | – |

**Volgorde vanaf nu**: K4 stap 1 (een run) → K2-diagnose (met toestemming) → K3 (met runs als afspelen
niet lukt) → T1 → K6 → K5 → G2 → G1 → F2 (nieuwe aanpak) → D1 → E1 → A3 → de rest. Reden: de kaart is de
rem, en het zwarte begin is wat de gebruiker het meest ziet.

---

## 2b. Fase 2: de kaart is de rem

### Wat er bekend is (gemeten in run 4 en 5, tenzij anders vermeld)

| Feit | Waarom het ertoe doet |
|---|---|
| Kaartgeheugen: 6,3 GB van een budget van 7,0 GB in gebruik; tienduizenden texturen zonder plek; 3763 passes zonder ruimte (run 4) | De kaart zit vol; texturen wachten en worden heen en weer gezet |
| **7,8 GB "gedeeld" geheugen in gebruik**: geheugen van de pc dat de kaart leest | Wat daar ligt leest de kaart over PCIe, vele malen trager dan uit zijn eigen geheugen |
| Buffers van de game gaan pas naar het kaartgeheugen vanaf 16 MB, tot samen 512 MB (`card buffer limits ... card_buffers_min_kb=16384 card_buffers_max_mb=512`; **gelezen**: `shadow.rs` `default_card_limits_mb`, de klasse voor kaarten tot 12 GB). Op de 24 GB-kaart: vanaf 1 MB, tot ongeveer 6 GB | Op deze kaart leest de kaart bijna alle buffers van de game over PCIe |
| Per frame 239 MB aan buffers van de game op de processor vergeleken, waarvan 207 MB in kopieën van 1 MB of meer; het log zegt zelf `VICTORY_CARD_BUFFERS_MIN_MB=1 would have the card look there` | Processortijd (21 ms "snapshots") die de kaart zou kunnen doen |
| Render targets: 1,4 tot 1,6 GB; de reserve ervoor is 3 GB (`VICTORY_CARD_ROOM_FOR_TARGETS_MB`, standaard 3072) | Ongeveer 1,5 GB kaartgeheugen die niemand gebruikt |

**Vermoeden**: de 112 tot 130 ms op de kaart komt voor een groot deel van shaders die buffers van de game
uit het geheugen van de pc lezen. K2 meet het met `victory replay --compare --buffers vram`.

### K0 — Wisselbestand: klaar

32.768 tot 49.152 MB op C:, door de gebruiker ingesteld; na de herstart is de commit-limiet 63,9 GB.

### K1 — Eén frame opnemen: klaar

Gemaakt in run 5 om 22:15:58: `C:\victory-capture\capture-1` (33 submissions, 278 lijsten, 32.530
resources, 1288 pipelines; 2,4 GB kaartgeheugen en 1,4 GB wijzigingen van de processor). De game stond 38 s
stil en liep daarna door. `notes.txt` meldt alleen het verwachte: werk van andere wachtrijen, 50 keer
`Barrier` (nieuwere barrières), wachten van de swap chain, en 3645 heaps uit bestaand geheugen.

Nog een opname maken (op een andere plek): zet `-More @{VICTORY_RECORD='C:\victory-capture'}`; als de
gebruiker stilstaat, maak het lege bestand `C:\victory-capture\go`. Het log zegt `frame recorder: the frame
is captured` als het klaar is. Zie `docs/replay.md`.

### K2 — Afspelen en meten (zonder game)

De sessie mag dit zelf doen: `victory replay` draait geen code van de game. De game moet uit staan, en
niets anders zwaars mag draaien. Uitvoer naar `out\replay\`.

1. Basis: `target\diag\victory.exe replay C:\victory-capture\capture-1 --loops 5`, daarna met
   `--timing detailed` voor de duurste pipelines met hun namen.
2. Experimenten, elk met `--compare` (onveranderd en met het experiment om en om):
   - `--buffers vram`: alle buffers in het kaartgeheugen. Grote winst bevestigt het vermoeden.
   - `--buffers vram --only-buffers min=1048576`: alleen buffers van 1 MB en meer; dat is wat K3 kan
     bereiken binnen 8 GB.
   - `--skip-hash-passes`: wat de vergelijkpasses van de laag op de kaart kosten.
   - `--merge-barriers` en `--batch-clamps`: wat barrières en clamps kosten.
   - `--awake` en `--pace 2`: of de kloksnelheid van de kaart meespeelt.
3. Schrijf de uitkomsten als tabel hieronder en in `out\PROBLEMEN.md`, en vul K3 en K5 aan.
- **Klaar als**: bekend is welk deel van de kaarttijd door buffers in het pc-geheugen komt, welk deel door
  de eigen passes van de laag, en welke vijf pipelines het duurst zijn.
- **Uitkomst (22:20 tot 22:35)**: het afspelen liep twee keer vast met `DXGI_ERROR_DEVICE_HUNG`
  (0x887A0006): de basismeting na 223 s, het experiment `--buffers vram` daarna al na 8 s. Er kwam geen
  meting uit. Mogelijk speelt `victory replay` op NVIDIA nog niet goed af (de tests van replay gebruiken
  een opname met AMD als kaart, `crates/victory-gpu/src/replay/wire.rs`), of de opname bevat iets dat het
  afspelen niet goed overneemt (`notes.txt`: 3645 heaps uit bestaand geheugen, een resource die verdween
  toen het frame begon, 50 keer `Barrier`).
- **Diagnose (22:25)**: `--loops 1 --breadcrumbs` liep na 8 s vast, zonder logregel en zonder rapport van
  de broodkruimels. Het Windows-logboek toont drie resets van de videodriver (`nvlddmkm`, gebeurtenis 153)
  om 22:21:00, 22:21:11 en 22:25:16. `--flow 0..2` (maakt geen device) leest de opname zonder fout. Het
  vastlopen zit dus in het afspelen op de kaart, steeds op hetzelfde vroege punt (de eerste keer 223 s
  omdat de opname toen van schijf kwam). De game zelf liep in geen enkele run vast.
- **Verder zoeken** (elke poging is een reset van de videodriver: vraag de gebruiker eerst):
  1. Zonder de kaart eerst lezen wat er vroeg gebeurt: `--flow` voor de eerste lijsten, en in
     `crates/victory-gpu/src/replay/play.rs` nagaan wat er vóór de eerste lijst op de kaart gaat (de 3645
     heaps "opened from existing memory", het terugzetten van de inhoud). Kijk ook waarom met
     `--breadcrumbs` en `VICTORY_LOG=info` geen enkele regel verscheen.
  2. Insluiten met `--loops 1 --only 0..0` en `--until <lijst>:<commando>`: per poging één reset.
  3. `--loops 1 --wait-lists` (een ontbrekende wachtstap), dan `--debug-layer` (traag).
  4. Een kleine opname proberen met de tests van replay op deze kaart:
     `cargo test -p victory-gpu --features diagnostics --test replay` (`tests/replay.rs`).
- Zolang afspelen niet lukt: K3 en K4 met runs meten in plaats van met de opname.

### K3 — Buffers van de game naar het kaartgeheugen

- **Als K2 het bevestigt.** Runs, elk vergeleken met run 4 of 5:
  1. `VICTORY_CARD_BUFFERS_MIN_MB=1` (zoals op de 24 GB-kaart)
  2. daarbovenop `VICTORY_CARD_BUFFERS_MB=1024`
- **Meten**: ms/frame, kaart bezet, "on the GPU", de snapshots van de processor, kaartgeheugen en texturen
  zonder plek (meer buffers op de kaart betekent minder plek voor texturen; daarom na K4).
- **Code, daarna**: een eigen klasse voor kaarten tot 8 GB in `shadow.rs` `default_card_limits_mb`, met de
  waarden die de runs opleveren.

### K4 — Ruimte maken op de kaart (= B2)

Runs, elk één stap: `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1900`, daarna ook `VICTORY_TEXTURE_ROOM_PERCENT=94`,
daarna ook `VICTORY_LEVELS_ON_DEMAND=1`. Meet naast ms/frame vooral de rij texturen en de passes zonder
ruimte. Zie B2 in sectie 3 voor de details en D2 als texturen dan nog geen plek hebben.

### K5 — De duurste shaders

Pas na K2. Wat bekend is over shaders die op NVIDIA meer kosten dan op AMD (**gelezen**, zie sectie 3):
console-programma's voor golven van 64 die hier in twee helften van 32 draaien (met uitwisseling via
groupshared en barrières), de algemene vorm van floats in plaats van de RDNA-vorm, en constant buffers die
gekopieerd worden omdat patch 5 hier niet werkt (F4). Met `victory replay --dump <naam>` haal je de DXIL van
een dure pipeline op, en met `--shaders <map>` en `--compare --shaders-b <map>` vergelijk je twee
vertalingen zonder de game.

### K6 — De pool standaard aan

- Run 5 is de tweede run met de pool zonder problemen. Zet `VICTORY_SHARED_POOL` standaard aan op NVIDIA
  (of voor alle kaarten), met `=0` om uit te zetten; houd het profiel in `play-logged.ps1` in lijn.
- Voeg de blokken van de pool toe aan de geheugenregel (`copystat.rs`, naast "memory in blocks"), zodat te
  zien is hoeveel geheugen ze vasthouden. In run 4 lag het privégeheugen ongeveer 1 GB hoger dan in run 3;
  niet bekend hoeveel daarvan de pool is.

### T1 — Het zwarte begin: de rij texturen tijdens het laden

- **Wat de gebruiker ziet**: na het laden is alles lang zwart of half, en sommige dingen laden helemaal niet.
- **Gemeten (run 5)**:
  - Pipelines zijn het niet: `being made 0` vanaf de eerste wereldframe.
  - De rij "textures picked by index": om 22:13:30 26.629 slots, waarvan 13.016 "due" (de oudste 71 frames
    oud) en 11.031 "waiting for their memory"; om 22:16 wachtten er nog 5674.
  - Per frame gingen er 10 tot 173 MB texturen naar de kaart, terwijl het budget 192 MB per frame is: het
    budget is niet de rem. De framerate was in die minuut 0,5 tot 4,9 fps, dus weinig frames per seconde.
  - "the card has no room for more; they wait" en honderden passes zonder ruimte per minuut: de kaart is vol.
- **Gelezen**: `crates/victory-gpu/src/draw.rs` `heap_textures` (rond regel 2259): per frame een budget in
  bytes (`staging_budget_per_frame` rond regel 4698: 192 MiB voor een budget tussen 6 en 12 GiB;
  `VICTORY_TEXTURE_STAGE_MB` zet het), de meest recent geschreven slots eerst, ten hoogste 4096 per pass,
  en geen nieuwe als `resource::room` zegt dat de kaart vol is. Een textuur waarvan het geheugen nog niet
  gemapt is wordt later opnieuw bekeken (1, 2, 4 ... frames, ten hoogste ongeveer een seconde).
- **Aanpak**:
  1. Eerst K4: ruimte op de kaart. Meet daarna de rij opnieuw (de regel "textures picked by index, the
     queue").
  2. Tel per seconde in plaats van per frame: MB naar de kaart per seconde en passes zonder ruimte per
     seconde (zet ze in de frameregel of een eigen regel; `HEAP_TEXTURES_FULL` telt het tweede al).
  3. Als de rij daarna nog lang blijft: tijdens het laden (lage framerate) het budget per tijd laten gelden
     in plaats van per frame, zodat 1 fps de rij niet uithongert; en texturen die draws dit frame lezen vóór
     de rest.
  4. "waiting for their memory" is het streamen van de game zelf (DirectStorage-werkers van de laag,
     `crates/victory-hle/src/modules/dstorage.rs`, 16 werkers): meten hoe lang een textuur op zijn geheugen
     wacht.
- **Klaar als**: vanaf het laden van de wereld binnen 30 seconden minder dan 1000 texturen "due", en de
  gebruiker ziet geen zwart beeld meer na het laden.

### V1 — Zwart glas en zwarte schermen

- **Wat de gebruiker ziet**: in de openingscutscene is het raam zwart in het shot van buitenaf naar binnen
  (naar Lucia), en het scherm van haar telefoon is zwart.
- **Gelezen**: `crates/victory-gpu/src/descriptor/host.rs` rond regel 4507 tot 4532 (`View::Placed`):
  een unordered-access-view op een textuur die de game zelf in zijn geheugen plaatste, wordt niet
  gespiegeld ("shortcut: ... not mirrored"); het slot wordt null. Wat een shader erdoorheen schrijft gaat
  verloren, en wie de textuur leest ziet nullen.
- **Gemeten**: in elke run de waarschuwing `placed unordered texture view not mirrored (null: writes
  through it are lost)`, voor texturen van 4x4 tot 1024x1024 (formaten 71, 72, 98), ook vóór de pool (run 3).
  Dit is niet NVIDIA-specifiek.
- **Aanpak**:
  1. Bewijzen dat deze texturen het glas en de telefoon zijn: een run met
     `-More @{VICTORY_CAPTURE_WORLD='1'; VICTORY_DUMP_TARGETS='1'}` en de framenummers van die shots in
     `VICTORY_CAPTURE_FRAMES` (eerst één run met alleen `VICTORY_CAPTURE_WORLD=1` om de nummers te vinden).
     De dump van de render targets laat zien welke textuur leeg is.
  2. Kijk hoe de laag shader-views van dezelfde texturen wél maakt ("as shader views of such textures get
     when a dispatch writes one", `placed_texture` en `resource.rs`): een host-kopie van de geplaatste
     textuur waar de unordered-access-view naar wijst, met teruglezen naar het geheugen van de game als de
     processor het leest (zoals de bestaande texture read-back, `VICTORY_TEXTURE_BACK`).
  3. Achter een schakelaar, eerst uit; de gebruiker beoordeelt het beeld in die twee shots.
- **Klaar als**: het glas en de telefoon in de cutscene laten iets zien, en de waarschuwing verdwijnt of
  wordt alleen nog gegeven voor texturen die niemand leest.

## 3. De werkpakketten

### A1 — Runs vergelijken

- **Stand: klaar.** `scripts\compare-runs.ps1` (leest ook een log dat nog geschreven wordt, en telt het
  wachten op residency en mapping per seconde); `scripts\meekijker.ps1` staat in `scripts\`.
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

- **Stand: klaar.** Controle vooraf, `-Profile`, `world.txt`, de wereldmediaan in `summary.txt`, en het
  NVIDIA-profiel (`VICTORY_SHARED_POOL=1`, `VICTORY_PIPELINE_SLOW_WORKERS=5`). Punt 5 (na afloop `warm`)
  is niet gedaan: na C1 niet nodig.
- **Waar**: `scripts\play-logged.ps1`.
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

- **Stand: klaar.** Ja: dezelfde 300 pipelines kostten de tweede keer 2 s in plaats van 62 s (mediaan
  8,4 ms in plaats van 102 ms). De wachtrij in run 3 bestond uit nieuwe pipelines.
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
- **Bestaat al** (gevonden 2026-11-26, 23:05): `VICTORY_TEXTURE_MAX=<zijde>` (`resource.rs` `over_cap`
  rond regel 1298, gebruikt door `base_level`): een geplaatste 2D-textuur waarvan een zijde groter is,
  krijgt een host-kopie vanaf een kleiner niveau. Zonder de schakelaar: 1024, vanaf 92% van het budget 512,
  vanaf 97% 256. Op deze kaart begint het laden bij een lege kaart, dus worden de eerste duizenden texturen
  op 1024 gemaakt en zit de ruimte al vast als de grens omlaag gaat. Eerst meten met
  `VICTORY_TEXTURE_MAX=512` (run 11); pas als dat niet genoeg is, het onderstaande bouwen.
- **Aanpak (oorspronkelijk)**: een nieuwe schakelaar (een naam als "texture skip levels") met waarde `n`: bij texturen boven een drempel (bijvoorbeeld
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

- **Stand: klaar.** `VICTORY_SHARED_POOL=1` (`crates/victory-gpu/src/pool.rs` `shared`), in het
  NVIDIA-profiel. Een buffer kost 297 µs zonder en 9,6 µs met de pool; run 4 tegen run 3: 249 naar 211 ms
  per frame, p95 297 naar 237 ms. Oorzaak bleek het wachten op residency en mapping per buffer
  (`host.rs` `resident` en `mapped`). Vervolg: K6.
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
  stilstaat. Gebruik steeds dezelfde plek (de eerste plek na de intro, zoals in run 3 tot 5).
- **De game uit laten** terwijl een sessie `victory replay` draait.
- **Beeld beoordelen** bij K4, D2, G1 en T1.
- **Toestemming** voordat iets gecommit of gepusht wordt.

## 5. Volgende drie stappen

1. **Run 9 = K4 stap 3** is gedaan en was slechter (`VICTORY_LEVELS_ON_DEMAND=1`: kaartgeheugen 8,7 GB bij
   een budget van 6,9 GB, 2 tot 3 fps, texturen ontbreken). Niet gebruiken.
2. **Run 10 en 11** zijn gedaan: 80% texturen was slechter; `VICTORY_TEXTURE_MAX=512` gaf 97 ms zonder
   losgelaten texturen en staat in het profiel.
3. **Nu**: V1 (zwarte telefoon en zwart glas, code), daarna K6 (de profielinstellingen standaard in de code
   voor kaarten tot 8 GB) en T1 punt 4 (texturen die op het streamen van de game wachten).
3. **V1** (zwart glas en telefoon) en **K6** (de pool en de instellingen van het profiel standaard aan in
   de code: `shadow.rs` `default_card_limits_mb` voor kaarten tot 8 GB).
