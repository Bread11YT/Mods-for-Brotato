extends "res://singletons/item_service.gd"

const BAGUETTE_MOD_ID = "bread11-Baguette"
const BAGUETTE_BASE_DIR = "res://mods-unpacked/bread11-Baguette/weapons/baguette/"
const BAGUETTE_ICON_PATH = BAGUETTE_BASE_DIR + "baguette_icon.png"
const BAGUETTE_SPRITE_PATH = BAGUETTE_BASE_DIR + "baguette.png"

const BAGUETTE_STARTING_CHARACTER_IDS = [
	"character_well_rounded",
	"character_farmer",
	"character_generalist",
	"character_glutton",
	"character_chunky",
	"character_king",
	"character_knight",
]

var _baguette_weapons := []


func _ready() -> void:
	._ready()
	_register_baguette_weapons()
	_add_baguette_to_tiers_pool()
	if _characters.empty():
		_rebuild_characters()
	else:
		_add_baguette_to_starting_weapons()


func init_unlocked_pool() -> void:
	.init_unlocked_pool()
	_add_baguette_to_tiers_pool()


func _rebuild_weapons() -> void:
	._rebuild_weapons()
	for mod_weapon in _mod_weapons:
		if not _weapons.has(mod_weapon):
			_weapons.push_back(mod_weapon)


func _rebuild_characters() -> void:
	._rebuild_characters()
	_add_baguette_to_starting_weapons()


func _register_baguette_weapons() -> void:
	var icon_tex := _load_png_texture(BAGUETTE_ICON_PATH)
	var sprite_tex := _load_png_texture(BAGUETTE_SPRITE_PATH)
	if sprite_tex != null:
		set_meta("bread11_baguette_sprite", sprite_tex)

	_baguette_weapons.clear()
	var prev_tier_weapon: WeaponData = null

	for tier_num in [1, 2, 3, 4]:
		var data_path := "%s%d/baguette_%d_data.tres" % [BAGUETTE_BASE_DIR, tier_num, tier_num]
		var weapon = load(data_path)
		if weapon == null:
			ModLoaderLog.error("Failed to load " + data_path, BAGUETTE_MOD_ID)
			continue

		weapon._generate_hashes()
		if icon_tex != null:
			weapon.icon = icon_tex
		if prev_tier_weapon != null:
			weapon.previous_upgrade = prev_tier_weapon
		prev_tier_weapon = weapon

		_baguette_weapons.push_back(weapon)
		if not _mod_weapons.has(weapon):
			_mod_weapons.push_back(weapon)

	invalidate_weapons_cache()
	ModLoaderLog.info("Registered Baguette tiers: " + str(_baguette_weapons.size()), BAGUETTE_MOD_ID)


func _add_baguette_to_tiers_pool() -> void:
	if _baguette_weapons.empty():
		return

	var base_weapon: WeaponData = _baguette_weapons[0]
	var weapon_hash: int = base_weapon.get_weapon_id_hash()
	if base_weapon.unlocked_by_default and not ProgressData.weapons_unlocked.has(weapon_hash):
		ProgressData.weapons_unlocked.push_back(weapon_hash)

	for weapon in _baguette_weapons:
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


func _add_baguette_to_starting_weapons() -> void:
	if _baguette_weapons.empty():
		return
	var tier1_baguette: WeaponData = _baguette_weapons[0]
	for ch in _characters:
		var matches_id: bool = ch.my_id in BAGUETTE_STARTING_CHARACTER_IDS
		var has_similar_weapon := false
		if not matches_id:
			for sw in ch.starting_weapons:
				if sw.weapon_id in ["weapon_pruner", "weapon_plank"]:
					has_similar_weapon = true
					break
		if (matches_id or has_similar_weapon) and not ch.starting_weapons.has(tier1_baguette):
			ch.starting_weapons.push_back(tier1_baguette)


func _load_png_texture(path: String) -> ImageTexture:
	var file := File.new()
	if file.open(path, File.READ) != OK:
		ModLoaderLog.error("Failed to open PNG: " + path, BAGUETTE_MOD_ID)
		return null
	var buf := file.get_buffer(file.get_len())
	file.close()
	var img := Image.new()
	if img.load_png_from_buffer(buf) != OK:
		ModLoaderLog.error("Failed to parse PNG: " + path, BAGUETTE_MOD_ID)
		return null
	var tex := ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
