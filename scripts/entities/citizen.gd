class_name Citizen
extends Node2D

## Autonomous WorldBox-style citizen & Tech/Magic/Faith specialist unit.
## Supports workers, soldiers, swordsmen, archers, AoE pyromancers, summoned stone golems
## (tank + 2x builder), healing-aura priests, and devotion-scaled templars/paladins.

const TEAM_SHADER: Shader = preload("res://assets/shaders/team_tint.gdshader")

enum ControlMode { AUTO, MANUAL }
enum State { IDLE, MOVING, HARVESTING, DELIVERING, BUILDING, CHANNELING, FIGHTING, EATING }

const CARGO_COLORS: Dictionary = {
	"food": Color("d13b40"),
	"wood": Color("8a5a3b"),
	"stone": Color("c2c7cc"),
	"ore": Color("8b939c"),
	"oil": Color("2a232b"),
	"mana": Color("e68cf7"),
	"devotion": Color("ffdf73"),
}

const CITIZEN_NAMES: Array[String] = [
	"Alden", "Bram", "Cora", "Daria", "Elowen", "Finn", "Garrick", "Hilda",
	"Ivo", "Jora", "Kael", "Lyra", "Maren", "Nolan", "Orin", "Petra",
	"Quinn", "Rowan", "Sera", "Tamsin", "Ulric", "Veda", "Wren", "Yara",
	"Zane", "Anya", "Bryn", "Cedric", "Dora", "Eamon", "Freya", "Gideon",
	"Hal", "Iris", "Jude", "Kira", "Leif", "Mira", "Nora", "Owen",
]

var citizen_id: int = 0
var citizen_name: String = ""
var has_stone_tools_sample: bool = false
var has_torch_sample: bool = false
var is_tame_sample: bool = false
var _chat_bubble_timer: float = 0.0
var _chat_check_timer: float = 0.0
var civ: Civilization
var world_map: WorldMap
var projectile_pool: ProjectilePool
var all_civs_ref: Array = []

## "worker", "soldier", "swordsman", "archer", "pyromancer", "stone_golem", "priest", "templar"
var role: String = "worker"
var hp: float = 100.0
var max_hp: float = 100.0
var hunger: float = 100.0
var stamina: float = 100.0
var is_starving: bool = false
var move_speed: float = 46.0

var attack_damage: float = 7.0
var attack_range: float = 20.0
var attack_cooldown: float = 1.05
var splash_radius: float = 0.0

var carry_type: String = ""
var carry_amount: int = 0
var carry_capacity: int = 5

var control_mode: ControlMode = ControlMode.AUTO
var state: State = State.IDLE
var is_selected: bool = false
var show_individual_path: bool = true

var current_path: PackedVector2Array = PackedVector2Array()
var path_index: int = 0

var target_cell: Vector2i = Vector2i(-1, -1)
var assigned_resource_key: String = ""
var claimed_cell: Vector2i = Vector2i(-1, -1)
var target_building: Node2D = null
var delivery_target: Node2D = null
var fetch_source_shed: Node2D = null
var fetch_resource_key: String = ""
var combat_target: Node2D = null

var manual_order_type: String = "" # "move", "harvest", "build", "channel", "attack"
var manual_resource_key: String = ""
var manual_hold_timer: float = 0.0

var _ai_timer: float = 0.0
var _redraw_timer: float = 0.0
var _occupied_cell: Vector2i = Vector2i(-1, -1)
var _cached_terrain_cell: Vector2i = Vector2i(-999, -999)
var _cached_terrain_mult: float = 1.0
var _cached_speed_mult: float = 1.0
var _cached_end_factor: float = 0.78
var managed_by_game_manager: bool = false
var cached_nearest_enemy: Node2D = null
var cached_nearest_enemy_dist_sq: float = INF
var _last_weapon_facing: float = 0.0
var _action_timer: float = 0.0
var _attack_timer: float = 0.0
var _heal_aura_timer: float = 0.0
var _heal_count_accum: int = 0
var _priest_fp_timer: float = 0.0
var _explore_eureka_timer: float = 0.0
var inspired_timer: float = 0.0
var stun_timer: float = 0.0
var slow_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _hit_knock_offset: Vector2 = Vector2.ZERO
var _anim_phase: float = 0.0
var _sprite: Sprite2D
var _shader_mat: ShaderMaterial
static var _shared_role_materials: Dictionary = {}
var _weapon_pivot: Node2D
var _weapon_sprite: Sprite2D
var _offhand_pivot: Node2D
var _offhand_sprite: Sprite2D
var _tool_pivot: Node2D
var _tool_sprite: Sprite2D
var _active_tool_key: String = ""
var _weapon_base_pivot: Vector2 = Vector2(4.0, -5.0)
var _offhand_base_pivot: Vector2 = Vector2(-4.0, -5.0)
var _weapon_style: String = ""
var _attack_anim_timer: float = 0.0
var _attack_anim_duration: float = 0.28
var _attack_anim_dir: Vector2 = Vector2.RIGHT

## Phase 6D & 7B Hidden 10-Stat Profile + Wild Magic & Arcane Affinity
var birth_stats: Dictionary = {}
var stats: Dictionary = {}
var innate_affinity: float = 0.0
var trained_affinity: float = 0.0
var personal_mana: float = 0.0
var max_personal_mana: float = 0.0
var mana_regen: float = 0.0
var known_spells: Array[Dictionary] = []
var total_spells_cast: int = 0
var _spell_cast_timer: float = 0.0
var _discovery_cooldown: float = 0.0
var _passdown_timer: float = 0.0
var _tell_timer: float = 0.0
var _magic_rng := RandomNumberGenerator.new()


func setup(
	p_id: int,
	p_civ: Civilization,
	p_world: WorldMap,
	spawn_pos: Vector2,
	textures: Dictionary,
	p_pool: ProjectilePool = null,
	p_all_civs: Array = [],
	p_role: String = "worker"
) -> void:
	citizen_id = p_id
	civ = p_civ
	world_map = p_world
	projectile_pool = p_pool
	all_civs_ref = p_all_civs
	global_position = spawn_pos
	_ai_timer = float(citizen_id % 6) * 0.02

	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)

	if _weapon_pivot == null:
		_weapon_pivot = Node2D.new()
		_weapon_pivot.name = "WeaponPivot"
		_weapon_pivot.z_index = 1
		_sprite.add_child(_weapon_pivot)
		_weapon_sprite = Sprite2D.new()
		_weapon_sprite.name = "WeaponSprite"
		_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_weapon_pivot.add_child(_weapon_sprite)

	if _offhand_pivot == null:
		_offhand_pivot = Node2D.new()
		_offhand_pivot.name = "OffhandPivot"
		_offhand_pivot.z_index = 1
		_sprite.add_child(_offhand_pivot)
		_offhand_sprite = Sprite2D.new()
		_offhand_sprite.name = "OffhandSprite"
		_offhand_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_offhand_pivot.add_child(_offhand_sprite)

	if _tool_pivot == null:
		_tool_pivot = Node2D.new()
		_tool_pivot.name = "WorkToolPivot"
		_tool_pivot.z_index = 2
		_sprite.add_child(_tool_pivot)
		_tool_sprite = Sprite2D.new()
		_tool_sprite.name = "WorkToolSprite"
		_tool_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_tool_sprite.offset = Vector2(0.0, -4.0)
		_tool_sprite.visible = false
		_tool_pivot.add_child(_tool_sprite)

	_sprite.offset = Vector2(0, -6)

	_magic_rng.seed = int(citizen_id * 9973 + 1337)
	_ai_timer = float(citizen_id % 11) * 0.03 # Stagger AI ticks across frames for smooth 100+ unit FPS
	_redraw_timer = float(citizen_id % 7) * 0.022
	var name_idx: int = abs(int(citizen_id * 7 + (civ.civ_id.hash() if civ != null else 0))) % CITIZEN_NAMES.size()
	citizen_name = CITIZEN_NAMES[name_idx]
	init_magic_profile()
	apply_role(p_role, textures)
	if world_map != null:
		var start_c: Vector2i = world_map.world_to_cell(global_position)
		var free_c: Vector2i = world_map.find_nearest_free_unit_cell(start_c, self, 5)
		if free_c.x >= 0:
			global_position = world_map.cell_to_world(free_c)
			world_map.claim_unit_cell(self, free_c, _occupied_cell)
			_occupied_cell = free_c


func _exit_tree() -> void:
	if world_map != null and _occupied_cell.x >= 0:
		world_map.release_unit_cell(self, _occupied_cell)
		_occupied_cell = Vector2i(-1, -1)


static func _get_shared_role_material(team_color: Color, role_id: String, mask_tex: Texture2D) -> ShaderMaterial:
	var key: String = "%s_%s" % [team_color.to_html(false), role_id]
	if _shared_role_materials.has(key):
		return _shared_role_materials[key]
	var mat := ShaderMaterial.new()
	mat.shader = TEAM_SHADER
	mat.set_shader_parameter("team_color", team_color)
	mat.set_shader_parameter("mask_tex", mask_tex)
	mat.set_shader_parameter("has_mask", mask_tex != null)
	_shared_role_materials[key] = mat
	return mat


func apply_role(new_role: String, textures: Dictionary) -> void:
	role = new_role
	var base_tex: Texture2D = textures["base"]
	var mask_tex: Texture2D = textures["mask"]
	if _sprite != null:
		_sprite.texture = base_tex
		var team_col: Color = civ.banner_color if civ != null else Color.WHITE
		_shader_mat = _get_shared_role_material(team_col, new_role, mask_tex)
		_sprite.material = _shader_mat

	var weapon_tex: Texture2D = textures.get("weapon", null)
	var offhand_tex: Texture2D = textures.get("offhand", null)
	_weapon_base_pivot = textures.get("weapon_pivot", Vector2(4.0, -5.0))
	_offhand_base_pivot = textures.get("offhand_pivot", Vector2(-4.0, -5.0))
	_weapon_style = str(textures.get("weapon_style", ""))
	if _weapon_sprite != null:
		_weapon_sprite.texture = weapon_tex
		_weapon_sprite.visible = (weapon_tex != null)
	if _offhand_sprite != null:
		_offhand_sprite.texture = offhand_tex
		_offhand_sprite.visible = (offhand_tex != null)
	_attack_anim_timer = 0.0
	_update_weapon_transform(0.0)

	refresh_stats_from_civ(true)

	if role != "worker":
		_release_claim()
		target_building = null
		assigned_resource_key = ""
		if control_mode == ControlMode.AUTO:
			state = State.IDLE
	queue_redraw()


