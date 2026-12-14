extends "res://weapons/ranged/ranged_weapon.gd"

const SSG_SPRITE_PATH = "res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/super_shotgun.png"
const SSG_STATE_META = "bread11_ssg_state"
const HOOK_MIN_DIST = 125.0
const STOP_DISTANCE = 84.0
const BACKHOP_DIST = 56.0
const BACKHOP_DURATION = 0.09
const SHARD_WATCH_MS = 2500
const SHARD_SHIELD_MS = 380

var _HookVfxScript = preload("res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/super_shotgun_vfx.gd")
var _waiting_for_hook_blast: bool = false


func _enter_tree() -> void:
	var tex: Texture = _get_ssg_texture()
	if tex != null and has_node("Sprite"):
		$Sprite.texture = tex


func _ready() -> void:
	var tex: Texture = _get_ssg_texture()
	if tex != null:
		if has_node("Sprite"):
			$Sprite.texture = tex
			if $Sprite.has_node("Muzzle"):
				$Sprite/Muzzle.position = Vector2(60.0, -4.0)
		_original_sprite = tex
		update_sprite(tex)


func _exit_tree() -> void:
	_waiting_for_hook_blast = false
	var player: Node2D = _get_player_node()
	if player != null and player.has_meta(SSG_STATE_META):
		var state: Dictionary = player.get_meta(SSG_STATE_META)
		if int(state.get("owner_id", 0)) == get_instance_id():
			state["phase"] = "idle"
		_clear_ssg_invulnerability(player, state)


func update_sprite(new_sprite: Texture) -> void:
	if new_sprite == null or new_sprite.resource_path.begins_with("res://weapons/") or new_sprite.resource_path.ends_with("icon.png"):
		var tex: Texture = _get_ssg_texture()
		if tex != null:
			.update_sprite(tex)
			return
	.update_sprite(new_sprite)


func shoot() -> void:
	if _waiting_for_hook_blast:
		return

	var player: Node2D = _get_player_node()
	if player == null or player.get("dead") == true:
		.shoot()
		return

	var state: Dictionary = _get_or_create_ssg_state(player)
	var now_ms: int = OS.get_ticks_msec()
	var phase: String = str(state.get("phase", "idle"))

	if phase == "idle" and now_ms >= int(state.get("hook_cd_until_ms", 0)):
		var started: bool = _try_launch_meathook(player, state, now_ms)
		if started:
			_waiting_for_hook_blast = true
			return

	.shoot()


func _physics_process(delta: float) -> void:
	var player: Node2D = _get_player_node()
	if player == null:
		return
	if player.get("dead") == true:
		_waiting_for_hook_blast = false
		if player.has_meta(SSG_STATE_META):
			var dead_state: Dictionary = player.get_meta(SSG_STATE_META)
			dead_state["phase"] = "idle"
			dead_state["applied_invuln"] = false
			dead_state["shard_target"] = null
		return
	if not player.has_meta(SSG_STATE_META):
		return

	var state: Dictionary = player.get_meta(SSG_STATE_META)
	var now_ms: int = OS.get_ticks_msec()

	# 1) Active hook / backhop motion owned by this shotgun instance
	if int(state.get("owner_id", 0)) == get_instance_id():
		var phase: String = str(state.get("phase", "idle"))
		if phase == "reeling":
			state["elapsed"] = float(state.get("elapsed", 0.0)) + delta
			var dur: float = max(float(state.get("duration", 0.16)), 0.01)
			var t: float = clamp(float(state["elapsed"]) / dur, 0.0, 1.0)
			var eased: float = 1.0 - (1.0 - t) * (1.0 - t)

			var target_ref = state.get("target_ref", null)
			if is_instance_valid(target_ref) and target_ref is Node2D and target_ref.get("dead") != true:
				var live_pos: Vector2 = Utils.get_target_position(target_ref as Node2D, player.global_position)
				var s_pos_live: Vector2 = state["start_pos"]
				var diff_live: Vector2 = live_pos - s_pos_live
				var dist_live: float = diff_live.length()
				if dist_live > STOP_DISTANCE:
					var dir_live: Vector2 = diff_live / dist_live
					state["end_pos"] = _clamp_to_arena(live_pos - dir_live * STOP_DISTANCE, player)
					state["hook_dir"] = dir_live

			var s_pos: Vector2 = state["start_pos"]
			var e_pos: Vector2 = state["end_pos"]
			var next_pos: Vector2 = s_pos.linear_interpolate(e_pos, eased)
			player.global_position = _clamp_to_arena(next_pos, player)

			if t >= 1.0:
				_trigger_point_blank_blast(player, state, now_ms)

		elif phase == "backhop":
			state["elapsed"] = float(state.get("elapsed", 0.0)) + delta
			var b_dur: float = max(float(state.get("duration", BACKHOP_DURATION)), 0.01)
			var bt: float = clamp(float(state["elapsed"]) / b_dur, 0.0, 1.0)
			var b_eased: float = 1.0 - (1.0 - bt) * (1.0 - bt)
			var bs_pos: Vector2 = state["start_pos"]
			var be_pos: Vector2 = state["end_pos"]
			var b_next: Vector2 = bs_pos.linear_interpolate(be_pos, b_eased)
			player.global_position = _clamp_to_arena(b_next, player)
			if bt >= 1.0:
				state["phase"] = "idle"

	# 2) Track hooked target death for DOOM Armor Shards reward
	if int(state.get("shard_owner_id", 0)) == get_instance_id():
		var watched = state.get("shard_target", null)
		if watched != null:
			var watch_until: int = int(state.get("shard_until_ms", 0))
			if now_ms > watch_until:
				state["shard_target"] = null
			elif not is_instance_valid(watched) or watched.get("dead") == true:
				var death_pos: Vector2 = state["shard_last_pos"]
				state["shard_target"] = null
				_grant_armor_shards(player, state, death_pos, now_ms)
			elif watched is Node2D:
				state["shard_last_pos"] = (watched as Node2D).global_position

	# 3) Safely release temporary invulnerability
	if bool(state.get("applied_invuln", false)) and str(state.get("phase", "idle")) == "idle":
		if now_ms >= int(state.get("invuln_until_ms", 0)):
			_clear_ssg_invulnerability(player, state)


