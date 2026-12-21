class_name Civilization
extends RefCounted

## Stores a civilization's identity, stockpiles, Open-Hybrid Tech/Magic/Faith progression,
## emergent synergies, miracles, buildings, pop cap, citizen roster, combat state, and JobBoard.

signal stockpiles_changed(civ: Civilization)
signal progression_changed(civ: Civilization)
signal chronicle_notice(civ: Civilization, message: String)
signal eureka_sparked(civ: Civilization, tech_id: String, citizen: Node2D, trigger_action: String)
signal research_completed(civ: Civilization, tech_id: String)

var civ_id: String = "player"
var civ_name: String = "Pax Settlement"
var banner_color: Color = Color("257ec4")
var archetype: String = "balanced"
var home_cell: Vector2i = Vector2i.ZERO
var town_hall: Node2D = null

## Untyped Arrays to keep GDScript class dependency graph strictly acyclic.
var citizens: Array = []
var buildings: Array = []

var pop_cap: int = 5
var max_pop_limit: int = 28
var target_military_ratio: float = 0.25

const FOOD_UPKEEP_PER_UNIT_SEC: float = 0.12
const STORABLE_RESOURCES: Array[String] = ["food", "wood", "stone", "ore", "oil"]
const SELL_PRICES: Dictionary = {
	"food": 1,
	"wood": 1,
	"stone": 2,
	"ore": 3,
	"oil": 4,
}

var stockpiles: Dictionary = {
	"gold": 50,
	"food": 22,
	"wood": 15,
	"stone": 6,
	"ore": 0,
	"oil": 0,
	"knowledge": 0,
	"mana": 0,
	"devotion": 0,
}
var storage_max_total: int = 150
var resource_caps: Dictionary = {
	"food": 50,
	"wood": 45,
	"stone": 30,
	"ore": 15,
	"oil": 10,
}
var auto_sell_resources: Dictionary = {
	"food": false,
	"wood": false,
	"stone": false,
	"ore": false,
	"oil": false,
}
var food_float: float = 22.0
var food_prod_per_sec: float = 0.0
var food_cons_per_sec: float = 0.0
var net_food_per_sec: float = 0.0
const FOOD_RATE_WINDOW_SEC: float = 20.0
var _food_sim_clock: float = 0.0
var _recent_food_deposits: Array[Dictionary] = [] # [{ "t": float, "amt": float }]

## Open Hybrid Progression state (Legacy Phase 3-5)
var unlocked_nodes: Dictionary = {} # node_id -> true
var active_synergies: Array[String] = []
var miracle_cooldowns: Dictionary = {
	"fertility_blessing": 0.0,
}

## Phase 6A Asymmetric Progression state (Organic Eureka Research · Faith Miracles · Wild Magic Archive · Pillar Mixing)
var current_era: String = "stone"
var researched_techs: Dictionary = {} # tech_id -> true
var discovered_ideas: Dictionary = {} # tech_id -> { "trigger": String, "actor_role": String }
var research_progress: Dictionary = {} # tech_id -> float
var active_research_id: String = "" # strictly ONE active project at a time
var eureka_pity: Dictionary = {} # tech_id -> float (hidden pity accumulator)
var _eureka_rng := RandomNumberGenerator.new()
var _research_ui_accum: float = 0.0
const EUREKA_SPARK_COOLDOWN_SEC: float = 90.0
const STORY_EUREKA_COOLDOWN_SEC: float = 60.0
const STORY_TRIGGER_RATE_LIMIT_SEC: float = 30.0
var _eureka_cooldown_timer: float = 45.0 # Opening grace period so first Eureka feels earned
var _story_trigger_cooldowns: Dictionary = {} # story_id -> float seconds remaining
var faith_points: float = 0.0
var fervor_timer: float = 0.0
var age_of_miracles_timer: float = 0.0
var heresy_level: float = 0.0
var recent_fallen: Array[Dictionary] = [] # [{ "pos": Vector2, "role": String }]
var spell_archive: Dictionary = {} # spell_id -> Dictionary
var lost_lore: Array[Dictionary] = [] # [{ "name": String, "element": String }]
var path_investments: Dictionary = {
	"tech": 0.0,
	"faith": 0.0,
	"magic": 0.0,
}
var alignment_state: Dictionary = {}
var _famine_fp_timer: float = 0.0
var _unrest_timer: float = 0.0
var unrest_events_triggered: int = 0

## Dictionary[Vector2i, int] tracking worker claims on natural resource tiles.
var claimed_cells: Dictionary = {}

## Target autonomous workforce weights for material/progression gathering.
var workforce_weights: Dictionary = {
	"food": 0.45,
	"wood": 0.35,
	"stone": 0.20,
}

# Defense & Raid state (read by military units and CivTacticalAI)
var under_attack_timer: float = 0.0
var last_attack_pos: Vector2 = Vector2.ZERO
var raid_active: bool = false
var raid_target_pos: Vector2 = Vector2.ZERO

# Wired by GameManager to spawn/promote/summon units without cyclic scene preloads
var spawn_citizen_callable: Callable
var promote_citizen_callable: Callable
var summon_golem_callable: Callable
var drop_grimoire_callable: Callable

const PASSIVE_KNOWLEDGE_INTERVAL: float = 8.0
var _growth_timer: float = 0.0
var _passive_knowledge_timer: float = 0.0
var _next_train_archer: bool = false
var _overflow_sales_count: int = 0
var _was_starving: bool = false
var had_first_contact: bool = false
var _had_first_loss: bool = false


func setup(p_id: String, p_name: String, p_color: Color, p_home_cell: Vector2i, p_archetype: String = "balanced") -> void:
	civ_id = p_id
	civ_name = p_name
	banner_color = p_color
	home_cell = p_home_cell
	archetype = p_archetype
	_eureka_rng.seed = int(p_home_cell.x * 4999 + p_home_cell.y * 7919 + p_id.hash())
	recalculate_alignment()


func tick_civilization(delta: float) -> void:
	if under_attack_timer > 0.0:
		under_attack_timer = maxf(0.0, under_attack_timer - delta)
	if fervor_timer > 0.0:
		fervor_timer = maxf(0.0, fervor_timer - delta)
	if age_of_miracles_timer > 0.0:
		age_of_miracles_timer = maxf(0.0, age_of_miracles_timer - delta)
	if _eureka_cooldown_timer > 0.0:
		_eureka_cooldown_timer = maxf(0.0, _eureka_cooldown_timer - delta)
	if not _story_trigger_cooldowns.is_empty():
		var expired_keys: Array[String] = []
		for sk_var in _story_trigger_cooldowns.keys():
			var sk: String = str(sk_var)
			var rem: float = float(_story_trigger_cooldowns[sk]) - delta
			if rem <= 0.0:
				expired_keys.append(sk)
			else:
				_story_trigger_cooldowns[sk] = rem
		for ek in expired_keys:
			_story_trigger_cooldowns.erase(ek)
	if heresy_level > 0.0:
		heresy_level = maxf(0.0, heresy_level - 0.5 * delta)
	_unrest_timer = 0.0

	for m_key_var in miracle_cooldowns.keys():
		var mk: String = str(m_key_var)
		var cd: float = float(miracle_cooldowns[mk])
		if cd > 0.0:
			miracle_cooldowns[mk] = maxf(0.0, cd - delta)

	_prune_invalid_refs()

	# Continuous Food-Per-Second economy (staffed Farms produce, living biological units consume)
	_tick_food_economy(delta)

	# Single active research project driven by citizen Intelligence, Schools & Libraries
	_tick_active_research(delta)

	# Small baseline passive Knowledge gain while Town Hall stands
	if town_hall != null and is_instance_valid(town_hall) and not citizens.is_empty():
		_passive_knowledge_timer += delta
		if _passive_knowledge_timer >= PASSIVE_KNOWLEDGE_INTERVAL:
			_passive_knowledge_timer -= PASSIVE_KNOWLEDGE_INTERVAL
			deposit_resource("knowledge", 1)

	# Famine drops Faith Points periodically when food is empty and net rate is negative
	_famine_fp_timer += delta
	if _famine_fp_timer >= 6.0:
		_famine_fp_timer = 0.0
		if is_starving() and faith_points > 0.0:
			apply_fp_event("famine_tick")

	# Organic population spawning (paced for 1-2 hour colony growth): requires surplus food & positive net food/s
	_growth_timer += delta
	if _growth_timer >= 14.0:
		_growth_timer = 0.0
		if town_hall != null and is_instance_valid(town_hall):
			if citizens.size() < pop_cap and int(stockpiles.get("food", 0)) >= get_food_surplus_threshold() and net_food_per_sec > 0.0:
				if spawn_citizen_callable.is_valid():
					consume_food(18)
					spawn_citizen_callable.call(self, "worker")
					record_eureka_action("birth_citizen", null)
					if citizens.size() >= 10:
						record_story_eureka("growing_town", null)
					if get_holy_tier() > 0:
						apply_fp_event("prosperity_birth")


