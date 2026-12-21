class_name PixelAtlasFactory
extends RefCounted

## Generates crisp 16x16 / 32x32 procedural pixel-art atlases, unit roles, and buildings
## locked to the pax_cultura_32 palette, while automatically loading drop-in AI-pixelized
## overrides from res://assets/sprites/ whenever present.

const C_OUTLINE := Color("141013")
const C_DEEP_WATER := Color("1b2632")
const C_WATER := Color("284b63")
const C_SHALLOW := Color("3c7899")
const C_FOAM := Color("6bb8c9")
const C_SAND := Color("e8d29c")
const C_SAND_DARK := Color("c9a56a")
const C_WOOD := Color("8a5a3b")
const C_WOOD_DARK := Color("523324")
const C_GRASS_HI := Color("a3c95b")
const C_GRASS := Color("6da34d")
const C_FOREST := Color("3e7343")
const C_FOREST_DARK := Color("234734")
const C_STONE_HI := Color("c2c7cc")
const C_STONE := Color("8b939c")
const C_STONE_DARK := Color("576069")
const C_ROCK_DEEP := Color("383f47")
const C_SKIN := Color("f5d0b5")
const C_SKIN_SHADE := Color("d49a78")
const C_IVORY := Color("f2efe9")
const C_BERRY := Color("d13b40")
const C_FIRE := Color("f07c38")
const C_WHEAT := Color("f7c948")
const C_GOLD_HI := Color("ffdf73")
const C_GOLD := Color("d4a237")
const C_ARCANE_DARK := Color("7a3ba3")
const C_ARCANE := Color("b85cd6")
const C_ARCANE_HI := Color("e68cf7")
const C_TEAL := Color("4fd1b5")


static func load_or_make_texture(override_res_path: String, fallback_img: Image) -> Texture2D:
	if not override_res_path.is_empty():
		if ResourceLoader.exists(override_res_path):
			var loaded := ResourceLoader.load(override_res_path)
			if loaded is Texture2D:
				return loaded
		var abs_path: String = ProjectSettings.globalize_path(override_res_path)
		if FileAccess.file_exists(abs_path):
			var img := Image.new()
			if img.load(abs_path) == OK:
				return ImageTexture.create_from_image(img)
	return ImageTexture.create_from_image(fallback_img)


static func build_terrain_tileset() -> TileSet:
	var atlas_img := Image.create(128, 16, false, Image.FORMAT_RGBA8)
	_paint_deep_water(atlas_img, 0)
	_paint_shallow_water(atlas_img, 16)
	_paint_sand(atlas_img, 32)
	_paint_grass(atlas_img, 48)
	_paint_fertile(atlas_img, 64)
	_paint_mountain(atlas_img, 80)
	_paint_high_ground(atlas_img, 96)
	_paint_mud(atlas_img, 112)

	var tex: Texture2D = load_or_make_texture("res://assets/sprites/terrain/terrain_atlas.png", atlas_img)
	return _make_strip_tileset(tex, 8, Vector2i(16, 16))


static func build_resource_tileset() -> TileSet:
	var atlas_img := Image.create(112, 16, false, Image.FORMAT_RGBA8)
	atlas_img.fill(Color(0, 0, 0, 0))
	_paint_tree(atlas_img, 0)
	_paint_berry_bush(atlas_img, 16)
	_paint_stone_outcrop(atlas_img, 32)
	_paint_iron_vein(atlas_img, 48)
	_paint_leyline_crystal(atlas_img, 64)
	_paint_sacred_grove(atlas_img, 80)
	_paint_oil_seep(atlas_img, 96)

	var tex: Texture2D = load_or_make_texture("res://assets/sprites/resources/resource_atlas.png", atlas_img)
	return _make_strip_tileset(tex, 7, Vector2i(16, 16))


static func build_all_unit_textures() -> Dictionary:
	return {
		"worker": build_citizen_textures(),
		"scout": _build_scout_textures(),
		"clubman": _build_clubman_textures(),
		"slingshotter": _build_slingshotter_textures(),
		"wood_shield": _build_wood_shield_textures(),
		"torchbearer": _build_era_unit_textures("torchbearer"),
		"shaman": _build_era_unit_textures("shaman"),
		"dog": _build_era_unit_textures("dog"),
		"horseman": _build_era_unit_textures("horseman"),
		"chariot": _build_era_unit_textures("chariot"),
		"wagon": _build_era_unit_textures("wagon"),
		"spearman": _build_era_unit_textures("spearman"),
		"hunter": _build_era_unit_textures("hunter"),
		"soldier": _build_soldier_textures(),
		"swordsman": _build_swordsman_textures(),
		"archer": _build_archer_textures(),
		"knight": _build_era_unit_textures("knight"),
		"crossbowman": _build_era_unit_textures("crossbowman"),
		"catapult": _build_era_unit_textures("catapult"),
		"musketeer": _build_era_unit_textures("musketeer"),
		"cannon": _build_era_unit_textures("cannon"),
		"rifleman": _build_era_unit_textures("rifleman"),
		"tank": _build_era_unit_textures("tank"),
		"plasma_trooper": _build_era_unit_textures("plasma_trooper"),
		"mech": _build_era_unit_textures("mech"),
		"pyromancer": _build_pyromancer_textures(),
		"stone_golem": _build_stone_golem_textures(),
		"priest": _build_priest_textures(),
		"templar": _build_templar_textures(),
		"radiant_avatar": _build_radiant_avatar_textures(),
	}


static func build_all_building_textures() -> Dictionary:
	return {
		"town_hall": build_town_hall_textures(),
		"house": _build_house_textures(),
		"shed_house": _build_shed_house_textures(),
		"farm": _build_farm_textures(),
		"pasture": _build_era_building_textures("pasture"),
		"paved_road": _build_era_building_textures("paved_road"),
		"lumber_camp": _build_lumber_camp_textures(),
		"palisade": _build_era_building_textures("palisade"),
		"training_grounds": _build_era_building_textures("training_grounds"),
		"watchtower": _build_watchtower_textures(),
		"barracks": _build_barracks_textures(),
		"library": _build_library_textures(),
		"school": _build_era_building_textures("school"),
		"church": _build_era_building_textures("church"),
		"arcane_obelisk": _build_obelisk_textures(),
		"magic_school": _build_era_building_textures("magic_school"),
		"wayshrine": _build_wayshrine_textures(),
		"temple": _build_era_building_textures("temple"),
		"cathedral": _build_era_building_textures("cathedral"),
		"grand_basilica": _build_era_building_textures("grand_basilica"),
		"stone_wall": _build_stone_wall_textures(),
		"forge": _build_forge_textures(),
		"castle_keep": _build_era_building_textures("castle_keep"),
		"factory": _build_era_building_textures("factory"),
		"rail_depot": _build_era_building_textures("rail_depot"),
		"power_plant": _build_era_building_textures("power_plant"),
		"hospital": _build_era_building_textures("hospital"),
		"fusion_core": _build_era_building_textures("fusion_core"),
		"mech_bay": _build_era_building_textures("mech_bay"),
	}


static func build_ui_icon_textures() -> Dictionary:
	return {
		"gold": _make_ui_icon("gold"),
		"food": _make_ui_icon("food"),
		"wood": _make_ui_icon("wood"),
		"stone": _make_ui_icon("stone"),
		"ore": _make_ui_icon("ore"),
		"oil": _make_ui_icon("oil"),
		"knowledge": _make_ui_icon("knowledge"),
		"faith": _make_ui_icon("faith"),
		"pop": _make_ui_icon("pop"),
		"rivals": _make_ui_icon("rivals"),
	}


static func _make_ui_icon(icon_id: String) -> Texture2D:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match icon_id:
		"gold":
			# Stacked gold coins with bright glint
			_fill_rect(img, 4, 4, 8, 8, C_GOLD)
			_fill_rect(img, 5, 3, 6, 10, C_GOLD)
			_fill_rect(img, 5, 5, 6, 6, C_GOLD_HI)
			_fill_rect(img, 7, 6, 2, 4, C_GOLD)
			img.set_pixel(6, 5, C_IVORY)
		"oil":
			# Dark oil droplet with sheen
			_fill_rect(img, 5, 7, 6, 6, C_ROCK_DEEP)
			_fill_rect(img, 6, 5, 4, 8, C_OUTLINE)
			_fill_rect(img, 7, 3, 2, 3, C_ROCK_DEEP)
			img.set_pixel(6, 8, C_STONE)
			img.set_pixel(6, 9, C_STONE)
		"food":
			# Red apple / berry cluster with green leaf
			_fill_rect(img, 4, 5, 8, 8, C_BERRY)
			_fill_rect(img, 5, 4, 6, 9, C_BERRY)
			_fill_rect(img, 5, 6, 2, 2, C_FIRE)
			_fill_rect(img, 7, 2, 2, 3, C_WOOD_DARK)
			_fill_rect(img, 9, 2, 3, 2, C_GRASS_HI)
		"wood":
			# Stacked timber logs
			_fill_rect(img, 2, 9, 12, 4, C_WOOD)
			_fill_rect(img, 2, 11, 12, 2, C_WOOD_DARK)
			_fill_rect(img, 4, 5, 10, 4, C_WOOD)
			_fill_rect(img, 11, 5, 3, 4, C_SAND_DARK)
			_fill_rect(img, 11, 9, 3, 4, C_SAND)
		"stone":
			# Cut stone block
			_fill_rect(img, 3, 5, 10, 8, C_STONE)
			_fill_rect(img, 4, 4, 8, 3, C_STONE_HI)
			_fill_rect(img, 4, 11, 9, 2, C_STONE_DARK)
			_fill_rect(img, 9, 7, 4, 5, C_STONE_DARK)
		"ore":
			# Iron ore nugget with metallic glints
			_fill_rect(img, 3, 6, 10, 7, C_ROCK_DEEP)
			_fill_rect(img, 4, 5, 8, 6, C_STONE_DARK)
			_fill_rect(img, 5, 6, 3, 2, C_STONE_HI)
			_fill_rect(img, 9, 8, 3, 2, C_IVORY)
			img.set_pixel(7, 10, C_SKIN_SHADE)
		"knowledge":
			# Open scholar's book with glowing cyan pages
			_fill_rect(img, 2, 4, 12, 9, C_WOOD_DARK)
			_fill_rect(img, 3, 5, 4, 7, C_IVORY)
			_fill_rect(img, 9, 5, 4, 7, C_IVORY)
			_fill_rect(img, 7, 5, 2, 7, C_SHALLOW)
			_fill_rect(img, 4, 7, 2, 1, C_FOAM)
			_fill_rect(img, 10, 7, 2, 1, C_FOAM)
			_fill_rect(img, 4, 9, 2, 1, C_FOAM)
		"faith":
			# Golden radiant sunburst / halo
			_fill_rect(img, 6, 6, 4, 4, C_GOLD_HI)
			_fill_rect(img, 7, 2, 2, 3, C_GOLD)
			_fill_rect(img, 7, 11, 2, 3, C_GOLD)
			_fill_rect(img, 2, 7, 3, 2, C_GOLD)
			_fill_rect(img, 11, 7, 3, 2, C_GOLD)
			img.set_pixel(4, 4, C_GOLD_HI)
			img.set_pixel(11, 4, C_GOLD_HI)
			img.set_pixel(4, 11, C_GOLD_HI)
			img.set_pixel(11, 11, C_GOLD_HI)
		"pop":
			# Citizen bust icon
			_fill_rect(img, 6, 3, 4, 4, C_SKIN)
			_fill_rect(img, 6, 2, 4, 1, C_WOOD_DARK)
			_fill_rect(img, 4, 8, 8, 5, C_GRASS)
			_fill_rect(img, 5, 8, 6, 2, C_GRASS_HI)
		"rivals":
			# Crossed crimson swords / banner
			for i in range(9):
				img.set_pixel(3 + i, 3 + i, C_STONE_HI)
				img.set_pixel(11 - i, 3 + i, C_STONE_HI)
			_fill_rect(img, 3, 10, 3, 3, C_BERRY)
			_fill_rect(img, 10, 10, 3, 3, C_BERRY)
	_apply_1px_outline(img, C_OUTLINE)
	return load_or_make_texture("res://assets/sprites/ui/icon_%s.png" % icon_id, img)