func refresh_stats_from_civ(refill_hp: bool = false) -> void:
	var old_max: float = max_hp
	var speed_mult: float = 1.0
	if civ != null and (civ.has_unlock("engineering") or civ.has_tech("railways")):
		speed_mult *= 1.20
	if civ != null and civ.has_tech("hunting"):
		speed_mult *= 1.10
	var range_mult: float = 1.15 if (civ != null and civ.has_tech("radio")) else 1.0
	var plasma_mult: float = 1.30 if (civ != null and civ.has_tech("plasma_weapons")) else 1.0
	var breed_mult: float = 1.15 if (civ != null and civ.has_tech("selective_breeding")) else 1.0
	carry_capacity = 21 if role == "wagon" else (7 if (civ != null and civ.has_tech("the_wheel")) else 5)

	var magitek: bool = civ != null and civ.has_synergy("magitek")
	var crusader: bool = civ != null and civ.has_synergy("crusader_order")
	var divine_av: bool = civ != null and civ.has_unlock("divine_avatar")
	var astral: bool = civ != null and civ.has_unlock("astral_mastery")
	var woodworking: bool = civ != null and civ.has_unlock("woodworking")

	splash_radius = 0.0
	match role:
		"spearman":
			max_hp = 130.0
			attack_damage = 13.0 + (5.0 if magitek else 0.0)
			attack_range = 24.0
			attack_cooldown = 0.92
			move_speed = 48.0 * speed_mult
		"hunter":
			max_hp = 95.0
			attack_damage = 10.0
			attack_range = 86.0 * range_mult
			attack_cooldown = 1.15
			move_speed = 51.0 * speed_mult
		"soldier":
			max_hp = 150.0
			attack_damage = 16.0 + (5.0 if magitek else 0.0)
			attack_range = 22.0
			attack_cooldown = 0.90
			move_speed = 48.0 * speed_mult
		"swordsman":
			max_hp = 185.0
			attack_damage = 22.0 + (5.0 if magitek else 0.0)
			attack_range = 22.0
			attack_cooldown = 0.88
			move_speed = 49.0 * speed_mult
		"archer":
			max_hp = 105.0
			attack_damage = 13.5 if woodworking else 11.0
			attack_range = 92.0 * range_mult
			attack_cooldown = 1.12
			move_speed = 50.0 * speed_mult
		"knight":
			max_hp = 245.0 * breed_mult
			attack_damage = 28.0 + (5.0 if magitek else 0.0)
			attack_range = 24.0
			attack_cooldown = 0.86
			move_speed = 58.0 * speed_mult * breed_mult
		"crossbowman":
			max_hp = 130.0
			attack_damage = 18.0
			attack_range = 104.0 * range_mult
			attack_cooldown = 1.18
			move_speed = 48.0 * speed_mult
		"catapult":
			max_hp = 220.0
			attack_damage = 34.0
			attack_range = 128.0 * range_mult
			attack_cooldown = 2.10
			splash_radius = 30.0
			move_speed = 34.0 * speed_mult
		"musketeer":
			max_hp = 210.0
			attack_damage = 30.0
			attack_range = 100.0 * range_mult
			attack_cooldown = 1.15
			move_speed = 50.0 * speed_mult
		"cannon":
			max_hp = 260.0
			attack_damage = 44.0
			attack_range = 136.0 * range_mult
			attack_cooldown = 2.20
			splash_radius = 34.0
			move_speed = 35.0 * speed_mult
		"rifleman":
			max_hp = 240.0
			attack_damage = 36.0
			attack_range = 118.0 * range_mult
			attack_cooldown = 0.92
			move_speed = 52.0 * speed_mult
		"tank":
			max_hp = 380.0
			attack_damage = 52.0
			attack_range = 132.0 * range_mult
			attack_cooldown = 1.85
			splash_radius = 32.0
			move_speed = 44.0 * speed_mult
		"plasma_trooper":
			max_hp = 300.0
			attack_damage = 48.0 * plasma_mult
			attack_range = 126.0 * range_mult
			attack_cooldown = 0.82
			move_speed = 55.0 * speed_mult
		"mech":
			max_hp = 480.0
			attack_damage = 64.0 * plasma_mult
			attack_range = 138.0 * range_mult
			attack_cooldown = 1.45
			splash_radius = 36.0
			move_speed = 46.0 * speed_mult
		"pyromancer":
			max_hp = 95.0
			attack_damage = 25.2 if astral else 18.0
			attack_range = 104.0 * range_mult
			attack_cooldown = 1.35
			splash_radius = 39.0 if astral else 28.0
			move_speed = 47.0 * speed_mult
		"stone_golem":
			max_hp = 360.0 if magitek else 280.0
			attack_damage = 32.0 if magitek else 24.0
			attack_range = 24.0
			attack_cooldown = 1.20
			move_speed = 38.0 * speed_mult
		"priest":
			max_hp = 125.0 if divine_av else 100.0
			attack_damage = 9.0
			attack_range = 88.0 * range_mult
			attack_cooldown = 1.25
			move_speed = 47.0 * speed_mult
		"templar":
			var base_t_hp: float = 250.0 if crusader else 195.0
			max_hp = base_t_hp * (1.25 if divine_av else 1.0)
			attack_damage = (28.0 if crusader else 20.0) + (5.0 if magitek else 0.0)
			attack_range = 22.0
			attack_cooldown = 0.90
			move_speed = 49.0 * speed_mult
		"radiant_avatar":
			max_hp = 420.0
			attack_damage = 38.0
			attack_range = 42.0
			attack_cooldown = 0.85
			splash_radius = 22.0
			move_speed = 54.0 * speed_mult
		"scout":
			max_hp = 85.0
			attack_damage = 0.0
			attack_range = 0.0
			attack_cooldown = 1.0
			move_speed = 56.0 * speed_mult
		"clubman":
			max_hp = 105.0
			attack_damage = 11.0
			attack_range = 20.0
			attack_cooldown = 1.00
			move_speed = 48.0 * speed_mult
		"slingshotter":
			max_hp = 85.0
			attack_damage = 8.5
			attack_range = 86.0 * range_mult
			attack_cooldown = 0.78
			move_speed = 50.0 * speed_mult
		"wood_shield":
			max_hp = 185.0
			attack_damage = 9.0
			attack_range = 20.0
			attack_cooldown = 1.15
			move_speed = 41.0 * speed_mult
		"torchbearer":
			max_hp = 95.0
			attack_damage = 12.0
			attack_range = 20.0
			attack_cooldown = 0.90
			move_speed = 54.0 * speed_mult
		"shaman":
			max_hp = 85.0
			attack_damage = 0.0
			attack_range = 0.0
			attack_cooldown = 1.0
			move_speed = 49.0 * speed_mult
		"dog":
			max_hp = 75.0 * breed_mult
			attack_damage = 11.0
			attack_range = 18.0
			attack_cooldown = 0.72
			move_speed = 62.0 * speed_mult * breed_mult
		"horseman":
			max_hp = 155.0 * breed_mult
			attack_damage = 17.0
			attack_range = 22.0
			attack_cooldown = 0.88
			move_speed = 64.0 * speed_mult * breed_mult
		"chariot":
			max_hp = 195.0 * breed_mult
			attack_damage = 22.0
			attack_range = 84.0 * range_mult
			attack_cooldown = 1.05
			move_speed = 66.0 * speed_mult * breed_mult
		"wagon":
			max_hp = 160.0 * breed_mult
			attack_damage = 0.0
			attack_range = 0.0
			attack_cooldown = 1.0
			move_speed = 54.0 * speed_mult * breed_mult
		_:
			max_hp = 100.0
			attack_damage = 7.0 + (5.0 if magitek else 0.0)
			attack_range = 20.0
			attack_cooldown = 1.10
			move_speed = 46.0 * speed_mult

	if is_tame_sample:
		max_hp = roundf(max_hp * 0.55)
		attack_damage = roundf(attack_damage * 0.55)
	if has_torch_sample:
		attack_damage += 2.0

	if _sprite != null:
		_sprite.modulate.a = 0.78 if role == "scout" else 1.0

	if refill_hp:
		hp = max_hp
	elif max_hp > old_max:
		hp = minf(max_hp, hp + (max_hp - old_max))
	queue_redraw()


func _process(delta: float) -> void:
	if not managed_by_game_manager:
		tick_citizen(delta)


func tick_citizen(delta: float) -> void:
	if world_map == null or civ == null:
		return

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		_hit_knock_offset = _hit_knock_offset.lerp(Vector2.ZERO, minf(1.0, delta * 18.0))
		if _sprite != null:
			_sprite.self_modulate = Color(2.0, 2.0, 2.0, 1.0) if _hit_flash_timer > 0.0 else Color.WHITE
			if _hit_flash_timer <= 0.0:
				_hit_knock_offset = Vector2.ZERO
			_sprite.offset = Vector2(0, -6) + _hit_knock_offset

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
	if inspired_timer > 0.0:
		inspired_timer = maxf(0.0, inspired_timer - delta)
	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		_anim_phase += delta * 9.0
		if _sprite != null:
			_sprite.position = Vector2(sin(_anim_phase * 2.5) * 1.4, 0.0)
		queue_redraw()
		return

	match state:
		State.MOVING, State.DELIVERING:
			_step_movement(delta)
			_anim_phase += delta * 12.0
			if _sprite != null:
				_sprite.position = Vector2(0.0, -absf(sin(_anim_phase)) * 1.5)
			if _tool_sprite != null and _tool_sprite.visible:
				_tool_sprite.visible = false
		State.HARVESTING:
			_action_timer += delta
			_anim_phase += delta * 10.0
			if _sprite != null:
				_sprite.position = Vector2(sin(_anim_phase) * 1.2, 0.0)
			_update_work_tool_visual()
			if _action_timer >= 0.85:
				_action_timer = 0.0
				_perform_harvest_tick()
		State.BUILDING:
			_action_timer += delta
			_anim_phase += delta * 11.0
			if _sprite != null:
				_sprite.position = Vector2(sin(_anim_phase) * 1.3, -absf(cos(_anim_phase)) * 0.8)
			_update_work_tool_visual()
			if _action_timer >= 0.75:
				_action_timer = 0.0
				_perform_build_tick()
		State.CHANNELING:
			_action_timer += delta
			_anim_phase += delta * 5.0
			if _sprite != null:
				_sprite.position = Vector2(0.0, -absf(sin(_anim_phase)) * 1.2)
			_update_work_tool_visual()
			if _action_timer >= 2.0:
				_action_timer = 0.0
				_perform_channel_tick()
		State.FIGHTING:
			_step_fighting(delta)
			if _tool_sprite != null and _tool_sprite.visible:
				_tool_sprite.visible = false
		_:
			if _sprite != null and _sprite.position != Vector2.ZERO:
				_sprite.position = Vector2.ZERO
			if _tool_sprite != null and _tool_sprite.visible:
				_tool_sprite.visible = false

	_ai_timer += delta
	if _ai_timer >= 0.35:
		var slow_dt: float = _ai_timer
		_ai_timer = 0.0
		if not _tick_slow_systems(slow_dt):
			return
		_evaluate_ai_tick()

	if _attack_anim_timer > 0.0 or _hit_flash_timer > 0.0:
		_update_weapon_transform(delta)
	elif _weapon_pivot != null:
		var cur_face: float = -1.0 if (_sprite != null and _sprite.flip_h) else 1.0
		if cur_face != _last_weapon_facing:
			_last_weapon_facing = cur_face
			_update_weapon_transform(0.0)