func has_unlock(node_id: String) -> bool:
	return unlocked_nodes.has(node_id)


func has_synergy(syn_id: String) -> bool:
	return active_synergies.has(syn_id)


func is_building_unlocked(b_id: String) -> bool:
	var def: Dictionary = BuildingCatalog.get_def(b_id)
	if def.is_empty():
		return false
	var req_holy: int = int(def.get("requires_holy_tier", 0))
	if req_holy > 0 and get_holy_tier() < req_holy:
		return false
	var req_tech: String = str(def.get("requires_tech", ""))
	if not req_tech.is_empty() and not has_tech(req_tech):
		return false
	var req: String = str(def.get("requires_unlock", ""))
	if not req.is_empty() and not has_unlock(req) and not has_tech(req):
		return false
	return true


func get_building_hp_multiplier(b_id: String = "") -> float:
	var mult: float = 1.25 if (has_unlock("masonry") or has_tech("masonry")) else 1.0
	if has_tech("fortification") and not b_id.is_empty():
		var def: Dictionary = BuildingCatalog.get_def(b_id)
		if bool(def.get("is_wall", false)):
			mult *= 1.35
	return mult


func try_unlock_node(node_id: String) -> bool:
	if not ProgressionCatalog.can_unlock(node_id, unlocked_nodes, stockpiles):
		return false
	var def: Dictionary = ProgressionCatalog.get_node_def(node_id)
	var curr: String = str(def["currency"])
	var cost: int = int(def["cost"])
	if not spend_cost({ curr: cost }):
		return false

	unlocked_nodes[node_id] = true
	active_synergies = ProgressionCatalog.evaluate_synergies(unlocked_nodes)
	_refresh_existing_entities_on_unlock(node_id)
	progression_changed.emit(self)
	stockpiles_changed.emit(self)
	return true


func _refresh_existing_entities_on_unlock(node_id: String) -> void:
	if node_id == "masonry":
		for b_var in buildings:
			if is_instance_valid(b_var) and b_var.has_method("refresh_max_hp_from_civ"):
				b_var.call("refresh_max_hp_from_civ")

	for c_var in citizens:
		if not is_instance_valid(c_var):
			continue
		if node_id == "metallurgy" and str(c_var.get("role")) == "soldier" and promote_citizen_callable.is_valid():
			promote_citizen_callable.call(c_var, "swordsman")
		elif c_var.has_method("refresh_stats_from_civ"):
			c_var.call("refresh_stats_from_civ")


func get_drop_off_world_pos() -> Vector2:
	if town_hall != null and is_instance_valid(town_hall):
		return town_hall.global_position
	return Vector2(float(home_cell.x + 1) * float(WorldMap.TILE_SIZE), float(home_cell.y + 1) * float(WorldMap.TILE_SIZE))


func get_nearest_dropoff_cell(from_pos: Vector2) -> Vector2i:
	var best_cell: Vector2i = home_cell
	var best_d: float = from_pos.distance_squared_to(get_drop_off_world_pos())
	for b_var in buildings:
		if not is_instance_valid(b_var):
			continue
		var b: Node2D = b_var
		if bool(b.get("is_constructed")) and bool(b.get("is_dropoff")):
			var d: float = from_pos.distance_squared_to(b.global_position)
			if d < best_d:
				best_d = d
				best_cell = b.get("origin_cell")
	return best_cell


func get_nearest_dropoff_world_pos(from_pos: Vector2) -> Vector2:
	var best_pos: Vector2 = get_drop_off_world_pos()
	var best_d: float = from_pos.distance_squared_to(best_pos)
	for b_var in buildings:
		if not is_instance_valid(b_var):
			continue
		var b: Node2D = b_var
		if bool(b.get("is_constructed")) and bool(b.get("is_dropoff")):
			var d: float = from_pos.distance_squared_to(b.global_position)
			if d < best_d:
				best_d = d
				best_pos = b.global_position
	return best_pos


func recalculate_pop_cap() -> void:
	var total: int = 0
	for b_var in buildings:
		if not is_instance_valid(b_var):
			continue
		if bool(b_var.get("is_constructed")):
			var b_id: String = str(b_var.get("building_id"))
			var def: Dictionary = BuildingCatalog.get_def(b_id)
			total += int(def.get("pop_bonus", 0))
	if has_tech("code_of_laws") and is_instance_valid(town_hall):
		total += 2
	pop_cap = clampi(maxi(4, total), 4, max_pop_limit)
	stockpiles_changed.emit(self)


func recalculate_storage_cap() -> void:
	var total: int = 0
	for b_var in buildings:
		if not is_instance_valid(b_var):
			continue
		if bool(b_var.get("is_constructed")):
			var b_id: String = str(b_var.get("building_id"))
			var def: Dictionary = BuildingCatalog.get_def(b_id)
			total += int(def.get("storage_bonus", 0))
	if has_tech("pottery"):
		total += 40
	storage_max_total = maxi(150, total)
	# Trim caps if a Shed House was destroyed and allocated > max
	var excess_cap: int = get_allocated_storage_cap() - storage_max_total
	if excess_cap > 0:
		for key in ["oil", "ore", "stone", "wood", "food"]:
			if excess_cap <= 0:
				break
			var cur_c: int = int(resource_caps.get(key, 0))
			var cut: int = mini(cur_c, excess_cap)
			resource_caps[key] = cur_c - cut
			excess_cap -= cut
			_enforce_cap_and_sell_overflow(key)
	stockpiles_changed.emit(self)


func get_allocated_storage_cap() -> int:
	var total: int = 0
	for key in STORABLE_RESOURCES:
		total += int(resource_caps.get(key, 0))
	return total


func get_free_storage_cap() -> int:
	return maxi(0, storage_max_total - get_allocated_storage_cap())


func get_resource_cap(key: String) -> int:
	return int(resource_caps.get(key, 0))


func adjust_resource_cap(key: String, delta: int) -> bool:
	if not STORABLE_RESOURCES.has(key) or delta == 0:
		return false
	var old_cap: int = int(resource_caps.get(key, 0))
	if delta < 0:
		var new_cap: int = maxi(0, old_cap + delta)
		if new_cap == old_cap:
			return false
		resource_caps[key] = new_cap
		_enforce_cap_and_sell_overflow(key)
		stockpiles_changed.emit(self)
		return true
	var free_cap: int = get_free_storage_cap()
	if free_cap <= 0:
		return false
	var add: int = mini(delta, free_cap)
	resource_caps[key] = old_cap + add
	stockpiles_changed.emit(self)
	return true


func set_auto_sell(key: String, enabled: bool) -> void:
	if not STORABLE_RESOURCES.has(key):
		return
	auto_sell_resources[key] = enabled
	if enabled:
		var have: int = int(stockpiles.get(key, 0))
		if have > 0:
			sell_resource(key, have)
			return
	stockpiles_changed.emit(self)


func is_auto_sell(key: String) -> bool:
	return bool(auto_sell_resources.get(key, false))


func get_sell_price(key: String) -> int:
	return int(SELL_PRICES.get(key, 1))


