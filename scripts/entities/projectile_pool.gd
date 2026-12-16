class_name ProjectilePool
extends Node2D

## Zero-stutter, single-node object pool for arrows, AoE firebolts, explosion rings,
## Meteor/Smite sky pillars, and lingering Sanctuary healing zones in one batched _draw().

const POOL_SIZE: int = 64

var total_fired_count: int = 0
var total_aoe_hits: int = 0
var _slots: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _pillars: Array[Dictionary] = []
var _zones: Array[Dictionary] = []
var _has_active: bool = false


func _ready() -> void:
	z_index = 25
	_slots.clear()
	for i in range(POOL_SIZE):
		_slots.append({
			"active": false,
			"pos": Vector2.ZERO,
			"dir": Vector2.RIGHT,
			"target": null,
			"target_pos": Vector2.ZERO,
			"speed": 170.0,
			"damage": 12.0,
			"color": Color("f2efe9"),
			"splash_radius": 0.0,
			"source_civ": null,
			"all_civs": [],
			"ttl": 0.0,
		})


func clear_all() -> void:
	for i in range(_slots.size()):
		var slot: Dictionary = _slots[i]
		slot["active"] = false
		slot["target"] = null
		slot["source_civ"] = null
		slot["all_civs"] = []
		_slots[i] = slot
	_bursts.clear()
	_pillars.clear()
	_zones.clear()
	_has_active = false
	queue_redraw()


func active_count() -> int:
	var n: int = 0
	for slot in _slots:
		if bool(slot["active"]):
			n += 1
	return n


func active_zone_count() -> int:
	return _zones.size()


func fire(
	from_pos: Vector2,
	target: Node2D,
	damage: float,
	speed: float = 175.0,
	color: Color = Color("f2efe9"),
	splash_radius: float = 0.0,
	source_civ: Variant = null,
	all_civs: Array = []
) -> bool:
	if not is_instance_valid(target):
		return false
	for i in range(_slots.size()):
		var slot: Dictionary = _slots[i]
		if not bool(slot["active"]):
			var t_pos: Vector2 = target.global_position
			var d: Vector2 = (t_pos - from_pos).normalized()
			if d == Vector2.ZERO:
				d = Vector2.RIGHT
			slot["active"] = true
			slot["pos"] = from_pos
			slot["dir"] = d
			slot["target"] = target
			slot["target_pos"] = t_pos
			slot["speed"] = speed
			slot["damage"] = damage
			slot["color"] = color
			slot["splash_radius"] = splash_radius
			slot["source_civ"] = source_civ
			slot["all_civs"] = all_civs
			slot["ttl"] = 2.5
			_slots[i] = slot
			total_fired_count += 1
			_has_active = true
			queue_redraw()
			return true
	return false


func spawn_burst(world_pos: Vector2, radius: float, color: Color) -> void:
	_bursts.append({
		"pos": world_pos,
		"radius": radius,
		"color": color,
		"age": 0.0,
		"duration": 0.28,
	})
	_has_active = true
	queue_redraw()


func spawn_pillar_fx(world_pos: Vector2, radius: float, color: Color) -> void:
	_pillars.append({
		"pos": world_pos,
		"radius": radius,
		"color": color,
		"age": 0.0,
		"duration": 0.45,
	})
	_has_active = true
	queue_redraw()


func spawn_sanctuary_zone(world_pos: Vector2, radius: float, source_civ: Variant, duration: float = 8.0) -> void:
	_zones.append({
		"pos": world_pos,
		"radius": radius,
		"color": Color("4fd1b5"),
		"civ": source_civ,
		"age": 0.0,
		"duration": duration,
		"tick_timer": 0.0,
	})
	_has_active = true
	queue_redraw()


func _process(delta: float) -> void:
	if not _has_active:
		return

	var any_active: bool = false
	for i in range(_slots.size()):
		var slot: Dictionary = _slots[i]
		if not bool(slot["active"]):
			continue

		var ttl: float = float(slot["ttl"]) - delta
		slot["ttl"] = ttl
		if ttl <= 0.0:
			slot["active"] = false
			slot["target"] = null
			_slots[i] = slot
			continue

		var target_var: Variant = slot["target"]
		var target_pos: Vector2 = slot["target_pos"]
		var target_node: Node2D = null
		if is_instance_valid(target_var) and target_var is Node2D:
			target_node = target_var
			target_pos = target_node.global_position + Vector2(0, -4)
			slot["target_pos"] = target_pos
		else:
			slot["target"] = null

		var pos: Vector2 = slot["pos"]
		var to_target: Vector2 = target_pos - pos
		var dist: float = to_target.length()
		var step: float = float(slot["speed"]) * delta

		if dist <= step + 6.0:
			var splash: float = float(slot["splash_radius"])
			var dmg: float = float(slot["damage"])
			if splash > 0.0:
				_apply_splash_damage(target_pos, splash, dmg, slot["source_civ"], slot["all_civs"], slot["color"])
			elif target_node != null and target_node.has_method("take_damage"):
				target_node.take_damage(dmg, null)
			slot["active"] = false
			slot["target"] = null
		else:
			var dir: Vector2 = to_target / dist
			slot["dir"] = dir
			slot["pos"] = pos + dir * step
			any_active = true

		_slots[i] = slot

	# Animate burst rings
	var bi: int = _bursts.size() - 1
	while bi >= 0:
		var b: Dictionary = _bursts[bi]
		var age: float = float(b["age"]) + delta
		b["age"] = age
		if age >= float(b["duration"]):
			_bursts.remove_at(bi)
		else:
			_bursts[bi] = b
			any_active = true
		bi -= 1

	# Animate sky pillars (Meteor Strike / Divine Smite)
	var pi: int = _pillars.size() - 1
	while pi >= 0:
		var p: Dictionary = _pillars[pi]
		var age: float = float(p["age"]) + delta
		p["age"] = age
		if age >= float(p["duration"]):
			_pillars.remove_at(pi)
		else:
			_pillars[pi] = p
			any_active = true
		pi -= 1

	# Tick lingering Sanctuary healing zones
	var zi: int = _zones.size() - 1
	while zi >= 0:
		var z: Dictionary = _zones[zi]
		var age: float = float(z["age"]) + delta
		z["age"] = age
		if age >= float(z["duration"]):
			_zones.remove_at(zi)
		else:
			var t_tick: float = float(z["tick_timer"]) + delta
			if t_tick >= 1.0:
				t_tick = 0.0
				_pulse_sanctuary_zone(z)
			z["tick_timer"] = t_tick
			_zones[zi] = z
			any_active = true
		zi -= 1

	_has_active = any_active
	queue_redraw()


