# Game Design Document — Working Title: **PUČ**

*Version 1.1 (draft): the game is about running an intelligence service, in real time.*
*The previous coup-focused design is archived in `archive/coup-game-design-v0.3.md`.*

---

## 1. Vision

You are the chief of your country's intelligence service in a **fictional Cold War world**,
starting in **January 1978**. You recruit and run agents across the globe, read reports that
may be wrong or planted, run covert operations, hunt moles in your own service, and keep your
own government's trust, until the game ends at a fixed date.

The game is a **systemic sandbox**: there is no scripted story. The stories come from the
people in the simulation, such as a station chief with a drinking problem, an asset who is
secretly working for the other side, or a minister who wants your job.

Tone: dry, archival and information-heavy, in the spirit of Espiocracy. That game is a
genre neighbour, not a template: PUČ has its own world, systems and look (see §1.4).

### 1.1 Design pillars
1. **Information is never certain.** Every report has a source, an age and a reliability.
   Some are wrong, some are planted. The core skill is judging what to believe.
2. **People, not units.** Officers, assets, defectors and ministers are characters with
   traits, vices and motives (the 72 traits in `characters-traits-factions.md`). Their flaws
   are your leverage, and your own officers' flaws are your vulnerabilities.
3. **Every operation has blowback.** Exposure brings expulsions, scandals, retaliation and
   lost trust. Nothing is free.
4. **You serve a government that can turn on you.** Your own leader is both your customer
   and your biggest risk.
5. **Plausible, not historical.** A fictional world, but every mechanic is grounded in real
   intelligence practice from the Cold War.

### 1.2 Player fantasy
"I sit in a grey office in the capital. Telexes arrive from stations on four continents. One
of my best agents might be a double. The minister wants proof by Friday. The Eastern bloc
just expelled three of my officers. I have one decision to make before midnight."

### 1.3 Confirmed decisions
| Topic | Decision |
|---|---|
| Player role | **Chief of the intelligence service** of the player's own (fictional) country |
| Scope | **Global**: stations, operations and rivals all over the world |
| Time | Starts **Monday 2 January 1978**. **Real time with pause** and 4 speeds; internally the simulation steps one in-game hour at a time |
| Crises | Played on a zoomed-in map with finer time steps (§11) |
| End | The game ends at a **set date** (§12); the date itself is not chosen yet |
| World map | **Hand-made** once (§3.1); country details are generated each run |
| Home country | **Generated** each run |
| Coups | A **secondary** system: one kind of crisis and operation among many |
| Era | Cold War: telex, radio, telephone, couriers, dead drops, microfilm. No internet |
| Violence | Realistic: shown plainly as consequences, without glorification |
| Tone | Sandbox, no scripted story |

### 1.4 What makes PUČ distinct
- **A fictional world** with its own countries, blocs and history, generated per run.
- **Character-driven espionage:** detailed people with traits and vices, using the classic
  MICE recruitment motives (§6.3).
- **Domestic politics are half the game:** your relationship with your own government, rival
  services and the regime type.
- **The chief's desk:** domestic politics, people and uncertain information matter more than
  map control.

---

## 2. Core loop

Time runs continuously (real time with pause, speeds ×1 to ×4). The player can pause at any
moment to read reports and give orders. Things happen on their own schedule: an operation
takes 9 days, a cable arrives at 03:00, the minister wants an answer by Friday.

```
  ┌──────────────────────── CONTINUOUS TIME (pausable) ─────────────────────────┐
  │                                                                             │
  │   reports and cables arrive ──► the player judges them ──► decisions        │
  │          ▲                                                    │             │
  │          │                                                    ▼             │
  │   the world and rival services act ◄── operations run over days and weeks   │
  │                                                                             │
  │   daily: operations progress, heat changes, assets report                   │
  │   monthly: budget, government review, world news                            │
  │   yearly: budget allocation, recruitment of new officers                    │
  └──────────────┬──────────────────────────────────────────────────────────────┘
                 │ a crisis breaks out
                 ▼
       [ CRISIS: zoomed-in map, minute-level time ]  →  results feed back
```

