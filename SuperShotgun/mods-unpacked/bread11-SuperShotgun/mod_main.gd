extends Node

const MOD_ID = "bread11-SuperShotgun"


func _init() -> void:
	var mod_dir: String = ModLoaderMod.get_unpacked_dir().plus_file(MOD_ID)
	ModLoaderMod.install_script_extension(mod_dir.plus_file("extensions/singletons/item_service.gd"))
	for raw_locale in ["en", "ru"]:
		var locale: String = str(raw_locale)
		ModLoaderMod.add_translation(mod_dir.plus_file("translations/super_shotgun." + locale + ".tres"))


func _ready() -> void:
	ModLoaderLog.info("Ready", MOD_ID)
