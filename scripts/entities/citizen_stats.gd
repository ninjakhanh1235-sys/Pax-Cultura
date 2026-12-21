class_name CitizenStats
extends RefCounted

## Hidden 10-stat citizen model grouped by 3 pillars:
## - Physical / Tech (revealed & trained by School): strength, endurance, speed, intelligence
## - Magic (revealed & trained by Magic Academy): magic_aptitude, mana, spell_capacity
## - Faith (revealed & trained by Church / Temple): faith, charisma, resolve
## Supports 25% generational inheritance from two living parents and experience growth
## strictly capped at +25% above birth stats so genetics always matter.

const PILLAR_STATS: Dictionary = {
	"tech": ["strength", "endurance", "speed", "intelligence"],
	"magic": ["magic_aptitude", "mana", "spell_capacity"],
	"faith": ["faith", "charisma", "resolve"],
}

const ALL_STAT_KEYS: Array[String] = [
	"strength", "endurance", "speed", "intelligence",
	"magic_aptitude", "mana", "spell_capacity",
	"faith", "charisma", "resolve",
]

const SHORT_NAMES: Dictionary = {
	"strength": "STR",
	"endurance": "END",
	"speed": "SPD",
	"intelligence": "INT",
	"magic_aptitude": "MAG",
	"mana": "MP",
	"spell_capacity": "CAP",
	"faith": "FTH",
	"charisma": "CHA",
	"resolve": "RES",
}

const XP_CAP_MULTIPLIER: float = 1.25


static func roll_birth_stats(
	rng: RandomNumberGenerator,
	parent_a: Dictionary = {},
	parent_b: Dictionary = {},
	arcanum_bonus: float = 0.0,
	smog_penalty: float = 0.0,
	inheritance_weight: float = 0.25
) -> Dictionary:
	var inherit_w: float = clampf(inheritance_weight, 0.0, 0.65)
	var base_w: float = 1.0 - inherit_w
	var birth: Dictionary = {}
	for key in ALL_STAT_KEYS:
		var base_roll: float
		if key == "magic_aptitude":
			base_roll = pow(rng.randf(), 1.65) * 85.0
		elif key == "spell_capacity":
			# Stored on 0-100 scale; mapped to 1..3 slots via get_spell_slot_cap()
			base_roll = clampf((rng.randf() + rng.randf()) * 50.0, 15.0, 95.0)
		else:
			# Bell-like natural variance around 45-55
			base_roll = clampf((rng.randf() + rng.randf()) * 48.0 + 4.0, 10.0, 96.0)

		var val: float = base_roll
		var has_a: bool = parent_a.has(key)
		var has_b: bool = parent_b.has(key)
		if has_a and has_b:
			var p_avg: float = (float(parent_a[key]) + float(parent_b[key])) * 0.5
			val = p_avg * inherit_w + base_roll * base_w
		elif has_a:
			val = float(parent_a[key]) * inherit_w + base_roll * base_w

		if key == "magic_aptitude":
			if rng.randf() < ArcaneSpellGenerator.PRODIGY_CHANCE:
				val += ArcaneSpellGenerator.PRODIGY_BONUS
			val += arcanum_bonus - smog_penalty

		birth[key] = clampf(val, 5.0, 100.0)
	return birth


static func gain_stat_xp(live_stats: Dictionary, birth_stats: Dictionary, stat_key: String, amount: float, xp_cap_mult: float = XP_CAP_MULTIPLIER) -> float:
	if amount <= 0.0 or not live_stats.has(stat_key):
		return 0.0
	var cur: float = float(live_stats[stat_key])
	var birth_v: float = float(birth_stats.get(stat_key, cur))
	var cap_v: float = minf(100.0, birth_v * maxf(1.0, xp_cap_mult))
	if cur >= cap_v:
		return 0.0
	var next_v: float = minf(cap_v, cur + amount)
	live_stats[stat_key] = next_v
	return next_v - cur


static func get_spell_slot_cap(live_stats: Dictionary) -> int:
	var cap_stat: float = float(live_stats.get("spell_capacity", 50.0))
	if cap_stat >= 78.0:
		return 3
	return 2


static func to_grade(val: float) -> String:
	if val >= 85.0:
		return "S"
	if val >= 70.0:
		return "A"
	if val >= 52.0:
		return "B"
	if val >= 35.0:
		return "C"
	return "D"


static func format_pillar_summary(live_stats: Dictionary, pillar: String, exact_numbers: bool = false) -> String:
	var keys: Array = PILLAR_STATS.get(pillar, [])
	var parts: Array[String] = []
	for k_var in keys:
		var k: String = str(k_var)
		var v: float = float(live_stats.get(k, 50.0))
		var lbl: String = str(SHORT_NAMES.get(k, k.substr(0, 3).to_upper()))
		if k == "spell_capacity" and not exact_numbers:
			parts.append("%s:%d" % [lbl, get_spell_slot_cap(live_stats)])
		elif exact_numbers:
			parts.append("%s:%d" % [lbl, roundi(v)])
		else:
			parts.append("%s:%s" % [lbl, to_grade(v)])
	return " ".join(parts)
