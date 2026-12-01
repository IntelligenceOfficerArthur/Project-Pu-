> **ARCHIVED.** This was the design when the game was about a rebel group planning a coup.
> The game is now about running an intelligence service: see `../game-design-document.md`.
> Parts of it (coup night, momentum and cascade, aftermath of coups) are reused for the
> secondary coup system.

# Game Design Document — Working Title: **PUČ**

*Version 0.3 (draft) — basis: `coup-research.md`, `failed-coups-and-aftermath.md`*

---

## 1. Vision

**PUČ** is a systemic sandbox about planning, executing and surviving a coup d'état in a
procedurally generated fictional **Cold War-era region** of several countries. There is no story and no scripted campaign. The
narrative comes from the systems: a nervous colonel, a leak at the wrong moment, a president
who escapes to the airport, a junta that tears itself apart six months later.

Tone reference: **Espiocracy**, a dry, information-heavy, archival look and a simulation
first. Secondary references: *Twilight Struggle* (tension of hidden information),
*Crusader Kings* (characters with ambitions), *Frostpunk* (hard choices under pressure).

### 1.1 Design pillars
1. **Belief beats bullets.** Coups are won by convincing everyone you have already won
   (Singh's coordination game). Information, perception and momentum are the main resources.
2. **Every advantage has a price.** More conspirators means more leaks. More violence means
   less legitimacy. More time means more preparation and more danger.
3. **Failure is a state, not a game over.** Failed coups lead to prison, exile, legend,
   rehearsal or civil war. You can always continue.
4. **Winning makes you the target.** After a successful coup the player becomes the regime and
   faces the same dynamics from the other side.
5. **Plausible, not historical.** Fictional countries, but every mechanic is grounded in
   real cases.

### 1.2 Player fantasy
"I lead a clandestine rebel group in a fragile Cold War state. I recruit allies inside the army
and the ministries, gather leverage, wait for the right moment, and then in one night
everything is decided."

### 1.3 Confirmed decisions (v0.2)
| Topic | Decision |
|---|---|
| Coup night | Real time **with pause** and speed controls |
| Player identity | The player controls a **rebel group as its leader**. Later the player switches to the role of **intelligence agency chief** (designed later, see §10.2) |
| World | A **fictional Cold War-era region** of several countries, not a single isolated state |
| Era | Cold War: radio, TV, telephone, telex, couriers. No internet or social media |
| Start date | **Monday 2 January 1978**; one turn = one week |
| Violence | **Realistic**, as in real life: casualties, executions, torture in interrogations and massacres happen and are reported plainly, without glorification or gore for its own sake. They have real systemic consequences (legitimacy, foreign reaction, legend, unit morale) |
| Region size | Decided later |
| Tests | Small built-in test runner (`tests/run_tests.gd`), no plugin |
| Tone | Sandbox in the style of Espiocracy, no scripted story |

---

## 2. Core loop

```
            ┌──────────────────────────────────────────────────────────────┐
            ▼                                                              │
  [PREPARATION]  ── launch ──►  [COUP NIGHT]  ──►  outcome ──┬─► [RULE]     ─┤ (counter-coup / overthrow)
   turn-based                     real-time                  ├─► [STANDOFF]  ─┤
   1 turn = 1 week                1 tick = 1 minute          ├─► [CIVIL WAR] ─┤ (later version)
                                                             └─► [AFTERMATH OF FAILURE] ─┘
                                                                  turn-based
```

- **Turn-based** phases: weekly turns, a few action points, events between turns.
- **Real-time** phase: the coup night, roughly 6–24 in-game hours. Pausable, with speed
  controls (×1/×2/×4); the player gives orders while paused or in motion.
- A run ends when the rebel group is destroyed, its leader dies with no successor, or the
  player chooses an ending (e.g. "handed over power"). It then shows a summary chronicle.
- **Planned role switch:** after the rebel phase the player moves into the role of
  **intelligence agency chief** (§10.2). The exact trigger and the gameplay are deliberately
  left for later.

---

## 3. The world

### 3.0 The region and the Cold War frame
Each run generates a **region** (working assumption: 4–6 countries) from a **seed**. The
player's group operates in one **home country**. The neighbouring countries matter as:
- **Exile destinations and safe havens** (or places that hand fugitives back).
- **Sponsors or threats:** a neighbour can arm the rebels, host them, or intervene against them.
- **Coup contagion:** a coup in one country raises officers' willingness in the neighbours,
  and makes neighbouring regimes more paranoid.
- **Refugee and smuggling routes**, weapons supply, cross-border raids.

Above the region stand **two fictional superpower blocs** (a Western-style and an
Eastern-style analogue, plus a non-aligned movement). They are not playable, but they act:
advisers, weapons, money, recognition, covert operations, and their own intelligence services
that may already be in contact with the plotters. Every regime in the region leans toward one
bloc, is contested, or is non-aligned.

Era constraints that shape the mechanics:
- **Information** moves through radio, TV, telephone exchanges, telex, newspapers and couriers.
  Controlling the broadcaster and the telephone exchange is therefore decisive, and cutting
  them is physically possible.
- **News travels slowly** to the provinces and abroad; foreign shortwave radio (bloc
  broadcasters) is a source of counter-narratives.
- **Surveillance** is human: informants, wiretaps, letter opening, tails.

### 3.1 Procedural country generation
Each country in the region is generated with these parameters:

| Parameter | Range | Effect |
|---|---|---|
| Regime type | personalist dictatorship, military junta, one-party state, fragile democracy, monarchy | Who holds power, how the regime reacts, punishment rules |
| Centralisation | low–high | Luttwak's "organic centre": how much controlling the capital is worth |
| Coup-proofing | 0–5 | Presidential guard, parallel intelligence services, rotations, loyalist posts |
| Economy | GDP, inflation, debt, unpaid wages | Discontent, ability to pay soldiers |
| Leader | personality, popularity, health, paranoia, foreign ties | Who you are overthrowing |
| Coup history | 0–N previous coups | Coup trap: higher base willingness of officers |
| Bloc alignment | Western / Eastern / non-aligned / contested | Who sends advisers, weapons, sanctions, interventions |
| Neighbour relations | friendly / rival / hostile per neighbour | Exile options, sponsorship, intervention risk |
| Society | ethnic/regional cleavages, unions, church, students | Who mobilises in the streets |

Names, flags and cities are generated from fictional linguistic sets, one per country, so
the region feels varied.

### 3.2 Geography
- **Strategic map** of the country: 5–10 **regions** (the capital + provinces), each with
  garrisons, population, loyalty and economic assets.
- **Capital map** used on coup night: a stylised city map with 15–30 **key locations**.

Key location types: presidential palace, ministry of defence, parliament, state TV/radio,
telecoms hub, airport, central bank, police HQ, intelligence HQ, barracks (several), bridges
or access roads, the leader's private residence, embassies, main square.

### 3.3 Factions (institutional actors)
> The full list of factions characters can belong to is in `characters-traits-factions.md`.
> The table below lists the institutional actors that matter most on coup night.

Each faction has **loyalty** to the regime (−100…+100), a **belief** about who is winning
(during the coup), **cohesion** (how unified it acts), **power** (what it adds) and **interests**.

| Faction | Power type | Typical interests |
|---|---|---|
| Army (regular) | armed units | pay, budget, prestige, no civil war |
| Presidential guard | elite units at the palace | privileges, the leader's survival |
| Air force | strikes, transport, symbolic flyovers | modernisation |
| Police / gendarmerie | street control | pay, internal-security budget |
| Intelligence service(s) | detection, information | influence, survival |
| Elites / oligarchs | money, media | property, stability |
| Unions & workers | strikes, crowds | wages, rights |
| Religious authorities | legitimacy, crowds | influence, values |
| Students / urban middle class | protests, media | freedom, jobs |
| Superpower bloc (W/E) | advisers, money, weapons, recognition, covert ops | geopolitics, alignment |
| Neighbouring state | sanctuary, arms, border pressure, intervention | regional rivalry, own regime security |

### 3.4 Characters
> Full lists of attributes, traits (72) and factions (37): see `characters-traits-factions.md`.

Every important person is a **character**:

```
Character
  name, age, rank/role, faction
  traits:  ambitious, cautious, greedy, idealistic, paranoid, brave, loyal, drunk, corrupt...
  loyalty_to_regime   (-100..100)
  relation_to_player  (-100..100)
  courage             (0..100)  → threshold in the cascade model
  competence          (0..100)
  ambition            (0..100)  → counter-coup risk after victory
  secrets[]           (compromising material, can be discovered)
  commands[]          (units under their control)
  status: free / arrested / exiled / dead / hidden
```

Characters are the main "units" of the preparation phase. Typical count: 30–60 per country.

### 3.5 Military units
```
Unit
  name, type (infantry, armour, guard, airborne, police, militia)
  strength (0..100), readiness, morale
  commander: Character
  location, alignment: regime / plotters / neutral / wavering
  cohesion (do they follow the commander or split?)
```

---

## 4. Phase 1: Preparation (turn-based)

### 4.1 Turn structure
1. **Intelligence report:** world news, rumours, events (strikes, scandals, leader's trip).
2. **Player actions:** a limited number of action points (base 3, more for some roles and
   assets). Actions are assigned to characters (your own or recruited conspirators).
3. **Regime turn:** the AI regime runs counter-intelligence, rotations, purges, propaganda.
4. **Resolution:** results, detection checks, events.

### 4.2 Player resources
| Resource | Use |
|---|---|
| **Action points** | per-turn activity |
| **Money** | bribes, salaries for followers, buying weapons |
| **Influence** | favours from characters and factions |
| **Kompromat** | compromising material on characters; blackmail |
| **Intelligence** | knowledge of real loyalties, unit positions, the leader's schedule |
| **Heat** | the regime's suspicion (0–100). Exceeding thresholds triggers investigations, arrests, purges |

### 4.3 Actions (MVP list)
| Action | Effect | Heat |
|---|---|---|
| Sound out a character | reveal an estimate of their loyalty and traits | low |
| Recruit a conspirator | adds the character and their units to the plot | medium; depends on character |
| Bribe | improves relations, may raise loyalty to you | low–medium |
| Blackmail | forced cooperation, low loyalty, may betray you | medium |
| Gather intelligence | about a location, unit or the leader | low |
| Plant an informant | ongoing intelligence from a faction or institution | medium |
| Spread rumours / propaganda | lowers regime legitimacy | medium |
| Contact a bloc's agents | possible sponsor, money and weapons; risk of exposure and of becoming their puppet | high |
| Contact a neighbouring state | sanctuary, supplies, an exile route | medium–high |
| Contact civilian opposition | crowds/strikes on coup night | medium |
| Arrange transfer of a unit | move a friendly unit closer to the capital, often via a pretext | medium |
| Lie low | lowers heat, costs time | negative |
| Eliminate a leak | deal with a suspected informant (violent options cost legitimacy) | variable |

### 4.4 The secrecy model
- Every conspirator has a **leak risk** per turn, based on traits (drunk, greedy, cautious),
  their relation to the player and **how many people they know**.
- The plot is a **cell network**: the player can organise conspirators into cells. Fewer links
  mean less exposure when one is caught, but worse coordination on coup night.
- The regime gathers **evidence**. When evidence about a character passes a threshold, they are
  arrested and interrogated, which can reveal the cell.
- The player sees heat but **not** the regime's exact evidence; the uncertainty is deliberate.

### 4.5 Windows of opportunity (triggers)
Events that improve the odds and that the player can wait for or provoke:
- The leader's trip abroad (summits, medical treatment).
- National holidays, parades (troops in the capital with a pretext).
- Economic crises, unpaid wages, fuel shortages.
- Rigged elections, scandals, unpopular decisions.
- An imminent purge (forces your hand: "now or never").

### 4.6 Plan building
Before launching, the player builds the **coup plan**:
- **Date and time** (H-hour).
- **Targets**: which units go to which locations.
- **Leader plan**: arrest, isolate, force resignation, let them leave.
- **Proclamation**: who speaks, what is promised (elections, "national salvation", order,
  anti-corruption). Affects which factions are attracted.
- **Figurehead**: the player themselves or a more acceptable figure (risk of being pushed aside
  later; Naguib → Nasser).
- **Fallback plans**: escape routes, safe houses, an exile destination (a neighbouring country).

### 4.7 Forced launch
If the regime starts arresting conspirators, the player gets a **"Go now?"** prompt: launch
immediately with an incomplete plan, or try to save as much as possible.

---

## 5. Phase 2: Coup night (real-time)

### 5.1 Presentation
- A stylised **capital map** (2D, top-down, archival/briefing-room style), with units as
  tokens and locations as nodes on a road graph.
- **Side panels:** list of units, faction status, radio log (intercepted messages, reports),
  **momentum meter** at the top of the screen.
- A clock showing in-game time. Pause (space), speed ×1/×2/×4.
- **Fog of war:** the player sees only what their units and informants see. Reports may be
  late or **false**.

### 5.2 Orders
| Order | Description |
|---|---|
| Move | unit moves along the road graph to a location |
| Seize / secure | take control of a location (takes time, may require combat) |
| Arrest | capture a specific character at a location |
| Blockade | block a road/bridge/barracks, preventing movement |
| Cut communications | at the telecoms hub or a specific building; reduces regime coordination |
| Broadcast | from a controlled broadcaster: proclamation, appeal to a faction, ultimatum |
| Negotiate | phone or envoy to a wavering commander (costs time) |
| Show of force | flyover, tanks in the square; raises momentum, lowers legitimacy |
| Fire | authorise lethal force; decisive locally, but changes the narrative |

### 5.3 The momentum and cascade model (heart of the game)
**Momentum** M ∈ [−100, +100], the general perception of who is winning (+ = plotters).

It is raised or lowered by:
| Event | ΔM (indicative) |
|---|---|
| Broadcaster seized and proclamation broadcast | +15…+25 (depends on quality) |
| Leader arrested | +30 |
| Leader speaks publicly (backup radio, phone to a foreign broadcaster) | −20…−30 |
| Key unit or commander joins | +5…+15 |
| A unit refuses orders or defects to the regime | −5…−15 |
| Crowds in the streets for the regime | −10 per wave |
| Bloodshed at a crowd | −10 and legitimacy loss |
| A bloc broadcaster or a neighbour condemns / supports | ±5…15 |
| Time passing without progress | gradual drift toward 0, then negative |

**Cascade (Granovetter threshold model):**
- Every wavering commander has a **threshold** T (from courage, loyalty, ambition, relation
  to the player).
- Each commander perceives their own **perceived momentum** M′ = M distorted by their
  **information access** (cut comms means a bigger lag or distortion) and by local events
  (what they see from the barracks).
- When M′ ≥ T, they join the plotters. When M′ ≤ −T, they join the regime. Otherwise they
  stay neutral.
- Each defection itself shifts M → **chain reaction**. This creates the typical dramatic
  "tipping point" moment.

### 5.4 Regime AI on coup night
The regime acts as an opponent with its own priorities:
1. **Save the leader:** escape to a loyal barracks, the airport, an embassy, a region.
2. **Speak:** reach any medium (backup or mobile radio transmitter, a phone line to a foreign
   correspondent, a loyal provincial station).
3. **Mobilise loyalists:** presidential guard, police, intelligence, party militia.
4. **Mobilise the street:** calls for crowds (depending on regime type and popularity).
5. **Negotiate / buy time:** contact the wavering, offer amnesty.

The AI's behaviour depends on the leader's personality (brave → stays and fights; paranoid →
flees immediately; popular → calls the crowd).

### 5.5 Random events (examples)
- A unit is late / took the wrong route / the commander has cold feet.
- A conspirator turns out to be a regime informant.
- The leader isn't where intelligence said.
- A foreign embassy offers the leader asylum.
- A foreign correspondent phones the story out before the exchange is cut.
- A superpower embassy's radio room starts relaying the regime's messages.
- Soldiers refuse to shoot at the crowd.
- The radio technician won't cooperate (the proclamation is delayed).

### 5.6 Night outcomes
The night ends when a decisive state is reached, or at sunrise plus a few hours:

| Outcome | Condition (simplified) | Next phase |
|---|---|---|
| **Total success** | M ≥ +60, leader neutralised, broadcaster held | RULE |
| **Contested capital** | −30 < M < +30 after the time limit | STANDOFF |
| **Regional split** | the capital is decided but ≥ 2 regions declare for the other side | CIVIL WAR (post-MVP) |
| **Reversal** | success but M falls below 0 within 48 h (consolidation phase) | AFTERMATH OF FAILURE |
| **Failure, escape** | M ≤ −60, player free | AFTERMATH OF FAILURE (underground/exile) |
| **Failure, capture** | the player character is arrested | AFTERMATH OF FAILURE (trial) |
| **Negotiated stand-down** | the player accepts the regime's offer | AFTERMATH OF FAILURE (amnesty with betrayal risk) |

---

## 6. Phase 3a: Rule (turn-based, after success)

The player is now **the regime**. The same systems run from the other side.

### 6.1 Systems
- **Junta:** characters who supported the coup expect **rewards** (posts, money,
  promotions). Each has ambition and satisfaction. Dissatisfied + ambitious = counter-coup risk.
- **Legitimacy** (domestic) and **recognition** (foreign).
- **Transition promise:** if the proclamation promised elections, a timer runs. Delaying costs
  legitimacy; holding them risks losing power. Options: postpone, rig, hold honestly,
  "constitutional reform".
- **Treasury:** paying soldiers has the highest priority. Unpaid army → mutinies.
- **Bloc alignment:** the old patron bloc may sanction or plot against you; the rival bloc
  offers support with conditions. Neighbours react according to their own fears.
- **Resistance:** protests, strikes, possible insurgency. Respond with repression, co-optation
  or concessions.
- **Coup-proofing toolkit:** presidential guard, rotating commanders, parallel intelligence,
  loyalist appointments. Each lowers coup risk but also military effectiveness and satisfaction.

### 6.2 AI plotters
The game generates conspiracies against the player with the same mechanics the player used.
The player sees only fragments (intelligence reports, rumours). If an AI coup is launched, the
coup night runs **from the defending side**: the same real-time map with the opposite goals.

---

## 7. Phase 3b: Standoff (turn-based, short)
- A tense period of days to weeks: the capital is divided, nobody has won.
- Actions: negotiate, find a mediator (church, foreign power, regional bloc), win over regions,
  mobilise crowds, ultimatums.
- Ends in: power-sharing agreement, one side capitulating, foreign intervention, or escalation
  into civil war.

## 8. Phase 3c: Civil war *(post-MVP)*
- Simplified strategic layer over regions: control, supply, foreign support, atrocities.
- Scope deliberately kept small; this is not a war game. Possible in a later version.

---

## 9. Phase 3d: Aftermath of failure (turn-based)

### 9.1 Conspirator fates
At the end of the night, every conspirator gets a fate: **captured / killed / escaped /
hidden / defected / unexposed**. Probability depends on their role, how exposed they were,
the escape plan and regime type.

### 9.2 Branches for the player character
| State | Gameplay |
|---|---|
| **In prison awaiting trial** | Trial: **defend** (+legend, harsher sentence), **repent** (lighter sentence, −followers), **silent**. Sentence: execution / long / short / pardon, depending on regime type, legend and elite sympathy |
| **Underground** | A smaller version of the preparation phase with very high heat. Rebuild the network, possibly an armed insurgency |
| **Exile** | Operate from abroad: foreign sponsors, contacts with remaining networks, waiting for the regime's weakness or an amnesty |
| **Amnesty deal** | Free, but with a hidden **betrayal timer** (Prigozhin) |
| **Martyrdom / death** | End of the run, but the chronicle can show the legacy (a later movement in the player's name) |

### 9.3 Regime reaction (AI)
- **Purge wave:** the regime purges a % of officers and officials, including non-plotters.
  These become **new resentful potential recruits**.
- **Coup-proofing increases:** new guards, rotations, surveillance. Future difficulty rises.
- **Power grab:** emergency, constitutional changes, media closures; lowers regime legitimacy
  in the long term.
- **Foreign blame:** accuses a foreign power, which changes relations and may create a sponsor
  for the player.
- **Concessions:** the regime may concede some of the plotters' demands (a partial victory
  condition).

### 9.4 Legend
A **Legend** meter (0–100). It grows with a dignified failure, a courageous speech at trial
("por ahora"), harsh punishment perceived as unjust, and the regime's later failures. High
legend opens an **electoral/political route** to power and makes recruitment easier.

### 9.5 Learning (rehearsal effect)
After a failure, the player learns the **true loyalties** revealed on coup night. The regime
does too. The next attempt is better informed and also more difficult.

---

## 10. Player roles

### 10.1 Rebel group leader (current focus)
The player is the **leader of a clandestine rebel group**. The group, not a lone character,
is the player's main entity: it has members, cells, resources, heat and a reputation. The
leader is a character with traits and a status (free / hidden / arrested / exiled).

The group's **origin** is chosen at the start and sets the starting members, resources and contacts:

| Origin | Strengths | Weaknesses |
|---|---|---|
| **Officers' movement** (mid-rank officers) | commands units, army contacts | low political reach, higher leak risk |
| **Palace faction** (ministers, senior officials) | influence, elites, money | no troops of its own |
| **Security-service faction** | information, kompromat, low base heat | few people trust spies |
| **Political underground** *(post-MVP)* | crowds, legitimacy, unions | no direct military power |

If the leader is arrested or killed, the group survives if it has a **designated successor**
and enough cohesion; otherwise it splinters. *(Assumption, to confirm.)*

### 10.2 Intelligence agency chief (later)
After the rebel phase, the player switches to running an **intelligence agency**. This is
planned but **deliberately not designed yet**. Notes for later:
- Natural fits with the existing systems: heat/evidence (now from the hunter's side),
  informant networks, counter-coup detection, bloc intelligence services, operations in
  neighbouring countries.
- Open: what triggers the switch (a successful coup → the player's group installs them as
  spy chief? a separate mode?), and whether the agency is in the home country or can be any
  country in the region.

---

## 11. UI / art direction
- **Look:** archival / Cold War intelligence aesthetic. Paper dossiers, typewriter fonts,
  stamps, stylised maps, muted colours with a single accent colour (red for the plot).
- **Dossiers:** each character and unit has a dossier card with a photo-ID (procedurally
  composed portrait or silhouette), known and unknown information ("???"), and a reliability rating.
- **Coup night:** a dark operations map, radio log as a teleprinter, the momentum meter as the
  dominant element, sound: radio static, a clock, distant gunfire.
- **Chronicle:** at the end of a run, a generated "history page" of the country.

---

## 12. Technical design (Godot 4.x, GDScript)

### 12.1 Principles
- **Simulation separated from presentation.** All game logic in plain classes
  (`RefCounted`) and `Resource` data, without dependence on nodes. The UI only reads state and
  sends commands. This allows tests, saving, and (later) headless simulation for balancing.
- **Determinism.** One seeded `RandomNumberGenerator` per run (`GameRng`), so a seed + list of
  commands reproduces the run. Useful for debugging and balancing.
- **Data-driven content.** Traits, actions, events, location types, regime types as `.tres`
  resources (or JSON) so they can be added without code changes.
- **Signals for communication** through a global `EventBus`.

### 12.2 Autoloads
| Autoload | Responsibility |
|---|---|
| `EventBus` | global signals (`turn_advanced`, `phase_changed`, later `momentum_changed`, `unit_defected`, ...) |
| `Data` | game content loaded from `data/*.json` via `DataRegistry` |
| `GameState` | holds the current `GameSession` (seed, seeded RNG, date, turn, phase, world); save/load |
| `PhaseManager` | transitions between phases and scenes |

The seeded RNG lives inside `GameSession` (`session.rng`, a `GameRandom`) so it is saved with the run.

### 12.3 Project structure
```
res://
  core/                  # simulation, no UI
    world/               # World, Country, Region, Location, Faction
    characters/          # Character, Trait, relations
    military/            # Unit, combat resolution
    plot/                # Conspiracy, Cell, Heat, Evidence, CoupPlan
    phases/
      preparation/       # actions, turn resolution, regime AI (turn-based)
      coup_night/        # CoupNightSim: tick loop, momentum, cascade, regime AI (real-time)
      rule/              # junta, treasury, transition, AI plotters
      aftermath/         # fates, trial, exile, purges, legend
    generation/          # procedural country generation
    events/              # event system (conditions → effects)
  data/                  # JSON: traits, actions, events, names, regime types, blocs
  ui/
    common/              # dossier card, tooltips, panels
    preparation/         # strategic map, actions, network graph
    coup_night/          # city map, unit tokens, radio log, momentum meter
    rule/, aftermath/
  scenes/
    main_menu.tscn, new_game.tscn, preparation.tscn, coup_night.tscn, ...
  tests/                 # built-in runner + unit tests for core/
```

### 12.4 Coup-night simulation
- `CoupNightSim` runs on a **fixed tick** (1 tick = 1 in-game minute), independent of
  frame rate. The UI calls `sim.advance(n_ticks)` according to speed; pause = 0 ticks.
- The city as a graph (`AStar2D` or own graph): nodes = locations/crossroads, edges = roads
  with travel time; blockades change edge cost.
- Order of each tick: orders → movement → seize/combat → information propagation → momentum →
  cascade checks → AI decisions → events.
- Combat: simple resolution based on strength, readiness, morale and fire authorisation. No
  tactical detail; the result mainly affects momentum.

### 12.5 Save/load
- The world is serialised as a dictionary → JSON (or `ResourceSaver` for `.tres`). Saving is
  allowed in turn-based phases; on coup night only autosave at the start (ironman option).

---

## 13. MVP scope (vertical slice)

**Goal:** one complete loop **Preparation → Coup night → Rule or Aftermath of failure** in a
single generated country, playable in 1–2 hours.

Included:
- Generation of a small region: 1 fully simulated home country (5 provinces, ~30 characters,
  ~15 units, 1 capital map with ~15 locations) and 2–3 lightly simulated neighbours (exile,
  sponsorship, simple reactions); 2 abstract superpower blocs; 2 regime types (personalist
  dictatorship, military junta).
- 1 group origin: **Officers' movement**.
- Preparation: ~10 actions, heat/evidence, recruitment, plan building, 3 triggers.
- Coup night: movement, seize, arrest, broadcast, blockade, negotiate; momentum + cascade;
  regime AI with an escape and a speech; 10 random events; 5 outcomes (without civil war).
- Rule: junta satisfaction, treasury, transition timer, 1 AI counter-coup (resolved by
  simplified auto-resolve in the MVP).
- Aftermath of failure: fates, trial, exile/underground (simplified), legend, purge wave.
- Placeholder graphics in the archival style, basic sound.

Excluded from the MVP: civil war, standoff (auto-resolved), other group origins, the
intelligence agency chief role, full simulation of neighbouring countries, defending a coup
night in real time, localisation, Steam integration.

---

## 14. Milestones
| # | Milestone | Contents |
|---|---|---|
| M0 | Project skeleton | Godot project, autoloads, folder structure, test framework, data loading |
| M1 | World generation | country, regions, characters, units, factions; debug viewer |
| M2 | Coup night prototype | city graph, units, orders, momentum + cascade, simple regime AI. **The most important milestone: test whether the night is fun.** |
| M3 | Preparation | actions, heat/evidence, recruitment, plan building, launch into coup night |
| M4 | Aftermath | outcomes → rule / failure branches, legend, purges, return to the loop |
| M5 | Vertical slice | balancing, UI in the archival style, sound, chronicle, save/load |

Coup night (M2) comes before preparation on purpose: it is the riskiest and most original
part of the design.

---

## 15. Open questions
Resolved in v0.2: pause (yes), player identity (rebel group leader → later intelligence
chief), world (fictional Cold War region), era (Cold War).

Still open:
1. **Leader death:** does the group continue under a successor (assumed in §10.1), or does
   the run end?
2. **Region size:** how many countries, and how many are fully simulated vs. background? *(later)*
3. **Run length:** does a run span decades from 1978, with bloc politics changing over time?
4. **Intelligence chief role:** trigger and scope. *(later)*
