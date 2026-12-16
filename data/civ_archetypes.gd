class_name CivArchetypes
extends RefCounted

## Player and Rival civilization presets (banner colors, archetypes, and traits).

const PLAYER_PRESET: Dictionary = {
	"id": "player",
	"name": "Pax Settlement",
	"color": Color("257ec4"),
	"archetype": "balanced",
}

const RIVAL_PRESETS: Array[Dictionary] = [
	{
		"id": "civ_crimson",
		"name": "Crimson Vanguard",
		"color": Color("d13b40"),
		"archetype": "warmonger",
	},
	{
		"id": "civ_amber",
		"name": "Golden Hearth",
		"color": Color("d4a237"),
		"archetype": "harmonist",
	},
	{
		"id": "civ_violet",
		"name": "Astral Conclave",
		"color": Color("b85cd6"),
		"archetype": "archmage",
	},
]
