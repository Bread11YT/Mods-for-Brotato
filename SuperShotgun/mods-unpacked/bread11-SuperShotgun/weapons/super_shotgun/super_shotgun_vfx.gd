extends Node2D

var mode: String = "hook"
var player_ref: Node2D = null
var target_ref: Node2D = null
var last_player_pos: Vector2 = Vector2.ZERO
var anchor_pos: Vector2 = Vector2.ZERO
var aim_dir: Vector2 = Vector2.RIGHT

var elapsed: float = 0.0
var chain_duration: float = 0.18
var total_duration: float = 0.36

var embers: Array = []
var shards: Array = []
var _ember_timer: float = 0.0


func setup_hook(p_player: Node2D, p_target: Node2D, p_anchor_pos: Vector2, p_hook_dur: float) -> void:
	mode = "hook"
	player_ref = p_player
	target_ref = p_target
	last_player_pos = p_player.global_position if is_instance_valid(p_player) else p_anchor_pos
	anchor_pos = p_anchor_pos
	var d: Vector2 = anchor_pos - last_player_pos
	aim_dir = d.normalized() if d.length_squared() > 1.0 else Vector2.RIGHT
	chain_duration = max(p_hook_dur + 0.04, 0.15)
	total_duration = chain_duration + 0.22
	z_index = 3
	for _i in range(6):
		_spawn_ember(anchor_pos)


func setup_blast(p_origin: Vector2, p_dir: Vector2) -> void:
	mode = "blast"
	anchor_pos = p_origin
	aim_dir = p_dir.normalized() if p_dir.length_squared() > 0.01 else Vector2.RIGHT
	total_duration = 0.16
	z_index = 4
	for _i in range(8):
		var spread: float = rand_range(-0.42, 0.42)
		var vdir: Vector2 = aim_dir.rotated(spread)
		embers.push_back({
			"pos": p_origin + vdir * rand_range(4.0, 14.0),
			"vel": vdir * rand_range(160.0, 320.0),
			"radius": rand_range(3.0, 5.5),
			"age": 0.0,
			"max_age": 0.15,
		})


func setup_shards(p_player: Node2D, p_death_pos: Vector2) -> void:
	mode = "shards"
	player_ref = p_player
	last_player_pos = p_player.global_position if is_instance_valid(p_player) else p_death_pos
	anchor_pos = p_death_pos
	total_duration = 0.44
	z_index = 5
	for i in range(6):
		var ang: float = (TAU * float(i) / 6.0) + rand_range(-0.3, 0.3)
		var out_vec: Vector2 = Vector2(cos(ang), sin(ang)) * rand_range(34.0, 58.0)
		shards.push_back({
			"start": p_death_pos,
			"mid": p_death_pos + out_vec,
			"rot": rand_range(0.0, TAU),
			"size": rand_range(5.5, 8.5),
		})


func _spawn_ember(pos: Vector2) -> void:
	embers.push_back({
		"pos": pos + Vector2(rand_range(-8.0, 8.0), rand_range(-8.0, 8.0)),
		"vel": Vector2(rand_range(-95.0, 95.0), rand_range(-95.0, 95.0)),
		"radius": rand_range(2.6, 5.0),
		"age": 0.0,
		"max_age": 0.24,
	})


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= total_duration:
		queue_free()
		return

	if is_instance_valid(player_ref):
		last_player_pos = player_ref.global_position
	if mode == "hook" and is_instance_valid(target_ref) and target_ref.get("dead") != true:
		anchor_pos = target_ref.global_position

	if mode == "hook" and elapsed < chain_duration:
		_ember_timer += delta
		if _ember_timer >= 0.024:
			_ember_timer = 0.0
			var frac: float = rand_range(0.15, 0.95)
			var pt: Vector2 = last_player_pos.linear_interpolate(anchor_pos, frac)
			_spawn_ember(pt)

	for i in range(embers.size() - 1, -1, -1):
		var emb: Dictionary = embers[i]
		emb["age"] = float(emb["age"]) + delta
		emb["pos"] = emb["pos"] + emb["vel"] * delta
		if float(emb["age"]) >= float(emb["max_age"]):
			embers.remove(i)

	update()


func _draw() -> void:
	if mode == "hook":
		_draw_hook()
	elif mode == "blast":
		_draw_blast()
	elif mode == "shards":
		_draw_shards()