func _pulse_sanctuary_zone(zone: Dictionary) -> void:
	var src_civ: Variant = zone["civ"]
	if src_civ == null:
		return
	var z_pos: Vector2 = zone["pos"]
	var z_rad: float = float(zone["radius"])
	var c_list: Array = src_civ.get("citizens")
	for u_var in c_list:
		if is_instance_valid(u_var) and u_var is Node2D:
			var u: Node2D = u_var
			if u.global_position.distance_to(z_pos) <= z_rad and u.has_method("heal"):
				u.call("heal", 10.0)


func _apply_splash_damage(impact_pos: Vector2, radius: float, damage: float, source_civ: Variant, all_civs: Array, color: Color) -> void:
	spawn_burst(impact_pos, radius, color)
	for other_var in all_civs:
		if other_var == null or other_var == source_civ:
			continue
		var c_list: Array = (other_var.get("citizens") as Array).duplicate()
		for u_var in c_list:
			if is_instance_valid(u_var) and u_var is Node2D:
				var u: Node2D = u_var
				var d: float = u.global_position.distance_to(impact_pos)
				if d <= radius and u.has_method("take_damage"):
					var mult: float = 1.0 if d <= radius * 0.6 else 0.65
					u.take_damage(damage * mult, null)
					total_aoe_hits += 1
		var b_list: Array = (other_var.get("buildings") as Array).duplicate()
		for b_var in b_list:
			if is_instance_valid(b_var) and b_var is Node2D:
				var b: Node2D = b_var
				var d: float = b.global_position.distance_to(impact_pos)
				if d <= radius + 8.0 and b.has_method("take_damage"):
					b.take_damage(damage * 0.7, null)
					total_aoe_hits += 1


func _draw() -> void:
	if not _has_active:
		return

	# Lingering Sanctuary healing zones
	for z in _zones:
		var z_pos: Vector2 = z["pos"]
		var z_rad: float = float(z["radius"])
		var col: Color = z["color"]
		var age: float = float(z["age"])
		var fade: float = clampf((float(z["duration"]) - age) / 1.5, 0.0, 1.0)
		var pulse: float = 0.85 + 0.15 * sin(age * 5.0)
		draw_circle(z_pos, z_rad, Color(col.r, col.g, col.b, 0.14 * fade * pulse))
		draw_arc(z_pos, z_rad, 0.0, TAU, 24, Color(1.0, 0.87, 0.45, 0.65 * fade), 2.0)

	# Active projectiles
	for slot in _slots:
		if not bool(slot["active"]):
			continue
		var pos: Vector2 = slot["pos"]
		var dir: Vector2 = slot["dir"]
		var col: Color = slot["color"]
		var splash: float = float(slot["splash_radius"])
		if splash > 0.0:
			draw_rect(Rect2(pos - Vector2(3, 3), Vector2(6, 6)), Color("141013"), true)
			draw_rect(Rect2(pos - Vector2(2, 2), Vector2(4, 4)), col, true)
			draw_rect(Rect2(pos - Vector2(1, 1), Vector2(2, 2)), Color("ffdf73"), true)
		else:
			var tail: Vector2 = pos - dir * 4.5
			draw_line(tail, pos, Color("141013"), 3.0)
			draw_line(tail, pos, col, 1.5)

	# Expanding explosion / heal rings
	for b in _bursts:
		var pos: Vector2 = b["pos"]
		var max_r: float = float(b["radius"])
		var col: Color = b["color"]
		var t: float = clampf(float(b["age"]) / float(b["duration"]), 0.0, 1.0)
		var r: float = lerpf(4.0, max_r, t)
		var alpha: float = 1.0 - t
		draw_arc(pos, r, 0.0, TAU, 16, Color(col.r, col.g, col.b, alpha), 2.0)
		draw_circle(pos, r * 0.45, Color(1.0, 0.87, 0.45, alpha * 0.35))

	# Dramatic vertical sky pillars (Meteor Strike / Divine Smite)
	for p in _pillars:
		var pos: Vector2 = p["pos"]
		var max_r: float = float(p["radius"])
		var col: Color = p["color"]
		var t: float = clampf(float(p["age"]) / float(p["duration"]), 0.0, 1.0)
		var alpha: float = 1.0 - t
		var beam_w: float = maxf(4.0, max_r * 0.45 * alpha)
		draw_rect(Rect2(pos.x - beam_w * 0.5, pos.y - 260.0, beam_w, 260.0), Color(col.r, col.g, col.b, alpha * 0.65), true)
		draw_rect(Rect2(pos.x - beam_w * 0.2, pos.y - 260.0, beam_w * 0.4, 260.0), Color(1.0, 0.96, 0.88, alpha * 0.85), true)
		draw_arc(pos, lerpf(8.0, max_r, t), 0.0, TAU, 24, Color(col.r, col.g, col.b, alpha), 2.5)