static func build_citizen_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	_fill_rect(base, 6, 3, 4, 1, C_WOOD_DARK)
	_fill_rect(base, 6, 4, 4, 3, C_SKIN)
	base.set_pixel(6, 5, C_OUTLINE)
	base.set_pixel(9, 5, C_OUTLINE)
	base.set_pixel(9, 6, C_SKIN_SHADE)

	_fill_rect(base, 5, 7, 6, 5, Color(0.84, 0.84, 0.84, 1.0))
	_fill_rect(base, 5, 10, 6, 2, Color(0.65, 0.65, 0.65, 1.0))
	_fill_rect(base, 9, 7, 2, 5, Color(0.62, 0.62, 0.62, 1.0))
	_fill_rect(mask, 5, 7, 6, 5, Color(1, 1, 1, 1))

	base.set_pixel(4, 9, C_SKIN)
	base.set_pixel(11, 9, C_SKIN_SHADE)
	_fill_rect(base, 6, 12, 2, 2, C_WOOD_DARK)
	_fill_rect(base, 8, 12, 2, 2, C_WOOD_DARK)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("entities/citizen", base, mask)


static func _build_soldier_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Iron helmet + plume
	_fill_rect(base, 7, 1, 2, 2, Color(0.9, 0.9, 0.9, 1.0))
	_fill_rect(mask, 7, 1, 2, 2, Color(1, 1, 1, 1))
	_fill_rect(base, 5, 3, 6, 2, C_STONE_HI)
	_fill_rect(base, 6, 5, 4, 2, C_SKIN)
	base.set_pixel(6, 5, C_OUTLINE)
	base.set_pixel(9, 5, C_OUTLINE)

	# Armored surcoat (faction tinted)
	_fill_rect(base, 5, 7, 6, 5, Color(0.82, 0.82, 0.82, 1.0))
	_fill_rect(base, 9, 7, 2, 5, Color(0.58, 0.58, 0.58, 1.0))
	_fill_rect(mask, 5, 7, 6, 5, Color(1, 1, 1, 1))
	_fill_rect(base, 5, 9, 6, 1, C_STONE_DARK) # Belt

	# Hands (weapon & shield rendered on separate layers)
	base.set_pixel(4, 9, C_SKIN)
	base.set_pixel(11, 9, C_SKIN_SHADE)

	# Iron greaves
	_fill_rect(base, 6, 12, 2, 2, C_ROCK_DEEP)
	_fill_rect(base, 8, 12, 2, 2, C_ROCK_DEEP)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("entities/soldier", base, mask, "sword", "swing", "iron_shield")


static func _build_archer_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Faction ranger hood
	_fill_rect(base, 5, 2, 6, 3, Color(0.85, 0.85, 0.85, 1.0))
	_fill_rect(mask, 5, 2, 6, 3, Color(1, 1, 1, 1))
	_fill_rect(base, 6, 5, 4, 2, C_SKIN)
	base.set_pixel(6, 5, C_OUTLINE)
	base.set_pixel(9, 5, C_OUTLINE)

	# Cloak & tunic
	_fill_rect(base, 5, 7, 6, 5, Color(0.78, 0.78, 0.78, 1.0))
	_fill_rect(mask, 5, 7, 6, 5, Color(1, 1, 1, 1))
	_fill_rect(base, 6, 8, 4, 2, C_WOOD) # Leather quiver strap

	# Hands (bow rendered on separate weapon layer)
	base.set_pixel(4, 9, C_SKIN)
	base.set_pixel(11, 9, C_SKIN_SHADE)

	# Boots
	_fill_rect(base, 6, 12, 2, 2, C_WOOD_DARK)
	_fill_rect(base, 8, 12, 2, 2, C_WOOD_DARK)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("entities/archer", base, mask, "bow", "ranged")


static func _build_swordsman_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Full plate visor helm + tall faction crest
	_fill_rect(base, 6, 1, 4, 2, Color(0.92, 0.92, 0.92, 1.0))
	_fill_rect(mask, 6, 1, 4, 2, Color(1, 1, 1, 1))
	_fill_rect(base, 5, 3, 6, 4, C_STONE_HI)
	_fill_rect(base, 6, 5, 4, 1, C_OUTLINE) # Visor slit

	# Steel cuirass + faction tabard
	_fill_rect(base, 5, 7, 6, 5, C_STONE)
	_fill_rect(base, 6, 7, 4, 5, Color(0.86, 0.86, 0.86, 1.0))
	_fill_rect(mask, 6, 7, 4, 5, Color(1, 1, 1, 1))

	# Armored gauntlets (greatsword & tower shield rendered on separate layers)
	base.set_pixel(4, 9, C_STONE_HI)
	base.set_pixel(11, 9, C_STONE)

	_fill_rect(base, 6, 12, 2, 2, C_STONE_DARK)
	_fill_rect(base, 8, 12, 2, 2, C_STONE_DARK)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("entities/swordsman", base, mask, "greatsword", "swing", "tower_shield")


static func _build_pyromancer_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Pointed arcane hat (faction tinted)
	_fill_rect(base, 7, 1, 2, 2, Color(0.88, 0.88, 0.88, 1.0))
	_fill_rect(base, 6, 3, 4, 1, Color(0.82, 0.82, 0.82, 1.0))
	_fill_rect(base, 4, 4, 8, 1, Color(0.75, 0.75, 0.75, 1.0))
	_fill_rect(mask, 7, 1, 2, 2, Color(1, 1, 1, 1))
	_fill_rect(mask, 6, 3, 4, 1, Color(1, 1, 1, 1))
	_fill_rect(mask, 4, 4, 8, 1, Color(1, 1, 1, 1))

	# Face & glowing eyes
	_fill_rect(base, 6, 5, 4, 2, C_SKIN)
	base.set_pixel(6, 5, C_FIRE)
	base.set_pixel(9, 5, C_FIRE)

	# Flowing arcane robe
	_fill_rect(base, 5, 7, 6, 7, Color(0.84, 0.84, 0.84, 1.0))
	_fill_rect(mask, 5, 7, 6, 7, Color(1, 1, 1, 1))
	_fill_rect(base, 7, 8, 2, 5, C_FIRE)

	# Hands (flame staff rendered on separate weapon layer)
	base.set_pixel(4, 9, C_SKIN)
	base.set_pixel(11, 9, C_SKIN_SHADE)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("entities/pyromancer", base, mask, "flame_staff", "staff")


static func _build_stone_golem_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Chunky stone head & massive shoulders
	_fill_rect(base, 5, 2, 6, 4, C_STONE)
	_fill_rect(base, 6, 4, 1, 1, C_ARCANE_HI)
	_fill_rect(base, 9, 4, 1, 1, C_ARCANE_HI)

	# Broad torso with glowing arcane rune core
	_fill_rect(base, 3, 6, 10, 6, C_STONE)
	_fill_rect(base, 3, 10, 10, 2, C_STONE_DARK)
	_fill_rect(base, 7, 7, 2, 3, C_ARCANE_HI)
	base.set_pixel(7, 8, C_IVORY)

	# Faction rune shoulder pads
	_fill_rect(base, 2, 6, 2, 3, Color(0.86, 0.86, 0.86, 1.0))
	_fill_rect(base, 12, 6, 2, 3, Color(0.86, 0.86, 0.86, 1.0))
	_fill_rect(mask, 2, 6, 2, 3, Color(1, 1, 1, 1))
	_fill_rect(mask, 12, 6, 2, 3, Color(1, 1, 1, 1))

	# Heavy stone fists & legs
	_fill_rect(base, 2, 9, 2, 4, C_STONE_DARK)
	_fill_rect(base, 12, 9, 2, 4, C_STONE_DARK)
	_fill_rect(base, 4, 12, 3, 3, C_ROCK_DEEP)
	_fill_rect(base, 9, 12, 3, 3, C_ROCK_DEEP)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("entities/stone_golem", base, mask)


static func _build_priest_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Golden circlet + head
	_fill_rect(base, 6, 3, 4, 1, C_GOLD_HI)
	_fill_rect(base, 6, 4, 4, 3, C_SKIN)
	base.set_pixel(6, 5, C_OUTLINE)
	base.set_pixel(9, 5, C_OUTLINE)

	# Ivory vestments + faction stole down center
	_fill_rect(base, 5, 7, 6, 7, C_IVORY)
	_fill_rect(base, 7, 7, 2, 7, Color(0.88, 0.88, 0.88, 1.0))
	_fill_rect(mask, 7, 7, 2, 7, Color(1, 1, 1, 1))

	# Hands (holy staff rendered on separate weapon layer)
	base.set_pixel(4, 9, C_SKIN)
	base.set_pixel(11, 9, C_SKIN_SHADE)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("entities/priest", base, mask, "holy_staff", "staff")


static func _build_templar_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Winged radiant greathelm
	base.set_pixel(4, 2, C_GOLD_HI)
	base.set_pixel(11, 2, C_GOLD_HI)
	_fill_rect(base, 5, 2, 6, 5, C_GOLD_HI)
	_fill_rect(base, 6, 4, 4, 1, C_OUTLINE)

	# Radiant faction tabard + golden cross
	_fill_rect(base, 5, 7, 6, 5, Color(0.88, 0.88, 0.88, 1.0))
	_fill_rect(mask, 5, 7, 6, 5, Color(1, 1, 1, 1))
	_fill_rect(base, 7, 8, 2, 3, C_GOLD_HI)

	# Golden gauntlets (radiant shield & blessed blade rendered on separate layers)
	base.set_pixel(4, 9, C_GOLD_HI)
	base.set_pixel(11, 9, C_GOLD)

	_fill_rect(base, 6, 12, 2, 2, C_GOLD)
	_fill_rect(base, 8, 12, 2, 2, C_GOLD)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("entities/templar", base, mask, "blessed_blade", "swing", "radiant_shield")


static func _build_radiant_avatar_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Golden halo & radiant wings
	_fill_rect(base, 6, 1, 4, 1, C_GOLD_HI)
	_fill_rect(base, 1, 4, 3, 5, C_IVORY)
	_fill_rect(base, 2, 5, 2, 3, C_GOLD_HI)
	_fill_rect(base, 12, 4, 3, 5, C_IVORY)
	_fill_rect(base, 12, 5, 2, 3, C_GOLD_HI)

	# Glowing helm & celestial armor
	_fill_rect(base, 6, 3, 4, 3, C_GOLD_HI)
	base.set_pixel(7, 4, C_TEAL)
	base.set_pixel(8, 4, C_TEAL)
	_fill_rect(base, 5, 6, 6, 6, C_IVORY)
	_fill_rect(base, 6, 7, 4, 4, Color(0.92, 0.92, 0.92, 1.0))
	_fill_rect(mask, 6, 7, 4, 4, Color(1, 1, 1, 1))
	_fill_rect(base, 7, 6, 2, 6, C_GOLD)

	# Floating radiant base (radiant spear rendered on separate weapon layer)
	_fill_rect(base, 6, 12, 4, 2, C_GOLD_HI)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("entities/radiant_avatar", base, mask, "radiant_spear", "thrust")