func sell_resource(key: String, requested: int) -> int:
	if not STORABLE_RESOURCES.has(key) or requested <= 0:
		return 0
	var avail: int = int(floorf(food_float)) if key == "food" else int(stockpiles.get(key, 0))
	var sold: int = mini(requested, avail)
	if sold <= 0:
		return 0
	if key == "food":
		food_float = maxf(0.0, food_float - float(sold))
		stockpiles["food"] = int(floorf(food_float))
	else:
		stockpiles[key] = avail - sold
	var gold_earned: int = sold * get_sell_price(key)
	stockpiles["gold"] = int(stockpiles.get("gold", 0)) + gold_earned
	stockpiles_changed.emit(self)
	return gold_earned


func _enforce_cap_and_sell_overflow(key: String) -> void:
	if not STORABLE_RESOURCES.has(key):
		return
	var cap: int = 0 if is_auto_sell(key) else int(resource_caps.get(key, 0))
	var cur: int = int(floorf(food_float)) if key == "food" else int(stockpiles.get(key, 0))
	if cur > cap:
		var overflow: int = cur - cap
		if key == "food":
			food_float = maxf(0.0, food_float - float(overflow))
			stockpiles["food"] = int(floorf(food_float))
		else:
			stockpiles[key] = cap
		stockpiles["gold"] = int(stockpiles.get("gold", 0)) + overflow * get_sell_price(key)


func can_afford(cost: Dictionary) -> bool:
	for k_var in cost.keys():
		var k: String = str(k_var)
		if int(stockpiles.get(k, 0)) < int(cost[k]):
			return false
	return true


