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
var _bolts: Array[Dictionary] = []
var _quakes: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
var _rains: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _barrages: Array[Dictionary] = []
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
	_bolts.clear()
	_quakes.clear()
	_waves.clear()
	_rains.clear()
	_motes.clear()
	_barrages.clear()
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


func spawn_lightning_bolt(world_pos: Vector2, radius: float = 28.0, color: Color = Color("ffdf73")) -> void:
	var pts := PackedVector2Array()
	var segs: int = 8
	var top_y: float = world_pos.y - 240.0
	for i in range(segs + 1):
		var frac: float = float(i) / float(segs)
		var jitter: float = 0.0 if (i == 0 or i == segs) else randf_range(-12.0, 12.0)
		pts.append(Vector2(world_pos.x + jitter, lerpf(top_y, world_pos.y, frac)))
	var sparks: Array[Dictionary] = []
	for s in range(10):
		var ang: float = randf_range(0.0, TAU)
		sparks.append({
			"vel": Vector2(cos(ang), sin(ang)) * randf_range(28.0, 72.0),
			"size": randf_range(1.5, 3.0),
		})
	_bolts.append({
		"pos": world_pos,
		"radius": radius,
		"color": color,
		"pts": pts,
		"sparks": sparks,
		"age": 0.0,
		"duration": 0.42,
	})
	_has_active = true
	queue_redraw()


func spawn_quake_fx(world_pos: Vector2, radius: float = 72.0) -> void:
	var cracks: Array[PackedVector2Array] = []
	var crack_n: int = 7
	for c in range(crack_n):
		var base_ang: float = (float(c) / float(crack_n)) * TAU + randf_range(-0.22, 0.22)
		var line := PackedVector2Array()
		line.append(world_pos)
		var cur: Vector2 = world_pos
		var steps: int = 5
		var step_len: float = (radius * randf_range(0.72, 1.0)) / float(steps)
		for st in range(steps):
			var a: float = base_ang + randf_range(-0.42, 0.42)
			cur += Vector2(cos(a), sin(a)) * step_len
			line.append(cur)
		cracks.append(line)
	var rocks: Array[Dictionary] = []
	for r in range(16):
		var ang: float = randf_range(0.0, TAU)
		var dist: float = randf_range(6.0, radius * 0.85)
		rocks.append({
			"origin": world_pos + Vector2(cos(ang), sin(ang)) * dist,
			"vx": randf_range(-18.0, 18.0),
			"jump_h": randf_range(10.0, 26.0),
			"size": randf_range(2.0, 3.8),
		})
	_quakes.append({
		"pos": world_pos,
		"radius": radius,
		"cracks": cracks,
		"rocks": rocks,
		"age": 0.0,
		"duration": 1.15,
	})
	_has_active = true
	queue_redraw()


func spawn_wave_fx(world_pos: Vector2, radius: float = 68.0) -> void:
	var droplets: Array[Dictionary] = []
	for d in range(20):
		var ang: float = randf_range(0.0, TAU)
		droplets.append({
			"ang": ang,
			"speed": randf_range(0.65, 1.15),
			"size": randf_range(1.6, 3.2),
		})
	_waves.append({
		"pos": world_pos,
		"radius": radius,
		"droplets": droplets,
		"age": 0.0,
		"duration": 0.95,
	})
	_has_active = true
	queue_redraw()


func spawn_rain_fx(world_pos: Vector2, radius: float = 72.0, duration: float = 2.4) -> void:
	var drops: Array[Dictionary] = []
	for d in range(28):
		var ang: float = randf_range(0.0, TAU)
		var dist: float = sqrt(randf()) * radius
		drops.append({
			"target": world_pos + Vector2(cos(ang), sin(ang)) * dist,
			"phase": randf(),
			"speed": randf_range(1.4, 2.2),
		})
	_rains.append({
		"pos": world_pos,
		"radius": radius,
		"drops": drops,
		"age": 0.0,
		"duration": duration,
	})
	_has_active = true
	queue_redraw()