static func _build_scout_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Exact base citizen head & face proportions
	_fill_rect(base, 6, 4, 4, 3, C_SKIN)
	base.set_pixel(6, 5, C_OUTLINE)
	base.set_pixel(9, 5, C_OUTLINE)
	base.set_pixel(9, 6, C_SKIN_SHADE)

	# Pointed scout hood wrapping the citizen's head (faction-tinted, matching tunic shading)
	_fill_rect(base, 6, 2, 3, 1, Color(0.84, 0.84, 0.84, 1.0))
	_fill_rect(mask, 6, 2, 3, 1, Color(1, 1, 1, 1))
	_fill_rect(base, 5, 3, 6, 1, Color(0.80, 0.80, 0.80, 1.0))
	base.set_pixel(10, 3, Color(0.62, 0.62, 0.62, 1.0))
	_fill_rect(mask, 5, 3, 6, 1, Color(1, 1, 1, 1))
	base.set_pixel(5, 4, Color(0.76, 0.76, 0.76, 1.0))
	base.set_pixel(5, 5, Color(0.70, 0.70, 0.70, 1.0))
	base.set_pixel(10, 4, Color(0.60, 0.60, 0.60, 1.0))
	base.set_pixel(10, 5, Color(0.56, 0.56, 0.56, 1.0))
	mask.set_pixel(5, 4, Color(1, 1, 1, 1))
	mask.set_pixel(5, 5, Color(1, 1, 1, 1))
	mask.set_pixel(10, 4, Color(1, 1, 1, 1))
	mask.set_pixel(10, 5, Color(1, 1, 1, 1))

	# Exact base citizen torso & shading (faction-tinted)
	_fill_rect(base, 5, 7, 6, 5, Color(0.84, 0.84, 0.84, 1.0))
	_fill_rect(base, 5, 10, 6, 2, Color(0.65, 0.65, 0.65, 1.0))
	_fill_rect(base, 9, 7, 2, 5, Color(0.62, 0.62, 0.62, 1.0))
	_fill_rect(mask, 5, 7, 6, 5, Color(1, 1, 1, 1))

	# Diagonal leather scout strap & waist belt (unmasked so it stays warm leather)
	base.set_pixel(6, 7, C_WOOD)
	base.set_pixel(7, 8, C_WOOD)
	base.set_pixel(8, 9, C_WOOD_DARK)
	base.set_pixel(9, 10, C_WOOD_DARK)
	mask.set_pixel(6, 7, Color(0, 0, 0, 1))
	mask.set_pixel(7, 8, Color(0, 0, 0, 1))
	mask.set_pixel(8, 9, Color(0, 0, 0, 1))
	mask.set_pixel(9, 10, Color(0, 0, 0, 1))

	# Compact travel pack + bedroll on back (left)
	_fill_rect(base, 3, 7, 2, 1, C_SAND_DARK)
	_fill_rect(base, 3, 8, 2, 3, C_WOOD)
	base.set_pixel(3, 10, C_WOOD_DARK)

	# Base citizen hands + brass spyglass in right hand
	base.set_pixel(4, 9, C_SKIN)
	base.set_pixel(11, 9, C_SKIN_SHADE)
	base.set_pixel(12, 8, C_GOLD_HI)
	base.set_pixel(12, 9, C_GOLD)

	# Exact base citizen boots
	_fill_rect(base, 6, 12, 2, 2, C_WOOD_DARK)
	_fill_rect(base, 8, 12, 2, 2, C_WOOD_DARK)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("entities/scout", base, mask)


static func _build_clubman_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Exact base citizen head, hair & leather headband
	_fill_rect(base, 6, 3, 4, 1, C_WOOD_DARK)
	_fill_rect(base, 6, 4, 4, 3, C_SKIN)
	_fill_rect(base, 6, 4, 4, 1, C_WOOD) # Tribal headband
	base.set_pixel(6, 5, C_OUTLINE)
	base.set_pixel(9, 5, C_OUTLINE)
	base.set_pixel(9, 6, C_SKIN_SHADE)

	# Exact base citizen torso & shading (faction-tinted)
	_fill_rect(base, 5, 7, 6, 5, Color(0.84, 0.84, 0.84, 1.0))
	_fill_rect(base, 5, 10, 6, 2, Color(0.65, 0.65, 0.65, 1.0))
	_fill_rect(base, 9, 7, 2, 5, Color(0.62, 0.62, 0.62, 1.0))
	_fill_rect(mask, 5, 7, 6, 5, Color(1, 1, 1, 1))

	# Base citizen hands (heavy wooden club rendered on separate weapon layer)
	base.set_pixel(4, 9, C_SKIN)
	base.set_pixel(11, 9, C_SKIN_SHADE)

	# Exact base citizen boots
	_fill_rect(base, 6, 12, 2, 2, C_WOOD_DARK)
	_fill_rect(base, 8, 12, 2, 2, C_WOOD_DARK)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("entities/clubman", base, mask, "club", "swing")


static func _build_slingshotter_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Exact base citizen head & hair
	_fill_rect(base, 6, 3, 4, 1, C_WOOD_DARK)
	_fill_rect(base, 6, 4, 4, 3, C_SKIN)
	base.set_pixel(6, 5, C_OUTLINE)
	base.set_pixel(9, 5, C_OUTLINE)
	base.set_pixel(9, 6, C_SKIN_SHADE)

	# Exact base citizen torso & shading (faction-tinted)
	_fill_rect(base, 5, 7, 6, 5, Color(0.84, 0.84, 0.84, 1.0))
	_fill_rect(base, 5, 10, 6, 2, Color(0.65, 0.65, 0.65, 1.0))
	_fill_rect(base, 9, 7, 2, 5, Color(0.62, 0.62, 0.62, 1.0))
	_fill_rect(mask, 5, 7, 6, 5, Color(1, 1, 1, 1))

	# Leather pebble pouch at left hip
	_fill_rect(base, 4, 10, 2, 2, C_WOOD)
	base.set_pixel(5, 10, C_STONE_HI)
	mask.set_pixel(5, 10, Color(0, 0, 0, 1))
	mask.set_pixel(5, 11, Color(0, 0, 0, 1))

	# Base citizen hands (wooden slingshot rendered on separate weapon layer)
	base.set_pixel(4, 9, C_SKIN)
	base.set_pixel(11, 9, C_SKIN_SHADE)

	# Exact base citizen boots
	_fill_rect(base, 6, 12, 2, 2, C_WOOD_DARK)
	_fill_rect(base, 8, 12, 2, 2, C_WOOD_DARK)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("entities/slingshotter", base, mask, "slingshot", "ranged")


static func _build_wood_shield_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Exact base citizen head, hair & wooden brow cap
	_fill_rect(base, 5, 3, 6, 1, C_WOOD)
	_fill_rect(base, 6, 2, 4, 1, C_WOOD_DARK)
	_fill_rect(base, 6, 4, 4, 3, C_SKIN)
	base.set_pixel(6, 5, C_OUTLINE)
	base.set_pixel(9, 5, C_OUTLINE)
	base.set_pixel(9, 6, C_SKIN_SHADE)

	# Exact base citizen torso & shading (faction-tinted)
	_fill_rect(base, 5, 7, 6, 5, Color(0.84, 0.84, 0.84, 1.0))
	_fill_rect(base, 5, 10, 6, 2, Color(0.65, 0.65, 0.65, 1.0))
	_fill_rect(base, 9, 7, 2, 5, Color(0.62, 0.62, 0.62, 1.0))
	_fill_rect(mask, 5, 7, 6, 5, Color(1, 1, 1, 1))

	# Base citizen hands (wooden shield & short cudgel rendered on separate layers)
	base.set_pixel(4, 9, C_SKIN)
	base.set_pixel(11, 9, C_SKIN_SHADE)

	# Exact base citizen boots
	_fill_rect(base, 6, 12, 2, 2, C_WOOD_DARK)
	_fill_rect(base, 8, 12, 2, 2, C_WOOD_DARK)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("entities/wood_shield", base, mask, "cudgel", "swing", "wood_shield")


static func build_town_hall_textures() -> Dictionary:
	var base := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	_fill_rect(base, 4, 24, 24, 6, C_STONE)
	_fill_rect(base, 4, 28, 24, 2, C_STONE_DARK)
	for bx in range(6, 26, 4):
		base.set_pixel(bx, 25, C_STONE_HI)
		base.set_pixel(bx + 1, 27, C_STONE_DARK)

	_fill_rect(base, 6, 15, 20, 9, C_SAND_DARK)
	_fill_rect(base, 6, 15, 2, 9, C_WOOD)
	_fill_rect(base, 24, 15, 2, 9, C_WOOD_DARK)
	_fill_rect(base, 11, 15, 2, 9, C_WOOD)
	_fill_rect(base, 19, 15, 2, 9, C_WOOD)

	_fill_rect(base, 13, 19, 6, 9, C_WOOD_DARK)
	_fill_rect(base, 14, 20, 4, 7, C_FIRE)
	_fill_rect(base, 15, 22, 2, 4, C_GOLD_HI)

	_fill_rect(base, 8, 18, 2, 3, C_GOLD_HI)
	_fill_rect(base, 22, 18, 2, 3, C_GOLD_HI)

	for row in range(10):
		var half_w: int = 3 + row
		var rx: int = 16 - half_w
		var rw: int = half_w * 2
		var shade: float = 0.90 - float(row) * 0.03
		_fill_rect(base, rx, 6 + row, rw, 1, Color(shade, shade, shade, 1.0))
		_fill_rect(mask, rx, 6 + row, rw, 1, Color(1, 1, 1, 1))
	_fill_rect(base, 15, 5, 2, 2, C_GOLD)

	_fill_rect(base, 22, 2, 1, 7, C_WOOD_DARK)
	_fill_rect(base, 23, 2, 5, 3, Color(0.92, 0.92, 0.92, 1.0))
	_fill_rect(mask, 23, 2, 5, 3, Color(1, 1, 1, 1))

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/town_hall", base, mask)


static func _build_house_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Walls & foundation
	_fill_rect(base, 3, 8, 10, 6, C_SAND_DARK)
	_fill_rect(base, 3, 12, 10, 2, C_STONE)
	_fill_rect(base, 7, 10, 2, 4, C_WOOD_DARK)
	_fill_rect(base, 4, 9, 2, 2, C_GOLD_HI)
	_fill_rect(base, 10, 9, 2, 2, C_GOLD_HI)

	# Pitched faction roof
	for row in range(5):
		var rx: int = 6 - row
		var rw: int = 4 + row * 2
		var shade: float = 0.90 - float(row) * 0.05
		_fill_rect(base, rx, 3 + row, rw, 1, Color(shade, shade, shade, 1.0))
		_fill_rect(mask, rx, 3 + row, rw, 1, Color(1, 1, 1, 1))

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/house", base, mask)


static func _build_shed_house_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Stone foundation + timber storage barn body
	_fill_rect(base, 2, 12, 12, 2, C_STONE)
	_fill_rect(base, 2, 13, 12, 1, C_STONE_DARK)
	_fill_rect(base, 3, 7, 10, 5, C_WOOD)
	_fill_rect(base, 3, 7, 1, 5, C_WOOD_DARK)
	_fill_rect(base, 12, 7, 1, 5, C_WOOD_DARK)
	# Wide double barn doors with X-brace
	_fill_rect(base, 6, 8, 4, 4, C_SAND_DARK)
	_fill_rect(base, 7, 8, 1, 4, C_WOOD_DARK)
	base.set_pixel(6, 9, C_WOOD_DARK)
	base.set_pixel(9, 10, C_WOOD_DARK)
	# Supply crate outside right wall
	_fill_rect(base, 11, 10, 2, 2, C_GOLD)

	# Shaded sloped faction roof
	for row in range(4):
		var rx: int = 5 - row
		var rw: int = 6 + row * 2
		var shade: float = 0.90 - float(row) * 0.055
		_fill_rect(base, rx, 3 + row, rw, 1, Color(shade, shade, shade, 1.0))
		_fill_rect(mask, rx, 3 + row, rw, 1, Color(1, 1, 1, 1))

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/shed_house", base, mask)


static func _build_farm_textures() -> Dictionary:
	var base := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Rich plowed field border + rows of golden wheat
	_fill_rect(base, 2, 3, 28, 26, C_WOOD_DARK)
	_fill_rect(base, 3, 4, 26, 24, C_WOOD)
	for row_y in range(6, 26, 4):
		_fill_rect(base, 5, row_y, 22, 2, C_WHEAT)
		for wx in range(6, 26, 3):
			base.set_pixel(wx, row_y, C_GOLD_HI)
			base.set_pixel(wx + 1, row_y + 1, C_GOLD)

	# Corner wooden posts + faction ribbon on top-left
	_fill_rect(base, 2, 2, 2, 4, C_SAND_DARK)
	_fill_rect(base, 28, 2, 2, 4, C_SAND_DARK)
	_fill_rect(base, 2, 26, 2, 4, C_SAND_DARK)
	_fill_rect(base, 28, 26, 2, 4, C_SAND_DARK)
	_fill_rect(base, 4, 2, 4, 2, Color(0.9, 0.9, 0.9, 1.0))
	_fill_rect(mask, 4, 2, 4, 2, Color(1, 1, 1, 1))

	_apply_1px_outline(base, C_OUTLINE)
	var primary: Dictionary = _pack_entity_override("buildings/farm", base, mask)
	var variants: Array[Dictionary] = [primary]
	for v_idx in range(1, 8):
		var v_path: String = "res://assets/sprites/buildings/farm_%d.png" % v_idx
		var v_abs: String = ProjectSettings.globalize_path(v_path)
		if not ResourceLoader.exists(v_path) and not FileAccess.file_exists(v_abs):
			continue
		var v_base: Texture2D = load_or_make_texture(v_path, base)
		var v_mask_path: String = "res://assets/sprites/buildings/farm_%d_mask.png" % v_idx
		var v_mask: Texture2D = load_or_make_texture(v_mask_path, mask)
		variants.append({ "base": v_base, "mask": v_mask })
	primary["variants"] = variants
	return primary


