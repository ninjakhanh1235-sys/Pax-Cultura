class_name PathAlignment
extends RefCounted

## Evaluates a civilization's Tech / Faith / Magic Pillar Mixing & Synthesis triangle.
## Encourages blending Tech, Magic, and Faith together via emergent multi-pillar
## synergies and 3-pillar Pax Harmony rather than punishing players for mixing.

const PURITY_THRESHOLD: float = 0.72
const MIN_INVESTMENT_FOR_PURITY: float = 40.0
const MIX_THRESHOLD: float = 0.14
const MIN_PILLAR_FOR_MIX: float = 12.0


static func evaluate(
	investments: Dictionary,
	current_era: String,
	has_magic_presence: bool = false,
	has_faith_presence: bool = false
) -> Dictionary:
	var t_val: float = maxf(0.0, float(investments.get("tech", 0.0)))
	var f_val: float = maxf(0.0, float(investments.get("faith", 0.0)))
	var m_val: float = maxf(0.0, float(investments.get("magic", 0.0)))
	var total: float = t_val + f_val + m_val

	var tech_ratio: float = 1.0 / 3.0
	var faith_ratio: float = 1.0 / 3.0
	var magic_ratio: float = 1.0 / 3.0
	if total > 0.001:
		tech_ratio = t_val / total
		faith_ratio = f_val / total
		magic_ratio = m_val / total

	var era_idx: int = EraCatalog.get_era_index(current_era)

	# 1. Optional specialist focus (>= 72% in one pillar)
	var purity: String = ""
	if total >= MIN_INVESTMENT_FOR_PURITY:
		if tech_ratio >= PURITY_THRESHOLD:
			purity = "rationalist"
		elif faith_ratio >= PURITY_THRESHOLD:
			purity = "theocracy"
		elif magic_ratio >= PURITY_THRESHOLD:
			purity = "arcanum"

	# 2. Numeric modifiers starting from neutral defaults
	var tech_cost_mult: float = 1.0
	var research_speed_mult: float = 1.0
	var eureka_chance_mult: float = 1.0
	var production_mult: float = 1.0
	var wild_surge_immune: bool = false
	var miracle_cost_mult: float = 1.0
	var fp_income_mult: float = 1.0
	var birth_affinity_bonus: float = 0.0
	var experiment_chance_mult: float = 1.0
	var spell_stability_bonus: int = 0

	match purity:
		"rationalist":
			tech_cost_mult = 0.90
			research_speed_mult = 1.12
			production_mult = 1.10
			wild_surge_immune = true
		"theocracy":
			miracle_cost_mult = 0.85
			fp_income_mult = 1.18
		"arcanum":
			birth_affinity_bonus = 10.0
			experiment_chance_mult = 1.5
			spell_stability_bonus = 15

	# 3. Pillar Mixing Synergies — actively reward blending Tech, Magic, and Faith!
	var uses_tech: bool = t_val >= MIN_PILLAR_FOR_MIX and tech_ratio >= MIX_THRESHOLD
	var uses_faith: bool = has_faith_presence or (f_val >= MIN_PILLAR_FOR_MIX and faith_ratio >= MIX_THRESHOLD)
	var uses_magic: bool = has_magic_presence or (m_val >= MIN_PILLAR_FOR_MIX and magic_ratio >= MIX_THRESHOLD)

	var synergies: Array[String] = []
	if uses_tech and uses_magic:
		synergies.append("magitek")
		research_speed_mult += 0.14
		eureka_chance_mult += 0.15
		spell_stability_bonus += 10
		experiment_chance_mult += 0.20

	if uses_tech and uses_faith:
		synergies.append("crusader_order")
		production_mult += 0.12
		research_speed_mult += 0.10
		fp_income_mult += 0.08

	if uses_faith and uses_magic:
		synergies.append("mystic_theocracy")
		fp_income_mult += 0.12
		spell_stability_bonus += 12
		birth_affinity_bonus += 8.0

	# 3-Pillar Harmony ("Pax Cultura"): blending all three pillars unlocks the deepest synergy!
	var pax_harmony: bool = uses_tech and uses_faith and uses_magic and total >= MIN_INVESTMENT_FOR_PURITY
	if pax_harmony:
		synergies.append("pax_harmony")
		research_speed_mult += 0.15
		eureka_chance_mult += 0.18
		production_mult += 0.10
		fp_income_mult += 0.10
		miracle_cost_mult = maxf(0.75, miracle_cost_mult - 0.10)
		spell_stability_bonus += 10

	return {
		"tech_ratio": tech_ratio,
		"faith_ratio": faith_ratio,
		"magic_ratio": magic_ratio,
		"total_investment": total,
		"purity": purity,
		"side_effects": [],
		"synergies": synergies,
		"pax_harmony": pax_harmony,
		"arcane_smog": false,
		"secularization_penalty": 0.0,
		"heresy_active": false,
		"identity_crisis": false,
		"tech_cost_mult": tech_cost_mult,
		"research_speed_mult": research_speed_mult,
		"eureka_chance_mult": eureka_chance_mult,
		"production_mult": production_mult,
		"wild_surge_immune": wild_surge_immune,
		"miracle_cost_mult": miracle_cost_mult,
		"fp_income_mult": fp_income_mult,
		"birth_affinity_bonus": birth_affinity_bonus,
		"experiment_chance_mult": experiment_chance_mult,
		"spell_stability_bonus": spell_stability_bonus,
		"era_idx": era_idx,
	}