func _draw_hook() -> void:
	# Flaming embers
	for raw_e in embers:
		var emb: Dictionary = raw_e
		var et: float = clamp(float(emb["age"]) / float(emb["max_age"]), 0.0, 1.0)
		var ea: float = 1.0 - et
		var p: Vector2 = emb["pos"]
		var r: float = float(emb["radius"]) * (1.0 - et * 0.45)
		draw_circle(p, r + 1.4, Color(0.0, 0.0, 0.0, ea * 0.7))
		draw_circle(p, r, Color(1.0, 0.46, 0.08, ea))
		draw_circle(p, r * 0.5, Color(1.0, 0.9, 0.42, ea))

	if elapsed >= chain_duration:
		return

	var c_alpha: float = 1.0
	if elapsed > chain_duration * 0.72:
		c_alpha = clamp(1.0 - (elapsed - chain_duration * 0.72) / (chain_duration * 0.28), 0.0, 1.0)

	var diff: Vector2 = anchor_pos - last_player_pos
	var dist: float = diff.length()
	var dir: Vector2 = (diff / dist) if dist > 1.0 else aim_dir
	var perp: Vector2 = Vector2(-dir.y, dir.x)

	# Glowing chain core + dark outline
	draw_line(last_player_pos, anchor_pos, Color(0.0, 0.0, 0.0, c_alpha * 0.92), 7.4, true)
	draw_line(last_player_pos, anchor_pos, Color(1.0, 0.42, 0.06, c_alpha * 0.85), 4.4, true)
	draw_line(last_player_pos, anchor_pos, Color(1.0, 0.86, 0.36, c_alpha), 2.0, true)

	# Forged chain link nodules along the line
	var step: float = 15.0
	var count: int = int(dist / step)
	for i in range(1, count):
		var link_p: Vector2 = last_player_pos + dir * (float(i) * step)
		var offset_w: float = 3.2 if (i % 2 == 0) else 2.2
		var p1: Vector2 = link_p - dir * 3.0 + perp * offset_w
		var p2: Vector2 = link_p + dir * 3.0 - perp * offset_w
		draw_line(p1, p2, Color(0.08, 0.08, 0.09, c_alpha), 2.6, true)

	# Jagged Meat Hook blade at target
	var tip: Vector2 = anchor_pos + dir * 10.0
	var barb_l: Vector2 = anchor_pos - dir * 9.0 + perp * 11.0
	var barb_r: Vector2 = anchor_pos - dir * 9.0 - perp * 11.0
	var inner_l: Vector2 = anchor_pos - dir * 5.0 + perp * 6.5
	var inner_r: Vector2 = anchor_pos - dir * 5.0 - perp * 6.5
	draw_colored_polygon(PoolVector2Array([tip + dir * 2.5, barb_l, anchor_pos - dir * 4.0, barb_r]), Color(0.0, 0.0, 0.0, c_alpha))
	draw_colored_polygon(PoolVector2Array([tip, inner_l, anchor_pos - dir * 2.5, inner_r]), Color(0.86, 0.90, 0.94, c_alpha))
	draw_circle(anchor_pos, 4.2, Color(1.0, 0.55, 0.12, c_alpha))


func _draw_blast() -> void:
	var t: float = clamp(elapsed / total_duration, 0.0, 1.0)
	var a: float = 1.0 - t
	var perp: Vector2 = Vector2(-aim_dir.y, aim_dir.x)
	var length: float = 48.0 + t * 24.0
	var width: float = 26.0 + t * 14.0

	var cone_outer: PoolVector2Array = PoolVector2Array([
		anchor_pos - aim_dir * 4.0,
		anchor_pos + aim_dir * length + perp * width,
		anchor_pos + aim_dir * (length * 1.15),
		anchor_pos + aim_dir * length - perp * width,
	])
	var cone_inner: PoolVector2Array = PoolVector2Array([
		anchor_pos,
		anchor_pos + aim_dir * (length * 0.72) + perp * (width * 0.52),
		anchor_pos + aim_dir * (length * 0.85),
		anchor_pos + aim_dir * (length * 0.72) - perp * (width * 0.52),
	])
	draw_colored_polygon(cone_outer, Color(1.0, 0.42, 0.06, a * 0.78))
	draw_colored_polygon(cone_inner, Color(1.0, 0.92, 0.48, a * 0.92))

	for raw_e in embers:
		var emb: Dictionary = raw_e
		var p: Vector2 = emb["pos"]
		var r: float = float(emb["radius"]) * a
		draw_circle(p, r + 1.2, Color(0.0, 0.0, 0.0, a * 0.7))
		draw_circle(p, r, Color(1.0, 0.75, 0.22, a))


func _draw_shards() -> void:
	var fly_dur: float = 0.28
	if elapsed <= fly_dur:
		var t: float = clamp(elapsed / fly_dur, 0.0, 1.0)
		for raw_s in shards:
			var sh: Dictionary = raw_s
			var p0: Vector2 = sh["start"]
			var pm: Vector2 = sh["mid"]
			var p2: Vector2 = last_player_pos
			var u: float = 1.0 - t
			var pos: Vector2 = p0 * (u * u) + pm * (2.0 * u * t) + p2 * (t * t)
			var sz: float = float(sh["size"])
			var rot: float = float(sh["rot"]) + elapsed * 9.0
			var f_vec: Vector2 = Vector2(cos(rot), sin(rot))
			var s_vec: Vector2 = Vector2(-f_vec.y, f_vec.x)
			var poly_out: PoolVector2Array = PoolVector2Array([
				pos + f_vec * (sz + 1.8),
				pos + s_vec * (sz * 0.7 + 1.5),
				pos - f_vec * (sz * 0.8 + 1.5),
				pos - s_vec * (sz * 0.65 + 1.5),
			])
			var poly_in: PoolVector2Array = PoolVector2Array([
				pos + f_vec * sz,
				pos + s_vec * (sz * 0.62),
				pos - f_vec * (sz * 0.72),
				pos - s_vec * (sz * 0.58),
			])
			draw_colored_polygon(poly_out, Color(0.0, 0.0, 0.0, 0.95))
			draw_colored_polygon(poly_in, Color(0.24, 0.92, 0.38, 0.98))

	# Green Armor Shield pulse ring on player arrival
	if elapsed >= fly_dur * 0.75:
		var rt: float = clamp((elapsed - fly_dur * 0.75) / (total_duration - fly_dur * 0.75), 0.0, 1.0)
		var ra: float = (1.0 - rt) * 0.92
		var radius: float = 24.0 + rt * 22.0
		draw_arc(last_player_pos, radius, 0.0, TAU, 28, Color(0.0, 0.0, 0.0, ra * 0.7), 6.5, true)
		draw_arc(last_player_pos, radius, 0.0, TAU, 28, Color(0.26, 0.95, 0.42, ra), 3.4, true)