func _tick_slow_systems(dt: float) -> bool:
	if _spell_cast_timer > 0.0:
		_spell_cast_timer = maxf(0.0, _spell_cast_timer - dt)
	if _discovery_cooldown > 0.0:
		_discovery_cooldown = maxf(0.0, _discovery_cooldown - dt)

	if state == State.MOVING and civ != null:
		_explore_eureka_timer += dt
		if _explore_eureka_timer >= 4.5:
			_explore_eureka_timer = 0.0
			civ.record_eureka_action("explore_tile", self)

	# Veteran mages idling near friendly novices occasionally pass down a spell
	if state == State.IDLE and max_personal_mana > 0.0 and known_spells.size() >= 2:
		_passdown_timer += dt
		if _passdown_timer >= 8.0:
			_passdown_timer = 0.0
			_try_pass_spell_to_nearby_novice()

	# Stamina / Fatigue drain & recovery (mitigated by cached Endurance factor)
	if state == State.HARVESTING or state == State.BUILDING or state == State.FIGHTING:
		stamina = maxf(0.0, stamina - 2.6 * _cached_end_factor * dt)
	else:
		stamina = minf(100.0, stamina + 5.5 * dt)

	# Language Idea: idle citizens chatting near Town Hall show tiny speech-bubble emotes (redrawn at ~3 Hz, not 60 Hz)
	if _chat_bubble_timer > 0.0:
		_chat_bubble_timer = maxf(0.0, _chat_bubble_timer - dt)
		queue_redraw()
	elif state == State.IDLE and civ != null and civ.has_tech("language"):
		_chat_check_timer += dt
		if _chat_check_timer >= 3.2:
			_chat_check_timer = 0.0
			var near_hall: bool = global_position.distance_squared_to(civ.get_drop_off_world_pos()) <= 9216.0
			if near_hall and _magic_rng.randf() < 0.30:
				_chat_bubble_timer = 2.6
				queue_redraw()

	# Indirect visual tells: high-Faith idle shimmer & high-Magic crystal spark
	_tell_timer += dt
	if _tell_timer >= 3.8:
		_tell_timer = 0.0
		if projectile_pool != null:
			if state == State.IDLE and get_stat("faith") >= 74.0:
				projectile_pool.spawn_burst(global_position + Vector2(0, -8), 8.0, Color("ffdf73"))
			elif get_stat("magic_aptitude") >= 65.0 and world_map != null:
				var near_ley: Vector2i = world_map.find_nearest_resource(world_map.world_to_cell(global_position), "mana", 5, {})
				if near_ley.x >= 0:
					projectile_pool.spawn_burst(global_position + Vector2(0, -8), 8.0, Color("e68cf7"))

	# Inherent personal mana regeneration & autonomous spellcasting for magic-capable citizens
	if max_personal_mana > 0.0:
		if personal_mana < max_personal_mana:
			personal_mana = minf(max_personal_mana, personal_mana + mana_regen * dt)
		if _spell_cast_timer <= 0.0 and not known_spells.is_empty():
			_try_auto_cast_spell()

	# Constructs, Vehicles & Radiant Avatars do not hunger
	if role == "stone_golem" or role == "radiant_avatar" or role == "tank" or role == "mech" or role == "catapult" or role == "cannon":
		hunger = 100.0
		is_starving = false
	else:
		is_starving = (civ != null and civ.is_starving())
		if is_starving:
			hunger = maxf(0.0, hunger - 2.5 * dt)
			var resolve_mitigation: float = 1.0 - (get_stat("resolve") / 160.0)
			var fire_mit: float = 0.65 if (civ != null and civ.has_tech("controlled_fire")) else 1.0
			hp -= 2.2 * clampf(resolve_mitigation, 0.35, 1.0) * fire_mit * dt
			queue_redraw()
			if hp <= 0.0:
				take_damage(999.0, null)
				return false
		else:
			hunger = minf(100.0, hunger + 4.0 * dt)
			if hp < max_hp and state != State.FIGHTING:
				hp = minf(max_hp, hp + 1.2 * dt)

	# Priest passive healing aura + Faith Point devotion
	if role == "priest":
		_heal_aura_timer += dt
		if _heal_aura_timer >= 1.25:
			_heal_aura_timer = 0.0
			_perform_priest_heal_pulse()
		_priest_fp_timer += dt
		if _priest_fp_timer >= 6.0:
			_priest_fp_timer = 0.0
			civ.add_faith_points(0.6, "priest_prayer")
	elif role == "shaman":
		_heal_aura_timer += dt
		if _heal_aura_timer >= 8.0:
			_heal_aura_timer = 0.0
			_perform_shaman_support_pulse()
	return true


func trigger_attack_animation(aim_dir: Vector2) -> void:
	_attack_anim_timer = _attack_anim_duration
	_attack_anim_dir = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2.RIGHT


func _update_weapon_transform(delta: float) -> void:
	if _weapon_pivot == null or _offhand_pivot == null:
		return
	var facing: float = -1.0 if (_sprite != null and _sprite.flip_h) else 1.0
	if _weapon_sprite != null:
		_weapon_sprite.flip_h = (facing < 0.0)
	if _offhand_sprite != null:
		_offhand_sprite.flip_h = (facing < 0.0)

	var w_pos := Vector2(_weapon_base_pivot.x * facing, _weapon_base_pivot.y) + _hit_knock_offset
	var o_pos := Vector2(_offhand_base_pivot.x * facing, _offhand_base_pivot.y) + _hit_knock_offset
	var w_rot: float = 0.0
	var o_rot: float = 0.0

	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
		var t: float = clampf(1.0 - (_attack_anim_timer / maxf(0.01, _attack_anim_duration)), 0.0, 1.0)
		match _weapon_style:
			"thrust":
				# Pull back briefly, then jab forward along facing
				var jab: float = -1.5 * (t / 0.25) if t < 0.25 else (5.0 * sin(((t - 0.25) / 0.75) * PI))
				w_pos.x += jab * facing
				w_rot = facing * 1.15 * sin(t * PI)
			"swing":
				# Wind up, then arc downward through the strike; shield braces forward
				var swing_a: float = lerpf(-0.75, 1.25, sin(t * PI))
				w_rot = swing_a * facing
				w_pos.x += 1.8 * sin(t * PI) * facing
				o_pos.x += 1.5 * sin(t * PI) * facing
			"ranged":
				# Draw / snap recoil on release
				var kick: float = sin(t * PI)
				w_pos.x -= 1.5 * kick * facing
				w_rot = -0.28 * kick * facing
			"gun":
				# Crisp muzzle kickback
				var recoil: float = sin(t * PI)
				w_pos.x -= 2.2 * recoil * facing
				w_rot = -0.22 * recoil * facing
			"staff":
				# Raise and tilt staff forward on cast
				var cast_p: float = sin(t * PI)
				w_pos.y -= 2.2 * cast_p
				w_rot = 0.35 * cast_p * facing
			_:
				var pulse: float = sin(t * PI)
				w_pos.x += 2.0 * pulse * facing

	_weapon_pivot.position = w_pos
	_weapon_pivot.rotation = w_rot
	_offhand_pivot.position = o_pos
	_offhand_pivot.rotation = o_rot


func _perform_priest_heal_pulse() -> void:
	if civ == null:
		return
	var healed_n: int = 0
	for u_var in civ.citizens:
		if not is_instance_valid(u_var):
			continue
		var u: Node2D = u_var
		if u.global_position.distance_to(global_position) <= 76.0:
			var u_hp: float = float(u.get("hp"))
			var u_max: float = float(u.get("max_hp"))
			if u_hp < u_max and u.has_method("heal"):
				u.call("heal", 14.0)
				if projectile_pool != null:
					projectile_pool.spawn_burst(u.global_position + Vector2(0, -4), 11.0, Color("4fd1b5"))
				healed_n += 1
				_heal_count_accum += 1
				if _heal_count_accum >= 3:
					_heal_count_accum = 0
					civ.deposit_resource("devotion", 1)
				if healed_n >= 3:
					break
	if healed_n > 0:
		civ.record_eureka_action("heal_unit", self)


func _step_movement(delta: float) -> void:
	if path_index >= current_path.size():
		_on_path_arrived()
		return

	var next_pt: Vector2 = current_path[path_index]
	var to_next: Vector2 = next_pt - global_position
	var dist: float = to_next.length()
	var fatigue_mult: float = 0.85 if stamina < 15.0 else 1.0
	var starve_mult: float = 0.70 if is_starving else 1.0
	var cargo_mult: float = get_cargo_speed_multiplier() if carry_amount > 0 else 1.0
	var terrain_mult: float = get_terrain_speed_multiplier()
	var slow_mult: float = 0.55 if slow_timer > 0.0 else 1.0
	var step: float = move_speed * _cached_speed_mult * fatigue_mult * starve_mult * cargo_mult * terrain_mult * slow_mult * (1.25 if inspired_timer > 0.0 else 1.0) * delta

	# Visible arcane trail when hauling Mana Crystals
	if carry_amount > 0 and carry_type == "mana" and projectile_pool != null and _magic_rng.randf() < delta * 2.4:
		projectile_pool.spawn_burst(global_position + Vector2(0, -4), 9.0, Color("e68cf7"))

	if _sprite != null and absf(to_next.x) > 0.2:
		_sprite.flip_h = to_next.x < 0.0

	if dist <= step + 0.5:
		global_position = next_pt
		path_index += 1
		if path_index >= current_path.size():
			_on_path_arrived()
	else:
		var move_dir: Vector2 = to_next / maxf(0.001, dist)
		var next_pos: Vector2 = global_position + move_dir * step
		# O(1) tile-occupancy check: gently slide laterally around a blocker without oscillating backward
		var next_cell: Vector2i = world_map.world_to_cell(next_pos)
		if next_cell != _occupied_cell:
			var blocker: Node2D = world_map.get_unit_at_cell(next_cell)
			if blocker != null and blocker != self:
				var side_sign: float = 1.0 if (citizen_id % 2 == 0) else -1.0
				var lateral := Vector2(-move_dir.y, move_dir.x) * side_sign
				var sidestep: Vector2 = next_pos + lateral * minf(step * 0.55, 2.0)
				var side_cell: Vector2i = world_map.world_to_cell(sidestep)
				if world_map.is_in_bounds(side_cell) and world_map.is_walkable(side_cell):
					next_pos = sidestep
					next_cell = side_cell
		global_position = next_pos
		if next_cell != _occupied_cell:
			if world_map.claim_unit_cell(self, next_cell, _occupied_cell):
				_occupied_cell = next_cell


