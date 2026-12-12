extends "res://singletons/item_service.gd"

const BREAD_CRUST_MOD_ID = "bread11-BreadCrust"
const BREAD_CRUST_DATA_PATH = "res://mods-unpacked/bread11-BreadCrust/items/bread_crust/bread_crust_data.tres"
const BREAD_CRUST_ICON_PATH = "res://mods-unpacked/bread11-BreadCrust/items/bread_crust/bread_crust_icon.png"

var _bread_crust_item: ItemData = null


func _ready() -> void:
	._ready()
	_register_bread_crust_item()
	_add_bread_crust_to_tiers_pool()


func init_unlocked_pool() -> void:
	.init_unlocked_pool()
	_add_bread_crust_to_tiers_pool()


func _rebuild_items() -> void:
	._rebuild_items()
	for mod_item in _mod_items:
		if not _items.has(mod_item):
			_items.push_back(mod_item)


func _register_bread_crust_item() -> void:
	var item = load(BREAD_CRUST_DATA_PATH)
	if item == null:
		ModLoaderLog.error("Failed to load bread_crust_data.tres", BREAD_CRUST_MOD_ID)
		return

	item._generate_hashes()
	for effect in item.effects:
		effect._generate_hashes()

	var icon_tex := _load_png_texture(BREAD_CRUST_ICON_PATH)
	if icon_tex != null:
		item.icon = icon_tex

	_bread_crust_item = item
	add_mod_item(item)
	ModLoaderLog.info("Registered custom item: " + item.my_id, BREAD_CRUST_MOD_ID)


func _add_bread_crust_to_tiers_pool() -> void:
	if _bread_crust_item == null:
		return

	var id_hash: int = _bread_crust_item.get_my_id_hash()
	if _bread_crust_item.unlocked_by_default and not ProgressData.items_unlocked.has(id_hash):
		ProgressData.items_unlocked.push_back(id_hash)

	if not _bread_crust_item.can_be_looted:
		return

	if RunData.current_difficulty < _bread_crust_item.minimum_difficulty:
		return

	if not ProgressData.items_unlocked.has(id_hash) and _bread_crust_item.max_nb != 0:
		return

	var tier: int = _bread_crust_item.tier
	if tier < 0 or tier >= _tiers_data.size():
		return

	if not _tiers_data[tier][TierData.ALL_ITEMS].has(_bread_crust_item):
		_tiers_data[tier][TierData.ALL_ITEMS].push_back(_bread_crust_item)
	if not _tiers_data[tier][TierData.ITEMS].has(_bread_crust_item):
		_tiers_data[tier][TierData.ITEMS].push_back(_bread_crust_item)


func _load_png_texture(path: String) -> ImageTexture:
	var file := File.new()
	if file.open(path, File.READ) != OK:
		ModLoaderLog.error("Failed to open PNG icon: " + path, BREAD_CRUST_MOD_ID)
		return null

	var buf := file.get_buffer(file.get_len())
	file.close()

	var img := Image.new()
	if img.load_png_from_buffer(buf) != OK:
		ModLoaderLog.error("Failed to parse PNG icon: " + path, BREAD_CRUST_MOD_ID)
		return null

	var tex := ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