func _try_launch_meathook(player: Node2D, state: Dictionary, now_ms: int) -> bool:
	var start_pos: Vector2 = player.global_position
	var target_node: Node2D = _extract_current_target()
	if target_node == null:
		return false

	var target_pos: Vector2 = Utils.get_target_position(target_node, start_pos)
	var to_target: Vector2 = target_pos - start_pos
	var dist: float = to_target.length()
	if dist < HOOK_MIN_DIST:
		return false

	var dir: Vector2 = to_target / dist
	var pull_dist: float = max(dist - STOP_DISTANCE, 24.0)
	var end_pos: Vector2 = _clamp_to_arena(start_pos + dir * pull_dist, player)
	var actual_dist: float = start_pos.distance_to(end_pos)
	if actual_dist < 20.0:
		return false

	var hook_dur: float = clamp(actual_dist / 1500.0, 0.11, 0.21)
	var pellets: int = int(current_stats.nb_projectiles)
	var cd_ms: int = int(clamp(3050 - pellets * 175, 1650, 2600))

	state["phase"] = "reeling"
	state["owner_id"] = get_instance_id()
	state["target_ref"] = target_node
	state["start_pos"] = start_pos
	state["end_pos"] = end_pos
	state["hook_dir"] = dir
	state["elapsed"] = 0.0
	state["duration"] = hook_dur
	state["hook_cd_until_ms"] = now_ms + cd_ms
	state["invuln_until_ms"] = now_ms + int((hook_dur + BACKHOP_DURATION) * 1000.0) + 140
	state["applied_invuln"] = true

	state["shard_owner_id"] = get_instance_id()
	state["shard_target"] = target_node
	state["shard_last_pos"] = target_pos
	state["shard_until_ms"] = now_ms + SHARD_WATCH_MS

	player.invulnerable = true

	var vfx_parent: Node = player.get_parent()
	if is_instance_valid(vfx_parent) and _HookVfxScript != null:
		var vfx: Node2D = _HookVfxScript.new()
		vfx_parent.add_child(vfx)
		vfx.setup_hook(player, target_node, target_pos, hook_dur)

	return true


func _trigger_point_blank_blast(player: Node2D, state: Dictionary, now_ms: int) -> void:
	_waiting_for_hook_blast = false

	var aim_dir: Vector2 = state.get("hook_dir", Vector2.RIGHT)
	var target_ref = state.get("target_ref", null)
	if is_instance_valid(target_ref) and target_ref is Node2D and target_ref.get("dead") != true:
		var to_t: Vector2 = (target_ref as Node2D).global_position - global_position
		if to_t.length_squared() > 4.0:
			aim_dir = to_t.normalized()
			rotation = aim_dir.angle()

	# Point-blank buckshot blast with tighter spread
	var saved_spread: float = float(current_stats.projectile_spread)
	current_stats.projectile_spread = saved_spread * 0.72
	.shoot()
	current_stats.projectile_spread = saved_spread

	# Fiery muzzle cone flash
	var vfx_parent: Node = player.get_parent()
	if is_instance_valid(vfx_parent) and _HookVfxScript != null:
		var blast_vfx: Node2D = _HookVfxScript.new()
		vfx_parent.add_child(blast_vfx)
		blast_vfx.setup_blast(player.global_position + aim_dir * 26.0, aim_dir)

	# Short recoil backhop to clear danger
	var cur_pos: Vector2 = player.global_position
	var hop_end: Vector2 = _clamp_to_arena(cur_pos - aim_dir * BACKHOP_DIST, player)
	var next_invuln: int = now_ms + int(BACKHOP_DURATION * 1000.0) + 150
	state["phase"] = "backhop"
	state["start_pos"] = cur_pos
	state["end_pos"] = hop_end
	state["elapsed"] = 0.0
	state["duration"] = BACKHOP_DURATION
	state["invuln_until_ms"] = int(max(int(state.get("invuln_until_ms", 0)), next_invuln))


