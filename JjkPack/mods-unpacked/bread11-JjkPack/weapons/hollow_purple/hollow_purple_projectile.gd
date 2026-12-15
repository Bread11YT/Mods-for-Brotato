extends "res://projectiles/player_projectile.gd"

const HP_PROJ_SPRITE_PATH = "res://mods-unpacked/bread11-JjkPack/weapons/hollow_purple/hollow_purple_projectile.png"


func _enter_tree() -> void:
	var tex: Texture = _get_proj_texture()
	if tex != null and has_node("Sprite"):
		$Sprite.texture = tex


func _ready() -> void:
	var tex: Texture = _get_proj_texture()
	if tex != null and has_node("Sprite"):
		$Sprite.texture = tex


func _process(delta: float) -> void:
	if has_node("Sprite"):
		$Sprite.rotation += 5.5 * delta


func _get_proj_texture() -> Texture:
	var tex: Texture = null
	if is_instance_valid(ItemService) and ItemService.has_meta("bread11_jjk_hp_proj_sprite"):
		tex = ItemService.get_meta("bread11_jjk_hp_proj_sprite")
	if tex == null:
		tex = _load_png_texture(HP_PROJ_SPRITE_PATH)
		if tex != null and is_instance_valid(ItemService):
			ItemService.set_meta("bread11_jjk_hp_proj_sprite", tex)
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