func spend_cost(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for k_var in cost.keys():
		var k: String = str(k_var)
		stockpiles[k] = int(stockpiles.get(k, 0)) - int(cost[k])
		if k == "food":
			food_float = maxf(0.0, float(stockpiles["food"]))
	stockpiles_changed.emit(self)
	return true


func get_overflow_gold_mult() -> float:
	return 1.25 if has_tech("currency") else 1.0


func get_building_upgrade_cost_mult() -> float:
	return 0.85 if has_tech("currency") else 1.0


func _award_overflow_sale_gold(key: String, amount: int) -> void:
	if amount <= 0:
		return
	var earned: int = maxi(1, roundi(float(amount * get_sell_price(key)) * get_overflow_gold_mult()))
	stockpiles["gold"] = int(stockpiles.get("gold", 0)) + earned
	_overflow_sales_count += 1
	if key == "food":
		record_story_eureka("overflow_waste", null)
	if _overflow_sales_count >= 5:
		record_story_eureka("surplus_trade", null)


func deposit_at_capital(key: String, amount: int) -> void:
	if amount <= 0 or key.is_empty():
		return
	# All physical trade/craft materials deposited at the Capital are automatically sold for Gold!
	if key == "wood" or key == "stone" or key == "ore" or key == "oil":
		_award_overflow_sale_gold(key, amount)
		stockpiles_changed.emit(self)
		return
	deposit_resource(key, amount)


func sync_shed_stockpiles() -> void:
	for k in ["wood", "stone", "ore", "oil"]:
		var total_in_sheds: int = 0
		for b_var in buildings:
			if is_instance_valid(b_var) and bool(b_var.get("is_constructed")) and str(b_var.get("building_id")) == "shed_house":
				var inv: Dictionary = b_var.get("local_inventory")
				total_in_sheds += int(inv.get(k, 0))
		stockpiles[k] = total_in_sheds
	stockpiles_changed.emit(self)


func find_delivery_target(res_key: String, from_pos: Vector2) -> Node2D:
	# Priority 1: Operational buildings requesting this resource (e.g. Barracks needing Stone for Slingshotter)
	# Priority 2: Storage Sheds below their requested minimum reserve
	# Priority 3 (Default): Capital (Town Hall), where physical resources are automatically sold for Gold
	if res_key == "wood" or res_key == "stone" or res_key == "ore" or res_key == "oil":
		var best_b: Node2D = null
		var best_prio: int = 0
		var best_d: float = INF
		for b_var in buildings:
			if not is_instance_valid(b_var) or not bool(b_var.get("is_constructed")):
				continue
			var b: Node2D = b_var
			if not b.has_method("get_requested_amount") or not b.has_method("get_request_priority"):
				continue
			var req_amt: int = int(b.call("get_requested_amount", res_key))
			if req_amt <= 0:
				continue
			var prio: int = int(b.call("get_request_priority"))
			var d: float = from_pos.distance_squared_to(b.global_position)
			if prio > best_prio or (prio == best_prio and d < best_d):
				best_prio = prio
				best_d = d
				best_b = b
		if best_b != null:
			return best_b
	if is_instance_valid(town_hall):
		return town_hall
	return null


func get_highest_priority_requested_resource(from_pos: Vector2) -> Dictionary:
	var best_b: Node2D = null
	var best_key: String = ""
	var best_prio: int = 0
	var best_d: float = INF
	for b_var in buildings:
		if not is_instance_valid(b_var) or not bool(b_var.get("is_constructed")):
			continue
		var b: Node2D = b_var
		if not b.has_method("get_requested_amount") or not b.has_method("get_request_priority"):
			continue
		var prio: int = int(b.call("get_request_priority"))
		if prio <= 0:
			continue
		for rk in ["stone", "wood", "ore", "oil"]:
			var req_amt: int = int(b.call("get_requested_amount", rk))
			if req_amt > 0:
				var d: float = from_pos.distance_squared_to(b.global_position)
				if prio > best_prio or (prio == best_prio and d < best_d):
					best_prio = prio
					best_d = d
					best_b = b
					best_key = rk
	if best_b == null:
		return {}
	return { "building": best_b, "key": best_key, "priority": best_prio }


func find_shed_with_resource(res_key: String, from_pos: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d: float = INF
	for b_var in buildings:
		if not is_instance_valid(b_var) or not bool(b_var.get("is_constructed")):
			continue
		if str(b_var.get("building_id")) != "shed_house":
			continue
		var inv: Dictionary = b_var.get("local_inventory")
		if int(inv.get(res_key, 0)) <= 0:
			continue
		var b: Node2D = b_var
		var d: float = from_pos.distance_squared_to(b.global_position)
		if d < best_d:
			best_d = d
			best = b
	return best


func deposit_resource(key: String, amount: int) -> void:
	if amount <= 0 or key.is_empty():
		return
	if STORABLE_RESOURCES.has(key):
		if is_auto_sell(key):
			stockpiles["gold"] = int(stockpiles.get("gold", 0)) + amount * get_sell_price(key)
			stockpiles_changed.emit(self)
			return
		var cap: int = int(resource_caps.get(key, 50))
		if key == "food":
			_recent_food_deposits.append({ "t": _food_sim_clock, "amt": float(amount) })
			food_float = maxf(0.0, food_float + float(amount))
			var new_f: int = int(floorf(food_float))
			if new_f > cap:
				var ov_f: int = new_f - cap
				food_float = maxf(0.0, food_float - float(ov_f))
				_award_overflow_sale_gold("food", ov_f)
			stockpiles["food"] = int(floorf(food_float))
		else:
			var cur_val: int = int(stockpiles.get(key, 0))
			var total_val: int = cur_val + amount
			if total_val > cap:
				var ov: int = total_val - cap
				stockpiles[key] = cap
				_award_overflow_sale_gold(key, ov)
			else:
				stockpiles[key] = total_val
		stockpiles_changed.emit(self)
		return
	var current_val: int = int(stockpiles.get(key, 0))
	stockpiles[key] = current_val + amount
	stockpiles_changed.emit(self)


func consume_food(requested: int) -> int:
	var avail: int = int(floorf(food_float))
	var taken: int = mini(requested, avail)
	if taken > 0:
		food_float = maxf(0.0, food_float - float(taken))
		stockpiles["food"] = int(floorf(food_float))
		stockpiles_changed.emit(self)
	return taken


func _tick_food_economy(delta: float) -> void:
	_food_sim_clock += delta
	# Prune rolling 20s window of discrete food deliveries (foraging, hunting, miracles)
	var cutoff: float = _food_sim_clock - FOOD_RATE_WINDOW_SEC
	while not _recent_food_deposits.is_empty() and float(_recent_food_deposits[0]["t"]) < cutoff:
		_recent_food_deposits.pop_front()
	var recent_forage_total: float = 0.0
	for entry in _recent_food_deposits:
		recent_forage_total += float(entry["amt"])
	var window_span: float = clampf(_food_sim_clock, 5.0, FOOD_RATE_WINDOW_SEC)
	var forage_rate: float = recent_forage_total / window_span

	# Keep food_float synced if external code mutated stockpiles["food"] directly
	var int_food: int = int(stockpiles.get("food", 0))
	if absf(food_float - float(int_food)) > 1.05:
		food_float = float(maxi(0, int_food))

	var farm_prod: float = 0.0
	for b_var in buildings:
		if is_instance_valid(b_var) and b_var.has_method("get_farm_food_per_sec"):
			farm_prod += float(b_var.call("get_farm_food_per_sec"))

	var bio_units: int = 0
	for c_var in citizens:
		if is_instance_valid(c_var):
			var r: String = str(c_var.get("role"))
			if r != "stone_golem" and r != "radiant_avatar" and r != "tank" and r != "mech" and r != "catapult" and r != "cannon":
				bio_units += 1

	var upkeep_per_unit: float = FOOD_UPKEEP_PER_UNIT_SEC * (0.80 if has_tech("controlled_fire") else 1.0)
	food_cons_per_sec = float(bio_units) * upkeep_per_unit
	# Reported rate includes both continuous Farms/Pastures AND rolling foraging/hunting deliveries
	food_prod_per_sec = farm_prod + forage_rate
	net_food_per_sec = food_prod_per_sec - food_cons_per_sec

	var currently_starving: bool = is_starving()
	if _was_starving and not currently_starving and count_buildings("farm", false) > 0:
		record_story_eureka("drought_lesson", null)
		if has_tech("iron_smelting"):
			record_story_eureka("famine_recovery", null)
	_was_starving = currently_starving

	# Apply ONLY continuous farm production minus upkeep to food_float (foraged food was already added in deposit_resource)
	var continuous_net: float = farm_prod - food_cons_per_sec
	var prev_int: int = int(floorf(food_float))
	food_float = maxf(0.0, food_float + continuous_net * delta)
	var food_cap: int = 0 if is_auto_sell("food") else int(resource_caps.get("food", 50))
	var new_int: int = int(floorf(food_float))
	if new_int > food_cap:
		var ov_food: int = new_int - food_cap
		food_float = maxf(0.0, food_float - float(ov_food))
		_award_overflow_sale_gold("food", ov_food)
		new_int = int(floorf(food_float))
		stockpiles["food"] = new_int
		stockpiles_changed.emit(self)
	elif new_int != prev_int:
		stockpiles["food"] = new_int
		stockpiles_changed.emit(self)


func is_starving() -> bool:
	return food_float <= 0.01 and net_food_per_sec < 0.0


func notify_under_attack(world_pos: Vector2) -> void:
	under_attack_timer = 14.0
	last_attack_pos = world_pos


func claim_cell(cell: Vector2i) -> void:
	if cell.x < 0:
		return
	claimed_cells[cell] = int(claimed_cells.get(cell, 0)) + 1


func unclaim_cell(cell: Vector2i) -> void:
	if cell.x < 0 or not claimed_cells.has(cell):
		return
	var next_v: int = int(claimed_cells[cell]) - 1
	if next_v <= 0:
		claimed_cells.erase(cell)
	else:
		claimed_cells[cell] = next_v


func count_buildings(b_id: String, include_blueprints: bool = true) -> int:
	var n: int = 0
	for b_var in buildings:
		if not is_instance_valid(b_var):
			continue
		if str(b_var.get("building_id")) == b_id:
			if include_blueprints or bool(b_var.get("is_constructed")):
				n += 1
	return n


func count_unfinished_blueprints() -> int:
	var n: int = 0
	for b_var in buildings:
		if is_instance_valid(b_var) and not bool(b_var.get("is_constructed")):
			n += 1
	return n


func count_role(role_name: String) -> int:
	var n: int = 0
	for c_var in citizens:
		if is_instance_valid(c_var) and str(c_var.get("role")) == role_name:
			n += 1
	return n


func get_food_surplus_threshold() -> int:
	var desired: int = clampi(18 + citizens.size() * 2, 24, 48)
	var food_cap: int = int(resource_caps.get("food", 50))
	if food_cap >= 18:
		return mini(desired, food_cap)
	return desired


func count_military() -> int:
	var n: int = 0
	for c_var in citizens:
		if is_instance_valid(c_var):
			var r: String = str(c_var.get("role"))
			if r != "worker" and r != "scout":
				n += 1
	return n


func count_modes() -> Dictionary:
	var auto_count: int = 0
	var manual_count: int = 0
	for c in citizens:
		if not is_instance_valid(c):
			continue
		if c.is_manual():
			manual_count += 1
		else:
			auto_count += 1
	return { "auto": auto_count, "manual": manual_count, "total": auto_count + manual_count }


func try_train_military(force_manual: bool = false) -> bool:
	if count_buildings("training_grounds", false) <= 0 and count_buildings("barracks", false) <= 0 and count_buildings("mech_bay", false) <= 0:
		return false
	if not promote_citizen_callable.is_valid():
		return false
	var mil_cost: Dictionary = { "gold": 12, "food": 10, "wood": 6 } if has_tech("mass_production") else { "gold": 15, "food": 12, "wood": 8 }
	if not can_afford(mil_cost):
		return false
	if not force_manual:
		var desired: int = maxi(1, floori(float(citizens.size()) * target_military_ratio))
		if count_military() >= desired:
			return false

	var candidate: Node2D = _find_promotable_worker(force_manual)
	if candidate == null:
		return false

	spend_cost(mil_cost)
	var melee_role: String = get_frontline_unit_role()
	var ranged_role: String = get_ranged_unit_role()
	var new_role: String = ranged_role if _next_train_archer else melee_role
	_next_train_archer = not _next_train_archer
	promote_citizen_callable.call(candidate, new_role)
	return true


func get_frontline_unit_role() -> String:
	var era_idx: int = EraCatalog.get_era_index(current_era)
	if era_idx >= 6 or has_tech("plasma_weapons"):
		return "plasma_trooper"
	if era_idx >= 5 or has_tech("radio"):
		return "rifleman"
	if era_idx >= 4 or has_tech("gunpowder"):
		return "musketeer"
	if era_idx >= 2 or has_tech("iron_smelting"):
		return "knight"
	if era_idx >= 1 or has_tech("bronze_working") or has_unlock("metallurgy"):
		return "swordsman"
	if has_tech("stone_tools") or has_tech("stoneworking"):
		return "spearman"
	return "clubman"


func get_ranged_unit_role() -> String:
	var era_idx: int = EraCatalog.get_era_index(current_era)
	if era_idx >= 6 or has_tech("plasma_weapons"):
		return "plasma_trooper"
	if era_idx >= 5 or has_tech("radio"):
		return "rifleman"
	if era_idx >= 4 or has_tech("gunpowder"):
		return "musketeer"
	if has_tech("feudalism"):
		return "crossbowman"
	if has_tech("hunting") or era_idx >= 1:
		return "archer"
	return "slingshotter"


func can_recruit_specialist(spec_role: String) -> bool:
	match spec_role:
		"pyromancer":
			return has_unlock("pyromancy") and count_buildings("arcane_obelisk", false) > 0 \
				and can_afford({ "food": 15, "mana": 15 }) and _find_promotable_worker(true) != null
		"priest":
			return has_unlock("shrine_worship") and count_buildings("wayshrine", false) > 0 \
				and can_afford({ "food": 15, "devotion": 15 }) and _find_promotable_worker(true) != null
		"templar":
			var has_struct: bool = count_buildings("barracks", false) > 0 or count_buildings("wayshrine", false) > 0
			return has_unlock("zealotry") and has_struct \
				and can_afford({ "food": 15, "devotion": 15 }) and _find_promotable_worker(true) != null
		"stone_golem":
			return has_unlock("geomancy") and count_buildings("arcane_obelisk", false) > 0 \
				and can_afford({ "stone": 20, "mana": 20 }) and citizens.size() < pop_cap + 2
		_:
			return false


func try_recruit_specialist(spec_role: String, force_manual: bool = false) -> bool:
	if not can_recruit_specialist(spec_role):
		return false
	match spec_role:
		"pyromancer":
			var cand: Node2D = _find_promotable_worker(force_manual)
			if cand == null or not promote_citizen_callable.is_valid():
				return false
			spend_cost({ "food": 15, "mana": 15 })
			promote_citizen_callable.call(cand, "pyromancer")
			return true
		"priest":
			var cand: Node2D = _find_promotable_worker(force_manual)
			if cand == null or not promote_citizen_callable.is_valid():
				return false
			spend_cost({ "food": 15, "devotion": 15 })
			promote_citizen_callable.call(cand, "priest")
			return true
		"templar":
			var cand: Node2D = _find_promotable_worker(force_manual)
			if cand == null or not promote_citizen_callable.is_valid():
				return false
			spend_cost({ "food": 15, "devotion": 15 })
			promote_citizen_callable.call(cand, "templar")
			return true
		"stone_golem":
			if not summon_golem_callable.is_valid():
				return false
			spend_cost({ "stone": 20, "mana": 20 })
			summon_golem_callable.call(self)
			return true
		_:
			return false


func can_cast_fertility_blessing() -> bool:
	return can_cast_spell("fertility_blessing")


func is_spell_unlocked(spell_id: String) -> bool:
	var def: Dictionary = SpellCatalog.get_def(spell_id)
	if def.is_empty():
		return false
	var req: String = str(def.get("requires_unlock", ""))
	return req.is_empty() or has_unlock(req)


func get_spell_cooldown(spell_id: String) -> float:
	return float(miracle_cooldowns.get(spell_id, 0.0))


func can_cast_spell(spell_id: String) -> bool:
	if not is_spell_unlocked(spell_id):
		return false
	if get_spell_cooldown(spell_id) > 0.0:
		return false
	var def: Dictionary = SpellCatalog.get_def(spell_id)
	var curr: String = str(def.get("currency", "devotion"))
	var cost: int = int(def.get("cost", 25))
	return int(stockpiles.get(curr, 0)) >= cost


func spend_and_start_spell_cooldown(spell_id: String) -> bool:
	if not can_cast_spell(spell_id):
		return false
	var def: Dictionary = SpellCatalog.get_def(spell_id)
	var curr: String = str(def.get("currency", "devotion"))
	var cost: int = int(def.get("cost", 25))
	if not spend_cost({ curr: cost }):
		return false
	var base_cd: float = float(def.get("cooldown", 20.0))
	miracle_cooldowns[spell_id] = base_cd * (0.65 if has_synergy("mystic_theocracy") else 1.0)
	return true


func cast_fertility_blessing(world_map: WorldMap) -> int:
	if world_map == null or not spend_and_start_spell_cooldown("fertility_blessing"):
		return 0

	var sprouted: int = world_map.sprout_fertility_flora(home_cell, 5, 4)
	deposit_resource("food", 25)
	for c_var in citizens:
		if is_instance_valid(c_var):
			if c_var.has_method("heal"):
				c_var.call("heal", 30.0)
			if c_var.has_method("restore_hunger"):
				c_var.call("restore_hunger", 40.0)
	return sprouted


func _find_promotable_worker(allow_manual: bool) -> Node2D:
	var fallback: Node2D = null
	for c_var in citizens:
		if not is_instance_valid(c_var):
			continue
		if str(c_var.get("role")) == "worker":
			if not c_var.is_manual():
				return c_var
			elif allow_manual and fallback == null:
				fallback = c_var
	return fallback


func get_unfinished_or_damaged_building(from_pos: Vector2) -> Node2D:
	var best: Node2D = null
	var best_score: float = INF
	for b_var in buildings:
		if not is_instance_valid(b_var):
			continue
		var b: Node2D = b_var
		var needs_work: bool = (not bool(b.get("is_constructed"))) or (float(b.get("hp")) < float(b.get("max_hp")) * 0.85)
		if not needs_work:
			continue
		var assigned_n: int = 0
		for c_var in citizens:
			if is_instance_valid(c_var) and c_var.get("target_building") == b:
				assigned_n += 1
		if assigned_n >= 2:
			continue
		var dist: float = from_pos.distance_to(b.global_position)
		var score: float = dist + float(assigned_n) * 48.0
		if score < best_score:
			best_score = score
			best = b
	return best


func _get_channel_building_needing_worker(from_pos: Vector2) -> Node2D:
	if citizens.size() < 3:
		return null
	# Keep at least 2 citizens free for gathering/building unless manually assigned
	var total_channeling: int = 0
	for c_var in citizens:
		if is_instance_valid(c_var) and is_instance_valid(c_var.get("target_building")):
			var tb: Node2D = c_var.get("target_building")
			if bool(tb.get("is_constructed")) and not str(tb.get("channel_currency")).is_empty():
				total_channeling += 1
	if total_channeling >= maxi(1, citizens.size() - 2):
		return null
	var best: Node2D = null
	var best_d: float = INF
	for b_var in buildings:
		if not is_instance_valid(b_var):
			continue
		var b: Node2D = b_var
		if not bool(b.get("is_constructed")):
			continue
		if str(b.get("channel_currency")).is_empty():
			continue
		var channelers: int = 0
		for c_var in citizens:
			if is_instance_valid(c_var) and c_var.get("target_building") == b:
				channelers += 1
		if channelers >= 1:
			continue
		var d: float = from_pos.distance_to(b.global_position)
		if d < best_d:
			best_d = d
			best = b
	return best


func request_job(citizen: Node2D, world_map: WorldMap) -> Dictionary:
	# Priority 1: Unfinished blueprints or damaged structures
	var b_job: Node2D = get_unfinished_or_damaged_building(citizen.global_position)
	if b_job != null:
		return { "type": "build", "building": b_job }

	# Priority 2: Staff constructed Library / Arcane Obelisk / Wayshrine with 1 channeler
	var chan_b: Node2D = _get_channel_building_needing_worker(citizen.global_position)
	if chan_b != null:
		return { "type": "channel", "building": chan_b }

	# Priority 2b: Fulfill active Resource Requests (Operational buildings first, then Shed min-reserves)
	var req_info: Dictionary = get_highest_priority_requested_resource(citizen.global_position)
	if not req_info.is_empty():
		var req_key: String = str(req_info["key"])
		var req_prio: int = int(req_info["priority"])
		if req_prio >= 2:
			var src_shed: Node2D = find_shed_with_resource(req_key, citizen.global_position)
			if src_shed != null:
				return { "type": "fetch_shed", "shed": src_shed, "key": req_key }
		var req_cell: Vector2i = world_map.find_nearest_resource(world_map.world_to_cell(citizen.global_position), req_key, 38, claimed_cells)
		if req_cell.x >= 0:
			return { "type": "harvest", "cell": req_cell, "key": req_key }

	# Priority 3: Balanced resource harvesting
	var active_counts: Dictionary = { "food": 0, "wood": 0, "stone": 0, "ore": 0, "mana": 0, "devotion": 0 }
	var total_workers: int = 0
	for c in citizens:
		if not is_instance_valid(c) or c == citizen:
			continue
		var k: String = c.get_assigned_resource_key()
		if active_counts.has(k):
			active_counts[k] = int(active_counts[k]) + 1
			total_workers += 1

	var desired_order: Array[String] = []
	var food_stock: int = int(stockpiles.get("food", 0))
	if food_stock < maxi(12, citizens.size() * 6):
		desired_order = ["food", "wood", "stone"]
	else:
		var denom: float = float(maxi(1, total_workers + 1))
		var deficits: Array[Dictionary] = []
		for key_var in workforce_weights.keys():
			var k: String = str(key_var)
			var target_ratio: float = float(workforce_weights[k])
			if target_ratio <= 0.0:
				continue
			var current_ratio: float = float(int(active_counts.get(k, 0))) / denom
			deficits.append({ "key": k, "deficit": target_ratio - current_ratio })
		deficits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["deficit"]) > float(b["deficit"])
		)
		for item in deficits:
			desired_order.append(str(item["key"]))

	var origin: Vector2i = world_map.world_to_cell(citizen.global_position)
	for res_key in desired_order:
		var cell: Vector2i = world_map.find_nearest_resource(origin, res_key, 28, claimed_cells)
		if cell.x < 0:
			cell = world_map.find_nearest_resource(home_cell, res_key, 48, claimed_cells)
		if cell.x >= 0:
			return { "type": "harvest", "key": res_key, "cell": cell }

	return {}


