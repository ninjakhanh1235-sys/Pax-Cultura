class_name DroppedGrimoire
extends Node2D

## Physical Grimoire/Tome dropped on the battlefield (rarely on wizard death or Library raid).
## Any friendly or enemy citizen walking within pickup range claims the spell inside.

const PICKUP_RADIUS: float = 24.0
const MAX_LIFETIME: float = 90.0

var spell_data: Dictionary = {}
var all_civs_ref: Array = []
var projectile_pool: ProjectilePool
var is_claimed: bool = false

var _age: float = 0.0
var _check_timer: float = 0.0


func setup(p_pos: Vector2, p_spell: Dictionary, p_all_civs: Array, p_pool: ProjectilePool) -> void:
	global_position = p_pos
	spell_data = p_spell.duplicate(true)
	all_civs_ref = p_all_civs
	projectile_pool = p_pool
	z_index = 18
	if projectile_pool != null:
		projectile_pool.spawn_burst(global_position, 18.0, Color("e68cf7"))
	queue_redraw()


func _process(delta: float) -> void:
	if is_claimed:
		return
	_age += delta
	if _age >= MAX_LIFETIME:
		queue_free()
		return
	_check_timer += delta
	if _check_timer >= 0.25:
		_check_timer = 0.0
		try_claim_by_nearby_unit()
	queue_redraw()


func try_claim_by_nearby_unit() -> Node2D:
	if is_claimed or spell_data.is_empty():
		return null
	for civ_var in all_civs_ref:
		var civ: Civilization = civ_var
		if civ == null:
			continue
		for u_var in civ.citizens:
			if is_instance_valid(u_var) and u_var is Node2D:
				var u: Node2D = u_var
				if u.global_position.distance_to(global_position) <= PICKUP_RADIUS:
					return claim_by_unit(u)
	return null


func claim_by_unit(unit: Node2D) -> Node2D:
	if is_claimed or not is_instance_valid(unit) or spell_data.is_empty():
		return null
	is_claimed = true
	if unit.has_method("is_magic_capable") and not bool(unit.call("is_magic_capable")):
		if unit.has_method("train_affinity"):
			unit.call("train_affinity", ArcaneSpellGenerator.AFFINITY_THRESHOLD)
	if unit.has_method("learn_spell"):
		unit.call("learn_spell", spell_data)
	var u_civ: Variant = unit.get("civ")
	if u_civ != null:
		if u_civ.has_method("record_path_investment"):
			u_civ.call("record_path_investment", "magic", 16.0)
		if u_civ is Civilization:
			(u_civ as Civilization).chronicle_notice.emit(u_civ, "Claimed stolen Grimoire: %s!" % str(spell_data.get("name", "Spell")))
	if projectile_pool != null:
		projectile_pool.spawn_burst(global_position, 28.0, Color("ffdf73"))
	queue_free()
	return unit


func _draw() -> void:
	var bob: float = sin(_age * 4.5) * 1.5
	draw_set_transform(Vector2(0.0, 4.0), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 6.0, Color(0.05, 0.05, 0.10, 0.30))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Glowing violet/gold pixel tome
	draw_circle(Vector2(0.0, -2.0 + bob), 8.0, Color(0.72, 0.36, 0.84, 0.25))
	draw_rect(Rect2(-5, -6 + bob, 10, 8), Color("141013"), true)
	draw_rect(Rect2(-4, -5 + bob, 8, 6), Color("7a3ba3"), true)
	draw_rect(Rect2(-3, -4 + bob, 6, 4), Color("f2efe9"), true)
	draw_rect(Rect2(-1, -4 + bob, 2, 4), Color("ffdf73"), true)
