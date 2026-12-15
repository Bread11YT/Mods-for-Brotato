extends "res://singletons/item_service.gd"

const SF_MOD_ID = "bread11-SukunaFinger"
const SF_BASE_DIR = "res://mods-unpacked/bread11-SukunaFinger/items/sukuna_finger/"
const SF_DATA_PATH = SF_BASE_DIR + "sukuna_finger_data.tres"
const SF_ICON_PATH = SF_BASE_DIR + "sukuna_finger_icon.png"

var _sukuna_finger_item: ItemData = null


func _ready() -> void:
	._ready()
	_register_sukuna_finger()
	_add_sukuna_finger_to_tiers_pool()


func init_unlocked_pool() -> void:
	.init_unlocked_pool()
	_add_sukuna_finger_to_tiers_pool()


func _rebuild_items() -> void:
	._rebuild_items()
	for mod_item in _mod_items:
		if not _items.has(mod_item):
			_items.push_back(mod_item)


func _register_sukuna_finger() -> void:
	var item = load(SF_DATA_PATH)
	if item == null:
		ModLoaderLog.error("Failed to load " + SF_DATA_PATH, SF_MOD_ID)
		return
	item._generate_hashes()
	for eff in item.effects:
		if eff != null and eff.has_method("_generate_hashes"):
			eff._generate_hashes()
	var icon_tex: ImageTexture = _load_sf_png(SF_ICON_PATH)
	if icon_tex != null:
		item.icon = icon_tex
	_sukuna_finger_item = item
	add_mod_item(item)
	ModLoaderLog.info("Registered custom item: " + item.my_id, SF_MOD_ID)


func _add_sukuna_finger_to_tiers_pool() -> void:
	if _sukuna_finger_item == null:
		return
	var item_hash: int = _sukuna_finger_item.get_my_id_hash()
	if _sukuna_finger_item.unlocked_by_default and not ProgressData.items_unlocked.has(item_hash):
		ProgressData.items_unlocked.push_back(item_hash)
	if not _sukuna_finger_item.can_be_looted:
		return
	if RunData.current_difficulty < _sukuna_finger_item.minimum_difficulty:
		return
	if not (ProgressData.items_unlocked.has(item_hash) or _sukuna_finger_item.max_nb == 0):
		return
	var tier: int = _sukuna_finger_item.tier
	if tier < 0 or tier >= _tiers_data.size():
		return
	if not _tiers_data[tier][TierData.ALL_ITEMS].has(_sukuna_finger_item):
		_tiers_data[tier][TierData.ALL_ITEMS].push_back(_sukuna_finger_item)
	if not _tiers_data[tier][TierData.ITEMS].has(_sukuna_finger_item):
		_tiers_data[tier][TierData.ITEMS].push_back(_sukuna_finger_item)


func _load_sf_png(path: String) -> ImageTexture:
	var file: File = File.new()
	if file.open(path, File.READ) != OK:
		ModLoaderLog.error("Failed to open PNG: " + path, SF_MOD_ID)
		return null
	var buf: PoolByteArray = file.get_buffer(file.get_len())
	file.close()
	var img: Image = Image.new()
	if img.load_png_from_buffer(buf) != OK:
		ModLoaderLog.error("Failed to parse PNG: " + path, SF_MOD_ID)
		return null
	var tex: ImageTexture = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