func spawn_rising_motes(world_pos: Vector2, radius: float, color: Color, style: String = "spark", count: int = 16) -> void:
	var items: Array[Dictionary] = []
	for i in range(count):
		var ang: float = randf_range(0.0, TAU)
		var dist: float = sqrt(randf()) * radius
		items.append({
			"origin": world_pos + Vector2(cos(ang), sin(ang)) * dist,
			"rise": randf_range(18.0, 42.0),
			"drift": randf_range(-6.0, 6.0),
			"delay": randf_range(0.0, 0.35),
		})
	_motes.append({
		"pos": world_pos,
		"radius": radius,
		"color": color,
		"style": style,
		"items": items,
		"age": 0.0,
		"duration": 1.25,
	})
	_has_active = true
	queue_redraw()


func spawn_judgment_barrage(world_pos: Vector2, radius: float, source_civ: Variant, all_civs: Array) -> void:
	var strikes: Array[Dictionary] = []
	var count: int = 5
	for i in range(count):
		var pt: Vector2 = world_pos
		if i > 0:
			var ang: float = (float(i - 1) / float(count - 1)) * TAU + randf_range(-0.3, 0.3)
			pt = world_pos + Vector2(cos(ang), sin(ang)) * randf_range(radius * 0.32, radius * 0.72)
		strikes.append({
			"pos": pt,
			"fire_time": 0.35 + float(i) * 0.34,
			"fired": false,
		})
	_barrages.append({
		"pos": world_pos,
		"radius": radius,
		"civ": source_civ,
		"all_civs": all_civs,
		"strikes": strikes,
		"age": 0.0,
		"duration": 2.35,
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

	# Animate custom miracle VFX pools
	for pool_list in [_bolts, _quakes, _waves, _rains, _motes]:
		var idx: int = pool_list.size() - 1
		while idx >= 0:
			var fx: Dictionary = pool_list[idx]
			var age: float = float(fx["age"]) + delta
			fx["age"] = age
			if age >= float(fx["duration"]):
				pool_list.remove_at(idx)
			else:
				pool_list[idx] = fx
				any_active = true
			idx -= 1

	# Tick staggered Divine Judgment barrages
	var bri: int = _barrages.size() - 1
	while bri >= 0:
		var br: Dictionary = _barrages[bri]
		var age: float = float(br["age"]) + delta
		br["age"] = age
		var strikes: Array = br["strikes"]
		for si in range(strikes.size()):
			var st: Dictionary = strikes[si]
			if not bool(st["fired"]) and age >= float(st["fire_time"]):
				st["fired"] = true
				strikes[si] = st
				var sp_pos: Vector2 = st["pos"]
				spawn_pillar_fx(sp_pos, 34.0, Color("ffdf73"))
				_apply_splash_damage(sp_pos, 34.0, 75.0, br["civ"], br["all_civs"], Color("ffdf73"))
		if age >= float(br["duration"]):
			_barrages.remove_at(bri)
		else:
			_barrages[bri] = br
			any_active = true
		bri -= 1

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

	# Dramatic vertical sky pillars (Meteor Strike / Divine Judgment)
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

	# Smite: jagged radiant lightning bolt + sparks
	for bl in _bolts:
		var pos: Vector2 = bl["pos"]
		var max_r: float = float(bl["radius"])
		var col: Color = bl["color"]
		var pts: PackedVector2Array = bl["pts"]
		var t: float = clampf(float(bl["age"]) / float(bl["duration"]), 0.0, 1.0)
		var alpha: float = 1.0 - t
		if pts.size() >= 2:
			draw_polyline(pts, Color(0.08, 0.06, 0.10, alpha * 0.7), 6.0)
			draw_polyline(pts, Color(col.r, col.g, col.b, alpha * 0.9), 3.5)
			draw_polyline(pts, Color(1.0, 0.98, 0.92, alpha), 1.5)
		draw_circle(pos, lerpf(4.0, max_r * 0.75, t), Color(1.0, 0.95, 0.75, alpha * 0.45))
		draw_arc(pos, lerpf(4.0, max_r, t), 0.0, TAU, 16, Color(col.r, col.g, col.b, alpha), 2.0)
		for sp in bl["sparks"]:
			var spos: Vector2 = pos + (sp["vel"] as Vector2) * (t * 0.45)
			var sz: float = float(sp["size"]) * alpha
			draw_rect(Rect2(spos - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(1.0, 0.96, 0.78, alpha), true)

	# Earthquake: jagged ground fissures + bouncing rock debris + tremor rings
	for q in _quakes:
		var pos: Vector2 = q["pos"]
		var max_r: float = float(q["radius"])
		var t: float = clampf(float(q["age"]) / float(q["duration"]), 0.0, 1.0)
		var alpha: float = clampf(1.25 - t * 1.25, 0.0, 1.0)
		var reveal: float = clampf(t * 3.5, 0.0, 1.0)
		for crack in q["cracks"]:
			var cpts: PackedVector2Array = crack
			var count_draw: int = clampi(int(ceilf(float(cpts.size()) * reveal)), 2, cpts.size())
			var sub := cpts.slice(0, count_draw)
			draw_polyline(sub, Color(0.14, 0.09, 0.07, alpha * 0.95), 3.6)
			draw_polyline(sub, Color(0.72, 0.48, 0.29, alpha * 0.85), 1.5)
		for rk in q["rocks"]:
			var arc_t: float = clampf(t * 1.4, 0.0, 1.0)
			if arc_t < 1.0:
				var r_orig: Vector2 = rk["origin"]
				var rx: float = r_orig.x + float(rk["vx"]) * arc_t
				var ry: float = r_orig.y - sin(arc_t * PI) * float(rk["jump_h"])
				var rsz: float = float(rk["size"])
				draw_rect(Rect2(rx - rsz * 0.5, ry - rsz * 0.5, rsz, rsz), Color(0.28, 0.20, 0.14, alpha), true)
				draw_rect(Rect2(rx - rsz * 0.3, ry - rsz * 0.3, rsz * 0.6, rsz * 0.6), Color(0.68, 0.54, 0.40, alpha), true)
		var r1: float = lerpf(8.0, max_r, clampf(t * 1.8, 0.0, 1.0))
		draw_arc(pos, r1, 0.0, TAU, 24, Color(0.71, 0.48, 0.29, alpha * 0.85), 2.5)

	# Great Flood: concentric surging tidal waves + white sea-foam droplets
	for wv in _waves:
		var pos: Vector2 = wv["pos"]
		var max_r: float = float(wv["radius"])
		var t: float = clampf(float(wv["age"]) / float(wv["duration"]), 0.0, 1.0)
		var alpha: float = 1.0 - t
		draw_circle(pos, lerpf(6.0, max_r, t), Color(0.20, 0.48, 0.68, alpha * 0.28))
		for ring_i in range(3):
			var rt: float = clampf(t * 1.35 - float(ring_i) * 0.16, 0.0, 1.0)
			if rt > 0.0 and rt < 1.0:
				var rr: float = lerpf(6.0, max_r, rt)
				var ra: float = (1.0 - rt) * 0.9
				draw_arc(pos, rr, 0.0, TAU, 24, Color(0.24, 0.55, 0.78, ra), 4.0)
				draw_arc(pos, rr + 2.0, 0.0, TAU, 24, Color(0.86, 0.95, 1.0, ra * 0.85), 1.5)
		for dr in wv["droplets"]:
			var d_rad: float = lerpf(8.0, max_r * float(dr["speed"]), t)
			var ang: float = float(dr["ang"])
			var dpos: Vector2 = pos + Vector2(cos(ang), sin(ang)) * d_rad
			var dsz: float = float(dr["size"])
			draw_rect(Rect2(dpos - Vector2(dsz, dsz) * 0.5, Vector2(dsz, dsz)), Color(0.84, 0.96, 1.0, alpha), true)

	# Gentle Rain: diagonal falling raindrops + ground ripples
	for rn in _rains:
		var pos: Vector2 = rn["pos"]
		var max_r: float = float(rn["radius"])
		var age: float = float(rn["age"])
		var dur: float = float(rn["duration"])
		var fade: float = clampf((dur - age) / 0.5, 0.0, 1.0) * clampf(age / 0.25, 0.0, 1.0)
		draw_circle(pos, max_r, Color(0.35, 0.62, 0.82, 0.10 * fade))
		for dp in rn["drops"]:
			var cyc: float = fmod(float(dp["phase"]) + age * float(dp["speed"]), 1.0)
			var tgt: Vector2 = dp["target"]
			if cyc < 0.72:
				var fall_f: float = cyc / 0.72
				var start_p: Vector2 = tgt + Vector2(-14.0, -56.0)
				var cur_p: Vector2 = start_p.lerp(tgt, fall_f)
				draw_line(cur_p - Vector2(-2.0, -7.0), cur_p, Color(0.60, 0.85, 0.98, 0.85 * fade), 1.3)
			else:
				var rip_f: float = (cyc - 0.72) / 0.28
				draw_arc(tgt, lerpf(1.0, 5.5, rip_f), 0.0, TAU, 10, Color(0.75, 0.92, 1.0, (1.0 - rip_f) * 0.7 * fade), 1.0)

	# Rising pixel motes (Mend crosses, Harvest/Inspire sparks, Resurrection souls)
	for mt in _motes:
		var col: Color = mt["color"]
		var style: String = str(mt["style"])
		var age: float = float(mt["age"])
		var dur: float = float(mt["duration"])
		for it in mt["items"]:
			var local_t: float = (age - float(it["delay"])) / maxf(0.2, dur - float(it["delay"]))
			if local_t <= 0.0 or local_t >= 1.0:
				continue
			var a: float = sin(local_t * PI)
			var orig: Vector2 = it["origin"]
			var mp := Vector2(orig.x + float(it["drift"]) * local_t, orig.y - float(it["rise"]) * local_t)
			if style == "cross":
				draw_rect(Rect2(mp.x - 2.5, mp.y - 0.8, 5.0, 1.6), Color(col.r, col.g, col.b, a), true)
				draw_rect(Rect2(mp.x - 0.8, mp.y - 2.5, 1.6, 5.0), Color(col.r, col.g, col.b, a), true)
			elif style == "soul":
				draw_circle(mp, 2.6, Color(col.r, col.g, col.b, a * 0.85))
				draw_rect(Rect2(mp.x - 1.0, mp.y + 1.5, 2.0, 3.5), Color(col.r, col.g, col.b, a * 0.45), true)
			else:
				draw_rect(Rect2(mp.x - 1.2, mp.y - 1.2, 2.4, 2.4), Color(col.r, col.g, col.b, a), true)

	# Divine Judgment sacred rune circle & strike telegraphs
	for br in _barrages:
		var pos: Vector2 = br["pos"]
		var max_r: float = float(br["radius"])
		var age: float = float(br["age"])
		var dur: float = float(br["duration"])
		var fade: float = clampf((dur - age) / 0.45, 0.0, 1.0)
		draw_circle(pos, max_r, Color(1.0, 0.87, 0.45, 0.09 * fade))
		draw_arc(pos, max_r, 0.0, TAU, 32, Color(1.0, 0.87, 0.45, 0.75 * fade), 2.0)
		draw_arc(pos, max_r * 0.62, age * 1.5, age * 1.5 + TAU * 0.75, 24, Color(1.0, 0.95, 0.75, 0.55 * fade), 1.5)
		for st in br["strikes"]:
			if not bool(st["fired"]):
				var ft: float = float(st["fire_time"])
				var rem: float = ft - age
				if rem <= 0.40 and rem > 0.0:
					var prog: float = 1.0 - (rem / 0.40)
					var sp_pos: Vector2 = st["pos"]
					draw_arc(sp_pos, lerpf(28.0, 10.0, prog), 0.0, TAU, 16, Color(1.0, 0.92, 0.55, 0.85), 1.8)
					draw_circle(sp_pos, 4.0, Color(1.0, 0.98, 0.85, prog * 0.7))
