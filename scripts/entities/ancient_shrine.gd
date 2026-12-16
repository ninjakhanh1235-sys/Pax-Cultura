class_name AncientShrine
extends Node2D

## Contested neutral Ancient Shrine landmark placed on the island.
## Units standing nearby passively trickle Faith Points to their civilization;
## assigning citizens to actively Pray (channel) generates rapid Faith Points
## scaled by their Faith stat, feeding directly into the Miracle pool.

const PASSIVE_RADIUS: float = 72.0

var origin_cell: Vector2i = Vector2i.ZERO
var is_constructed: bool = true
var channel_currency: String = "ancient_pray"
var hp: float = 9999.0
var max_hp: float = 9999.0

var all_civs_ref: Array = []
var projectile_pool: ProjectilePool

var _passive_timer: float = 0.0
var _pulse_phase: float = 0.0


func setup(p_cell: Vector2i, p_world: WorldMap, p_all_civs: Array, p_pool: ProjectilePool) -> void:
	origin_cell = p_cell
	all_civs_ref = p_all_civs
	projectile_pool = p_pool
	global_position = p_world.cell_to_world(origin_cell)
	p_world.clear_resource_cell(origin_cell)
	z_index = 6
	queue_redraw()


func get_interaction_radius() -> float:
	return 26.0


func _process(delta: float) -> void:
	_pulse_phase += delta * 2.2
	_passive_timer += delta
	if _passive_timer >= 1.0:
		_passive_timer = 0.0
		_tick_passive_aura()
	queue_redraw()


func _tick_passive_aura() -> void:
	for civ_var in all_civs_ref:
		var civ: Civilization = civ_var
		if civ == null:
			continue
		var near_count: int = 0
		for u_var in civ.citizens:
			if is_instance_valid(u_var) and u_var is Node2D:
				if (u_var as Node2D).global_position.distance_to(global_position) <= PASSIVE_RADIUS:
					near_count += 1
		if near_count > 0:
			civ.add_faith_points(minf(1.25, float(near_count) * 0.25), "ancient_shrine_passive")


func perform_channel_tick_for(worker: Node2D) -> int:
	if not is_instance_valid(worker):
		return 0
	var w_civ: Variant = worker.get("civ")
	if w_civ == null:
		return 0
	var faith_stat: float = float(worker.call("get_stat", "faith")) if worker.has_method("get_stat") else 50.0
	var fp_gain: float = 2.4 * (0.75 + faith_stat / 100.0)
	if w_civ.has_method("add_faith_points"):
		w_civ.call("add_faith_points", fp_gain, "ancient_shrine_pray")
	if worker.has_method("gain_stat_xp"):
		worker.call("gain_stat_xp", "faith", 1.2)
		worker.call("gain_stat_xp", "resolve", 0.6)
	if projectile_pool != null:
		projectile_pool.spawn_burst(global_position + Vector2(0, -6), 16.0, Color("ffdf73"))
	return roundi(fp_gain)


func _draw() -> void:
	# Grounded elliptical shadow
	draw_set_transform(Vector2(0.0, 6.0), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 14.0, Color(0.05, 0.05, 0.10, 0.25))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Soft pulsing devotion aura ring
	var pulse_a: float = 0.22 + 0.10 * sin(_pulse_phase)
	draw_arc(Vector2.ZERO, PASSIVE_RADIUS, 0.0, TAU, 28, Color(1.0, 0.87, 0.45, pulse_a * 0.5), 1.0)
	draw_circle(Vector2.ZERO, 16.0, Color(1.0, 0.87, 0.45, pulse_a * 0.35))

	# Ancient stone & gold monolith pixel silhouette
	draw_rect(Rect2(-10, -2, 20, 10), Color("141013"), true)
	draw_rect(Rect2(-9, -1, 18, 8), Color("8b939c"), true)
	draw_rect(Rect2(-7, -11, 4, 12), Color("f2efe9"), true)
	draw_rect(Rect2(3, -11, 4, 12), Color("f2efe9"), true)
	draw_rect(Rect2(-8, -14, 16, 4), Color("d4a237"), true)
	draw_rect(Rect2(-5, -16, 10, 2), Color("ffdf73"), true)
	draw_rect(Rect2(-2, -9, 4, 6), Color("4fd1b5"), true)