func is_alive() -> bool:
	_prune_invalid_refs()
	return not buildings.is_empty() or not citizens.is_empty()


func _prune_invalid_refs() -> void:
	var ci: int = citizens.size() - 1
	while ci >= 0:
		if not is_instance_valid(citizens[ci]):
			citizens.remove_at(ci)
		ci -= 1
	var bi: int = buildings.size() - 1
	while bi >= 0:
		if not is_instance_valid(buildings[bi]):
			buildings.remove_at(bi)
		bi -= 1


# --- Organic Eureka Progression, Education & Single-Project Research Loop ---

func has_tech(tech_id: String) -> bool:
	return researched_techs.has(tech_id)


func get_average_intelligence() -> float:
	var total_int: float = 0.0
	var count_u: int = 0
	for c_var in citizens:
		if is_instance_valid(c_var):
			var c_int: float = float(c_var.call("get_stat", "intelligence")) if c_var.has_method("get_stat") else 50.0
			total_int += c_int
			count_u += 1
	if count_u == 0:
		return 50.0
	return total_int / float(count_u)


func get_parental_inheritance_weight() -> float:
	return 0.35 if has_tech("language") else 0.25


func get_spell_passdown_range() -> float:
	return 112.0 if has_tech("language") else 56.0


func get_stat_xp_cap_mult(stat_key: String) -> float:
	if has_tech("philosophy") and (stat_key == "intelligence" or stat_key == "magic_aptitude" or stat_key == "faith"):
		return 1.40
	return CitizenStats.XP_CAP_MULTIPLIER


