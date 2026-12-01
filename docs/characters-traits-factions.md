# Characters: Attributes, Traits and Factions

> **Generated file.** Edit the JSON in `data/` and run `python3 tools/generate_content_docs.py`.
> Hand-written explanations live in the script itself.

This document describes the content that defines the people of the game world. Characters
(your officers, foreign assets, targets, rival spies, ministers...) are at the heart of the game:
the player recruits, runs, bribes, blackmails and betrays them. See `game-design-document.md` §3.4 and §6.

## 1. How it fits together

- Every character has numeric **attributes** (courage, ambition, leak risk...).
- Every character has several **traits** (Brave, Heavy Drinker, Womanizer...). Each trait
  **modifies** attributes and unlocks **gameplay hooks** (events, actions, reactions).
- Traits listed as **opposites** cannot appear on the same character (Brave vs. Cowardly).
- Every character belongs to one or more **factions** (Army Officer Corps, Aristocracy,
  Clergy...): the social and institutional groups of the country.
- Only important people are full characters. Bodies of people are **groups** (§5): one named
  commander with a full dossier, plus background members who are names only.

Status: content is defined; it is **not yet used** by any system. Character generation
(milestone M1) will assign traits and factions. Faction mechanics are deliberately empty.

### Data files
| File | Contents |
|---|---|
| `data/character_attributes.json` | Attribute definitions: `id`, `name`, `min`, `max`, `observability` (0–1: how easy it is to find out), `description` |
| `data/traits.json` | Traits: `id`, `name`, `category`, `visibility`, `description`, `modifiers`, `opposites`, `gameplay` |
| `data/opportunities.json` | Opportunity templates (§6) |
| `data/factions.json` | Factions: `id`, `name`, `category`, `description` |
| `data/groups.json` | Groups: `id`, `name`, `scope`, `description`, `commander_role`, `commander_titles`, `member_titles`, `member_count` |

### Trait fields
| Field | Meaning |
|---|---|
| `id` | Unique key used in code and saves. Never rename once used. |
| `name` | Display name. |
| `category` | One of the categories in §3. |
| `visibility` | `public`: always known to the player. `secret`: hidden until discovered (GDD §3.5). |
| `description` | Flavour text shown on the dossier card. |
| `modifiers` | Attribute → points added to the character's base value (clamped to the attribute range). |
| `opposites` | Trait ids that cannot coexist with this one. Must be listed on both sides. |
| `gameplay` | Design intent: what the trait should do in systems not built yet. Not read by code. |

### Adding a trait
1. Add an object to `data/traits.json` with a new unique `id`.
2. Only use attribute keys that exist in `data/character_attributes.json`.
3. If it has opposites, add the reverse link on the other trait too.
4. Run the tests (`tests/unit/test_content_traits_factions.gd` checks all of the above).
5. Regenerate this document.

