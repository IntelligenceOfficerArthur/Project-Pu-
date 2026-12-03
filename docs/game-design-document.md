# Game Design Document — Working Title: **PUČ**

*Version 1.2 (draft): the game is about running an intelligence service, in real time.*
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
Notes from reading all of its dev diaries, with lessons for PUČ, are in
`docs/research/espiocracy-devlogs.md`.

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

> **Agreed direction (v1.2).** Three ideas carry the game: the **government sets your agenda**,
> **every actor pursues their own goals**, and **everything you do costs scarce resources**.
> They connect through one rule: **leads are traces of what actors are really doing.**

```
   GOVERNMENT ──sets──► AGENDA (what you are judged on)
                              │
   ACTORS pursue their goals  │      you choose which leads to follow,
   (generals, ministers,      ▼      paying MONEY · MAN-HOURS · RED TAPE
    rival services, cells) ──leave traces──► LEADS ──► results ──► stop, expose,
          ▲                                                       recruit, arrest
          │                                                              │
          └────────── actors react, plans advance or fail ◄──────────────┘
                              │
                     REVIEW: the government judges you against the agenda
                     → trust → next budget and red tape → or dismissal
```

Time runs continuously (real time with pause, speeds ×1 to ×4). The game auto-pauses on
important events: a new agenda, a review, a crisis, an arrest.

### 2.1 The agenda: what the government wants
The government tells you what to work on. You are judged on it.

- **When:** whenever a **new government** takes office (a new leader, a coup, an election),
  and at **regular reviews a few times a year** (proposed: every 4 months).
- **What:** one to three **priorities**, each with concrete objectives and a deadline:

| Priority | Example objectives |
|---|---|
| **Counter-terrorism** | Identify the cell behind the station bombing; prevent the next attack |
| **Counter-intelligence (defensive)** | Uncover two foreign agents; find the leak in the defence ministry |
| **Offensive intelligence** | Recruit a source in a named foreign government; learn a neighbour's military plans |
| **Regime security** | Find out who in the army is disloyal; watch the opposition leader |
| **Influence abroad** | Support a friendly faction in a neighbouring country |

- **Who decides what:** the agenda follows the government's character. A *Paranoid* leader
  wants regime security, a new government after a coup fears a counter-coup, a Western-aligned
  democracy cares about terrorism and Eastern agents, a junta about the opposition.
- **The review:** met objectives raise **trust**; missed ones lower it. Trust sets the next
  budget and the red tape you are granted. Too little trust and you are **replaced** (the run
  ends). A new government may also simply bring its own Director.

### 2.1a Built (milestone A)
- **Agenda:** two priorities per agenda, chosen by the regime and the leader's traits, from
  `data/agenda_priorities.json`: Regime Security, Counter-Intelligence, Political Watch, Foreign
  Intelligence (Counter-terrorism waits for terrorist actors). Each priority brings two
  objectives of three kinds: **file reports on N different people** of certain roles,
  **establish an attribute** of a named person (at least "probably" sure), **uncover N secrets**.
- **Review every 120 days:** +6 trust per met objective, −6 per missed one, +5 if all are met.
  New funds = 45k × (0.5 + trust/100); new red tape = trust/20 (at least 1). Below 15 trust the
  Director is **dismissed** and the run ends. Then a new agenda is set. The game pauses on a new
  agenda and on a review.
- **Leads favour the agenda:** people the open objectives are about come up more often as lead
  targets, because the service looks harder where the government wants it to.
- **Currencies:** start with 80k funds, 3 red tape, trust 50. Man-hours per week = size of the
  Intelligence Officers group × 6. Each lead has a cost in `data/opportunities.json`: money and
  red tape are spent when it is accepted, man-hours stay tied up until it reports. Red tape is
  scaled by the regime's `red_tape_multiplier` (a junta ×0.5, an established democracy ×1.5);
  leads about people abroad cost 1.5× the money.
- **Balance check (simulated year, 5 seeds):** following only relevant leads keeps trust at
  50–79; accepting everything affordable ends in dismissal in 3 of 5 runs.
- Code: `core/intel/agenda_system.gd`, `core/intel/service_state.gd`, costs in
  `core/intel/opportunity_system.gd`; UI text in `ui/common/service_text.gd`.

### 2.2 Actors: everyone wants something
The world does not wait for the player. Important characters and organisations are **actors
with goals**, and they act on them whether or not anyone is watching.

| Actor | Typical goal | What they do |
|---|---|---|
| Ambitious general | Seize power | Sounds out other officers, looks for a foreign sponsor, plans a coup |
| Ambitious minister | Become prime minister | Gathers dirt on rivals, courts the leader, undermines you |
| Your ambitious deputy | Take your job | Leaks your failures, builds a following inside the service |
| Opposition leader | Bring down the government | Organises protests, contacts the press and foreign embassies |
| Foreign intelligence service | Penetrate your country | Recruits your officials, plants false leads, runs double agents |
| Terrorist cell | Strike a target | Recruits, acquires weapons, scouts, attacks |
| Corrupt official | Get rich | Sells favours, sometimes to foreign services |

- Goals come from **traits, factions and position**: *Ambitious* + *Ruthless* + commands troops
  = a potential coup plotter. *Greedy* + access to secrets = a target for foreign services.
- Each actor's goal is a **plan in steps**. Every step takes time, needs means (allies, money,
  weapons) and **leaves traces**. If nobody stops it, the plan completes: the bomb goes off, the
  coup is launched, the minister replaces you.
- Actors react to each other and to you: an alerted plotter goes quiet or strikes early; a
  foreign service whose agent was arrested retaliates.
- The player sees none of this directly, only its traces (§2.3).

### 2.2a Built (milestone B)
**Treason is a big leap.** Ambition alone leads to legal intrigue. Treason needs everything to
line up at once (`core/actors/motives.gd`, true values, hidden from the player):

| Step | Condition |
|---|---|
| **Grievance** (0–100) | Each month drifts toward a baseline from ambition and disloyalty (Vengeful and Arrogant raise it, Humble and Content lower it), with noise. A **career setback** (4% a month per person) adds 25. |
| **Coup readiness** | 0.3 × ambition + 0.4 × disloyalty + 0.3 × grievance, plus traits (Treacherous +15, Ruthless +8...; Loyalist −25, Honest, Cautious, Cowardly, Content −10...). |
| **Starting a coup plot** | Readiness ≥ 72 **and** grievance ≥ 65 **and** courage ≥ 45, then only a 12% chance a month. One plot at a time. |
| **Joining a plot** | Readiness ≥ 58 (± a little luck). Refusers may report it (70% if Loyalist or Honest, 30% otherwise). |
| **Selling out to a foreign service** | Espionage readiness ≥ 68: disloyalty, bribe susceptibility, blackmail vulnerability, plus vices (Greedy, Gambler +10, Treacherous +15, Corrupt, Addict...) and +12 if they have a secret that can be used for blackmail; Loyalist −30, Incorruptible −35. |

**Plans** (`data/actor_plans.json`, `core/actors/actor_system.gd`), each step taking weeks:
- **Undermining the Director** (intrigue, not treason): an ambitious minister, your deputy or
  the head of military intelligence collects your failures, lobbies the leader, then pushes:
  trust −10. Only when trust is below 55; brushed off if trust is 60 or more by then; cooldowns.
- **Coup plot:** sound out friends → form the conspiracy (approach the three likeliest allies)
  → maybe find a foreign sponsor → prepare units → launch. Each step can fail: the plotter
  loses their nerve (5%, 15% if Cautious or Cowardly), a refuser reports it, preparations leak.
  Launch succeeds with 25% + 12% per conspirator + popularity with troops + sponsor − the
  regime's coup-proofing (10–80%). **Success:** the plotter becomes head of state (a junta if
  military), the old leader flees, a **new government sets a new agenda**, and the Director is
  kept (45%, trust reset to 40) or replaced (the run ends). **Failure:** plotters arrested,
  trust −10 ("why no warning?"). Exposed by others: trust −5.
- **Recruiting an official:** a superpower service of the other bloc studies a target (chosen
  by vulnerability), approaches them, and if they accept runs them as an agent: each month a
  15% chance of a leak (trust −2 for now). Refusers may report the approach.
- Every step leaves a **trace** (`data/traces.json`: night meetings, embassy contact, unusual
  payments...), recorded for milestone C. Public outcomes appear as **news** in the reports.
- **Debug:** with "Reveal hidden truth" ticked, dossiers show grievance, readiness and secret
  employers, and the desk's **Plots** button lists every plan with its log.
- **Balance (3 simulated years × 10 worlds):** coup plots appeared in 1–2 worlds and mostly fell
  apart on their own; about 1 in 7 foreign approaches succeeded (one or two traitors per world);
  dismissals rose from 2 to 3 in 10 compared with no actors, i.e. real but fair pressure.

### 2.2b Needs, motivation and actions (built)
Inspired by how Espiocracy describes its actors ("allostatic forecasters", Dev Diary #37), but
built our own way: rules and data instead of trained models, plus actors who learn from
their own experience.

- **Three needs**, 0-100, always *computed from the world*, never set by actions
  (`core/actors/needs.gd`): **survival** (being watched, fear after arrests around them,
  being in a treason plot, a dictatorship's dislike of their faction, poor health, a
  coming crackdown), **growth** (ambition and grievance against their rank and influence, a
  government about to fall, the Director's chair coming free) and **impact** (their faction
  against the regime: liberals and the press under a dictatorship, officers under a
  democracy, minorities and communists; disloyalty; idealism; a troubled country).
- **Weights** from traits and attributes (cautious and paranoid people weigh survival,
  ambitious and greedy ones growth, idealists and the pious impact).
  **Motivation** = sum of weight x (need/100)^2, scaled to 0-100; from 6 up, a person may
  act that month (more likely the higher it is).
- **Forecast**: each month the country's outlook (will the government fall? a crackdown?
  will the Director be replaced?) is computed; people see it according to their position
  (a minister sees a lot, a cleric little) and competence, with noise.
- **15 actions** (`data/actor_actions.json`): lie low, flee abroad, seek a protector, betray
  the plot, lobby for promotion, build a following, enrich themselves, undermine the
  Director, offer secrets to a foreign power, speak out, organise protests (a strike),
  leak to the press (a leak case), push for a hard line, push for reform, plot a coup.
  Each has predicted effects on the three needs, adjusted by the situation (watched, in a
  plot, dictatorship, the outlook, stability), trait bonuses and gates (the coup and treason
  gates of 2.2 still apply: a coup is still a big leap). The person picks the action that
  best serves their weighted needs; less competent people judge worse (more noise).
- **Experience**: a month later the person sees whether their needs eased, and remembers it
  per action; next time that memory counts. People learn what works for them.
- Actions change the world: traces the service can notice (lobbying, unusual payments,
  bitter talk, embassy contact), news, stability, oppression of minorities, events (strikes,
  leaks), plans, a defection or a flight abroad. **Arrests frighten** those close to the
  arrested (same faction or same plot), who may then lie low, flee or betray the plot.
