extends "res://tests/test_case.gd"
## Consistency checks for character content: traits, attributes and factions.

const TRAIT_CATEGORIES := ["temperament", "character", "ability", "vice", "virtue", "background", "health"]
const FACTION_CATEGORIES := ["military", "security", "state", "elite", "society", "opposition", "underworld", "foreign"]

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


func test_trait_modifiers_use_known_attributes() -> void:
	for t in registry.get_all("traits"):
		for key in t.get("modifiers", {}):
			assert_false(registry.get_entry("character_attributes", key).is_empty(),
				"trait '%s' modifies unknown attribute '%s'" % [t["id"], key])


func test_trait_opposites_exist_and_are_mutual() -> void:
	for t in registry.get_all("traits"):
		for other_id in t.get("opposites", []):
			var other := registry.get_entry("traits", other_id)
			assert_false(other.is_empty(), "trait '%s' lists unknown opposite '%s'" % [t["id"], other_id])
			if not other.is_empty():
				assert_true(other.get("opposites", []).has(t["id"]),
					"'%s' lists '%s' as opposite but not the other way round" % [t["id"], other_id])


func test_trait_categories_are_known() -> void:
	for t in registry.get_all("traits"):
		assert_true(TRAIT_CATEGORIES.has(t.get("category")), "trait '%s' has unknown category" % t["id"])


func test_faction_categories_are_known() -> void:
	assert_true(registry.get_all("factions").size() > 0, "no factions")
	for f in registry.get_all("factions"):
		assert_true(FACTION_CATEGORIES.has(f.get("category")), "faction '%s' has unknown category" % f["id"])


func test_attribute_ranges_are_valid() -> void:
	for a in registry.get_all("character_attributes"):
		assert_true(int(a["min"]) < int(a["max"]), "attribute '%s' has min >= max" % a["id"])


func test_roles_reference_existing_factions() -> void:
	for r in registry.get_all("roles"):
		for f in r.get("factions", []) + r.get("secondary_factions", []):
			assert_false(registry.get_entry("factions", f).is_empty(), "role '%s' uses unknown faction '%s'" % [r["id"], f])


func test_regime_leader_factions_exist() -> void:
	for r in registry.get_all("regime_types"):
		for f in r.get("leader_factions", []):
			assert_false(registry.get_entry("factions", f).is_empty(), "regime '%s' uses unknown faction '%s'" % [r["id"], f])


func test_bloc_regime_weights_reference_regimes() -> void:
	for b in registry.get_all("blocs"):
		for regime_id in b.get("regime_weights", {}):
			assert_false(registry.get_entry("regime_types", regime_id).is_empty(), "bloc '%s' uses unknown regime '%s'" % [b["id"], regime_id])


func test_cultures_have_all_name_parts() -> void:
	for c in registry.get_all("cultures"):
		for key in ["given_male", "given_female", "family_roots", "family_endings", "place_roots", "country_endings", "city_endings"]:
			assert_true(c.has(key) and not c[key].is_empty(), "culture '%s' is missing %s" % [c["id"], key])
		assert_true(c.has("adjective_suffix"), "culture '%s' has no adjective_suffix" % c["id"])
		var weights: Dictionary = c.get("bloc_weights", {})
		for bloc_id in weights:
			assert_false(registry.get_entry("blocs", bloc_id).is_empty(), "culture '%s' weights unknown bloc '%s'" % [c["id"], bloc_id])


func test_groups_are_valid() -> void:
	for g in registry.get_all("groups"):
		assert_true(["home", "superpower"].has(g.get("scope")), "group '%s' has unknown scope" % g["id"])
		assert_false(registry.get_entry("roles", str(g.get("commander_role", ""))).is_empty(), "group '%s' has unknown commander role" % g["id"])
		assert_false(g.get("commander_titles", []).is_empty(), "group '%s' has no commander titles" % g["id"])
		var count: Array = g.get("member_count", [])
		assert_true(count.size() == 2 and int(count[0]) <= int(count[1]), "group '%s' has a bad member_count" % g["id"])


func test_regimes_have_leader_titles() -> void:
	for r in registry.get_all("regime_types"):
		var titles: Dictionary = r.get("leader_title", {})
		assert_true(titles.has("male") and titles.has("female"), "regime '%s' needs male and female leader titles" % r["id"])


func test_attributes_have_observability() -> void:
	for a in registry.get_all("character_attributes"):
		var o := float(a.get("observability", -1.0))
		assert_true(o >= 0.0 and o <= 1.0, "attribute '%s' needs observability between 0 and 1" % a["id"])


func test_traits_have_visibility() -> void:
	for t in registry.get_all("traits"):
		assert_true(["public", "secret"].has(t.get("visibility")), "trait '%s' needs visibility public or secret" % t["id"])


