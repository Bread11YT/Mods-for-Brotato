extends "res://singletons/item_service.gd"

const HP_MOD_ID = "bread11-HollowPurple"
const HP_BASE_DIR = "res://mods-unpacked/bread11-HollowPurple/weapons/hollow_purple/"
const HP_ICON_PATH = HP_BASE_DIR + "hollow_purple_icon.png"
const HP_SPRITE_PATH = HP_BASE_DIR + "hollow_purple.png"
const HP_PROJ_SPRITE_PATH = HP_BASE_DIR + "hollow_purple_projectile.png"

const HP_STARTING_CHARACTER_IDS = [
	"character_gojo",
	"character_well_rounded",
	"character_mage",
	"character_ghost",
	"character_apprentice",
	"character_generalist",
	"character_multitasker",
	"character_one_armed",
]

var _hp_weapons: Array = []


func _ready() -> void:
	._ready()
	_register_hp_weapons()
	_add_hp_to_tiers_pool()
	if _characters.empty():
		_rebuild_characters()
	else:
		_add_hp_to_starting_weapons()


func init_unlocked_pool() -> void:
	.init_unlocked_pool()
	_add_hp_to_tiers_pool()


func _rebuild_weapons() -> void:
	._rebuild_weapons()
	for mod_weapon in _mod_weapons:
		if not _weapons.has(mod_weapon):
			_weapons.push_back(mod_weapon)


func _rebuild_characters() -> void:
	._rebuild_characters()
	_add_hp_to_starting_weapons()


func _register_hp_weapons() -> void:
	var icon_tex: ImageTexture = _load_hp_png(HP_ICON_PATH)
	var sprite_tex: ImageTexture = _load_hp_png(HP_SPRITE_PATH)
	if sprite_tex != null:
		set_meta("bread11_hp_sprite", sprite_tex)
	var proj_tex: ImageTexture = _load_hp_png(HP_PROJ_SPRITE_PATH)
	if proj_tex != null:
		set_meta("bread11_hp_proj_sprite", proj_tex)

	_hp_weapons.clear()
	var prev_tier_weapon: WeaponData = null

	for raw_tier in [1, 2, 3, 4]:
		var tier_num: int = int(raw_tier)
		var data_path: String = "%s%d/hollow_purple_%d_data.tres" % [HP_BASE_DIR, tier_num, tier_num]
		var weapon = load(data_path)
		if weapon == null:
			ModLoaderLog.error("Failed to load " + data_path, HP_MOD_ID)
			continue

		weapon._generate_hashes()
		for effect in weapon.effects:
			if effect != null and effect.has_method("_generate_hashes"):
				effect._generate_hashes()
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

		_hp_weapons.push_back(weapon)
		if not _mod_weapons.has(weapon):
			_mod_weapons.push_back(weapon)

	invalidate_weapons_cache()
	ModLoaderLog.info("Registered Hollow Purple tiers: " + str(_hp_weapons.size()), HP_MOD_ID)


func _add_hp_to_tiers_pool() -> void:
	if _hp_weapons.empty():
		return
	var base_weapon: WeaponData = _hp_weapons[0]
	var weapon_hash: int = base_weapon.get_weapon_id_hash()
	if base_weapon.unlocked_by_default and not ProgressData.weapons_unlocked.has(weapon_hash):
		ProgressData.weapons_unlocked.push_back(weapon_hash)

	for weapon in _hp_weapons:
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


func _add_hp_to_starting_weapons() -> void:
	if _hp_weapons.empty():
		return
	var tier1_hp: WeaponData = _hp_weapons[0]
	for ch in _characters:
		var matches_id: bool = ch.my_id in HP_STARTING_CHARACTER_IDS
		var has_similar_weapon: bool = false
		if not matches_id:
			for sw in ch.starting_weapons:
				if sw.weapon_id in ["weapon_wand", "weapon_ghost_scepter", "weapon_fireball", "weapon_taser"]:
					has_similar_weapon = true
					break
		if (matches_id or has_similar_weapon) and not ch.starting_weapons.has(tier1_hp):
			ch.starting_weapons.push_back(tier1_hp)


func _load_hp_png(path: String) -> ImageTexture:
	var file: File = File.new()
	if file.open(path, File.READ) != OK:
		ModLoaderLog.error("Failed to open PNG: " + path, HP_MOD_ID)
		return null
	var buf: PoolByteArray = file.get_buffer(file.get_len())
	file.close()
	var img: Image = Image.new()
	if img.load_png_from_buffer(buf) != OK:
		ModLoaderLog.error("Failed to parse PNG: " + path, HP_MOD_ID)
		return null
	var tex: ImageTexture = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
