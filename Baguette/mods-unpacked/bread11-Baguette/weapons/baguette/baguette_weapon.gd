extends "res://weapons/melee/melee_weapon.gd"

const BAGUETTE_SPRITE_PATH = "res://mods-unpacked/bread11-Baguette/weapons/baguette/baguette.png"


func _ready() -> void:
	var tex: Texture = null
	if is_instance_valid(ItemService) and ItemService.has_meta("bread11_baguette_sprite"):
		tex = ItemService.get_meta("bread11_baguette_sprite")
	if tex == null:
		tex = _load_png_texture(BAGUETTE_SPRITE_PATH)
		if tex != null and is_instance_valid(ItemService):
			ItemService.set_meta("bread11_baguette_sprite", tex)
	if tex != null and has_node("Sprite"):
		$Sprite.texture = tex
	._ready()


func _load_png_texture(path: String) -> ImageTexture:
	var file := File.new()
	if file.open(path, File.READ) != OK:
		return null
	var buf := file.get_buffer(file.get_len())
	file.close()
	var img := Image.new()
	if img.load_png_from_buffer(buf) != OK:
		return null
	var tex := ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