func _step_fighting(delta: float) -> void:
	if not is_instance_valid(combat_target):
		combat_target = null
		state = State.IDLE
		return

	var target_pos: Vector2 = combat_target.global_position
	var extra_reach: float = 0.0
	if combat_target.has_method("get_interaction_radius"):
		extra_reach = float(combat_target.call("get_interaction_radius")) - 12.0
	var effective_range: float = get_effective_attack_range(combat_target) + maxf(0.0, extra_reach)
	var to_target: Vector2 = target_pos - global_position
	var dist: float = to_target.length()

	if _sprite != null and absf(to_target.x) > 0.2:
		_sprite.flip_h = to_target.x < 0.0

	if dist <= effective_range:
		if _sprite != null:
			_sprite.position = Vector2.ZERO
		if _attack_timer <= 0.0:
			_attack_timer = attack_cooldown
			trigger_attack_animation(to_target)
			var is_hunt: bool = is_instance_valid(combat_target) and combat_target.is_in_group("wild_animals")
			var is_ranged_atk: bool = false
			if role == "pyromancer" and projectile_pool != null:
				is_ranged_atk = true
				projectile_pool.fire(global_position + Vector2(0, -6), combat_target, attack_damage, 160.0, Color("f07c38"), splash_radius, civ, all_civs_ref)
			elif role == "radiant_avatar" and projectile_pool != null:
				is_ranged_atk = true
				projectile_pool.fire(global_position + Vector2(0, -8), combat_target, attack_damage, 210.0, Color("ffdf73"), splash_radius, civ, all_civs_ref)
			elif (role == "catapult" or role == "cannon" or role == "tank") and projectile_pool != null:
				is_ranged_atk = true
				projectile_pool.fire(global_position + Vector2(0, -6), combat_target, attack_damage, 175.0, Color("f07c38"), splash_radius, civ, all_civs_ref)
			elif role == "mech" and projectile_pool != null:
				is_ranged_atk = true
				projectile_pool.fire(global_position + Vector2(0, -8), combat_target, attack_damage, 220.0, Color("4fd1b5"), splash_radius, civ, all_civs_ref)
			elif role == "plasma_trooper" and projectile_pool != null:
				is_ranged_atk = true
				projectile_pool.fire(global_position + Vector2(0, -6), combat_target, attack_damage, 240.0, Color("4fd1b5"))
			elif (role == "archer" or role == "hunter" or role == "slingshotter" or role == "crossbowman" or role == "musketeer" or role == "rifleman") and projectile_pool != null:
				is_ranged_atk = true
				var p_col: Color = Color("c2c7cc") if role == "slingshotter" else (Color("ffdf73") if (role == "musketeer" or role == "rifleman") else Color("f2efe9"))
				var p_spd: float = 225.0 if (role == "musketeer" or role == "rifleman") else 185.0
				projectile_pool.fire(global_position + Vector2(0, -6), combat_target, attack_damage, p_spd, p_col)
			elif role == "priest" and projectile_pool != null:
				is_ranged_atk = true
				projectile_pool.fire(global_position + Vector2(0, -6), combat_target, attack_damage, 175.0, Color("ffdf73"))
			else:
				if _sprite != null:
					_sprite.position = to_target.normalized() * 2.5
				var final_dmg: float = attack_damage * (1.30 if inspired_timer > 0.0 else 1.0)
				if role == "templar" and civ != null:
					final_dmg += minf(10.0, float(civ.stockpiles.get("devotion", 0)) * 0.1)
				if combat_target.has_method("take_damage"):
					combat_target.take_damage(final_dmg, self)
			if civ != null:
				if is_hunt:
					civ.record_eureka_action("hunt_animal", self)
				elif is_ranged_atk:
					civ.record_eureka_action("ranged_hit", self)
				else:
					civ.record_eureka_action("melee_hit", self)
	else:
		if path_index < current_path.size():
			_step_movement(delta)
			_anim_phase += delta * 12.0
			if _sprite != null:
				_sprite.position = Vector2(0.0, -absf(sin(_anim_phase)) * 1.5)
		else:
			global_position += to_target.normalized() * move_speed * delta


func _on_path_arrived() -> void:
	current_path = PackedVector2Array()
	path_index = 0
	if world_map != null:
		var arr_cell: Vector2i = world_map.world_to_cell(global_position)
		if not world_map.claim_unit_cell(self, arr_cell, _occupied_cell):
			var free_c: Vector2i = world_map.find_nearest_free_unit_cell(arr_cell, self, 5)
			if free_c.x >= 0:
				global_position = world_map.cell_to_world(free_c)
				world_map.claim_unit_cell(self, free_c, _occupied_cell)
				_occupied_cell = free_c
				if control_mode == ControlMode.MANUAL and manual_order_type == "move":
					target_cell = free_c
		else:
			_occupied_cell = arr_cell
	if is_selected:
		queue_redraw()

	if state == State.DELIVERING:
		if carry_amount > 0 and not carry_type.is_empty():
			var delivered_local: int = 0
			if is_instance_valid(delivery_target) and delivery_target != civ.town_hall and delivery_target.has_method("deliver_local_resource"):
				delivered_local = int(delivery_target.call("deliver_local_resource", carry_type, carry_amount))
			var remaining: int = carry_amount - delivered_local
			if remaining > 0:
				civ.deposit_at_capital(carry_type, remaining)
			if civ != null:
				civ.record_eureka_action("deliver_cargo", self)
			carry_amount = 0
			carry_type = ""
			delivery_target = null
			queue_redraw()
		if control_mode == ControlMode.MANUAL and manual_order_type == "harvest":
			_resume_manual_harvest()
		else:
			state = State.IDLE
		return

	if state == State.MOVING:
		if is_instance_valid(fetch_source_shed) and not fetch_resource_key.is_empty():
			var taken: int = 0
			if fetch_source_shed.has_method("take_local_resource"):
				taken = int(fetch_source_shed.call("take_local_resource", fetch_resource_key, carry_capacity))
			var f_key: String = fetch_resource_key
			fetch_source_shed = null
			fetch_resource_key = ""
			if taken > 0:
				carry_type = f_key
				carry_amount = taken
				queue_redraw()
				_start_delivering()
				return
			state = State.IDLE
			return
		if control_mode == ControlMode.MANUAL and manual_order_type == "move":
			state = State.IDLE
			manual_hold_timer = 0.0
			return
		if target_building != null and is_instance_valid(target_building):
			var reach: float = 32.0
			if target_building.has_method("get_interaction_radius"):
				reach = float(target_building.call("get_interaction_radius")) + 8.0
			if global_position.distance_to(target_building.global_position) <= reach:
				var is_built: bool = bool(target_building.get("is_constructed"))
				var chan_curr: String = str(target_building.get("channel_currency"))
				if is_built and not chan_curr.is_empty() and (manual_order_type == "channel" or float(target_building.get("hp")) >= float(target_building.get("max_hp")) * 0.95):
					state = State.CHANNELING
					_action_timer = 0.0
					return
				state = State.BUILDING
				_action_timer = 0.0
				return
		if target_cell.x >= 0 and world_map.has_resource(target_cell):
			if global_position.distance_to(world_map.cell_to_world(target_cell)) <= 26.0:
				state = State.HARVESTING
				_action_timer = 0.0
				return
		state = State.IDLE


func _evaluate_ai_tick() -> void:
	if state == State.FIGHTING:
		if not is_instance_valid(combat_target):
			combat_target = null
			state = State.IDLE
		else:
			var dist: float = global_position.distance_to(combat_target.global_position)
			if dist > attack_range + 16.0 and path_index >= current_path.size():
				_path_to_cell(world_map.world_to_cell(combat_target.global_position), State.FIGHTING)
			return

	# Urgent hunger check in AUTO mode
	if role != "stone_golem" and role != "radiant_avatar" and control_mode == ControlMode.AUTO and hunger < 35.0 and state != State.EATING and state != State.DELIVERING:
		var eaten: int = civ.consume_food(2)
		if eaten > 0:
			hunger = minf(100.0, hunger + float(eaten) * 28.0)
			queue_redraw()
			return
		if role == "worker":
			var berry_cell: Vector2i = world_map.find_nearest_resource(world_map.world_to_cell(global_position), "food", 40, civ.claimed_cells)
			if berry_cell.x >= 0:
				_assign_harvest_target(berry_cell, "food")
				return

	# Scout non-combat autonomous behavior: evade close threats, never attack
	if role == "scout" and control_mode == ControlMode.AUTO:
		var threat: Node2D = _find_nearest_enemy(44.0)
		if threat != null and world_map != null:
			var away: Vector2 = (global_position - threat.global_position).normalized()
			if away == Vector2.ZERO:
				away = Vector2.RIGHT
			var flee_cell: Vector2i = world_map.find_nearest_walkable(world_map.world_to_cell(global_position + away * 72.0), global_position, 5)
			if flee_cell.x >= 0:
				_path_to_cell(flee_cell, State.MOVING)
		return

	# Military & Specialist autonomous behavior
	if role != "worker" and control_mode == ControlMode.AUTO:
		var enemy: Node2D = _find_nearest_enemy(130.0)
		if enemy != null:
			target_building = null
			combat_target = enemy
			_path_to_cell(world_map.world_to_cell(enemy.global_position), State.FIGHTING)
			return
		# Stone Golems help construct nearby unfinished blueprints when no enemies are near!
		if role == "stone_golem" and state == State.IDLE:
			var b_job: Node2D = civ.get_unfinished_or_damaged_building(global_position)
			if b_job != null:
				_assign_build_target(b_job)
				return
		if civ.under_attack_timer > 0.0:
			if global_position.distance_to(civ.last_attack_pos) > 36.0 and state == State.IDLE:
				_path_to_cell(world_map.world_to_cell(civ.last_attack_pos), State.MOVING)
			return
		if civ.raid_active:
			if global_position.distance_to(civ.raid_target_pos) > 48.0 and state == State.IDLE:
				_path_to_cell(world_map.world_to_cell(civ.raid_target_pos), State.MOVING)
			return
		var home_pos: Vector2 = civ.get_drop_off_world_pos()
		if global_position.distance_to(home_pos) > 96.0 and state == State.IDLE:
			_path_to_cell(civ.home_cell, State.MOVING)
		return

	# Worker self-defense
	if role == "worker" and control_mode == ControlMode.AUTO and state != State.DELIVERING:
		var close_enemy: Node2D = _find_nearest_enemy(32.0)
		if close_enemy != null:
			combat_target = close_enemy
			state = State.FIGHTING
			return

	# Worker idle / job pickup
	if state == State.IDLE:
		if carry_amount >= carry_capacity:
			_start_delivering()
			return
		if control_mode == ControlMode.AUTO:
			var job: Dictionary = civ.request_job(self, world_map)
			if not job.is_empty():
				var job_type: String = str(job.get("type", "harvest"))
				if job_type == "build":
					var b: Node2D = job["building"]
					if is_instance_valid(b):
						_assign_build_target(b)
				elif job_type == "channel":
					var cb: Node2D = job["building"]
					if is_instance_valid(cb):
						_assign_channel_target(cb)
				elif job_type == "fetch_shed":
					var sh: Node2D = job["shed"]
					var fk: String = str(job["key"])
					if is_instance_valid(sh):
						_assign_fetch_from_shed(sh, fk)
				else:
					var cell: Vector2i = job["cell"]
					var key: String = str(job["key"])
					_assign_harvest_target(cell, key)
		elif control_mode == ControlMode.MANUAL:
			if manual_order_type == "harvest":
				_resume_manual_harvest()
			elif manual_order_type == "build":
				if target_building != null and is_instance_valid(target_building) and (not bool(target_building.get("is_constructed")) or float(target_building.get("hp")) < float(target_building.get("max_hp"))):
					_assign_build_target(target_building)
				else:
					release_to_auto()
			elif manual_order_type == "channel":
				if target_building != null and is_instance_valid(target_building) and bool(target_building.get("is_constructed")):
					_assign_channel_target(target_building)
				else:
					release_to_auto()
			elif manual_order_type == "move":
				if role != "scout":
					var guard_radius: float = maxf(attack_range + 24.0, 96.0) if role != "worker" else 36.0
					var nearby_e: Node2D = _find_nearest_enemy(guard_radius)
					if nearby_e != null:
						combat_target = nearby_e
						_path_to_cell(world_map.world_to_cell(nearby_e.global_position), State.FIGHTING)
						return
				if target_cell.x >= 0:
					var hold_world: Vector2 = world_map.cell_to_world(target_cell)
					if global_position.distance_to(hold_world) > 14.0:
						_path_to_cell(target_cell, State.MOVING)
			elif manual_order_type == "attack":
				var next_e: Node2D = _find_nearest_enemy(90.0)
				if next_e != null:
					combat_target = next_e
					_path_to_cell(world_map.world_to_cell(next_e.global_position), State.FIGHTING)
				else:
					manual_order_type = "move"
					target_cell = world_map.world_to_cell(global_position)
					manual_hold_timer = 0.0
	elif state == State.DELIVERING:
		var dest_pos: Vector2 = delivery_target.global_position if is_instance_valid(delivery_target) else civ.get_nearest_dropoff_world_pos(global_position)
		if global_position.distance_to(dest_pos) <= 36.0:
			_on_path_arrived()


