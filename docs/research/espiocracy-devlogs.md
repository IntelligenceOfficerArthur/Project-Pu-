# Espiocracy dev diaries: reading notes

Notes from reading all of Espiocracy's dev diaries on Steam (76 posts, July
2021 to November 2026). They record the ideas and lessons, in our own words,
so we can learn from them. PUČ is its own game: we take principles, not
content.

## What this means for PUČ

### Where we already agree (validated by their five years of iteration)
- **Leads are traces of what actors really do** (PUČ §2.3). Espiocracy
  ended up in the same place: hidden actions leave traces → materials →
  investigations (#54, Counter-intelligence II, Terrorism #59). They also
  confirm that **most traces stay dormant until actively dug up**
  (defectors, interrogations, agents, tips).
- **No knowledge tax.** They removed tactical intelligence entirely (#47)
  and say plainly that "pay to see" is the most boring espionage possible.
  PUČ's leads, discrete outcomes and plants fit this.
- **Sections as units on the map, not lone hero spies** (#52, #58), with
  officers inside and tradecraft. "Top operatives" became "top sections":
  the same move PUČ made.
- **Missions are about counter-intelligence and investigation, not
  quotas** (#32: report quotas turned the game into an "intelligence
  mill"). This matches the user's instruction.
- **A main character came back** (#63 Spymaster) after they had rejected a
  Director in #53. PUČ's mortal, dismissible Director with succession and
  deputies is the right call.
- **The government judges you through trust** (and need); losing it brings
  downsizing, reform or dismissal (#17, #32, #53).
- **Documents and reports instead of pop-ups** (#42, #43): they dropped
  classic random event pop-ups entirely for a while.
- **A generated world beats hindsight** (#36: the Philby problem). PUČ's
  fictional world generated each run solves this from the start.

### Ideas worth adapting (in PUČ's own form)
1. **Investigation objectives** (Counter-intelligence II). When the player
   opens or runs a counter-intelligence case, choose a goal: *exploit* (turn
   and feed false information), *learn about the enemy*, *stop by all
   means*, *prepare a trial*, or *bury it*, plus an aggressiveness setting.
   This gives a section's "Counter-intelligence" mission real choices
   without adding a quota.
2. **What / Who / How discovery** (#34). Counter-intelligence learns in
   steps: *something is happening* → *which service or which person* → *what
   they are doing*. PUČ's leads could reveal a plan in these three stages
   instead of all at once.
3. **Trust *and* need** (#32). Need rises with threats (a coup plot, a
   bombing, a war). Failing to stop a threat lowers trust but raises need.
   This feeds the budget, and being *too* good makes the service look
   unnecessary.
4. **Sections travel by cover, not distance** (#52). An optional later
   step: arriving in a hostile country without cover means being watched
   from day one. A station builds regional covers, and a "centre of
   gravity" (a former colonial power, a shared language) makes a country
   easier. This could add to PUČ's travel days.
5. **The spy ladder and exits** (#44, #65): sources (many, unnamed,
   competed for) → agents (recruited by a pitch, tied to an actor) →
   high-value spies (moles). Ending a spy's career is a dilemma: exfiltrate,
   terminate, or **burn** them for one last big success.
6. **False intelligence only where it counts** (False Intelligence). One
   "falsehood" value, only on deliberate fakes. Grading uses reliability ×
   credibility, judged by your own analysts, so a true report can be
   rejected. The prize is **attribution**: trace a fake back to the double
   agent. The **barium meal** is a ready-made mole-hunt tool for PUČ §9.
7. **The deputy disgraced by association** (#63). A deputy grows faster but
   becomes unavailable or damaging if the Director falls in disgrace.
   Also **one personal contact developed at a time**.
8. **Implicit messages between services** (#55). Actions *say* something
   (beatings, expulsions, foiled agents), and the receiver gains reactions.
9. **Laws: illegal / grey / legal** (#58). Illegal acts create a secret,
   grey ones can be outlawed later. This fits PUČ's warrants.
10. **Pacing as onboarding** (Onboarding Complexity): a "fog" at the start
    that lifts, a deputy's memo with recommendations, a five-yearly
    situation report.
11. **An attention budget** (Advanced UI/UX): at most 1 interruption per 10
    minutes normally, 10 in a crisis; the rest are queued.

### Pitfalls they ran into (to avoid)
- **Optimal play collapsing to "do everything":** "contact everyone,
  shuffle targets" (#22) and "launch every top-scored operation" (#34).
  Fix: autonomy for routine work plus scarce, contested resources.
- **Five fixed outcomes shrink to two in practice** (#26). Prefer
  side-effects that come from what actually happened (breadcrumbs, alerted
  targets).
- **Turf wars between your own agencies** are frustrating, not fun (#53).
  Keep red tape small.
- **Too much bookkeeping:** they cycled between upkeep and no upkeep (#32 →
  #58). The constant was *few, legible* money decisions.
- **Mechanics that are too flexible become bland** (#33); the UN is a
  development graveyard (#49).
- **Watch how the game reads to players:** too many characters reads as
  X-COM, too much management as a tycoon game, too many numbers as an RPG
  (#9).

### What we must not take
Their specific content and presentation: names, the real-world map and
history, UI layouts, the "spymaster" attributes as a set, achievement names,
their terminology as product features. PUČ keeps its own fictional world,
its document-first desk, and its own systems. These notes are for
principles and lessons only.

## Notes per diary

**#1 The Vision.** The player is neither a nation nor a character but the
agency, between the two and above them. Every decision is carried out by
characters and affects characters. The leader asks the agency for advice
(war, crises); sometimes the agency runs diplomacy. Principles: homage,
meaningful strategic decisions, immersion. Avoided: a doomsday clock, hidden
bias, humour. They do not shy from dark content. *(At first there was no
Director character; later diaries add a spymaster.)*

**#2 1946.** One start date at a historical tipping point, where the
player's early moves (an election, a referendum) change the outcome.
Simulated processes: occupation, civil wars, trials, changes of government,
new states, migrations, nuclear and missile programs, technology. The source
is a real CIA Berlin station report: 27–40 staff, 200–500 reports a month,
up to 125 agents. Two layers of play: major operations and regular
espionage. Lesson: every productive network has a disposal and liquidation
cost later.

**#3 Views & Ideologies.** A view is a mental state about a subject
("fear of nuclear war", "guilt after the war"). It has influences, a main
cause, links to other views and direct effects on decisions. An ideology is
an ordered list of views with maintainers (parties, leaders) and sources
(books, constitutions). Ideologies split like heresies. Agreement between
ideologies drives diplomacy. Propaganda changes views, never results
directly.

**#4 Populations.** Ethnic groups on a grid with a "social proximity" matrix
(it matters for spying abroad and for assimilation). There is no unrest
number: discontent lives in views and comes out through influential actors
(movements, unions, terror and guerrilla groups) that emerge from the
population. Population centres (capital, big cities) are where operations
happen. *(Later mostly replaced by actors.)*

**#5 Political Parties.** Parties are actors. They come as mass, cadre,
cadre-mass or underground, and have factions with their own views (a faction
can be purged and the party changes). They have goals and actions:
campaigns, pushing policy, raising funds, changing their ideology. Hidden
information is shown as blacked-out lines. Banning a party pushes it
underground and can weaponise it. Elections are skewed by voting rights,
intimidation, fraud and repression. Campaigns change views, not votes, so
propaganda aimed at a group that cannot vote does nothing at the ballot box.

**#6 Actors.** Everything is an actor, including organisations and whole
sectors: leaders, authors, scientists, celebrities, parties, movements,
companies, institutes, media, mobs, unions, terrorists, guerrillas,
churches. Actors have type-specific actions, relations, goals and abilities,
and they build stories. They are historical and generated; generated ones
come from the population, so a leader holds views popular in their youth.
When an actor is lost, a contender fills the gap. One influence number per
actor (recent results, legal role, size, relations, history) unlocks actions
and sets their reach. Actors act on competence, traits and goals, so they
are not always rational. History is not deterministic: Stalin replaced is
not a copy of Stalin.

**#7 Contacts & Targets.** This answers the critique of Balance of Power and
of espionage in other games: random, mana-based, no planning, no
counter-intelligence, no strategy. Espionage here is mostly *constructive*.
- **Targets** are long-term surveillance of an actor or a whole country.
  They build tactical intelligence, which unlocks and improves operations,
  and opportunities and events come up along the way.
- **Contacts** are long-term covert relations, with friends or foes, built
  on trust. Through them you fund, protect, smuggle, arm, threaten or steer
  the actor. Trust is crossed in steps, by explicit commitments.
- Contacts act on their own: tip-offs, asking for help, exploiting you,
  walk-ins.
- **The List:** one ordered list of contacts and targets. The order decides
  where attention goes, which replaces micromanagement, and the operatives
  available cap its size.
- The list can be stolen by enemies, and knowing it is counter-intelligence
  gold (turn a contact into a double agent, ambush a known target).
- Agencies keep back channels with each other.

**#8 Intelligence Agencies.** Agencies are actors too, with diplomacy
between them (negotiation, deals, non-aggression that ranges from a promise
to a binding act). All known agencies are targeted by default. The player is
the whole intelligence community, and its structure differs by country. A
revolution can reset the structure, which works as a way to recover.
- **Internal management is like a city builder:** the main resource is
  staff, and the "buildings" are agencies with sections.
- **Budget:** a share of the national budget set by three things (threat
  kept down, strategic intelligence, relations with the leader). The player
  gets positions to fill, not cash to spend freely.
- **Optional task sections:** direct action, forgery, embassy burglary,
  illegals, honeypots, poison laboratory, aerial reconnaissance, paramilitary
  training. What is allowed depends on the law.
- Everything is carried out by operatives.

**#9 Operatives (outdated; later replaced by sections).** Smiley, not Bond.
The player sees only the top operatives. They sit on a 2D expertise map:
technical ↔ human, counter-intelligence ↔ foreign. They work on their own
where they are posted and grow by doing, not by skill trees (or they turn to
drink after too many killings). They bring opportunities and rarely cause
trouble. Depth over breadth: parameters rather than +X% traits; traits are
rare and exceptional (PTSD). Veterans of the player's wars become
operatives. Top operatives form cliques: a like-minded group works well
together but goes stale, and the group's views matter (an anti-Asian group
hurts an Asian alliance). They live on after service as authors or
presidents.

**Lesson from #9.** How players see the game is a design constraint. Too
much character focus made it read as an "X-COM clone", too much management
as a tycoon game, too many numbers as an RPG.

**#10 Regular Espionage.** The Cold War suits espionage: frequent changes of
government, strong individuals, decolonisation, and almost no military
conquest. Espionage is the way to expand.
- **Tactical intelligence** is a 0–100 value per country and per actor.
  - It works as a *discovery mechanism* (positive), not a knowledge tax:
    extra information, an actor's plans, secrets, extra risky operations,
    better outcomes, help to counter-intelligence.
  - Discoverable items are shown crossed out, not hidden, so the player
    sees what is there to learn.
  - The value is a sum of decaying components ("neighbouring country +5",
    "post-war chaos −20, expires in 2.7 years").
  - Enemies who learn about you can be set back by reorganising and burning
    blown covers.
- **Local infrastructure:**
  - Embassies host stations, which are rare: a few for small agencies, a
    few dozen for superpowers (the CIA had 47 in 1952).
  - Covert structures: safehouses, courier rings, cover organisations,
    illegals, sleeper networks, stay-behind armies.
  - Special projects: the Berlin tunnel.
- **Exposure has consequences:** a blown structure is lost, embassies are
  scaled down and people die (the Athens station chief was killed).
- Building a network everywhere is "the conquest" of this game. Weak
  post-war states invite the player to become a hidden puppet master.

**#11 Strategic Materials.** Strategic materials are items you can
"capture the flag" with: war plans, blueprints, devices, uranium, and
*secrets*. A hidden assassination or coup becomes a material known to the
plotters and witnesses, and to a paper trail. Materials come from the
history and from actors (an anti-X general draws up an invasion plan for X).
Knowledge goes stale: the author resigns but remembers, a plan is replaced,
and someone holds an obsolete copy. You know all your own country's
materials, so you can guard the people with access and run double agents
who feed false plans. Knowing *that* a material exists is a meta-layer
before stealing it.

**#12 Operations (v1).** Operations are modelled like battles, between an
attacker and a defender. The defender starts with passive preparation and
can discover the operation partway through (depending on their tactical
intelligence) and respond, possibly in back-and-forth rounds.
- **Five outcomes,** from very negative to very positive: an assassination
  can leave the victim injured rather than dead. The probability is shown as
  one 0–10 number.
- **Risk points** are separate from the outcome: border crossings, the
  approach, exfiltration. A failure at a risk point is handed to the
  *defender* to decide: abort, ambush, follow. Even failure comes with some
  uncertainty.
- **Examples:**
  - Propaganda needs high tactical intelligence and media contacts.
  - Assassination needs a long targeting first, and it wears down the
    operative's health.
  - Installing an operative opens new possibilities, up to a mole rising in
    an enemy agency.

**Christmas 2021 AAR (Czechoslovak service, 1946).** A model of good play
texture:
- A compromised home service (Soviet advisers, a communist-dominated police).
- Trading harmless intelligence to the Soviets for money and their
  complacency.
- Secret funding of anti-communists through contacts.
- A covert channel to the Americans; trust bought with stolen Soviet order of
  battle.
- Hiring under-qualified staff, so only simple operations for a while.
- Preparing many operations and launching them **on the same day**.
- Purging advisers at the cost of experienced officers.
- The next threat (separatists backed from abroad) is already visible.

**#14 Counter-intelligence.** Counter-intelligence is "the critical
ingredient of fun" (KGB had about 200,000 counter-intelligence officers).
- **Surveillance as domestic infrastructure:** mobile surveillance groups,
  embassy watch, observation posts, mail interception. A denser network finds
  more, but too much surveillance causes political scandal.
- **Borders are the main risk point.** You can lobby for visas and closed
  borders.
- **Police and secret police are separate actors.** The player is not the
  truncheon: supporting the secret police helps counter-intelligence but
  hurts the people.
- **The "list of traitors"** (actors in contact with foreign services) is a
  prized material. You can also *infer* it: who suddenly gained influence,
  who became vulnerable.
- **The country is under constant invasion.** Foreign assets are only partly
  found, and it is often better to watch them and catch them red-handed: the
  known enemy is better than the unknown.
- Counter-intelligence also creates risk points the attacker can see, which
  deters them.
- **Captured spies:** interrogation, expulsion, trial or execution, covert
  murder, silent release, exchange, turning. What is possible depends on the
  law and on immunity.

**#15 Political Changes.** Governments change through a Markov chain of
political states. Transitions build up pressure from other systems (actors,
crises) plus luck; elections are scheduled transitions. A slow
democracy↔autocracy axis gives years-long trajectories: a strong democracy
cannot become a dictatorship overnight, and democracy cannot be "installed".
Each country has its own tools: specialisations, legal limits (no
assassinations after JFK) and agreements between agencies. A minor country's
agency mostly fights over its *own* internal changes. The game does not tell
you which change is best; it builds in moral and economic ambiguity.

**#16 State Power Index.** A single 0–100 score from about 50 real
indicators (economy, military, diplomacy, resilience, culture, future), each
normalised as distance to the frontier: the worst is 0, the best is 100, the
rest are proportional. This avoids failure traps and snowballing. The score
partly sets the agency's budget, so the agency cares about its country's
strength, and the player can move any indicator (industrial espionage,
resources, culture).

**#17 Interaction with the Leader.** "If you start in the USSR, Stalin is your
boss." The leader is an actor linked to the agency by **trust** (public
opinion of the services, the leader's personal stance, successes, failures,
the leader's pet objectives, decisions).
- Trust sets the budget. Losing it badly dissolves the agency: a soft game
  over.
- **Recommendations come with accountability:** advise mobilisation and you
  are judged by what happens. Bigger, less logical asks carry higher stakes.
- The leader **asks you for advice** in a crisis, and you can sway them with
  materials.
- Bad advice costs credibility even when it is overruled. Being on the right
  side of history is what counts.
- The leader drags the service into shady affairs, oversteps the chain of
  command and blames it for others' mistakes.

**#18 Decolonisation.** Colonies and occupation zones are proto-states:
their own set of actors, run through outside actors (an administration, an
army). There is no built-in anti-colonial conflict; the conflicts are
between groups. Nations form from population identity, but states are made
by concrete actors.
- **You can play in a colony** as a small underground group of fixers with no
  immunity and no surveillance apparatus. Contacts carry it, and it moves the
  persona towards characters.
- **Empires** ask you for advice (intervene ↔ flee). Repression is done by
  the army or secret police unless you choose to do it yourself.
- **There are many routes to independence.** Borders follow actual control.
  New states face factions and neighbours and must avoid neo-colonisation.

**#20 Science & Technology.** Technology is modelled as paradigms (Kuhn):
S-curves, shifts, normal development in sub-cycles, and wrong paradigms
backed by powerful actors (lobotomy, Lysenkoism). Paradigms are global, and
countries master them through actors. A "STEM stock market": betting on a
shift also causes it. A shift happens to one actor, the origin country can
hide it, and other agencies hunt for it. The agency strengthens or sabotages
actors, moves scientists (Paperclip) and smuggles materials.

**#21 Space Race.** The reward is ideology and propaganda, not prestige
points. Spy satellites are a new collection tool. Points of divergence
include the militarisation of space and never stopping after Apollo.

**#22 Contacts & Targets 2.0.** **The core loop is expanding the player's
agency:** you unlock tools that unlock more tools. Interaction with actors
starts with five operation families (Recruitment, Infiltration, Cooperation,
Subversion, Elimination), and success taps into *the actor's own actions*. A
recruited writer can be nudged to write or drop a book. Actors become the
battlefield, contested by several agencies at once (double and triple
agents). Recruitment uses MICE: money, ideology, coercion, ego.
- **Playtest lesson:** the old list was optimally "contact everyone, shuffle
  targets constantly", so it was dropped.
- **What replaced it:** operatives build relations and spy *autonomously*
  around their stations and cells, and the player only nudges the focus
  ("focus on terrorists").
- **The intelligence ladder:** spot → develop → source/informant (random
  intelligence) → agent (directed, used in operations).
- **Resources:** money from many sources (budget, partners, actors with
  strings attached, illegal). Staff in three tiers: amateur, professional,
  elite. A special budget covers big items. The operational budget was
  abstracted away, and the black budget was replaced by opportunities.
- **Operations now have simulated endings:** details, consequences,
  evidence. Five fixed outcomes were too stale.

**#23 Secrets & Opportunities.** Espionage as a **knowledge tax** ("pay to
uncover") is the sin to avoid. Instead, the world is full of discrete
secrets and opportunities.
- **Secrets** are memories (of perpetrators and witnesses) plus evidence
  (photos, recordings, documents). Sensitivity depends on local values and
  the times: believing in communism is a secret in the US but not in the
  USSR, and an affair is shameful for one person and boasted about by
  another. It is a continuous scale, not yes/no, and allegations, forgeries
  and hard evidence weigh differently.
- **Leaking** can end careers or topple governments. **Giving a secret to
  the government** can get you funding to act.
- **The agency makes its own secrets:**
  - A secret exists from the day of planning, and need-to-know limits it to
    the participants.
  - What to do with participants who know too much?
  - The worst secret, "grand treason", ends the game.
  - Smaller ones: illegal wiretaps, enhanced interrogation, creative
    accounting, deals with gangs.
- **Opportunities** are discrete extensions of agency ("intercept X in
  transit", "steal tech at an expo", "funding you can pass to an actor") with
  time windows and conditions. They are earned, bought, given or found. They
  work as a favour economy, make a failure worth something, and can be faked
  to bait rivals.

**#24 Spy Gear.** Simulationist: an item's properties come from what it is
(entity → physical object → small item → spy gear), so behaviour emerges
without special rules. Gear comes in tiers (standard, unusual, large
projects such as the U-2). Operatives invent gear by doing (many
assassinations → better weapons). A genius can be worth a whole laboratory.
Gear is non-core, so only the most interesting items are kept.

**#25 Guerrilla Warfare I.** People take up arms for real reasons
(illegitimacy, self-determination, foreign interference, ideology, religion,
repression, crisis, a vacuum, a weak opponent, available weapons) plus a
spark. Some populations will not rise at all (exhausted post-war Germany).
- **There is no first day.** Violence escalates quietly, disguised as crime.
- **Two resources:**
  - **People:** few fighters to many supporters (7,000 for a million), and
    the population is everyone's intelligence source.
  - **Weapons:** physically simulated flows, caches and borders.
- **Neutral actors are opportunistic** and side with whoever protects them
  and looks set to win.
- **Ambiguity everywhere:** collective punishment angers villagers at both
  sides, and patrols hurt morale while their absence breeds insurgency.
- **Victory comes through conventionalisation** (administration, heavy
  weapons, defecting units, foreign troops). Holding the capital is not
  required.

**#26 Simulation Engine (important for us).** Five fixed outcomes collapsed
in practice to two or three (players avoid the bad, can't afford the best).
The fix:
- **Non-exclusive side outcomes that come from the course of action:** "the
  recruitment worked, but a careless meeting under surveillance left
  breadcrumbs".
- **Chains of actions,** and simulations that spawn simulations: across (one
  operation leads to the next) and down (the recruitment pitch as a
  conversation sub-simulation).
- **The engine is a universal small game:**
  - phases
  - roles
  - capabilities (fixed)
  - developments (change during the run, e.g. trust)
  - objectives
  - actions per role
  - events (happen *to* participants)
  - reactions offered to the player
- **Every participant has a "background" action** (agency: preparing;
  target: daily life; counter-intelligence: routine surveillance) that hooks
  into everything else.
- **Design lens:** progress comes from active agents doing things, not from
  waiting.
- **Player agency inside an operation:** change the objective, speed up,
  pause or lie low, abort, optional costly actions, choosing between leads
  (A, B or C).
- **Also used for** operative backstories, coups, negotiations, Monte-Carlo
  AI, and even a football match.
- **Optimisation:** a weighted balanced tree makes one random check per tick
  over all events.

**#27 Guerrilla Warfare II.** Lists of options:
- **Counter-insurgency:**
  - Spread defences.
  - Learn of ambushes and counter-ambush them.
  - Hit weapons flows.
  - Propaganda.
  - Capture and interrogate.
  - Resettlement, bounties and amnesties.
  - Hunt double agents in your own ranks.
  - Handle massacres (trial or cover-up).
  - The loss of an operative becomes a chance to strike or pursue.
- **Insurgency:**
  - Recruit, smuggle, build camps and fortify.
  - Infiltrate the police.
  - Free prisons.
  - Provoke indiscriminate repression.
- **Game over** when all operatives are lost.

**#28 Governments & National Interests.** A government is a group of actors,
including the agency, sitting in bodies whose legal powers (propose,
approve, veto) come from a constitution that can itself be changed.
Unlimited politicking: meetings, favours, evidence, pressure. The big
decisions (war, joining a pact) happen at a covert meeting of the most
influential people, the agency among them. **National interests** are shared
"focus on X" views (rebuild after the war, get the bomb, neutrality, protect
citizens abroad). They replace focus trees. They are publicly known, so
enemies target them (sabotaging the rebuilding). They take the place of
casus belli.

**#29 Conventional Wars.** "Not a wargame": NATO counters and simulated
battles. The agency plays the special-forces part. War plans are materials
(defensive ones are routine, offensive ones are prized). The player's
reconnaissance and sabotage open paths that the army then follows. There is
no war score, only a contest over strategic targets. Communication channels
allow small agreements that lead to peace. Actors use an unpopular war to
mount a coup. Wars are a windfall for military intelligence. Alternatives
they considered: a deception game, a "private empire of sources" like Donald
Nichols, a war room of uncertain reports.

**#30 Nuclear Brinkmanship.** Nuclear weapons are *psychological* weapons.
- **The escalation ladder (Kahn):** each country has a *real* position and a
  *perceived* position, sometimes a third, secret one. It works like poker
  chips: play truthfully to build credibility, then bluff.
- **The real position** is costly and slow to raise; the gap to the
  perceived one is limited and hard to defend.
- **Hiding a real escalation** (Cuba) works until intelligence finds it.
- **Society shapes perception** (films, drills, panic).
- **The taboo bar** is the highest escalation anyone has reached; once broken,
  the world adjusts to it.
- **No doomsday clock,** because a global counter would erase unreliable
  intelligence and local context.
- **Nuclear plans are drawn up by the agency,** with leaders amending them
  (Kennedy struck Warsaw off the list).
- **Optional accident rule** (Petrov).

**#31 Biological & Chemical Weapons.** Post-war stockpiles are world
entities that can be found, stolen or destroyed. Developing them is the
agency's job and is always a *secret*, and they can be traded (VX for
thermonuclear blueprints). Starting historical positions can be randomised
so hindsight doesn't help (e.g. the timing of a known post-war plot).

**#32 Intelligence Agencies 2.0 (important for us: resources).** "You are
the master of people and funds."
- **Money:**
  - **Contributors** (Defence, Foreign Affairs, Justice) pay monthly for
    reports. Each pays from its department budget (from the State Power
    Index) × its **"trust and need"**.
  - Trust rises with successes and falls with failures. *Need* rises with
    terror, wars, tension and hostile activity. Putting both in one number
    explores fear-mongering and making yourself obsolete by being too good
    (funding collapsed after 1989).
  - **Three pools:** operational, restricted (only for one area, e.g. the
    FBI), and illicit (only for covert spending; must be laundered before it
    can hire staff).
  - **No upkeep at all:** all spending is one-off (a hiring campaign brings X
    officers). This gives fast feedback with no babysitting.
  - The brake comes from contributors instead: big failures cost money to
    cover damage, and losing trust brings **downsizing events** (pick
    scapegoats, cut staff), then a reform with purges, or losing a
    contributor.
  - The contributors change with the regime: the Party, an Interior
    Ministry, or a president's office in small democracies.
- **Staff:**
  - Zero officers means game over.
  - **Regular officers** are a currency in pools per agency, each with an
    average tradecraft (training, field use, working with better partners):
    quantity against quality.
  - Office life: factions around views can refuse orders, go rogue or
    defect.
  - **Twelve capabilities** are developed like a tech tree: social
    engineering, politics, science, business, media, digital, guerrilla,
    military, direct combat, criminal investigation, philosophy, deep state.
  - The population's literacy limits sophisticated capabilities.
  - **Top operatives are point-buy:** good and bad traits from a pool of
    points; take alcoholism to afford more skill.
- **Dropped ideas:** mana pools, yearly budget negotiation, work-time as
  action points, full bookkeeping, levels 1–100.
- **Intelligence is not counted:** no report quotas (that made it a
  "Euro-game intelligence mill"). Value is local and discrete: steal *the*
  Secret Speech, get the uranium.
- **Cut to avoid a bureaucracy simulator:** oversight and red tape.

**#33 National Assets.** Assets are passive (not actors): infrastructure and
objects of national importance on the map, in eight sectors (deposits,
electricity, transport, works of art, ...). They model post-war damage,
foreign control (Soviet-run uranium), ownership, development, the real
reasons terrorists pick targets, famines, war targets, and the protection of
critical infrastructure. Government investment works by a "mass
negotiation": actors propose upgrades backed by influence ÷ cost. Lesson:
economic actors that don't act were replaced by people (business leaders).
There is a balance to find between hard-coding and flexibility: too flexible
becomes bland and interchangeable.

**#34 Operations 2.0 (important for us: counter-intelligence information
model).**
- **A hierarchy of attention:** pick only a category ("eliminate X, however
  you like"), or a type ("expel, not murder"), or go down to tactics ("burn
  agent Y to distance us from the forged evidence"). There are 8 entry
  points into operations.
- **Any entity can be a target,** including a witness to the last operation.
- **The 0–10 prospective score** is now a description plus an influence on
  the simulation, not a probability.
- **Player options during an operation:**
  - pause (lie low, lose the tail)
  - abort (which may need a daring escape)
  - reactions asked by the operatives
  - "calls", which are trade-offs that change as the operation goes on
- **Each operation runs a step-by-step simulation** towards a final attempt,
  which is its own minute-by-minute sub-simulation (the recruitment pitch).
  Its quality depends on tactical intelligence and trust, which the
  operatives build with continuous and one-off actions.
- **Situational intelligence:**
  - Each *participant* (attacker, target, counter-intelligence, press,
    police) has its own 0–100 knowledge of the operation. The target and
    counter-intelligence start at 0.
  - Rumours, probing, evidence and contact raise it. A false trace lowers
    others'; sloppy tradecraft raises others'.
  - Cover strength sets the thresholds to learn three things about each
    participant: **What** (a participant of this type exists), **Who** (its
    identity) and **How** (methods, objective, progress).
  - Each action has a visibility threshold: at half of it you see that it
    exists (blacked out); below that you see nothing.
  - **Counter-intelligence view:** routine surveillance gives a whiff (a
    category, a target, or an agency). Then you chase leads to uncover each
    part of what, who and how. Discoveries chain like dominoes (find the
    press involved → pressure them → learn what they know).
  - **Attacker view:** watch for counter-intelligence sniffing, and reach
    "how" to know whether it is a quiet expulsion or an ambush.
  - **Target view:** clueless until the final approach.
  - **Active cover:** a costly false what, who or how (pose as the press or
    as another agency), with fake actions to match.
- **Shelved:** operatives reporting to the player and lying about what they
  did (too painful to balance).
- **Degenerate-strategy lesson:** the fear of missing opportunities led to
  auto-scoring every possible operation, which led to "launch all the top
  scores", which needed more fixes. Operations are a Rubik's cube.

**#35 The Map.** A pre-rendered 2.5D relief from a CIA-style Robinson
projection, with a paper option. The political map shows de facto states:
stripes for occupation and for areas held by militants. There are no
provinces: the world is a 5100×2650 grid, and people travel in coordinates.
Peace borders are suggested from a database of historical and natural lines,
which fades as time passes.

**#36 Worldbuilding.** Everything is an entity, either a physical object or a
mental concept, with hierarchical categories, so any trait or interaction
applies broadly ("Sea of Rubble" fits any infrastructure, "Impulsive" any
person).
- **A mental concept lives in minds and records:** an operation is a concept,
  it can be the subject of guilt, and it dies with those who know it unless
  it is written down.
- **Any entity can be selected:** its widget shows details, hyperlinks to
  related entities, and actions.
- **New entities arise in three ways:**
  - derived from existing ones (a population spawns an actor; mergers;
    splits)
  - promoted from a **sub-layer** of not-yet-influential people and
    organisations, so a fallen actor is replaced by a leading sub-actor
    (back them early to profit later)
  - invented by simulation (backstories, witnesses)
- **Historicity setting (10 → lower):** because hindsight ruins espionage
  (Philby: Britain always chases him and the Soviets always recall him),
  lower settings randomise who the moles are, along with places, dates,
  plans and even resources. The default is 8/10, with about two months of
  pre-game simulation.

**#37 Behaviour of Actors.** 1,500–2,500 actors on a tight compute budget.
- **Three needs:** **survival, growth (influence), impact (change the world
  per views).** Each is squared, weighted and summed into motivation, and
  above a threshold the actor acts.
- **Actions are decoupled:** they don't add "+20 survival"; they change the
  world, and the needs are recomputed from it.
- **Choosing actions:** offline simulation data trains a small regression per
  action ("how often does fleeing actually save you?"). Availability, traits,
  personal weights and competence (worse actors choose worse) plus a little
  randomness pick the action.
- **Forecasts:** coarse simulations of the overt future at 2 weeks, 2 months,
  2 years and 2 decades. Actors read them according to their influence,
  competence and access: a leader expecting to lose an election focuses on
  survival.
- **Deep "impact" actions** are chosen by a model trained on the effect on
  the State Power Index, from candidates generated by the actor's views,
  history and relations.

**#38 The Lives of Actors.** Actors also *react* to each other (chains of
reaction become relationships and alliances). They have **routines** that
create openings:
- **Holidays** in a favourite place (interception, or a coup in absentia:
  the 1991 Crimea pattern).
- **Usual workplace** (who bumps into whom; seclusion for safety).
- **Side jobs** (Orwell also works in the press).
- **Campaigning** (travel, less time for other things).
- **Hiding** (big loss of influence in exchange for survival).
- **Heavy drinking** (a weakness, or a bond with another drinker).

"Environmental" events (illness, accident, love) can secretly be caused by
an agency ("it's love at first sight, not a honeypot!"). **Plots** are tropes
as goal-plus-method that take over a mind: revenge after harm is attributed
to someone (including the agency); "unmask the enemy within" drives
McCarthyism. Each country has a limited **pool of influence** (enough for
4–30 actors). One actor's gain is the others' cost, crowding eliminates the
weakest, and power vacuums are measurable and produce grabs for power.

**#39 AI Players.** The AI is built like a chess engine. The player's state
is a position vector with **no cheating** (only what a human would know).
The engine generates legal moves and simulates each move with simple
"one-sentence" rules. **Mobility (number of legal moves) ≈ agency** is a
strong single measure: increasing mobility produces sophisticated play. The
AI is designed in from the start, mechanics are reshaped for it, and an open
API lets anyone add AIs. Difficulty means smarter or dumber AIs, not
handicaps.

**#41 Intelligence Programs.** Spy gear became **programs** (1–5 slots by
size). Some start in progress (code-breaking legacies, a poison lab).
- **Technical programs:** radioactive tracking, poisons, spy planes,
  satellites, special platforms. They need paradigms, capabilities and
  sometimes convincing a general.
- **Operational programs** (continuous, with no single target): mass
  surveillance (mail, typewriters, switchboards, up to 1 informer per 7
  citizens), control of opinion, decryption, field programs (breaking into
  embassies). Some are unlocked by events (a war enables censorship; a
  duplicated cipher pad starts a decryption effort).
- **Ordinary gear** arrives in the background, partly at random, and faster
  with free slots, so leaving a slot empty is a decision.

**#42 Reports (important for us; we already use documents).** "Grand
strategy games lack what every government office has: reporting."
- **Star any entity to get regular reports:** first an introduction, then
  changes since the last report, and a final summary when the subject ends
  (an election).
- **You start with some starred by default** (your own country, domestic
  politics), and the pacing assumes you use reports from day one.
- **Reports can carry checkboxes that launch actions:** shortcuts and
  guidance, never the only way to act.
- **Onboarding:** opening reports on the country, the service, and risks and
  opportunities, with recommendations. Assistant reports spot common failures
  and explain them.
- **Each report costs one staff member a few days,** so small services get
  fewer. They may also yield tactical intelligence or opportunities, which
  is the analysts' work.
- **Everything is archived,** for catching up after a break.

**#43 Events.** Classic grand-strategy pop-ups were too detached from the
mechanics, broke the flow, hurt replayability and encouraged lazy history.
For a while the build had **no events at all**. Now:
- **No global random events.**
- **Contextual events** describe big changes (a newspaper for critical ones,
  a teletype for lesser ones), written in a generic version plus specific
  ones.
- **Narrative events** are tied to one entity, happen by chance and
  condition, and only add or remove **traits** (a mine becomes "recently
  disrupted").
- **Random encounters** are discoveries planted on the map, picked up by
  nearby operatives or stations (old wartime documents, a stranger in a
  bar). They give a reason to travel.
- **Attention budget:** fewer events when the player is busy; more events
  about things you interact with.

**#44 Intelligence Stations (important for us).** The station is the main
establishment, like a city in other strategy games. To avoid babysitting 50
of them, stations are *bigger and costlier* than in reality: at least 5
officers, usually in a capital. Smaller embassy crews are only passive
modifiers.
- **Headquarters counts as a station:** the home base and the default point
  of departure.
- **Opening a station abroad** sends an initial party that *travels* there
  (with counter-intelligence risk); the rest follow.
- **Idle station officers build the network by default:**
  - spot many candidates
  - develop the best ~10%
  - recruit the best ~10% of those as sources (intelligence only) or
    low-value agents (intelligence and help in operations)
  - turn the best ~10% of sources into agents
  - very rarely, raise an agent to high-value (can sway an actor's actions);
    otherwise that needs a full operation
- **Networks help operations** at critical steps (deep cover, access, hiding
  after a botch).
- **Stations can be specialised with sections** (military, propaganda).
  There is an aggression slider and experiments with "focus on X" orders.
- **Gameplay loops** should stay in the background, like rhythm in music;
  the foreground is themes and progression.

**#45 Yugoslav AAR.** Texture of play:
- **Investments first:** home infrastructure, a smuggling network, a station
  in Moscow.
- **Then a spree at home:** recruit inside the militant group, break into a
  rival's premises (but weak officers fumble the opportunity), bribe
  journalists.
- **Word of the activity spreads** and provokes the militants into a
  desperate uprising.
- **The uprising raises the *need* for intelligence;** killing its leader
  wins the leader's trust (burning the agents and losing some structures),
  and the budget rises.
- **Bold moves abroad** then draw distrust from allies and threats from
  rivals.

**#46 Coup d'état.** Any political or military actor with enough influence
(relative to the strength of the system) can start a coup plot. A plot is a
process, like an election, but it depends on weapons, loyal people, an
opportunity to strike and legitimacy, and success needs a *chain* of
triggering events.
- **Plots can be discovered by operations.** Third parties can watch, help
  or sabotage.
- **The coup itself runs as a simulation,** watched tick by tick or read as
  a report.
- **Consequences:** personal fates, a new course, and the new regime purges
  the old intelligence service.
- **An agency can nudge an actor it controls into a plot,** but the decision
  and responsibility stay the actor's, and the actor can waver.
- **Coup-proofing:** an active population, strong institutions, civilian
  control of the military, conscription, strong media.
- **A coup against your own government:** support it, sabotage it, or work
  the machinery. If you back it and it fails, your past operations come out:
  grand treason, game over.
- **Coups can happen without a formal plot:** kill or arrest the leader while
  the chosen successor waits next in line.

**#47 Espionage Gameplay (very important: the mature core).** Problems they
had to solve:
- the persona undermines leaders
- missions that are either pointless or too disruptive
- a target × method space too big to present
- espionage happens in small rooms, far from a strategy map

**Their answer: discrete intelligence assets** (tactical intelligence was
*completely removed*). Instead of one "damage East Germany" button, dozens of
usable assets in five categories:
- **Controlled actors:** a control value of 0–100 that several parties can
  hold slices of.
- **Agents:** disposable people tied to professions and backgrounds
  (journalists, dissidents, defectors).
- **Strategic materials:** documents, books, films, speeches.
- **Secrets:** actions or traits that conflict with the professed ideology.
  Usable to blackmail, control or eliminate.
- **Opportunities:** a breaking story, an exposed weakness.

Assets chain (an opportunity → a secret → control of an actor → a supply of
agents). The defender usually knows its own people's secrets and how widely
they are known, so it can pre-empt: destroy the evidence, defuse it through a
back channel, censor, counter-accuse. Assets can be planted fakes to burn the
user's agents.

**Networks** suit the big players and the tiny ones (an Andorra-sized state
as a key node):
- espionage (stations)
- smuggling (routes through mountains and open borders)
- propaganda (outlets aimed at a country)
- later, finance (laundering)

**Notes:**
- "Top operatives" became **"top sections"** — the same move PUČ has made.
- "Local intelligence" is now composed: familiarity with the **language,
  terrain**, and so on.
- The Soviet player partly controls the satellite services' actors.
- **Sins to avoid:** making bureaucracy, a knowledge tax and corruption the
  focus; putting passive background activity such as signals intelligence at
  the centre; too much or too little spy-vs-spy; no difference between a KGB
  and a police intelligence section.

**#48 Actions.** There are about 100 actor actions. The agency nudges an
actor's *own* action according to its level of **control** (0–100, shared
among many parties).
- **Example:** two agents close to a weak film director give 40+ control.
  That is enough to drop the pro-communist tone, but not to change the title
  or the theme.
- **Each intervention in the field risks discovery,** by the actor and by
  foreign counter-intelligence.
- **The result lives on in the world:** it spreads, changes views, can be
  censored, and the author's fame lowers your control.
- **Government actions have two influence thresholds:** at the higher one an
  actor *orders* the action, at the lower one it can only *propose* it to a
  vote. This alone models differences between regimes. The agency holds one
  vote (the Politburo), and a proposal that backfires still haunts the actor
  who proposed it.
- **International relations:** 4 actions × 200 countries is too many, so
  they are framed as **issues** ("the Iran crisis"), with escalate or settle
  proposals and rounds of negotiation.
- **Actions are entities in the world,** so they can be the subject of other
  actions (critique, then imprisonment of the critics), which gives reaction
  chains.

**#49 International Organisations.** Deliberately *no new mechanics*: the UN
is a graveyard of good intentions in game development. Organisations are
actors whose control is split between member states (unequally). Proposals
go to a vote. A headquarters is a nest of spies: membership gives cover, and
the host country has easy targets but a hard counter-intelligence job.
Lesson: **design the construction site, not the monument**; avoid features
that encourage development hell.

**Christmas 2023 AAR (Argentina).** Highlights:
- A shared language makes expanding into those countries easier.
- Start with a neighbour with a long border and disputes (Chile); take over
  domestic power centres (the Church).
- Recruit a writer's relative by finding the relative a job.
- An operation discovered by the local counter-intelligence after three days.
- Failures cut trust from 47% to 40%, then the leader's dictatorship raises
  *need* and the funding returns.
- An old opportunity ("subvert Belaúnde") becomes valuable when he becomes
  president, and is sold on the black market.
- Illicit money is steered to an ally instead of being laundered.

**#51 Diplomacy.** Opinion values between countries were dropped (France
and Britain built NATO together while sabotaging each other in Africa).
Instead:
- **Multiple cooperations and conflicts on defined subjects,** each made of
  individual actions that deepen step by step (investments before free
  trade; expelling diplomats before cutting ties).
- **Diplomatic structures** bundle relations: implicit alignment, informal
  deals, retaliations, bilateral and collective treaties, special
  relationships, coalitions, policies (Hallstein), doctrines (Truman).
  Structures come in waves and provoke counter-structures.
- **Diplomatic weight** (State Power Index plus legitimacy, credibility,
  recent successes and diplomats) gates actions. Grave actions need a
  "diplomatic justification", built slowly and often secretly, or the might
  of a superpower.
- **International incidents** are a built-in cost of many actions (naval
  deployments, tests, launches, espionage). They can grow into a **crisis**:
  a rare named event with turn-by-turn escalation, hard to get right in game
  theory.
- **"National interests" were retired** as repetitive: views are enough.

**#52 Sections (very important: the same idea the user asked for in PUČ).**
- **Sections are on-map units of 8+ officers on one task in one place,**
  modelled on real teams (Unit 29155, Kidon, station crews, even police
  sections).
- **Each has a personality,** identified by its best officer. Officers have
  tradecraft 0–100 and roles; one officer does the pitch, but the whole
  section runs the operation.
- **Based at headquarters or a station,** where they do background work
  (low-level agents) and from which they move on orders.
- **They don't walk province by province: they *fly*** from country to
  country. **The role of distance is taken by the intelligence
  environment.**
  - To arrive without being watched from day one, a section needs a
    **regional cover** (region ≈ continent). Covers are built over time by a
    station working *with* that region.
  - **Centres of gravity:** a station in Paris builds African covers,
    because flying from Paris to Africa looks normal.
  - **The counter-intelligence landscape decides what is needed:** easy
    countries need no cover, hard ones need several covers, bribes, local
    knowledge, or agents preparing the way. A war-torn country is easy; a
    police state is almost closed.
- **Operations abroad are duels between sections:** attacking against the
  defending counter-intelligence section. Damage is usually temporary
  (officers are replaced, tradecraft regrows).
- **Officers live a life cycle:** move between sections, leave, retire, or
  **turn**. **Moles are recruited inside sections** and expose that section's
  orders, which is especially valuable inside an enemy counter-intelligence
  section (Philby).
- **Scale:** 1–30 sections per player. Several sections can crew one
  structure (with embassy quotas), but one operation uses one section. A
  section can be wiped out by an ambush.
- **Sections are semi-autonomous tools, not micromanagement.** Covers
  outside an official station are non-diplomatic, so arrested officers face
  prosecution.

**#53 Agencies 3.0.** You choose a nation, then customise its intelligence
community. The community is only a "mental concept"; it acts through 1–3
**agency actors**.
- **Each agency has responsibilities** (domestic, foreign, civilian,
  military, signals) that decide *which* agency fights which in an operation
  (CIA against KGB for the government, CIA against GRU for military
  targets).
- **Each agency has a form** (independent, ministry, military, police,
  foreign-run, religious, secret), and the form changes costs, incentives and
  legal limits. A better form can be a goal; a reform after a failure can
  force a worse one.
- **One agency or several** is a wide-versus-tall choice: more targets for
  enemies, but a breach doesn't spread.
- **Presets:** "historical" (e.g. a foreign-funded veterans' organisation, or
  a police section run by an occupying power) or "popular" (the famous Cold
  War agencies). The two give very different starts.
- **Funding was simplified:** separate contributors subtracted more than they
  added. Now there are government transfers (State Power Index × trust and
  need), *customers* who buy intelligence, and unofficial income
  (extortion, a cut of aid). Three accounts: official, transferable (for
  funding actors), illicit (cannot hire).
- **They deliberately have no Director:** it was prototyped and dropped,
  because it is either an empty vanity persona or unrealistically powerful.
  *PUČ deliberately differs: our Director is mortal and dismissible, gets
  appointed, and is the focus of plots against them. Keep it meaningful
  through that fragility.*
- **No turf wars between your own agencies:** frustration for the player and
  a bureaucracy simulator. There is one small "red tape" number that slows
  actions slightly. *(PUČ has red tape as warrants; keep it light.)*

**#54 Intelligence (important for us: information model).**
- **Secret states and actions become *information* carried by *materials*:**
  - **Physical:** documents, photos, devices; they can be copied or stolen.
  - **Mental:** memories; noisy and fading, but they reach anything; gathered
    by conversation, briefing or interrogation.
  - **Ephemeral:** a conversation, radio chatter; must be caught live, and
    witnesses remember it.
- **Materials spread** (copies, retelling, rumours overheard by stations).
- **Analysis extracts *potential* intelligence:**
  - It depends on the material's signal-to-noise (one photo against
    thousands of hours of tapes), the analysts' skill, facilities and
    specialisation.
  - Getting help from a stronger partner risks revealing your source.
- **One material is usually a fraction of the picture:** a rumour leads to
  wiretaps, recruitment and overflights until the date and place are known.
  **This is investigation as gameplay.**
- **Uses:** *national* intelligence (for the government: trade secrets, an
  enemy's real nuclear posture) and *operational* intelligence
  (vulnerabilities and secrets, which add actions for the player).
- **Intelligence has an afterlife:**
  - inference from several pieces
  - officers remember what they learned (interrogation, defection)
  - recipients remember it (the stolen blueprints given to an inventor reach
    an enemy through the inventor's butler)
  - sale, leaks, memoirs, the game-over screen
- **False intelligence** is still being tried (credibility, forged walk-ins,
  fake chatter).

**#55 Interactions Between Players.** Diplomacy between agencies is "actions
over words".
- **Implicit messages:** many actions carry one, depending on the outcome.
  Beating up officers in an alley is a message; foiling too many agents
  tells the other side its network is penetrated.
  - Some messages harm the sender (using Enigma intelligence too openly).
  - Sometimes the *receiver* chooses how to interpret an action.
  - **A received message unlocks reactions,** and these are known to
    everyone, which turns mind-reading into a game.
- **Two values between each pair of agencies:**
  - **mistrust** (from go-betweens only, up to lending officers to each
    other)
  - **communication channels** (built by any interaction, even hostile;
    they decay)
- **Possible deals:** spy swaps, defusing scandals, embassy quotas,
  exchanging intelligence, non-interference, joint operations, alliances
  (Five Eyes).
- **A regional black market sells intelligence anonymously,** with an
  unpredictable cost: a politician's secret you sell lets someone else
  blackmail them.
- **The method:** "It's year YYYY, I'm A in B, what do I do?" Then look for
  real-life answers (memoirs).

**#56 Propaganda: controlling the narrative.** A naive "promote view X" exists
as a cheap fallback. The real game is fought over the **narrative of a major
event** (invasion, attack, coup, crisis, accident).
- **Control values:** one global, plus one per relevant nation. The starting
  control depends on the event: Sputnik is fully Soviet, while a JFK-type
  assassination is open to all and dissolves into conspiracy theories.
- **The window lasts until people move on.** Parties fight with media assets,
  gathered materials, leaks, censorship and jamming, distraction, forgeries
  and false flags, and attacks on the other side's assets.
- **At 51+ control you can run campaigns:**
  - amplify or suppress the story
  - shift direction, blame, emotion and spread
  - provoke resignations
  - start new events (a Red Scare)
  - pair concepts ("NATO = Nazis")
  - accept trade-offs between reach, cost and exposure
- **Other campaign types:** for future events (manufacturing consent) and
  past ones (rewriting history).
- **Counter-propaganda is counter-intelligence:** arrest journalists,
  infiltrate outlets, identify handlers.

**#57 Vietnam AAR I (current build's top bar).**
- **Resources:**
  - intelligence assets (small regional infrastructure built
    autonomously)
  - official budget
  - black budget (transferable)
  - illicit budget (bribes; can be laundered)
  - small discrete tokens such as **political connections** (used for
    lobbying or handling fallout)
- **Measures:**
  - **Strategic intelligence:** value from materials relevant to national
    interests; feeds government decisions and the State Power Index.
  - **Trust and need.**
  - **Threat:** regional and global, rising with activity and falling over
    time. High regional threat makes operations harder; high global threat
    brings purges, press interest, attacks on your officers.
- **Operations are now a race:**
  - Two pies: the attacker's preparation unlocks better possible outcomes
    (stars), while the defending counter-intelligence races towards its own
    goal (observe … kill).
  - The attacker can fire the final step once a minimal outcome is possible.
    Rushing is weak, and many operations become wars of nerves.
- **Story beats:**
  - A rushed coup in Thailand: officers arrested, relations damaged, and the
    officers must be negotiated free.
  - Meanwhile they *missed* a rival coup by an anti-communist leader.
  - A station in a "sandbox" country with weak counter-intelligence (the
    Netherlands) serves as a base for Europe.
  - A recruited agent near a friendly politician is told to climb the
    career ladder for later use.
  - A year-end report on how the influential actors have changed.

**#58 Management ("Agencies 4.0").** The main tool: order units to do things
around the world, mostly to build structures:
- **cells** (roam a war zone collecting military intelligence)
- **stations** (the full range of espionage within their reach)
- **network nodes** (smuggling, propaganda, finance)
- **special structures** (black sites, radars, front companies,
  stay-behinds, illegals)

**Three sizes of unit:**
- an **elite officer** (one skilled person: can assassinate, can't run a big
  campaign)
- a **section** (about 8 officers: analysis, operations, technical)
- a **branch** (dozens: can cover a continent, but is easier to penetrate)

Cells take only small units and stations only larger ones. Sections are the
all-rounders and are best when specialised (special forces,
counter-terrorism, paramilitary).

**Other points:**
- **Hiring campaigns** draw on a finite **talent pool:** young and highly
  skilled is expensive and drains the pool; police and soldiers are cheap
  but weak. Hiring from a diaspora brings local knowledge of their old
  country.
- **Tradecraft 0–100** applies to each officer, unit and community.
  **Tradecraft schools** (Amateur, Police, Guerrilla, War Veteran, Cabinet
  Noir, Commonwealth, Cheka) set the maximum tradecraft and the bonuses. Some
  come from experience (a war), others only through *training by a player
  who has mastered them*. New schools (CIA, Mossad) are costly to create.
- **Laws:** each action is illegal (doing it creates a secret), grey (legal
  until delegalised, which can wipe out investments) or fully legal
  (protection). Political favours move actions up the scale.
- **Upkeep is back** in the budget (reversing the "no upkeep" rule of #32).

**#59 Terrorism.** Enablers (religious or ideological conflict, extreme
views) are not enough. The spark is a political wish to change an
opponent's decisions: make them leave (Irgun), outrage at home, polarise,
draw attention, waste resources.
- **Inhibitors:** a regional "rejection of terrorism" level; it grows under
  prosperity and shrinks under occupation.
- **A plot moves through stages:** funding → planning → recruitment →
  training → positioning. Each stage leaves **traces** around the world,
  fewer with good counter-counter-intelligence (isolated cells, tradecraft,
  redundancy).
- **It is a race without a known deadline:** "Give them the third-best to go
  on with; the second-best comes too late; the best never comes."
- **The attack is simulated step by step,** and the scene leaves evidence.
  Trust falls and need rises.
- **Claims and blame:** you can blame someone, but a false accusation can be
  exposed by the real perpetrators or by other agencies who were following
  the plot.
- **Consequences** can backfire on the terrorists' goals or inspire
  counter-terror.
- **The guerrilla ↔ terrorist label** is shaped by the narrative.
- **False flags** are possible for skilled agencies (Northwoods).
- **Agencies can sponsor terrorism,** usually as a grave secret, and agencies
  are themselves targets (embassies, station chiefs, headquarters).
- **"War on terror"** is a late-game policy that brings budget and drones.

**#60 Nuclear Programme.** Each country has a public and a real position on
the ladder.
- **Civil defence** can read as escalation.
- **"Atomic ambition"** reaches 100 to unlock a programme. It is driven by
  the State Power Index and by (slow) pro- or anti-nuclear propaganda, and
  declaring nuclear interest raises the neighbours' ambition.
- **The budget is spent on** uranium, deposits, reactors and enrichment,
  gated by paradigms. The bottleneck is fissile material (30 kg).
- **The test site must be secret,** but no test stays clandestine (air
  sampling).
- **Delivery** (bombers, missiles, stationary, tactical) is harder for
  intelligence to estimate than the warheads: bomber and missile gaps.

**#61 Geopolitical Features.** The map has two grids: points for positions
and borders, coarse cells for areas (terrain, control, deposits, fallout,
populations). Also:
- Strategic locations (gaps, gates, corridors, passes, straits), islands and
  territories, leases.
- Sub-national regions with autonomy.
- **Cities ≥0.5M are the espionage battleground,** "like planets in a space
  4X": stations, recruitment, propaganda and laundering happen there.
- **Centres of gravity** shown with a symbol.
- **Intelligence structures form a network:** links are couriers and secure
  communications.

**#62 Economy.** Deliberately basic. GNP is consumption + investment +
international factors + government spending.
- **The government budget is a share of GNP:** 20% capitalist, 30% mixed,
  40% planned.
- **Planned economies** tighten counter-intelligence (no foreign front
  companies) but eventually fail.
- **In an informal economy** (war-torn or failed states) money stops working
  as a motive: no "fund X", but "supply X" instead.
- **Oil:** demand is proportional to GNP; hidden reserves, OPEC, embargoes.
- **Currency strength** changes the real value of bribes.

**#63 Spymaster (very important: they added a main character, like our
Director).** Playtests showed that something was missing at the centre. The
answer was not a de jure director but the **spymaster**: the most
influential officer *de facto* (Donovan, Menzies, Wolf, Dulles, Andropov,
Hoover, Mielke).
- **A person facing the winds of history:**
  - In a civil war, switch to the rebels with loyal officers.
  - Join or stage a domestic coup.
  - Be the target of an assassin, or become one.
  - Found a new agency when a country splits.
  - Take personal responsibility: forced retirement, resignation, arrest,
    trial.
- **Succession, not game over** (except high treason, or being the last
  officer alive). Candidates' traits come from:
  - *personal history* (a war veteran of a war in your own campaign)
  - *service* (they took part in your operations; "faceless" like Wolf, or
    publicly known after a leak)
  - *ties to the previous spymaster:* a deputy grows faster, but inherits
    disgrace if you fell (resigned, fired, arrested), possibly becoming
    unavailable
- **Personal contacts:**
  - You develop **one at a time** (De Gaulle takes 17 months, French cinema
    10), limited by "proximity" (influence, country, culture, ideology,
    language, distance).
  - Once developed: regular meetings for intelligence, operations, a back
    channel, funds, unbreakable cover. Contacts ask favours in return.
  - All are lost when you leave, *except* the contact with the head of
    government, which every spymaster has.
- **Five attributes (0–100):**
  - **Respect:** contacts, the government's trust, resistance to blame,
    negotiation.
  - **Survival:** years in the post, from 1 year to the whole Cold War (Wolf
    has 100); shifting blame; assassination risk.
  - **Resourcefulness:** income, costs, programme length, laundering.
  - **Instinct:** risky operations, high-value spies, counter-intelligence
    investigations, sometimes fast-tracked discoveries.
  - **Rationality:** costs, collection on national priorities. Low
    rationality brings negative traits, ruined contacts, even *defection*
    (the nuclear option: purges and the collapse of the government).

*Note for PUČ: we reached the same conclusion independently. Our Director
already has succession, dismissal, deputies and plots against them. Ideas
worth adapting in our own form: the deputy who inherits disgrace, one
personal contact developed at a time, a "faceless or known" exposure
state.*

**#64 American AAR.**
- **Start:** a spy school, a psychological-warfare programme, a 36-officer
  branch in Tokyo, a section linked to a smuggling network in Bogotá (an FBI
  section, since in 1946 the FBI covered Latin America).
- **Daily texture:** stations send back political jokes; a narrative is
  controlled around medical aid to Japan to soften the memory of the bombs.
- **Elections at home** are watched through the nomination phase.
- **A "sandbox save"** (quick save and reload) to try alternate history.

**#65 Spies (important for us).** "Officers" are your own people; "spies" are
the people they handle.
- **Directions** ("Soviet direction", "African direction") come from your
  structures. They can be prioritised, invested in, *and compromised*.
- **Networks are loose:** spies don't know each other, but from the outside
  a network looks like a web around its station. Rarely there are chains (a
  spy handling a spy).
- **Three tiers:**
  - **Sources:** cheap, unnamed, hundreds of them, tied to a country and a
    position (journalist, soldier, police, mobster). **Each field in each
    country has a limited pool that every agency competes for.** High
    turnover.
  - **Agents:** recruited by a pitch (to the best sources, to walk-ins,
    inside operations, or a full "Recruit" operation on anyone). Always tied
    to an actor.
    - There are a dozen recruitability *archetypes* (true believer,
      disillusioned patriot, thrill-seeker) that feed MICE and traits
      (loyalty, stability, paranoia, vulnerabilities).
    - Specialised after training as courier, sleeper, career-climber,
      spotter or recruiter.
  - **High-value spies:**
    - recruited influential actors
    - agents of influence (media owners)
    - international agents (diplomats and reporters with real cover)
    - **moles** (prized; every agency has an internal hunt for them)
- **Every action raises the risk of capture,** and years of double life add
  breakdowns.
- **Three exits, a key dilemma:**
  - **Exfiltrate:** costly; a success raises other agents' trust, a failure
    is catastrophic.
  - **Terminate:** free, but a forgotten spy may sell to another agency.
  - **Burn:** use intelligence that will expose the spy, for one last big
    success (the Enigma and Stalin dilemma).

**#66 User Experience.**
- **Time:** real-time with pause; one tick is one day. Configurable speeds,
  automatic slow-down on big events, single-tick step, run-until-date,
  alarms.
- **Notifications (122 kinds, six types coded by shape, colour and
  sound):** critical, deteriorating, possible, change in the world,
  commentary, significant gain.
  - Left of the top bar is the world; right is your service.
  - Clicks: left opens, middle dismisses, right configures. Auto-pause is
    configurable per notification.
  - Pop-ups can be set to "dynamic": minimised while you are clicking the
    map.
- **Two "browsers"** (left: the world; right: internal):
  - hyperlinks on every mention
  - back and forward with history
  - bookmarks
  - "auto-pause while on this page"
  - a command palette
  - side-by-side tabs
  - pages shown on hover
  - pages that react to map clicks and show heatmaps
- **Rich tooltips:** lockable and nestable, but nesting only for
  definitions and links, never to hide data. A spending forecast tooltip
  appears before any spend.
- **Accessibility:** colour schemes, text size, relaxed mode, muting
  triggering sounds.
- **The tutorial** starts from a blank map and introduces interfaces one at
  a time.

**UI (Oct 2025).** The interface has a hierarchy: map → side widgets →
windows → full-screen overlays (only for critical, game-stopping moments).
The map is the comforting backdrop, like a TV set. Physical-looking buttons
(panels, screws, pins), with labels that appear as the cursor approaches.
Flat symbols colour-coded game-wide (orange = actions, white = parameters,
green = espionage assets). Period photographs for each country and event,
and training-film frames for operation steps. A moddable radio.

**Advanced UI/UX (Nov 2025).**
- **A double tooltip for decisions:** predicted consequences, including
  non-obvious ones ("relations with X give their officers diplomatic
  immunity here").
- **A cursor HUD** with bars and hotkeys.
- **Picture-in-picture** of a remote crisis, and off-screen glyphs pointing
  to events.
- **Declutter mode:** at most 1 interruption per 10 minutes normally, 10 in
  a crisis; the rest are queued.
- **Drawing on the map.**
- **A parameter "attitude indicator":** shows the value and its trend.
- **"Is this a mistake?"** confirmation for illogical choices.
- **A log of your own decisions** per entity.
- **A ledger with actions.**
- **Low-intelligence mode:** values hidden, biased or delayed by your real
  capabilities (news arrives a month late); hardcore only. Release was moved
  to 2026.

**Achievements (Dec 2025).** No universal victory. Achievements are chosen
at setup as optional objectives, can be customised or rolled at random, and
give a "super-event" when reached. Examples useful as goal ideas for PUČ:
- infiltrate a hostile country
- run five high-value spies at once
- plant a mole in a hostile agency
- networks on six continents
- recruit an actor with influence 25+
- survive 32 years as one spymaster
- recover an arrested spy (exfiltration or swap)
- handle a triple agent
- double the State Power Index
- stage a coup
- switch sides in a civil war and win
- hunt down a war criminal
- control three narratives at once

**Mods (Feb 2026).** Data lives in XML (with overwrite, add and ignore
rules), bulk data in SQLite (names), and map data in RGB-coded PNGs. *PUČ
does the same with JSON and RGB-coded province PNGs.* Total conversion is
possible: ignore whole file groups and turn mechanics off. Map calculations
are done offline and shipped; the console has the modding tools. The game
uses **Godot for its UI** with C# logic. Code mods are not supported for
security reasons. Realistic expectation: a modding community takes years to
form.

**More About The Map (Mar 2026).**
- **Dynamic borders** at grid detail: referendums merge territories, and new
  borders can be drawn along parallels.
- **About 20 map modes:** bloc, ideology, alignment, diversity, oil.
- **Four data layers:** news and events, intelligence structures, conflicts,
  cities. A new one, **"espionage news"**, carries rumours from the secret
  world onto the map.
- A minimap showing the state of the blocs.
- Label fonts change with the era.
- A low-VRAM mode.
- The pre-game simulation can redraw borders.

**Counter-intelligence II (May 2026) (very important for us: PUČ's core
loop).**
- **A counter-intelligence agency or department** with a defined chief
  (Beria, Hoover, Angleton, Canaris) and its own units. Background work:
  surveillance, background checks. **Foreground work: investigations.**
- **Every foreign activity leaves traces** (documents, devices, signals,
  odd behaviour, observed meetings).
  - Skilled officers against clumsy opponents pick some up in the
    background.
  - **Most traces stay dormant until actively unearthed:** by defectors (a
    treasure trove, which makes the other side shut down everything
    compromised), invasive operations, programmes, agents, moles, tips from
    actors, allies, and earlier investigations.
  - Traces are just intelligence materials (#54).
- **An investigation starts from traces** and moves step by step like an
  operation: breadcrumbs → foreign officers, uncovering their agents and
  structures (front companies) along the way.
- **Five mutually exclusive objectives,** picked by the investigators from
  the traces, the service's situation and a **0–10 aggressiveness slider**
  (which can be overridden per investigation):
  1. **Maximise operational gains:** turn agents, feed false intelligence,
     find more officers and the enemy's weaknesses.
  2. **Exploit for national intelligence:** learn about the enemy's country
     (their spying on our nuclear programme shows how far *theirs* is).
  3. **Stop by all means:** fast, many officers, narrow down and intercept,
     even kill.
  4. **Prepare a trial:** collect or forge evidence, arrest, hand to the
     courts.
  5. **Silence:** an investigation is a study of your own failure, so bury
     it when trust is low or the result would embarrass the service.
- **Worked example:** a tip from the leader's acquaintances about his
  secretary's foreign trips → "stop by all means" → surveillance, moved
  away from the leader (her "position" as an agent drops) → seen meeting
  military-intelligence officers abroad → arrested on her return.
- **A person in custody:** interrogation yields more traces. Then a trial,
  show trial, disappearance, spy swap, or **release** (which confuses
  everyone).
- **Diplomatic immunity changes the options:** a quiet suggestion to leave
  (allies), demand recall, persona non grata, or a risky disappearance.
- **Internal counter-intelligence** ranks your own officers by suspicion and
  hunts moles.
- **Counter-counter-intelligence:** disrupt the enemy's investigations, with
  last-minute exfiltrations, dangles, and recruiting their counter-
  intelligence officers.
- **Nuclear counter-intelligence:** destroying print runs, and posing as
  foreign officers to "recruit" vulnerable programme staff first.

**False Intelligence (Jun 2026) (very important).** "The knowledge tax is
the most boring espionage possible, so Espiocracy has none: you *know* how
many tanks they have. What you don't know is whether your agents are
doubled."
- **The intelligence cycle:** hidden events → traces → collected materials
  → derived information → actions and resources.
- **Grading uses the admiralty code:** *reliability* of the source/method
  and *credibility* of the content. The grading is subjective (tradecraft,
  biases), so false intelligence can pass and true intelligence can be
  rejected. Rejected information is dropped, except as a counter-
  intelligence lead.
- **Each material has one "falsehood" value (0–100),** above zero **only**
  when an enemy deliberately made it. Ordinary noise is not falsehood.
- **Emergent effects:**
  - false and true material mixing
  - conflicting reports
  - unknowingly passing fakes to allies
  - double sources earning trust with true material
  - the **barium meal**: give a suspect a unique false detail and watch
    whether the enemy acts on it
- **The main feed is double agents** (turned after a counter-intelligence
  investigation, which is the usual goal because it beats an arrest).
  Officers balance the ratio of true to false automatically, and the
  spymaster can craft a specific fake.
  - **Triple agents:** the tripler wins, the others lose. Huge stress (they
    flee or die).
  - No quadruple agents: nth-order agents made the mechanics bland.
- **Other feeds:** moles, dangles (fake walk-ins and defectors, doubled from
  day one), false flags (a leader's fake holiday hides an invasion), crude
  propaganda (fools only the inexperienced), fake stations and operations
  (to waste the enemy's counter-intelligence).
- **False intelligence touches only a few clearly marked places,** so it
  never becomes a knowledge tax:
  - **Strategic intelligence:** a parameter and a resource; operations
    built on false strategic intelligence risk disaster, especially against
    whoever made the fake.
  - **An operation's 0–10 score:** perceived versus real. A perfect
    operation can be seen as 0 and a trap as 10, and the final simulation
    uses only the real score.
  - **Country risks** (coup, invasion, collapse): a coup launched on inflated
    risk fails; underestimated invasion risk gives a surprise invasion;
    self-deception (RYAN).
- **It is shown as "probably false"** once the falsehood exceeds a threshold
  that falls as tradecraft rises.
- **It decays,** so it must be fed continually.
- **Counter-intelligence detects it at every stage.** The real prize is
  **attribution**: trace a fake back to the double agent, mole or bad source.
  This is the main way to find turncoats after defectors. "A failure is
  often a step forward in a counter-intelligence game."

**Points of Divergence (Jul 2026).** For unique historical moments (the
Berlin Blockade) that shouldn't become a general mechanic.
- **An advanced event chain** never triggers by itself; a government must
  choose to launch it.
- **Two sides take turns down a decision tree.** Each decision has a cost,
  changes the world (real escalation), moves a −100…+100 score, and gives
  the other side new options.
- **It ends** at ±100, when one side runs out of replies, or when events
  intervene.
- **The outcome is bespoke** (a Soviet win in Berlin delays NATO and turns
  Germans against the West).
- **The leader decides,** with probabilities that the agency can shift
  (spend strategic intelligence, burn agents to get the point across).
- **Purpose:** this keeps "historicity", which a purely simulationist world
  loses.

**USA vs USSR (Aug 2026).** Release moved to Q3 2027.
- **A universal alignment function (−100…+100)** works between any two
  entities, even an actor and a country or an action. It is recursive
  (ideologies → views → subjects) and weighted.
- **Every entity's alignment to each superpower** is shown as a Blue:Red
  ratio, with *state* (it changes gradually, plus one-off modifiers).
- **"Small events go big":** a hockey match, a chess game or a trade fair
  shifts alignment in the countries that care about it.
- **The global ratio is both thermometer and thermostat** (losing drives
  elections and Politburo coups). It runs in phases to prevent snowballing:
  - **equilibrium (40–60):** slow
  - **escalation (60–80):** small events matter; easy to recover
  - **late (81–99):** neutrals drift towards the winner and the loser gets
    desperate tools
  - **end (100):** collapse, through themed event sets (riots and secession
    pressure in the US; gerontocracy, shortages and lost satellites in the
    USSR), then a unipolar world and the war on terror

**SIGINT (Sep 2026).** Signals intelligence sites can be built anywhere in a
friendly country, and geography matters (mountains facing the enemy are
valuable). Signals come from agent communications, diplomatic and military
traffic (wars are noisy), radars, test telemetry and jammers. Site size sets
the build tiles, and a "waterfall" view shows recent intercepts. A network of
receivers forms a coverage layer, and the enemy's jammers punch holes in it.
Everything feeds the same intelligence engine (#54). Human intelligence
stays primary.

**Onboarding Complexity (Oct 2026).**
- **Help on arrival:** a short historical intro on the first tick and a
  "situation report" every five years with a summary of the period. Officers
  can be allowed initiative, the **deputy sends memos recommending
  management actions**, and "The Book" is a daily world summary.
- **Pacing reveals mechanics over time:** a "fog of WW2" at the start (local
  intelligence unknown, most actors hidden, austerity budgets), which lifts
  as the Cold War escalates.
- **Gentle goals:** early on-map targets, national interests (brought back
  in more detail), and objectives for beginners.
- **Modes:** sandbox, disabling hard mechanics, Observer, and an
  experimental **"transition" mode where the previous director hands
  responsibilities over one at a time.**

**Elections (Nov 2026).** **Net approval (−100…+100)** links many systems:
- It feeds influence; a leader with 70+ influence can oust weaker ones.
- It decides nominations and is the base of polls.
- In dictatorships it sets the risk of violence and coups.
- Extremes trigger resignation or a power grab.
- It reacts to wars and is moved by operations, propaganda, funding,
  secrets, even by passing intelligence to an actor.

Influence = legal position + relations + wealth + "leverage" (built up in
power, lost outside it) + a little approval.

**When a seat falls vacant,** either the next in line takes over or a
caretaker holds it during a process:
- a **power struggle** (non-democracies; months of backstabbing)
- an **institutional referendum**
- a **royal question**
- a **conclave**
- an **election**

**Elections** run a year-long process: exploration → primaries → campaign →
vote → seats → swearing in (with last-minute pardons). Polls are approval
modified by alignment, election type, polarisation, suppression, turnout and
swing issues. Interference ranges from campaigns and funding to discrediting
(release kompromat), voter suppression and rigging.

**Forming a government** can be a coalition, a minority government or
deadlock. A new government changes ideology, relations, doctrines and
ambassadors, and **lowers every outsider's local intelligence** except for
those who backed or infiltrated it.
