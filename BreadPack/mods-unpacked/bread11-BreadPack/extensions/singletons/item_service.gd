extends "res://singletons/item_service.gd"

const BREADPACK_MOD_ID = "bread11-BreadPack"
const BREADPACK_BASE = "res://mods-unpacked/bread11-BreadPack/"

const BREADPACK_CRUST_DATA = BREADPACK_BASE + "items/bread_crust/bread_crust_data.tres"
const BREADPACK_CRUST_ICON = BREADPACK_BASE + "items/bread_crust/bread_crust_icon.png"

const BREADPACK_BAGUETTE_DIR = BREADPACK_BASE + "weapons/baguette/"
const BREADPACK_PRETZELS_DIR = BREADPACK_BASE + "weapons/pretzels/"

const BREADPACK_LOAF_DIR = BREADPACK_BASE + "characters/loaf/"
const BREADPACK_LOAF_DATA = BREADPACK_LOAF_DIR + "loaf_data.tres"
const BREADPACK_LOAF_SKIN_APP = BREADPACK_LOAF_DIR + "loaf_skin_appearance.tres"
const BREADPACK_LOAF_ICON = BREADPACK_LOAF_DIR + "loaf_icon.png"
const BREADPACK_LOAF_SKIN = BREADPACK_LOAF_DIR + "loaf_skin.png"

const BREADPACK_BAGUETTE_CHAR_IDS = [
	"character_loaf",
	"character_well_rounded",
	"character_farmer",
	"character_generalist",
	"character_glutton",
	"character_chunky",
	"character_king",
	"character_knight",
]

const BREADPACK_PRETZEL_CHAR_IDS = [
	"character_loaf",
	"character_well_rounded",
	"character_ranger",
	"character_farmer",
	"character_generalist",
	"character_multitasker",
	"character_one_armed",
	"character_speedy",
]

var _breadpack_crust_item: ItemData = null
var _breadpack_baguettes := []
var _breadpack_pretzels := []
var _breadpack_loaf: CharacterData = null


func _ready() -> void:
	._ready()
	_breadpack_register_item()
	_breadpack_baguettes = _breadpack_register_weapon_line(
		BREADPACK_BAGUETTE_DIR,
		"baguette",
		BREADPACK_BAGUETTE_DIR + "baguette_icon.png",
		BREADPACK_BAGUETTE_DIR + "baguette.png",
		"bread11_pack_baguette_sprite",
		"",
		""
	)
	_breadpack_pretzels = _breadpack_register_weapon_line(
		BREADPACK_PRETZELS_DIR,
		"pretzel",
		BREADPACK_PRETZELS_DIR + "pretzel_icon.png",
		BREADPACK_PRETZELS_DIR + "pretzel.png",
		"bread11_pack_pretzel_sprite",
		BREADPACK_PRETZELS_DIR + "pretzel_projectile.png",
		"bread11_pack_pretzel_proj_sprite"
	)
	_breadpack_register_loaf()
	_breadpack_add_all_to_tiers_pool()
	_breadpack_ensure_loaf_unlocked()
	if _characters.empty():
		_rebuild_characters()
	else:
		_breadpack_link_starting_weapons()
	call_deferred("_breadpack_ensure_loaf_unlocked")


func init_unlocked_pool() -> void:
	.init_unlocked_pool()
	_breadpack_add_all_to_tiers_pool()
	_breadpack_ensure_loaf_unlocked()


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


func _rebuild_characters() -> void:
	._rebuild_characters()
	for mod_char in _mod_characters:
		if not _characters.has(mod_char):
			_characters.push_back(mod_char)
	_breadpack_link_starting_weapons()


func _breadpack_register_item() -> void:
	var item = load(BREADPACK_CRUST_DATA)
	if item == null:
		ModLoaderLog.error("Failed to load " + BREADPACK_CRUST_DATA, BREADPACK_MOD_ID)
		return
	item._generate_hashes()
	for eff in item.effects:
		if eff != null and eff.has_method("_generate_hashes"):
			eff._generate_hashes()
	var icon_tex := _breadpack_load_png(BREADPACK_CRUST_ICON)
	if icon_tex != null:
		item.icon = icon_tex
	_breadpack_crust_item = item
	add_mod_item(item)


func _breadpack_register_weapon_line(
	base_dir: String,
	prefix: String,
	icon_path: String,
	sprite_path: String,
	sprite_meta: String,
	proj_path: String,
	proj_meta: String
) -> Array:
	var icon_tex := _breadpack_load_png(icon_path)
	var sprite_tex := _breadpack_load_png(sprite_path)
	if sprite_tex != null and sprite_meta != "":
		set_meta(sprite_meta, sprite_tex)
	if proj_path != "" and proj_meta != "":
		var proj_tex := _breadpack_load_png(proj_path)
		if proj_tex != null:
			set_meta(proj_meta, proj_tex)

	var list := []
	var prev_tier: WeaponData = null
	for tier_num in [1, 2, 3, 4]:
		var data_path := "%s%d/%s_%d_data.tres" % [base_dir, tier_num, prefix, tier_num]
		var weapon = load(data_path)
		if weapon == null:
			ModLoaderLog.error("Failed to load " + data_path, BREADPACK_MOD_ID)
			continue
		weapon._generate_hashes()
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

		list.push_back(weapon)
		if not _mod_weapons.has(weapon):
			_mod_weapons.push_back(weapon)

	invalidate_weapons_cache()
	return list