func _perform_build_tick() -> void:
	if target_building == null or not is_instance_valid(target_building):
		target_building = null
		if control_mode == ControlMode.MANUAL and manual_order_type == "build":
			release_to_auto()
		else:
			state = State.IDLE
		return

	var work_power: float = 2.0 if role == "stone_golem" else 1.0
	var done: bool = false
	if target_building.has_method("add_build_work"):
		var was_built: bool = bool(target_building.get("is_constructed"))
		target_building.call("add_build_work", work_power)
		if civ != null:
			civ.record_eureka_action("repair_structure" if was_built else "build_structure", self)
		if was_built:
			done = float(target_building.get("hp")) >= float(target_building.get("max_hp"))
		else:
			done = bool(target_building.get("is_constructed"))

	if done:
		target_building = null
		if control_mode == ControlMode.MANUAL and manual_order_type == "build":
			release_to_auto()
		else:
			state = State.IDLE


func _perform_channel_tick() -> void:
	if target_building == null or not is_instance_valid(target_building) or not bool(target_building.get("is_constructed")):
		target_building = null
		if control_mode == ControlMode.MANUAL and manual_order_type == "channel":
			release_to_auto()
		else:
			state = State.IDLE
		return
	if target_building.has_method("perform_channel_tick_for"):
		target_building.call("perform_channel_tick_for", self)
	elif target_building.has_method("perform_channel_tick"):
		target_building.call("perform_channel_tick")


func _perform_harvest_tick() -> void:
	if target_cell.x < 0 or not world_map.has_resource(target_cell):
		_release_claim()
		if carry_amount > 0:
			_start_delivering()
		elif control_mode == ControlMode.MANUAL and manual_order_type == "harvest":
			_resume_manual_harvest()
		else:
			state = State.IDLE
		return

	var cell_key: String = world_map.get_resource_key(target_cell)
	var harvest_power: int = 2
	if civ != null:
		if civ.has_unlock("metallurgy"):
			harvest_power += 1
		if cell_key == "food" and (civ.has_tech("foraging") or civ.has_unlock("agriculture")):
			harvest_power += 1
		elif (cell_key == "stone" or cell_key == "wood") and (civ.has_tech("stone_tools") or has_stone_tools_sample):
			harvest_power += 1
		if cell_key == "ore" and civ.has_tech("bronze_working"):
			harvest_power += 1
		if (cell_key == "stone" or cell_key == "ore") and (civ.has_tech("iron_smelting") or civ.has_unlock("alchemy")):
			harvest_power += 1
		elif cell_key == "mana" and civ.has_unlock("leyline_attunement"):
			harvest_power += 1

	var res: Dictionary = world_map.harvest_cell(target_cell, harvest_power)
	var key: String = str(res["key"])
	var yielded: int = int(res["yielded"])
	var depleted: bool = bool(res["depleted"])
	if yielded > 0:
		gain_stat_xp("strength", 0.30)
		gain_stat_xp("endurance", 0.25)
		if civ != null:
			civ.record_eureka_action("harvest_" + key, self)
			if key == "food" and depleted:
				civ.record_story_eureka("depleted_grove", self)
			elif key == "ore" and depleted:
				civ.record_story_eureka("dry_vein", self)
			elif key == "stone" and world_map.get_elevation_tier(target_cell) > 0:
				civ.record_story_eureka("rough_quarry", self)
			elif key == "wood":
				if depleted and Vector2(target_cell).distance_to(Vector2(civ.home_cell)) <= 6.0:
					civ.record_story_eureka("clearing_ground", self)
				if civ.citizens.size() >= civ.pop_cap:
					civ.record_story_eureka("housing_crunch", self)

	if yielded > 0:
		if key == "food" and hunger < 40.0 and control_mode == ControlMode.AUTO:
			hunger = minf(100.0, hunger + float(yielded) * 24.0)
		else:
			if not carry_type.is_empty() and carry_type != key:
				carry_amount = 0
			carry_type = key
			carry_amount = mini(carry_capacity, carry_amount + yielded)
		queue_redraw()

	if depleted:
		_release_claim()

	if carry_amount >= carry_capacity or depleted:
		if carry_amount > 0:
			_start_delivering()
		elif control_mode == ControlMode.MANUAL and manual_order_type == "harvest":
			_resume_manual_harvest()
		else:
			state = State.IDLE


func _assign_build_target(b: Node2D) -> void:
	_release_claim()
	target_building = b
	target_cell = Vector2i(-1, -1)
	assigned_resource_key = ""
	var reach: float = 32.0
	if b.has_method("get_interaction_radius"):
		reach = float(b.call("get_interaction_radius")) + 4.0
	if global_position.distance_to(b.global_position) <= reach:
		state = State.BUILDING
		_action_timer = 0.0
		return
	var b_cell: Vector2i = b.get("origin_cell")
	_path_to_cell(b_cell, State.MOVING)


func _assign_channel_target(b: Node2D) -> void:
	_release_claim()
	target_building = b
	target_cell = Vector2i(-1, -1)
	assigned_resource_key = ""
	var reach: float = 32.0
	if b.has_method("get_interaction_radius"):
		reach = float(b.call("get_interaction_radius")) + 4.0
	if global_position.distance_to(b.global_position) <= reach:
		state = State.CHANNELING
		_action_timer = 0.0
		return
	var b_cell: Vector2i = b.get("origin_cell")
	_path_to_cell(b_cell, State.MOVING)


func _assign_harvest_target(res_cell: Vector2i, res_key: String) -> void:
	_release_claim()
	target_building = null
	target_cell = res_cell
	assigned_resource_key = res_key
	claimed_cell = res_cell
	civ.claim_cell(res_cell)
	_path_to_cell(res_cell, State.MOVING)


func _resume_manual_harvest() -> void:
	if target_cell.x >= 0 and world_map.has_resource(target_cell) and world_map.get_resource_key(target_cell) == manual_resource_key:
		_assign_harvest_target(target_cell, manual_resource_key)
		return
	var next_cell: Vector2i = world_map.find_nearest_resource(world_map.world_to_cell(global_position), manual_resource_key, 12, civ.claimed_cells)
	if next_cell.x >= 0:
		_assign_harvest_target(next_cell, manual_resource_key)
	else:
		release_to_auto()


func _assign_fetch_from_shed(shed: Node2D, res_key: String) -> void:
	_release_claim()
	target_building = null
	delivery_target = null
	fetch_source_shed = shed
	fetch_resource_key = res_key
	target_cell = Vector2i(-1, -1)
	assigned_resource_key = ""
	var s_cell: Vector2i = shed.get("origin_cell")
	_path_to_cell(s_cell, State.MOVING)


func _start_delivering() -> void:
	_release_claim()
	target_building = null
	fetch_source_shed = null
	fetch_resource_key = ""
	delivery_target = civ.find_delivery_target(carry_type, global_position)
	var drop_cell: Vector2i = delivery_target.get("origin_cell") if is_instance_valid(delivery_target) else civ.get_nearest_dropoff_cell(global_position)
	_path_to_cell(drop_cell, State.DELIVERING)


func _path_to_cell(goal_cell: Vector2i, next_state: State) -> void:
	var pts: PackedVector2Array = world_map.find_world_path(global_position, goal_cell)
	if pts.is_empty():
		state = State.IDLE
		return
	current_path = pts
	path_index = 0
	if current_path.size() > 1 and global_position.distance_to(current_path[0]) < 4.0:
		path_index = 1
	state = next_state


func _release_claim() -> void:
	if claimed_cell.x >= 0 and civ != null:
		civ.unclaim_cell(claimed_cell)
	claimed_cell = Vector2i(-1, -1)


func _find_nearest_enemy(radius: float) -> Node2D:
	var best: Node2D = null
	var best_d_sq: float = radius * radius
	var my_pos: Vector2 = global_position

	# O(1) multi-core spatial-grid cache hit for enemy citizens (eliminates O(N^2) 500x500 loops!)
	if is_instance_valid(cached_nearest_enemy):
		var c_d_sq: float = my_pos.distance_squared_to(cached_nearest_enemy.global_position)
		if c_d_sq <= best_d_sq:
			best_d_sq = c_d_sq
			best = cached_nearest_enemy

	if best == null:
		for other_var in all_civs_ref:
			var other_civ: Civilization = other_var
			if other_civ == null or other_civ == civ:
				continue
			for b_var in other_civ.buildings:
				if is_instance_valid(b_var) and b_var is Node2D:
					var bn: Node2D = b_var
					var d_sq: float = my_pos.distance_squared_to(bn.global_position)
					if d_sq <= best_d_sq:
						best_d_sq = d_sq
						best = bn

	if world_map != null and not world_map.wild_animals_ref.is_empty():
		for wa_var in world_map.wild_animals_ref:
			if is_instance_valid(wa_var) and wa_var is Node2D:
				var wn: Node2D = wa_var
				var d_sq: float = my_pos.distance_squared_to(wn.global_position)
				if d_sq <= best_d_sq:
					best_d_sq = d_sq
					best = wn
	return best


