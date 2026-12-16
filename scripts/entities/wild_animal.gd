class_name WildAnimal
extends Node2D

## Neutral territorial wildlife (Wolf & Boar) guarding wilderness nodes & ruins.
## Gives early Hunters & Spearmen an immediate job and drops Food when hunted.

var species: String = "boar" # "boar" or "wolf"
var civ: Civilization = null # Always null (neutral wildlife)
var world_map: WorldMap
var projectile_pool: ProjectilePool
var all_civs_ref: Array = []

var den_pos: Vector2 = Vector2.ZERO
var hp: float = 45.0
var max_hp: float = 45.0
var attack_damage: float = 6.0
var attack_range: float = 16.0
var attack_cooldown: float = 1.15
var move_speed: float = 38.0
var aggro_radius: float = 52.0
var leash_radius: float = 128.0
var food_reward: int = 18

var _target: Node2D = null
var _wander_target: Vector2 = Vector2.ZERO
var _wander_timer: float = 0.0
var _attack_timer: float = 0.0
var _scan_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _anim_phase: float = 0.0
var _rng := RandomNumberGenerator.new()
var _sprite: Sprite2D


func setup(p_species: String, p_world: WorldMap, p_pool: ProjectilePool, spawn_pos: Vector2, p_all_civs: Array, seed_val: int) -> void:
	species = p_species
	world_map = p_world
	projectile_pool = p_pool
	all_civs_ref = p_all_civs
	global_position = spawn_pos
	den_pos = spawn_pos
	_wander_target = spawn_pos
	_rng.seed = seed_val
	z_index = 4

	if species == "wolf":
		max_hp = 55.0
		attack_damage = 9.0
		move_speed = 50.0
		aggro_radius = 74.0
		leash_radius = 148.0
		food_reward = 12
	else:
		max_hp = 45.0
		attack_damage = 6.0
		move_speed = 38.0
		aggro_radius = 52.0
		leash_radius = 118.0
		food_reward = 18
	hp = max_hp

	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.offset = Vector2(0, -5)
		add_child(_sprite)
	_sprite.texture = _build_animal_texture(species)
	queue_redraw()


func get_display_name() -> String:
	return "Wild Wolf" if species == "wolf" else "Wild Boar"


func get_interaction_radius() -> float:
	return 14.0


func _process(delta: float) -> void:
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		if _sprite != null:
			_sprite.self_modulate = Color(2.0, 2.0, 2.0, 1.0) if _hit_flash_timer > 0.0 else Color.WHITE

	_attack_timer = maxf(0.0, _attack_timer - delta)
	_scan_timer += delta
	if _scan_timer >= 0.45:
		_scan_timer = 0.0
		_refresh_target()

	if is_instance_valid(_target):
		if global_position.distance_to(den_pos) > leash_radius:
			_target = null
		else:
			var to_t: Vector2 = _target.global_position - global_position
			var d: float = to_t.length()
			if _sprite != null and absf(to_t.x) > 0.2:
				_sprite.flip_h = to_t.x < 0.0
			if d <= attack_range:
				if _attack_timer <= 0.0:
					_attack_timer = attack_cooldown
					if _target.has_method("take_damage"):
						_target.call("take_damage", attack_damage, self)
			else:
				_move_towards(_target.global_position, move_speed * delta)
	else:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_wander_timer = _rng.randf_range(2.2, 4.8)
			var ang: float = _rng.randf_range(0.0, TAU)
			var rad: float = _rng.randf_range(12.0, 44.0)
			var cand: Vector2 = den_pos + Vector2(cos(ang), sin(ang)) * rad
			if world_map != null:
				var cc: Vector2i = world_map.world_to_cell(cand)
				if world_map.is_in_bounds(cc) and world_map.is_walkable(cc):
					_wander_target = cand
		if global_position.distance_to(_wander_target) > 4.0:
			_move_towards(_wander_target, move_speed * 0.55 * delta)
		elif _sprite != null:
			_sprite.position = Vector2.ZERO

	if hp < max_hp:
		queue_redraw()


func _move_towards(dest: Vector2, step: float) -> void:
	var diff: Vector2 = dest - global_position
	var d: float = diff.length()
	if d <= 0.01:
		return
	var next_p: Vector2 = dest if d <= step else global_position + diff.normalized() * step
	if world_map != null:
		var c: Vector2i = world_map.world_to_cell(next_p)
		if not world_map.is_in_bounds(c) or not world_map.is_walkable(c):
			_wander_target = den_pos
			return
	global_position = next_p
	_anim_phase += step * 0.45
	if _sprite != null:
		_sprite.flip_h = diff.x < 0.0
		_sprite.position = Vector2(0.0, -absf(sin(_anim_phase)) * 1.4)