static func _build_lumber_camp_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Stacked logs
	_fill_rect(base, 2, 10, 7, 4, C_WOOD)
	_fill_rect(base, 3, 8, 5, 2, C_WOOD_DARK)
	base.set_pixel(8, 11, C_SAND)
	base.set_pixel(8, 13, C_SAND)
	base.set_pixel(7, 9, C_SAND)

	# Sawbuck & steel blade
	_fill_rect(base, 10, 10, 4, 4, C_WOOD_DARK)
	_fill_rect(base, 11, 8, 2, 3, C_STONE_HI)

	# Faction canopy shelter
	_fill_rect(base, 2, 3, 12, 4, Color(0.84, 0.84, 0.84, 1.0))
	_fill_rect(base, 2, 6, 12, 1, Color(0.62, 0.62, 0.62, 1.0))
	_fill_rect(mask, 2, 3, 12, 4, Color(1, 1, 1, 1))
	_fill_rect(base, 3, 7, 1, 3, C_WOOD_DARK)
	_fill_rect(base, 12, 7, 1, 3, C_WOOD_DARK)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/lumber_camp", base, mask)


static func _build_watchtower_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Stone tower shaft & base
	_fill_rect(base, 4, 6, 8, 8, C_STONE)
	_fill_rect(base, 10, 6, 2, 8, C_STONE_DARK)
	_fill_rect(base, 3, 12, 10, 2, C_ROCK_DEEP)
	_fill_rect(base, 7, 8, 2, 3, C_OUTLINE) # Arrow slit

	# Crenellated battlements
	_fill_rect(base, 3, 4, 10, 3, C_STONE_HI)
	_fill_rect(base, 3, 3, 2, 1, C_STONE_HI)
	_fill_rect(base, 7, 3, 2, 1, C_STONE_HI)
	_fill_rect(base, 11, 3, 2, 1, C_STONE_HI)

	# Faction pennant on top
	_fill_rect(base, 8, 1, 1, 3, C_WOOD_DARK)
	_fill_rect(base, 9, 1, 4, 2, Color(0.92, 0.92, 0.92, 1.0))
	_fill_rect(mask, 9, 1, 4, 2, Color(1, 1, 1, 1))

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/watchtower", base, mask)


static func _build_barracks_textures() -> Dictionary:
	var base := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Symmetrically centered stone fortress (x = 4..27, base resting at y = 29)
	_fill_rect(base, 4, 12, 24, 18, C_STONE)
	_fill_rect(base, 4, 26, 24, 4, C_STONE_DARK)
	_fill_rect(base, 24, 12, 4, 18, C_STONE_DARK)
	_fill_rect(base, 4, 12, 3, 14, C_STONE_HI)
	# Brick mortar texture lines
	for by in [15, 19, 23]:
		for bx in range(6, 26, 4):
			base.set_pixel(bx, by, C_STONE_DARK)
	for sx in [6, 10, 20, 24]:
		base.set_pixel(sx, 27, C_ROCK_DEEP)
		base.set_pixel(sx + 1, 28, C_STONE_HI)

	# Symmetric crenellated battlements (4..27)
	for bx in [4, 9, 14, 19, 24]:
		_fill_rect(base, bx, 9, 4, 3, C_STONE_HI)
		base.set_pixel(bx + 3, 11, C_STONE_DARK)

	# Centered timber & iron garrison gate
	_fill_rect(base, 12, 19, 8, 11, C_WOOD_DARK)
	_fill_rect(base, 13, 20, 6, 9, C_ROCK_DEEP)
	_fill_rect(base, 14, 18, 4, 2, C_STONE_HI)
	_fill_rect(base, 15, 21, 2, 7, C_WOOD)

	# Warm torch sconces flanking gate + weapon racks
	_fill_rect(base, 7, 17, 2, 3, C_GOLD_HI)
	base.set_pixel(7, 19, C_FIRE)
	_fill_rect(base, 23, 17, 2, 3, C_GOLD_HI)
	base.set_pixel(24, 19, C_FIRE)

	# Twin symmetric faction banners + centered shield crest
	_fill_rect(base, 7, 3, 1, 6, C_WOOD_DARK)
	_fill_rect(base, 8, 3, 5, 3, Color(0.92, 0.92, 0.92, 1.0))
	_fill_rect(mask, 8, 3, 5, 3, Color(1, 1, 1, 1))

	_fill_rect(base, 24, 3, 1, 6, C_WOOD_DARK)
	_fill_rect(base, 19, 3, 5, 3, Color(0.92, 0.92, 0.92, 1.0))
	_fill_rect(mask, 19, 3, 5, 3, Color(1, 1, 1, 1))

	_fill_rect(base, 14, 13, 4, 4, Color(0.88, 0.88, 0.88, 1.0))
	_fill_rect(mask, 14, 13, 4, 4, Color(1, 1, 1, 1))

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/barracks", base, mask)


static func _build_library_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Stone pillars & scholar hall
	_fill_rect(base, 3, 7, 10, 7, C_IVORY)
	_fill_rect(base, 3, 12, 10, 2, C_STONE)
	_fill_rect(base, 4, 8, 1, 4, C_STONE_DARK)
	_fill_rect(base, 11, 8, 1, 4, C_STONE_DARK)
	_fill_rect(base, 6, 9, 4, 4, C_WOOD)
	_fill_rect(base, 7, 10, 2, 2, C_FOAM) # Illuminated archive window

	# Faction dome roof
	_fill_rect(base, 4, 4, 8, 3, Color(0.86, 0.86, 0.86, 1.0))
	_fill_rect(base, 6, 2, 4, 2, Color(0.92, 0.92, 0.92, 1.0))
	_fill_rect(mask, 4, 4, 8, 3, Color(1, 1, 1, 1))
	_fill_rect(mask, 6, 2, 4, 2, Color(1, 1, 1, 1))

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/library", base, mask)


static func _build_obelisk_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Dark stone plinth + faction rune band
	_fill_rect(base, 3, 11, 10, 3, C_ROCK_DEEP)
	_fill_rect(base, 4, 10, 8, 2, Color(0.86, 0.86, 0.86, 1.0))
	_fill_rect(mask, 4, 10, 8, 2, Color(1, 1, 1, 1))

	# Levitating violet arcane crystal spire
	_fill_rect(base, 6, 3, 4, 6, C_ARCANE)
	_fill_rect(base, 7, 2, 2, 7, C_ARCANE_HI)
	base.set_pixel(7, 4, C_IVORY)
	base.set_pixel(4, 6, C_ARCANE_DARK)
	base.set_pixel(11, 6, C_ARCANE_DARK)

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/arcane_obelisk", base, mask)


static func _build_wayshrine_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Ivory & gold sacred arch
	_fill_rect(base, 3, 12, 10, 2, C_STONE)
	_fill_rect(base, 4, 5, 2, 7, C_IVORY)
	_fill_rect(base, 10, 5, 2, 7, C_IVORY)
	_fill_rect(base, 3, 3, 10, 2, C_GOLD)
	_fill_rect(base, 5, 2, 6, 1, C_GOLD_HI)

	# Glowing teal divine flame inside arch + faction prayer ribbons
	_fill_rect(base, 7, 7, 2, 4, C_TEAL)
	base.set_pixel(7, 8, C_GOLD_HI)
	_fill_rect(base, 3, 5, 1, 4, Color(0.9, 0.9, 0.9, 1.0))
	_fill_rect(base, 12, 5, 1, 4, Color(0.9, 0.9, 0.9, 1.0))
	_fill_rect(mask, 3, 5, 1, 4, Color(1, 1, 1, 1))
	_fill_rect(mask, 12, 5, 1, 4, Color(1, 1, 1, 1))

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/wayshrine", base, mask)


static func _build_stone_wall_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	_fill_rect(base, 1, 5, 14, 9, C_STONE)
	_fill_rect(base, 1, 11, 14, 3, C_STONE_DARK)
	_fill_rect(base, 1, 3, 3, 2, C_STONE_HI)
	_fill_rect(base, 6, 3, 4, 2, C_STONE_HI)
	_fill_rect(base, 12, 3, 3, 2, C_STONE_HI)
	# Subtle faction trim stripe
	_fill_rect(base, 2, 7, 12, 1, Color(0.84, 0.84, 0.84, 1.0))
	_fill_rect(mask, 2, 7, 12, 1, Color(1, 1, 1, 1))

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/stone_wall", base, mask)


static func _build_forge_textures() -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	# Stone furnace & glowing hearth
	_fill_rect(base, 2, 7, 12, 7, C_ROCK_DEEP)
	_fill_rect(base, 3, 6, 10, 6, C_STONE_DARK)
	_fill_rect(base, 5, 8, 5, 5, C_FIRE)
	_fill_rect(base, 6, 9, 3, 3, C_GOLD_HI)
	# Anvil on right + chimney with faction pennant
	_fill_rect(base, 11, 11, 3, 2, C_STONE_HI)
	_fill_rect(base, 9, 2, 3, 5, C_STONE)
	_fill_rect(base, 4, 3, 4, 2, Color(0.88, 0.88, 0.88, 1.0))
	_fill_rect(mask, 4, 3, 4, 2, Color(1, 1, 1, 1))

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_entity_override("buildings/forge", base, mask)


static func _pack_entity_override(rel_stem: String, base_img: Image, mask_img: Image) -> Dictionary:
	var base_tex: Texture2D = load_or_make_texture("res://assets/sprites/%s.png" % rel_stem, base_img)
	var mask_tex: Texture2D = load_or_make_texture("res://assets/sprites/%s_mask.png" % rel_stem, mask_img)
	return { "base": base_tex, "mask": mask_tex }


static func _pack_unit_textures(
	rel_stem: String,
	base_img: Image,
	mask_img: Image,
	weapon_id: String = "",
	weapon_style: String = "",
	offhand_id: String = "",
	weapon_pivot: Vector2 = Vector2(4.0, -5.0),
	offhand_pivot: Vector2 = Vector2(-4.0, -5.0)
) -> Dictionary:
	var packed: Dictionary = _pack_entity_override(rel_stem, base_img, mask_img)
	packed["weapon"] = _build_weapon_texture(weapon_id) if not weapon_id.is_empty() else null
	packed["offhand"] = _build_weapon_texture(offhand_id) if not offhand_id.is_empty() else null
	packed["weapon_pivot"] = weapon_pivot
	packed["offhand_pivot"] = offhand_pivot
	packed["weapon_style"] = weapon_style
	return packed