func heal(amount: float) -> void:
	if hp <= 0.0 or hp >= max_hp:
		return
	hp = minf(max_hp, hp + amount)
	queue_redraw()


func restore_hunger(amount: float) -> void:
	hunger = minf(100.0, hunger + amount)
	queue_redraw()


func take_damage(amount: float, attacker: Node2D) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	_hit_flash_timer = 0.12
	if is_instance_valid(attacker):
		var away: Vector2 = (global_position - attacker.global_position).normalized()
		_hit_knock_offset = (away if away != Vector2.ZERO else Vector2.RIGHT) * 2.5
	else:
		_hit_knock_offset = Vector2(0.0, -2.0)
	if civ != null:
		civ.notify_under_attack(global_position)
		if hp > 0.0:
			civ.record_eureka_action("take_damage", self)
	if attacker != null and is_instance_valid(attacker) and role != "scout" and control_mode == ControlMode.AUTO and state != State.FIGHTING:
		combat_target = attacker
		state = State.FIGHTING
	queue_redraw()
	if hp > 0.0 and hp < max_hp * 0.30 and _discovery_cooldown <= 0.0:
		try_spontaneous_discovery("battlefield_danger", false)

	if hp <= 0.0:
		# Volatile Oil cargo explodes in a small AoE if the carrier dies!
		if carry_type == "oil" and carry_amount > 0:
			_trigger_oil_cargo_explosion()
		# Very low chance (6%) for a dying wizard to drop a physical Grimoire
		_maybe_drop_grimoire_on_death(false)
		_release_claim()
		if civ != null:
			civ.record_fallen_citizen(global_position, role)
			civ.apply_fp_event("citizen_killed")
			civ.citizens.erase(self)
			_check_unarchived_spell_loss_on_death()
		if is_instance_valid(attacker):
			var atk_civ: Variant = attacker.get("civ")
			if atk_civ != null and atk_civ != civ and atk_civ.has_method("apply_fp_event"):
				atk_civ.call("apply_fp_event", "skirmish_won")
		queue_free()


func issue_move_order(goal_cell: Vector2i, precomputed_pts: PackedVector2Array = PackedVector2Array()) -> void:
	_release_claim()
	target_building = null
	combat_target = null
	control_mode = ControlMode.MANUAL
	manual_order_type = "move"
	manual_resource_key = ""
	assigned_resource_key = ""
	target_cell = goal_cell
	manual_hold_timer = 0.0
	if not precomputed_pts.is_empty():
		current_path = precomputed_pts
		path_index = 0
		if current_path.size() > 1 and global_position.distance_squared_to(current_path[0]) < 16.0:
			path_index = 1
		state = State.MOVING
	else:
		_path_to_cell(goal_cell, State.MOVING)
	queue_redraw()


func append_move_waypoint(goal_cell: Vector2i, precomputed_pts: PackedVector2Array = PackedVector2Array()) -> void:
	# If not currently walking a manual move path, start a fresh path directly
	if control_mode != ControlMode.MANUAL or manual_order_type != "move" or state != State.MOVING or path_index >= current_path.size():
		issue_move_order(goal_cell, precomputed_pts)
		return
	var tail_world: Vector2 = current_path[current_path.size() - 1]
	var extra_pts: PackedVector2Array = precomputed_pts if not precomputed_pts.is_empty() else world_map.find_world_path(tail_world, goal_cell)
	if extra_pts.is_empty():
		return
	var start_i: int = 1 if (extra_pts.size() > 1 and tail_world.distance_squared_to(extra_pts[0]) < 16.0) else 0
	for i in range(start_i, extra_pts.size()):
		current_path.append(extra_pts[i])
	target_cell = goal_cell
	manual_hold_timer = 0.0
	queue_redraw()


func issue_harvest_order(res_cell: Vector2i, res_key: String) -> void:
	_release_claim()
	target_building = null
	combat_target = null
	control_mode = ControlMode.MANUAL
	manual_order_type = "harvest"
	manual_resource_key = res_key
	if carry_amount >= carry_capacity and carry_type == res_key:
		target_cell = res_cell
		_start_delivering()
	else:
		_assign_harvest_target(res_cell, res_key)
	queue_redraw()


func issue_build_order(b: Node2D) -> void:
	_release_claim()
	combat_target = null
	control_mode = ControlMode.MANUAL
	manual_order_type = "build"
	manual_resource_key = ""
	_assign_build_target(b)
	queue_redraw()


func issue_channel_order(b: Node2D) -> void:
	_release_claim()
	combat_target = null
	control_mode = ControlMode.MANUAL
	manual_order_type = "channel"
	manual_resource_key = ""
	_assign_channel_target(b)
	queue_redraw()


func issue_attack_order(enemy: Node2D) -> void:
	if role == "scout":
		return
	_release_claim()
	target_building = null
	control_mode = ControlMode.MANUAL
	manual_order_type = "attack"
	manual_resource_key = ""
	assigned_resource_key = ""
	combat_target = enemy
	if is_instance_valid(enemy):
		_path_to_cell(world_map.world_to_cell(enemy.global_position), State.FIGHTING)
	queue_redraw()


func release_to_auto() -> void:
	control_mode = ControlMode.AUTO
	manual_order_type = ""
	manual_resource_key = ""
	manual_hold_timer = 0.0
	combat_target = null
	target_building = null
	if carry_amount > 0 and role == "worker":
		_start_delivering()
	else:
		_release_claim()
		target_cell = Vector2i(-1, -1)
		assigned_resource_key = ""
		state = State.IDLE
	queue_redraw()


func set_selected(selected: bool) -> void:
	if is_selected != selected:
		is_selected = selected
		queue_redraw()


func is_manual() -> bool:
	return control_mode == ControlMode.MANUAL


func is_stealthed() -> bool:
	return role == "scout"


func get_assigned_resource_key() -> String:
	return assigned_resource_key


func get_display_role_name() -> String:
	if role == "stone_golem":
		return "Runed Golem" if (civ != null and civ.has_synergy("magitek")) else "Stone Golem"
	if role == "templar":
		return "Paladin" if (civ != null and civ.has_synergy("crusader_order")) else "Templar"
	if role == "radiant_avatar":
		return "Radiant Avatar"
	if role == "plasma_trooper":
		return "Plasma Trooper"
	if role == "wood_shield":
		return "Wood Shield"
	return role.capitalize()


func get_status_text() -> String:
	var prefix: String = "MANUAL" if control_mode == ControlMode.MANUAL else "AUTO"
	var r_tag: String = "" if role == "worker" else "[%s] " % get_display_role_name()
	match state:
		State.HARVESTING:
			return "%s%s: Harvesting %s" % [r_tag, prefix, assigned_resource_key.capitalize()]
		State.DELIVERING:
			return "%s%s: Hauling %s" % [r_tag, prefix, carry_type.capitalize()]
		State.BUILDING:
			return "%s%s: Building" % [r_tag, prefix]
		State.CHANNELING:
			return "%s%s: Channeling" % [r_tag, prefix]
		State.FIGHTING:
			return "%s%s: Fighting" % [r_tag, prefix]
		State.MOVING:
			if control_mode == ControlMode.MANUAL and manual_order_type == "move":
				return "%sMANUAL: Moving" % r_tag
			if target_building != null:
				return "%s%s: To Structure" % [r_tag, prefix]
			if not assigned_resource_key.is_empty():
				return "%s%s: To %s" % [r_tag, prefix, assigned_resource_key.capitalize()]
			return "%s%s: Moving" % [r_tag, prefix]
		State.EATING:
			return "%s%s: Eating" % [r_tag, prefix]
		_:
			if control_mode == ControlMode.MANUAL and manual_order_type == "move":
				return "%sMANUAL: Holding" % r_tag
			return "%s%s: Idle" % [r_tag, prefix]


func _draw() -> void:
	# Grounded layered elliptical contact shadow (movement paths are rendered on TouchInputController's z=-2 ground overlay)
	draw_set_transform(Vector2(0.0, 1.0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 5.5, Color(0.05, 0.05, 0.10, 0.22))
	draw_circle(Vector2.ZERO, 3.8, Color(0.05, 0.05, 0.10, 0.36))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if is_selected:
		var ring_col: Color = Color("ffdf73") if control_mode == ControlMode.MANUAL else Color("6bb8c9")
		draw_rect(Rect2(-6, -3, 12, 6), ring_col, false, 1.0)

	if is_selected or hp < max_hp:
		draw_rect(Rect2(-6, -18, 12, 2), Color("141013"), true)
		var hp_w: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0) * 10.0
		var hp_col: Color = Color("6da34d") if hp > max_hp * 0.4 else Color("d13b40")
		draw_rect(Rect2(-5, -17, hp_w, 1), hp_col, true)

	if is_selected and role != "stone_golem" and role != "radiant_avatar":
		draw_rect(Rect2(-6, -15, 12, 2), Color("141013"), true)
		var h_w: float = clampf(hunger / 100.0, 0.0, 1.0) * 10.0
		var h_col: Color = Color("f07c38") if hunger > 35.0 else Color("d13b40")
		draw_rect(Rect2(-5, -14, h_w, 1), h_col, true)

	if carry_amount > 0 and not carry_type.is_empty():
		var c_col: Color = CARGO_COLORS.get(carry_type, Color("f2efe9"))
		draw_rect(Rect2(4, -7, 4, 4), Color("141013"), true)
		draw_rect(Rect2(5, -6, 2, 2), c_col, true)

	# Arcane spark indicator & personal Mana bar for magic-capable citizens
	if is_magic_capable():
		draw_rect(Rect2(-1, -16, 2, 2), Color("e68cf7"), true)
		if is_selected and max_personal_mana > 0.0:
			draw_rect(Rect2(-6, -12, 12, 2), Color("141013"), true)
			var mp_w: float = clampf(personal_mana / max_personal_mana, 0.0, 1.0) * 10.0
			draw_rect(Rect2(-5, -11, mp_w, 1), Color("c77dff"), true)

	# Free-sample inventor gear: makeshift flickering torch (stone tools now render as animated work tools!)
	if has_torch_sample:
		var flick: float = 1.0 if floori(Time.get_ticks_msec() / 160.0) % 2 == 0 else 0.0
		draw_rect(Rect2(-6, -7, 1, 5), Color("523324"), true)
		draw_rect(Rect2(-7, -9 - flick * 0.5, 3, 2), Color("f07c38"), true)
		draw_rect(Rect2(-6, -9 - flick, 1, 1), Color("ffdf73"), true)

	# Language speech-bubble emote above chatting idle citizens
	if _chat_bubble_timer > 0.0:
		var by: float = -21.0 + sin(_chat_bubble_timer * 4.0) * 0.8
		draw_rect(Rect2(-5, by - 1, 10, 6), Color("141013"), true)
		draw_rect(Rect2(-4, by, 8, 4), Color("f2efe9"), true)
		draw_rect(Rect2(-1, by + 4, 2, 2), Color("f2efe9"), true)
		draw_rect(Rect2(-3, by + 1, 1, 1), Color("284b63"), true)
		draw_rect(Rect2(-1, by + 1, 1, 1), Color("284b63"), true)
		draw_rect(Rect2(1, by + 1, 1, 1), Color("284b63"), true)

	# Stun stars & soaked slow indicator
	if stun_timer > 0.0:
		var a1: float = _anim_phase * 1.4
		for k in range(3):
			var ang: float = a1 + float(k) * (TAU / 3.0)
			var sx: float = cos(ang) * 4.5
			var sy: float = -15.0 + sin(ang) * 1.8
			draw_rect(Rect2(sx - 1.0, sy - 1.0, 2.0, 2.0), Color("ffdf73"), true)
	elif slow_timer > 0.0:
		draw_arc(Vector2(0.0, 0.5), 5.0, 0.0, TAU, 12, Color("67b7dc", 0.75), 1.2)


