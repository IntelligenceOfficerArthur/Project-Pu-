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
| `data/traits.json` | Traits: `id`, `name`, `category`, `description`, `modifiers`, `opposites`, `gameplay` |
| `data/factions.json` | Factions: `id`, `name`, `category`, `description` |
| `data/groups.json` | Groups: `id`, `name`, `scope`, `description`, `commander_role`, `commander_titles`, `member_titles`, `member_count` |

### Trait fields
| Field | Meaning |
|---|---|
| `id` | Unique key used in code and saves. Never rename once used. |
| `name` | Display name. |
| `category` | One of the categories in §3. |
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
| **Wealth** | `wealth` | 0…100 | 0.7 | Personal money. Wealthy characters are harder to bribe and can fund the plot. |
| **Vengefulness** | `vengefulness` | 0…100 | 0.4 | Tendency to remember slights and retaliate, including after the coup. |
| **Honesty** | `honesty` | 0…100 | 0.3 | Truthfulness. Low values make reports from this character unreliable and promises worthless. |

## 3. Traits (72)

### 3.1 Temperament (10)
How the character behaves under pressure.

| Trait | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|
| **Brave** `brave` | Will act before the outcome is clear. | Courage +25 | Cowardly | Low coup-night threshold; joins or resists early. |
| **Cowardly** `cowardly` | Will not risk their neck for anyone. | Courage -25, Momentum Sensitivity +15 | Brave | Joins only when the winner is obvious; may abandon posts under fire. |
| **Cautious** `cautious` | Waits to see which way the wind blows. Rarely leaks, rarely moves first. | Leak Risk -10, Courage -15 | Reckless | Safe conspirator, slow actor. |
| **Reckless** `reckless` | Acts first and thinks afterwards. | Courage +15, Leak Risk +15, Discipline -15 | Cautious | Useful on coup night, dangerous during preparation. |
| **Hot-Tempered** `hot_tempered` | Quick to anger, quicker to shout, sometimes to shoot. | Discipline -15, Willingness to Use Force +15 | Patient | Can escalate standoffs; may cause incidents with crowds. |
| **Patient** `patient` | Can wait months for the right moment. | Discipline +10, Leak Risk -5 | Hot-Tempered | Fewer forced-launch events while in the plot. |
| **Calm Under Pressure** `calm` | Keeps a steady voice when the radio is full of gunfire. | Discipline +15, Courage +5 | Nervous | Fewer mistakes on coup night; good broadcaster. |
| **Nervous** `nervous` | Shaking hands at the press conference. | Discipline -15, Courage -10, Charisma -10 | Calm Under Pressure | Broadcasts by this character can lower momentum. |
| **Stubborn** `stubborn` | Once decided, never changes course. | Momentum Sensitivity -20 | Opportunist | Hard to win over, but also hard to turn away once recruited. |
| **Melancholic** `melancholic` | Prone to dark moods and long silences. | Discipline -5, Charisma -10 | — | May become inactive for some turns. |

### 3.2 Character (18)
Morals, motives and how they treat others.

| Trait | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|
| **Ambitious** `ambitious` | Wants more than a colonel's pension. Useful before the coup, dangerous after it. | Ambition +25, Courage +5 | Content | Easier to recruit with promises of office; prime counter-coup suspect. |
| **Content** `content` | Happy with their lot. Has no reason to gamble. | Ambition -25, Recruitment Difficulty +15 | Ambitious | Hard to recruit, loyal once satisfied. |
| **Honest** `honest` | Means what they say. | Honesty +30, Bribe Susceptibility -10 | Deceitful | Reliable reports and promises. |
| **Deceitful** `deceitful` | Lies easily and well. | Honesty -30 | Honest | Reports may be false; may be a double agent. |
| **Ruthless** `ruthless` | Will give the order to fire. | Courage +10, Willingness to Use Force +40 | Merciful | Effective at seizing points, but bloodshed lowers legitimacy. |
| **Merciful** `merciful` | Refuses to harm the defenceless. | Willingness to Use Force -30, Public Reputation +10 | Ruthless, Sadistic | May refuse orders to fire on crowds. |
| **Sadistic** `sadistic` | Enjoys the suffering of others. | Willingness to Use Force +40, Public Reputation -20, Popularity with Troops -10 | Merciful | Effective interrogator; atrocities cause foreign condemnation. |
| **Vengeful** `vengeful` | Never forgets an insult. | Vengefulness +35 | Forgiving | Settles scores in purges; dangerous if passed over. |
| **Forgiving** `forgiving` | Lets old grudges go. | Vengefulness -30 | Vengeful | Can be reconciled after betrayal or defeat. |
| **Arrogant** `arrogant` | Believes they are the smartest person in any room. | Charisma -5, Recruitment Difficulty +10 | Humble | Underestimates threats; offends allies. |
| **Humble** `humble` | Lets others take the credit. | Popularity with Troops +10 | Arrogant | Less demanding after victory. |
| **Idealist** `idealist` | Believes in the cause. Hard to buy, hard to control. | Bribe Susceptibility -25, Courage +10 | Cynical | Recruited by ideas, not money; leaves if the cause is betrayed. |
| **Cynical** `cynical` | Believes in nothing but results. | Bribe Susceptibility +10 | Idealist | Indifferent to proclamations; responds to interests. |
| **Opportunist** `opportunist` | Joins whoever is winning. The perfect fence-sitter. | Courage -10, Momentum Sensitivity +25 | Stubborn | Classic fence-sitter in the coup-night cascade. |
| **Loyalist** `loyalist` | Owes everything to the regime and knows it. | Loyalty to Regime +30 | — | Reports approaches; defends the regime on coup night. |
| **Treacherous** `treacherous` | Has betrayed before and will again. | Honesty -15, Loyalty to Regime -10, Leak Risk +10 | — | May sell the plot or switch sides mid-coup. |
| **Disciplined** `disciplined` | Follows plans and orders to the minute. | Discipline +25 | Lazy | Units arrive on time. |
| **Lazy** `lazy` | Does the minimum and sometimes less. | Discipline -20, Competence -10 | Disciplined | Late or absent at key moments. |