## Generates a grip-centered 16x16 weapon or offhand sprite (with 1px dark outline),
## or loads a drop-in override from res://assets/sprites/weapons/<weapon_id>.png.
static func _build_weapon_texture(weapon_id: String) -> Texture2D:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match weapon_id:
		"spear":
			_fill_rect(img, 8, 3, 1, 11, C_WOOD)
			img.set_pixel(8, 12, C_WOOD_DARK)
			_fill_rect(img, 7, 2, 3, 2, C_STONE)
			img.set_pixel(8, 1, C_STONE_HI)
			img.set_pixel(8, 2, C_STONE_HI)
		"slingshot":
			img.set_pixel(8, 9, C_WOOD_DARK)  # Handle
			img.set_pixel(8, 8, C_WOOD)       # Fork base
			img.set_pixel(7, 7, C_WOOD)       # Left prong
			img.set_pixel(9, 7, C_WOOD)       # Right prong
			img.set_pixel(8, 6, C_IVORY)      # Taut elastic band
			img.set_pixel(8, 7, C_STONE_HI)   # Loaded pebble
		"cudgel":
			_fill_rect(img, 8, 7, 1, 4, C_WOOD_DARK)
			_fill_rect(img, 8, 5, 1, 2, C_WOOD)
			img.set_pixel(7, 6, C_SAND_DARK)
		"wood_shield":
			_fill_rect(img, 6, 5, 4, 6, C_WOOD)
			_fill_rect(img, 6, 5, 4, 1, C_WOOD_DARK)
			_fill_rect(img, 6, 10, 4, 1, C_WOOD_DARK)
			_fill_rect(img, 8, 6, 1, 4, C_SAND_DARK) # Plank highlight
			_fill_rect(img, 7, 7, 2, 2, C_STONE_HI)  # Shield boss
		"club":
			_fill_rect(img, 8, 8, 1, 3, C_WOOD_DARK) # Handle
			_fill_rect(img, 7, 4, 3, 4, C_WOOD)      # Heavy club head
			img.set_pixel(7, 4, C_SAND_DARK)         # Top wood highlight
			img.set_pixel(9, 6, C_WOOD_DARK)         # Club knot shade
		"hunting_bow":
			_fill_rect(img, 8, 4, 1, 7, C_WOOD)
			img.set_pixel(9, 5, C_WOOD_DARK)
			img.set_pixel(9, 9, C_WOOD_DARK)
			_fill_rect(img, 7, 5, 1, 5, C_IVORY)
		"bow":
			img.set_pixel(7, 4, C_WOOD)
			img.set_pixel(8, 5, C_WOOD)
			img.set_pixel(9, 6, C_WOOD)
			img.set_pixel(9, 7, C_WOOD)
			img.set_pixel(9, 8, C_WOOD)
			img.set_pixel(8, 9, C_WOOD)
			img.set_pixel(7, 10, C_WOOD)
			_fill_rect(img, 7, 5, 1, 5, C_IVORY) # Bowstring
		"sword":
			_fill_rect(img, 8, 3, 1, 6, C_STONE_HI)
			_fill_rect(img, 7, 8, 3, 1, C_GOLD)
			_fill_rect(img, 8, 9, 1, 2, C_WOOD_DARK)
		"iron_shield":
			_fill_rect(img, 7, 6, 2, 4, C_STONE)
			img.set_pixel(7, 7, C_GOLD_HI)
		"greatsword":
			_fill_rect(img, 7, 2, 2, 7, C_IVORY)
			_fill_rect(img, 6, 8, 4, 1, C_GOLD)
			_fill_rect(img, 7, 9, 2, 2, C_WOOD_DARK)
		"tower_shield":
			_fill_rect(img, 6, 5, 3, 6, C_STONE_DARK)
			_fill_rect(img, 7, 6, 1, 4, C_GOLD_HI)
		"lance":
			_fill_rect(img, 8, 1, 1, 10, C_STONE_HI)
			_fill_rect(img, 7, 8, 3, 1, C_GOLD)
			_fill_rect(img, 8, 9, 1, 2, C_WOOD_DARK)
		"gold_shield":
			_fill_rect(img, 7, 5, 2, 5, C_GOLD)
			img.set_pixel(7, 6, C_GOLD_HI)
		"crossbow":
			_fill_rect(img, 6, 8, 5, 1, C_WOOD)
			_fill_rect(img, 9, 6, 1, 5, C_STONE_HI)
			img.set_pixel(11, 8, C_IVORY)
		"musket":
			_fill_rect(img, 6, 8, 3, 2, C_WOOD)
			_fill_rect(img, 8, 7, 5, 2, C_STONE_DARK)
			img.set_pixel(12, 7, C_STONE_HI)
		"rifle":
			_fill_rect(img, 6, 8, 7, 1, C_ROCK_DEEP)
			_fill_rect(img, 6, 9, 2, 1, C_WOOD_DARK)
			img.set_pixel(9, 7, C_STONE_HI)
		"plasma_rifle":
			_fill_rect(img, 6, 7, 6, 2, C_STONE_DARK)
			_fill_rect(img, 9, 7, 4, 2, C_TEAL)
			img.set_pixel(12, 7, C_IVORY)
		"flame_staff":
			_fill_rect(img, 8, 5, 1, 8, C_WOOD_DARK)
			_fill_rect(img, 7, 2, 3, 3, C_FIRE)
			img.set_pixel(8, 3, C_GOLD_HI)
		"holy_staff":
			_fill_rect(img, 8, 5, 1, 8, C_GOLD)
			_fill_rect(img, 7, 3, 3, 2, C_GOLD_HI)
			img.set_pixel(8, 3, C_TEAL)
		"blessed_blade":
			_fill_rect(img, 7, 2, 2, 7, C_GOLD_HI)
			_fill_rect(img, 6, 8, 4, 1, C_IVORY)
			_fill_rect(img, 8, 9, 1, 2, C_GOLD)
		"radiant_shield":
			_fill_rect(img, 6, 5, 3, 6, C_IVORY)
			_fill_rect(img, 7, 6, 1, 4, C_GOLD)
		"radiant_spear":
			_fill_rect(img, 8, 3, 1, 10, C_GOLD_HI)
			_fill_rect(img, 8, 1, 1, 2, C_TEAL)
		_:
			return null
	_apply_1px_outline(img, C_OUTLINE)
	return load_or_make_texture("res://assets/sprites/weapons/%s.png" % weapon_id, img)


static var _tool_texture_cache: Dictionary = {}


static func get_work_tool_texture(tool_type: String, tier: String) -> Texture2D:
	var key: String = "%s_%s" % [tool_type, tier]
	if _tool_texture_cache.has(key):
		return _tool_texture_cache[key]

	var head_dark: Color = C_STONE_DARK
	var head_mid: Color = C_STONE
	var head_hi: Color = C_STONE_HI
	if tier == "bronze":
		head_dark = Color("8a5a24")
		head_mid = Color("d49b4b")
		head_hi = Color("ffdf73")
	elif tier == "iron":
		head_dark = Color("576069")
		head_mid = Color("b6c0cc")
		head_hi = Color("f2efe9")

	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	match tool_type:
		"axe":
			# Wooden handle + curved chopping blade
			_fill_rect(img, 7, 5, 1, 8, C_WOOD_DARK)
			_fill_rect(img, 8, 5, 1, 8, C_WOOD)
			_fill_rect(img, 9, 3, 3, 4, head_mid)
			_fill_rect(img, 11, 3, 1, 4, head_hi)
			_fill_rect(img, 9, 6, 2, 1, head_dark)
		"pickaxe":
			# Wooden handle + dual-pointed mining head
			_fill_rect(img, 7, 5, 1, 8, C_WOOD_DARK)
			_fill_rect(img, 8, 5, 1, 8, C_WOOD)
			_fill_rect(img, 5, 3, 6, 2, head_mid)
			_fill_rect(img, 6, 3, 4, 1, head_hi)
			img.set_pixel(4, 4, head_dark)
			img.set_pixel(11, 4, head_hi)
			img.set_pixel(11, 5, head_dark)
		"hoe":
			# Wooden handle + angled tilling blade
			_fill_rect(img, 7, 4, 1, 9, C_WOOD_DARK)
			_fill_rect(img, 8, 4, 1, 9, C_WOOD)
			_fill_rect(img, 8, 3, 4, 2, head_mid)
			_fill_rect(img, 11, 4, 1, 3, head_hi)
			img.set_pixel(10, 4, head_dark)
		"hammer":
			# Wooden handle + heavy mallet head
			_fill_rect(img, 7, 6, 1, 7, C_WOOD_DARK)
			_fill_rect(img, 8, 6, 1, 7, C_WOOD)
			_fill_rect(img, 5, 3, 6, 3, head_mid)
			_fill_rect(img, 6, 3, 4, 1, head_hi)
			_fill_rect(img, 5, 5, 6, 1, head_dark)
		_:
			return null

	_apply_1px_outline(img, C_OUTLINE)
	var tex: Texture2D = load_or_make_texture("res://assets/sprites/tools/%s.png" % key, img)
	_tool_texture_cache[key] = tex
	return tex


static func _make_strip_tileset(tex: Texture2D, count: int, tile_size: Vector2i) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = tile_size
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = tile_size
	ts.add_source(src, 0)
	for i in range(count):
		src.create_tile(Vector2i(i, 0))
	return ts


static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	for y in range(maxi(0, y0), mini(ih, y0 + h)):
		for x in range(maxi(0, x0), mini(iw, x0 + w)):
			img.set_pixel(x, y, col)


