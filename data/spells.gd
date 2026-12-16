class_name SpellCatalog
extends RefCounted

## Canonical Tier 1-3 Miracles and Arcane Rituals catalog for Pax Cultura Phase 5.

const SPELLS: Dictionary = {
	"fertility_blessing": {
		"name": "Fertility Blessing",
		"short_name": "Bless",
		"requires_unlock": "fertility_blessing",
		"currency": "devotion",
		"cost": 25,
		"cooldown": 18.0,
		"targeted": false,
		"radius": 0.0,
		"color": Color("6da34d"),
		"summary": "Sprout berries & trees, +25 Food, heal citizens",
	},
	"sanctuary_ward": {
		"name": "Sanctuary Ward",
		"short_name": "Sanctuary",
		"requires_unlock": "sanctuary",
		"currency": "devotion",
		"cost": 30,
		"cooldown": 20.0,
		"targeted": true,
		"radius": 68.0,
		"color": Color("4fd1b5"),
		"summary": "Heal allies +55 HP, repel foes & leave 8s heal field",
	},
	"meteor_strike": {
		"name": "Meteor Strike",
		"short_name": "Meteor",
		"requires_unlock": "astral_mastery",
		"currency": "mana",
		"cost": 45,
		"cooldown": 26.0,
		"targeted": true,
		"radius": 56.0,
		"color": Color("f07c38"),
		"summary": "95 AoE fire dmg & 120 siege dmg crater strike",
	},
	"mass_blink": {
		"name": "Mass Blink",
		"short_name": "Blink",
		"requires_unlock": "astral_mastery",
		"currency": "mana",
		"cost": 30,
		"cooldown": 18.0,
		"targeted": true,
		"radius": 40.0,
		"color": Color("e68cf7"),
		"summary": "Teleport selected squad to target location",
	},
	"divine_smite": {
		"name": "Divine Smite",
		"short_name": "Smite",
		"requires_unlock": "divine_avatar",
		"currency": "devotion",
		"cost": 40,
		"cooldown": 22.0,
		"targeted": true,
		"radius": 44.0,
		"color": Color("ffdf73"),
		"summary": "110 radiant dmg to foes & +45 HP to allies",
	},
	"radiant_avatar": {
		"name": "Radiant Avatar",
		"short_name": "Avatar",
		"requires_unlock": "divine_avatar",
		"currency": "devotion",
		"cost": 55,
		"cooldown": 38.0,
		"targeted": true,
		"radius": 28.0,
		"color": Color("ffdf73"),
		"summary": "Summon a 420 HP Radiant Avatar champion",
	},
}

const SPELL_ORDER: Array[String] = [
	"fertility_blessing",
	"sanctuary_ward",
	"meteor_strike",
	"mass_blink",
	"divine_smite",
	"radiant_avatar",
]


static func get_def(spell_id: String) -> Dictionary:
	return SPELLS.get(spell_id, {})


static func has_spell(spell_id: String) -> bool:
	return SPELLS.has(spell_id)


static func get_all_ids() -> Array[String]:
	return SPELL_ORDER