### Notes on sensitive traits
The game is set in 1978 and aims to be realistic. Traits such as **Misogynist**, **Bigot**,
**Womanizer**, **Sadistic** or **Addict** describe flaws of characters in that world. They are
weaknesses with consequences (friction, scandal, blackmail, atrocities, foreign condemnation),
never rewarded as neutral flavour. Identities (ethnicity, religion, sexuality, gender) are
never traits or vices; where they matter, they are character properties that *other* people's
traits react to (e.g. a Bigot's friction with a Minority Origin character).

## 2. Attributes (19)

Attributes are **hidden from the player**, who only sees estimates in words (GDD §3.5).

| Attribute | Id | Range | Observability | Meaning |
|---|---|---|---|---|
| **Loyalty to Regime** | `loyalty_to_regime` | -100…100 | 0.2 | How committed the character is to the current regime. High values resist recruitment and report plots. |
| **Courage** | `courage` | 0…100 | 0.4 | Willingness to act under risk. Drives the coup-night threshold: brave characters move before the outcome is clear. |
| **Ambition** | `ambition` | 0…100 | 0.4 | Desire for power and promotion. Helps recruitment, but raises counter-coup risk after victory. |
| **Competence** | `competence` | 0…100 | 0.6 | General professional skill. Affects success of assigned actions and unit performance. |
| **Charisma** | `charisma` | 0…100 | 0.8 | Ability to persuade and inspire. Affects recruitment, broadcasts, negotiation and crowds. |
| **Discipline** | `discipline` | 0…100 | 0.6 | Self-control and reliability. Affects punctuality on coup night and following the plan. |
| **Leak Risk** | `leak_risk` | 0…100 | 0.2 | Chance per turn that the character exposes plot information, knowingly or not. |
| **Bribe Susceptibility** | `bribe_susceptibility` | 0…100 | 0.3 | How effective money is on this character. |
| **Blackmail Vulnerability** | `blackmail_vulnerability` | 0…100 | 0.2 | How much compromising material exists or can be found, and how well pressure works. |
| **Recruitment Difficulty** | `recruit_difficulty` | 0…100 | 0.3 | Extra resistance to being approached and recruited. |
| **Willingness to Use Force** | `willingness_to_use_force` | 0…100 | 0.4 | Readiness to order or carry out lethal force, arrests and repression. |
| **Momentum Sensitivity** | `momentum_sensitivity` | 0…100 | 0.3 | How strongly the character's choices follow who appears to be winning. |
| **Popularity with Troops** | `popularity_with_troops` | -100…100 | 0.7 | Whether soldiers follow this commander willingly. Low values risk units splitting or refusing orders. |
| **Public Reputation** | `public_reputation` | -100…100 | 0.9 | How the public and the press see the character. Matters for figureheads and trials. |
| **Piety** | `piety` | 0…100 | 0.8 | Religious devotion. Links the character to the clergy and religious crowds. |
| **Health** | `health` | 0…100 | 0.6 | Physical condition. Low health risks death, incapacity or absence at key moments. |
| **Wealth** | `wealth` | 0…100 | 0.7 | Personal money (not the country's economy). Wealthy characters are harder to bribe; poor or indebted ones are easier. |
| **Vengefulness** | `vengefulness` | 0…100 | 0.4 | Tendency to remember slights and retaliate, including after the coup. |
| **Honesty** | `honesty` | 0…100 | 0.3 | Truthfulness. Low values make reports from this character unreliable and promises worthless. |

## 3. Traits (72)

### 3.1 Temperament (10)
How the character behaves under pressure.

| Trait | Visibility | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|---|
| **Brave** `brave` | public | Will act before the outcome is clear. | Courage +25 | Cowardly | Low coup-night threshold; joins or resists early. |
| **Cowardly** `cowardly` | 🔒 secret | Will not risk their neck for anyone. | Courage -25, Momentum Sensitivity +15 | Brave | Joins only when the winner is obvious; may abandon posts under fire. |
| **Cautious** `cautious` | 🔒 secret | Waits to see which way the wind blows. Rarely leaks, rarely moves first. | Leak Risk -10, Courage -15 | Reckless | Safe conspirator, slow actor. |
| **Reckless** `reckless` | 🔒 secret | Acts first and thinks afterwards. | Courage +15, Leak Risk +15, Discipline -15 | Cautious | Useful on coup night, dangerous during preparation. |
| **Hot-Tempered** `hot_tempered` | public | Quick to anger, quicker to shout, sometimes to shoot. | Discipline -15, Willingness to Use Force +15 | Patient | Can escalate standoffs; may cause incidents with crowds. |
| **Patient** `patient` | 🔒 secret | Can wait months for the right moment. | Discipline +10, Leak Risk -5 | Hot-Tempered | Fewer forced-launch events while in the plot. |
| **Calm Under Pressure** `calm` | public | Keeps a steady voice when the radio is full of gunfire. | Discipline +15, Courage +5 | Nervous | Fewer mistakes on coup night; good broadcaster. |
| **Nervous** `nervous` | public | Shaking hands at the press conference. | Discipline -15, Courage -10, Charisma -10 | Calm Under Pressure | Broadcasts by this character can lower momentum. |
| **Stubborn** `stubborn` | public | Once decided, never changes course. | Momentum Sensitivity -20 | Opportunist | Hard to win over, but also hard to turn away once recruited. |
| **Melancholic** `melancholic` | public | Prone to dark moods and long silences. | Discipline -5, Charisma -10 | — | May become inactive for some turns. |

### 3.2 Character (18)
Morals, motives and how they treat others.

| Trait | Visibility | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|---|
| **Ambitious** `ambitious` | 🔒 secret | Wants more than a colonel's pension. Useful before the coup, dangerous after it. | Ambition +25, Courage +5 | Content | Easier to recruit with promises of office; prime counter-coup suspect. |
| **Content** `content` | public | Happy with their lot. Has no reason to gamble. | Ambition -25, Recruitment Difficulty +15 | Ambitious | Hard to recruit, loyal once satisfied. |
| **Honest** `honest` | public | Means what they say. | Honesty +30, Bribe Susceptibility -10 | Deceitful | Reliable reports and promises. |
| **Deceitful** `deceitful` | 🔒 secret | Lies easily and well. | Honesty -30 | Honest | Reports may be false; may be a double agent. |
| **Ruthless** `ruthless` | 🔒 secret | Will give the order to fire. | Courage +10, Willingness to Use Force +40 | Merciful | Effective at seizing points, but bloodshed lowers legitimacy. |
| **Merciful** `merciful` | public | Refuses to harm the defenceless. | Willingness to Use Force -30, Public Reputation +10 | Ruthless, Sadistic | May refuse orders to fire on crowds. |
| **Sadistic** `sadistic` | 🔒 secret | Enjoys the suffering of others. | Willingness to Use Force +40, Public Reputation -20, Popularity with Troops -10 | Merciful | Effective interrogator; atrocities cause foreign condemnation. |
| **Vengeful** `vengeful` | 🔒 secret | Never forgets an insult. | Vengefulness +35 | Forgiving | Settles scores in purges; dangerous if passed over. |
| **Forgiving** `forgiving` | 🔒 secret | Lets old grudges go. | Vengefulness -30 | Vengeful | Can be reconciled after betrayal or defeat. |
| **Arrogant** `arrogant` | public | Believes they are the smartest person in any room. | Charisma -5, Recruitment Difficulty +10 | Humble | Underestimates threats; offends allies. |
| **Humble** `humble` | public | Lets others take the credit. | Popularity with Troops +10 | Arrogant | Less demanding after victory. |
| **Idealist** `idealist` | public | Believes in the cause. Hard to buy, hard to control. | Bribe Susceptibility -25, Courage +10 | Cynical | Recruited by ideas, not money; leaves if the cause is betrayed. |
| **Cynical** `cynical` | 🔒 secret | Believes in nothing but results. | Bribe Susceptibility +10 | Idealist | Indifferent to proclamations; responds to interests. |
| **Opportunist** `opportunist` | 🔒 secret | Joins whoever is winning. The perfect fence-sitter. | Courage -10, Momentum Sensitivity +25 | Stubborn | Classic fence-sitter in the coup-night cascade. |
| **Loyalist** `loyalist` | public | Owes everything to the regime and knows it. | Loyalty to Regime +30 | — | Reports approaches; defends the regime on coup night. |
| **Treacherous** `treacherous` | 🔒 secret | Has betrayed before and will again. | Honesty -15, Loyalty to Regime -10, Leak Risk +10 | — | May sell the plot or switch sides mid-coup. |
| **Disciplined** `disciplined` | public | Follows plans and orders to the minute. | Discipline +25 | Lazy | Units arrive on time. |
| **Lazy** `lazy` | public | Does the minimum and sometimes less. | Discipline -20, Competence -10 | Disciplined | Late or absent at key moments. |

### 3.3 Ability (11)
Skills and intellect.

| Trait | Visibility | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|---|
| **Brilliant** `brilliant` | public | A sharp mind; sees three moves ahead. | Competence +25 | Incompetent | Better plans and actions. |
| **Incompetent** `incompetent` | public | Promoted far beyond their ability. | Competence -25 | Brilliant | Failed actions; units get lost. |
| **Cunning** `cunning` | 🔒 secret | Reads people and situations quickly. | Competence +10, Leak Risk -10 | Naive | Spots informants; good at negotiation. |
| **Naive** `naive` | 🔒 secret | Believes what they are told. | Leak Risk +10, Honesty +5 | Cunning | Easy to deceive, recruit or manipulate. |
| **Charismatic** `charismatic` | public | People want to follow them. | Charisma +30, Public Reputation +10 | Withdrawn | Good figurehead and broadcaster; draws crowds. |
| **Withdrawn** `withdrawn` | public | Uncomfortable in public, rarely seen. | Charisma -20 | Charismatic | Poor figurehead; low profile also means low heat. |
| **Gifted Orator** `orator` | public | Can move a crowd or a radio audience. | Charisma +20 | — | Strong broadcasts on coup night and at trial. |
| **Strategist** `strategist` | public | Trained to think in operations and logistics. | Competence +15 | — | Better coup plans; fewer delays. |
| **Administrator** `administrator` | public | Knows how to run a ministry. | Competence +10 | — | Valuable in the Rule phase. |
| **Skilled Interrogator** `interrogator` | 🔒 secret | Gets answers. Rarely asks how. | Willingness to Use Force +15 | — | Extracts names from captured conspirators. |
| **Linguist** `linguist` | public | Speaks several languages, including those of both blocs. | Competence +5 | — | Useful for contacts with foreign agents and embassies. |

### 3.4 Vice (12)
Weaknesses that create leaks, scandals and leverage.

| Trait | Visibility | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|---|
| **Heavy Drinker** `heavy_drinker` | 🔒 secret | Talks too much after the third glass. | Leak Risk +25, Competence -10, Health -10 | — | Leaks; may be drunk on coup night. |
| **Womanizer** `womanizer` | 🔒 secret | Has mistresses in three districts and enemies among their husbands. | Blackmail Vulnerability +25, Leak Risk +10 | Devoted Spouse | Honey-trap target; scandal events; feuds with jealous rivals. |
| **Misogynist** `misogynist` | 🔒 secret | Holds women in open contempt. | Recruitment Difficulty +5 | — | Friction with female characters; refuses to take orders from or work under women. |
| **Bigot** `bigot` | 🔒 secret | Despises other ethnic and religious groups. | Public Reputation -5 | — | Friction with minority characters and factions; may provoke communal violence. |
| **Gambler** `gambler` | 🔒 secret | Owes money to the wrong people. | Bribe Susceptibility +20, Blackmail Vulnerability +15, Wealth -15 | — | Debts create bribe and blackmail opportunities. |
| **Addict** `addict` | 🔒 secret | Depends on morphine, heroin or pills. | Blackmail Vulnerability +25, Health -20, Discipline -15 | — | Unreliable; supplier is a leverage point. |
| **Greedy** `greedy` | 🔒 secret | Loyalty is for sale. So is the conspiracy. | Bribe Susceptibility +30, Leak Risk +10 | — | Cheap to buy, easy for the regime to buy back. |
| **Corrupt** `corrupt` | 🔒 secret | Has a file in the security service. So does everyone they deal with. | Bribe Susceptibility +20, Blackmail Vulnerability +30 | Incorruptible | Kompromat target; embezzlement scandals. |
| **Vain** `vain` | public | Lives for medals, uniforms and flattery. | Charisma +5 | — | Can be won over with titles and honours. |
| **Glutton** `glutton` | public | Fond of long dinners and longer lunches. | Health -10, Discipline -5 | — | Health risks; easy to find at the usual restaurant. |
| **Paranoid** `paranoid` | 🔒 secret | Trusts no one. Hard to recruit, quick to report suspicions. | Leak Risk -5, Recruitment Difficulty +20 | Trusting | Reports approaches; as a leader, purges early. |
| **Trusting** `trusting` | 🔒 secret | Assumes good intentions. | Recruitment Difficulty -10, Leak Risk +10 | Paranoid | Easy to approach; easy to fool. |

### 3.5 Virtue (4)
Strengths of character that protect against leverage.

| Trait | Visibility | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|---|
| **Incorruptible** `incorruptible` | public | Cannot be bought. Has tried to arrest those who tried. | Bribe Susceptibility -40, Blackmail Vulnerability -15 | Corrupt | Bribes fail; may report bribe attempts. |
| **Devoted Spouse** `devoted_spouse` | public | Family comes first. | Blackmail Vulnerability -10 | Womanizer | Family can be threatened or protected; less scandal. |
| **Pious** `pious` | public | Listens to the clergy. So do the soldiers under them. | Piety +35 | — | Linked to the clergy; responds to religious appeals. |
| **Ascetic** `ascetic` | public | Lives simply and wants little. | Bribe Susceptibility -20, Wealth -5 | — | Money has little effect. |

### 3.6 Background (14)
Where the character comes from and what they have done.

| Trait | Visibility | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|---|
| **War Veteran** `war_veteran` | public | Has seen real fighting. | Courage +10, Popularity with Troops +15 | — | Respected by soldiers; steadier under fire. |
| **War Hero** `war_hero` | public | Decorated and famous for it. | Popularity with Troops +25, Public Reputation +20 | — | Strong figurehead; dangerous rival. |
| **Desk Officer** `desk_officer` | public | Has commanded nothing but paperwork. | Popularity with Troops -15, Competence +5 | — | Good planner, weak field commander. |
| **Trained in the West** `trained_west` | public | Graduated from a Western-bloc military academy. | — | Trained in the East | Contacts with Western-bloc advisers and agents. |
| **Trained in the East** `trained_east` | public | Graduated from an Eastern-bloc military academy. | — | Trained in the West | Contacts with Eastern-bloc advisers and agents. |
| **Old Money** `old_money` | public | Born into land, titles or capital. | Wealth +30, Bribe Susceptibility -10 | Self-Made | Can fund the plot; tied to the old elites. |
| **Self-Made** `self_made` | public | Rose from nothing by their own effort. | Ambition +10 | Old Money | Resents inherited privilege. |
| **Rural Origin** `rural_origin` | public | Grew up in a village far from the capital. | Popularity with Troops +5 | — | Connection to conscripts and provincial populations. |
| **Minority Origin** `minority_origin` | public | Belongs to an ethnic or religious minority. | — | — | Bridge to minority communities; target of bigots and purges. |
| **Well-Connected** `well_connected` | public | Knows everyone worth knowing. | Recruitment Difficulty -10, Leak Risk +5 | Loner | Reveals other characters; more contacts, more exposure. |
| **Loner** `loner` | public | Has few friends and wants fewer. | Leak Risk -10, Charisma -5 | Well-Connected | Hard to trace; brings no network. |
| **Nepotist** `nepotist` | public | Every relative has a post. | Public Reputation -10 | — | Family network can be used or exposed. |
| **Soldier's Officer** `popular_with_troops` | public | Eats with the ranks; the soldiers would follow them anywhere. | Popularity with Troops +30 | Despised by the Ranks | Units follow this commander even against orders. |
| **Despised by the Ranks** `despised_by_troops` | public | Soldiers obey only while someone is watching. | Popularity with Troops -30 | Soldier's Officer | Units may split or refuse orders on coup night. |

### 3.7 Health (3)
Physical condition.

| Trait | Visibility | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|---|
| **Chronically Ill** `chronically_ill` | 🔒 secret | Visits clinics abroad more than the office. | Health -30 | Robust | May die or be absent; trips abroad create windows. |
| **Robust** `robust` | public | Never misses a day. | Health +20 | Chronically Ill | — |
| **Old Wound** `wounded` | public | Carries shrapnel from an old campaign. | Health -10, Popularity with Troops +5 | — | — |

## 4. Factions (37)

Factions are the groups a character can belong to. They are **intentionally empty**: no
attributes, members, loyalties or mechanics yet. Those will be designed later.

A character can belong to more than one faction (e.g. an Army Officer who is also Aristocracy
and Nationalist). The exact membership rules are decided with character generation (M1).

### Military (6)
| Faction | Id | Description |
|---|---|---|
| **Army Officer Corps** | `army_officers` | Career officers of the regular army, from majors to generals. |
| **Young Officers** | `young_officers` | Lieutenants and captains: underpaid, impatient, often politicised. |
| **Air Force** | `air_force` | Pilots and air force command. |
| **Navy** | `navy` | Naval officers and the fleet command. |
| **Presidential Guard** | `presidential_guard` | The elite unit whose only task is protecting the ruler. |
| **Gendarmerie** | `gendarmerie` | Militarised police for the provinces and internal order. |

### Security (3)
| Faction | Id | Description |
|---|---|---|
| **Security Service** | `security_service` | The secret police and domestic intelligence. |
| **Military Intelligence** | `military_intelligence` | The army's own intelligence branch, rival of the security service. |
| **Police** | `police` | Urban police and the criminal investigation department. |

### State (5)
| Faction | Id | Description |
|---|---|---|
| **Ruling Party** | `ruling_party` | The apparatus of the party in power. |
| **Civil Service** | `bureaucracy` | Ministries, officials and the people who actually run the state. |
| **Judiciary** | `judiciary` | Judges, prosecutors and the courts. |
| **Diplomatic Corps** | `diplomatic_corps` | Ambassadors and the foreign ministry. |
| **Royal Court** | `royal_court` | The household and circle of the monarch, where one exists. |

### Elites (5)
| Faction | Id | Description |
|---|---|---|
| **Aristocracy** | `aristocracy` | Old noble families with titles, land and long memories. |
| **Landowners** | `landowners` | Owners of the great estates and plantations. |
| **Industrialists** | `industrialists` | Owners of factories, mines and banks. |
| **Merchants** | `merchants` | Traders, importers and the bazaar. |
| **Technocrats** | `technocrats` | Foreign-educated economists, engineers and planners. |

### Society (8)
| Faction | Id | Description |
|---|---|---|
| **Clergy** | `clergy` | Religious leaders and institutions. |
| **Intelligentsia** | `intelligentsia` | Academics, writers, lawyers and doctors. |
| **Press** | `press` | Newspaper editors, journalists and broadcasters. |
| **Students** | `students` | University students and their associations. |
| **Labour Unions** | `labour_unions` | Organised workers in factories, ports, railways and mines. |
| **Peasant Leaders** | `peasantry` | Village heads and leaders of the rural population. |
| **Minority Leadership** | `ethnic_minority` | Leaders of ethnic or religious minority communities. |
| **Regional Chiefs** | `regional_chiefs` | Traditional and tribal authorities in the provinces. |

### Opposition (6)
| Faction | Id | Description |
|---|---|---|
| **Communists** | `communists` | The underground or tolerated Marxist left. |
| **Nationalists** | `nationalists` | Movements that put the nation, as they define it, above everything. |
| **Liberal Opposition** | `liberals` | Advocates of elections, courts and a free press. |
| **Religious Movement** | `religious_movement` | Political movements that want religion in government. |
| **Separatists** | `separatists` | Movements seeking independence or autonomy for a region. |
| **Exiles** | `exiles` | Opponents of the regime living abroad. |

### Underworld (2)
| Faction | Id | Description |
|---|---|---|
| **Organised Crime** | `organised_crime` | Smugglers, racketeers and black-market networks. |
| **Mercenaries** | `mercenaries` | Soldiers of fortune available to anyone who pays. |

### Foreign (2)
| Faction | Id | Description |
|---|---|---|
| **Western Bloc Agents** | `western_agents` | Diplomats, advisers and intelligence officers of the Western bloc. |
| **Eastern Bloc Agents** | `eastern_agents` | Diplomats, advisers and intelligence officers of the Eastern bloc. |

## 5. Groups (11)

A group is a body of people represented by **one named commander** (a full character with
traits and a dossier) and **background members** (names with a rank, no traits or attributes).
Defined in `data/groups.json`. `scope` says where the group is created: `home` = the player's
country, `superpower` = each superpower.

| Group | Id | Scope | Commander (role, title) | Background members |
|---|---|---|---|---|
| **Intelligence Officers** | `intelligence_officers` | home | Intelligence Officer, titled Colonel | 10–16: Major, Captain, Lieutenant |
| **Army High Command** | `army_command` | home | General, titled General | 6–10: Major General, Brigadier, Colonel |
| **Military Intelligence** | `military_intelligence` | home | Chief of Military Intelligence, titled Brigadier | 5–9: Colonel, Major, Captain |
| **National Police** | `national_police` | home | Chief of Police, titled Commissioner | 5–9: Superintendent, Inspector |
| **Council of Ministers** | `cabinet` | home | Minister, titled Prime Minister | 6–10: Minister |
| **Industrialists' Association** | `industrialists` | home | Industrialist, titled President | 4–8: Director |
| **Religious Council** | `religious_council` | home | Senior Cleric, titled Archbishop | 4–8: Bishop, Father |
| **Trade Union Federation** | `trade_unions` | home | Union Leader, titled General Secretary | 4–8: Secretary, Organiser |
| **National Press** | `national_press` | home | Journalist, titled Editor-in-Chief | 4–8: Editor, Correspondent, Reporter |
| **Opposition** | `opposition` | home | Opposition Leader, titled Party Leader | 3–8: Deputy, Activist |
| **Intelligence Service** | `foreign_service` | superpower | Chief of a Foreign Service, titled Director | 8–14: Station Chief, Case Officer |

## 6. Opportunities (22)

Leads that come to the service over time (GDD §8.0). Fields: `targets` (home / foreign / any),
`weight` (how often), `text` and `source` (with `{target}` and `{place}`), `places`, `observe`
(attributes the report covers), `quality` (higher = less noise), `reveal_traits` and
`reveal_chance` (secret traits it can uncover), `trigger_traits` (secrets that make the lead more
likely to come up about someone), `duration_days`, `expires_days`.

| Opportunity | Targets | Mode | Observes / detects | Can reveal | Risk | Duration / expires | Cost (funds / man-hours a week / red tape) |
|---|---|---|---|---|---|---|---|
| **A Talkative Waiter**<br>A waiter at {place} says {target} dines there most evenings and talks freely after a few drinks. The waiter will report what they overhear. | any | investigate | Leak Risk, Honesty, Loyalty to Regime, Ambition | Heavy Drinker, Womanizer, Misogynist, Bigot (60%) | 10% | 10 d / 7 d | 4k / 15 / 0 |
| **An Unhappy Driver**<br>The driver of {target} is unhappy about the pay and willing to talk about where the car goes, and who gets in. | any | investigate | Loyalty to Regime, Ambition, Courage, Wealth | Womanizer, Corrupt, Gambler, Addict, Treacherous (60%) | 15% | 14 d / 6 d | 6k / 15 / 0 |
| **A Bank Clerk**<br>A clerk at {place} can copy the account statements of {target}. | home | investigate | Wealth, Bribe Susceptibility, Blackmail Vulnerability | Corrupt, Greedy, Gambler (80%) | 15% | 7 d / 5 d | 8k / 10 / 1 |
| **A Medical File**<br>A nurse at {place} has access to the medical file of {target}. | home | investigate | Health | Chronically Ill, Addict (90%) | 10% | 5 d / 6 d | 4k / 10 / 1 |
| **An Old Classmate**<br>One of our officers was at the academy with {target} and could renew the friendship over the coming weeks. | home | investigate | Courage, Ambition, Honesty, Competence, Vengefulness | Ambitious, Cowardly, Deceitful, Vengeful, Opportunist, Cynical, Treacherous (50%) | 5% | 21 d / 10 d | 2k / 25 / 0 |
| **A Window for a Phone Tap**<br>Engineers at the telephone exchange can tap the home line of {target} for two weeks without anyone noticing. | home | investigate | Loyalty to Regime, Leak Risk, Honesty, Momentum Sensitivity, Willingness to Use Force | Treacherous, Deceitful, Womanizer, Paranoid, Ruthless, Sadistic (50%) | 25% | 14 d / 4 d | 6k / 30 / 2 |
| **An Embassy Reception**<br>{target} will attend a reception at {place}. Our officers there can observe and make conversation. | foreign | investigate | Charisma, Public Reputation, Discipline, Piety, Ambition | Heavy Drinker, Misogynist, Bigot, Ambitious (40%) | 5% | 2 d / 5 d | 4k / 10 / 0 |
| **A Jealous Rival**<br>A rival of {target} offers to tell us everything they know. The account may be coloured by spite. | any | investigate | Competence, Honesty, Loyalty to Regime, Bribe Susceptibility | Corrupt, Treacherous, Greedy (40%) | 10% | 3 d / 7 d | 2k / 10 / 0 |
| **The Press Archive**<br>Our analysts can comb the newspaper archives for everything printed about {target}. | any | investigate | Public Reputation, Popularity with Troops, Charisma, Piety | — (0%) | 0% | 4 d / 10 d | 1k / 15 / 0 |
| **A Worried Housekeeper**<br>The housekeeper of {target} has a son in prison. In exchange for help with his case, she would tell us about the household. | home | investigate | Honesty, Vengefulness, Wealth, Health | Womanizer, Addict, Heavy Drinker, Sadistic (70%) | 15% | 10 d / 5 d | 6k / 15 / 0 |
| **Night Drives**<br>The driver of {target} says that three times this month {target} was driven at night to a hunting lodge outside the capital and told to wait outside. | home | confirm | night_meetings | — (0%) | 15% | 10 d / 7 d | 6k / 15 / 0 |
| **Bitter Words**<br>At a regimental dinner, {target} spoke bitterly about the government after a few glasses. Others at the table listened without objecting. | home | confirm | bitter_talk | — (0%) | 10% | 7 d / 6 d | 4k / 10 / 0 |
| **Cancelled Leave**<br>Units close to {target} have had leave cancelled and drawn extra ammunition without orders from the ministry. | home | confirm | troop_movements | — (0%) | 10% | 5 d / 4 d | 4k / 10 / 1 |
| **The Side Door**<br>{target} was seen leaving the {foreign} embassy by a side door, long after the reception's other guests had gone. | home | confirm | embassy_contact | — (0%) | 10% | 10 d / 7 d | 4k / 15 / 0 |
| **Foreign Questions**<br>A {foreign} journalist has been asking colleagues of {target} about habits, debts and friends. | home | confirm | foreign_interest | — (0%) | 5% | 7 d / 7 d | 2k / 10 / 0 |
| **Unexplained Money**<br>{target} has paid off debts and bought a new car this spring. The salary does not explain it. | home | confirm_employer | unusual_payments | — (0%) | 15% | 10 d / 6 d | 8k / 10 / 1 |
| **Questions About Us**<br>{target} has been asking around about the service's recent failures, and about who could be blamed for them. | home | confirm | asking_questions | — (0%) | 5% | 7 d / 7 d | 2k / 10 / 0 |
| **Private Audiences**<br>{target} has had four private audiences with the leader this month, without officials present. | home | confirm | lobbying | — (0%) | 10% | 5 d / 5 d | 2k / 10 / 0 |
| **Watch the Meeting Place**<br>We know where {target} meets the others. A team could photograph everyone who comes and goes. | home | identify_members | night_meetings, bitter_talk | — (0%) | 20% | 14 d / 7 d | 8k / 30 / 1 |
| **Tap the Private Line**<br>A tap on the private line of {target} could tell us how far the plans have gone. | home | plan_stage | night_meetings, troop_movements, bitter_talk | — (0%) | 25% | 14 d / 5 d | 6k / 25 / 2 |
| **Follow the Money**<br>If we trace the money paid to {target}, we may find out who is paying. | home | confirm_employer | unusual_payments, embassy_contact, foreign_interest | — (0%) | 10% | 14 d / 7 d | 10k / 15 / 1 |
| **A Government Request**<br>The government wants to know more about {target}. Our analysts can pull together everything on file and ask friendly services and sources. | any | investigate | — | — (0%) | 0% | 21 d / 30 d | 2k / 15 / 0 |

## 7. Cultures (7)

Cultures give countries and people their names (`data/cultures.json`). First names come from
lists; surnames are a root plus an ending (with a female form where the culture has one, e.g.
Sokolov / Sokolova); country and city names are a place root plus an ending. With the world map,
each continent gets a main and a second culture. A country's **bloc follows its culture**
(`bloc_weights`), and each superpower has a culture of its own bloc's group.

| Culture | Group | Bloc leaning | Example first names | Surname parts | Country endings |
|---|---|---|---|---|---|
| **Anglo** `anglo` | western | western 80%, non-aligned 18%, eastern 2% | James, William, Robert, Margaret, Elizabeth | Ash, Black, Brad… + -ford, -ley, -ton, -wood | -mark, -land, -ia, -shire, -more, -wick |
| **Franco-Latin** `franco` | western | western 70%, non-aligned 28%, eastern 2% | Jean, Pierre, Henri, Marie, Claire | Bel, Dur, Mar… + -eau, -ier, -ard, -ois | -ence, -ania, -ona, -ia, -enne, -ara |
| **Germanic-Nordic** `germanic` | western | western 65%, eastern 20%, non-aligned 15% | Karl, Friedrich, Heinrich, Greta, Ingrid | Brandt, Eck, Falk… + -berg, -mann, -hoff, -ström | -mark, -land, -heim, -burg, -ia, -gard |
| **Slavic** `slavic` | eastern | eastern 80%, non-aligned 15%, western 5% | Viktor, Ivan, Mikhail, Olga, Irina | Volk, Petr, Kozl… + -ov, -ev, -in, -enko | -ovia, -aria, -ia, -ensk, -avia, -ny |
| **Magyar-Balkan** `balkan` | eastern | eastern 65%, non-aligned 30%, western 5% | Zoltan, Miklos, Lajos, Erzsebet, Katalin | Horv, Kov, Nagy… + -ath, -acs, -ic, -ovic | -avina, -ania, -ary, -ia, -ovina, -onia |
| **Sarric** `sarric` | southern | non-aligned 55%, western 25%, eastern 20% | Khalid, Omar, Tariq, Layla, Samira | Had, Man, Kha… + -dad, -sour, -lil, -ami | -abad, -an, -ia, -istan, -ar, -esh |
| **Kwendan** `kwendan` | southern | non-aligned 60%, western 20%, eastern 20% | Kofi, Kwame, Jomo, Amara, Ama | Mba, Oke, Ndu… + -ye, -wo, -nga, -ra | -uland, -ia, -ania, -we, -bia, -oro |

## 8. Actor plans (3)

What actors do when they pursue their goals (GDD §2.2a). Hidden from the player, who only sees
the traces each step leaves (milestone C) and public news.

### Undermining the Director `undermine_director`
An ambitious official works to have the Director replaced. Intrigue, not treason.

| Step | Takes | Trace it leaves |
|---|---|---|
| Collecting the Director's failures | 30–60 days | Asking questions |
| Lobbying the leader | 30–60 days | Lobbying |
| Moving against the Director | 1–1 days | Lobbying |

### Coup plot `coup_plot` (treason)
A senior figure conspires to overthrow the government.

| Step | Takes | Trace it leaves |
|---|---|---|
| Sounding out trusted friends | 30–60 days | Bitter talk |
| Forming the conspiracy | 30–75 days | Night meetings |
| Seeking a foreign sponsor | 20–45 days | Embassy contact |
| Preparing units and weapons | 20–40 days | Troop movements |
| The coup | 1–1 days | Troop movements |

### Recruiting an official `recruit_official` (treason)
A foreign intelligence service tries to turn one of your country's officials.

| Step | Takes | Trace it leaves |
|---|---|---|
| Studying the target | 14–30 days | Foreign interest |
| The approach | 14–30 days | Embassy contact |
| Running the agent (repeats) | 30–30 days | Unusual payments |

### Suspicions
What the service can come to suspect someone of, built from evidence (GDD §2.3a).

| Suspicion | Id | Comes from plan |
|---|---|---|
| **Conspiring against the government** | `conspiracy` | `coup_plot` |
| **Working for a foreign service** | `foreign_agent` | `recruit_official` |
| **Intriguing against the service** | `intrigue` | `undermine_director` |

### Traces
| Trace | Meaning | Visibility | Points to |
|---|---|---|---|
| **Asking questions** `asking_questions` | Someone is quietly collecting information about the service and its failures. | 0.25 | intrigue |
| **Lobbying** `lobbying` | Unusually frequent private meetings with the leader or the leader's circle. | 0.3 | intrigue |
| **Bitter talk** `bitter_talk` | Complaints about the government in private company, sometimes after drinks. | 0.35 | conspiracy |
| **Night meetings** `night_meetings` | Senior people meeting at night, away from offices, without aides. | 0.3 | conspiracy |
| **Embassy contact** `embassy_contact` | Contact with a foreign embassy or its staff outside official channels. | 0.35 | foreign_agent |
| **Troop movements** `troop_movements` | Units moved, leave cancelled, ammunition drawn without clear orders. | 0.5 | conspiracy |
| **Foreign interest** `foreign_interest` | Foreign diplomats or journalists asking about a particular official. | 0.25 | foreign_agent |
| **Unusual payments** `unusual_payments` | Money that cannot be explained by salary: cash, foreign accounts, gifts. | 0.25 | foreign_agent |
| **Passed over** `passed_over` | A career setback: a promotion that went to someone else, a humiliation. | 0.0 | — |

## 9. Orders (4)

What the Director can order (GDD §2.3b). Possible only where the service has grounds; the
outcome follows the hidden truth.

| Order | On | Needs a suspicion of | Cost (funds / man-hours a week / red tape) | Takes |
|---|---|---|---|---|
| **Arrest**<br>Detain and interrogate. If they are guilty, their plot or network is broken and they may name accomplices. If they are innocent, they are released after weeks of questioning, and the people around them will not forget it. | person | conspiracy, foreign_agent, intrigue | 2k / 15 / 2 (+1 for senior people) | 10 days |
| **Turn**<br>Confront a suspected foreign agent with the evidence and offer a way out: work for us. A turned agent stops doing harm and reports on the foreign service. If the approach fails, they may flee abroad. | person | foreign_agent | 10k / 20 / 1 | 14 days |
| **Warn the leader**<br>Tell the government what the service suspects. The government will act on it, for better or worse. | person | conspiracy, intrigue | 0k / 5 / 0 | 3 days |
| **Re-examine the source**<br>Go back over where a report came from. If the source was planted, the report is struck from the files and the suspicions it raised are withdrawn. | report | — | 3k / 15 / 0 | 14 days |