The game auto-pauses on important events (configurable): a crisis, an agent arrested, a
government demand, an expulsion.

Long-term loop: build the service (people, stations, capabilities) → collect better
intelligence → serve the government better → get more budget and freedom → run bigger
operations → survive the consequences → reach the end date with the strongest legacy.

---

## 3. The world

### 3.1 A fictional globe
- The **world map is hand-made once** (geography, borders, cities) and is the same every run.
  Tools for making it: see `world-map-tools.md`.
- The **details of countries are generated each run** from a seed: names, regimes, bloc
  alignment, leaders, people, stability. Until the map exists, the engine generates countries
  without geography. *(The number of countries is not decided yet; the engine currently
  generates 12 without a map.)*
- **Current placeholder map:** 5 continents and 84 countries (`assets/map/`), until the
  hand-made map replaces it.
- **Cultures and blocs:** names come from 7 cultures: three Western (Anglo, Franco-Latin,
  Germanic-Nordic), two Eastern (Slavic, Magyar-Balkan) and two others (Sarric, Kwendan). Each
  continent gets a main and a second culture. A country's bloc follows its culture: Western-
  sounding countries mostly join the Western bloc, Eastern-sounding ones the Eastern bloc. See
  `characters-traits-factions.md` §7.
- **Two superpower blocs** (Western-style and Eastern-style) and a **non-aligned movement**,
  as in `data/blocs.json`. The superpowers have the strongest intelligence services in the
  game and are the main rivals or partners.
- Every country has: regime type, bloc alignment, stability, a **counter-intelligence
  strength** (how hard it is to operate there), the presence of foreign stations, and things
  worth knowing (military plans, weapons programmes, political intentions).