### 3.3 Ability (11)
Skills and intellect.

| Trait | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|
| **Brilliant** `brilliant` | A sharp mind; sees three moves ahead. | Competence +25 | Incompetent | Better plans and actions. |
| **Incompetent** `incompetent` | Promoted far beyond their ability. | Competence -25 | Brilliant | Failed actions; units get lost. |
| **Cunning** `cunning` | Reads people and situations quickly. | Competence +10, Leak Risk -10 | Naive | Spots informants; good at negotiation. |
| **Naive** `naive` | Believes what they are told. | Leak Risk +10, Honesty +5 | Cunning | Easy to deceive, recruit or manipulate. |
| **Charismatic** `charismatic` | People want to follow them. | Charisma +30, Public Reputation +10 | Withdrawn | Good figurehead and broadcaster; draws crowds. |
| **Withdrawn** `withdrawn` | Uncomfortable in public, rarely seen. | Charisma -20 | Charismatic | Poor figurehead; low profile also means low heat. |
| **Gifted Orator** `orator` | Can move a crowd or a radio audience. | Charisma +20 | — | Strong broadcasts on coup night and at trial. |
| **Strategist** `strategist` | Trained to think in operations and logistics. | Competence +15 | — | Better coup plans; fewer delays. |
| **Administrator** `administrator` | Knows how to run a ministry. | Competence +10 | — | Valuable in the Rule phase. |
| **Skilled Interrogator** `interrogator` | Gets answers. Rarely asks how. | Willingness to Use Force +15 | — | Extracts names from captured conspirators. |
| **Linguist** `linguist` | Speaks several languages, including those of both blocs. | Competence +5 | — | Useful for contacts with foreign agents and embassies. |

### 3.4 Vice (12)
Weaknesses that create leaks, scandals and leverage.

| Trait | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|
| **Heavy Drinker** `heavy_drinker` | Talks too much after the third glass. | Leak Risk +25, Competence -10, Health -10 | — | Leaks; may be drunk on coup night. |
| **Womanizer** `womanizer` | Has mistresses in three districts and enemies among their husbands. | Blackmail Vulnerability +25, Leak Risk +10 | Devoted Spouse | Honey-trap target; scandal events; feuds with jealous rivals. |
| **Misogynist** `misogynist` | Holds women in open contempt. | Recruitment Difficulty +5 | — | Friction with female characters; refuses to take orders from or work under women. |
| **Bigot** `bigot` | Despises other ethnic and religious groups. | Public Reputation -5 | — | Friction with minority characters and factions; may provoke communal violence. |
| **Gambler** `gambler` | Owes money to the wrong people. | Bribe Susceptibility +20, Blackmail Vulnerability +15, Wealth -15 | — | Debts create bribe and blackmail opportunities. |
| **Addict** `addict` | Depends on morphine, heroin or pills. | Blackmail Vulnerability +25, Health -20, Discipline -15 | — | Unreliable; supplier is a leverage point. |
| **Greedy** `greedy` | Loyalty is for sale. So is the conspiracy. | Bribe Susceptibility +30, Leak Risk +10 | — | Cheap to buy, easy for the regime to buy back. |
| **Corrupt** `corrupt` | Has a file in the security service. So does everyone they deal with. | Bribe Susceptibility +20, Blackmail Vulnerability +30 | Incorruptible | Kompromat target; embezzlement scandals. |
| **Vain** `vain` | Lives for medals, uniforms and flattery. | Charisma +5 | — | Can be won over with titles and honours. |
| **Glutton** `glutton` | Fond of long dinners and longer lunches. | Health -10, Discipline -5 | — | Health risks; easy to find at the usual restaurant. |
| **Paranoid** `paranoid` | Trusts no one. Hard to recruit, quick to report suspicions. | Leak Risk -5, Recruitment Difficulty +20 | Trusting | Reports approaches; as a leader, purges early. |
| **Trusting** `trusting` | Assumes good intentions. | Recruitment Difficulty -10, Leak Risk +10 | Paranoid | Easy to approach; easy to fool. |

