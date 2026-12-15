extends "res://singletons/item_service.gd"

const GOJO_MOD_ID = "bread11-Gojo"
const GOJO_BASE_DIR = "res://mods-unpacked/bread11-Gojo/characters/gojo/"
const GOJO_DATA_PATH = GOJO_BASE_DIR + "gojo_data.tres"
const GOJO_SKIN_APP_PATH = GOJO_BASE_DIR + "gojo_skin_appearance.tres"
const GOJO_ICON_PATH = GOJO_BASE_DIR + "gojo_icon.png"
const GOJO_SKIN_PATH = GOJO_BASE_DIR + "gojo_skin.png"

var _gojo_character: CharacterData = null


func _ready() -> void:
	._ready()
	_register_gojo_character()
	_ensure_gojo_unlocked()
	call_deferred("_link_gojo_jjk_weapons")
	call_deferred("_ensure_gojo_unlocked")


func init_unlocked_pool() -> void:
	.init_unlocked_pool()
	_ensure_gojo_unlocked()


func _rebuild_characters() -> void:
	._rebuild_characters()
	for mod_char in _mod_characters:
		if not _characters.has(mod_char):
			_characters.push_back(mod_char)
	_link_gojo_jjk_weapons()


func _rebuild_weapons() -> void:
	._rebuild_weapons()
	_link_gojo_jjk_weapons()


func _register_gojo_character() -> void:
	var char_data = load(GOJO_DATA_PATH)
	if char_data == null:
		ModLoaderLog.error("Failed to load " + GOJO_DATA_PATH, GOJO_MOD_ID)
		return

	char_data._generate_hashes()
	for eff in char_data.effects:
		if eff != null and eff.has_method("_generate_hashes"):
			eff._generate_hashes()

	var icon_tex: ImageTexture = _load_gojo_png(GOJO_ICON_PATH)
	if icon_tex != null:
		char_data.icon = icon_tex

	var skin_app = load(GOJO_SKIN_APP_PATH)
	var skin_tex: ImageTexture = _load_gojo_png(GOJO_SKIN_PATH)
	if skin_app != null and skin_tex != null:
		skin_app.sprite = skin_tex

	_gojo_character = char_data
	if not _mod_characters.has(char_data):
		_mod_characters.push_back(char_data)
	invalidate_characters_cache()
	_link_gojo_jjk_weapons()
	ModLoaderLog.info("Registered character: " + char_data.my_id, GOJO_MOD_ID)


func _ensure_gojo_unlocked() -> void:
	if _gojo_character == null:
		return
	if not _characters.has(_gojo_character):
		_rebuild_characters()
	var char_hash: int = _gojo_character.get_my_id_hash()
	if _gojo_character.unlocked_by_default and not ProgressData.characters_unlocked.has(char_hash):
		ProgressData.characters_unlocked.push_back(char_hash)
	_ensure_gojo_difficulty_info(char_hash)


func _ensure_gojo_difficulty_info(char_hash: int) -> void:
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


func _link_gojo_jjk_weapons() -> void:
	if _gojo_character == null:
		return
	for w in _weapons + _mod_weapons:
		if w == null:
			continue
		if w.my_id in ["weapon_hollow_purple_1"]:
			if not _gojo_character.starting_weapons.has(w):
				_gojo_character.starting_weapons.push_back(w)


func _load_gojo_png(path: String) -> ImageTexture:
	var file: File = File.new()
	if file.open(path, File.READ) != OK:
		ModLoaderLog.error("Failed to open PNG: " + path, GOJO_MOD_ID)
		return null
	var buf: PoolByteArray = file.get_buffer(file.get_len())
	file.close()
	var img: Image = Image.new()
	if img.load_png_from_buffer(buf) != OK:
		ModLoaderLog.error("Failed to parse PNG: " + path, GOJO_MOD_ID)
		return null
	var tex: ImageTexture = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
