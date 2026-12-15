extends "res://singletons/item_service.gd"

const JJK_MOD_ID = "bread11-JjkPack"
const JJK_BASE = "res://mods-unpacked/bread11-JjkPack/"

const JJK_FINGER_DATA = JJK_BASE + "items/sukuna_finger/sukuna_finger_data.tres"
const JJK_FINGER_ICON = JJK_BASE + "items/sukuna_finger/sukuna_finger_icon.png"

const JJK_HP_DIR = JJK_BASE + "weapons/hollow_purple/"
const JJK_HP_ICON = JJK_HP_DIR + "hollow_purple_icon.png"
const JJK_HP_SPRITE = JJK_HP_DIR + "hollow_purple.png"
const JJK_HP_PROJ_SPRITE = JJK_HP_DIR + "hollow_purple_projectile.png"

const JJK_GOJO_DIR = JJK_BASE + "characters/gojo/"
const JJK_GOJO_DATA = JJK_GOJO_DIR + "gojo_data.tres"
const JJK_GOJO_SKIN_APP = JJK_GOJO_DIR + "gojo_skin_appearance.tres"
const JJK_GOJO_ICON = JJK_GOJO_DIR + "gojo_icon.png"
const JJK_GOJO_SKIN = JJK_GOJO_DIR + "gojo_skin.png"

const JJK_HP_STARTING_CHARS = [
	"character_gojo",
	"character_well_rounded",
	"character_mage",
	"character_ghost",
	"character_apprentice",
	"character_generalist",
	"character_multitasker",
	"character_one_armed",
]

var _jjk_finger_item: ItemData = null
var _jjk_hp_weapons: Array = []
var _jjk_gojo_char: CharacterData = null


func _ready() -> void:
	._ready()
	_jjk_register_finger()
	_jjk_register_hollow_purple()
	_jjk_register_gojo()
	_jjk_add_all_to_tiers_pool()
	_jjk_ensure_gojo_unlocked()
	if _characters.empty():
		_rebuild_characters()
	else:
		_jjk_link_starting_weapons()
	call_deferred("_jjk_ensure_gojo_unlocked")


func init_unlocked_pool() -> void:
	.init_unlocked_pool()
	_jjk_add_all_to_tiers_pool()
	_jjk_ensure_gojo_unlocked()


func _rebuild_items() -> void:
	._rebuild_items()
	for mod_item in _mod_items:
		if not _items.has(mod_item):
			_items.push_back(mod_item)


func _rebuild_weapons() -> void:
	._rebuild_weapons()
	for mod_weapon in _mod_weapons:
		if not _weapons.has(mod_weapon):
			_weapons.push_back(mod_weapon)
	_jjk_link_starting_weapons()


func _rebuild_characters() -> void:
	._rebuild_characters()
	for mod_char in _mod_characters:
		if not _characters.has(mod_char):
			_characters.push_back(mod_char)
	_jjk_link_starting_weapons()


func _jjk_register_finger() -> void:
	var item = load(JJK_FINGER_DATA)
	if item == null:
		ModLoaderLog.error("Failed to load " + JJK_FINGER_DATA, JJK_MOD_ID)
		return
	item._generate_hashes()
	for eff in item.effects:
		if eff != null and eff.has_method("_generate_hashes"):
			eff._generate_hashes()
	var icon_tex: ImageTexture = _jjk_load_png(JJK_FINGER_ICON)
	if icon_tex != null:
		item.icon = icon_tex
	_jjk_finger_item = item
	add_mod_item(item)


func _jjk_register_hollow_purple() -> void:
	var icon_tex: ImageTexture = _jjk_load_png(JJK_HP_ICON)
	var sprite_tex: ImageTexture = _jjk_load_png(JJK_HP_SPRITE)
	if sprite_tex != null:
		set_meta("bread11_jjk_hp_sprite", sprite_tex)
	var proj_tex: ImageTexture = _jjk_load_png(JJK_HP_PROJ_SPRITE)
	if proj_tex != null:
		set_meta("bread11_jjk_hp_proj_sprite", proj_tex)

	_jjk_hp_weapons.clear()
	var prev_tier: WeaponData = null
	for raw_tier in [1, 2, 3, 4]:
		var tier_num: int = int(raw_tier)
		var data_path: String = "%s%d/hollow_purple_%d_data.tres" % [JJK_HP_DIR, tier_num, tier_num]
		var weapon = load(data_path)
		if weapon == null:
			ModLoaderLog.error("Failed to load " + data_path, JJK_MOD_ID)
			continue
		weapon._generate_hashes()
		for eff in weapon.effects:
			if eff != null and eff.has_method("_generate_hashes"):
				eff._generate_hashes()
		if weapon.stats != null:
			if weapon.stats.has_method("_late_init"):
				weapon.stats._late_init()
			if weapon.stats.has_method("_ready"):
				weapon.stats._ready()
		if icon_tex != null:
			weapon.icon = icon_tex
		if prev_tier != null:
			weapon.previous_upgrade = prev_tier
		prev_tier = weapon
		_jjk_hp_weapons.push_back(weapon)
		if not _mod_weapons.has(weapon):
			_mod_weapons.push_back(weapon)
	invalidate_weapons_cache()


