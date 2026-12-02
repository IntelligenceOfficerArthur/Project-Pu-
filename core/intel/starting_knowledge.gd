class_name StartingKnowledge
extends RefCounted
## What the player's service knows on day one:
## - the Director knows themselves exactly, secret traits included;
## - home-country leaders and group commanders: a vague file on every attribute;
## - abroad: only easily observed (public) attributes.
## Public traits are always known; secret traits must be discovered.

const FILE_SD_MULTIPLIER := 1.5
const PUBLIC_OBSERVABILITY := 0.6


static func apply(session: GameSession, data: DataRegistry) -> void:
	var world := session.world
	var attributes := data.get_all("character_attributes")
	for c: Character in world.characters.values():
		var is_player := c.id == world.player_character_id
		for a in attributes:
			if not c.has_attribute(str(a["id"])):
				continue
			if is_player:
				session.knowledge.set_exact(c.id, a, c.get_attribute(str(a["id"])))
			elif c.country_id == world.home_country_id or float(a.get("observability", 0.0)) >= PUBLIC_OBSERVABILITY:
				var sd := OpportunitySystem.noise_sd(a) * FILE_SD_MULTIPLIER
				session.knowledge.observe(c.id, a, c.get_attribute(str(a["id"])) + session.rng.rand_normal(0.0, sd), sd)
		if is_player:
			for trait_id in c.trait_ids:
				session.knowledge.learn_trait(c.id, trait_id)
