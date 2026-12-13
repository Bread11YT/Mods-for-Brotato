extends "res://weapons/melee/melee_weapon.gd"

const ODM_SPRITE_PATH = "res://mods-unpacked/bread11-OdmGear/weapons/odm_gear/odm_gear.png"
const ODM_STATE_META = "bread11_odm_state"
const MAX_MELEE_REACH_DURING_DASH = 135
const DASH_COOLDOWN_MS = 220

var _GrappleVfxScript = preload("res://mods-unpacked/bread11-OdmGear/weapons/odm_gear/odm_grapple_vfx.gd")


func _enter_tree() -> void:
	var tex: Texture = _get_odm_texture()
	if tex != null and has_node("Sprite"):
		$Sprite.texture = tex


func _ready() -> void:
	var tex: Texture = _get_odm_texture()
	if tex != null:
		if has_node("Sprite"):
			$Sprite.texture = tex
		_original_sprite = tex
		update_sprite(tex)


func _exit_tree() -> void:
	var player: Node2D = _get_player_node()
	if player != null and player.has_meta(ODM_STATE_META):
		var state: Dictionary = player.get_meta(ODM_STATE_META)
		if int(state.get("owner_id", 0)) == get_instance_id():
			state["is_dashing"] = false
		_clear_odm_invulnerability(player, state)


func update_sprite(new_sprite: Texture) -> void:
	if new_sprite == null or new_sprite.resource_path.ends_with("icon.png") or new_sprite.resource_path.ends_with("sword.png"):
		var tex: Texture = _get_odm_texture()
		if tex != null:
			.update_sprite(tex)
			return
	.update_sprite(new_sprite)


func shoot() -> void:
	_launch_odm_grapple()
	var saved_range: int = int(current_stats.max_range)
	current_stats.max_range = int(min(saved_range, MAX_MELEE_REACH_DURING_DASH))
	.shoot()
	current_stats.max_range = saved_range


func _physics_process(delta: float) -> void:
	var player: Node2D = _get_player_node()
	if player == null:
		return
	if player.get("dead") == true:
		if player.has_meta(ODM_STATE_META):
			var dead_state: Dictionary = player.get_meta(ODM_STATE_META)
			dead_state["is_dashing"] = false
			dead_state["applied_invuln"] = false
		return
	if not player.has_meta(ODM_STATE_META):
		return

	var state: Dictionary = player.get_meta(ODM_STATE_META)
	if bool(state.get("is_dashing", false)) and int(state.get("owner_id", 0)) == get_instance_id():
		state["elapsed"] = float(state.get("elapsed", 0.0)) + delta
		var dur: float = max(float(state.get("duration", 0.13)), 0.01)
		var t: float = clamp(float(state["elapsed"]) / dur, 0.0, 1.0)
		var eased: float = 1.0 - (1.0 - t) * (1.0 - t)
		var s_pos: Vector2 = state["start_pos"]
		var e_pos: Vector2 = state["end_pos"]
		var next_pos: Vector2 = s_pos.linear_interpolate(e_pos, eased)
		player.global_position = _clamp_to_arena(next_pos, player)
		if t >= 1.0:
			state["is_dashing"] = false

	if bool(state.get("applied_invuln", false)) and not bool(state.get("is_dashing", false)):
		if OS.get_ticks_msec() >= int(state.get("invuln_until_ms", 0)):
			_clear_odm_invulnerability(player, state)