### 3.5 Virtue (4)
Strengths of character that protect against leverage.

| Trait | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|
| **Incorruptible** `incorruptible` | Cannot be bought. Has tried to arrest those who tried. | Bribe Susceptibility -40, Blackmail Vulnerability -15 | Corrupt | Bribes fail; may report bribe attempts. |
| **Devoted Spouse** `devoted_spouse` | Family comes first. | Blackmail Vulnerability -10 | Womanizer | Family can be threatened or protected; less scandal. |
| **Pious** `pious` | Listens to the clergy. So do the soldiers under them. | Piety +35 | — | Linked to the clergy; responds to religious appeals. |
| **Ascetic** `ascetic` | Lives simply and wants little. | Bribe Susceptibility -20, Wealth -5 | — | Money has little effect. |

### 3.6 Background (14)
Where the character comes from and what they have done.

| Trait | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|
| **War Veteran** `war_veteran` | Has seen real fighting. | Courage +10, Popularity with Troops +15 | — | Respected by soldiers; steadier under fire. |
| **War Hero** `war_hero` | Decorated and famous for it. | Popularity with Troops +25, Public Reputation +20 | — | Strong figurehead; dangerous rival. |
| **Desk Officer** `desk_officer` | Has commanded nothing but paperwork. | Popularity with Troops -15, Competence +5 | — | Good planner, weak field commander. |
| **Trained in the West** `trained_west` | Graduated from a Western-bloc military academy. | — | Trained in the East | Contacts with Western-bloc advisers and agents. |
| **Trained in the East** `trained_east` | Graduated from an Eastern-bloc military academy. | — | Trained in the West | Contacts with Eastern-bloc advisers and agents. |
| **Old Money** `old_money` | Born into land, titles or capital. | Wealth +30, Bribe Susceptibility -10 | Self-Made | Can fund the plot; tied to the old elites. |
| **Self-Made** `self_made` | Rose from nothing by their own effort. | Ambition +10 | Old Money | Resents inherited privilege. |
| **Rural Origin** `rural_origin` | Grew up in a village far from the capital. | Popularity with Troops +5 | — | Connection to conscripts and provincial populations. |
| **Minority Origin** `minority_origin` | Belongs to an ethnic or religious minority. | — | — | Bridge to minority communities; target of bigots and purges. |
| **Well-Connected** `well_connected` | Knows everyone worth knowing. | Recruitment Difficulty -10, Leak Risk +5 | Loner | Reveals other characters; more contacts, more exposure. |
| **Loner** `loner` | Has few friends and wants fewer. | Leak Risk -10, Charisma -5 | Well-Connected | Hard to trace; brings no network. |
| **Nepotist** `nepotist` | Every relative has a post. | Public Reputation -10 | — | Family network can be used or exposed. |
| **Soldier's Officer** `popular_with_troops` | Eats with the ranks; the soldiers would follow them anywhere. | Popularity with Troops +30 | Despised by the Ranks | Units follow this commander even against orders. |
| **Despised by the Ranks** `despised_by_troops` | Soldiers obey only while someone is watching. | Popularity with Troops -30 | Soldier's Officer | Units may split or refuse orders on coup night. |

### 3.7 Health (3)
Physical condition.

| Trait | Description | Modifiers | Opposites | Gameplay intent |
|---|---|---|---|---|
| **Chronically Ill** `chronically_ill` | Visits clinics abroad more than the office. | Health -30 | Robust | May die or be absent; trips abroad create windows. |
| **Robust** `robust` | Never misses a day. | Health +20 | Chronically Ill | — |
| **Old Wound** `wounded` | Carries shrapnel from an old campaign. | Health -10, Popularity with Troops +5 | — | — |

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