# --- Phase 6D & 7B: Hidden 10-Stat Profile, Arcane Affinity, Personal Mana & Auto-Casting ---

func init_magic_profile(parent_a_innate: float = -1.0, parent_b_innate: float = -1.0, smog_penalty: float = 0.0) -> void:
	var arcanum_bonus: float = 0.0
	var p_a_stats: Dictionary = {}
	var p_b_stats: Dictionary = {}
	if civ != null:
		arcanum_bonus = float(civ.alignment_state.get("birth_affinity_bonus", 0.0))
		if civ.citizens.size() >= 2:
			# Pick 2 nearby adult citizens as lightweight nominal parents for 25% stat inheritance
			var nearby_parents: Array[Dictionary] = []
			for other_var in civ.citizens:
				if is_instance_valid(other_var) and other_var != self:
					var other: Node2D = other_var
					if other.global_position.distance_to(global_position) <= 160.0:
						var o_bs: Variant = other.get("birth_stats")
						if o_bs is Dictionary and not (o_bs as Dictionary).is_empty():
							nearby_parents.append(o_bs)
							if nearby_parents.size() >= 2:
								break
			if nearby_parents.size() >= 2:
				p_a_stats = nearby_parents[0]
				p_b_stats = nearby_parents[1]
			elif nearby_parents.size() == 1:
				p_a_stats = nearby_parents[0]
		if smog_penalty <= 0.0 and bool(civ.alignment_state.get("arcane_smog", false)):
			for b_var in civ.buildings:
				if is_instance_valid(b_var) and str(b_var.get("building_id")) == "factory":
					if (b_var as Node2D).global_position.distance_to(global_position) <= 128.0:
						smog_penalty = 14.0
						break

	if parent_a_innate >= 0.0:
		p_a_stats["magic_aptitude"] = parent_a_innate
	if parent_b_innate >= 0.0:
		p_b_stats["magic_aptitude"] = parent_b_innate

	var inherit_w: float = civ.get_parental_inheritance_weight() if civ != null else 0.25
	birth_stats = CitizenStats.roll_birth_stats(_magic_rng, p_a_stats, p_b_stats, arcanum_bonus, smog_penalty, inherit_w)
	stats = birth_stats.duplicate(true)
	if civ != null and not p_a_stats.is_empty():
		for sk in CitizenStats.ALL_STAT_KEYS:
			if float(birth_stats.get(sk, 0.0)) >= 80.0:
				civ.record_story_eureka("strong_lineage", self)
				break
	innate_affinity = float(birth_stats.get("magic_aptitude", 20.0))
	trained_affinity = 0.0
	_cached_speed_mult = 0.86 + (float(stats.get("speed", 50.0)) / 340.0)
	_cached_end_factor = 1.0 - (float(stats.get("endurance", 50.0)) / 220.0)
	_sync_magic_capability()


func get_stat(stat_key: String) -> float:
	return float(stats.get(stat_key, 50.0))


func get_cargo_speed_multiplier() -> float:
	if carry_amount <= 0 or carry_type.is_empty() or role == "wagon":
		return 1.0
	var base_pen: float = 0.0
	match carry_type:
		"ore":
			base_pen = 0.22
		"oil":
			base_pen = 0.36
		"mana":
			base_pen = 0.26
		"stone":
			base_pen = 0.14
		_:
			return 1.0
	# Strength mitigates cargo slowdown up to 45%; Domestication (-20%) & The Wheel (-25%) soften further
	var str_mit: float = clampf(get_stat("strength") / 100.0, 0.0, 1.0) * 0.45
	var tech_mit: float = 1.0
	if civ != null:
		if civ.has_tech("domestication"):
			tech_mit *= 0.80
		if civ.has_tech("the_wheel"):
			tech_mit *= 0.75
	return clampf(1.0 - base_pen * (1.0 - str_mit) * tech_mit, 0.50, 1.0)


func get_terrain_speed_multiplier() -> float:
	if world_map == null:
		return 1.0
	var cell: Vector2i = world_map.world_to_cell(global_position)
	if cell == _cached_terrain_cell:
		return _cached_terrain_mult
	_cached_terrain_cell = cell
	# Paved Roads remove rough-terrain slowdowns and grant +25% speed
	var b_at: Node2D = world_map.get_building_at_cell(cell)
	if b_at != null and bool(b_at.get("is_constructed")) and str(b_at.get("building_id")) == "paved_road":
		_cached_terrain_mult = 1.25
		return _cached_terrain_mult
	if not world_map.is_rough_terrain(cell):
		_cached_terrain_mult = 1.0
		return _cached_terrain_mult
	if civ != null and world_map.get_terrain(cell) == WorldMap.TerrainType.MUD:
		if civ.has_tech("controlled_fire"):
			civ.record_story_eureka("mud_and_heat", self)
		if carry_amount > 0 and (carry_type == "ore" or carry_type == "stone"):
			civ.record_story_eureka("bogged_down", self)
	var is_heavy: bool = (role == "stone_golem" or role == "catapult" or role == "cannon" or role == "tank" or role == "mech")
	_cached_terrain_mult = 0.70 if (is_heavy or carry_amount > 0) else 0.88
	return _cached_terrain_mult


func get_effective_attack_range(target_node: Node2D) -> float:
	var r: float = attack_range
	if world_map == null or not is_instance_valid(target_node):
		return r
	# High Ground grants +25% ranged attack range against lower ground
	if attack_range >= 48.0:
		var my_elev: int = world_map.get_elevation_tier(world_map.world_to_cell(global_position))
		var t_elev: int = world_map.get_elevation_tier(world_map.world_to_cell(target_node.global_position))
		if my_elev > t_elev:
			r *= 1.25
	return r


func _trigger_oil_cargo_explosion() -> void:
	carry_amount = 0
	var boom_r: float = 42.0
	if projectile_pool != null:
		projectile_pool.spawn_burst(global_position, boom_r, Color("f07c38"))
	for c_var in all_civs_ref:
		var other: Civilization = c_var
		if other == null:
			continue
		for u_var in other.citizens.duplicate():
			if is_instance_valid(u_var) and u_var != self:
				var u: Citizen = u_var
				if u.global_position.distance_to(global_position) <= boom_r:
					u.take_damage(55.0, null)
		for b_var in other.buildings.duplicate():
			if is_instance_valid(b_var):
				var b: Building = b_var
				if b.global_position.distance_to(global_position) <= boom_r + 10.0:
					b.take_damage(55.0, null)


func gain_stat_xp(stat_key: String, amount: float) -> float:
	var eff_amt: float = amount
	var cap_mult: float = CitizenStats.XP_CAP_MULTIPLIER
	if civ != null:
		cap_mult = civ.get_stat_xp_cap_mult(stat_key)
		if stat_key == "resolve" and civ.has_tech("burial_rites"):
			eff_amt *= 1.30
		if (stat_key == "charisma" or stat_key == "resolve") and civ.has_tech("code_of_laws"):
			eff_amt *= 1.25
	var gained: float = CitizenStats.gain_stat_xp(stats, birth_stats, stat_key, eff_amt, cap_mult)
	if gained > 0.0 and (stat_key == "magic_aptitude" or stat_key == "mana"):
		_sync_magic_capability()
	return gained


func _perform_shaman_support_pulse() -> void:
	if civ == null:
		return
	# Spirit Chant: inspire up to 3 nearby allies (+25% move speed, +30% melee damage)
	var buffed: int = 0
	var best_heal_target: Citizen = null
	var best_need: float = 0.0
	for u_var in civ.citizens:
		if not is_instance_valid(u_var) or u_var == self:
			continue
		var u: Citizen = u_var
		var d: float = u.global_position.distance_to(global_position)
		if d <= 84.0 and buffed < 3:
			u.inspired_timer = maxf(u.inspired_timer, 7.0)
			buffed += 1
		if d <= 72.0:
			var need: float = (u.max_hp - u.hp) + (100.0 - u.stamina) * 0.35
			if need > best_need:
				best_need = need
				best_heal_target = u
	if buffed > 0 and projectile_pool != null:
		projectile_pool.spawn_burst(global_position + Vector2(0, -6), 16.0, Color("4fd1b5"))
	# Herbal Poultice: spot heal +10 HP & +25 stamina to most wounded/tired ally
	if best_heal_target != null and best_need > 4.0:
		best_heal_target.heal(10.0)
		best_heal_target.stamina = minf(100.0, best_heal_target.stamina + 25.0)
		if projectile_pool != null:
			projectile_pool.spawn_burst(best_heal_target.global_position + Vector2(0, -6), 10.0, Color("a3c95b"))


func get_spell_slot_cap() -> int:
	if stats.is_empty():
		return ArcaneSpellGenerator.MAX_WIZARD_SPELLS
	return CitizenStats.get_spell_slot_cap(stats)


func get_effective_affinity() -> float:
	return clampf(innate_affinity + trained_affinity, 0.0, 100.0)


func is_magic_capable() -> bool:
	return get_effective_affinity() >= ArcaneSpellGenerator.AFFINITY_THRESHOLD


func train_affinity(delta_aff: float) -> void:
	trained_affinity = clampf(trained_affinity + delta_aff, 0.0, 100.0 - innate_affinity)
	_sync_magic_capability()


func _sync_magic_capability() -> void:
	var eff: float = get_effective_affinity()
	var old_max: float = max_personal_mana
	var mana_stat_bonus: float = maxf(0.0, (get_stat("mana") - 50.0) * 0.4)
	max_personal_mana = ArcaneSpellGenerator.compute_max_mana(eff)
	if max_personal_mana > 0.0:
		max_personal_mana = roundf(max_personal_mana + mana_stat_bonus)
	mana_regen = ArcaneSpellGenerator.compute_mana_regen(eff)
	if max_personal_mana > old_max:
		personal_mana = minf(max_personal_mana, personal_mana + (max_personal_mana - old_max))
	if is_magic_capable() and known_spells.is_empty():
		known_spells.append(ArcaneSpellGenerator.roll_random_cantrip(_magic_rng))
	queue_redraw()