func get_eureka_infra_multiplier() -> float:
	var lib_n: int = count_buildings("library", false)
	var sch_n: int = count_buildings("school", false)
	var base_mult: float = 1.0 + minf(0.75, float(lib_n) * 0.25) + minf(0.45, float(sch_n) * 0.15)
	if has_tech("language"):
		base_mult *= 1.15
	return base_mult * float(alignment_state.get("eureka_chance_mult", 1.0))


func get_research_rate_per_sec() -> float:
	var avg_int: float = get_average_intelligence()
	var rate: float = 0.35 + (avg_int / 100.0) * 0.65 + minf(0.60, float(citizens.size()) * 0.04)
	var phil_mult: float = 1.20 if has_tech("philosophy") else 1.0

	# Staffed Schools & Libraries directly accelerate active research scaled by the worker's Intelligence
	for c_var in citizens:
		if not is_instance_valid(c_var):
			continue
		if int(c_var.get("state")) != Citizen.State.CHANNELING:
			continue
		var tb: Variant = c_var.get("target_building")
		if not is_instance_valid(tb):
			continue
		var b_id: String = str(tb.get("building_id"))
		if b_id == "school" or b_id == "library":
			var c_int: float = float(c_var.call("get_stat", "intelligence")) if c_var.has_method("get_stat") else 50.0
			if b_id == "school":
				rate += (0.85 + (c_int / 100.0) * 1.45) * phil_mult
			else:
				rate += (0.70 + (c_int / 100.0) * 1.25) * phil_mult

	var lib_n: int = count_buildings("library", false)
	var sch_n: int = count_buildings("school", false)
	var infra_mult: float = 1.0 + minf(0.66, float(lib_n) * 0.22) + minf(0.36, float(sch_n) * 0.12)
	var mix_mult: float = float(alignment_state.get("research_speed_mult", 1.0))
	if has_tech("code_of_laws") and mix_mult > 1.0:
		mix_mult += 0.10
	return rate * infra_mult * mix_mult


func _get_backlog_spark_mult() -> float:
	var waiting: int = discovered_ideas.size()
	if waiting >= 4:
		return 0.15
	if waiting >= 2:
		return 0.35
	return 1.0


func record_story_eureka(story_id: String, actor: Node2D = null, bypass_cooldown: bool = false, rate_limit_override: float = -1.0, min_chance: float = 0.0) -> String:
	if float(_story_trigger_cooldowns.get(story_id, 0.0)) > 0.0:
		return ""
	var eligible: Array[String] = EraCatalog.get_eligible_story_techs(story_id, researched_techs, discovered_ideas)
	if eligible.is_empty():
		return ""
	var rl: float = rate_limit_override if rate_limit_override >= 0.0 else STORY_TRIGGER_RATE_LIMIT_SEC
	_story_trigger_cooldowns[story_id] = rl

	var actor_int: float = get_average_intelligence()
	if is_instance_valid(actor) and actor.has_method("get_stat"):
		actor_int = float(actor.call("get_stat", "intelligence"))
	var backlog_mult: float = 1.0 if bypass_cooldown else _get_backlog_spark_mult()
	var story_p: float = clampf(0.25 + (actor_int / 100.0) * 0.25, 0.25, 0.50) * backlog_mult
	if min_chance > 0.0:
		story_p = clampf(min_chance + (actor_int / 100.0) * 0.15, min_chance, 0.95)
	if has_tech("language"):
		story_p = minf(0.95, story_p * 1.15)

	for t_id in eligible:
		var tdef: Dictionary = EraCatalog.get_tech_def(t_id)
		var prev_pity: float = float(eureka_pity.get(t_id, 0.0))
		var next_pity: float = prev_pity + 45.0
		eureka_pity[t_id] = next_pity
		var pity_req: float = maxf(1.0, float(tdef.get("pity_threshold", 90.0)))
		# Always bank the +45 pity; routine story triggers respect global cooldown, deliberate stunts bypass it
		if not bypass_cooldown and _eureka_cooldown_timer > 0.0:
			continue
		if next_pity >= pity_req or _eureka_rng.randf() < story_p:
			spark_idea(t_id, story_id, actor)
			if not bypass_cooldown:
				_eureka_cooldown_timer = STORY_EUREKA_COOLDOWN_SEC
			return t_id
	return ""


func record_eureka_action(action_id: String, actor: Node2D = null) -> String:
	var eligible: Array[String] = EraCatalog.get_eligible_eureka_techs(action_id, researched_techs, discovered_ideas)
	if eligible.is_empty():
		return ""

	var actor_int: float = get_average_intelligence()
	if is_instance_valid(actor) and actor.has_method("get_stat"):
		actor_int = float(actor.call("get_stat", "intelligence"))
	var int_mult: float = 0.55 + (actor_int / 50.0) * 0.85
	var infra_mult: float = get_eureka_infra_multiplier()

	for t_id in eligible:
		var tdef: Dictionary = EraCatalog.get_tech_def(t_id)
		var prev_pity: float = float(eureka_pity.get(t_id, 0.0))
		var next_pity: float = prev_pity + int_mult * infra_mult
		eureka_pity[t_id] = next_pity

		var pity_req: float = maxf(1.0, float(tdef.get("pity_threshold", 90.0)))
		var pity_ratio: float = next_pity / pity_req
		if _eureka_cooldown_timer > 0.0:
			continue
		var base_p: float = float(tdef.get("eureka_base_chance", 0.008)) * _get_backlog_spark_mult()
		var roll_p: float = 1.0 if pity_ratio >= 1.0 else minf(0.45, base_p * int_mult * infra_mult * (1.0 + pity_ratio * pity_ratio * 2.5))
		if _eureka_rng.randf() < roll_p:
			spark_idea(t_id, action_id, actor)
			_eureka_cooldown_timer = EUREKA_SPARK_COOLDOWN_SEC
			return t_id
	return ""


