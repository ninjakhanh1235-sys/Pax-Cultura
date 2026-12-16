class_name PathAlignment
extends RefCounted

## Evaluates a civilization's Tech / Faith / Magic Path Alignment triangle:
## - Purity bonuses at >= 70% in one path (Rationalist, Theocracy, Arcanum)
## - Mixing side effects (Arcane Smog, Secularization, Heresy, Identity Crisis)
## - Emergent hybrid synergies (Magitek, Crusader Order, Mystic Theocracy)

const PURITY_THRESHOLD: float = 0.70
const MIN_INVESTMENT_FOR_PURITY: float = 30.0
const MIX_THRESHOLD: float = 0.15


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

	# 1. Purity bonus (>= 70% in one path once civ has meaningful investment)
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
	var production_mult: float = 1.0
	var wild_surge_immune: bool = false
	var miracle_cost_mult: float = 1.0
	var fp_income_mult: float = 1.0
	var birth_affinity_bonus: float = 0.0
	var experiment_chance_mult: float = 1.0
	var spell_stability_bonus: int = 0

	match purity:
		"rationalist":
			tech_cost_mult = 0.80
			production_mult = 1.15
			wild_surge_immune = true
		"theocracy":
			miracle_cost_mult = 0.75
			fp_income_mult = 1.30
		"arcanum":
			birth_affinity_bonus = 15.0
			experiment_chance_mult = 2.0
			spell_stability_bonus = 20

	# 3. Mixing side effects
	var side_effects: Array[String] = []
	var uses_tech: bool = t_val >= 15.0 and tech_ratio >= MIX_THRESHOLD
	var uses_faith: bool = has_faith_presence or (f_val >= 15.0 and faith_ratio >= MIX_THRESHOLD)
	var uses_magic: bool = has_magic_presence or (m_val >= 15.0 and magic_ratio >= MIX_THRESHOLD)

	# Arcane Smog: Industrial era (index >= 3) + Magic presence
	var arcane_smog: bool = era_idx >= 3 and uses_magic
	if arcane_smog:
		side_effects.append("arcane_smog")

	# Secularization: each era past Medieval (index > 2) cuts FP income by 10%
	var secularization_penalty: float = 0.0
	if era_idx > 2 and uses_faith:
		secularization_penalty = float(era_idx - 2) * 0.10
		fp_income_mult = maxf(0.25, fp_income_mult - secularization_penalty)
		side_effects.append("secularization")

	# Heresy: Faith + Magic active together
	var heresy_active: bool = uses_faith and uses_magic
	if heresy_active:
		side_effects.append("heresy")

	# Identity Crisis: all three paths meaningfully active simultaneously
	var identity_crisis: bool = total >= MIN_INVESTMENT_FOR_PURITY \
		and tech_ratio >= MIX_THRESHOLD \
		and faith_ratio >= MIX_THRESHOLD \
		and magic_ratio >= MIX_THRESHOLD
	if identity_crisis:
		purity = ""
		side_effects.append("identity_crisis")

	# 4. Emergent Hybrid Synergies (rewarding deliberate mixing)
	var synergies: Array[String] = []
	if uses_tech and uses_magic and era_idx >= 1:
		synergies.append("magitek")
	if uses_tech and uses_faith and era_idx == 2:
		synergies.append("crusader_order")
	if uses_faith and uses_magic:
		synergies.append("mystic_theocracy")
		spell_stability_bonus += 10

	return {
		"tech_ratio": tech_ratio,
		"faith_ratio": faith_ratio,
		"magic_ratio": magic_ratio,
		"total_investment": total,
		"purity": purity,
		"side_effects": side_effects,
		"synergies": synergies,
		"arcane_smog": arcane_smog,
		"secularization_penalty": secularization_penalty,
		"heresy_active": heresy_active,
		"identity_crisis": identity_crisis,
		"tech_cost_mult": tech_cost_mult,
		"production_mult": production_mult,
		"wild_surge_immune": wild_surge_immune,
		"miracle_cost_mult": miracle_cost_mult,
		"fp_income_mult": fp_income_mult,
		"birth_affinity_bonus": birth_affinity_bonus,
		"experiment_chance_mult": experiment_chance_mult,
		"spell_stability_bonus": spell_stability_bonus,
	}