func _breadpack_register_loaf() -> void:
	var char_data = load(BREADPACK_LOAF_DATA)
	if char_data == null:
		ModLoaderLog.error("Failed to load " + BREADPACK_LOAF_DATA, BREADPACK_MOD_ID)
		return
	char_data._generate_hashes()
	for eff in char_data.effects:
		if eff != null and eff.has_method("_generate_hashes"):
			eff._generate_hashes()
	var icon_tex := _breadpack_load_png(BREADPACK_LOAF_ICON)
	if icon_tex != null:
		char_data.icon = icon_tex
	var skin_app = load(BREADPACK_LOAF_SKIN_APP)
	var skin_tex := _breadpack_load_png(BREADPACK_LOAF_SKIN)
	if skin_app != null and skin_tex != null:
		skin_app.sprite = skin_tex

	_breadpack_loaf = char_data
	if not _mod_characters.has(char_data):
		_mod_characters.push_back(char_data)
	invalidate_characters_cache()


func _breadpack_add_all_to_tiers_pool() -> void:
	if _breadpack_crust_item != null:
		var item_hash: int = _breadpack_crust_item.get_my_id_hash()
		if _breadpack_crust_item.unlocked_by_default and not ProgressData.items_unlocked.has(item_hash):
			ProgressData.items_unlocked.push_back(item_hash)
		if _breadpack_crust_item.can_be_looted and RunData.current_difficulty >= _breadpack_crust_item.minimum_difficulty:
			if ProgressData.items_unlocked.has(item_hash) or _breadpack_crust_item.max_nb == 0:
				var itier: int = _breadpack_crust_item.tier
				if itier >= 0 and itier < _tiers_data.size():
					if not _tiers_data[itier][TierData.ALL_ITEMS].has(_breadpack_crust_item):
						_tiers_data[itier][TierData.ALL_ITEMS].push_back(_breadpack_crust_item)
					if not _tiers_data[itier][TierData.ITEMS].has(_breadpack_crust_item):
						_tiers_data[itier][TierData.ITEMS].push_back(_breadpack_crust_item)

	_breadpack_add_weapons_to_pool(_breadpack_baguettes)
	_breadpack_add_weapons_to_pool(_breadpack_pretzels)


func _breadpack_add_weapons_to_pool(weapons_list: Array) -> void:
	if weapons_list.empty():
		return
	var base_weapon: WeaponData = weapons_list[0]
	var weapon_hash: int = base_weapon.get_weapon_id_hash()
	if base_weapon.unlocked_by_default and not ProgressData.weapons_unlocked.has(weapon_hash):
		ProgressData.weapons_unlocked.push_back(weapon_hash)

	for weapon in weapons_list:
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


func _breadpack_ensure_loaf_unlocked() -> void:
	if _breadpack_loaf == null:
		return
	if not _characters.has(_breadpack_loaf):
		_rebuild_characters()
	var char_hash: int = _breadpack_loaf.get_my_id_hash()
	if _breadpack_loaf.unlocked_by_default and not ProgressData.characters_unlocked.has(char_hash):
		ProgressData.characters_unlocked.push_back(char_hash)
	_breadpack_ensure_loaf_difficulty_info(char_hash)


func _breadpack_ensure_loaf_difficulty_info(char_hash: int) -> void:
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


func _breadpack_link_starting_weapons() -> void:
	var tier1_baguette: WeaponData = null if _breadpack_baguettes.empty() else _breadpack_baguettes[0]
	var tier1_pretzel: WeaponData = null if _breadpack_pretzels.empty() else _breadpack_pretzels[0]

	for ch in _characters:
		if tier1_baguette != null:
			var bag_match: bool = ch.my_id in BREADPACK_BAGUETTE_CHAR_IDS
			if not bag_match:
				for sw in ch.starting_weapons:
					if sw.weapon_id in ["weapon_pruner", "weapon_plank"]:
						bag_match = true
						break
			if bag_match and not ch.starting_weapons.has(tier1_baguette):
				ch.starting_weapons.push_back(tier1_baguette)

		if tier1_pretzel != null:
			var prt_match: bool = ch.my_id in BREADPACK_PRETZEL_CHAR_IDS
			if not prt_match:
				for sw in ch.starting_weapons:
					if sw.weapon_id in ["weapon_boomerang", "weapon_slingshot", "weapon_pruner"]:
						prt_match = true
						break
			if prt_match and not ch.starting_weapons.has(tier1_pretzel):
				ch.starting_weapons.push_back(tier1_pretzel)


func _breadpack_load_png(path: String) -> ImageTexture:
	var file := File.new()
	if file.open(path, File.READ) != OK:
		ModLoaderLog.error("Failed to open PNG: " + path, BREADPACK_MOD_ID)
		return null
	var buf := file.get_buffer(file.get_len())
	file.close()
	var img := Image.new()
	if img.load_png_from_buffer(buf) != OK:
		ModLoaderLog.error("Failed to parse PNG: " + path, BREADPACK_MOD_ID)
		return null
	var tex := ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