func _refresh_target() -> void:
	if is_instance_valid(_target):
		if _target.global_position.distance_to(den_pos) <= leash_radius:
			return
		_target = null
	var best: Node2D = null
	var best_d: float = aggro_radius
	for c_var in all_civs_ref:
		var other_civ: Civilization = c_var
		if other_civ == null:
			continue
		for u_var in other_civ.citizens:
			if is_instance_valid(u_var) and u_var is Node2D:
				var u: Node2D = u_var
				var d: float = global_position.distance_to(u.global_position)
				if u.has_method("is_stealthed") and bool(u.call("is_stealthed")) and d > 28.0:
					continue
				if d < best_d:
					best_d = d
					best = u
	_target = best


func take_damage(amount: float, attacker: Node2D) -> void:
	if hp <= 0.0:
		return
	hp -= amount
	_hit_flash_timer = 0.12
	if is_instance_valid(attacker):
		_target = attacker
	queue_redraw()

	if hp <= 0.0:
		if is_instance_valid(attacker):
			var atk_civ_var: Variant = attacker.get("civ")
			if atk_civ_var != null and atk_civ_var is Civilization:
				var atk_civ: Civilization = atk_civ_var
				atk_civ.deposit_resource("food", food_reward)
				atk_civ.chronicle_notice.emit(atk_civ, "Hunted %s: +%d Food!" % [get_display_name(), food_reward])
			if attacker.has_method("gain_stat_xp"):
				attacker.call("gain_stat_xp", "strength", 1.0)
				attacker.call("gain_stat_xp", "speed", 0.8)
		if projectile_pool != null:
			projectile_pool.spawn_burst(global_position + Vector2(0, -4), 14.0, Color("d13b40"))
		queue_free()


func _draw() -> void:
	# Grounded contact shadow
	draw_set_transform(Vector2(0.0, 1.5), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 6.0, Color(0.05, 0.05, 0.10, 0.24))
	draw_circle(Vector2.ZERO, 4.0, Color(0.05, 0.05, 0.10, 0.36))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if hp < max_hp:
		var ratio: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		draw_rect(Rect2(-6.0, -13.0, 12.0, 2.2), Color(0.10, 0.10, 0.12, 0.85))
		draw_rect(Rect2(-6.0, -13.0, 12.0 * ratio, 2.2), Color("d13b40"))


func _build_animal_texture(sp: String) -> ImageTexture:
	var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("161a24")
	var body_d: Color = Color("5d6573") if sp == "wolf" else Color("6e422c")
	var body_m: Color = Color("8b94a3") if sp == "wolf" else Color("965b3d")
	var body_l: Color = Color("b7c0ce") if sp == "wolf" else Color("b87854")
	var accent: Color = Color("ffdf73") if sp == "wolf" else Color("f2efe9") # Amber eye or ivory tusk

	# Torso (quadruped silhouette)
	for y in range(7, 12):
		for x in range(3, 12):
			var c: Color = outline if (x == 3 or x == 11 or y == 7 or y == 11) else (body_l if y == 8 else (body_d if y == 10 else body_m))
			img.set_pixel(x, y, c)
	# Head on right
	for y in range(5, 10):
		for x in range(10, 15):
			var c: Color = outline if (x == 14 or y == 5 or y == 9) else (body_l if y == 6 else body_m)
			img.set_pixel(x, y, c)
	# Ears & tail
	img.set_pixel(11, 4, outline)
	img.set_pixel(12, 4, body_d)
	img.set_pixel(2, 8, outline)
	img.set_pixel(2, 7, body_d if sp == "wolf" else outline)
	# Legs
	for lx in [4, 6, 9, 11]:
		img.set_pixel(lx, 12, outline)
		img.set_pixel(lx, 13, body_d)
	# Eye / tusk highlight
	if sp == "wolf":
		img.set_pixel(12, 7, accent)
	else:
		img.set_pixel(12, 6, outline)
		img.set_pixel(14, 8, accent)
		img.set_pixel(15, 8, accent)
	return ImageTexture.create_from_image(img)