- **No macroeconomics.** Countries have no GDP, trade or economy simulation; that is not what
  the game is about. (A *person's* wealth still matters: it decides how well bribes work.)

### 3.2 Levels of detail
To keep a global simulation manageable:

| Level | Countries | Simulated |
|---|---|---|
| **Full** | Your home country | Characters, factions, institutions, cities, domestic politics |
| **Active** | Countries where you have a station or an operation | Key characters (officials, officers, journalists, foreign diplomats), local security service, targets |
| **Background** | Everyone else | Abstract values that change through events and world news |

A country moves from Background to Active when you open a station or run an operation there.
Its characters are generated at that moment, from the run's seed.

### 3.3 Your home country
**Generated every run**: regime type, bloc, leader, government, institutions, factions and
key people (see `characters-traits-factions.md`). It determines:
- How much freedom and budget you have, and who oversees you (parliament, party, the leader alone).
- Your rivals at home: military intelligence, the police, the party security organs.
- Your country's bloc alignment, and so who your allies and enemies are.

### 3.4 Characters
**Commanders and background members.** Not everyone is a full character. Each body of people
(your intelligence officers, the army command, the cabinet, the press, a superpower's service...)
is a **group** with **one named commander**, a full character with traits and a dossier, e.g.
*General Termaren Nees* for the Army High Command, plus **background members** who are names
only ("Captain Valar Dorberal"), with no traits or attributes. Heads of state and the player
are full characters. Group types are defined in `data/groups.json`. A background member can be
promoted to a full character later when they become important (e.g. recruited as an asset).

All important people are characters with attributes, traits and faction memberships
(`characters-traits-factions.md`). Main kinds:
- **Your officers:** station chiefs, case officers, analysts, technicians, department heads.
- **Assets:** foreigners (and citizens) who secretly work for you.
- **Targets:** officials, officers, scientists and diplomats you want access to.
- **Rivals:** officers of foreign services, the chiefs of rival services at home.
- **Your government:** the leader, ministers, overseers.


### 3.5 Hidden attributes and estimates
Characters' attributes are **hidden**. The player never sees numbers, only their service's
**estimate**, written in words:

> Loyalty to Regime: *probably low, perhaps very low*
> Courage: *unknown*
> Public Reputation: *almost certainly high*

- **How it works:** each attribute's range is split into five bands (very low, low, moderate,
  high, very high). The service holds an estimate (a best guess and an uncertainty). From it the
  game computes how likely the true value is to lie in each band, and describes the most likely
  band with the **words of estimative probability** that Sherman Kent proposed for CIA analysts
  in 1964: *almost certainly* (87%+), *probably* (63%+), *possibly* (40%+); below that,
  *unknown*. A second band is added ("perhaps moderate") when it is also plausible.
- **Opportunities** (§8.0), once accepted, bring a report with noisy observations of a few
  attributes. Each new observation narrows the estimate. Attributes that are easy to see
  (public reputation, piety, charisma) come back more accurately than hidden ones (loyalty, leak
  risk, honesty). Each attribute's `observability` is set in `data/character_attributes.json`.
- **Starting knowledge:** the Director knows themselves exactly. The service has a vague file on
  important people at home. Abroad it only has the public picture (easily observed attributes).
- **Errors are possible:** an unlucky or bad report pulls the estimate the wrong way. Later,
  double agents and disinformation will feed deliberately false observations.
- **Debug:** the debug desk has a "Reveal true values" checkbox for development.
- **Code:** `core/intel/knowledge.gd` (estimates), `core/intel/likelihood.gd` (words),
  `core/intel/opportunity_system.gd` (opportunities and reports),
  `core/intel/starting_knowledge.gd` (what is known on day one).
- **Secret traits:** every trait is either **public** (War Hero, Pious, Orator: anyone can know
  it) or **secret** (Corrupt, Womanizer, Addict, Treacherous...). Secret traits are hidden until
  an opportunity discovers them. 27 of the 72 traits are secret (`"visibility"` in
  `data/traits.json`).

---

## 4. The agency

### 4.1 Structure
The service is organised into **directorates**, each led by a character:

| Directorate | Role |
|---|---|
| **Foreign Intelligence** | Stations abroad, human sources (HUMINT) |
| **Counter-Intelligence** | Finding foreign spies at home and moles inside the service |
| **Analysis** | Turning raw reports into assessments for the government |
| **Technical** | Signals interception (SIGINT), codes, forgery, surveillance equipment |
| **Special Operations** | Covert action: sabotage, influence, paramilitary operations |
| **Administration & Security** | Personnel, vetting, budget, internal security |

### 4.2 Resources
| Resource | Use |
|---|---|
| **Budget** | Set by the government each year; pays salaries, stations, operations, payments to assets |
| **Officers** | Limited and slow to train; every operation needs people |
| **Government trust** | Your political capital. Low trust means budget cuts, interference, dismissal |
| **Reputation** | How foreign services see you: affects liaison and how much your rivals respect you |
| **Capabilities** | Investments that unlock or improve things (a training school, listening posts, a forgery lab, a code-breaking unit, a radio monitoring station) |

### 4.3 Officers
- Recruited each year from a candidate pool (soldiers, students, police, party members),
  then trained.
- They gain **experience** and **specialisations** (handling assets, surveillance,
  analysis, a regional or language specialism).
- Their traits matter: a *Heavy Drinker* station chief leaks, a *Womanizer* falls for a
  honey trap, a *Paranoid* head of counter-intelligence starts a destructive mole hunt.
- Officers can be promoted, sidelined, fired, retired, killed, arrested abroad, or recruited
  by the enemy.

---

## 5. Stations and networks

### 5.1 Stations
A **station** is your presence in a foreign country. Types:
- **Legal station:** officers under diplomatic cover in your embassy. Safer (diplomatic
  immunity: if caught, they are expelled, not jailed), but watched closely by the host
  country.
- **Illegal network:** officers under false identities, with no link to the embassy. Hard to
  detect, but if caught they go to prison or worse.
- **Liaison office:** an official partnership with a friendly service.

Each station has a chief, officers, a budget, a **cover strength** and a **heat** level (how
much attention the local security service is paying).

### 5.2 The host country fights back
Every country's counter-intelligence watches foreign stations. As heat rises: surveillance
of your officers, assets arrested, officers declared *persona non grata* and expelled, and
in hostile countries officers arrested, swapped or killed.

---

## 6. Assets (human sources)

### 6.1 The recruitment cycle
Based on the classic real-world cycle:
1. **Spotting:** find people with access to what you want to know.
2. **Assessing:** learn their traits, vices, motives and vulnerabilities.
3. **Developing:** build the relationship over several weeks.
4. **Recruiting:** the pitch. It can be accepted, refused, or reported to their service.
5. **Handling:** meetings, dead drops, payments, tasking. Every contact carries risk.
6. **Ending:** retire them, extract them to safety, or lose them (arrested, turned, killed).

### 6.2 Asset properties
| Property | Meaning |
|---|---|
| **Access** | What they can report on (e.g. military plans, the minister's office, the party's secret decisions) |
| **Motivation** | Why they work for you (§6.3) |
| **Reliability** | How accurate their reports are, as far as *you* know |
| **Loyalty** | How committed they are to you; drops with stress, bad handling or late payments |
| **Exposure** | How close their own service is to catching them |
| **True allegiance** | Hidden: they may be a **double agent** controlled by the other side |

### 6.3 Motivation: MICE
The classic intelligence framework for why people betray:
- **Money:** greedy, in debt, a gambler. Cheap to start, demands keep growing, can be outbid.
- **Ideology:** idealists who believe in your side or hate theirs. The most reliable, but they
  leave if disillusioned.
- **Coercion:** blackmail with compromising material. Fast, but they resent it and are
  likely to betray.
- **Ego:** vain, passed over, wants to be important. Flattery and recognition work.

The 72 character traits feed this directly (Greedy, Gambler and Corrupt for Money; Idealist
for Ideology; Womanizer, Addict and Corrupt for Coercion; Vain, Ambitious and Arrogant for Ego).

### 6.4 Walk-ins and defectors
People sometimes approach you on their own: a walk-in at the embassy, a defector at a border.
Each one is a decision: **genuine, or a plant by the other side?** Accepting a fake defector
poisons your intelligence. Rejecting a real one loses a treasure.

---

## 7. Intelligence and information

### 7.1 Government requirements
Your government gives you **requirements** (tasks): "What is the neighbouring army planning?",
"Who is funding the opposition?", "Will the Eastern bloc sell us fighter jets?". Answering
them well and on time builds trust. Ignoring them costs it.

### 7.2 Collection
| Source | 1978 means | Strengths and weaknesses |
|---|---|---|
| **HUMINT** | Assets, officers | Deep access to intentions; slow, risky, can be fooled |
| **SIGINT** | Intercepting radio and telex, phone taps, code-breaking | High volume, hard to hide; needs technical investment, encrypted traffic needs breaking |
| **Open sources** | Newspapers, radio, official statements, diplomats' gossip | Cheap and safe; shallow and sometimes propaganda |
| **Liaison** | Shared intelligence from allied services | Cheap; they choose what to share and may manipulate you |
| **Imagery** | Bought or shared from a superpower partner | Rare and expensive in 1978 |

### 7.3 Reports
Each **report** has: a source, a date, a topic, the content, and a **grade**. Grades use a
standard of the period, the two-part "Admiralty code":
- **Source reliability:** A (completely reliable) … F (cannot be judged).
- **Information credibility:** 1 (confirmed by other sources) … 6 (cannot be judged).

The player sees the grade the system *believes*, not the truth. A report can be:
- **True**, **partly true**, **out of date**, **wrong** (honest mistake), or **disinformation**
  (deliberately planted by a rival service).

### 7.4 Analysis and assessments
- Link related reports together. Corroboration from independent sources raises confidence.
- Write **assessments** for the government: you choose what to say and how confident to be.
- Being right builds trust. Being confidently wrong damages it badly. Telling the leader what
  they *want* to hear is tempting and has its own consequences.

---

## 8. Operations

### 8.0 Opportunities, not a mission menu
The player does **not** pick missions from a list. **Opportunities come to the service**:

> *A Talkative Waiter: General Termaren Nees.* A waiter at the Officers' Club says the general
> dines there most evenings and talks freely after a few drinks. The waiter will report what
> they overhear. *Takes 10 days. Expires 14 January 1978.*

- New leads appear over time (currently a 40% chance per day, at most 6 open at once).
- Each concerns one person, **expires** if ignored, and can be **accepted** or **declined**.
- Leads come up more often around people who **really have the matching secret** (a bank clerk
  lead favours the corrupt, the greedy and gamblers), but also around innocent people, so a lead
  alone proves nothing.
- An accepted lead runs for its duration and then delivers a **report**: noisy observations of
  some hidden attributes, and a chance to discover secret traits. Reports are kept and shown in
  the person's dossier.
- Templates live in `data/opportunities.json`; see `characters-traits-factions.md` §6.
- Later, the operations below will also arrive as opportunities (a defector at the embassy, a
  chance to plant a microphone, an exposed rival officer), not as a menu.


### 8.1 Structure
Every operation has: a **target** (country, character, organisation), **assigned officers
and assets**, a **budget**, a **duration** in days, a **risk** and a **deniability** level.
It resolves with one of these outcomes:

| Outcome | Effect |
|---|---|
| Success | Goal achieved |
| Partial success | Some of the goal, some cost |
| Failure, undetected | Nothing gained, nothing lost (except time and money) |
| Failure, exposed | Diplomatic incident, people arrested or expelled, a scandal |
| Blowback | Unexpected consequences later (the target's service retaliates, the story leaks years later) |

### 8.2 Operation types (initial list)
| Category | Operations |
|---|---|
| **Collection** | Surveillance, phone tap, burglary (to photograph documents), recruitment pitch, dead-drop network, debriefing a defector |
| **Counter-intelligence** | Surveillance of foreign diplomats, double-agent operations, feeding disinformation, mole hunt, arrest of a spy network |
| **Influence** | Planting stories in foreign press, funding parties, unions or newspapers, forged documents, propaganda radio |
| **Covert action** | Sabotage, arms deliveries to rebels, training foreign forces, supporting or preventing a coup *(secondary)* |
| **Special** | Exfiltration of an asset, rescue or swap of a captured officer, honey trap, kidnapping, assassination |

Violent operations (kidnapping, assassination) are possible and treated realistically: they
are hard, they are traced back far more often than planned, and their consequences are severe
(foreign retaliation, scandal, loss of allies, trials).

### 8.3 Deniability
Operations can be run directly, through deniable cut-outs, or through mercenaries, criminals
or allied services. More deniability means less control and more ways for things to go wrong.

---

## 9. Counter-intelligence: the enemy inside

- **Foreign services operate in your country** the same way you operate in theirs. Their
  officers in embassies, their assets in your ministries.
- **Moles in your service:** any of your officers may have been recruited by a rival. They
  leak your operations, burn your assets and feed you disinformation.
- **Mole hunts:** investigate suspicious patterns (operations that keep failing, assets that
  keep getting arrested). A **paranoid** hunt can wreck your own service by accusing
  innocent people, which is a real historical lesson.
- **Defectors from your side:** an officer may flee to the enemy, taking secrets with them.
- **Vetting:** checks on new recruits. More thorough vetting is slower and costs more.

---

## 10. Home politics

### 10.1 Your government
- The **leader** and key ministers are characters with traits and agendas.
- The **regime type** (`data/regime_types.json`) decides the rules:
  - Democracy: parliamentary oversight, press scandals, courts, budget debates.
  - Dictatorship: the leader's personal favour, no oversight, but a paranoid leader may
    purge you.
  - One-party state: party control, commissars, ideology tests.
- **Government trust** rises with accurate, useful intelligence and successful operations, and
  falls with scandals, failures and surprises ("why didn't you warn us?").

### 10.2 Rival institutions
Military intelligence, the police and party security compete with you for budget, influence
and the leader's ear. They can take your responsibilities, spy on you, or be outmanoeuvred.

### 10.3 Dangerous options
- **Political use of the service:** spying on domestic opponents for the leader. It gains favour,
  creates scandals, and taints your legacy.
- **Coups at home *(secondary)*:** you may uncover a coup plot against your government. Stop
  it, let it happen, or join it. If the government changes, you may lose your post or gain more power.
- **Dismissal:** if trust falls too low, or a scandal is too large, the government removes
  you. This ends the run early (§12).

---

## 11. Crises (real time with pause)

Some events pause the main game and are played on a zoomed-in city or area map, where time
runs in minutes instead of hours (still with pause and speeds). Each crisis is short (minutes
to hours of in-game time).

| Crisis | Example |
|---|---|
| **Exfiltration** | Get a burned asset out of a hostile capital before the border closes |
| **Defector walk-in** | A foreign officer at your embassy door; the host police are on the way |
| **Arrest operation** | Roll up a spy network in your capital in one night before they warn each other |
| **Hostage or hijacking** | A 1970s-style hijacking or embassy siege |
| **Prisoner swap** | An exchange on a bridge where either side may cheat |
| **Coup night** *(secondary)* | A coup at home or abroad; uses the momentum and cascade model from the archived coup design (`archive/coup-game-design-v0.3.md` §5) |

Shared crisis mechanics: a map with locations and routes, your teams as tokens, a clock,
incomplete and delayed information, enemy teams acting on their own, and outcomes that feed
back into the main game.

---

## 12. End of the game

- The run ends at a **fixed end date** *(not chosen yet; 31 December 1991 was rejected)*. Until
  it is chosen, the engine runs without an end (`GameSession.end_date = null`).
- It ends earlier if the player is **dismissed, arrested or killed**, or if the home country's
  government falls and the new one removes the chief.
- At the end, the game produces a **declassified file** about your tenure: key operations,
  major successes and failures, scandals, your country's security and position in the world,
  the fate of your officers and assets, and a final legacy score.

---

## 13. Coups as a secondary system

The research in `coup-research.md` and `failed-coups-and-aftermath.md` stays relevant, but
coups are now one feature among many:
- **Abroad:** a covert-action operation to support or prevent a coup in another country,
  using the conspiracy, momentum and cascade model in simplified form.
- **At home:** a coup plot against your government that you may discover through
  counter-intelligence (§10.3).
- **World events:** coups happen elsewhere and change countries, alliances and your stations.

---

## 14. UI and art direction
- **Look:** Cold War archive. Paper dossiers, typewriter fonts, stamps, telex printouts,
  muted colours with a red accent (`ui/common/palette.gd`).
- **Main screen:** the **world map** in the style of a relief atlas (built, with a placeholder
  map): hillshaded terrain, muted country colours, dark borders, letter-spaced labels, red
  hatching for unrest, on a slightly tilted plane. Map modes: political, blocs, stability.
  Drag to pan, wheel to zoom, click a country. Details in `world-map-tools.md`.
- **The chief's desk** (currently the debug desk): inbox of reports, opportunities, and
  dossiers of people.
- **Dossiers:** every character has a card with a photo or silhouette, known and unknown
  ("???") information, and the reliability of what you know.
- **Crises:** a dark operations map, teletype log, ticking clock.
- **End:** the declassified file, styled as a released archive document with redactions.

---

## 15. Technical design (Godot 4.6, GDScript)

Unchanged principles from milestone M0 (see `README.md`):
- The simulation (`core/`) is separate from the UI (`ui/`).
- All randomness goes through the seeded `GameSession.rng`.
- Content lives in `data/*.json`.
- The global `EventBus` connects systems and the UI.

Game modes (`core/phases/game_phase.gd`):
| Mode | Meaning |
|---|---|
| `CAMPAIGN` | The main game, running in real time with pause |
| `CRISIS` | A real-time crisis is running |
| `GAME_OVER` | The run has ended (end date, dismissal, death) |

### 15.1 The engine (built)
| Part | File | Role |
|---|---|---|
| Session | `core/session/game_session.gd` | All saved state: seed, RNG, `tick` (hours since start), date, mode, end date, world, scheduler |
| Simulation | `core/engine/simulation.gd` | Advances the session one hour at a time; calls systems `on_hour/on_day/on_month/on_year`; dispatches scheduled events to handlers |
| Scheduler | `core/engine/scheduler.gd` | Saveable queue of future events (`{id, tick, type, data}`), e.g. "operation X finishes at tick 4120" |
| Real-time clock | `core/autoload/game_state.gd` | Turns real seconds into in-game hours by speed (1, 4, 12, 48 hours per second); pause stops it |
| World | `core/world/world.gd`, `country.gd`, `core/characters/character.gd` | Countries and characters with ids, saveable |
| Generation | `core/generation/*.gd` | Names from cultures, characters from roles, the world from a seed |

**Why step-based under real time:** the simulation only ever advances by whole hours, so the
same seed and the same orders always give the same result, no matter the frame rate or
speed. This makes bugs reproducible and allows automated balancing runs.

**How a new system plugs in:** write a class with `on_day(sim)` (and/or the other hooks),
register it in `GameState._set_session()` with `simulation.add_system()`. For things that
happen at a specific time, call `sim.schedule_in(hours, "event_type", data)` and register a
handler with `sim.register_handler("event_type", callable)`.

### 15.2 Planned structure of `core/`
```
core/
  world/          countries, blocs, levels of detail
  characters/     characters, traits, factions, generation
  agency/         directorates, officers, budget, capabilities
  stations/       stations, heat, cover
  assets/         recruitment cycle, MICE, handling, double agents
  intel/          reports, grades, requirements, assessments
  operations/     operation types, resolution, blowback
  counterintel/   foreign services at home, moles, vetting
  politics/       government, trust, rival institutions
  crisis/         real-time crisis simulation (fixed tick)
  ai/             rival services, world events
```

---

## 16. First playable version (MVP)
**Goal:** a few in-game years that are fun to play, showing the core loop.

Included:
- A small generated world (home country + about 8 foreign countries + 2 superpowers).
- Your agency with 3 directorates (Foreign Intelligence, Counter-Intelligence, Analysis).
- Legal stations, the asset recruitment cycle with MICE, double agents.
- Reports with reliability grades, true and false, and simple assessments for the government.
- About 10 operations, with exposure and blowback.
- One rival superpower service acting against you, and one at home.
- Government trust, yearly budget, dismissal.
- One crisis type in real time (proposed: **exfiltration**).
- End date and the declassified file.

Not in the MVP: illegal networks, SIGINT and code-breaking, the full world, coups,
assassinations, other crisis types.

## 17. Milestones
| # | Milestone | Contents |
|---|---|---|
| M0 | Project skeleton | **Done.** Godot project, save/load, RNG, calendar, data loading, tests |
| — | Content | **Done.** 72 traits, 19 attributes, 37 factions |
| E | Engine | **Done.** Real-time clock with pause/speeds, hour-step simulation, scheduler |
| M1 | World and characters | **Done (first version).** Countries, leaders, home-country people, the player; debug viewer. Geography waits for the map |
| M2 | The agency | Directorates, officers, budget, stations |
| M3 | Assets | Recruitment cycle, MICE, handling, exposure, double agents |
| M4 | Intelligence | Reports, grades, truth vs. belief, requirements, assessments |
| M5 | Operations and counter-intelligence | Operation types, resolution, blowback; rival service AI |
| M6 | Government | Trust, budget, rival institutions, dismissal, end of game |
| M7 | Crisis prototype | Real-time exfiltration |
| M8 | Vertical slice | Balancing, the desk UI, sound, declassified file |

## 18. Open questions
1. **End date:** which date? (31 December 1991 was rejected.)
2. **World map:** to be made by hand; see `world-map-tools.md` for tools.
3. **Number of countries** in the world.
4. **Speeds:** are 1 / 4 / 12 / 48 in-game hours per real second the right feel? Easy to tune.