func _jjk_register_gojo() -> void:
	var char_data = load(JJK_GOJO_DATA)
	if char_data == null:
		ModLoaderLog.error("Failed to load " + JJK_GOJO_DATA, JJK_MOD_ID)
		return
	char_data._generate_hashes()
	for eff in char_data.effects:
		if eff != null and eff.has_method("_generate_hashes"):
			eff._generate_hashes()
	var icon_tex: ImageTexture = _jjk_load_png(JJK_GOJO_ICON)
	if icon_tex != null:
		char_data.icon = icon_tex
	var skin_app = load(JJK_GOJO_SKIN_APP)
	var skin_tex: ImageTexture = _jjk_load_png(JJK_GOJO_SKIN)
	if skin_app != null and skin_tex != null:
		skin_app.sprite = skin_tex
	_jjk_gojo_char = char_data
	if not _mod_characters.has(char_data):
		_mod_characters.push_back(char_data)
	invalidate_characters_cache()
	ModLoaderLog.info("Registered JjkPack (Gojo + HollowPurple + SukunaFinger)", JJK_MOD_ID)


func _jjk_add_all_to_tiers_pool() -> void:
	if _jjk_finger_item != null:
		var item_hash: int = _jjk_finger_item.get_my_id_hash()
		if _jjk_finger_item.unlocked_by_default and not ProgressData.items_unlocked.has(item_hash):
			ProgressData.items_unlocked.push_back(item_hash)
		if _jjk_finger_item.can_be_looted and RunData.current_difficulty >= _jjk_finger_item.minimum_difficulty:
			if ProgressData.items_unlocked.has(item_hash) or _jjk_finger_item.max_nb == 0:
				var itier: int = _jjk_finger_item.tier
				if itier >= 0 and itier < _tiers_data.size():
					if not _tiers_data[itier][TierData.ALL_ITEMS].has(_jjk_finger_item):
						_tiers_data[itier][TierData.ALL_ITEMS].push_back(_jjk_finger_item)
					if not _tiers_data[itier][TierData.ITEMS].has(_jjk_finger_item):
						_tiers_data[itier][TierData.ITEMS].push_back(_jjk_finger_item)

	if not _jjk_hp_weapons.empty():
		var base_weapon: WeaponData = _jjk_hp_weapons[0]
		var weapon_hash: int = base_weapon.get_weapon_id_hash()
		if base_weapon.unlocked_by_default and not ProgressData.weapons_unlocked.has(weapon_hash):
			ProgressData.weapons_unlocked.push_back(weapon_hash)
		for weapon in _jjk_hp_weapons:
			if not weapon.can_be_looted:
				continue
			if not ProgressData.weapons_unlocked.has(weapon.get_weapon_id_hash()):
				continue
			var wtier: int = weapon.tier
			if wtier < 0 or wtier >= _tiers_data.size():
				continue
			if not _tiers_data[wtier][TierData.ALL_ITEMS].has(weapon):
				_tiers_data[wtier][TierData.ALL_ITEMS].push_back(weapon)
			if not _tiers_data[wtier][TierData.WEAPONS].has(weapon):
				_tiers_data[wtier][TierData.WEAPONS].push_back(weapon)


func _jjk_ensure_gojo_unlocked() -> void:
	if _jjk_gojo_char == null:
		return
	if not _characters.has(_jjk_gojo_char):
		_rebuild_characters()
	var char_hash: int = _jjk_gojo_char.get_my_id_hash()
	if _jjk_gojo_char.unlocked_by_default and not ProgressData.characters_unlocked.has(char_hash):
		ProgressData.characters_unlocked.push_back(char_hash)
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


func _jjk_link_starting_weapons() -> void:
	if _jjk_hp_weapons.empty():
		return
	var tier1_hp: WeaponData = _jjk_hp_weapons[0]
	for ch in _characters:
		var matches_id: bool = ch.my_id in JJK_HP_STARTING_CHARS
		var has_similar_weapon: bool = false
		if not matches_id:
			for sw in ch.starting_weapons:
				if sw.weapon_id in ["weapon_wand", "weapon_ghost_scepter", "weapon_fireball", "weapon_taser"]:
					has_similar_weapon = true
					break
		if (matches_id or has_similar_weapon) and not ch.starting_weapons.has(tier1_hp):
			ch.starting_weapons.push_back(tier1_hp)


func _jjk_load_png(path: String) -> ImageTexture:
	var file: File = File.new()
	if file.open(path, File.READ) != OK:
		ModLoaderLog.error("Failed to open PNG: " + path, JJK_MOD_ID)
		return null
	var buf: PoolByteArray = file.get_buffer(file.get_len())
	file.close()
	var img: Image = Image.new()
	if img.load_png_from_buffer(buf) != OK:
		ModLoaderLog.error("Failed to parse PNG: " + path, JJK_MOD_ID)
		return null
	var tex: ImageTexture = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
