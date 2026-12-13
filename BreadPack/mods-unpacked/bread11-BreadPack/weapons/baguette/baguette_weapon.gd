extends "res://weapons/melee/melee_weapon.gd"

const BAGUETTE_SPRITE_PATH = "res://mods-unpacked/bread11-BreadPack/weapons/baguette/baguette.png"


func _enter_tree() -> void:
	var tex := _get_baguette_texture()
	if tex != null and has_node("Sprite"):
		$Sprite.texture = tex


func _ready() -> void:
	var tex := _get_baguette_texture()
	if tex != null:
		if has_node("Sprite"):
			$Sprite.texture = tex
		_original_sprite = tex
		update_sprite(tex)


func _get_baguette_texture() -> Texture:
	var tex: Texture = null
	if is_instance_valid(ItemService) and ItemService.has_meta("bread11_pack_baguette_sprite"):
		tex = ItemService.get_meta("bread11_pack_baguette_sprite")
	if tex == null:
		tex = _load_png_texture(BAGUETTE_SPRITE_PATH)
		if tex != null and is_instance_valid(ItemService):
			ItemService.set_meta("bread11_pack_baguette_sprite", tex)
	return tex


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
