#!/usr/bin/env python3
"""Regenerates docs/characters-traits-factions.md from the JSON files in data/.

Run from the project folder after changing traits, attributes or factions:
    python3 tools/generate_content_docs.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "characters-traits-factions.md"

TRAIT_CATEGORIES = [
    ("temperament", "Temperament", "How the character behaves under pressure."),
    ("character", "Character", "Morals, motives and how they treat others."),
    ("ability", "Ability", "Skills and intellect."),
    ("vice", "Vice", "Weaknesses that create leaks, scandals and leverage."),
    ("virtue", "Virtue", "Strengths of character that protect against leverage."),
    ("background", "Background", "Where the character comes from and what they have done."),
    ("health", "Health", "Physical condition."),
]
FACTION_CATEGORIES = [
    ("military", "Military"), ("security", "Security"), ("state", "State"), ("elite", "Elites"),
    ("society", "Society"), ("opposition", "Opposition"), ("underworld", "Underworld"),
    ("foreign", "Foreign"),
]


def load(name):
    return json.loads((ROOT / "data" / f"{name}.json").read_text(encoding="utf-8"))


def cell(text):
    return str(text).replace("|", "\\|")


def main():
    traits = load("traits")
    attributes = load("character_attributes")
    factions = load("factions")
    names = {t["id"]: t["name"] for t in traits}
    attr_names = {a["id"]: a["name"] for a in attributes}
    out = []
    w = out.append

    w("# Characters: Attributes, Traits and Factions")
    w("")
    w("> **Generated file.** Edit the JSON in `data/` and run `python3 tools/generate_content_docs.py`.")
    w("> Hand-written explanations live in the script itself.")
    w("")
    w("This document describes the content that defines the people of the game world. Characters")
    w("(your officers, foreign assets, targets, rival spies, ministers...) are at the heart of the game:")
    w("the player recruits, runs, bribes, blackmails and betrays them. See `game-design-document.md` §3.4 and §6.")
    w("")
    w("## 1. How it fits together")
    w("")
    w("- Every character has numeric **attributes** (courage, ambition, leak risk...).")
    w("- Every character has several **traits** (Brave, Heavy Drinker, Womanizer...). Each trait")
    w("  **modifies** attributes and unlocks **gameplay hooks** (events, actions, reactions).")
    w("- Traits listed as **opposites** cannot appear on the same character (Brave vs. Cowardly).")
    w("- Every character belongs to one or more **factions** (Army Officer Corps, Aristocracy,")
    w("  Clergy...): the social and institutional groups of the country.")
    w("- Only important people are full characters. Bodies of people are **groups** (§5): one named")
    w("  commander with a full dossier, plus background members who are names only.")
    w("")
    w("Status: content is defined; it is **not yet used** by any system. Character generation")
    w("(milestone M1) will assign traits and factions. Faction mechanics are deliberately empty.")
    w("")
    w("### Data files")
    w("| File | Contents |")
    w("|---|---|")
    w("| `data/character_attributes.json` | Attribute definitions: `id`, `name`, `min`, `max`, `observability` (0–1: how easy it is to find out), `description` |")
    w("| `data/traits.json` | Traits: `id`, `name`, `category`, `visibility`, `description`, `modifiers`, `opposites`, `gameplay` |")
    w("| `data/opportunities.json` | Opportunity templates (§6) |")
    w("| `data/factions.json` | Factions: `id`, `name`, `category`, `description` |")
    w("| `data/groups.json` | Groups: `id`, `name`, `scope`, `description`, `commander_role`, `commander_titles`, `member_titles`, `member_count` |")
    w("")
    w("### Trait fields")
    w("| Field | Meaning |")
    w("|---|---|")
    w("| `id` | Unique key used in code and saves. Never rename once used. |")
    w("| `name` | Display name. |")
    w("| `category` | One of the categories in §3. |")
    w("| `visibility` | `public`: always known to the player. `secret`: hidden until discovered (GDD §3.5). |")
    w("| `description` | Flavour text shown on the dossier card. |")
    w("| `modifiers` | Attribute → points added to the character's base value (clamped to the attribute range). |")
    w("| `opposites` | Trait ids that cannot coexist with this one. Must be listed on both sides. |")
    w("| `gameplay` | Design intent: what the trait should do in systems not built yet. Not read by code. |")
    w("")
    w("### Adding a trait")
    w("1. Add an object to `data/traits.json` with a new unique `id`.")
    w("2. Only use attribute keys that exist in `data/character_attributes.json`.")
    w("3. If it has opposites, add the reverse link on the other trait too.")
    w("4. Run the tests (`tests/unit/test_content_traits_factions.gd` checks all of the above).")
    w("5. Regenerate this document.")
    w("")
    w("### Notes on sensitive traits")
    w("The game is set in 1978 and aims to be realistic. Traits such as **Misogynist**, **Bigot**,")
    w("**Womanizer**, **Sadistic** or **Addict** describe flaws of characters in that world. They are")
    w("weaknesses with consequences (friction, scandal, blackmail, atrocities, foreign condemnation),")
    w("never rewarded as neutral flavour. Identities (ethnicity, religion, sexuality, gender) are")
    w("never traits or vices; where they matter, they are character properties that *other* people's")
    w("traits react to (e.g. a Bigot's friction with a Minority Origin character).")
    w("")

    w(f"## 2. Attributes ({len(attributes)})")
    w("")
    w("Attributes are **hidden from the player**, who only sees estimates in words (GDD §3.5).")
    w("")
    w("| Attribute | Id | Range | Observability | Meaning |")
    w("|---|---|---|---|---|")
    for a in attributes:
        w(f"| **{cell(a['name'])}** | `{a['id']}` | {a['min']}…{a['max']} | {a.get('observability', '—')} | {cell(a['description'])} |")
    w("")

    w(f"## 3. Traits ({len(traits)})")
    w("")
    for i, (cat, title, desc) in enumerate(TRAIT_CATEGORIES, 1):
        items = [t for t in traits if t["category"] == cat]
        w(f"### 3.{i} {title} ({len(items)})")
        w(desc)
        w("")
        w("| Trait | Visibility | Description | Modifiers | Opposites | Gameplay intent |")
        w("|---|---|---|---|---|---|")
        for t in items:
            mods = ", ".join(f"{attr_names[k]} {v:+d}" for k, v in t["modifiers"].items()) or "—"
            opp = ", ".join(names[o] for o in t["opposites"]) or "—"
            w(f"| **{cell(t['name'])}** `{t['id']}` | {'🔒 secret' if t.get('visibility') == 'secret' else 'public'} | {cell(t['description'])} | {cell(mods)} | {cell(opp)} | {cell(t['gameplay'] or '—')} |")
        w("")

    w(f"## 4. Factions ({len(factions)})")
    w("")
    w("Factions are the groups a character can belong to. They are **intentionally empty**: no")
    w("attributes, members, loyalties or mechanics yet. Those will be designed later.")
    w("")
    w("A character can belong to more than one faction (e.g. an Army Officer who is also Aristocracy")
    w("and Nationalist). The exact membership rules are decided with character generation (M1).")
    w("")
    for cat, title in FACTION_CATEGORIES:
        items = [f for f in factions if f["category"] == cat]
        w(f"### {title} ({len(items)})")
        w("| Faction | Id | Description |")
        w("|---|---|---|")
        for f in items:
            w(f"| **{cell(f['name'])}** | `{f['id']}` | {cell(f['description'])} |")
        w("")

    groups = load("groups")
    roles = {r["id"]: r["name"] for r in load("roles")}
    w(f"## 5. Groups ({len(groups)})")
    w("")
    w("A group is a body of people represented by **one named commander** (a full character with")
    w("traits and a dossier) and **background members** (names with a rank, no traits or attributes).")
    w("Defined in `data/groups.json`. `scope` says where the group is created: `home` = the player's")
    w("country, `superpower` = each superpower.")
    w("")
    w("| Group | Id | Scope | Commander (role, title) | Background members |")
    w("|---|---|---|---|---|")
    for g in groups:
        commander = f"{roles.get(g['commander_role'], g['commander_role'])}, titled {' / '.join(g['commander_titles'])}"
        members = f"{g['member_count'][0]}–{g['member_count'][1]}: {', '.join(g['member_titles'])}"
        w(f"| **{cell(g['name'])}** | `{g['id']}` | {g['scope']} | {cell(commander)} | {cell(members)} |")
    w("")

    opportunities = load("opportunities")
    w(f"## 6. Opportunities ({len(opportunities)})")
    w("")
    w("Leads that come to the service over time (GDD §8.0). Fields: `targets` (home / foreign / any),")
    w("`weight` (how often), `text` and `source` (with `{target}` and `{place}`), `places`, `observe`")
    w("(attributes the report covers), `quality` (higher = less noise), `reveal_traits` and")
    w("`reveal_chance` (secret traits it can uncover), `trigger_traits` (secrets that make the lead more")
    w("likely to come up about someone), `duration_days`, `expires_days`.")
    w("")
    w("| Opportunity | Targets | Mode | Observes / detects | Can reveal | Risk | Duration / expires | Cost (funds / man-hours a week / red tape) |")
    w("|---|---|---|---|---|---|---|---|")
    for o in opportunities:
        obs = ", ".join(attr_names[a] for a in o["observe"]) or ", ".join(o.get("trace", [])) or "—"
        rev = ", ".join(names[t] for t in o["reveal_traits"]) or "—"
        w(f"| **{cell(o['name'])}**<br>{cell(o['text'])} | {o['targets']} | {o.get('mode', 'investigate')} | {cell(obs)} | {cell(rev)} ({int(o['reveal_chance']*100)}%) | {int(o.get('risk', 0)*100)}% | {o['duration_days']} d / {o['expires_days']} d | {o['cost']['money']}k / {o['cost']['man_hours']} / {o['cost']['red_tape']} |")
    w("")

    cultures = load("cultures")
    w(f"## 7. Cultures ({len(cultures)})")
    w("")
    w("Cultures give countries and people their names (`data/cultures.json`). First names come from")
    w("lists; surnames are a root plus an ending (with a female form where the culture has one, e.g.")
    w("Sokolov / Sokolova); country and city names are a place root plus an ending. With the world map,")
    w("each continent gets a main and a second culture. A country's **bloc follows its culture**")
    w("(`bloc_weights`), and each superpower has a culture of its own bloc's group.")
    w("")
    w("| Culture | Group | Bloc leaning | Example first names | Surname parts | Country endings |")
    w("|---|---|---|---|---|---|")
    for c in cultures:
        lean = ", ".join(f"{k.replace('_', '-')} {int(v * 100)}%" for k, v in sorted(c["bloc_weights"].items(), key=lambda kv: -kv[1]))
        given = ", ".join(c["given_male"][:3] + c["given_female"][:2])
        surname = f"{', '.join(c['family_roots'][:3])}… + -{', -'.join(c['family_endings'][:4])}"
        w(f"| **{cell(c['name'])}** `{c['id']}` | {c['group']} | {cell(lean)} | {cell(given)} | {cell(surname)} | -{', -'.join(c['country_endings'])} |")
    w("")

    plans = load("actor_plans")
    traces = {t["id"]: t for t in load("traces")}
    w(f"## 8. Actor plans ({len(plans)})")
    w("")
    w("What actors do when they pursue their goals (GDD §2.2a). Hidden from the player, who only sees")
    w("the traces each step leaves (milestone C) and public news.")
    w("")
    for p in plans:
        w(f"### {p['name']} `{p['id']}`" + (" (treason)" if p.get("treason") else ""))
        w(p["description"])
        w("")
        w("| Step | Takes | Trace it leaves |")
        w("|---|---|---|")
        for st in p["steps"]:
            tr = traces.get(st.get("trace", ""), {})
            rep = " (repeats)" if st.get("repeat") else ""
            w(f"| {cell(st['name'])}{rep} | {st['days'][0]}–{st['days'][1]} days | {cell(tr.get('name', '—'))} |")
        w("")
    sus = load("suspicions")
    w("### Suspicions")
    w("What the service can come to suspect someone of, built from evidence (GDD §2.3a).")
    w("")
    w("| Suspicion | Id | Comes from plan |")
    w("|---|---|---|")
    for x in sus:
        w(f"| **{cell(x['name'])}** | `{x['id']}` | `{x['plan']}` |")
    w("")
    w("### Traces")
    w("| Trace | Meaning | Visibility | Points to |")
    w("|---|---|---|---|")
    for t in traces.values():
        w(f"| **{cell(t['name'])}** `{t['id']}` | {cell(t['description'])} | {t.get('visibility', 0)} | {t.get('suspicion', '') or '—'} |")
    w("")

    actions = load("actions")
    w(f"## 9. Orders ({len(actions)})")
    w("")
    w("What the Director can order (GDD §2.3b). Possible only where the service has grounds; the")
    w("outcome follows the hidden truth.")
    w("")
    w("| Order | On | Needs a suspicion of | Cost (funds / man-hours a week / red tape) | Takes |")
    w("|---|---|---|---|---|")
    for x in actions:
        c = x["cost"]
        need = ", ".join(x.get("requires_suspicion", [])) or "—"
        extra = f" (+{x['senior_extra_red_tape']} for senior people)" if x.get("senior_extra_red_tape") else ""
        w(f"| **{cell(x['name'])}**<br>{cell(x['description'])} | {x['target']} | {need} | {c['money']}k / {c['man_hours']} / {c['red_tape']}{extra} | {x['duration_days']} days |")
    w("")

    OUT.write_text("\n".join(out), encoding="utf-8")
    print(f"Wrote {OUT.relative_to(ROOT)}: {len(attributes)} attributes, {len(traits)} traits, {len(factions)} factions")


if __name__ == "__main__":
    main()
