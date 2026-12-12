extends "res://singletons/item_service.gd"

const PRETZELS_MOD_ID = "bread11-Pretzels"
const PRETZELS_BASE_DIR = "res://mods-unpacked/bread11-Pretzels/weapons/pretzels/"
const PRETZELS_ICON_PATH = PRETZELS_BASE_DIR + "pretzel_icon.png"
const PRETZELS_SPRITE_PATH = PRETZELS_BASE_DIR + "pretzel.png"
const PRETZELS_PROJ_SPRITE_PATH = PRETZELS_BASE_DIR + "pretzel_projectile.png"

const PRETZELS_STARTING_CHARACTER_IDS = [
	"character_well_rounded",
	"character_ranger",
	"character_farmer",
	"character_generalist",
	"character_multitasker",
	"character_one_armed",
	"character_speedy",
]

var _pretzels_weapons := []


func _ready() -> void:
	._ready()
	_register_pretzels_weapons()
	_add_pretzels_to_tiers_pool()
	if _characters.empty():
		_rebuild_characters()
	else:
		_add_pretzels_to_starting_weapons()


func init_unlocked_pool() -> void:
	.init_unlocked_pool()
	_add_pretzels_to_tiers_pool()


func _rebuild_weapons() -> void:
	._rebuild_weapons()
	for mod_weapon in _mod_weapons:
		if not _weapons.has(mod_weapon):
			_weapons.push_back(mod_weapon)


func _rebuild_characters() -> void:
	._rebuild_characters()
	_add_pretzels_to_starting_weapons()


func _register_pretzels_weapons() -> void:
	var icon_tex := _load_pretzels_png_texture(PRETZELS_ICON_PATH)
	var sprite_tex := _load_pretzels_png_texture(PRETZELS_SPRITE_PATH)
	if sprite_tex != null:
		set_meta("bread11_pretzel_sprite", sprite_tex)
	var proj_tex := _load_pretzels_png_texture(PRETZELS_PROJ_SPRITE_PATH)
	if proj_tex != null:
		set_meta("bread11_pretzel_proj_sprite", proj_tex)

	_pretzels_weapons.clear()
	var prev_tier_weapon: WeaponData = null

	for tier_num in [1, 2, 3, 4]:
		var data_path := "%s%d/pretzel_%d_data.tres" % [PRETZELS_BASE_DIR, tier_num, tier_num]
		var weapon = load(data_path)
		if weapon == null:
			ModLoaderLog.error("Failed to load " + data_path, PRETZELS_MOD_ID)
			continue

		weapon._generate_hashes()
		if weapon.stats != null:
			if weapon.stats.has_method("_late_init"):
				weapon.stats._late_init()
			if weapon.stats.has_method("_ready"):
				weapon.stats._ready()
		if icon_tex != null:
			weapon.icon = icon_tex
		if prev_tier_weapon != null:
			weapon.previous_upgrade = prev_tier_weapon
		prev_tier_weapon = weapon

		_pretzels_weapons.push_back(weapon)
		if not _mod_weapons.has(weapon):
			_mod_weapons.push_back(weapon)

	invalidate_weapons_cache()
	ModLoaderLog.info("Registered Pretzels tiers: " + str(_pretzels_weapons.size()), PRETZELS_MOD_ID)


func _add_pretzels_to_tiers_pool() -> void:
	if _pretzels_weapons.empty():
		return

	var base_weapon: WeaponData = _pretzels_weapons[0]
	var weapon_hash: int = base_weapon.get_weapon_id_hash()
	if base_weapon.unlocked_by_default and not ProgressData.weapons_unlocked.has(weapon_hash):
		ProgressData.weapons_unlocked.push_back(weapon_hash)

	for weapon in _pretzels_weapons:
		if not weapon.can_be_looted:
			continue
		if not ProgressData.weapons_unlocked.has(weapon.get_weapon_id_hash()):
			continue
		var tier: int = weapon.tier
		if tier < 0 or tier >= _tiers_data.size():
			continue
		if not _tiers_data[tier][TierData.ALL_ITEMS].has(weapon):
			_tiers_data[tier][TierData.ALL_ITEMS].push_back(weapon)
		if not _tiers_data[tier][TierData.WEAPONS].has(weapon):
			_tiers_data[tier][TierData.WEAPONS].push_back(weapon)


func _add_pretzels_to_starting_weapons() -> void:
	if _pretzels_weapons.empty():
		return
	var tier1_pretzel: WeaponData = _pretzels_weapons[0]
	for ch in _characters:
		var matches_id: bool = ch.my_id in PRETZELS_STARTING_CHARACTER_IDS
		var has_similar_weapon := false
		if not matches_id:
			for sw in ch.starting_weapons:
				if sw.weapon_id in ["weapon_boomerang", "weapon_slingshot", "weapon_pruner"]:
					has_similar_weapon = true
					break
		if (matches_id or has_similar_weapon) and not ch.starting_weapons.has(tier1_pretzel):
			ch.starting_weapons.push_back(tier1_pretzel)


func _load_pretzels_png_texture(path: String) -> ImageTexture:
	var file := File.new()
	if file.open(path, File.READ) != OK:
		ModLoaderLog.error("Failed to open PNG: " + path, PRETZELS_MOD_ID)
		return null
	var buf := file.get_buffer(file.get_len())
	file.close()
	var img := Image.new()
	if img.load_png_from_buffer(buf) != OK:
		ModLoaderLog.error("Failed to parse PNG: " + path, PRETZELS_MOD_ID)
		return null
	var tex := ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