func _grant_armor_shards(player: Node2D, state: Dictionary, death_pos: Vector2, now_ms: int) -> void:
	# Halve remaining Meat Hook cooldown
	var cd_until: int = int(state.get("hook_cd_until_ms", 0))
	if cd_until > now_ms:
		var rem: int = cd_until - now_ms
		state["hook_cd_until_ms"] = now_ms + int(rem * 0.5)

	# Grant brief Armor Shield i-frames
	var shield_until: int = now_ms + SHARD_SHIELD_MS
	state["invuln_until_ms"] = int(max(int(state.get("invuln_until_ms", 0)), shield_until))
	state["applied_invuln"] = true
	player.invulnerable = true

	var vfx_parent: Node = player.get_parent()
	if is_instance_valid(vfx_parent) and _HookVfxScript != null:
		var vfx: Node2D = _HookVfxScript.new()
		vfx_parent.add_child(vfx)
		vfx.setup_shards(player, death_pos)


func _extract_current_target() -> Node2D:
	if typeof(_current_target) == TYPE_ARRAY:
		if _current_target.size() > 0 and is_instance_valid(_current_target[0]):
			var cand = _current_target[0]
			if cand is Node2D and cand.get("dead") != true:
				return cand as Node2D
	elif typeof(_current_target) == TYPE_OBJECT and is_instance_valid(_current_target):
		var cand_obj = _current_target
		if cand_obj is Node2D and cand_obj.get("dead") != true:
			return cand_obj as Node2D
	return null


func _get_or_create_ssg_state(player: Node) -> Dictionary:
	if player.has_meta(SSG_STATE_META):
		return player.get_meta(SSG_STATE_META)
	var state: Dictionary = {
		"phase": "idle",
		"owner_id": 0,
		"target_ref": null,
		"start_pos": Vector2.ZERO,
		"end_pos": Vector2.ZERO,
		"hook_dir": Vector2.RIGHT,
		"elapsed": 0.0,
		"duration": 0.16,
		"hook_cd_until_ms": 0,
		"invuln_until_ms": 0,
		"applied_invuln": false,
		"shard_owner_id": 0,
		"shard_target": null,
		"shard_last_pos": Vector2.ZERO,
		"shard_until_ms": 0,
	}
	player.set_meta(SSG_STATE_META, state)
	return state


func _clear_ssg_invulnerability(player: Node, state: Dictionary) -> void:
	if not bool(state.get("applied_invuln", false)):
		return
	var inv_timer = player.get_node_or_null("InvincibilityTimer")
	if inv_timer == null or inv_timer.is_stopped():
		player.invulnerable = false
	state["applied_invuln"] = false


func _get_player_node() -> Node2D:
	if is_instance_valid(_parent) and _parent.get("current_weapons") != null:
		return _parent as Node2D
	var node: Node = get_parent()
	while node != null:
		if node.get("current_weapons") != null:
			return node as Node2D
		node = node.get_parent()
	return null


func _clamp_to_arena(pos: Vector2, player: Node) -> Vector2:
	var rect: Rect2 = Rect2(Vector2(-800.0, -500.0), Vector2(1600.0, 1000.0))
	if is_instance_valid(ZoneService) and ZoneService.has_method("get_current_zone_rect"):
		rect = ZoneService.get_current_zone_rect()
	elif player != null and player.get("zone_min_pos") != null and player.get("zone_max_pos") != null:
		var min_p: Vector2 = player.zone_min_pos
		var max_p: Vector2 = player.zone_max_pos
		if max_p.x > min_p.x and max_p.y > min_p.y:
			rect = Rect2(min_p, max_p - min_p)

	var margin: float = 48.0
	if rect.size.x > margin * 2.0 and rect.size.y > margin * 2.0:
		var cx: float = clamp(pos.x, rect.position.x + margin, rect.position.x + rect.size.x - margin)
		var cy: float = clamp(pos.y, rect.position.y + margin, rect.position.y + rect.size.y - margin)
		return Vector2(cx, cy)
	return pos


func _get_ssg_texture() -> Texture:
	var tex: Texture = null
	if is_instance_valid(ItemService) and ItemService.has_meta("bread11_ssg_sprite"):
		tex = ItemService.get_meta("bread11_ssg_sprite")
	if tex == null:
		tex = _load_png_texture(SSG_SPRITE_PATH)
		if tex != null and is_instance_valid(ItemService):
			ItemService.set_meta("bread11_ssg_sprite", tex)
	return tex


func _load_png_texture(path: String) -> ImageTexture:
	var file: File = File.new()
	if file.open(path, File.READ) != OK:
		return null
	var buf: PoolByteArray = file.get_buffer(file.get_len())
	file.close()
	var img: Image = Image.new()
	if img.load_png_from_buffer(buf) != OK:
		return null
	var tex: ImageTexture = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