- Over a year, about 10-12 actions in a home cast of a dozen people. The developer view (F12)
  shows each person's needs, outlook, fear, influence, what they did and what they learned.

### 2.3 Leads are traces
Opportunities (§8.0) are no longer random. **Each real lead comes from something an actor
actually did**: the general's driver noticed night meetings *because the general is meeting
plotters*; the bank clerk saw odd payments *because a foreign service is paying an official*.

- **Noise:** some leads are harmless coincidences.
- **Plants:** rival services and clever actors create **false leads** and feed **false
  information** to waste your resources or point you at the innocent.
- **Follow-ups:** what one lead reveals opens the next ("he is in debt" → "his bookmaker could
  be persuaded"), so an investigation becomes a chain of decisions.
- **Risk:** following a lead can go wrong: the source is caught, the target is alerted, your
  officers are exposed, a scandal breaks.

### 2.3a Built (milestone C)
**Where leads come from** (`core/intel/opportunity_system.gd`):
| Source | How |
|---|---|
| **Signs of real activity** | When an actor's plan step leaves a trace, the service may notice it: chance = the trace's visibility (`data/traces.json`, 0.25–0.5) × 1.5 if the agenda is about that person × 0.5 if they are Cunning or Cautious × 0.3 if they know they are watched. The lead describes the sign ("Night Drives", "The Side Door", "Unexplained Money"...). |
| **Noise** | The same sign leads also appear at random about innocent people (low weight), with harmless explanations when followed up. |
| **Plants** | Each month, each superpower service of the other bloc has a 10% chance to plant a false sign about a loyal, important person. Following it produces convincing but false evidence. |
| **Follow-ups** | A confirmed sign opens new leads: *Watch the Meeting Place* (photographs fellow conspirators), *Tap the Private Line* (how far the plot has gone), *Follow the Money* (who is paying). A discovered vice (Gambler, Greedy, Corrupt) can open *Unexplained Money*. |
| **Government requests** | Each "establish" objective comes with a *Government Request* lead about that person and that attribute. |

**Results follow the hidden truth at the moment the lead reports.** A real sign is confirmed
about 70% of the time (× the lead's quality); an innocent person is usually cleared with a
harmless explanation, with a 10% chance of a faint false suspicion; a planted lead is always
"confirmed".

**Suspicions** (`Knowledge.suspicions`, `data/suspicions.json`): *conspiring against the
government*, *working for a foreign service* (with the country), *intriguing against the
service*. Each confirmation adds a piece of evidence with a weight (0.35–0.7); pieces combine
as independent evidence (1 − Π(1 − w)). Shown in Kent's words: faintly, possibly, probably,
almost certainly.

**Risk:** every lead has a risk (0–25%). The real risk is higher if the target is Paranoid or
Cunning, or already alerted; the player only sees the lead's own risk in words (none, low,
moderate, high). A mishap gives no intelligence, **alerts the target for 90 days** (their plans
lie low and their traces are noticed less), and intrusive work at home (phone taps, bank and
medical records, watching people) may become a **press scandal** in a democracy (50%, trust −4).

**Agenda:** new objective type *follow up N signs of …* (disloyalty, contact with foreign
services, plotting or intrigue); a confirmed sign also counts as an uncovered secret;
"establish" objectives are met at 50% confidence; **expectations rise** with each term (report
counts every 3 reviews, secrets and signs every 4, capped).

**Balance (3 simulated years × 10 worlds, a player who follows agenda leads and every sign):**
no dismissals, trust between 32 and 100; 8 of 9 real traitors ended up suspected "probably" or
more; 4 innocents were wrongly suspected, mostly through planted leads.

### 2.3b Built (milestone D): acting on suspicions
The Director can give **orders** (`data/actions.json`, `core/intel/action_system.gd`). An order
is only possible where the service has grounds (some suspicion), but the **outcome follows the
truth**:

| Order | Possible when | Guilty | Innocent |
|---|---|---|---|
| **Arrest** (10 days) | any suspicion | Confession; a plot loses its leader (collapses) or a member; accomplices are named and go quiet; a spy network is broken and its service **retaliates** (more planted leads for 6 months). Confidence +6 (+4 more for a plot's leader). | Released after questioning; their suspicions are cleared and any planted evidence against them is struck off; confidence −8 (−12 in a democracy, where it reaches the papers); **they and everyone sharing a faction with them grow resentful**, which can feed future plots. |
| **Turn** (14 days) | suspected foreign agent | May become our **double agent** (more likely if Cowardly, Greedy, a Gambler or an Opportunist; less if Brave, Stubborn or an Idealist): leaks stop, and each month they may name another agent of the same service or expose one of its planted reports. 5% a month they are found out and vanish. If they refuse, they **flee abroad**. | Nothing to turn; they resent it; confidence −2. |
| **Warn the leader** (3 days) | suspected plot or intrigue | Plot: the government arrests them and purges the army (more resentment among officers); confidence +8. Intrigue: their complaints lose weight; +3. | The government finds nothing (confidence −6) or, if the leader is Paranoid, arrests them anyway (a false arrest). Intrigue: the leader finds it petty (−4). |
| **Re-examine the source** (14 days) | a report with a sign or a confirmation | A planted report is **struck from the files** and its suspicions withdrawn. | The report holds up. |

Arresting senior people (ministers, generals, chiefs, unit commanders) costs more red tape.
Orders tie up man-hours while they run.

**Balance (10 worlds × 3 years):** a careful player who acts only at "probably" gave 10 orders
against the guilty and 8 against the innocent (mostly planted evidence) and was never dismissed;
a trigger-happy player who acted on any suspicion gave 306 orders against the innocent and was
dismissed in all 10 worlds.

### 2.4 Currencies: everything costs something
Choices matter because resources are scarce. Three currencies:

| Currency | What it is | Where it comes from | What uses it |
|---|---|---|---|
| **Money** | The service's budget: salaries, payments to sources, equipment | Granted at each review, scaled by trust | Bribes, paying assets, operations abroad, technical work |
| **Man-hours** | Your officers' time. A fixed weekly capacity, set by how many officers you have | Hiring and training officers (slow) | Every running lead ties up man-hours until it ends |
| **Red tape** | Authorisations and political goodwill: signatures from ministers, judges, the leader | Granted at reviews, earned by meeting the agenda and doing favours | Intrusive or risky actions: phone taps, arrests of officials, operations abroad, anything that could cause a scandal |

- How much red tape an action needs depends on the **regime**: a democracy demands warrants
  for everything; a dictatorship asks for little paperwork but the leader's mood is everything.
- **Government trust** is not spent; it is the meter that decides how much money and red tape
  you get, and whether you keep your job.

### 2.6 Events and case files (built)
Things now happen on their own (`StorySystem`, `data/world_events.json`): about three
events a month, at home and abroad. Each is reported as news and changes something.

| Event | Where | What it does |
| --- | --- | --- |
| A walk-in | home | a hostile officer asks for asylum; opens a case |
| Minority unrest | home (needs a minority; x unrest) | stability -2; opens a case |
| A bombing | home | stability -3, trust -1; opens a case |
| A leak to the press | home | trust -1; opens a case |
| A border incident | home (needs an old enemy) | stability -1; opens a case |
| An assassination attempt | home | stability -2; opens a case |
| A general strike | home | stability -2; a lead on a union leader |
| A scandal | home | the accused official's grievance +20 |
| An officer defects | home | trust -3, one officer fewer |
| Diplomats expelled | home | trust -1 |
| A coup abroad | abroad, unstable countries | a junta and a new leader |
| A leader dies | abroad | a successor |
| A crackdown abroad | abroad, on a minority | oppression rises there |
| A great-power crisis | abroad | for 90 days hostile services plant false leads x1.5 |

**Case files** (`data/threads.json`) replace loose leads for the big stories. Each has a
hidden truth (is the defector genuine? who planted the bomb?), drawn when the file opens and
consistent with the world (a defector can only name a real agent if one exists; a bomb can
only be the work of plotters if a plot is under way). Each stage offers 2-3 decisions with a
cost and a duration; the outcome depends on the hidden truth, can name suspects (as
intelligence reports that can be re-examined), change trust and stability, or lead to the next
stage. A decision not taken by the deadline is taken by default (usually the cheapest and
worst). Opening a case pauses the game.

| Case | Hidden truth | Decisions |
| --- | --- | --- |
| The walk-in | genuine (60%) or sent to deceive | debrief / test first / hand back |
| Minority unrest | an armed cell inside (35%)? | informers / police / talks; then raid or keep watching |
| The bombing | minority militants, the old enemy, leftists, provocateurs of a coup plot, a foreign service | round up the usual suspects / proper investigation |
| The leak | a foreign agent, a rival undermining the Director, or a clerk | canary trap / lean on the editor / let it go |
| The border incident | our own side fired first (35%)? | find out / endorse the army |
| The assassination attempt | plotters, the old enemy, militants, or a lone gunman | investigate / leave it to the police |

Signs about the same person at home are kept in a **suspect file** ("File: General X"),
which collects the leads and their reports and closes after 120 days without news.
Random noise leads are rarer than before (30% a day instead of 50%), since events and cases
now bring work. Home stability recovers by 1 a month up to 55 after shocks.

Balance check (10 seeds, 3 years, a player who takes the first affordable decision in every
case and acts on suspicions at "probably"): 1 dismissed, 6 orders against the guilty and 7
against the innocent.

### 2.4a Warrants (built, replaces the old red tape)
Red tape is now **warrants**: the signatures the government gives the service each month
for intrusive work **at home** (taps, searches, surveillance, arrests). They are granted on
the 1st of every month and unused ones lapse. Work abroad needs none.

| Regime | Warrants a month |
| --- | --- |
| Established democracy | 4 |
| Fragile democracy | 5 |
| Monarchy | 6 |
| Junta, one-party state, personalist dictatorship | 8 |

Plus 2 if the government's confidence is strong, 1 if firm, minus 1 if almost gone; plus or
minus the country's traits ("Few questions asked" +3, "A watchful parliament" -1) and the
Director's background (party official +2, army officer +1, career officer -1). At least 2.
Reviews no longer hand out red tape; expanding a directorate costs only money.
The top bar shows "Warrants 3/5": left this month / granted this month.

### 2.7 On the map (built)
- **Event markers:** news and case results with a place (a bombing in the capital, a coup
  abroad, marches in a minority province, an expulsion) appear as small red-bordered notes
  pinned to the map for 30 days. Clicking one opens its case or report on the desk.
- **Actor bar:** clicking a country shows five icons at the bottom centre: Government,
  Military, Security, Companies, People, each with the number of known people. Clicking an
  icon lists them; clicking a name opens the person's file on the desk.

### 2.5 What a session feels like (target)
> January 1978. The new President's first agenda: *regime security* and *uncover foreign
> agents*, review in April. You have 40 man-hours a week, a modest budget and little red tape.
> Leads arrive: a waiter at the Officers' Club, an embassy walk-in, odd payments at the National
> Bank. You can afford three. The walk-in might be a plant. The phone tap would need the
> Interior Minister's signature, and he is one of your suspects. In March, General Nees's
> driver reports night meetings. Do you spend your last red tape on a tap, or recruit the
> driver for money? In April the review comes: one agent found, the army question still open.
> Trust holds, barely. And somewhere, Nees's plan moves one step closer.

---

## 3. The world

### 3.1 A fictional globe: a hybrid world (decided)
The world is **half hand-made, half generated**:

| Hand-made once (the same every game) | Generated each game (from the seed) |
| --- | --- |
| The map: coastlines, mountains, provinces | The 500 years of history (§3.1a) |
| Province names | Which states exist in 1978, their borders, regimes and blocs |
| The peoples and where they live | Rulers, wars, revolutions, repression, figures |
| Anchors: the heartlands of the two superpowers | The home country, every person, their secrets, the traitors |

Why: players can learn and care about the places ("the Aquian question", "the Donavian
border"), and writers can give places local detail, while every game still has a different
past and different traitors, so knowing the map never gives away the answers.

- **Making the map:** in Azgaar's Fantasy Map Generator, converted by
  `tools/import_azgaar.py` (see `world-map-tools.md`). Azgaar provinces become the game's
  provinces, Azgaar cultures become its peoples. Names, peoples' naming styles and the anchors
  can be set in a small `world.json` next to the export.
- **Anchors:** each superpower's heartland (a set of provinces) starts the history in 1478 as
  one strong state. Wars and peace treaties never take heartland provinces (only an uprising of
  a minority living there can), the state is never annexed, colonised or merged, and it becomes
  that superpower after the Second Great War (the eastern one through a revolution if needed).
- **Current map:** generated in Azgaar (see `world-map-tools.md`): two large continents
  facing each other, 554 provinces, 23 peoples, the superpower heartlands at the far west and
  far east. The map is drawn as a relief atlas: painted biomes (forest, steppe, desert, taiga,
  tundra, ice) and hillshading under translucent country colours. Map modes: Political, Blocs,
  Stability, Peoples, Terrain.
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

### 3.1a 500 years of history (built)
Like Dwarf Fortress's world generation, every new game first simulates the world's history
year by year from **1478 to 1977** (`core/history/`, about a quarter of a second). The world of
1978 is whatever survives.

- **Provinces** are the map regions; each has a fixed people (culture). **States** (polities)
  hold provinces and change over time. Rulers have names, regnal numbers ("King Viktor II"),
  reigns and epithets ("the Great", "the Conqueror", "the Unlucky", "the Old").
- **Every year:** rulers die (8% of monarchs' deaths end in a succession crisis and a province
  breaking away); neighbours go to war (provinces change hands, small states are annexed);
  provinces whose people differ from their rulers rebel (more often after 1789 and 1914).
- **1500-1900:** sea powers of Western-style cultures found **colonies** on other continents.
- **From 1789:** revolutions turn kingdoms into republics; from 1917 also **people's
  republics**; between the wars some republics fall to dictators. **1830-1890:** states of the
  same people unify.
- **Two great wars** (around 1914 and 1939): coalitions of the strongest states; the losers lose
  provinces of other peoples and colonies, and often their crowns.
- **After the second:** the strongest Western-style republic and the strongest socialist state
  become the **superpowers** and the world splits into blocs; **colonies win independence**
  (30% through a war of independence; all by 1975); young states suffer **coups** (more likely
  after a first one).
- **The world of 1978:** every surviving state is a country, **possibly spanning several
  provinces** (empires, unions, superpowers). Its name, people, government (monarchy, people's
  republic, junta...) and bloc come from its history: socialist states lean East, former
  colonies mostly non-aligned. Coups, wars of independence and recent revolutions lower
  stability. **The head of state is the history's last ruler.** Typically 30-60 countries.
- **In the game:** the desk's **Archives** document is the world's chronicle by century; every
  country brief has a **History** section (origins, colonial past, independence, revolutions,
  coups, wars, recent rulers, notable events). The map shows each country in one colour with
  faint lines between its provinces.

### 3.0 Start date: 3 January 1949 (decided)
The game now starts on **Monday 3 January 1949**, just after the Second Great War. The
history runs 1478-1948. So at the start: the two superpowers and their camps are new, the
defeated power has just been divided, neutralised or dismembered, and the colonial empires
still exist (decolonisation has only begun, so the great powers still hold colonies).
Earlier text in this document that says "1978" describes the old start date.

### 3.1c The Second Great War and the settlement (built)
Every history has its Second Great War (around 1939-1945), after which the two superpowers
are chosen. Then the greatest defeated power that is not a superpower meets one of three
fates (`HistoryGenerator._post_war_settlement`, recorded in `History.settlement`):

| Fate | Chance | What happens |
| --- | --- | --- |
| Divided | ~60% (needs 2+ provinces) | Provinces nearer the western superpower stay as **West X**, a republic under western protection; the rest become **East X**, a people's republic under the East. One people, two states. |
| Neutralised | ~25% | Occupied and released as a neutral republic without an army. |
| Dismembered | ~15% | The victors take its provinces; the rump becomes a junta. |

Its wartime leader becomes a famous figure ("led X into the Second Great War, and to
defeat"). Divided halves keep their camp in 1978 (the West's half Western, the East's
Eastern), name each other in their country briefs, and get the weakness **A divided
nation** (false leads x1.5, recruitment x1.4: the other half's service has family here) if
offered as the player's country. In 20 test worlds: 10 divided, 6 neutralised, 4
dismembered; every divided pair survived to 1978.

### 3.1b Peoples and historical figures (built)
**Peoples.** Each province has a people: a culture on a continent ("the Krasnians"); each
continent has up to three. A state belongs to the people of its capital; other peoples in it are
**minorities**, and their treatment is simulated every year:
- **Repression** (more likely under empires, dictatorships, juntas and people's republics, in
  wartime, and where they rose before) raises a province's oppression. What it looks like
  depends on the era: seized lands, religious persecution and crushing taxes; then language
  bans, closed schools and newspapers; in the 20th century mass arrests and deportations; and,
  rarely, in wartime or after a crushed rising, **massacres**, with the official responsible
  remembered as "the Butcher of" the province.
- **Concessions** (customs, schools, assemblies, autonomy, an official language) lower it;
  republics grant them more often, dictatorships never.
- **National awakenings** (1800-1910): a poet or scholar gives a people a voice; uprisings
  become likelier.
- **Uprisings** are likelier the more a people is oppressed. In bigger states they are often
  **crushed** (the leader executed); otherwise the rebels found a state of their own, with their
  leader as its first ruler.
- **In 1978:** typically 9-16 provinces are still under another people's rule, several of them
  repressed. Each repressed minority province lowers its country's stability.

**Historical figures** arise from events and are named in them: great rulers (with epithets),
victorious generals and the marshals of the great wars, revolutionaries and dictators, rebel
leaders (executed martyrs or founders of states), fathers of nations, coup leaders, poets and
scholars of national awakenings, and notorious oppressors. Rulers have birth years, so reigns and
lives are plausible. Some people of 1978 **descend from them**: aristocrats from old ruling
houses of their people ("Of the house of X, which ruled Y from 1520 to 1612"), activists and
journalists from national heroes. Their personal files say so.

**In the game:** a **Peoples** map mode (each people its own colour, red hatching for repressed
minorities, the province's people and treatment on hover); country briefs list the state's
people, its minorities and how they are treated, and its remembered figures; the Archives have
**Peoples of the world** (homelands, states, minorities, turning points) and **Who's who**.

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

### 3.3a Choosing your country (built)
A new game generates the world and shows it as a map: **any country can be chosen**,
superpowers included. Hovering names a country; clicking it opens its dossier
(`CountryProfile.dossier`): government, alignment, population, head of state, background,
and the country's **strengths and weaknesses** in words (`data/country_traits.json`); then
"Accept the post". Four countries are still suggested as **offers** (buttons above the map),
chosen to differ in government and alignment. "Try another world" generates a new one.
Choosing a country regenerates the same seed with a different home, so the world is the same
whichever you pick. The screen is drawn first ("Preparing the world...") and the world is
generated a moment later (`ui/country_choice/`, map shader `choice_map.gdshader`).

| Trait | Kind | When | Effect |
| --- | --- | --- | --- |
| A generous treasury | strength | 90 million people or more | +40 funds |
| A great power | strength | a superpower | +60 funds, +4 officers |
| A superpower patron | strength | in the Western or Eastern bloc, not a superpower | +20 funds |
| Few questions asked | strength | dictatorship, junta, one-party state or monarchy | +3 red tape |
| Old institutions | strength | a state since 1800, never colonised | +3 officers |
| A loyal army | strength | no coups, no revolution since 1946 | officers' grievance -8 |
| The government's confidence | strength | established democracy or stable | +10 trust |
| Courted by both camps | strength | non-aligned | false leads x0.5, recruitment x0.7 |
| One people | strength | no minorities | unrest x0.2 |
| A tradition of coups | weakness | a coup in its history | officers' grievance +10 |
| Restless minorities | weakness | repressed minorities | unrest x2 |
| A young state | weakness | independent since 1945 | -2 officers |
| A watchful parliament | weakness | democracy | -1 red tape |
| A thin budget | weakness | 30 million people or fewer | -25 funds |
| Everyone's target | weakness | a superpower | false leads x1.6, recruitment x1.6 |
| On the front line | weakness | aligned (not a superpower), bordering the other camp | false leads x1.5, recruitment x1.3 |
| A shaky government | weakness | unstable | -8 trust |
| An old enemy next door | weakness | fought a neighbour since 1900 | border incidents, sabotage |

"Officers' grievance" applies to generals and security chiefs, so it changes how likely a
coup plot is. The chosen country's traits are saved (`GameSession.profile`) and listed in
its country brief under "Our position".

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
Characters' attributes are **hidden**. The player sees only their service's **estimate**: as a
number with its uncertainty in the file's SKILLS table (section 30), and in words in the
assessment:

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

### 14.0 The player reads documents, not data (built)
The numbers drive the simulation; the player never sees them. Everything about people and
countries is written the way an intelligence service would write it:

- **Documents** (`ui/documents/`): every file opens as a typed sheet of paper with a
  classification marking (SECRET, TOP SECRET...), a file number and date, To / From / Subject,
  a signature and sometimes a rubber stamp (UNDER SUSPICION, CONFIRMED, COMPROMISED, IN HAND,
  AWAITING DECISION, REVIEWED, DISMISSED). Fonts: Courier Prime (typed text) and Special Elite
  (stamps), both free (`assets/fonts/`, licences included).
- **Personal files** are prose. Attributes the service is reasonably sure about become
  sentences grouped by certainty: *"She is probably open to money. He may be careless with
  secrets."* (phrases per attribute and band in `data/attribute_phrases.json`). "Moderate"
  results are left out as uninformative. Unknowns appear as **Gaps in the file** ("Not yet
  established: his nerve, honesty and discretion"). Suspicions are sentences without evidence
  counts. Known traits are listed by name.
- **Country briefs and the map card** describe stability and the security service in words
  (restless, stable...; weak, formidable...).
- **Government confidence** (trust) is words: strong, firm, shaky, weak, almost gone. Reviews say
  whether confidence grew or weakened.
- **Numbers came back (section 30):** skills, capabilities, tradecraft, directorates and trust
  are shown as numbers again; the prose stays alongside them.
- **What stays as numbers:** the currencies (funds, man-hours, red tape), because the player
  budgets with them; dates; and objective progress ("2 of 3").
- **Developer view:** F12 (debug builds only) shows the hidden truth in blue inside documents
  (true traits and attributes, readiness, plans, planted reports) and a Plots document.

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

## 16. First playable version (refocused)
**Goal:** the loop of §2, small but complete, in the home country only. Playable for one or
two in-game years, with a way to win reviews and a way to lose the job.

Included:
- **Agenda and reviews:** two priorities to start with, **regime security** and
  **counter-intelligence**; a review every 4 months; trust; dismissal.
- **Three currencies:** money, man-hours, red tape, with costs on every lead.
- **Actors with goals (home country):** an ambitious general plotting a coup, a foreign
  service running agents in your ministries, an ambitious minister or deputy undermining you.
  Their plans advance in steps and leave traces.
- **Leads as traces:** the existing opportunity system, fed by actors' steps plus noise and
  plants; follow-ups; risk and mishaps.
- **Outcomes you can act on:** expose, arrest, or turn an agent; warn the leader about a
  plotter; if nobody stops a plan, it happens (coup attempt, leak, your replacement).
- The world map and desk as they are, with resources and the agenda added to the UI.

Later: counter-terrorism and terrorist cells, offensive operations and stations abroad,
crises in real time, the end date and the declassified file.

## 17. Milestones
| # | Milestone | Contents |
|---|---|---|
| — | Built so far | Project, engine (real time, scheduler, save/load), world and map, characters with hidden attributes and secret traits, groups, opportunities and reports |
| A | Agenda and currencies | **Done.** Government agenda with objectives, reviews, trust, dismissal; money, man-hours and red tape; costs on leads |
| B | Actors with goals | **Done.** Grievance and the big leap into treason; plans in steps; coup plotter, foreign service, rival in government; news; debug views |
| C | Leads as traces | **Done.** Signs noticed from actors' traces, noise and plants; suspicions; follow-ups; risk, alerts and scandals; government requests; rising expectations |
| D | Consequences | **Done.** Arrest, turn, warn, re-examine; double agents; retaliation, resentment from false arrests, alerted accomplices |
| E | Playtest and balance | Play one to two years; tune costs, timing and difficulty |

## 18. Open questions
1. **End date:** which date? (31 December 1991 was rejected.)
2. **World map:** to be made by hand; see `world-map-tools.md` for tools.
3. **Number of countries** in the world.
4. **Speeds:** are 1 / 4 / 12 / 48 in-game hours per real second the right feel? Easy to tune.

## 15. Stations and Intelligence Sections (built)
Two things in the field, deliberately different:

- **Intelligence Stations** are *established*: a fixed base in a country (at home or abroad),
  with a size, an aggressiveness from 1 to 10, and an informer network that grows month by
  month under a career head of station. A station is where we are, permanently.
- **Intelligence Sections** are *units that move*: a Section Chief (a character with hidden
  skills) and his officers. The player tells a section to go to a province; it is not moved
  step by step (no RTS movement) but simply **arrives there after some days**, longer for far
  places and across borders. Recruiting sources is automated: the section makes its own
  contacts the longer it stays in a province.
- A section's job is a **mission**, an open-ended task, not a quota: **conduct
  counter-intelligence** or **conduct investigations**. "Arrest three people" is never the
  goal; if arrests follow, that is a bonus.
- Sections work better in a country where we have a station (its informers feed them).

### 15a. Stations, as built
- `core/intel/station_system.gd`, saved in `GameSession.stations`. Money is counted in
  thousands and shown in millions; a game starts with 0.50M and all costs and budgets from
  data are multiplied by `ServiceState.MONEY_SCALE` (6).
- **Opening** (Desk, any country's brief: "Open a station in X..."): size small/medium/large
  (0.05/0.10/0.20M to open, 0.01/0.02/0.04M a month, 6/12/20 man-hours a week; Foreign
  Operations or Internal Security change the money) and aggressiveness 1-10. Afterwards:
  smaller/larger, aggressiveness -/+, close. No chief: a career head of station runs it.
- **Network** 0-100 grows monthly with aggressiveness and size, against the host's security
  service; unpaid upkeep loses informers.
- **Output:** most weeks a lead in that country (half price, 30% less risk); each month a
  report observing someone there; a station at home helps notice signs of plots.
- **Exposure** (abroad, monthly): size x aggressiveness x host security, reduced by our
  counter-intelligence sections in that country; a roll-up closes the station, loses the
  network, expels the head of station, costs 4 trust and appears on the map. An aggressive
  station (7+) may start a tradecraft fight with the host service.
- **Map:** a dark-blue pin with a white eye on the country's capital, 1-3 dots for its size,
  and a tag ("STATION COUNTRY") that opens the stations page.

### 15b. Intelligence Sections, as built
- `core/intel/section_system.gd`, saved in `GameSession.sections` (save version 13).
- **A section** = a Section Chief (role `section_chief`, hidden skills **analysis,
  tradecraft, management, nerve**, plus public traits and a short career) and his officers.
  It is always in one province. Raised from the Stations page on the Desk (three candidates,
  0.06M; upkeep 0.008M a month); it forms in the home capital.
- **The starting section:** every game begins with the "1st Section" already at work in the
  home capital on counter-intelligence, the capital partly known to it (familiarity 40).
- **Orders (map):** click a section's counter to select it; hover a province to see the
  journey ("Right-click: send the 1st Section to X (4 days)"); right-click to send it. Travel
  days = 1 + distance x 14 (whole map width ~ two weeks) + 1 day across a border. On the way
  a dashed line runs to the destination with the days left; "Stay where it is" calls the
  journey off. Esc deselects.
- **Missions** (panel at bottom right): Counter-intelligence, Investigate, Stand by. From a
  person's file on the Desk: "1st Section: investigate him" (it travels there first if needed).
  - **Counter-intelligence:** each week a sweep for people secretly working for a foreign
    service or involved in a plot; at home a find becomes a lead (a sign, as if noticed). It
    also gives the country **cover** (up to 0.6): signs are noticed more easily (x1 + 1.5 x
    cover), hostile services plant fewer false leads (x1 - cover), our station there is
    exposed less (x1 - cover).
  - **Investigation:** province-wide, it reports on people of the country and finds leads on
    them (half price); with a **target**, it watches that person every week (two observations
    a week) and may turn up what he hides (a sign).
- **Effectiveness** = the chief's skill (analysis for the work, tradecraft for fieldcraft; a
  deputy is about half as good) x **familiarity** with the province (0-100: grows monthly with
  management, slower against strong security services; moving keeps half within the same
  country, nothing abroad) x being in the **capital** (elsewhere x0.55: the people who matter
  are in the capital) x our **station** there (+ up to 50% with a full network).
- **Exposure abroad** (weekly): host security x the chief's carelessness (tradecraft, nerve),
  x1.5 when investigating. The section is expelled and comes home with nothing known; -3 trust;
  a tradecraft fight with that service.
- **Chiefs' own lives:** greedy ones may skim the section's funds (hidden), disloyal ones
  posted with a hostile power may defect, long or ambitious postings end in resignation; the
  deputy then commands until a new chief is appointed ("A chief for the 1st Section...").
- **Map:** a dark-green counter ("1st", greyed under a deputy, gold border when selected) under
  the province's point; several sections in one province stack.
- Not yet: sections in provinces that matter for their own sake (border areas, minority
  regions), several missions at once, protecting a person.

## 16. Balance pass, 1949 start (10 worlds x 5 years, `tools/balance_sim.gd`)
Player: follows the directive, decides every case (first affordable choice), keeps a medium
station (aggressiveness 5) in the hostile superpower and a small one at home, acts at
"probably".

| Measure | Before tuning | After |
| --- | --- | --- |
| Directors dismissed (50 world-years) | 9, one agency dissolved | 3, none dissolved |
| Hostile-power station rolled up within 5 years | 10 of 10 | 6 of 10 |
| Months with under 0.06M | ~54% | ~33% |
| Coups abroad per world-year | ~5 | ~2 |
| Events per month | ~3 | ~3 |
| Accusations: guilty / innocent | 14 / 8 | 18 / 18 (more leads bought; mostly planted ones) |
| Coups at home | 0 | 0 |

Changes: station exposure halved (0.003 base), upkeep 8/15/30k a month, review budget 60
(x6), coups abroad weight 0.6 with a 150-day cooldown, leaders' deaths 120 days apart. The
agenda's "of interest" check is cached per hour (the 5-year run went from timing out to 34s).
Open: coups at home never happen in 5 years (the big leap may be too big for a secondary
system); innocent accusations come mostly from plants that a real player could re-examine.

**Coups at home (tuned after the pass):** coups stay a very big leap, but are no longer
impossible. The readiness gate is now 65 (was 72; the most coup-ready officer passed 72 in
only 3 of 600 months), and an eligible plotter starts a plot 30% of the time (was 15%). The
grievance and courage gates are unchanged. Over 100 world-years: 3 plots started (2
exposed, 1 launched and failed): roughly one plot per country every 30 years, an actual
attempt far rarer, more in countries with "A tradition of coups".


### 16a. With Intelligence Sections (10 worlds x 3 years)
The same player, now with the starting section at home on counter-intelligence; in the first
run also a second section investigating in the hostile superpower's capital.

| Measure | Starting section only | + a section in the hostile power |
| --- | --- | --- |
| Directors dismissed (30 world-years) | 2 | 3 |
| Accusations: guilty / innocent | 18 / 1 | 9 / 6 |
| Stations rolled up or sections exposed | 6 | 11 |
| Months with under 0.06M | 39% | 44% |

Counter-intelligence at home makes accusations far more accurate (real agents turn up as
leads; fewer false leads are planted). A section working inside the enemy superpower is a real
risk: exposures cost trust and start tradecraft fights, which bring planted leads. Tuning:
section upkeep 0.008M a month, investigation leads 0.16 x effectiveness a week, exposure base
0.0015 a week (about one exposure in six years for a section in a superpower's capital).

## 17. Intelligence skills and tradecraft fights (built)
**Skills.** Charisma, momentum sensitivity, public reputation and piety are gone. Intelligence
people (Director, officers, Section Chiefs, military intelligence and foreign spy chiefs)
have four hidden skills; nobody else has them:

| Skill | Effect |
| --- | --- |
| Analysis | Director: sharper observations for the whole agency. Section Chief: better station reports. |
| Tradecraft | Director: safer operations. Section Chief: faster networks, more leads, less exposure. Foreign spy chief: better at recruiting our officials. |
| Management | Director: more man-hours. Section Chief: cheaper upkeep. |
| Nerve | Holding steady under pressure (for crises and interrogations to come). |

Traits shape them (brilliant +20 analysis, administrator +20 management, cunning +15
tradecraft, nervous -20 nerve, heavy drinker -10 tradecraft...). The agency learns its
Section Chiefs' skills slowly from their results (a rough reading each month), shown in
their files as words.

**Tradecraft fights.** Planted false leads are no longer an everyday thing. A foreign
service plants them only while it is in a fight with us: after we take one of its agents
(6 months), after it breaks up our station (a year), or when our station in its country runs
at aggressiveness 7+ (it may provoke a 6-month fight). A counter-intelligence warning arrives
when a fight starts. False walk-ins are also a fight move: outside a fight 90% of defectors
are genuine, in one 50%.

Balance (10 worlds x 5 years): innocent people accused fell from 18 to 9 (guilty 9); no
Director dismissed. The remaining false accusations are mostly ambitious officials lobbying
for promotion, which looks like intrigue.

## 18. The world map (built)
`tools/build_world_map.py` builds the game's fixed world (the hybrid world of section 3.1):

| Continent | Peoples (naming style) |
| --- | --- |
| The Occident (north-west) | Albrians (anglo; western superpower heartland), Calderians (anglo), Valerians and Lusians (franco), Hallanders and Norrlanders (germanic) |
| The Great Plain (north-east, the largest) | Rusovians (slavic; eastern superpower heartland), Dravians and Polinians (slavic), Varnians (balkan), Teutans (germanic), Kazars (sarric) |
| The Middle Lands (centre-south) | Aquians (balkan), Jazari and Amaziri (sarric) |
| Kwenda (south-west) | Kwe, Mbaru, Ndari (kwendan) |
| The Eastern Isles (south-east) | Sindari (sarric), Malu (kwendan), Ostrans (franco) |

The land is drawn as brush strokes (continent bodies, peninsulas, islands) and seas cut
back out (the Middle Sea between north and south, a northern inland sea, gulfs and bays),
then warped and roughened with fractal noise for natural coasts. Western heartland:
Albrians and Calderians; eastern: Rusovians. About 110 provinces with names in their people's style; peoples' homelands overlap at their edges,
so minorities arise where history draws borders across them. Each game's history still decides
the states, borders, regimes, superpowers' names and everything else.

## 19. Counter-intelligence cases and threat files (built)
Mechanics brought closer to the genre after reading Espiocracy's dev diaries
(`research/espiocracy-devlogs.md`); names, look and world stay PUČ's own.

### 19a. Cases with a goal
A suspect at home can be put under a **counter-intelligence case**
(`core/intel/investigation_system.gd`, goals in `data/ci_goals.json`). The case has a
**goal** and an **aggressiveness** (1-5); both can be changed while it runs, and progress
carries over.

| Goal | Work needed | Guilty | Innocent |
| --- | --- | --- | --- |
| **Learn** | 100 | Employer confirmed, one more agent of the same service named, one of its planted reports struck off; for a plot, everyone in it and how far it has gone (threat file to HOW). Nobody is arrested. | Quietly cleared: suspicions set aside, no resentment |
| **Turn** | 90 | The approach (ActionSystem), +20% for a prepared pitch | As a cold approach |
| **Stop at any cost** | 40 | An arrest | A false arrest, with all its damage |
| **Prepare a trial** | 160 | Arrest plus +6 confidence: a public trial nobody calls persecution | The case collapses before court: nobody arrested, suspicions cleared, confidence -1 |
| **Bury it** | - | Closes the case; the service ignores new leads on the person for 180 days | |

Each week a case gains 8 + 6 x aggressiveness work (faster with counter-intelligence sections
at home). Opening costs 0.012M, ties up 4 + 2 x aggressiveness man-hours a week, and from
aggressiveness 3 a warrant. The suspect may **notice**: 1.5% x aggressiveness^1.5 a week
(x1.5 if Paranoid or Cunning). A guilty suspect then lies low and half the work is lost; a
foreign agent pressed at 4 or 5 may **flee** (35%). An innocent one grows resentful. While
the case runs, a guilty suspect's watchers turn up evidence some weeks.

### 19b. Threat files: what, who, how
Each hidden plan (a coup plot, a foreign service's source) can have a **threat file**, which
shows how much of it the service has uncovered:

1. **WHAT**: an indication that something is going on, and where ("a conspiracy in the
   army", "a foreign source in the ministries"). It comes from traces the service half-catches:
   chance = the trace's visibility x 0.5 (more with counter-intelligence cover).
2. **WHO**: someone involved is suspected at 35% or more.
3. **HOW**: someone is suspected at 80%, or a Learn case has mapped it: the people in it and
   the step the plan has reached.

A file at WHAT can be **looked into** (0.012M, 10 man-hours, 21 days): half the time
(more with cover) the officers name one of the people involved. Files close when the plan
ends. Desk: the **Counter-intel** button lists the files and open cases; a suspect's file
has "Open a counter-intelligence case..." (choose the goal and aggressiveness) and, once open,
buttons to change the goal or the aggressiveness, or to bury it.

## 20. Human sources abroad (built)
`core/intel/source_system.gd`, saved in `ServiceState.sources`.

**The ladder.** From a foreign person's file ("Cultivate as a contact", 0.024M, 2 man-hours
a week), where we have a station or a section to meet them. A **contact** is developed for a
few months (30 a month x the handler's strength: station network and our best section's
tradecraft there), then **pitched** with whatever moves them most, the classic four: money,
conviction, pressure, pride (from their hidden traits and attributes; `recruit_difficulty`
makes it harder; 5-80%). A refusal may be reported to their security service (40%, a 90-day
tradecraft fight). A **source** reports every month (observations on someone in their circle);
after six loyal months it becomes an **agent in place**: two reports a month, better quality,
and sometimes it learns which of *our* officials their service runs (a strong lead at home).

**Upkeep and loyalty.** Sources cost 0.012M a month (agents 0.024M; double if moved by money);
unpaid, loyalty falls. Pressure wears loyalty down every month, conviction builds it up, pride
wants to matter. Below 15 loyalty they break off contact, and may report us.

**Exposure** grows every month (more for agents, with the host's security, less with a
strong handler). At 100 their service arrests them: trust -2 and a tradecraft fight. Shown in
words: unsuspected, perhaps noticed, probably watched, in danger.

**Grading (the Admiralty system).** Every source has a reliability letter earned from its
record: F (cannot be judged) until something is checked; C, B, A after 1, 3, 5 confirmations;
D or E once it has been caught lying. Every report carries a credibility digit: 2 if it agrees
with what we already know, 4 if it contradicts it, 6 if there is nothing to compare it with.

**Falsehood is deliberate.** Honest sources only make honest mistakes (noise). A **dangle**
(the other service lets us recruit one of its own: 15% for a hostile superpower, 45% during a
tradecraft fight) lies on purpose: mirrored observations, and now and then a false accusation
against one of our officials. It is found out by **re-examining** one of its reports or by a
**barium meal** ("Test the source", 0.012M, 30 days: a marked detail fed only to it; if it
comes back from the other side, the source is theirs; if not, the source earns two
confirmations). A dangle found out is **attributed**: every one of its reports is struck off
and its false observations are taken back out of our estimates (`Knowledge.unobserve`).

**Ways out.** **Bring them out** (0.06M, 14 days; success 90% minus exposure/2; a last full
debrief and +3 confidence for an agent; failure means arrest). **Drop them** (a resentful one,
loyalty under 40, may report us). **Burn them**: one last reckless haul (four rounds of
reports and their circle's secret habits), then they are lost and their service turns on us.

The Stations page lists our sources; a source's personal file says so.

## 21. The Director and home politics (built)
`core/intel/politics_system.gd`; state in `ServiceState` (need, personal contact, skeletons,
signals). Shown on the **Agency** page under "The Director's position".

**Trust and need.** Trust says how much the government believes the service; **need** (0-100,
starts at 40) says how much it feels it needs one. Threats raise it: a bombing +10, an
assassination attempt +8, a coup at home +10, a plot others uncovered +8, an officer who
defects +6, a leak +5, a great-power crisis +5, a foreign service turning on us +3...
Each month need drifts 2 toward 35, and falls a further 2 if nothing threatening happened. A
service that stops every threat quietly makes itself look unnecessary. The review budget is
now multiplied by 0.7 + 0.6 x need/100 (0.7 to 1.3), and the review says how needed the
service is.

**The deputy.** The head of the service's officer corps is the Director's deputy. When a
Director is dismissed, the deputy is offered alongside the three outside candidates: a known
quantity (his file says so), but **tainted by the fall**: the service starts with 10 less
confidence (35 instead of 45). A new head of the officer corps is then appointed. After a coup
the new rulers want a clean break, and the deputy is not offered.

**One personal contact.** The Director can cultivate one person at a time (0.018M, about two
months, faster with a good manager): a minister, general, chief of police or of military
intelligence at home, or the chief of a foreign service. Starting a new one sets the old one
aside.
- A **friend in government** speaks for the service at reviews (+3 for each of up to two
  missed objectives) and warns of intrigue: 30% a month per rival plan, a strong suspicion of
  intrigue against whoever is behind it.
- A **back channel** to a foreign service: our signals to it work better (+30%) and it offers
  olive branches more often.
- If the friend falls (arrested, fled, purged), the Director is tarred: confidence -3.

**Legality.** Intrusive work at home is legal with a warrant. Without one it can still be
done: **"No warrant"** next to Approve on a lead, and "Arrest without a warrant" on a suspect's
file. That is **illegal**. Working a counter-intelligence case at aggressiveness 5 ("with no
regard for discretion") is **grey**. Each such act is a **skeleton**. Every month each hidden
skeleton may come out (1.2% x the press factor: about 2% in an established democracy, under
1% in a dictatorship), and a new government opens the files (25% each). Out, an illegal act
costs 4 confidence and a grey one 1, as a scandal in the news. The Agency page says in words how
much the service has to hide.

**Signals between services.** While a foreign service is fighting us (a tradecraft fight), the
Agency page offers two messages without words, one every 60 days per service:
- **Calm** (a quiet gesture): ends the fight 45% of the time (more with leverage or a back
  channel); otherwise it is read as weakness and the fight runs 60 days longer.
- **Warn** (show them we know their people): with **leverage** (one of their agents turned or
  strongly suspected, or an agent of ours in their country) it ends the fight 70% of the time;
  without, it often escalates (+90 days).
- They signal too: at the start of a fight, 35% of the time they warn us off (open, deliberate
  surveillance of our officers); during a fight, 15% a month they offer an **olive branch**.
  Answering an olive branch with calm always ends the fight.

## 22. Cover, centres of gravity, attention and pacing (built)

**Cover for sections** (`SectionSystem`). A section cannot simply walk into a **hostile**
country: one of the other bloc (unless either side is non-aligned), our old enemy, or a
service in a tradecraft fight with us. Each section has a preferred cover, chosen in its panel
on the map:

| Cover | Arranging | Exposure | If exposed |
| --- | --- | --- | --- |
| Diplomatic (our embassy) | no delay, free; needs our station there (else commercial is used) | x1.3: embassies are watched | expelled, -3 trust, a 180-day fight |
| Commercial (a trade delegation) | +10 days, 0.03M | x1.0 | expelled, -3 trust, a 180-day fight |
| Illegal (false identities) | +25 days, 0.06M | x0.5 | **the chief is arrested** (the deputy brings the rest home), -5 trust, a year-long fight |

Friendly and neutral countries need no cover. Moving within the same country keeps the cover.
Hovering a province with a section selected shows the journey, the cover and its cost.

**Centres of gravity.** Outside the capital a section works at x0.55, except where the province
matters for its mission: a province on the **border with a hostile country** is where agents
cross, so counter-intelligence there works at x0.9. The hover text says so.

**The Director's attention** (`core/intel/attention.gd`). The one resource money cannot buy.
Capacity: 6 matters, more or less with the Director's management (about 2 to 10). Each order
under way, counter-intelligence case and case file awaiting a decision counts 1, each source and
each section 0.5, and a personal contact being cultivated 1. Leads and stations run on their own.
Past capacity everything is done with less care (factor = capacity / load, never below 0.4):
cases advance more slowly, contacts develop more slowly, sources are exposed faster. Doing
everything at once is never the best play. Shown in the top bar ("Attention 5/7") and in words
on the Agency page (time to spare, fully occupied, stretched thin, overwhelmed).

**Pacing as onboarding.** The world starts quiet and grows busier: world events at x0.35 for
the first 45 days and x0.7 until day 100. Meanwhile the deputy's **memos** (`data/memos.json`,
`OnboardingSystem`) introduce the tools one at a time: the first days (day 0), proposals and
warrants (7), sections and cover (21), counter-intelligence cases, threat files and attention
(40), sources (70), politics (100).

**Balance check after sections 19-22** (`tools/balance_sim.gd`, 10 worlds x 3 years; the
scripted player does not use the new tools): dismissals 1 -> 0, months short of money 110 -> 102,
accusations guilty/innocent 17/5 -> 13/6, final trust about the same (77 -> 78). Budgets now
follow need, and quiet starts are quieter, without upsetting the economy.

## 23. Captured spies (built)

People are taken on both sides, and what happens to them is a decision, not a footnote
(`core/intel/captive_system.gd`, state in `ServiceState.captives` and `held_abroad`).

**Ours to decide.** Arresting someone who really works for a foreign service now takes a
**prisoner**. Their personal file shows "In our custody" and the arrest order bar is replaced by
the prisoner's choices (all on the Counter-intel page under PRISONERS):

| Choice | Effect |
| --- | --- |
| Interrogate (0.01M, 8 h for 14 days) | 55%: names another agent of the same service (suspicion +0.6), else exposes one of their planted reports (struck off), else only methods. Up to 3 rounds. |
| Harsh interrogation (same cost) | x1.6 yield, but 30% the broken prisoner names an innocent (+0.45 false suspicion). A grey act; **illegal** in a democracy (a skeleton). |
| Put on trial | +4 trust, their service's fight lasts 90 days longer. |
| Offer a way out (turn) | turn chance +0.15: back in place as our double agent. Refused: nothing more to get out of them. |
| Exchange | needs one of ours held by that country. Ours comes home (a source is resettled); the fight ends. +2 trust. |
| Release quietly | if we are in a fight with their service, 60% it ends. 20% the government hears of it (-1 trust). |
| Execute | barred in a democracy. +3 trust in a dictatorship, -4 elsewhere; a year-long fight; 50% they execute one of ours they hold. |

Questioning ties up officers as a short "holder" case (not worked weekly, not listed as a case,
but counted in man-hours and attention).

**Theirs to decide.** Our people taken abroad are recorded as **held**: an arrested source, a
section chief caught under illegal cover (and, with operations, a team caught in an ambush).
They are listed under OURS HELD ABROAD and can be bought back by exchange. Held by a
dictatorship, junta or one-party state they are executed at 3% a month (-2 trust, "the
government asks why nothing was done").

## 24. Simulated operations (built)

An operation is not one roll of the dice but a small simulation that runs day by day
(`core/intel/operation_system.gd`, types in `data/operations.json`, state in
`ServiceState.operations`).

**Types.**

| Operation | Target | Cost | Days (prepare/approach/action/withdraw) | Yields |
| --- | --- | --- | --- | --- |
| Black-bag job | a person, at home or abroad | 0.12M, 10 h | 10/2/1/2 | photographs of their papers: hidden traits learned, three attributes observed closely, letters from a handler (foreign agent +0.6), a plot's lists (conspiracy +0.6); each kept as **document evidence** |
| Bug their embassy | a foreign country's embassy in our capital | 0.18M, 8 h | 7/1/1/1 | a 180-day **listening post**: each week a chance to overhear the name of one of their agents here (+0.35) |
| Snatch and bring home | a traitor who fled (found with his masters), or an officer of a foreign service abroad | 0.30M, 14 h | 14/2/1/3 | a **prisoner** (section 23); +3 trust; a 180-day fight |

At home a black-bag job or a bugging needs a **warrant**; without one it can still be done,
illegally (a skeleton). Abroad a team is needed: a section in the country (its tradecraft) or a
station (its network). At home the team is always there.

**Readiness against detection.** While preparing, our READINESS grows by 5 x team skill a day.
Every day the defender's DETECTION grows by 3 x their security / 100 (counter-intelligence
strength abroad, 25 at home). The pace scales both: fast = x1.5 progress, x1.6 detection; lying
low = x0.6 progress, x0.5 detection. The Director's attention slows progress too.

**Risk points** at the end of the approach (weight 0.5), the action (0.8) and the withdrawal
(0.4; 0.15 at home): failure = detection/100 x weight - readiness/200 - bribe, within 2-90%.
When it fails, what the defender saw decides what they do:

- detection under 35: the team breaks off and comes home (aborted);
- 35 to 65 (not on the withdrawal, not for a snatch): they **follow** and let it run. It looks
  like success, but what we get is theirs: a black-bag job finds forged letters that point at an
  innocent (false evidence), a bug is fed lies that name loyal people;
- above 65: **ambush**. Abroad one of ours is taken (a section chief there, else an officer),
  -3 trust, a 270-day fight. At home the team is caught in the act: -4 trust, a skeleton, the
  target alerted.

A clean success abroad with detection over 40 still leaves breadcrumbs: a 90-day fight.

**Steering.** From the target's file (or the country's, for an embassy): the pace, **bribe a
guard** (0.09M: -12% at the next risk point; 15% he sells us out, +20 detection, unseen), or
**call it off** (before the action it simply stops; after it, the team must still withdraw).
The stations document lists operations and listening posts; the file shows the phase, the pace
and the risk in words.

**Chains.** Document evidence makes a recruitment pitch easier (+0.25 to the chance, any motive);
secrets and leaks (section 25) use it too. A snatch fills the prisoners' list.

## 25. Secrets and leaks (built)

Everyone has something to hide, and a service's real currency is what it can prove
(`core/intel/secret_system.gd`; evidence in `ServiceState.evidence`, shared with operations).

**Evidence.** Each month what the service knows becomes usable:

- a known **scandalous habit** (heavy drinker, womanizer, gambler, addict, corrupt, sadistic,
  bigot) is an *allegation*;
- a suspicion of working for a foreign service (treason) or of a conspiracy at 0.35 or more is an
  allegation, at 0.8 or more a *document*. It may be wrong: evidence remembers whether it is true;
- a black-bag job (section 24) brings *documents* (or forgeries, if the other side was watching).

**What it is worth** depends on the country. In democracies and monarchies a mistress or a needle
ends careers (severity 2); in juntas and one-party states nobody cares about a drinker (0).
Treason and conspiracy are 3 everywhere. The person's file lists what we hold, how solid it is
and what it would do.

**Uses** (buttons on the person's file):

| Use | Effect |
| --- | --- |
| Leak to the press | true: the target falls with 25% per severity (+30% with documents); a fallen leader costs their country 10 stability, and any leak abroad -3 per severity. At home, 20% the press traces it to us (-2 trust). False: the target proves it, -5 trust, a grey skeleton, the target embittered. |
| Tell the government (home only, once each) | +2 trust, +3 need. |
| Hold it | leverage: +0.25 to the chance of a recruitment pitch (section 20). |

**Skeletons have knowers.** Each skeleton (section 21) is known to the deputy and one officer.
Its monthly chance of coming out is x0.5 when they are content and up to x1.5 when they are
bitter. **Buy silence** (0.12M, Agency page): a promotion or an envelope, -30 grievance each; with
nobody left to talk the chance falls to x0.3 (it is still in the files for a new government).

## 26. The escalation ladder (built)

The two great powers stand on a ladder of seven rungs (`core/intel/escalation_system.gd`, state
in `ServiceState.escalation`): At peace, Watchful, Rattling sabres, Mobilising, Forces forward,
Weapons readied, On the brink.

**Real and shown.** Each power has a REAL rung (what it does) and a SHOWN one (what it lets the
world see): real -1 (hiding, 20%), the same (60%), +1 (15%) or +2 (5%) (bluffing). A posture is
kept for months (15% a month to change it). Each month a power moves at most one real rung (50%)
towards a target: 0.7 x the rival's shown rung, +3 in times of tension (world events with
`tension_days`), plus noise. The **taboo**, the highest rung either side has crossed (it starts
at Mobilising), holds it back: going past it succeeds 10% of the time, 30% in a crisis; once
crossed it is the new normal for both, and long calm lets it fade (4% a month). The player sees
what the world sees: the shown rungs and the highest rung anyone has been seen to reach.

**Our reading.** What we believe (in the power's brief, in words) is the shown rung pulled
towards the truth by our eyes there: a station (0.2 + network/250), each section (0.2), each
source (0.2) or agent in place (0.35), up to 0.95. With nobody there, "we know only what they
show". A **dangle** among our sources feeds us a false picture: an alarming one when they bluff
nothing, the shown rung when they hide. Seeing a hidden escalation in time (the real rung above
the shown one, and our reading reaching it) earns +4 trust and +5 need, once per rung.

**The government asks.** When a power's shown rung climbs to Mobilising or higher, the government
asks (at most every 180 days per power) for an assessment within 14 days. The request is a
report; the answer buttons are on it and on the power's brief:

| Answer | If right | If wrong |
| --- | --- | --- |
| It is a bluff | +5 trust, +3 need | -4 trust |
| It is real | +5 trust, +3 need | -6 trust and -2 home stability if it was a bluff (a false alarm) |
| They are hiding more | +5 trust, +3 need | -4 trust |

No answer in time: -2 trust. While a foreign power shows Forces forward or more, need rises by 3 a
month.

**Tuning.** With every jump of two rungs triggering a request, nearly all requests were bluffs
(guessing "bluff" always won) and the penalties cost the scripted player 5 dismissals in 10 worlds.
Asking only from Mobilising up, steadier postures and crises that really escalate give a mix of
about 60% bluffs and 40% real moves (10 worlds x 3 years, a 60-day crisis each year, 0.7 requests a
world-year). The balance run (`tools/balance_sim.gd`, which now answers from our reading) is back
near the previous figures: dismissals 2 (one world), months short of money 107 (102 before),
final trust 79 (78), right answers 24 of 39.

## 27. The map-first screen (built)

The map is now the main screen. Everything else opens over it and closes back to it. The aim is less text on screen at once and fewer panels competing for attention. PUČ keeps its own look: typewritten paper on a dark desk.

**Layout**
- **Top bar** (thin, dark): the date and time, speed buttons, and one line of resources (money, man-hours, warrants, trust, attention). On the right are the map-mode picker and a *Menu ▾* with Save, Desk view and Main menu.
- **Left rail**: icons for Inbox, Files, Agency, Stations, Counter-intelligence, Powers, Directive and Archives.
  - The inbox shows a badge with the number of decisions and proposals waiting.
  - Powers shows "!" while the government waits for an escalation assessment.
- **Drawer** (Inbox / Files): a short list beside the rail. The inbox is split into TO DECIDE, PROPOSALS, UNDER WAY and REPORTS. Clicking an entry opens it in the dock.
- **Dock** (right, 40% of the window): the open file, with *‹ Back* (history) and *Close ✕*.
  - Left-clicking a country opens its brief. Markers, station tags and people in the actor lists open their files.
  - Escape closes the section selection first, then the dock, then the drawer.
- **Hover card** (bottom left): a few short lines on the country under the cursor. It hides while the drawer is open.
- **Toasts**: new reports appear as at most three small notes under the top bar and fade after six seconds. Clicking one opens the report.

**Fewer words at once**
- *Collapsible documents.* A document with more than three CAPITALISED bold headings shows its opening and first section. The other sections fold into "▸ HEADING (n)" lines, where n counts their lines. Clicking a heading opens or closes it, and the choice is remembered for that document title.
- *Grouped actions.* A file's actions are collected under group names (Operations, Prisoner, Secrets, Source, Case, Orders, …).
  - The file's main choices stay as buttons.
  - A group with one action is a button.
  - A group with several actions becomes one menu button ("Prisoner ▾").

**Code**
- `ui/dossier/dossier.gd` (Dossier) holds one open file and all its actions. Both the map's dock and the older desk view use it.
- `ui/dossier/action_bar.gd` (ActionBar) lays out the grouped actions.
- `ui/documents/document_view.gd` does the folding.
- The rail icons are in `assets/icons/rail_*.png`.

## 28. The flat dark look (built)

The paper and typewriter style is gone. Every screen now uses a flat, dark operations-room interface. This replaces the paper colours and typewriter fonts of section 14; the's document *structure* (classification, file number, To/From/Subject, signature) still applies.

**Look**
- **Font:** IBM Plex Sans, regular, semibold and italic, with Latin-Extended fallbacks. It is free under the SIL Open Font License; the licence is in `assets/fonts/LICENSE-IBMPlexSans.txt`. Courier Prime and Special Elite remain in `assets/fonts/` but are no longer used.
- **Colours** (`ui/common/palette.gd`): background `#0f1216`; panels `#191d23`; raised rows and buttons `#222831`; lines `#2e353f`; text `#e3e1db`, dim text `#8b919a`; a signal red `#d9573f` for alerts, headings and classification; green `#6fbf73`; gold `#d8b45a`. The old names `PAPER` and `INK` now point to the panel and text colours, so older code follows the new look.
- **Theme** (`Typewriter.theme()`, despite the old class name): one theme for every screen.
  - Flat buttons with thin borders.
  - Dark popups, tooltips and lists.
  - Thin scrollbars.
  - Rounded corners of 3 px.

**Documents** (`DocumentView`)
- A flat dark card with a thicker top edge.
- The classification is a small red tag, and the file number and date sit on one dim line.
- The title is in sentence case instead of capitals.
- To/From/Subject show in dim labels.
- Body headings are small red captions.
- The old rotated rubber stamp is now a status tag in the stamp's colour, brightened when that colour is too dark for the panel.
- Only documents longer than 16 lines fold their sections.

**Map screen:** the hover card, actor bar and section panel use the dark panel style. The rail's counts are red badges in the icon's corner. The actor icons were redrawn in light strokes.

## 29. The intelligence community: origins, branches, capabilities (built)

The player runs a whole *intelligence community*, not a single office. The community has three layers, each a strategic choice:
- **Where it came from:** the origin.
- **How it is organised:** one to three branches, each with a form, duties and its own officers.
- **What it is good at:** capabilities.

Money, too, now comes in official and dark forms. The mechanics follow the agency design of the espionage strategy game the project is inspired by. The names, numbers and content are PUČ's own. Code: `core/intel/community_system.gd` (CommunitySystem), with state in `Agency` and `ServiceState.illicit`. Data: `data/agency_origins.json`, `data/agency_forms.json`, `data/capabilities.json`.

### 29.1 Origins
At founding the player picks one of the origins open to their country. Each sets up the branches, their forms and craft, starting capabilities, money, trust, other modifiers, and secrets already in the cupboard (skeletons).
- **The Old Hands.** Veterans of the defeated wartime service, paid by a great power. One patron-funded branch with first-rate craft; military affairs 2, direct action 1, deep state 1. Trust −15 and two wartime skeletons. Needs a patron, so it is not available to a superpower.
- **New civilian services.** Two independent services, one at home and one abroad, both green. +0.3M and trust +5. Foreign services recruit our people 20% more easily. Politics 1, science 1.
- **Police special branch.** One police branch: many officers at home, clumsy abroad, amateurish craft. Criminal investigation 2, persuasion 1.
- **The party's security organs.** Only in one-party states, personalist dictatorships and juntas. State security (party form, home and signals) and a skilled foreign directorate (ministry form). Doctrine 2, deep state 2, persuasion 1. Deeply infiltrated (+15% foreign recruitment) and one skeleton from an old purge.
- **Army intelligence department.** One military branch, competent. Military affairs 3, irregular warfare 1, signals 1.
- **The resistance network.** One secret organisation, competent. Irregular warfare 3, persuasion 2, doctrine 1. −0.2M, trust +5, 6 man-hours fewer, and one skeleton (post-war executions).

Without an origin (quick start and tests) the service is a single independent branch of average craft with no capabilities.

### 29.2 Branches, duties and forms
**Duties.** There are four: security at home, intelligence abroad, military intelligence and signals. Each belongs to exactly one branch. The layouts are:
1. One service for everything.
2. Home + abroad. Abroad includes military and signals.
3. Home + abroad (with military) + a signals agency.

At founding the organisation can be kept "as it grew up" or changed to a layout. Splitting or merging branches carries tradecraft over from whichever branch held each duty.

**Forms.** Each branch has an organisational form. Each form changes costs, legal powers (warrants), risks and budget. A form's effects for a duty apply only if the branch holds that duty.
- *Independent:* 5% cheaper abroad.
- *Ministry:* +1 warrant, budget +10%, scandals surface 15% more often.
- *Military:* the army is happier. At home, −1 warrant and riskier work. Better readings of the great powers.
- *Police:* at home, cheaper work, +6 man-hours and faster cases; abroad, 25% dearer.
- *Party:* only in autocracies. At home, +2 warrants and more signs noticed. Scandals surface 30% less often; 10% dearer abroad.
- *Patron-funded:* needs a patron. +0.06M a month from the patron, but the government budget is 40% lower. Foreign services recruit our people 10% more easily; work abroad is safer.
- *Secret organisation:* +0.03M dark money a month. +2 warrants at home. Scandals surface 30% more often; budget −20%.

**Wide or tall.** Each branch beyond the first gives +1 warrant, its own legal mandate. It also costs 4 man-hours in overheads, and foreign services find our people 5% easier to recruit, because there are more doors to knock on. In exchange, a scandal lands on one branch only: trust lost to a surfacing skeleton is ×0.8 with two branches and ×0.65 with three.

**Changing the organisation in play.** Reorganising to another layout, or changing a branch's form, costs 0.3M and −3 trust, and each affected branch loses 5 craft in the upheaval. A reorganisation can happen at most once a year.

### 29.3 Tradecraft, training and hiring
Each branch has a tradecraft from 10 to 90, shown as words: amateurish, green, competent, experienced, first-rate.

Craft above 50 lowers the risk of the branch's duties by (craft − 50)/300. Below 50 it raises them by the same amount:
- **Home** duty: risk at home.
- **Foreign** duty: risk abroad, and half as much on operation failure.
- **Military** duty: readings of the great powers.
- **Signals** duty: confirmations.

Programmes for officers:
- **Training:** 0.1M and 90 days, +10 craft, up to 90.
- **Hiring:** 0.15M and 60 days, +6 man-hours, but the new intake lowers the branch's craft by 4. Hiring first rebuilds hours the government has cut. This is the classic choice between quantity and quality.

### 29.4 Capabilities
There are twelve optional specialisations, each with levels 0–3 (absent, basic, capable, excellent). Effects per level:

| Capability | Effect per level |
|---|---|
| Persuasion | recruiting sources +8% |
| Politics and diplomacy | budget +5%; buying silence 15% cheaper |
| Science and technology | operations get ready 10% faster; confirmations +2% |
| Business and money | +0.02M dark money a month; 3% cheaper abroad |
| Press and culture | leaks +8% likelier to bring someone down; our scandals surface 10% less often |
| Signals and codes | confirmations +3%; noise −4% |
| Irregular warfare | 5% safer abroad |
| Military affairs | readings of the great powers +0.07; army grievance −2 |
| Direct action | operations fail 8% less often |
| Criminal investigation | cases 8% faster; trials win more trust |
| Doctrine and ideology | foreign services recruit our people 8% less easily |
| Deep state | +0.5 warrant; scandals surface 12% less often |

**Building a level.** A programme costs 0.12M × the level being reached and takes 60 days × that level. At most two programmes (capabilities, training or hiring) run at once.

**Small countries.** A country of fewer than 10 million people that is not a superpower cannot take a technical capability (science, signals) beyond level 2.

**Renewals.** Each month a capability at level 2 or more has a 5% chance of needing fresh money: 0.05M × its level within 60 days, for equipment, camps, expenses and the like. Unpaid, it loses a level.

### 29.5 Dark money
`ServiceState.illicit` is money outside the books.

Where it comes from:
- *Extortion:* a person's file → Secrets → "Make them pay". This brings 20 + 40 × severity thousand, ×1.5 with documents. It works once per secret, and not on a falsehood without documents. The target becomes bitter (+30 grievance) and an illegal skeleton is recorded. If the target is at home, there is a 15% chance they complain: −3 trust.
- Front companies (business capability).
- A secret organisation's own sources.

How it is spent:
- It pays covert costs first: bribes in operations and the knowers' silence. It never pays for hiring or programmes.
- *Laundering* moves it all into the official funds at 70%, with a 25% chance of leaving a skeleton.

The top bar shows it as "(+0.12M dark)".

### 29.6 Cuts and reform
**Cuts.** When trust is below 25, at most once a year, the government demands cuts. It appears in the inbox under TO DECIDE. The Director has three answers:
- *Offer a scapegoat:* an officer is dismissed; +6 trust; officers' grievance +10.
- *Accept the cuts:* −10 man-hours until hiring rebuilds them; +8 trust.
- *Refuse:* −4 trust.

No answer within 30 days counts as a refusal.

**Reform.** The first time the Director dismissals reach the limit (3), the government does not dissolve the service. It remakes it:
- one ministry branch holding all duties;
- craft averaged and reduced by 15;
- every capability −1;
- programmes, renewals and cuts cleared;
- the files purged, so all hidden skeletons are gone;
- the dismissal count reset to 1.

A second failure dissolves it as before.

### 29.7 Interface
- **Founding screen:** an ORIGIN grid of the origins open to the country. Clicking one shows its page: branches with forms and craft, capabilities, strengths and weaknesses. An *Organisation* picker sits below it, then the directorate points and the Director candidates.
- **Agency file:** sections for ORIGIN, BRANCHES, CAPABILITIES (with due renewals), PROGRAMMES UNDER WAY, dark money, and any demand for cuts.
  - Main actions: answer the cuts, pay a renewal, launder.
  - Menus: *Capabilities ▾* (one programme per capability), *Officers ▾* (train or hire, per branch), *Organisation ▾* (layouts and forms), *Expand ▾* (directorates).
- **Inbox:** demands for cuts and due renewals appear under TO DECIDE and count in the inbox badge.

### 29.8 Not built (yet)
- *Transferable funds* for financing other actors.
- *Customers* who buy intelligence.
- Operations fought branch against branch, chosen by which duty the target falls under.

Directorates (section 4.0) stay as the community's core departments; capabilities are the optional specialisations on top of them.


## 30. Skills shown as numbers again (built)
Hiding every skill behind words made people and the agency hard to compare at a glance, so the
numbers are back. The words stay next to them.

- **Personal files** open with a **SKILLS** table: every attribute the person has, two to a row,
  as the service's estimate. A value the service is sure of is a plain number ("62"); a rough
  one carries its uncertainty ("62 ±8", the estimate's standard deviation); one still no better
  than a guess (uncertainty above 80% of the prior's) is "?". Loyalty and popularity with troops
  run −100..100 and are signed ("−17 ±6"). The Director's own file shows exact numbers. The
  ASSESSMENT prose and GAPS IN THE FILE are unchanged and follow the table.
- **Candidates for Director** show their professional record plainly: "Analysis 62 · Tradecraft
  55 · Management 48 · Nerve 70".
- **Candidates for Section Chief** show the same four skills as the service currently knows them
  (usually "?" or a wide "±"), so the choice is still partly blind but readable.
- **Capabilities** read "2/3 (capable)", in the agency file, the founding screen, programme
  buttons and reports.
- **Branch tradecraft** reads "Tradecraft 62 (experienced)" out of 100.
- **Directorates** read "2/4 (solid)" on the founding screen and in the agency file.
- **Trust** was already a number again ("Trust 55", "shaky (54/100)").

Code: `DocumentWriter.estimate_number` and `skill_table` (`ui/documents/document_writer.gd`),
`AgencySystem.skill_numbers`, `CommunitySystem.level_words` / `craft_words`.

## 31. Director attributes, influence and growth by doing (built)
Closer to the inspiring game's character model, in PUČ's own names and numbers: few headline
numbers that each touch many mechanics a little, and people who change by doing their work.

**The Director's five attributes** (0..100, 50 is ordinary; `Agency.DIRECTOR_ATTRIBUTES`,
attributes with `"director": true` in `data/character_attributes.json`). Effects scale with
(value − 50) / 50, so a Director at 100 gets the full amount and one at 0 the opposite
(`Agency._director_mods`):

| Attribute | Effects at 100 |
|---|---|
| Standing | confidence gains ×1.25 (`praise_mult`), silence −15%, source pitches +10% |
| Staying Power | confidence losses ×0.75 (`blame_mult`) |
| Ingenuity | budget +10%, programmes 20% faster (`programme_mult`), +15K dark money a month |
| Flair | operation risk −12%, operations ready 10% faster, investigations 15% faster |
| Judgement | work at home and abroad −8%, cleaner signs (noise −10%), +6 man-hours |

- Every change to the government's confidence now goes through `GameSession.change_trust`,
  which applies Standing and Staying Power.
- Candidates are rolled at 30..70 plus their career's leaning (`"director"` in
  `data/chief_backgrounds.json`: a businessman leans to Ingenuity, a professor to Judgement, an
  army officer to Staying Power...). The founding screen shows all five on each candidate, the
  candidate dossier ("As Director: ...") and the agency file show them too, and the Director's
  own file has an AS DIRECTOR table with exact values. For anyone else with these attributes the
  table shows the service's estimate.
- A Director without them (an old save) keeps the earlier effects of analysis, tradecraft and
  management.

**Growth by doing.**
- Each January the Director gains 1 to 3 points in two random attributes ("A year in office").
- A finished operation raises the tradecraft of the branch that ran it (home or abroad) by 1, and
  gives a 30% chance of +1 Flair. A failed one costs the Director 1 Standing
  (`CommunitySystem.learn_by_doing`).
- A Section Chief working in the field has a 25% chance each month to gain a point of
  tradecraft (up to 90).

**Influence.** Every person has one headline number, 0..100, shown in their file: a base for
their position (`"influence"` in `data/roles.json`: head of state 80, minister 55, general 50,
journalist 30...), plus half of what they have built up by acting (`ActorState.influence`),
wealth, +10 for commanding a unit, the Director's Standing, and ×0.4 once out of office
(`core/actors/influence.gd`). For now it is shown, not yet used to gate actions.

## 32. Hold over people (built)
The heart of the inspiring game's espionage: people are the battlefield, and what matters is how
far they do what we ask. Mechanics only; the names and numbers are PUČ's own.

**Hold, 0..100** (`core/intel/hold_system.gd`, shown in every person file as "Our hold: 60/100
(our source 45, retainer 15)"). It is never bought outright; it is recomputed from what the
service has around the person:

| Part | Hold |
|---|---|
| The person is our contact / source / agent | 10 / 45 / 70 |
| Each of our sources in their circle (shared faction, same country) | 8, up to 16 |
| Each secret we hold on them | 12, up to 24 |
| A secret we already extorted them with | 20 |
| A retainer: money every month (10K + influence/4, dark money first) | 15 |
| Pressure: leaning on them with a secret (they resent it, grievance +20) | 30, fading 4 a month |
| The Director's established personal contact | 25 |

**Others hold people too.** A person secretly working for a foreign service is held 60 by it,
and our hold can never go past the 40 left. Once we suspect it ("probably" or better), the file
says so.

**Nudges** (`data/nudges.json`): with enough hold, ask a person to act. Each nudge has a place
(home or abroad), the roles it fits, a minimum hold and influence, a cost and a base risk. It
works better the more influence the person has (× 0.5 + influence/100). The same person can be
asked once every 90 days.

| Nudge | Where | Hold | Effect |
|---|---|---|---|
| Speak for the service | home, influence 30+ | 25 | confidence +2..+6 |
| Sign warrants for us | home: minister, police chief, head of state | 35 | +2 warrants |
| Calm the street | home: journalist, cleric, union leader, opposition | 40 | stability +2..+6 |
| Find us money | home: minister, head of state, industrialist (influence 40+) | 50 | grant 0.08–0.16M |
| Stand firm | home: general, police chief, military intelligence | 50 | grievance −25; gives up a plot he is in |
| Stir the street | abroad: same as calm | 40 | their stability −2..−8 |
| Pass us papers | abroad: minister, general, head of state, intelligence chiefs | 40 | close portraits of 3 colleagues; a great power's true posture |
| Lean our way | abroad: minister, head of state (influence 40+) | 60 | a great power steps back a rung; elsewhere their security service eases off |
| Step down | anywhere, most roles | 75 | resigns; abroad the country is shaken |

**Exposure.** Chance = base risk × (1.3 − hold/100), abroad × (0.6 + host security/100). Exposed:
the hold is burned for a year, the person's grievance +30, retainer and pressure end. At home
it is a scandal (confidence −4, a grey skeleton); abroad a row (confidence −2, a great power
climbs a rung).

## 33. National aims (built)
What a government wants, one to three aims per country chosen from its situation
(`core/intel/aims_system.gd`, `data/national_aims.json`): restore order (stability under 45),
keep the government in power (autocracies), keep the great powers from the brink (great powers),
know what the hostile great power intends, keep foreign hands off the government (non-aligned
first), win friends abroad.

- The home country's aims are judged at every government review next to the agenda: +3
  confidence for each met, −2 for each missed. They are set at the start, again after a coup or
  any change of government, and revised every five years.
- How each is met: the same leader still rules; stability 55+ or 5 above where it was when the
  aim was set; a station or a source (not a mere contact) in the hostile great power; a hold of
  40+ on an influential (40+) person abroad; no free official we suspect ("probably") of
  working for a foreign service; neither great power showing above rung 3.
- Country briefs show every country's aims ("As far as we can tell, its government wants
  to..."), and the agency file shows ours with how they stand.

## 34. Briefings (built)
Three regular papers from the deputy (`core/intel/briefing_system.gd`, report kind "briefing"):
- **The week:** every Monday, the last seven days' news, home stability and confidence, and the
  great powers' shown rungs. Quiet weeks send nothing.
- **Situation report:** on day one and every five years: the country, its aims, the service in
  figures (funds, dark money, stations, sections, sources, branches, people we hold 25+);
  later reports add the past five years (news count, reviews, confidence gained, Directors).
- **The deputy's advice:** monthly, when there is something to say: short money, cuts awaiting
  an answer, renewals due, a free programme slot, dark money to launder, sources close to being
  caught, people we hold well enough to ask something of, aims not yet met.

Balance (10 worlds × 5 years, all origins): confidence averaged 81 (78 before these systems), with
no dissolutions. The bot does not use holds yet.
