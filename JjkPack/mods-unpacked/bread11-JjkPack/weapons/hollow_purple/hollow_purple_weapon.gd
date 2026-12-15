extends "res://weapons/ranged/ranged_weapon.gd"

const HP_SPRITE_PATH = "res://mods-unpacked/bread11-JjkPack/weapons/hollow_purple/hollow_purple.png"

var _VfxScript = preload("res://mods-unpacked/bread11-JjkPack/weapons/hollow_purple/hollow_purple_vfx.gd")


func _enter_tree() -> void:
	var tex: Texture = _get_hp_texture()
	if tex != null and has_node("Sprite"):
		$Sprite.texture = tex


func _ready() -> void:
	var tex: Texture = _get_hp_texture()
	if tex != null:
		if has_node("Sprite"):
			$Sprite.texture = tex
		_original_sprite = tex
		update_sprite(tex)


func update_sprite(new_sprite: Texture) -> void:
	if new_sprite == null or new_sprite.resource_path.begins_with("res://weapons/") or new_sprite.resource_path.ends_with("icon.png"):
		var tex: Texture = _get_hp_texture()
		if tex != null:
			.update_sprite(tex)
			return
	.update_sprite(new_sprite)


func shoot() -> void:
	_spawn_converge_vfx()
	.shoot()


func _spawn_converge_vfx() -> void:
	if _VfxScript == null:
		return
	var vfx_parent: Node = _get_arena_parent()
	if not is_instance_valid(vfx_parent):
		return
	var spawn_pos: Vector2 = $Sprite/Muzzle.global_position if has_node("Sprite/Muzzle") else global_position
	var aim_dir: Vector2 = Vector2.RIGHT.rotated(rotation)
	var vfx: Node2D = _VfxScript.new()
	vfx_parent.add_child(vfx)
	vfx.setup(spawn_pos, aim_dir)


func _get_arena_parent() -> Node:
	if is_instance_valid(_parent) and _parent.get_parent() != null:
		return _parent.get_parent()
	var node: Node = get_parent()
	while node != null:
		if node.get("current_weapons") != null and node.get_parent() != null:
			return node.get_parent()
		node = node.get_parent()
	return null


func _get_hp_texture() -> Texture:
	var tex: Texture = null
	if is_instance_valid(ItemService) and ItemService.has_meta("bread11_jjk_hp_sprite"):
		tex = ItemService.get_meta("bread11_jjk_hp_sprite")
	if tex == null:
		tex = _load_png_texture(HP_SPRITE_PATH)
		if tex != null and is_instance_valid(ItemService):
			ItemService.set_meta("bread11_jjk_hp_sprite", tex)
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