func spark_idea(tech_id: String, trigger_action: String = "", actor: Node2D = null) -> bool:
	if not EraCatalog.has_tech(tech_id) or researched_techs.has(tech_id) or discovered_ideas.has(tech_id):
		return false
	var actor_role: String = str(actor.get("role")) if is_instance_valid(actor) else "citizen"
	discovered_ideas[tech_id] = {
		"trigger": trigger_action,
		"actor_role": actor_role,
	}
	eureka_pity.erase(tech_id)
	if not research_progress.has(tech_id):
		research_progress[tech_id] = 0.0

	var tdef: Dictionary = EraCatalog.get_tech_def(tech_id)
	var trig_desc: String = EraCatalog.describe_trigger(trigger_action) if not trigger_action.is_empty() else "inspiration"
	chronicle_notice.emit(self, "EUREKA! Idea sparked for %s (from %s)!" % [str(tdef.get("name", tech_id)), trig_desc])
	eureka_sparked.emit(self, tech_id, actor, trigger_action)
	progression_changed.emit(self)
	return true


func set_active_research(tech_id: String) -> bool:
	if not discovered_ideas.has(tech_id) or researched_techs.has(tech_id):
		return false
	active_research_id = tech_id
	if not research_progress.has(tech_id):
		research_progress[tech_id] = 0.0
	progression_changed.emit(self)
	return true


func pause_active_research() -> void:
	if active_research_id.is_empty():
		return
	active_research_id = ""
	progression_changed.emit(self)


func get_research_progress_ratio(tech_id: String) -> float:
	if researched_techs.has(tech_id):
		return 1.0
	var cost_mult: float = float(alignment_state.get("tech_cost_mult", 1.0))
	var req: float = EraCatalog.get_research_work_required(tech_id, cost_mult)
	var cur: float = float(research_progress.get(tech_id, 0.0))
	return clampf(cur / maxf(1.0, req), 0.0, 1.0)


func _tick_active_research(delta: float) -> void:
	if active_research_id.is_empty():
		return
	if not discovered_ideas.has(active_research_id) or researched_techs.has(active_research_id):
		active_research_id = ""
		return
	var rate: float = get_research_rate_per_sec()
	var next_prog: float = float(research_progress.get(active_research_id, 0.0)) + rate * delta
	research_progress[active_research_id] = next_prog

	var cost_mult: float = float(alignment_state.get("tech_cost_mult", 1.0))
	var req: float = EraCatalog.get_research_work_required(active_research_id, cost_mult)
	if next_prog >= req:
		_complete_research(active_research_id)
		return

	_research_ui_accum += delta
	if _research_ui_accum >= 0.5:
		_research_ui_accum = 0.0
		progression_changed.emit(self)


func _complete_research(tech_id: String) -> void:
	if researched_techs.has(tech_id):
		return
	var tdef: Dictionary = EraCatalog.get_tech_def(tech_id)
	researched_techs[tech_id] = true
	discovered_ideas.erase(tech_id)
	eureka_pity.erase(tech_id)
	research_progress.erase(tech_id)
	if active_research_id == tech_id:
		active_research_id = ""

	record_path_investment("tech", float(tdef.get("cost", 20)))
	if tech_id == "masonry" or tech_id == "fortification":
		for b_var in buildings:
			if is_instance_valid(b_var) and b_var.has_method("refresh_max_hp_from_civ"):
				b_var.call("refresh_max_hp_from_civ")
	if tech_id == "pottery":
		recalculate_storage_cap()
		resource_caps["food"] = int(resource_caps.get("food", 50)) + 40
	if tech_id == "code_of_laws":
		recalculate_pop_cap()
		recalculate_alignment()
	for c_var in citizens:
		if is_instance_valid(c_var) and c_var.has_method("refresh_stats_from_civ"):
			c_var.call("refresh_stats_from_civ", false)

	chronicle_notice.emit(self, "Research Complete: %s!" % str(tdef.get("name", tech_id)))
	research_completed.emit(self, tech_id)
	_check_natural_era_advancement()
	progression_changed.emit(self)


func _check_natural_era_advancement() -> void:
	var advanced_any: bool = false
	while true:
		var next_era: String = EraCatalog.get_next_era(current_era)
		if next_era.is_empty():
			break
		var cur_done: int = EraCatalog.count_researched_in_era(current_era, researched_techs)
		var next_idx: int = EraCatalog.get_era_index(next_era)
		var has_higher_tech: bool = false
		for t_id_var in researched_techs.keys():
			var td: Dictionary = EraCatalog.get_tech_def(str(t_id_var))
			if EraCatalog.get_era_index(str(td.get("era", "stone"))) >= next_idx:
				has_higher_tech = true
				break
		if cur_done >= 3 or has_higher_tech:
			current_era = next_era
			advanced_any = true
			var next_def: Dictionary = EraCatalog.get_era_def(next_era)
			chronicle_notice.emit(self, "A new dawn rises: %s!" % str(next_def.get("name", next_era.capitalize())))
		else:
			break

	if advanced_any:
		var new_era_idx: int = EraCatalog.get_era_index(current_era)
		for bi in range(buildings.size()):
			var b_var: Variant = buildings[bi]
			if is_instance_valid(b_var) and b_var.has_method("schedule_era_visual_upgrade"):
				b_var.call("schedule_era_visual_upgrade", new_era_idx, 0.7 + float(bi) * 0.85)

		var upgraded_role: String = get_frontline_unit_role()
		var upgradeable: Array[String] = ["soldier", "spearman", "swordsman", "knight", "musketeer", "rifleman"]
		if promote_citizen_callable.is_valid():
			for c_var in citizens:
				if is_instance_valid(c_var):
					var cur_role: String = str(c_var.get("role"))
					if upgradeable.has(cur_role) and cur_role != upgraded_role:
						promote_citizen_callable.call(c_var, upgraded_role)


func research_tech(tech_id: String) -> bool:
	return set_active_research(tech_id)


func advance_era() -> bool:
	var prev: String = current_era
	_check_natural_era_advancement()
	return current_era != prev


func get_holy_tier() -> int:
	if count_buildings("grand_basilica", false) > 0:
		return 4
	if count_buildings("cathedral", false) > 0:
		return 3
	if count_buildings("temple", false) > 0:
		return 2
	if count_buildings("wayshrine", false) > 0 or count_buildings("church", false) > 0 or count_buildings("shrine", false) > 0:
		return 1
	return 0


func is_pillar_appraised(pillar: String) -> bool:
	match pillar:
		"tech":
			return count_buildings("school", false) > 0
		"magic":
			return count_buildings("magic_school", false) > 0
		"faith":
			return count_buildings("church", false) > 0 \
				or count_buildings("temple", false) > 0 \
				or count_buildings("cathedral", false) > 0 \
				or count_buildings("grand_basilica", false) > 0
	return false


func find_best_citizen_for_stat(stat_key: String, only_workers: bool = true) -> Node2D:
	var best: Node2D = null
	var best_val: float = -1.0
	for c_var in citizens:
		if not is_instance_valid(c_var):
			continue
		if only_workers and str(c_var.get("role")) != "worker":
			continue
		var val: float = float(c_var.call("get_stat", stat_key)) if c_var.has_method("get_stat") else 0.0
		if val > best_val:
			best_val = val
			best = c_var
	return best


func get_soft_fp_threshold() -> float:
	return 100.0 + float(get_holy_tier()) * 50.0


func get_fp_diminishing_mult() -> float:
	var threshold: float = get_soft_fp_threshold()
	if faith_points <= threshold:
		return 1.0
	var excess_ratio: float = (faith_points - threshold) / maxf(1.0, threshold)
	return maxf(0.15, 1.0 / (1.0 + excess_ratio * 1.5))


func add_faith_points(amount: float, _reason: String = "") -> void:
	if amount > 0.0:
		var mult: float = float(alignment_state.get("fp_income_mult", 1.0))
		mult *= get_fp_diminishing_mult()
		if fervor_timer > 0.0:
			mult *= 1.15
		if is_starving():
			mult *= 0.50
		faith_points = maxf(0.0, faith_points + amount * mult)
	else:
		faith_points = maxf(0.0, faith_points + amount)
	stockpiles_changed.emit(self)


