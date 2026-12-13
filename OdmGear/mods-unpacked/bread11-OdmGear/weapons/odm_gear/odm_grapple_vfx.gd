extends Node2D

var player_ref: Node2D = null
var target_ref: Node2D = null
var last_player_pos: Vector2 = Vector2.ZERO
var anchor_pos: Vector2 = Vector2.ZERO
var cable_dir: Vector2 = Vector2.RIGHT

var elapsed: float = 0.0
var cable_duration: float = 0.16
var total_duration: float = 0.30
var puffs: Array = []
var _puff_spawn_timer: float = 0.0
var _puffs_spawned: int = 0


func setup(p_player: Node2D, p_target: Node2D, p_anchor_pos: Vector2, p_dash_duration: float) -> void:
	player_ref = p_player
	target_ref = p_target
	last_player_pos = p_player.global_position if is_instance_valid(p_player) else p_anchor_pos
	anchor_pos = p_anchor_pos
	var d: Vector2 = anchor_pos - last_player_pos
	cable_dir = d.normalized() if d.length_squared() > 1.0 else Vector2.RIGHT
	cable_duration = max(p_dash_duration + 0.04, 0.14)
	total_duration = cable_duration + 0.16
	z_index = 2
	_spawn_puff(last_player_pos, 11.0)
	_spawn_puff(last_player_pos - cable_dir * 12.0, 8.0)


func _spawn_puff(pos: Vector2, start_radius: float) -> void:
	puffs.push_back({
		"pos": pos + Vector2(rand_range(-6.0, 6.0), rand_range(-6.0, 6.0)),
		"vel": -cable_dir * rand_range(40.0, 95.0) + Vector2(rand_range(-25.0, 25.0), rand_range(-25.0, 25.0)),
		"radius": start_radius,
		"age": 0.0,
		"max_age": 0.20,
	})


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= total_duration:
		queue_free()
		return

	if is_instance_valid(player_ref):
		last_player_pos = player_ref.global_position
	if is_instance_valid(target_ref) and target_ref.get("dead") != true:
		anchor_pos = target_ref.global_position

	_puff_spawn_timer += delta
	if elapsed < cable_duration * 0.8 and _puffs_spawned < 5 and _puff_spawn_timer >= 0.028:
		_puff_spawn_timer = 0.0
		_puffs_spawned += 1
		_spawn_puff(last_player_pos, rand_range(7.0, 10.5))

	for i in range(puffs.size() - 1, -1, -1):
		var puff: Dictionary = puffs[i]
		puff["age"] = float(puff["age"]) + delta
		puff["pos"] = puff["pos"] + puff["vel"] * delta
		puff["radius"] = float(puff["radius"]) + 26.0 * delta
		if float(puff["age"]) >= float(puff["max_age"]):
			puffs.remove(i)

	update()


func _draw() -> void:
	# 1) Gas steam puffs behind dash
	for raw_puff in puffs:
		var puff: Dictionary = raw_puff
		var t: float = clamp(float(puff["age"]) / float(puff["max_age"]), 0.0, 1.0)
		var alpha: float = (1.0 - t) * 0.72
		var ppos: Vector2 = puff["pos"]
		var r: float = float(puff["radius"])
		draw_circle(ppos, r + 1.5, Color(0.15, 0.18, 0.22, alpha * 0.45))
		draw_circle(ppos, r, Color(0.92, 0.96, 1.0, alpha))

	# 2) Twin steel ODM grapple cables + hook
	if elapsed < cable_duration:
		var c_alpha: float = 1.0
		if elapsed > cable_duration * 0.7:
			c_alpha = clamp(1.0 - (elapsed - cable_duration * 0.7) / (cable_duration * 0.3), 0.0, 1.0)

		var diff: Vector2 = anchor_pos - last_player_pos
		var dir: Vector2 = diff.normalized() if diff.length_squared() > 1.0 else cable_dir
		var perp: Vector2 = Vector2(-dir.y, dir.x)

		for raw_side in [-7.5, 7.5]:
			var side: float = float(raw_side)
			var start_pt: Vector2 = last_player_pos + perp * side
			var end_pt: Vector2 = anchor_pos - dir * 4.0 + perp * (side * 0.25)
			draw_line(start_pt, end_pt, Color(0.0, 0.0, 0.0, c_alpha * 0.9), 4.6, true)
			draw_line(start_pt, end_pt, Color(0.84, 0.89, 0.94, c_alpha), 2.0, true)

		# Grapple hook head at anchor_pos
		var tip: Vector2 = anchor_pos + dir * 7.0
		var base_l: Vector2 = anchor_pos - dir * 6.0 + perp * 6.5
		var base_r: Vector2 = anchor_pos - dir * 6.0 - perp * 6.5
		var barb_l: Vector2 = anchor_pos - dir * 10.0 + perp * 10.0
		var barb_r: Vector2 = anchor_pos - dir * 10.0 - perp * 10.0

		draw_colored_polygon(PoolVector2Array([tip + dir * 2.0, barb_l, anchor_pos - dir * 3.0, barb_r]), Color(0.0, 0.0, 0.0, c_alpha))
		draw_colored_polygon(PoolVector2Array([tip, base_l, anchor_pos - dir * 2.0, base_r]), Color(0.88, 0.92, 0.96, c_alpha))
		draw_circle(anchor_pos - dir * 5.0, 3.0, Color(0.75, 0.58, 0.30, c_alpha))

	# 3) Clean silver cleave arc near impact
	if elapsed >= cable_duration * 0.35 and elapsed <= cable_duration + 0.11:
		var s_t: float = (elapsed - cable_duration * 0.35) / (cable_duration * 0.65 + 0.11)
		var s_alpha: float = clamp(1.0 - s_t, 0.0, 1.0) * 0.85
		var base_angle: float = cable_dir.angle()
		var pts := PoolVector2Array()
		for i in range(11):
			var a: float = base_angle - 1.35 + (2.7 * float(i) / 10.0)
			pts.push_back(last_player_pos + Vector2(cos(a), sin(a)) * 52.0)
		draw_polyline(pts, Color(0.0, 0.0, 0.0, s_alpha * 0.65), 7.5, true)
		draw_polyline(pts, Color(0.92, 0.96, 1.0, s_alpha), 3.6, true)
