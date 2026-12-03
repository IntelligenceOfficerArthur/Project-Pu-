class_name Influence
## A person's influence, 0..100: one number for how much they matter in their
## country. It comes from their position (data/roles.json "influence"), what
## they have built up by acting (ActorState.influence), money, and command.


static func of(c: Character, data: DataRegistry, session: GameSession) -> int:
	if c == null:
		return 0
	var value := float(data.get_entry("roles", c.role).get("influence", 20))
	value += float(session.actors.influence.get(c.id, 0.0)) * 0.5
	if c.has_attribute("wealth"):
		value += (c.get_attribute("wealth") - 50) / 10.0
	for g: Group in session.world.groups.values():
		if g.commander_id == c.id:
			value += 10.0
			break
	if c.id == session.world.player_character_id and c.has_attribute("standing"):
		value += (c.get_attribute("standing") - 50) / 5.0
	if c.status != "active":
		value *= 0.4
	return clampi(roundi(value), 0, 100)