static func _apply_1px_outline(img: Image, col: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var snap: Image = img.duplicate()
	for y in range(h):
		for x in range(w):
			if snap.get_pixel(x, y).a >= 0.5:
				continue
			if (x > 0 and snap.get_pixel(x - 1, y).a >= 0.5) \
				or (x + 1 < w and snap.get_pixel(x + 1, y).a >= 0.5) \
				or (y > 0 and snap.get_pixel(x, y - 1).a >= 0.5) \
				or (y + 1 < h and snap.get_pixel(x, y + 1).a >= 0.5):
				img.set_pixel(x, y, col)


static func _paint_deep_water(img: Image, ox: int) -> void:
	_fill_rect(img, ox, 0, 16, 16, C_DEEP_WATER)
	# Subtle deep-sea wave bands and pixel dithering
	for y in range(16):
		for x in range(16):
			if ((x + y * 3) % 11) == 0:
				img.set_pixel(ox + x, y, C_WATER.darkened(0.18))
	_fill_rect(img, ox + 2, 4, 4, 1, C_WATER)
	img.set_pixel(ox + 3, 3, C_SHALLOW.darkened(0.25))
	_fill_rect(img, ox + 9, 10, 5, 1, C_WATER)
	img.set_pixel(ox + 11, 9, C_SHALLOW.darkened(0.25))
	_fill_rect(img, ox + 1, 13, 3, 1, C_WATER)


static func _paint_shallow_water(img: Image, ox: int) -> void:
	_fill_rect(img, ox, 0, 16, 16, C_SHALLOW)
	for y in range(16):
		for x in range(16):
			if ((x * 2 + y) % 9) == 0:
				img.set_pixel(ox + x, y, C_WATER)
	_fill_rect(img, ox + 1, 3, 5, 1, C_FOAM)
	img.set_pixel(ox + 2, 2, C_IVORY.darkened(0.15))
	_fill_rect(img, ox + 8, 11, 5, 1, C_FOAM)
	_fill_rect(img, ox + 4, 8, 4, 1, C_WATER)
	img.set_pixel(ox + 12, 5, C_FOAM)


static func _paint_sand(img: Image, ox: int) -> void:
	_fill_rect(img, ox, 0, 16, 16, C_SAND)
	# Warm beach grain dithering with sunlit shells and cool shadow pebbles
	for y in range(16):
		for x in range(16):
			var h: int = (x * 17 + y * 31) % 19
			if h == 0 or h == 7:
				img.set_pixel(ox + x, y, C_SAND_DARK)
			elif h == 13:
				img.set_pixel(ox + x, y, C_IVORY.darkened(0.06))
	for p in [Vector2i(3, 3), Vector2i(11, 5), Vector2i(6, 12), Vector2i(13, 13), Vector2i(2, 10)]:
		img.set_pixel(ox + p.x, p.y, C_SAND_DARK)


static func _paint_grass(img: Image, ox: int) -> void:
	_fill_rect(img, ox, 0, 16, 16, C_GRASS)
	# Organic non-striping grass tufts with sunlit tips and subtle shaded bases
	for p in [Vector2i(2, 3), Vector2i(11, 2), Vector2i(6, 8), Vector2i(13, 11), Vector2i(3, 13), Vector2i(9, 14)]:
		img.set_pixel(ox + p.x, p.y, C_GRASS_HI)
	for p in [Vector2i(2, 4), Vector2i(7, 9), Vector2i(12, 12), Vector2i(4, 13), Vector2i(14, 6), Vector2i(5, 2)]:
		img.set_pixel(ox + p.x, p.y, C_FOREST)
	for p in [Vector2i(8, 4), Vector2i(1, 9), Vector2i(10, 10)]:
		img.set_pixel(ox + p.x, p.y, C_GRASS.darkened(0.08))


static func _paint_fertile(img: Image, ox: int) -> void:
	_fill_rect(img, ox, 0, 16, 16, C_FOREST)
	# Organic non-striping fertile meadow speckles
	for p in [Vector2i(2, 2), Vector2i(9, 3), Vector2i(13, 7), Vector2i(5, 9), Vector2i(11, 13), Vector2i(3, 14)]:
		img.set_pixel(ox + p.x, p.y, C_GRASS)
	for p in [Vector2i(6, 4), Vector2i(14, 11), Vector2i(1, 11), Vector2i(8, 12), Vector2i(12, 2)]:
		img.set_pixel(ox + p.x, p.y, C_FOREST_DARK)
	img.set_pixel(ox + 5, 8, C_GRASS_HI)
	img.set_pixel(ox + 10, 4, C_GRASS_HI)
	img.set_pixel(ox + 9, 9, C_WHEAT) # Subtle wildflower accent


static func _paint_mountain(img: Image, ox: int) -> void:
	_fill_rect(img, ox, 0, 16, 16, C_ROCK_DEEP)
	# Faceted sunlit-left / cool-shaded-right alpine peak
	_fill_rect(img, ox + 1, 11, 14, 4, C_STONE_DARK)
	_fill_rect(img, ox + 2, 7, 12, 5, C_STONE_DARK)
	_fill_rect(img, ox + 3, 6, 6, 6, C_STONE)
	_fill_rect(img, ox + 4, 4, 5, 4, C_STONE_HI)
	_fill_rect(img, ox + 9, 5, 4, 7, C_ROCK_DEEP)
	_fill_rect(img, ox + 6, 2, 4, 3, C_IVORY)
	img.set_pixel(ox + 9, 3, C_STONE_HI)
	img.set_pixel(ox + 10, 8, C_STONE_DARK)


static func _paint_high_ground(img: Image, ox: int) -> void:
	# Sunlit elevated plateau with cliff rim at bottom edge
	_fill_rect(img, ox, 0, 16, 16, C_GRASS_HI.darkened(0.08))
	for y in range(13):
		for x in range(16):
			var h: int = (x * 11 + y * 23) % 15
			if h == 0 or h == 6:
				img.set_pixel(ox + x, y, C_GRASS_HI)
			elif h == 11:
				img.set_pixel(ox + x, y, C_STONE_HI.darkened(0.10))
	_fill_rect(img, ox, 13, 16, 2, C_STONE)
	_fill_rect(img, ox, 15, 16, 1, C_STONE_DARK)


static func _paint_mud(img: Image, ox: int) -> void:
	# Dark boggy rough terrain with wet sheen puddles
	_fill_rect(img, ox, 0, 16, 16, C_WOOD_DARK)
	for y in range(16):
		for x in range(16):
			var h: int = (x * 13 + y * 19) % 13
			if h == 0 or h == 4:
				img.set_pixel(ox + x, y, C_WOOD.darkened(0.18))
			elif h == 9:
				img.set_pixel(ox + x, y, C_WATER.darkened(0.15))
	_fill_rect(img, ox + 3, 5, 4, 2, C_SHALLOW.darkened(0.22))
	_fill_rect(img, ox + 9, 10, 4, 2, C_SHALLOW.darkened(0.22))


static func _paint_tree(img: Image, ox: int) -> void:
	var sub := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	sub.fill(Color(0, 0, 0, 0))
	_fill_rect(sub, 7, 10, 2, 4, C_WOOD_DARK)
	sub.set_pixel(7, 11, C_WOOD)
	_fill_rect(sub, 4, 4, 8, 6, C_FOREST)
	_fill_rect(sub, 5, 3, 6, 7, C_FOREST)
	_fill_rect(sub, 5, 4, 5, 3, C_GRASS)
	_fill_rect(sub, 6, 4, 3, 1, C_GRASS_HI)
	_fill_rect(sub, 4, 8, 8, 2, C_FOREST_DARK)
	_apply_1px_outline(sub, C_OUTLINE)
	img.blit_rect(sub, Rect2i(0, 0, 16, 16), Vector2i(ox, 0))


static func _paint_berry_bush(img: Image, ox: int) -> void:
	var sub := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	sub.fill(Color(0, 0, 0, 0))
	_fill_rect(sub, 3, 7, 10, 6, C_FOREST)
	_fill_rect(sub, 5, 6, 6, 7, C_GRASS)
	_fill_rect(sub, 4, 11, 8, 2, C_FOREST_DARK)
	for bp in [Vector2i(5, 8), Vector2i(9, 7), Vector2i(11, 10), Vector2i(7, 10), Vector2i(6, 11)]:
		sub.set_pixel(bp.x, bp.y, C_BERRY)
	sub.set_pixel(9, 6, C_FIRE)
	_apply_1px_outline(sub, C_OUTLINE)
	img.blit_rect(sub, Rect2i(0, 0, 16, 16), Vector2i(ox, 0))


static func _paint_stone_outcrop(img: Image, ox: int) -> void:
	var sub := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	sub.fill(Color(0, 0, 0, 0))
	_fill_rect(sub, 3, 8, 10, 5, C_STONE_DARK)
	_fill_rect(sub, 4, 6, 8, 5, C_STONE)
	_fill_rect(sub, 5, 6, 4, 2, C_STONE_HI)
	_fill_rect(sub, 9, 10, 3, 2, C_ROCK_DEEP)
	_apply_1px_outline(sub, C_OUTLINE)
	img.blit_rect(sub, Rect2i(0, 0, 16, 16), Vector2i(ox, 0))


static func _paint_iron_vein(img: Image, ox: int) -> void:
	var sub := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	sub.fill(Color(0, 0, 0, 0))
	_fill_rect(sub, 3, 7, 10, 6, C_ROCK_DEEP)
	_fill_rect(sub, 4, 6, 8, 5, C_STONE_DARK)
	_fill_rect(sub, 5, 7, 2, 2, C_STONE_HI)
	_fill_rect(sub, 9, 8, 2, 2, C_STONE_HI)
	sub.set_pixel(7, 10, C_SKIN_SHADE)
	sub.set_pixel(8, 9, C_SKIN_SHADE)
	_apply_1px_outline(sub, C_OUTLINE)
	img.blit_rect(sub, Rect2i(0, 0, 16, 16), Vector2i(ox, 0))


static func _paint_leyline_crystal(img: Image, ox: int) -> void:
	var sub := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	sub.fill(Color(0, 0, 0, 0))
	_fill_rect(sub, 6, 3, 4, 10, C_ARCANE)
	_fill_rect(sub, 7, 2, 2, 11, C_ARCANE_HI)
	_fill_rect(sub, 4, 8, 2, 5, C_ARCANE_DARK)
	_fill_rect(sub, 10, 7, 2, 6, C_ARCANE_DARK)
	_apply_1px_outline(sub, C_OUTLINE)
	img.blit_rect(sub, Rect2i(0, 0, 16, 16), Vector2i(ox, 0))


static func _paint_sacred_grove(img: Image, ox: int) -> void:
	var sub := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	sub.fill(Color(0, 0, 0, 0))
	_fill_rect(sub, 5, 11, 6, 3, C_STONE)
	_fill_rect(sub, 6, 4, 4, 7, C_GOLD)
	_fill_rect(sub, 7, 3, 2, 3, C_GOLD_HI)
	_fill_rect(sub, 7, 6, 2, 3, C_TEAL)
	_apply_1px_outline(sub, C_OUTLINE)
	img.blit_rect(sub, Rect2i(0, 0, 16, 16), Vector2i(ox, 0))


static func _paint_oil_seep(img: Image, ox: int) -> void:
	var sub := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	sub.fill(Color(0, 0, 0, 0))
	_fill_rect(sub, 2, 7, 12, 6, Color("141013"))
	_fill_rect(sub, 4, 6, 8, 8, Color("1b2632"))
	_fill_rect(sub, 5, 8, 6, 4, Color("241e29"))
	sub.set_pixel(6, 9, C_ARCANE_DARK)
	sub.set_pixel(9, 10, C_SHALLOW)
	sub.set_pixel(7, 7, C_STONE_HI)
	_apply_1px_outline(sub, C_OUTLINE)
	img.blit_rect(sub, Rect2i(0, 0, 16, 16), Vector2i(ox, 0))


static func _build_era_unit_textures(role_id: String) -> Dictionary:
	var base := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	var weapon_id: String = ""
	var weapon_style: String = ""
	var offhand_id: String = ""

	match role_id:
		"torchbearer":
			_fill_rect(base, 6, 3, 4, 3, C_SKIN)
			_fill_rect(base, 6, 2, 4, 1, C_WOOD_DARK)
			_fill_rect(base, 5, 6, 6, 6, Color(0.84, 0.84, 0.84, 1.0))
			_fill_rect(mask, 5, 6, 6, 6, Color(1, 1, 1, 1))
			# Raised flaming torch on right
			_fill_rect(base, 11, 5, 1, 6, C_WOOD_DARK)
			_fill_rect(base, 10, 2, 3, 3, C_FIRE)
			base.set_pixel(11, 3, C_GOLD_HI)
			_fill_rect(base, 6, 12, 2, 2, C_WOOD_DARK)
			_fill_rect(base, 9, 12, 2, 2, C_WOOD_DARK)
		"shaman":
			_fill_rect(base, 6, 3, 4, 3, C_SKIN)
			# Antlered spirit hood
			_fill_rect(base, 5, 2, 6, 2, C_WOOD)
			base.set_pixel(4, 1, C_IVORY)
			base.set_pixel(11, 1, C_IVORY)
			_fill_rect(base, 5, 6, 6, 7, Color(0.84, 0.84, 0.84, 1.0))
			_fill_rect(mask, 5, 6, 6, 7, Color(1, 1, 1, 1))
			# Spirit staff with teal charm
			_fill_rect(base, 11, 4, 1, 9, C_WOOD_DARK)
			_fill_rect(base, 10, 3, 3, 2, C_TEAL)
			_fill_rect(base, 6, 13, 2, 1, C_WOOD_DARK)
			_fill_rect(base, 9, 13, 2, 1, C_WOOD_DARK)
		"dog":
			_fill_rect(base, 4, 8, 8, 4, C_WOOD)
			_fill_rect(base, 10, 6, 3, 3, C_SAND_DARK)
			base.set_pixel(12, 7, C_OUTLINE)
			base.set_pixel(3, 7, C_WOOD_DARK)
			_fill_rect(base, 5, 12, 2, 2, C_WOOD_DARK)
			_fill_rect(base, 10, 12, 2, 2, C_WOOD_DARK)
			_fill_rect(base, 9, 8, 2, 2, Color(0.90, 0.90, 0.90, 1.0))
			_fill_rect(mask, 9, 8, 2, 2, Color(1, 1, 1, 1))
		"horseman":
			# Horse body + mounted faction rider
			_fill_rect(base, 3, 8, 10, 4, C_WOOD)
			_fill_rect(base, 11, 6, 3, 4, C_WOOD_DARK)
			_fill_rect(base, 4, 12, 2, 2, C_WOOD_DARK)
			_fill_rect(base, 10, 12, 2, 2, C_WOOD_DARK)
			_fill_rect(base, 6, 2, 4, 3, C_SKIN)
			_fill_rect(base, 5, 5, 6, 4, Color(0.86, 0.86, 0.86, 1.0))
			_fill_rect(mask, 5, 5, 6, 4, Color(1, 1, 1, 1))
			weapon_id = "spear"
			weapon_style = "thrust"
		"chariot":
			# Wheeled war chariot + horse front
			_fill_rect(base, 2, 7, 7, 5, C_WOOD_DARK)
			_fill_rect(base, 3, 8, 5, 3, Color(0.88, 0.88, 0.88, 1.0))
			_fill_rect(mask, 3, 8, 5, 3, Color(1, 1, 1, 1))
			_fill_rect(base, 3, 11, 3, 3, C_GOLD)
			_fill_rect(base, 9, 8, 5, 4, C_WOOD)
			_fill_rect(base, 12, 6, 2, 3, C_WOOD_DARK)
			_fill_rect(base, 4, 3, 3, 4, C_SKIN)
			weapon_id = "bow"
			weapon_style = "bow"
		"wagon":
			# Covered supply wagon
			_fill_rect(base, 2, 5, 10, 6, C_IVORY)
			_fill_rect(base, 2, 10, 10, 2, C_WOOD_DARK)
			_fill_rect(base, 4, 6, 6, 2, Color(0.88, 0.88, 0.88, 1.0))
			_fill_rect(mask, 4, 6, 6, 2, Color(1, 1, 1, 1))
			_fill_rect(base, 3, 12, 3, 2, C_WOOD)
			_fill_rect(base, 9, 12, 3, 2, C_WOOD)
			_fill_rect(base, 12, 8, 3, 4, C_WOOD)
		"spearman":
			_fill_rect(base, 6, 3, 4, 3, C_SKIN)
			_fill_rect(base, 6, 2, 4, 1, C_WOOD)
			_fill_rect(base, 5, 6, 6, 6, Color(0.84, 0.84, 0.84, 1.0))
			_fill_rect(mask, 5, 6, 6, 6, Color(1, 1, 1, 1))
			base.set_pixel(4, 9, C_SKIN)
			base.set_pixel(11, 9, C_SKIN_SHADE)
			_fill_rect(base, 6, 12, 2, 2, C_WOOD_DARK)
			_fill_rect(base, 9, 12, 2, 2, C_WOOD_DARK)
			weapon_id = "spear"
			weapon_style = "thrust"
		"hunter":
			_fill_rect(base, 6, 3, 4, 3, C_SKIN)
			_fill_rect(base, 5, 2, 6, 2, C_FOREST)
			_fill_rect(base, 5, 6, 6, 6, Color(0.78, 0.78, 0.78, 1.0))
			_fill_rect(mask, 5, 6, 6, 6, Color(1, 1, 1, 1))
			base.set_pixel(4, 9, C_SKIN)
			base.set_pixel(11, 9, C_SKIN_SHADE)
			_fill_rect(base, 6, 12, 2, 2, C_WOOD_DARK)
			_fill_rect(base, 9, 12, 2, 2, C_WOOD_DARK)
			weapon_id = "hunting_bow"
			weapon_style = "ranged"
		"knight":
			_fill_rect(base, 6, 2, 4, 4, C_STONE_HI)
			_fill_rect(base, 7, 1, 2, 1, C_GOLD_HI)
			_fill_rect(base, 5, 6, 6, 6, C_STONE)
			_fill_rect(base, 6, 7, 4, 4, Color(0.86, 0.86, 0.86, 1.0))
			_fill_rect(mask, 6, 7, 4, 4, Color(1, 1, 1, 1))
			base.set_pixel(4, 9, C_STONE_HI)
			base.set_pixel(11, 9, C_STONE)
			_fill_rect(base, 6, 12, 2, 2, C_ROCK_DEEP)
			_fill_rect(base, 9, 12, 2, 2, C_ROCK_DEEP)
			weapon_id = "lance"
			weapon_style = "thrust"
			offhand_id = "gold_shield"
		"crossbowman":
			_fill_rect(base, 6, 3, 4, 3, C_SKIN)
			_fill_rect(base, 5, 2, 6, 2, C_STONE_DARK)
			_fill_rect(base, 5, 6, 6, 6, Color(0.84, 0.84, 0.84, 1.0))
			_fill_rect(mask, 5, 6, 6, 6, Color(1, 1, 1, 1))
			base.set_pixel(4, 9, C_SKIN)
			base.set_pixel(11, 9, C_SKIN_SHADE)
			_fill_rect(base, 6, 12, 2, 2, C_ROCK_DEEP)
			_fill_rect(base, 9, 12, 2, 2, C_ROCK_DEEP)
			weapon_id = "crossbow"
			weapon_style = "ranged"
		"catapult":
			_fill_rect(base, 3, 8, 10, 4, C_WOOD)
			_fill_rect(base, 4, 11, 2, 3, C_WOOD_DARK)
			_fill_rect(base, 10, 11, 2, 3, C_WOOD_DARK)
			_fill_rect(base, 6, 4, 2, 5, C_WOOD_DARK)
			_fill_rect(base, 4, 3, 4, 2, C_STONE)
			_fill_rect(mask, 5, 9, 6, 2, Color(1, 1, 1, 1))
		"musketeer":
			_fill_rect(base, 6, 3, 4, 3, C_SKIN)
			_fill_rect(base, 4, 2, 8, 1, C_ROCK_DEEP)
			_fill_rect(base, 6, 1, 4, 1, C_ROCK_DEEP)
			_fill_rect(base, 5, 6, 6, 6, Color(0.86, 0.86, 0.86, 1.0))
			_fill_rect(mask, 5, 6, 6, 6, Color(1, 1, 1, 1))
			base.set_pixel(4, 9, C_SKIN)
			base.set_pixel(11, 9, C_SKIN_SHADE)
			_fill_rect(base, 6, 12, 2, 2, C_ROCK_DEEP)
			_fill_rect(base, 9, 12, 2, 2, C_ROCK_DEEP)
			weapon_id = "musket"
			weapon_style = "gun"
		"cannon":
			_fill_rect(base, 4, 6, 9, 4, C_ROCK_DEEP)
			_fill_rect(base, 5, 7, 7, 2, C_STONE_DARK)
			_fill_rect(base, 4, 9, 3, 4, C_WOOD)
			_fill_rect(base, 9, 9, 3, 4, C_WOOD)
			_fill_rect(mask, 6, 8, 4, 2, Color(1, 1, 1, 1))
		"rifleman":
			_fill_rect(base, 5, 2, 6, 2, C_FOREST_DARK)
			_fill_rect(base, 6, 4, 4, 2, C_SKIN)
			_fill_rect(base, 5, 6, 6, 6, Color(0.82, 0.82, 0.82, 1.0))
			_fill_rect(mask, 5, 6, 6, 6, Color(1, 1, 1, 1))
			base.set_pixel(4, 9, C_SKIN)
			base.set_pixel(11, 9, C_SKIN_SHADE)
			_fill_rect(base, 6, 12, 2, 2, C_ROCK_DEEP)
			_fill_rect(base, 9, 12, 2, 2, C_ROCK_DEEP)
			weapon_id = "rifle"
			weapon_style = "gun"
		"tank":
			_fill_rect(base, 2, 9, 12, 5, C_ROCK_DEEP)
			_fill_rect(base, 3, 6, 10, 4, C_STONE_DARK)
			_fill_rect(base, 5, 4, 6, 3, Color(0.84, 0.84, 0.84, 1.0))
			_fill_rect(mask, 5, 4, 6, 3, Color(1, 1, 1, 1))
			_fill_rect(base, 11, 5, 4, 1, C_STONE_HI)
		"plasma_trooper":
			_fill_rect(base, 5, 2, 6, 4, C_STONE_HI)
			_fill_rect(base, 6, 3, 4, 1, C_TEAL)
			_fill_rect(base, 5, 6, 6, 6, Color(0.88, 0.88, 0.88, 1.0))
			_fill_rect(mask, 5, 6, 6, 6, Color(1, 1, 1, 1))
			base.set_pixel(4, 9, C_STONE_HI)
			base.set_pixel(11, 9, C_STONE)
			_fill_rect(base, 6, 12, 2, 2, C_STONE_DARK)
			_fill_rect(base, 9, 12, 2, 2, C_STONE_DARK)
			weapon_id = "plasma_rifle"
			weapon_style = "gun"
		"mech":
			_fill_rect(base, 4, 2, 8, 6, C_STONE_HI)
			_fill_rect(base, 6, 3, 4, 2, C_TEAL)
			_fill_rect(base, 5, 5, 6, 3, Color(0.88, 0.88, 0.88, 1.0))
			_fill_rect(mask, 5, 5, 6, 3, Color(1, 1, 1, 1))
			_fill_rect(base, 2, 4, 2, 5, C_STONE_DARK)
			_fill_rect(base, 12, 4, 2, 5, C_TEAL)
			_fill_rect(base, 4, 8, 3, 6, C_STONE_DARK)
			_fill_rect(base, 9, 8, 3, 6, C_STONE_DARK)
		_:
			return _build_soldier_textures()

	_apply_1px_outline(base, C_OUTLINE)
	return _pack_unit_textures("units/%s" % role_id, base, mask, weapon_id, weapon_style, offhand_id)


static func _build_era_building_textures(b_id: String) -> Dictionary:
	var is_1x1: bool = (b_id == "palisade" or b_id == "paved_road")
	var w: int = 16 if is_1x1 else 32
	var h: int = 16 if (is_1x1 or b_id == "rail_depot") else 32
	var base := Image.create(w, h, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	var mask := Image.create(w, h, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 1))

	match b_id:
		"paved_road":
			_fill_rect(base, 1, 1, 14, 14, C_STONE_DARK)
			_fill_rect(base, 2, 2, 12, 12, C_STONE)
			for ry in range(3, 13, 3):
				for rx in range(3, 13, 4):
					_fill_rect(base, rx, ry, 2, 2, C_STONE_HI)
		"training_grounds":
			# Dirt sparring yard + wooden palisade back + straw dummies + faction banner
			_fill_rect(base, 3, 12, 26, 18, C_SAND_DARK)
			_fill_rect(base, 4, 14, 24, 14, C_SAND)
			_fill_rect(base, 3, 6, 26, 7, C_WOOD)
			_fill_rect(base, 3, 6, 3, 10, C_WOOD_DARK)
			_fill_rect(base, 26, 6, 3, 10, C_WOOD_DARK)
			# Two sparring dummies
			_fill_rect(base, 8, 16, 4, 6, C_WOOD_DARK)
			_fill_rect(base, 9, 15, 2, 3, C_WHEAT)
			_fill_rect(base, 20, 16, 4, 6, C_WOOD_DARK)
			_fill_rect(base, 21, 15, 2, 3, C_WHEAT)
			# Weapon rack & faction banner
			_fill_rect(base, 13, 3, 6, 5, Color(0.88, 0.88, 0.88, 1.0))
			_fill_rect(mask, 13, 3, 6, 5, Color(1, 1, 1, 1))
		"pasture":
			# Open grassy paddock with wooden corner rails, hay bale & two grazing sheep/cattle
			_fill_rect(base, 2, 4, 28, 25, C_GRASS)
			_fill_rect(base, 4, 6, 24, 21, C_GRASS_HI)
			_fill_rect(base, 2, 4, 28, 2, C_WOOD)
			_fill_rect(base, 2, 27, 28, 2, C_WOOD_DARK)
			_fill_rect(base, 2, 4, 2, 25, C_WOOD)
			_fill_rect(base, 28, 4, 2, 25, C_WOOD_DARK)
			# Grazing livestock (ivory wool + dark heads)
			_fill_rect(base, 7, 11, 5, 4, C_IVORY)
			_fill_rect(base, 11, 12, 2, 2, C_ROCK_DEEP)
			_fill_rect(base, 18, 17, 5, 4, C_IVORY)
			_fill_rect(base, 17, 18, 2, 2, C_ROCK_DEEP)
			# Golden hay stack
			_fill_rect(base, 20, 8, 5, 4, C_WHEAT)
			_fill_rect(base, 21, 7, 3, 2, C_GOLD_HI)
		"palisade":
			_fill_rect(base, 2, 4, 12, 10, C_WOOD)
			_fill_rect(base, 3, 2, 2, 12, C_WOOD_DARK)
			_fill_rect(base, 7, 2, 2, 12, C_WOOD_DARK)
			_fill_rect(base, 11, 2, 2, 12, C_WOOD_DARK)
			_fill_rect(base, 2, 8, 12, 2, C_SAND_DARK)
		"castle_keep":
			_fill_rect(base, 4, 8, 24, 20, C_STONE)
			_fill_rect(base, 3, 4, 6, 24, C_STONE_HI)
			_fill_rect(base, 23, 4, 6, 24, C_STONE_HI)
			_fill_rect(base, 12, 16, 8, 12, C_WOOD_DARK)
			_fill_rect(base, 13, 6, 6, 6, Color(0.88, 0.88, 0.88, 1.0))
			_fill_rect(mask, 13, 6, 6, 6, Color(1, 1, 1, 1))
		"factory":
			_fill_rect(base, 4, 12, 24, 16, C_STONE_DARK)
			_fill_rect(base, 6, 14, 20, 12, C_ROCK_DEEP)
			_fill_rect(base, 21, 3, 5, 11, C_STONE)
			_fill_rect(base, 22, 2, 3, 2, C_FIRE)
			_fill_rect(base, 8, 18, 4, 4, C_GOLD_HI)
			_fill_rect(base, 15, 18, 4, 4, C_GOLD_HI)
			_fill_rect(base, 6, 11, 12, 3, Color(0.84, 0.84, 0.84, 1.0))
			_fill_rect(mask, 6, 11, 12, 3, Color(1, 1, 1, 1))
		"rail_depot":
			_fill_rect(base, 2, 10, 28, 4, C_ROCK_DEEP)
			_fill_rect(base, 4, 4, 18, 9, C_WOOD)
			_fill_rect(base, 4, 2, 18, 3, Color(0.84, 0.84, 0.84, 1.0))
			_fill_rect(mask, 4, 2, 18, 3, Color(1, 1, 1, 1))
			_fill_rect(base, 2, 11, 28, 1, C_STONE_HI)
		"power_plant":
			_fill_rect(base, 4, 10, 24, 18, C_STONE)
			_fill_rect(base, 6, 4, 7, 10, C_STONE_HI)
			_fill_rect(base, 19, 4, 7, 10, C_STONE_HI)
			_fill_rect(base, 13, 14, 6, 8, C_GOLD_HI)
			_fill_rect(base, 8, 22, 16, 4, Color(0.85, 0.85, 0.85, 1.0))
			_fill_rect(mask, 8, 22, 16, 4, Color(1, 1, 1, 1))
		"hospital":
			_fill_rect(base, 4, 8, 24, 20, C_IVORY)
			_fill_rect(base, 14, 11, 4, 10, C_BERRY)
			_fill_rect(base, 11, 14, 10, 4, C_BERRY)
			_fill_rect(base, 5, 6, 22, 3, Color(0.86, 0.86, 0.86, 1.0))
			_fill_rect(mask, 5, 6, 22, 3, Color(1, 1, 1, 1))
		"fusion_core":
			_fill_rect(base, 5, 9, 22, 19, C_ROCK_DEEP)
			_fill_rect(base, 8, 6, 16, 20, C_STONE_HI)
			_fill_rect(base, 11, 9, 10, 10, C_TEAL)
			_fill_rect(base, 13, 11, 6, 6, C_IVORY)
			_fill_rect(base, 8, 23, 16, 3, Color(0.88, 0.88, 0.88, 1.0))
			_fill_rect(mask, 8, 23, 16, 3, Color(1, 1, 1, 1))
		"mech_bay":
			_fill_rect(base, 4, 7, 24, 21, C_STONE_DARK)
			_fill_rect(base, 7, 12, 18, 14, C_ROCK_DEEP)
			_fill_rect(base, 11, 14, 10, 10, C_TEAL)
			_fill_rect(base, 6, 5, 20, 4, Color(0.88, 0.88, 0.88, 1.0))
			_fill_rect(mask, 6, 5, 20, 4, Color(1, 1, 1, 1))
		"temple":
			_fill_rect(base, 4, 10, 24, 18, C_IVORY)
			_fill_rect(base, 3, 6, 26, 4, C_GOLD)
			_fill_rect(base, 7, 3, 18, 3, C_GOLD_HI)
			_fill_rect(base, 7, 12, 3, 14, C_STONE_HI)
			_fill_rect(base, 22, 12, 3, 14, C_STONE_HI)
			_fill_rect(base, 13, 16, 6, 12, C_WOOD_DARK)
			_fill_rect(base, 12, 8, 8, 4, Color(0.88, 0.88, 0.88, 1.0))
			_fill_rect(mask, 12, 8, 8, 4, Color(1, 1, 1, 1))
		"cathedral":
			_fill_rect(base, 5, 9, 22, 19, C_STONE_HI)
			_fill_rect(base, 4, 3, 6, 25, C_IVORY)
			_fill_rect(base, 22, 3, 6, 25, C_IVORY)
			_fill_rect(base, 5, 1, 4, 3, C_GOLD_HI)
			_fill_rect(base, 23, 1, 4, 3, C_GOLD_HI)
			_fill_rect(base, 13, 10, 6, 6, C_TEAL)
			_fill_rect(base, 13, 18, 6, 10, C_WOOD_DARK)
			_fill_rect(base, 12, 6, 8, 4, Color(0.88, 0.88, 0.88, 1.0))
			_fill_rect(mask, 12, 6, 8, 4, Color(1, 1, 1, 1))
		"grand_basilica":
			_fill_rect(base, 3, 10, 26, 18, C_IVORY)
			_fill_rect(base, 8, 3, 16, 10, C_GOLD)
			_fill_rect(base, 11, 1, 10, 6, C_GOLD_HI)
			_fill_rect(base, 15, 0, 2, 3, C_IVORY)
			_fill_rect(base, 5, 12, 3, 14, C_GOLD)
			_fill_rect(base, 24, 12, 3, 14, C_GOLD)
			_fill_rect(base, 13, 15, 6, 13, C_TEAL)
			_fill_rect(base, 10, 9, 12, 4, Color(0.90, 0.90, 0.90, 1.0))
			_fill_rect(mask, 10, 9, 12, 4, Color(1, 1, 1, 1))
		"magic_school":
			# Town-Hall-grade Arcane Academy: weathered stone base, spire tower + pitched roof wing, glowing rune windows
			_fill_rect(base, 4, 15, 24, 15, C_STONE)
			_fill_rect(base, 4, 26, 24, 4, C_STONE_DARK)
			_fill_rect(base, 24, 15, 4, 15, C_STONE_DARK)
			for sx in [6, 11, 18, 23]:
				base.set_pixel(sx, 27, C_ROCK_DEEP)
				base.set_pixel(sx + 1, 28, C_STONE_HI)
			# Left spire tower (shaded purple-stone + glowing crystal finial)
			_fill_rect(base, 4, 8, 9, 19, C_ARCANE_DARK)
			_fill_rect(base, 5, 9, 5, 17, C_ARCANE)
			_fill_rect(base, 11, 8, 2, 19, C_ROCK_DEEP)
			_fill_rect(base, 6, 4, 5, 4, C_ARCANE)
			_fill_rect(base, 7, 2, 3, 4, C_ARCANE_HI)
			base.set_pixel(8, 3, C_IVORY)
			# Spire glowing slit window
			_fill_rect(base, 7, 13, 3, 5, C_TEAL)
			base.set_pixel(8, 14, C_IVORY)
			# Right hall wing with pitched faction-masked roof, timber framing & arched rune door
			_fill_rect(base, 13, 16, 14, 11, C_SAND_DARK)
			_fill_rect(base, 13, 16, 2, 11, C_WOOD_DARK)
			_fill_rect(base, 25, 16, 2, 11, C_WOOD_DARK)
			_fill_rect(base, 17, 20, 6, 10, C_WOOD_DARK)
			_fill_rect(base, 18, 21, 4, 8, C_ARCANE_DARK)
			_fill_rect(base, 19, 22, 2, 5, C_ARCANE_HI)
			_fill_rect(base, 23, 18, 2, 3, C_GOLD_HI)
			for row in range(6):
				var rx: int = 13 + maxi(0, 3 - row)
				var rw: int = mini(16, 10 + row * 2)
				var sh: float = 0.92 - float(row) * 0.05
				_fill_rect(base, rx, 10 + row, rw, 1, Color(sh, sh, sh, 1.0))
				_fill_rect(mask, rx, 10 + row, rw, 1, Color(1, 1, 1, 1))
		"school":
			# Town-Hall-grade Village Schoolhouse: stone foundation, warm timber/plaster walls, glowing windows, pitched roof + bell cupola
			_fill_rect(base, 4, 15, 24, 15, C_SAND)
			_fill_rect(base, 4, 26, 24, 4, C_STONE)
			_fill_rect(base, 4, 28, 24, 2, C_STONE_DARK)
			for sx in [6, 10, 15, 20, 24]:
				base.set_pixel(sx, 27, C_STONE_DARK)
				base.set_pixel(sx + 1, 26, C_STONE_HI)
			# Timber beams & warm plaster shading
			_fill_rect(base, 4, 15, 2, 11, C_WOOD_DARK)
			_fill_rect(base, 11, 15, 1, 11, C_WOOD)
			_fill_rect(base, 20, 15, 1, 11, C_WOOD)
			_fill_rect(base, 26, 15, 2, 11, C_WOOD_DARK)
			_fill_rect(base, 22, 15, 4, 11, C_SAND_DARK)
			# Framed glowing windows + warm arched double doors
			_fill_rect(base, 6, 17, 4, 5, C_WOOD_DARK)
			_fill_rect(base, 7, 18, 2, 3, C_GOLD_HI)
			_fill_rect(base, 22, 17, 4, 5, C_WOOD_DARK)
			_fill_rect(base, 23, 18, 2, 3, C_GOLD_HI)
			_fill_rect(base, 13, 19, 6, 11, C_WOOD_DARK)
			_fill_rect(base, 14, 20, 4, 9, C_WOOD)
			_fill_rect(base, 15, 21, 2, 3, C_FIRE)
			# Shaded pitched faction roof
			for row in range(8):
				var rx: int = 11 - row
				var rw: int = 10 + row * 2
				var sh: float = 0.94 - float(row) * 0.045
				_fill_rect(base, rx, 7 + row, rw, 1, Color(sh, sh, sh, 1.0))
				_fill_rect(mask, rx, 7 + row, rw, 1, Color(1, 1, 1, 1))
			# Brass bell cupola on peak
			_fill_rect(base, 14, 3, 4, 4, C_WOOD_DARK)
			_fill_rect(base, 15, 4, 2, 2, C_GOLD_HI)
			_fill_rect(base, 13, 2, 6, 2, C_GOLD)
		"church":
			# Town-Hall-grade Stone Church: stepped stone base, stained-glass glow, pitched faction roof & centered bell steeple
			_fill_rect(base, 5, 15, 22, 15, C_STONE_HI)
			_fill_rect(base, 5, 26, 22, 4, C_STONE)
			_fill_rect(base, 5, 28, 22, 2, C_STONE_DARK)
			_fill_rect(base, 23, 15, 4, 15, C_STONE)
			for sx in [7, 12, 19, 23]:
				base.set_pixel(sx, 27, C_STONE_DARK)
			# Stained-glass windows & arched timber door
			_fill_rect(base, 7, 18, 4, 5, C_WOOD_DARK)
			_fill_rect(base, 8, 19, 2, 3, C_GOLD_HI)
			_fill_rect(base, 21, 18, 4, 5, C_WOOD_DARK)
			_fill_rect(base, 22, 19, 2, 3, C_GOLD_HI)
			_fill_rect(base, 13, 19, 6, 11, C_WOOD_DARK)
			_fill_rect(base, 14, 20, 4, 9, C_WOOD)
			_fill_rect(base, 15, 21, 2, 3, C_TEAL)
			# Shaded pitched faction roof
			for row in range(6):
				var rx: int = 10 - row
				var rw: int = 12 + row * 2
				var sh: float = 0.92 - float(row) * 0.05
				_fill_rect(base, rx, 9 + row, rw, 1, Color(sh, sh, sh, 1.0))
				_fill_rect(mask, rx, 9 + row, rw, 1, Color(1, 1, 1, 1))
			# Centered stone steeple + golden sun crest
			_fill_rect(base, 13, 4, 6, 7, C_IVORY)
			_fill_rect(base, 17, 4, 2, 7, C_STONE)
			_fill_rect(base, 15, 6, 2, 3, C_GOLD_HI)
			_fill_rect(base, 15, 1, 2, 3, C_GOLD_HI)
			_fill_rect(base, 14, 2, 4, 1, C_GOLD_HI)
		_:
			return _build_house_textures()

	_apply_1px_outline(base, C_OUTLINE)
	return {
		"base": load_or_make_texture("res://assets/sprites/buildings/%s.png" % b_id, base),
		"mask": load_or_make_texture("res://assets/sprites/buildings/%s_mask.png" % b_id, mask),
	}
