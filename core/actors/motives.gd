class_name Motives
extends RefCounted
## How close a person is to treason. Deliberately a BIG LEAP (GDD section 2.2):
## ambition alone leads to legal intrigue; treason needs ambition, disloyalty,
## a deep grievance and the right traits all at once, and loyal, honest or
## cautious people strongly resist it.
##
## Scores are 0..100. Uses the TRUE attributes and traits: this is what the
## person really feels, not what the player's service believes.

## A coup plot can start only above these (and then only rarely).
const COUP_READINESS := 72.0
const COUP_GRIEVANCE := 65.0
const COUP_COURAGE := 45
## Joining someone else's plot is a smaller step, but still a big one.
const JOIN_READINESS := 58.0
## Accepting a foreign service's approach.
const ESPIONAGE_READINESS := 68.0

const COUP_TRAITS := {
	"treacherous": 15, "ruthless": 8, "opportunist": 5, "reckless": 5, "vengeful": 5, "arrogant": 3,
	"loyalist": -25, "honest": -10, "cautious": -10, "cowardly": -10, "content": -10,
	"devoted_spouse": -5, "pious": -5, "patient": -3,
}
const ESPIONAGE_TRAITS := {
	"greedy": 10, "gambler": 10, "treacherous": 15, "corrupt": 8, "addict": 8, "womanizer": 5,
	"opportunist": 5, "vain": 3,
	"loyalist": -30, "incorruptible": -35, "honest": -12, "idealist": -5, "paranoid": -5,
}
## Secrets a foreign service can use for blackmail.
const COERCIBLE_TRAITS := ["womanizer", "addict", "corrupt", "gambler"]
const COERCION_BONUS := 12.0


## 0 (fully loyal) .. 100 (hates the regime).
static func disloyalty(c: Character) -> float:
	return (100.0 - c.get_attribute("loyalty_to_regime")) / 2.0


## Where a person's grievance settles over time if nothing happens to them.
static func grievance_baseline(c: Character) -> float:
	var g := 0.4 * c.get_attribute("ambition") + 0.4 * disloyalty(c)
	g += 5.0 * int(c.has_trait("vengeful")) + 5.0 * int(c.has_trait("arrogant"))
	g -= 5.0 * int(c.has_trait("humble")) + 10.0 * int(c.has_trait("content"))
	return clampf(g, 0.0, 100.0)


static func coup_readiness(c: Character, grievance: float) -> float:
	var r := 0.3 * c.get_attribute("ambition") + 0.4 * disloyalty(c) + 0.3 * grievance
	return clampf(r + _trait_sum(c, COUP_TRAITS), 0.0, 100.0)


static func espionage_readiness(c: Character) -> float:
	var r := 0.45 * disloyalty(c) + 0.3 * c.get_attribute("bribe_susceptibility") \
			+ 0.25 * c.get_attribute("blackmail_vulnerability")
	r += _trait_sum(c, ESPIONAGE_TRAITS)
	if is_coercible(c):
		r += COERCION_BONUS
	return clampf(r, 0.0, 100.0)


static func is_coercible(c: Character) -> bool:
	for t in COERCIBLE_TRAITS:
		if c.has_trait(t):
			return true
	return false


## Can this person start a coup plot right now? All conditions must hold.
static func would_plot_coup(c: Character, grievance: float) -> bool:
	return coup_readiness(c, grievance) >= COUP_READINESS \
			and grievance >= COUP_GRIEVANCE \
			and c.get_attribute("courage") >= COUP_COURAGE


## Would this person report an approach (to join a plot, or from a foreign service)?
static func report_chance(c: Character) -> float:
	var p := 0.3
	if c.has_trait("loyalist") or c.has_trait("honest"):
		p = 0.7
	if c.has_trait("paranoid"):
		p += 0.1
	return clampf(p, 0.0, 0.95)


static func _trait_sum(c: Character, table: Dictionary) -> float:
	var total := 0.0
	for t in c.trait_ids:
		total += float(table.get(t, 0))
	return total