func learn_spell(spell: Dictionary) -> bool:
	if not is_magic_capable() or spell.is_empty():
		return false
	var s_id: String = str(spell.get("id", ""))
	for existing in known_spells:
		if str(existing.get("id", "")) == s_id:
			return false
	var slot_cap: int = get_spell_slot_cap()
	if known_spells.size() < slot_cap:
		known_spells.append(spell.duplicate(true))
		return true
	# Already at spell capacity: replace the weakest slot if the new spell has higher power
	var weakest_idx: int = 0
	var weakest_pow: int = int(known_spells[0].get("power", 0))
	for i in range(1, known_spells.size()):
		var p: int = int(known_spells[i].get("power", 0))
		if p < weakest_pow:
			weakest_pow = p
			weakest_idx = i
	if int(spell.get("power", 0)) > weakest_pow:
		known_spells[weakest_idx] = spell.duplicate(true)
		return true
	return false


func get_known_spell_names() -> String:
	if known_spells.is_empty():
		return "None"
	var parts: Array[String] = []
	for sp in known_spells:
		parts.append(str(sp.get("name", "Spell")))
	return ", ".join(parts)


func _try_auto_cast_spell() -> void:
	if projectile_pool == null or civ == null:
		return
	var enemy: Node2D = combat_target if is_instance_valid(combat_target) else _find_nearest_enemy(116.0)
	var chosen: Dictionary = {}
	var best_pow: int = -1
	for sp in known_spells:
		var m_cost: float = float(sp.get("mana_cost", 12.0))
		if personal_mana < m_cost:
			continue
		var form: String = str(sp.get("form", "bolt"))
		if form == "ward":
			if hp < max_hp * 0.85 or enemy != null:
				if int(sp.get("power", 0)) > best_pow:
					best_pow = int(sp.get("power", 0))
					chosen = sp
		elif enemy != null:
			if int(sp.get("power", 0)) > best_pow:
				best_pow = int(sp.get("power", 0))
				chosen = sp
	if chosen.is_empty():
		return
	cast_known_spell(chosen, enemy, enemy.global_position if enemy != null else global_position)


func cast_known_spell(spell: Dictionary, target_node: Node2D, target_pos: Vector2) -> bool:
	var m_cost: float = float(spell.get("mana_cost", 12.0))
	if personal_mana < m_cost or projectile_pool == null:
		return false
	personal_mana = maxf(0.0, personal_mana - m_cost)
	_spell_cast_timer = maxf(1.2, float(spell.get("cooldown", 2.5)))
	total_spells_cast += 1
	if civ != null:
		civ.record_eureka_action("cast_spell", self)

	var el: String = str(spell.get("element", "fire"))
	var form: String = str(spell.get("form", "bolt"))
	var quirk: String = str(spell.get("quirk", ""))
	var power: float = float(spell.get("power", 30))
	var el_def: Dictionary = ArcaneSpellGenerator.ELEMENTS.get(el, {})
	var col: Color = el_def.get("color", Color("e68cf7"))

	# Rare Wild Surge check (0% for Rationalist purity or high stability)
	var surge_p: float = float(spell.get("wild_surge_chance", 0.0))
	if civ != null and bool(civ.alignment_state.get("wild_surge_immune", false)):
		surge_p = 0.0
	var surged: bool = surge_p > 0.0 and _magic_rng.randf() < surge_p
	var dmg_mult: float = 1.6 if surged else 1.0
	if surged:
		projectile_pool.spawn_burst(global_position, 28.0, Color("c77dff"))
		if _magic_rng.randf() < 0.45:
			hp = maxf(5.0, hp - 12.0)

	var base_dmg: float = (10.0 + power * 0.42) * dmg_mult
	match form:
		"ward":
			var heal_amt: float = (14.0 + power * 0.45) * dmg_mult
			heal(heal_amt)
			projectile_pool.spawn_burst(global_position, 32.0, col)
		"nova":
			var rad: float = float(spell.get("radius", 44.0))
			projectile_pool.spawn_burst(target_pos, rad, col)
			if is_instance_valid(target_node) and target_node.has_method("take_damage"):
				target_node.take_damage(base_dmg, self)
		"blink":
			var blink_c: Vector2i = world_map.find_nearest_walkable(world_map.world_to_cell(target_pos), target_pos, 4)
			if blink_c.x >= 0:
				projectile_pool.spawn_burst(global_position, 20.0, col)
				global_position = world_map.cell_to_world(blink_c)
				projectile_pool.spawn_burst(global_position, 24.0, col)
		"curse":
			projectile_pool.spawn_burst(target_pos, 32.0, col)
			if is_instance_valid(target_node) and target_node.has_method("take_damage"):
				target_node.take_damage(base_dmg * 0.9, self)
		"summon":
			projectile_pool.spawn_burst(global_position, 28.0, col)
			if is_instance_valid(target_node):
				projectile_pool.fire(global_position + Vector2(0, -6), target_node, base_dmg * 1.15, 175.0, col, 22.0, civ, all_civs_ref)
		_:
			# "bolt"
			if is_instance_valid(target_node):
				var splash: float = 20.0 if (quirk == "volatile" or quirk == "lingering") else 0.0
				projectile_pool.fire(global_position + Vector2(0, -6), target_node, base_dmg, 195.0, col, splash, civ, all_civs_ref)

	if quirk == "vampiric":
		heal(base_dmg * 0.25)
	elif quirk == "echoing" and is_instance_valid(target_node) and target_node.has_method("take_damage"):
		target_node.take_damage(base_dmg * 0.35, self)
	return true


func _check_unarchived_spell_loss_on_death() -> void:
	if civ == null or known_spells.is_empty():
		return
	for sp in known_spells:
		if bool(sp.get("is_cantrip", false)):
			continue
		var s_id: String = str(sp.get("id", ""))
		if s_id.is_empty() or civ.spell_archive.has(s_id):
			continue
		var another_knows: bool = false
		for other_var in civ.citizens:
			if is_instance_valid(other_var) and other_var != self:
				var other_spells: Array = other_var.get("known_spells")
				for osp in other_spells:
					if str(osp.get("id", "")) == s_id:
						another_knows = true
						break
			if another_knows:
				break
		if not another_knows:
			civ.record_lost_unarchived_spell(sp)


func try_spontaneous_discovery(trigger_source: String, force: bool = false) -> Dictionary:
	if civ == null:
		return {}
	_discovery_cooldown = 20.0
	var apt: float = get_stat("magic_aptitude")
	var chance: float = (apt / 100.0) * 0.06 + 0.015
	if not force and _magic_rng.randf() >= chance:
		return {}
	if not is_magic_capable():
		train_affinity(ArcaneSpellGenerator.AFFINITY_THRESHOLD)
	var stab_bonus: int = int(civ.alignment_state.get("spell_stability_bonus", 0))
	var new_sp: Dictionary = ArcaneSpellGenerator.invent_spell(_magic_rng, civ.get_archived_combo_keys(), stab_bonus)
	learn_spell(new_sp)
	civ.record_path_investment("magic", 16.0)
	civ.chronicle_notice.emit(civ, "Spontaneously discovered %s (%s)!" % [str(new_sp["name"]), trigger_source])
	if projectile_pool != null:
		projectile_pool.spawn_burst(global_position, 24.0, Color("e68cf7"))
	return new_sp


func pass_spell_to(novice: Citizen) -> Dictionary:
	if not is_instance_valid(novice) or not novice.is_magic_capable():
		return {}
	for sp in known_spells:
		if not bool(sp.get("is_cantrip", false)):
			if novice.learn_spell(sp):
				if projectile_pool != null:
					projectile_pool.spawn_burst(novice.global_position, 16.0, Color("e68cf7"))
				return sp
	return {}


func _try_pass_spell_to_nearby_novice() -> void:
	if civ == null:
		return
	var pass_r: float = civ.get_spell_passdown_range()
	for other_var in civ.citizens:
		if is_instance_valid(other_var) and other_var != self:
			var other: Citizen = other_var
			if other.is_magic_capable() and other.known_spells.size() < other.get_spell_slot_cap():
				if other.global_position.distance_to(global_position) <= pass_r:
					var passed: Dictionary = pass_spell_to(other)
					if not passed.is_empty():
						civ.record_story_eureka("passing_the_torch", self)
					return


func _get_work_tool_tier() -> String:
	if civ == null:
		return "stone" if has_stone_tools_sample else ""
	if civ.has_tech("iron_smelting"):
		return "iron"
	if civ.has_tech("bronze_working"):
		return "bronze"
	if civ.has_tech("stone_tools") or has_stone_tools_sample:
		return "stone"
	return ""


func _get_active_work_tool_type() -> String:
	if state == State.BUILDING:
		return "hammer"
	if state == State.HARVESTING:
		match assigned_resource_key:
			"wood":
				return "axe"
			"stone", "ore", "oil":
				return "pickaxe"
			"food":
				return "hoe"
	if state == State.CHANNELING and is_instance_valid(target_building):
		var bid: String = str(target_building.get("building_id"))
		if bid == "farm" or bid == "pasture":
			return "hoe"
		if bid == "lumber_camp":
			return "axe"
	return ""


func _update_work_tool_visual() -> void:
	if _tool_pivot == null or _tool_sprite == null:
		return
	var tool_type: String = _get_active_work_tool_type()
	if tool_type.is_empty():
		if _tool_sprite.visible:
			_tool_sprite.visible = false
		return
	var tier: String = _get_work_tool_tier()
	if tier.is_empty():
		if _tool_sprite.visible:
			_tool_sprite.visible = false
		return

	var key: String = "%s_%s" % [tool_type, tier]
	if _active_tool_key != key:
		_active_tool_key = key
		_tool_sprite.texture = PixelAtlasFactory.get_work_tool_texture(tool_type, tier)

	_tool_sprite.visible = true
	var facing_left: bool = (_sprite != null and _sprite.flip_h)
	var sign_x: float = -1.0 if facing_left else 1.0
	_tool_pivot.position = Vector2(sign_x * 4.5, -5.5)
	_tool_sprite.flip_h = facing_left

	# Animated swing arc synced to work cycle (_anim_phase)
	var swing_t: float = sin(_anim_phase * 1.15)
	var base_ang: float = -0.35 if tool_type == "hoe" else -0.55
	var amp: float = 0.72 if (tool_type == "axe" or tool_type == "pickaxe") else 0.58
	_tool_pivot.rotation = sign_x * (base_ang + swing_t * amp)


func _maybe_drop_grimoire_on_death(force_drop: bool = false) -> bool:
	if civ == null or not civ.drop_grimoire_callable.is_valid():
		return false
	var candidate: Dictionary = {}
	for sp in known_spells:
		if not bool(sp.get("is_cantrip", false)):
			candidate = sp
			break
	if candidate.is_empty():
		return false
	# Very low chance (6%) for a killed wizard to drop a physical Grimoire
	if not force_drop and _magic_rng.randf() >= 0.06:
		return false
	civ.drop_grimoire_callable.call(global_position, candidate)
	return true