func test_opportunity_templates_are_valid() -> void:
	assert_true(registry.get_all("opportunities").size() > 0, "no opportunities")
	for o in registry.get_all("opportunities"):
		var id: String = o["id"]
		assert_true(["home", "foreign", "any"].has(o.get("targets")), "'%s' has unknown targets" % id)
		assert_true(str(o.get("text", "")).contains("{target}"), "'%s' text should mention {target}" % id)
		for a in o.get("observe", []):
			assert_false(registry.get_entry("character_attributes", a).is_empty(), "'%s' observes unknown attribute '%s'" % [id, a])
		for t in o.get("reveal_traits", []) + o.get("trigger_traits", []):
			var entry := registry.get_entry("traits", t)
			assert_false(entry.is_empty(), "'%s' uses unknown trait '%s'" % [id, t])
			assert_eq(entry.get("visibility"), "secret", "'%s' lists '%s', which is not secret" % [id, t])
		if str(o.get("text", "")).contains("{place}") or str(o.get("source", "")).contains("{place}"):
			assert_false(o.get("places", []).is_empty(), "'%s' uses {place} but has no places" % id)
		assert_true(int(o.get("duration_days", 0)) > 0 and int(o.get("expires_days", 0)) > 0, "'%s' needs durations" % id)


func test_agenda_priorities_are_valid() -> void:
	var roles := registry.get_all("roles").map(func(r: Dictionary) -> String: return r["id"])
	assert_true(registry.get_all("agenda_priorities").size() >= 2, "need at least two priorities")
	for p in registry.get_all("agenda_priorities"):
		for regime_id in p.get("regime_weights", {}):
			assert_false(registry.get_entry("regime_types", regime_id).is_empty(), "'%s': unknown regime %s" % [p["id"], regime_id])
		for trait_id in p.get("leader_trait_weights", {}):
			assert_false(registry.get_entry("traits", trait_id).is_empty(), "'%s': unknown trait %s" % [p["id"], trait_id])
		for o in p.get("objectives", []):
			assert_true(["report_on", "assess", "uncover_secret", "follow_signs"].has(o.get("type")), "'%s': unknown objective type" % p["id"])
			for role in o.get("roles", []):
				assert_true(roles.has(role), "'%s': unknown role %s" % [p["id"], role])
			if o.get("type") == "assess":
				assert_false(registry.get_entry("character_attributes", str(o.get("attribute"))).is_empty(), "'%s': bad attribute" % p["id"])
				assert_true(str(o.get("text")).contains("{target}"), "'%s': assess text needs {target}" % p["id"])


func test_opportunities_have_costs_and_regimes_have_red_tape() -> void:
	for o in registry.get_all("opportunities"):
		var cost: Dictionary = o.get("cost", {})
		assert_true(cost.has("money") and cost.has("man_hours") and cost.has("red_tape"), "'%s' needs a full cost" % o["id"])
	for r in registry.get_all("regime_types"):
		assert_true(float(r.get("red_tape_multiplier", 0.0)) > 0.0, "'%s' needs red_tape_multiplier" % r["id"])


func test_actor_plans_are_valid() -> void:
	for p in registry.get_all("actor_plans"):
		assert_false(p.get("steps", []).is_empty(), "'%s' has no steps" % p["id"])
		for s in p["steps"]:
			var days: Array = s.get("days", [])
			assert_true(days.size() == 2 and int(days[0]) <= int(days[1]) and int(days[0]) >= 1, "'%s' step '%s' needs days" % [p["id"], s["id"]])
			if s.has("trace"):
				assert_false(registry.get_entry("traces", s["trace"]).is_empty(), "'%s' uses unknown trace '%s'" % [p["id"], s["trace"]])


func test_sign_leads_are_valid() -> void:
	var modes := ["investigate", "confirm", "confirm_employer", "identify_members", "plan_stage"]
	for o in registry.get_all("opportunities"):
		assert_true(modes.has(str(o.get("mode", "investigate"))), "'%s' has unknown mode" % o["id"])
		assert_true(float(o.get("risk", -1.0)) >= 0.0, "'%s' needs a risk" % o["id"])
		for kind in o.get("trace", []):
			assert_false(registry.get_entry("traces", kind).is_empty(), "'%s' detects unknown trace '%s'" % [o["id"], kind])
		for fu in o.get("follow_ups", []):
			assert_false(registry.get_entry("opportunities", fu["template"]).is_empty(), "'%s' follows up with unknown '%s'" % [o["id"], fu["template"]])
	for t in registry.get_all("traces"):
		var sus := str(t.get("suspicion", ""))
		assert_true(sus == "" or not registry.get_entry("suspicions", sus).is_empty(), "trace '%s' has unknown suspicion" % t["id"])


func test_every_attribute_has_phrases() -> void:
	for a in registry.get_all("character_attributes"):
		var p := registry.get_entry("attribute_phrases", a["id"])
		assert_false(p.is_empty(), "attribute '%s' has no phrases" % a["id"])
		if not p.is_empty():
			assert_eq(p.get("bands", []).size(), Likelihood.BANDS.size(), "'%s' needs one phrase per band" % a["id"])


func test_actions_are_valid() -> void:
	for a in registry.get_all("actions"):
		assert_true(["person", "report"].has(a.get("target")), "'%s' has unknown target" % a["id"])
		for kind in a.get("requires_suspicion", []):
			assert_false(registry.get_entry("suspicions", kind).is_empty(), "'%s' needs unknown suspicion '%s'" % [a["id"], kind])
		var cost: Dictionary = a.get("cost", {})
		assert_true(cost.has("money") and cost.has("man_hours") and cost.has("red_tape"), "'%s' needs a full cost" % a["id"])
		assert_true(int(a.get("duration_days", 0)) > 0, "'%s' needs a duration" % a["id"])