func apply_fp_event(event_id: String) -> float:
	var delta_fp: float = MiracleCatalog.get_fp_event_delta(event_id)
	if event_id == "citizen_killed" and has_tech("burial_rites"):
		delta_fp = 2.0
	if event_id == "miracle_answered":
		fervor_timer = maxf(fervor_timer, 10.0)
	elif event_id == "heresy_cast":
		heresy_level = clampf(heresy_level + 12.0, 0.0, 100.0)
	if is_zero_approx(delta_fp):
		return 0.0
	add_faith_points(delta_fp, event_id)
	return delta_fp


func spend_faith_points(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if faith_points + 0.001 < amount:
		return false
	faith_points = maxf(0.0, faith_points - amount)
	record_path_investment("faith", amount)
	stockpiles_changed.emit(self)
	return true


func get_miracle_cost_mult() -> float:
	var mult: float = float(alignment_state.get("miracle_cost_mult", 1.0))
	if age_of_miracles_timer > 0.0:
		mult *= 0.70
	return maxf(0.50, mult)


func is_miracle_available(miracle_id: String) -> bool:
	var is_theo: bool = str(alignment_state.get("purity", "")) == "theocracy"
	return MiracleCatalog.is_miracle_available(miracle_id, get_holy_tier(), is_theo)


func get_miracle_cooldown(miracle_id: String) -> float:
	return float(miracle_cooldowns.get("m_" + miracle_id, 0.0))


func can_cast_miracle(miracle_id: String) -> bool:
	if not is_miracle_available(miracle_id):
		return false
	if get_miracle_cooldown(miracle_id) > 0.0:
		return false
	if miracle_id == "resurrection":
		if recent_fallen.is_empty() or citizens.size() >= pop_cap:
			return false
	var cost: int = MiracleCatalog.get_effective_fp_cost(miracle_id, get_miracle_cost_mult())
	return faith_points + 0.001 >= float(cost)


func spend_and_start_miracle_cooldown(miracle_id: String) -> bool:
	if not can_cast_miracle(miracle_id):
		return false
	var def: Dictionary = MiracleCatalog.get_def(miracle_id)
	var cost: int = MiracleCatalog.get_effective_fp_cost(miracle_id, get_miracle_cost_mult())
	if not spend_faith_points(float(cost)):
		return false
	var cd_mult: float = 0.75 if str(alignment_state.get("purity", "")) == "theocracy" else 1.0
	miracle_cooldowns["m_" + miracle_id] = float(def.get("cooldown", 18.0)) * cd_mult
	return true


func record_fallen_citizen(pos: Vector2, c_role: String) -> void:
	recent_fallen.append({ "pos": pos, "role": c_role })
	if recent_fallen.size() > 12:
		recent_fallen.pop_front()
	if not _had_first_loss:
		_had_first_loss = true
		record_story_eureka("first_loss", null)
	# Shaman Vigil of the Fallen: nearby Shamans grant a burst of FP and resolve XP
	for c_var in citizens:
		if is_instance_valid(c_var) and str(c_var.get("role")) == "shaman":
			if (c_var as Node2D).global_position.distance_to(pos) <= 140.0:
				add_faith_points(3.0, "shaman_vigil")
				break


func archive_spell(spell: Dictionary) -> bool:
	var s_id: String = str(spell.get("id", ""))
	if s_id.is_empty():
		return false
	spell_archive[s_id] = spell.duplicate(true)
	record_path_investment("magic", 18.0)
	progression_changed.emit(self)
	return true


func lose_spell(spell_id: String) -> Dictionary:
	if not spell_archive.has(spell_id):
		return {}
	var removed: Dictionary = spell_archive[spell_id]
	spell_archive.erase(spell_id)
	var lore_entry: Dictionary = {
		"name": str(removed.get("name", "Unknown Spell")),
		"element": str(removed.get("element", "void")),
	}
	lost_lore.append(lore_entry)
	chronicle_notice.emit(self, "%s has been forgotten." % str(lore_entry["name"]))
	progression_changed.emit(self)
	return lore_entry


func record_lost_unarchived_spell(spell: Dictionary) -> Dictionary:
	var lore_entry: Dictionary = {
		"name": str(spell.get("name", "Unknown Spell")),
		"element": str(spell.get("element", "void")),
	}
	lost_lore.append(lore_entry)
	record_story_eureka("lost_lore", null)
	chronicle_notice.emit(self, "%s has been forgotten." % str(lore_entry["name"]))
	progression_changed.emit(self)
	return lore_entry


func burn_partial_archive(drop_pos: Vector2 = Vector2.ZERO, force_drop: bool = false) -> int:
	var keys: Array = spell_archive.keys()
	if keys.is_empty():
		return 0
	# Very low chance (10%) on Library raid to drop a stealable physical Grimoire
	if drop_grimoire_callable.is_valid() and (force_drop or randf() < 0.10):
		var stolen_id: String = str(keys[0])
		var stolen_sp: Dictionary = spell_archive[stolen_id].duplicate(true)
		spell_archive.erase(stolen_id)
		drop_grimoire_callable.call(drop_pos, stolen_sp)
		keys = spell_archive.keys()
		if keys.is_empty():
			return 0
	var to_burn: int = maxi(1, ceili(float(keys.size()) * 0.5))
	var burned: int = 0
	for i in range(mini(to_burn, keys.size())):
		lose_spell(str(keys[i]))
		burned += 1
	return burned


func count_wizards() -> int:
	var n: int = 0
	for c_var in citizens:
		if is_instance_valid(c_var) and c_var.has_method("is_magic_capable") and bool(c_var.call("is_magic_capable")):
			n += 1
	return n


func get_unarchived_wizard_spells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	for c_var in citizens:
		if not is_instance_valid(c_var):
			continue
		var k_list: Array = c_var.get("known_spells")
		for sp_var in k_list:
			if sp_var is Dictionary:
				var sp: Dictionary = sp_var
				if bool(sp.get("is_cantrip", false)):
					continue
				var s_id: String = str(sp.get("id", ""))
				if not s_id.is_empty() and not spell_archive.has(s_id) and not seen.has(s_id):
					seen[s_id] = true
					out.append(sp)
	return out


func get_archived_combo_keys() -> Dictionary:
	var keys: Dictionary = {}
	for s_var in spell_archive.values():
		if s_var is Dictionary:
			var ck: String = str(s_var.get("combo_key", ""))
			if not ck.is_empty():
				keys[ck] = true
	return keys


func record_path_investment(pillar: String, amount: float) -> void:
	if amount <= 0.0 or not path_investments.has(pillar):
		return
	path_investments[pillar] = float(path_investments[pillar]) + amount
	recalculate_alignment()


func recalculate_alignment() -> Dictionary:
	var has_magic: bool = not spell_archive.is_empty() or float(path_investments.get("magic", 0.0)) >= 15.0
	var has_faith: bool = get_holy_tier() > 0 or faith_points > 0.0 or float(path_investments.get("faith", 0.0)) >= 15.0
	alignment_state = PathAlignment.evaluate(path_investments, current_era, has_magic, has_faith)
	if has_tech("code_of_laws"):
		var syns: Array = alignment_state.get("synergies", [])
		if not syns.is_empty():
			alignment_state["fp_income_mult"] = float(alignment_state.get("fp_income_mult", 1.0)) + 0.10
			alignment_state["research_speed_mult"] = float(alignment_state.get("research_speed_mult", 1.0)) + 0.10
	if alignment_state.get("synergies", []).has("pax_harmony"):
		record_story_eureka("three_pillar_synthesis", null)
	return alignment_state


func trigger_mixing_unrest_event() -> String:
	var reason: String = ""
	if heresy_level >= 50.0:
		heresy_level = maxf(0.0, heresy_level - 25.0)
		add_faith_points(-4.0, "heresy_unrest")
		reason = "heresy_schism"
		chronicle_notice.emit(self, "Heresy sparks unrest near our temples (-4 FP)!")
	elif bool(alignment_state.get("identity_crisis", false)):
		add_faith_points(-2.0, "identity_crisis")
		reason = "identity_crisis"
		chronicle_notice.emit(self, "Identity Crisis divides our people!")
	if not reason.is_empty():
		unrest_events_triggered += 1
	return reason