func _launch_odm_grapple() -> void:
	var player: Node2D = _get_player_node()
	if player == null or player.get("dead") == true:
		return

	var start_pos: Vector2 = player.global_position
	var target_node: Node2D = null
	var target_pos: Vector2 = start_pos

	if typeof(_current_target) == TYPE_ARRAY:
		if _current_target.size() > 0 and is_instance_valid(_current_target[0]):
			var cand = _current_target[0]
			if cand is Node2D and cand.get("dead") != true:
				target_node = cand as Node2D
				target_pos = Utils.get_target_position(target_node, start_pos)
	elif typeof(_current_target) == TYPE_OBJECT and is_instance_valid(_current_target):
		var cand_obj = _current_target
		if cand_obj is Node2D and cand_obj.get("dead") != true:
			target_node = cand_obj as Node2D
			target_pos = target_node.global_position

	if target_node == null:
		var aim_dir: Vector2 = Vector2.RIGHT.rotated(rotation)
		target_pos = start_pos + aim_dir * float(current_stats.max_range) * 0.75

	var to_target: Vector2 = target_pos - start_pos
	var dist: float = to_target.length()
	var dir: Vector2 = to_target.normalized() if dist > 1.0 else Vector2.RIGHT.rotated(rotation)

	# Land slightly beside/past close enemies or right on edge of larger targets
	var desired_dash_dist: float = 65.0
	if dist >= 55.0:
		desired_dash_dist = min(dist + 22.0, float(current_stats.max_range) * 0.95)

	var end_pos: Vector2 = _clamp_to_arena(start_pos + dir * desired_dash_dist, player)
	var actual_dist: float = start_pos.distance_to(end_pos)
	var dash_duration: float = clamp(actual_dist / 1650.0, 0.09, 0.16)

	var state: Dictionary = _get_or_create_odm_state(player)
	var now_ms: int = OS.get_ticks_msec()

	var started_dash: bool = false
	if not bool(state.get("is_dashing", false)) and now_ms >= int(state.get("cooldown_until_ms", 0)) and actual_dist > 14.0:
		state["is_dashing"] = true
		state["owner_id"] = get_instance_id()
		state["start_pos"] = start_pos
		state["end_pos"] = end_pos
		state["elapsed"] = 0.0
		state["duration"] = dash_duration
		state["cooldown_until_ms"] = now_ms + DASH_COOLDOWN_MS
		state["invuln_until_ms"] = now_ms + int(dash_duration * 1000.0) + 95
		state["applied_invuln"] = true
		player.invulnerable = true
		started_dash = true

	# Spawn world-space grapple cables, hook, and steam burst
	var vfx_parent: Node = player.get_parent()
	if is_instance_valid(vfx_parent) and _GrappleVfxScript != null:
		var vfx: Node2D = _GrappleVfxScript.new()
		vfx_parent.add_child(vfx)
		var vfx_dur: float = dash_duration if started_dash else 0.10
		vfx.setup(player, target_node, target_pos, vfx_dur)


func _get_or_create_odm_state(player: Node) -> Dictionary:
	if player.has_meta(ODM_STATE_META):
		return player.get_meta(ODM_STATE_META)
	var state: Dictionary = {
		"is_dashing": false,
		"owner_id": 0,
		"start_pos": Vector2.ZERO,
		"end_pos": Vector2.ZERO,
		"elapsed": 0.0,
		"duration": 0.13,
		"invuln_until_ms": 0,
		"cooldown_until_ms": 0,
		"applied_invuln": false,
	}
	player.set_meta(ODM_STATE_META, state)
	return state


func _clear_odm_invulnerability(player: Node, state: Dictionary) -> void:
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
	var rect: Rect2 = Rect2(Vector2(-800, -500), Vector2(1600, 1000))
	if is_instance_valid(ZoneService) and ZoneService.has_method("get_current_zone_rect"):
		rect = ZoneService.get_current_zone_rect()
	elif player != null and player.get("zone_min_pos") != null and player.get("zone_max_pos") != null:
		var min_p: Vector2 = player.zone_min_pos
		var max_p: Vector2 = player.zone_max_pos
		if max_p.x > min_p.x and max_p.y > min_p.y:
			rect = Rect2(min_p, max_p - min_p)

	var margin: float = 48.0
	if rect.size.x > margin * 2.0 and rect.size.y > margin * 2.0:
		return Vector2(
			clamp(pos.x, rect.position.x + margin, rect.position.x + rect.size.x - margin),
			clamp(pos.y, rect.position.y + margin, rect.position.y + rect.size.y - margin)
		)
	return pos


func _get_odm_texture() -> Texture:
	var tex: Texture = null
	if is_instance_valid(ItemService) and ItemService.has_meta("bread11_odm_sprite"):
		tex = ItemService.get_meta("bread11_odm_sprite")
	if tex == null:
		tex = _load_png_texture(ODM_SPRITE_PATH)
		if tex != null and is_instance_valid(ItemService):
			ItemService.set_meta("bread11_odm_sprite", tex)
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
