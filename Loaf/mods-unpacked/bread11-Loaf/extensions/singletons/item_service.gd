extends "res://singletons/item_service.gd"

const LOAF_MOD_ID = "bread11-Loaf"
const LOAF_BASE_DIR = "res://mods-unpacked/bread11-Loaf/characters/loaf/"
const LOAF_DATA_PATH = LOAF_BASE_DIR + "loaf_data.tres"
const LOAF_SKIN_APP_PATH = LOAF_BASE_DIR + "loaf_skin_appearance.tres"
const LOAF_ICON_PATH = LOAF_BASE_DIR + "loaf_icon.png"
const LOAF_SKIN_PATH = LOAF_BASE_DIR + "loaf_skin.png"

var _loaf_character: CharacterData = null


func _ready() -> void:
	._ready()
	_register_loaf_character()
	_ensure_loaf_unlocked()
	call_deferred("_link_loaf_bakery_weapons")
	call_deferred("_ensure_loaf_unlocked")


func init_unlocked_pool() -> void:
	.init_unlocked_pool()
	_ensure_loaf_unlocked()


func _rebuild_characters() -> void:
	._rebuild_characters()
	for mod_char in _mod_characters:
		if not _characters.has(mod_char):
			_characters.push_back(mod_char)
	_link_loaf_bakery_weapons()


func _rebuild_weapons() -> void:
	._rebuild_weapons()
	_link_loaf_bakery_weapons()


func _register_loaf_character() -> void:
	var char_data = load(LOAF_DATA_PATH)
	if char_data == null:
		ModLoaderLog.error("Failed to load " + LOAF_DATA_PATH, LOAF_MOD_ID)
		return

	char_data._generate_hashes()
	for eff in char_data.effects:
		if eff != null and eff.has_method("_generate_hashes"):
			eff._generate_hashes()

	var icon_tex := _load_loaf_png_texture(LOAF_ICON_PATH)
	if icon_tex != null:
		char_data.icon = icon_tex

	var skin_app = load(LOAF_SKIN_APP_PATH)
	var skin_tex := _load_loaf_png_texture(LOAF_SKIN_PATH)
	if skin_app != null and skin_tex != null:
		skin_app.sprite = skin_tex

	_loaf_character = char_data
	if not _mod_characters.has(char_data):
		_mod_characters.push_back(char_data)
	invalidate_characters_cache()
	_link_loaf_bakery_weapons()
	ModLoaderLog.info("Registered character: " + char_data.my_id, LOAF_MOD_ID)


func _ensure_loaf_unlocked() -> void:
	if _loaf_character == null:
		return
	if not _characters.has(_loaf_character):
		_rebuild_characters()
	var char_hash: int = _loaf_character.get_my_id_hash()
	if _loaf_character.unlocked_by_default and not ProgressData.characters_unlocked.has(char_hash):
		ProgressData.characters_unlocked.push_back(char_hash)
	_ensure_loaf_difficulty_info(char_hash)


func _ensure_loaf_difficulty_info(char_hash: int) -> void:
	if ProgressData.difficulties_unlocked.empty():
		return
	var has_entry: bool = false
	for info in ProgressData.difficulties_unlocked:
		if info != null and info.character_id_hash == char_hash:
			has_entry = true
			break
	if not has_entry and ProgressData.has_method("add_unlocked_by_default"):
		ProgressData.add_unlocked_by_default()

	var overall_max: int = 0
	for info in ProgressData.difficulties_unlocked:
		if info == null:
			continue
		for z_info in info.zones_difficulty_info:
			if z_info != null and int(z_info.max_selectable_difficulty) > overall_max:
				overall_max = int(z_info.max_selectable_difficulty)

	if overall_max > 0:
		for info in ProgressData.difficulties_unlocked:
			if info != null and info.character_id_hash == char_hash:
				for z_info in info.zones_difficulty_info:
					if z_info != null and int(z_info.max_selectable_difficulty) < overall_max:
						z_info.max_selectable_difficulty = overall_max


func _link_loaf_bakery_weapons() -> void:
	if _loaf_character == null:
		return
	for w in _weapons + _mod_weapons:
		if w == null:
			continue
		if w.my_id in ["weapon_baguette_1", "weapon_pretzel_1"]:
			if not _loaf_character.starting_weapons.has(w):
				_loaf_character.starting_weapons.push_back(w)


func _load_loaf_png_texture(path: String) -> ImageTexture:
	var file := File.new()
	if file.open(path, File.READ) != OK:
		ModLoaderLog.error("Failed to open PNG: " + path, LOAF_MOD_ID)
		return null
	var buf := file.get_buffer(file.get_len())
	file.close()
	var img := Image.new()
	if img.load_png_from_buffer(buf) != OK:
		ModLoaderLog.error("Failed to parse PNG: " + path, LOAF_MOD_ID)
		return null
	var tex := ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
