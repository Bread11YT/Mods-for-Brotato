from __future__ import annotations

import os
import struct
from collections import deque
from PIL import Image

REPO_ROOT = r"D:\DA\github\Mods for Brotato"
MOD_ROOT = os.path.join(REPO_ROOT, "SuperShotgun")
UNPACKED = os.path.join(MOD_ROOT, "mods-unpacked", "bread11-SuperShotgun")
WEAP_DIR = os.path.join(UNPACKED, "weapons", "super_shotgun")
PCK_PATH = r"D:\SteamLibrary\steamapps\common\Brotato\Brotato.pck"


def list_pck_paths(pck_path: str) -> list[str]:
    paths: list[str] = []
    with open(pck_path, "rb") as f:
        if f.read(4) != b"GDPC":
            raise RuntimeError("Некорректный заголовок Brotato.pck")
        ver, _maj, _min, _pat = struct.unpack("<4I", f.read(16))
        if ver >= 2:
            f.seek(12 + 64, 1)
        else:
            f.seek(64, 1)
        count = struct.unpack("<I", f.read(4))[0]
        skip_after = 36 if ver >= 2 else 32
        for _ in range(count):
            plen = struct.unpack("<I", f.read(4))[0]
            raw = f.read(plen).rstrip(b"\x00").decode("utf-8", "ignore")
            f.seek(skip_after, 1)
            if not raw.startswith("res://"):
                raw = "res://" + raw.lstrip("/")
            paths.append(raw)
    return paths


def pick_first(paths: list[str], candidates: list[str], fallback: str) -> str:
    lower_map = {p.lower(): p for p in paths}
    for cand in candidates:
        c = cand.lower()
        if c in lower_map:
            return lower_map[c]
    for cand in candidates:
        key = cand.lower()
        for p in paths:
            if key in p.lower() and not p.endswith(".import") and not p.endswith(".stex"):
                return p
    return fallback


def pick_sounds(paths: list[str]) -> list[str]:
    wavs: list[str] = []
    for p in paths:
        clean = p[:-7] if p.endswith(".import") else p
        if clean.lower().endswith(".wav") and clean not in wavs:
            wavs.append(clean)

    for kw in ["double_barrel", "shotgun", "shredder", "revolver", "smg"]:
        matched = sorted([w for w in wavs if kw in w.lower()])
        if matched:
            return matched[:4]

    return [
        "res://weapons/melee_sounds/whoosh_swish_high_fast_01.wav",
        "res://weapons/melee_sounds/whoosh_swish_high_fast_02.wav",
    ]


def resolve_vanilla_assets() -> dict:
    paths = list_pck_paths(PCK_PATH) if os.path.exists(PCK_PATH) else []
    gun_set = pick_first(
        paths,
        ["res://items/sets/gun/gun_set_data.tres", "gun_set_data.tres"],
        "res://items/sets/gun/gun_set_data.tres",
    )
    heavy_set = pick_first(
        paths,
        ["res://items/sets/heavy/heavy_set_data.tres", "heavy_set_data.tres"],
        "res://items/sets/heavy/heavy_set_data.tres",
    )
    base_scene = pick_first(
        paths,
        [
            "res://weapons/ranged/double_barrel_shotgun/double_barrel_shotgun.tscn",
            "res://weapons/ranged/shotgun/shotgun.tscn",
            "res://weapons/ranged/smg/smg.tscn",
            "double_barrel_shotgun.tscn",
            "shotgun.tscn",
        ],
        "res://weapons/ranged/double_barrel_shotgun/double_barrel_shotgun.tscn",
    )
    proj_scene = pick_first(
        paths,
        [
            "res://projectiles/player_projectile.tscn",
            "res://projectiles/player_bullet.tscn",
            "player_projectile.tscn",
        ],
        "res://projectiles/player_projectile.tscn",
    )
    sounds = pick_sounds(paths)

    print("=== Resolved Brotato.pck paths ===")
    print("gun_set:    ", gun_set)
    print("heavy_set:  ", heavy_set)
    print("base_scene: ", base_scene)
    print("proj_scene: ", proj_scene)
    print("sounds:     ", sounds)
    return {
        "gun_set": gun_set,
        "heavy_set": heavy_set,
        "base_scene": base_scene,
        "proj_scene": proj_scene,
        "sounds": sounds,
    }


def strip_white_bg_if_opaque(img: Image.Image) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    if any(c[3] < 20 for c in corners):
        return rgba

    def is_bg(r: int, g: int, b: int, a: int) -> bool:
        return a > 0 and r > 235 and g > 235 and b > 235

    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()
    for sx, sy in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        if is_bg(*px[sx, sy]):
            visited[sy * w + sx] = 1
            q.append((sx, sy))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx] and is_bg(*px[nx, ny]):
                    visited[idx] = 1
                    q.append((nx, ny))
    return rgba


def fit_sprite(src_path: str, dst_path: str, size: tuple[int, int], pad: int) -> None:
    im = strip_white_bg_if_opaque(Image.open(src_path))
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    tw, th = size
    inner_w, inner_h = tw - pad * 2, th - pad * 2
    scale = min(inner_w / im.width, inner_h / im.height)
    nw = max(1, int(round(im.width * scale)))
    nh = max(1, int(round(im.height * scale)))
    resized = im.resize((nw, nh), Image.LANCZOS)
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    canvas.paste(resized, ((tw - nw) // 2, (th - nh) // 2), resized)
    canvas.save(dst_path, "PNG")
    print(f"Saved sprite: {dst_path} ({tw}x{th})")


def find_raw(stem: str) -> str | None:
    for ext in [".png", ".jpg", ".jpeg", ".webp"]:
        p = os.path.join(MOD_ROOT, stem + ext)
        if os.path.exists(p):
            return p
    return None


def process_images() -> None:
    os.makedirs(WEAP_DIR, exist_ok=True)
    prev_raw = find_raw("preview_raw")
    if prev_raw:
        im = Image.open(prev_raw).convert("RGBA").resize((512, 512), Image.LANCZOS)
        out_prev = os.path.join(MOD_ROOT, "preview.png")
        im.save(out_prev, "PNG")
        print(f"Saved preview: {out_prev} (512x512)")
    else:
        print("WARN: preview_raw.(png|jpg) не найден в", MOD_ROOT)

    spr_raw = find_raw("super_shotgun_raw")
    if spr_raw:
        fit_sprite(spr_raw, os.path.join(WEAP_DIR, "super_shotgun.png"), (136, 68), pad=3)
    else:
        print("WARN: super_shotgun_raw.(png|jpg) не найден в", MOD_ROOT)

    ico_raw = find_raw("super_shotgun_icon_raw")
    if ico_raw:
        fit_sprite(ico_raw, os.path.join(WEAP_DIR, "super_shotgun_icon.png"), (96, 96), pad=4)
    else:
        print("WARN: super_shotgun_icon_raw.(png|jpg) не найден в", MOD_ROOT)


def write_text(path: str, content: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(content.lstrip("\n"))


def generate_mod_files(assets: dict) -> None:
    # 1. build.ps1
    write_text(
        os.path.join(MOD_ROOT, "build.ps1"),
        r'''
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = $PSScriptRoot
$outZip = Join-Path $root "bread11-SuperShotgun.zip"

if (Test-Path $outZip) { Remove-Item $outZip -Force }

$zip = [System.IO.Compression.ZipFile]::Open($outZip, [System.IO.Compression.ZipArchiveMode]::Create)
$baseLen = $root.Length + 1
Get-ChildItem (Join-Path $root "mods-unpacked") -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($baseLen).Replace('\', '/')
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $rel, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
}
$zip.Dispose()

Write-Host "Built: $outZip"
''',
    )

    # 2. manifest.json
    write_text(
        os.path.join(UNPACKED, "manifest.json"),
        r'''
{
  "name": "SuperShotgun",
  "namespace": "bread11",
  "version_number": "1.0.0",
  "description": "Добавляет двустволку «Супердробовик» с Мясным крюком из DOOM Eternal (Тир 1–4, классы: Огнестрельное и Тяжёлое): выпускает раскалённую цепь, подтягивает персонажа к врагу с краткой неуязвимостью, наносит сокрушительный залп картечью в упор с отскоком назад и выбивает осколки брони при убийстве зацепленной цели. / Adds the DOOM Eternal inspired Super Shotgun with Meat Hook (Tier 1–4, Gun + Heavy): fires a flaming chain to pull you to enemies with brief invulnerability for a point-blank buckshot blast with a recoil hop, and spawns Armor Shards on hooked kills.",
  "website_url": "",
  "dependencies": [],
  "extra": {
    "godot": {
      "authors": [
        "bread11"
      ],
      "compatible_game_version": [
        "1.2.X.X"
      ],
      "compatible_mod_loader_version": [
        "6.3.0"
      ],
      "optional_dependencies": [],
      "load_before": [],
      "tags": [
        "Weapons",
        "New Mechanics"
      ],
      "description_rich": "Adds the Super Shotgun ranged weapon (Tier 1–4, Gun + Heavy) with an underbarrel flaming Meat Hook grapple, point-blank blast, recoil hop, and Armor Shard kill rewards."
    }
  }
}
''',
    )

    # 3. mod_main.gd
    write_text(
        os.path.join(UNPACKED, "mod_main.gd"),
        r'''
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
''',
    )

    # 4. extensions/singletons/item_service.gd
    write_text(
        os.path.join(UNPACKED, "extensions", "singletons", "item_service.gd"),
        r'''
extends "res://singletons/item_service.gd"

const SSG_MOD_ID = "bread11-SuperShotgun"
const SSG_BASE_DIR = "res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/"
const SSG_ICON_PATH = SSG_BASE_DIR + "super_shotgun_icon.png"
const SSG_SPRITE_PATH = SSG_BASE_DIR + "super_shotgun.png"

const SSG_STARTING_CHARACTER_IDS = [
	"character_well_rounded",
	"character_ranger",
	"character_soldier",
	"character_chunky",
	"character_generalist",
	"character_multitasker",
	"character_one_armed",
	"character_renegade",
]

var _ssg_weapons: Array = []


func _ready() -> void:
	._ready()
	_register_ssg_weapons()
	_add_ssg_to_tiers_pool()
	if _characters.empty():
		_rebuild_characters()
	else:
		_add_ssg_to_starting_weapons()


func init_unlocked_pool() -> void:
	.init_unlocked_pool()
	_add_ssg_to_tiers_pool()


func _rebuild_weapons() -> void:
	._rebuild_weapons()
	for mod_weapon in _mod_weapons:
		if not _weapons.has(mod_weapon):
			_weapons.push_back(mod_weapon)


func _rebuild_characters() -> void:
	._rebuild_characters()
	_add_ssg_to_starting_weapons()


func _register_ssg_weapons() -> void:
	var icon_tex: ImageTexture = _load_ssg_png_texture(SSG_ICON_PATH)
	var sprite_tex: ImageTexture = _load_ssg_png_texture(SSG_SPRITE_PATH)
	if sprite_tex != null:
		set_meta("bread11_ssg_sprite", sprite_tex)

	_ssg_weapons.clear()
	var prev_tier_weapon: WeaponData = null

	for raw_tier in [1, 2, 3, 4]:
		var tier_num: int = int(raw_tier)
		var data_path: String = "%s%d/super_shotgun_%d_data.tres" % [SSG_BASE_DIR, tier_num, tier_num]
		var weapon = load(data_path)
		if weapon == null:
			ModLoaderLog.error("Failed to load " + data_path, SSG_MOD_ID)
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

		_ssg_weapons.push_back(weapon)
		if not _mod_weapons.has(weapon):
			_mod_weapons.push_back(weapon)

	invalidate_weapons_cache()
	ModLoaderLog.info("Registered Super Shotgun tiers: " + str(_ssg_weapons.size()), SSG_MOD_ID)


func _add_ssg_to_tiers_pool() -> void:
	if _ssg_weapons.empty():
		return

	var base_weapon: WeaponData = _ssg_weapons[0]
	var weapon_hash: int = base_weapon.get_weapon_id_hash()
	if base_weapon.unlocked_by_default and not ProgressData.weapons_unlocked.has(weapon_hash):
		ProgressData.weapons_unlocked.push_back(weapon_hash)

	for weapon in _ssg_weapons:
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


func _add_ssg_to_starting_weapons() -> void:
	if _ssg_weapons.empty():
		return
	var tier1_ssg: WeaponData = _ssg_weapons[0]
	for ch in _characters:
		var matches_id: bool = ch.my_id in SSG_STARTING_CHARACTER_IDS
		var has_similar_weapon: bool = false
		if not matches_id:
			for sw in ch.starting_weapons:
				if sw.weapon_id in ["weapon_double_barrel_shotgun", "weapon_shredder", "weapon_smg", "weapon_revolver"]:
					has_similar_weapon = true
					break
		if (matches_id or has_similar_weapon) and not ch.starting_weapons.has(tier1_ssg):
			ch.starting_weapons.push_back(tier1_ssg)


func _load_ssg_png_texture(path: String) -> ImageTexture:
	var file: File = File.new()
	if file.open(path, File.READ) != OK:
		ModLoaderLog.error("Failed to open PNG: " + path, SSG_MOD_ID)
		return null
	var buf: PoolByteArray = file.get_buffer(file.get_len())
	file.close()
	var img: Image = Image.new()
	if img.load_png_from_buffer(buf) != OK:
		ModLoaderLog.error("Failed to parse PNG: " + path, SSG_MOD_ID)
		return null
	var tex: ImageTexture = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
''',
    )

    # 5. Translations
    write_text(
        os.path.join(UNPACKED, "translations", "super_shotgun.en.tres"),
        r'''
[gd_resource type="Translation" format=2]

[resource]
locale = "en"
messages = PoolStringArray(
	"WEAPON_SUPER_SHOTGUN", "Super Shotgun",
	"EFFECT_SUPER_SHOTGUN_HOOK", "Fires a flaming Meat Hook to pull you to enemies with brief invulnerability for a point-blank blast and recoil hop. Slaying hooked enemies spawns Armor Shards (brief shield & -50% hook cooldown)"
)
''',
    )
    write_text(
        os.path.join(UNPACKED, "translations", "super_shotgun.ru.tres"),
        r'''
[gd_resource type="Translation" format=2]

[resource]
locale = "ru"
messages = PoolStringArray(
	"WEAPON_SUPER_SHOTGUN", "Супердробовик",
	"EFFECT_SUPER_SHOTGUN_HOOK", "Выпускает раскалённый Мясной крюк и подтягивает к врагу с краткой неуязвимостью для залпа в упор и отскока назад. Убийство зацепленной цели даёт осколки брони (краткий щит и -50% перезарядки крюка)"
)
''',
    )

    # 6. Hook description effect
    write_text(
        os.path.join(WEAP_DIR, "super_shotgun_hook_effect.tres"),
        r'''
[gd_resource type="Resource" load_steps=2 format=2]

[ext_resource path="res://effects/weapons/null_effect.gd" type="Script" id=1]

[resource]
script = ExtResource( 1 )
key = ""
text_key = "EFFECT_SUPER_SHOTGUN_HOOK"
value = 0
custom_key = ""
storage_method = 0
effect_sign = 3
custom_args = [  ]
''',
    )

    # 7. Scene super_shotgun.tscn
    write_text(
        os.path.join(WEAP_DIR, "super_shotgun.tscn"),
        f'''
[gd_scene load_steps=3 format=2]

[ext_resource path="{assets["base_scene"]}" type="PackedScene" id=1]
[ext_resource path="res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/super_shotgun_weapon.gd" type="Script" id=2]

[node name="SuperShotgun" instance=ExtResource( 1 )]
script = ExtResource( 2 )
''',
    )

    # 8. Weapon script super_shotgun_weapon.gd
    write_text(
        os.path.join(WEAP_DIR, "super_shotgun_weapon.gd"),
        r'''
extends "res://weapons/ranged/ranged_weapon.gd"

const SSG_SPRITE_PATH = "res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/super_shotgun.png"
const SSG_STATE_META = "bread11_ssg_state"
const HOOK_MIN_DIST = 125.0
const STOP_DISTANCE = 84.0
const BACKHOP_DIST = 56.0
const BACKHOP_DURATION = 0.09
const SHARD_WATCH_MS = 2500
const SHARD_SHIELD_MS = 380

var _HookVfxScript = preload("res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/super_shotgun_vfx.gd")
var _waiting_for_hook_blast: bool = false


func _enter_tree() -> void:
	var tex: Texture = _get_ssg_texture()
	if tex != null and has_node("Sprite"):
		$Sprite.texture = tex


func _ready() -> void:
	var tex: Texture = _get_ssg_texture()
	if tex != null:
		if has_node("Sprite"):
			$Sprite.texture = tex
			if $Sprite.has_node("Muzzle"):
				$Sprite/Muzzle.position = Vector2(60.0, -4.0)
		_original_sprite = tex
		update_sprite(tex)


func _exit_tree() -> void:
	_waiting_for_hook_blast = false
	var player: Node2D = _get_player_node()
	if player != null and player.has_meta(SSG_STATE_META):
		var state: Dictionary = player.get_meta(SSG_STATE_META)
		if int(state.get("owner_id", 0)) == get_instance_id():
			state["phase"] = "idle"
		_clear_ssg_invulnerability(player, state)


func update_sprite(new_sprite: Texture) -> void:
	if new_sprite == null or new_sprite.resource_path.begins_with("res://weapons/") or new_sprite.resource_path.ends_with("icon.png"):
		var tex: Texture = _get_ssg_texture()
		if tex != null:
			.update_sprite(tex)
			return
	.update_sprite(new_sprite)


func shoot() -> void:
	if _waiting_for_hook_blast:
		return

	var player: Node2D = _get_player_node()
	if player == null or player.get("dead") == true:
		.shoot()
		return

	var state: Dictionary = _get_or_create_ssg_state(player)
	var now_ms: int = OS.get_ticks_msec()
	var phase: String = str(state.get("phase", "idle"))

	if phase == "idle" and now_ms >= int(state.get("hook_cd_until_ms", 0)):
		var started: bool = _try_launch_meathook(player, state, now_ms)
		if started:
			_waiting_for_hook_blast = true
			return

	.shoot()


func _physics_process(delta: float) -> void:
	var player: Node2D = _get_player_node()
	if player == null:
		return
	if player.get("dead") == true:
		_waiting_for_hook_blast = false
		if player.has_meta(SSG_STATE_META):
			var dead_state: Dictionary = player.get_meta(SSG_STATE_META)
			dead_state["phase"] = "idle"
			dead_state["applied_invuln"] = false
			dead_state["shard_target"] = null
		return
	if not player.has_meta(SSG_STATE_META):
		return

	var state: Dictionary = player.get_meta(SSG_STATE_META)
	var now_ms: int = OS.get_ticks_msec()

	# 1) Active hook / backhop motion owned by this shotgun instance
	if int(state.get("owner_id", 0)) == get_instance_id():
		var phase: String = str(state.get("phase", "idle"))
		if phase == "reeling":
			state["elapsed"] = float(state.get("elapsed", 0.0)) + delta
			var dur: float = max(float(state.get("duration", 0.16)), 0.01)
			var t: float = clamp(float(state["elapsed"]) / dur, 0.0, 1.0)
			var eased: float = 1.0 - (1.0 - t) * (1.0 - t)

			var target_ref = state.get("target_ref", null)
			if is_instance_valid(target_ref) and target_ref is Node2D and target_ref.get("dead") != true:
				var live_pos: Vector2 = Utils.get_target_position(target_ref as Node2D, player.global_position)
				var s_pos_live: Vector2 = state["start_pos"]
				var diff_live: Vector2 = live_pos - s_pos_live
				var dist_live: float = diff_live.length()
				if dist_live > STOP_DISTANCE:
					var dir_live: Vector2 = diff_live / dist_live
					state["end_pos"] = _clamp_to_arena(live_pos - dir_live * STOP_DISTANCE, player)
					state["hook_dir"] = dir_live

			var s_pos: Vector2 = state["start_pos"]
			var e_pos: Vector2 = state["end_pos"]
			var next_pos: Vector2 = s_pos.linear_interpolate(e_pos, eased)
			player.global_position = _clamp_to_arena(next_pos, player)

			if t >= 1.0:
				_trigger_point_blank_blast(player, state, now_ms)

		elif phase == "backhop":
			state["elapsed"] = float(state.get("elapsed", 0.0)) + delta
			var b_dur: float = max(float(state.get("duration", BACKHOP_DURATION)), 0.01)
			var bt: float = clamp(float(state["elapsed"]) / b_dur, 0.0, 1.0)
			var b_eased: float = 1.0 - (1.0 - bt) * (1.0 - bt)
			var bs_pos: Vector2 = state["start_pos"]
			var be_pos: Vector2 = state["end_pos"]
			var b_next: Vector2 = bs_pos.linear_interpolate(be_pos, b_eased)
			player.global_position = _clamp_to_arena(b_next, player)
			if bt >= 1.0:
				state["phase"] = "idle"

	# 2) Track hooked target death for DOOM Armor Shards reward
	if int(state.get("shard_owner_id", 0)) == get_instance_id():
		var watched = state.get("shard_target", null)
		if watched != null:
			var watch_until: int = int(state.get("shard_until_ms", 0))
			if now_ms > watch_until:
				state["shard_target"] = null
			elif not is_instance_valid(watched) or watched.get("dead") == true:
				var death_pos: Vector2 = state["shard_last_pos"]
				state["shard_target"] = null
				_grant_armor_shards(player, state, death_pos, now_ms)
			elif watched is Node2D:
				state["shard_last_pos"] = (watched as Node2D).global_position

	# 3) Safely release temporary invulnerability
	if bool(state.get("applied_invuln", false)) and str(state.get("phase", "idle")) == "idle":
		if now_ms >= int(state.get("invuln_until_ms", 0)):
			_clear_ssg_invulnerability(player, state)


func _try_launch_meathook(player: Node2D, state: Dictionary, now_ms: int) -> bool:
	var start_pos: Vector2 = player.global_position
	var target_node: Node2D = _extract_current_target()
	if target_node == null:
		return false

	var target_pos: Vector2 = Utils.get_target_position(target_node, start_pos)
	var to_target: Vector2 = target_pos - start_pos
	var dist: float = to_target.length()
	if dist < HOOK_MIN_DIST:
		return false

	var dir: Vector2 = to_target / dist
	var pull_dist: float = max(dist - STOP_DISTANCE, 24.0)
	var end_pos: Vector2 = _clamp_to_arena(start_pos + dir * pull_dist, player)
	var actual_dist: float = start_pos.distance_to(end_pos)
	if actual_dist < 20.0:
		return false

	var hook_dur: float = clamp(actual_dist / 1500.0, 0.11, 0.21)
	var pellets: int = int(current_stats.nb_projectiles)
	var cd_ms: int = int(clamp(3050 - pellets * 175, 1650, 2600))

	state["phase"] = "reeling"
	state["owner_id"] = get_instance_id()
	state["target_ref"] = target_node
	state["start_pos"] = start_pos
	state["end_pos"] = end_pos
	state["hook_dir"] = dir
	state["elapsed"] = 0.0
	state["duration"] = hook_dur
	state["hook_cd_until_ms"] = now_ms + cd_ms
	state["invuln_until_ms"] = now_ms + int((hook_dur + BACKHOP_DURATION) * 1000.0) + 140
	state["applied_invuln"] = true

	state["shard_owner_id"] = get_instance_id()
	state["shard_target"] = target_node
	state["shard_last_pos"] = target_pos
	state["shard_until_ms"] = now_ms + SHARD_WATCH_MS

	player.invulnerable = true

	var vfx_parent: Node = player.get_parent()
	if is_instance_valid(vfx_parent) and _HookVfxScript != null:
		var vfx: Node2D = _HookVfxScript.new()
		vfx_parent.add_child(vfx)
		vfx.setup_hook(player, target_node, target_pos, hook_dur)

	return true


func _trigger_point_blank_blast(player: Node2D, state: Dictionary, now_ms: int) -> void:
	_waiting_for_hook_blast = false

	var aim_dir: Vector2 = state.get("hook_dir", Vector2.RIGHT)
	var target_ref = state.get("target_ref", null)
	if is_instance_valid(target_ref) and target_ref is Node2D and target_ref.get("dead") != true:
		var to_t: Vector2 = (target_ref as Node2D).global_position - global_position
		if to_t.length_squared() > 4.0:
			aim_dir = to_t.normalized()
			rotation = aim_dir.angle()

	# Point-blank buckshot blast with tighter spread
	var saved_spread: float = float(current_stats.projectile_spread)
	current_stats.projectile_spread = saved_spread * 0.72
	.shoot()
	current_stats.projectile_spread = saved_spread

	# Fiery muzzle cone flash
	var vfx_parent: Node = player.get_parent()
	if is_instance_valid(vfx_parent) and _HookVfxScript != null:
		var blast_vfx: Node2D = _HookVfxScript.new()
		vfx_parent.add_child(blast_vfx)
		blast_vfx.setup_blast(player.global_position + aim_dir * 26.0, aim_dir)

	# Short recoil backhop to clear danger
	var cur_pos: Vector2 = player.global_position
	var hop_end: Vector2 = _clamp_to_arena(cur_pos - aim_dir * BACKHOP_DIST, player)
	var next_invuln: int = now_ms + int(BACKHOP_DURATION * 1000.0) + 150
	state["phase"] = "backhop"
	state["start_pos"] = cur_pos
	state["end_pos"] = hop_end
	state["elapsed"] = 0.0
	state["duration"] = BACKHOP_DURATION
	state["invuln_until_ms"] = int(max(int(state.get("invuln_until_ms", 0)), next_invuln))


func _grant_armor_shards(player: Node2D, state: Dictionary, death_pos: Vector2, now_ms: int) -> void:
	# Halve remaining Meat Hook cooldown
	var cd_until: int = int(state.get("hook_cd_until_ms", 0))
	if cd_until > now_ms:
		var rem: int = cd_until - now_ms
		state["hook_cd_until_ms"] = now_ms + int(rem * 0.5)

	# Grant brief Armor Shield i-frames
	var shield_until: int = now_ms + SHARD_SHIELD_MS
	state["invuln_until_ms"] = int(max(int(state.get("invuln_until_ms", 0)), shield_until))
	state["applied_invuln"] = true
	player.invulnerable = true

	var vfx_parent: Node = player.get_parent()
	if is_instance_valid(vfx_parent) and _HookVfxScript != null:
		var vfx: Node2D = _HookVfxScript.new()
		vfx_parent.add_child(vfx)
		vfx.setup_shards(player, death_pos)


func _extract_current_target() -> Node2D:
	if typeof(_current_target) == TYPE_ARRAY:
		if _current_target.size() > 0 and is_instance_valid(_current_target[0]):
			var cand = _current_target[0]
			if cand is Node2D and cand.get("dead") != true:
				return cand as Node2D
	elif typeof(_current_target) == TYPE_OBJECT and is_instance_valid(_current_target):
		var cand_obj = _current_target
		if cand_obj is Node2D and cand_obj.get("dead") != true:
			return cand_obj as Node2D
	return null


func _get_or_create_ssg_state(player: Node) -> Dictionary:
	if player.has_meta(SSG_STATE_META):
		return player.get_meta(SSG_STATE_META)
	var state: Dictionary = {
		"phase": "idle",
		"owner_id": 0,
		"target_ref": null,
		"start_pos": Vector2.ZERO,
		"end_pos": Vector2.ZERO,
		"hook_dir": Vector2.RIGHT,
		"elapsed": 0.0,
		"duration": 0.16,
		"hook_cd_until_ms": 0,
		"invuln_until_ms": 0,
		"applied_invuln": false,
		"shard_owner_id": 0,
		"shard_target": null,
		"shard_last_pos": Vector2.ZERO,
		"shard_until_ms": 0,
	}
	player.set_meta(SSG_STATE_META, state)
	return state


func _clear_ssg_invulnerability(player: Node, state: Dictionary) -> void:
	if not bool(state.get("applied_invuln", false)):
		return
	var inv_timer = player.get_node_or_null("InvincibilityTimer")
	if inv_timer == null or inv_timer.is_stopped():
		player.invulnerable = false
	state["applied_invuln"] = false


func _get_player_node() -> Node2D:
	if is_instance_valid(_parent) and _parent.get("current_weapons") != null:
		return _parent as Node2D
	var node: Node = get_parent()
	while node != null:
		if node.get("current_weapons") != null:
			return node as Node2D
		node = node.get_parent()
	return null


func _clamp_to_arena(pos: Vector2, player: Node) -> Vector2:
	var rect: Rect2 = Rect2(Vector2(-800.0, -500.0), Vector2(1600.0, 1000.0))
	if is_instance_valid(ZoneService) and ZoneService.has_method("get_current_zone_rect"):
		rect = ZoneService.get_current_zone_rect()
	elif player != null and player.get("zone_min_pos") != null and player.get("zone_max_pos") != null:
		var min_p: Vector2 = player.zone_min_pos
		var max_p: Vector2 = player.zone_max_pos
		if max_p.x > min_p.x and max_p.y > min_p.y:
			rect = Rect2(min_p, max_p - min_p)

	var margin: float = 48.0
	if rect.size.x > margin * 2.0 and rect.size.y > margin * 2.0:
		var cx: float = clamp(pos.x, rect.position.x + margin, rect.position.x + rect.size.x - margin)
		var cy: float = clamp(pos.y, rect.position.y + margin, rect.position.y + rect.size.y - margin)
		return Vector2(cx, cy)
	return pos


func _get_ssg_texture() -> Texture:
	var tex: Texture = null
	if is_instance_valid(ItemService) and ItemService.has_meta("bread11_ssg_sprite"):
		tex = ItemService.get_meta("bread11_ssg_sprite")
	if tex == null:
		tex = _load_png_texture(SSG_SPRITE_PATH)
		if tex != null and is_instance_valid(ItemService):
			ItemService.set_meta("bread11_ssg_sprite", tex)
	return tex


func _load_png_texture(path: String) -> ImageTexture:
	var file: File = File.new()
	if file.open(path, File.READ) != OK:
		return null
	var buf: PoolByteArray = file.get_buffer(file.get_len())
	file.close()
	var img: Image = Image.new()
	if img.load_png_from_buffer(buf) != OK:
		return null
	var tex: ImageTexture = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex
''',
    )

    # 9. VFX script super_shotgun_vfx.gd
    write_text(
        os.path.join(WEAP_DIR, "super_shotgun_vfx.gd"),
        r'''
extends Node2D

var mode: String = "hook"
var player_ref: Node2D = null
var target_ref: Node2D = null
var last_player_pos: Vector2 = Vector2.ZERO
var anchor_pos: Vector2 = Vector2.ZERO
var aim_dir: Vector2 = Vector2.RIGHT

var elapsed: float = 0.0
var chain_duration: float = 0.18
var total_duration: float = 0.36

var embers: Array = []
var shards: Array = []
var _ember_timer: float = 0.0


func setup_hook(p_player: Node2D, p_target: Node2D, p_anchor_pos: Vector2, p_hook_dur: float) -> void:
	mode = "hook"
	player_ref = p_player
	target_ref = p_target
	last_player_pos = p_player.global_position if is_instance_valid(p_player) else p_anchor_pos
	anchor_pos = p_anchor_pos
	var d: Vector2 = anchor_pos - last_player_pos
	aim_dir = d.normalized() if d.length_squared() > 1.0 else Vector2.RIGHT
	chain_duration = max(p_hook_dur + 0.04, 0.15)
	total_duration = chain_duration + 0.22
	z_index = 3
	for _i in range(6):
		_spawn_ember(anchor_pos)


func setup_blast(p_origin: Vector2, p_dir: Vector2) -> void:
	mode = "blast"
	anchor_pos = p_origin
	aim_dir = p_dir.normalized() if p_dir.length_squared() > 0.01 else Vector2.RIGHT
	total_duration = 0.16
	z_index = 4
	for _i in range(8):
		var spread: float = rand_range(-0.42, 0.42)
		var vdir: Vector2 = aim_dir.rotated(spread)
		embers.push_back({
			"pos": p_origin + vdir * rand_range(4.0, 14.0),
			"vel": vdir * rand_range(160.0, 320.0),
			"radius": rand_range(3.0, 5.5),
			"age": 0.0,
			"max_age": 0.15,
		})


func setup_shards(p_player: Node2D, p_death_pos: Vector2) -> void:
	mode = "shards"
	player_ref = p_player
	last_player_pos = p_player.global_position if is_instance_valid(p_player) else p_death_pos
	anchor_pos = p_death_pos
	total_duration = 0.44
	z_index = 5
	for i in range(6):
		var ang: float = (TAU * float(i) / 6.0) + rand_range(-0.3, 0.3)
		var out_vec: Vector2 = Vector2(cos(ang), sin(ang)) * rand_range(34.0, 58.0)
		shards.push_back({
			"start": p_death_pos,
			"mid": p_death_pos + out_vec,
			"rot": rand_range(0.0, TAU),
			"size": rand_range(5.5, 8.5),
		})


func _spawn_ember(pos: Vector2) -> void:
	embers.push_back({
		"pos": pos + Vector2(rand_range(-8.0, 8.0), rand_range(-8.0, 8.0)),
		"vel": Vector2(rand_range(-95.0, 95.0), rand_range(-95.0, 95.0)),
		"radius": rand_range(2.6, 5.0),
		"age": 0.0,
		"max_age": 0.24,
	})


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= total_duration:
		queue_free()
		return

	if is_instance_valid(player_ref):
		last_player_pos = player_ref.global_position
	if mode == "hook" and is_instance_valid(target_ref) and target_ref.get("dead") != true:
		anchor_pos = target_ref.global_position

	if mode == "hook" and elapsed < chain_duration:
		_ember_timer += delta
		if _ember_timer >= 0.024:
			_ember_timer = 0.0
			var frac: float = rand_range(0.15, 0.95)
			var pt: Vector2 = last_player_pos.linear_interpolate(anchor_pos, frac)
			_spawn_ember(pt)

	for i in range(embers.size() - 1, -1, -1):
		var emb: Dictionary = embers[i]
		emb["age"] = float(emb["age"]) + delta
		emb["pos"] = emb["pos"] + emb["vel"] * delta
		if float(emb["age"]) >= float(emb["max_age"]):
			embers.remove(i)

	update()


func _draw() -> void:
	if mode == "hook":
		_draw_hook()
	elif mode == "blast":
		_draw_blast()
	elif mode == "shards":
		_draw_shards()


func _draw_hook() -> void:
	# Flaming embers
	for raw_e in embers:
		var emb: Dictionary = raw_e
		var et: float = clamp(float(emb["age"]) / float(emb["max_age"]), 0.0, 1.0)
		var ea: float = 1.0 - et
		var p: Vector2 = emb["pos"]
		var r: float = float(emb["radius"]) * (1.0 - et * 0.45)
		draw_circle(p, r + 1.4, Color(0.0, 0.0, 0.0, ea * 0.7))
		draw_circle(p, r, Color(1.0, 0.46, 0.08, ea))
		draw_circle(p, r * 0.5, Color(1.0, 0.9, 0.42, ea))

	if elapsed >= chain_duration:
		return

	var c_alpha: float = 1.0
	if elapsed > chain_duration * 0.72:
		c_alpha = clamp(1.0 - (elapsed - chain_duration * 0.72) / (chain_duration * 0.28), 0.0, 1.0)

	var diff: Vector2 = anchor_pos - last_player_pos
	var dist: float = diff.length()
	var dir: Vector2 = (diff / dist) if dist > 1.0 else aim_dir
	var perp: Vector2 = Vector2(-dir.y, dir.x)

	# Glowing chain core + dark outline
	draw_line(last_player_pos, anchor_pos, Color(0.0, 0.0, 0.0, c_alpha * 0.92), 7.4, true)
	draw_line(last_player_pos, anchor_pos, Color(1.0, 0.42, 0.06, c_alpha * 0.85), 4.4, true)
	draw_line(last_player_pos, anchor_pos, Color(1.0, 0.86, 0.36, c_alpha), 2.0, true)

	# Forged chain link nodules along the line
	var step: float = 15.0
	var count: int = int(dist / step)
	for i in range(1, count):
		var link_p: Vector2 = last_player_pos + dir * (float(i) * step)
		var offset_w: float = 3.2 if (i % 2 == 0) else 2.2
		var p1: Vector2 = link_p - dir * 3.0 + perp * offset_w
		var p2: Vector2 = link_p + dir * 3.0 - perp * offset_w
		draw_line(p1, p2, Color(0.08, 0.08, 0.09, c_alpha), 2.6, true)

	# Jagged Meat Hook blade at target
	var tip: Vector2 = anchor_pos + dir * 10.0
	var barb_l: Vector2 = anchor_pos - dir * 9.0 + perp * 11.0
	var barb_r: Vector2 = anchor_pos - dir * 9.0 - perp * 11.0
	var inner_l: Vector2 = anchor_pos - dir * 5.0 + perp * 6.5
	var inner_r: Vector2 = anchor_pos - dir * 5.0 - perp * 6.5
	draw_colored_polygon(PoolVector2Array([tip + dir * 2.5, barb_l, anchor_pos - dir * 4.0, barb_r]), Color(0.0, 0.0, 0.0, c_alpha))
	draw_colored_polygon(PoolVector2Array([tip, inner_l, anchor_pos - dir * 2.5, inner_r]), Color(0.86, 0.90, 0.94, c_alpha))
	draw_circle(anchor_pos, 4.2, Color(1.0, 0.55, 0.12, c_alpha))


func _draw_blast() -> void:
	var t: float = clamp(elapsed / total_duration, 0.0, 1.0)
	var a: float = 1.0 - t
	var perp: Vector2 = Vector2(-aim_dir.y, aim_dir.x)
	var length: float = 48.0 + t * 24.0
	var width: float = 26.0 + t * 14.0

	var cone_outer: PoolVector2Array = PoolVector2Array([
		anchor_pos - aim_dir * 4.0,
		anchor_pos + aim_dir * length + perp * width,
		anchor_pos + aim_dir * (length * 1.15),
		anchor_pos + aim_dir * length - perp * width,
	])
	var cone_inner: PoolVector2Array = PoolVector2Array([
		anchor_pos,
		anchor_pos + aim_dir * (length * 0.72) + perp * (width * 0.52),
		anchor_pos + aim_dir * (length * 0.85),
		anchor_pos + aim_dir * (length * 0.72) - perp * (width * 0.52),
	])
	draw_colored_polygon(cone_outer, Color(1.0, 0.42, 0.06, a * 0.78))
	draw_colored_polygon(cone_inner, Color(1.0, 0.92, 0.48, a * 0.92))

	for raw_e in embers:
		var emb: Dictionary = raw_e
		var p: Vector2 = emb["pos"]
		var r: float = float(emb["radius"]) * a
		draw_circle(p, r + 1.2, Color(0.0, 0.0, 0.0, a * 0.7))
		draw_circle(p, r, Color(1.0, 0.75, 0.22, a))


func _draw_shards() -> void:
	var fly_dur: float = 0.28
	if elapsed <= fly_dur:
		var t: float = clamp(elapsed / fly_dur, 0.0, 1.0)
		for raw_s in shards:
			var sh: Dictionary = raw_s
			var p0: Vector2 = sh["start"]
			var pm: Vector2 = sh["mid"]
			var p2: Vector2 = last_player_pos
			var u: float = 1.0 - t
			var pos: Vector2 = p0 * (u * u) + pm * (2.0 * u * t) + p2 * (t * t)
			var sz: float = float(sh["size"])
			var rot: float = float(sh["rot"]) + elapsed * 9.0
			var f_vec: Vector2 = Vector2(cos(rot), sin(rot))
			var s_vec: Vector2 = Vector2(-f_vec.y, f_vec.x)
			var poly_out: PoolVector2Array = PoolVector2Array([
				pos + f_vec * (sz + 1.8),
				pos + s_vec * (sz * 0.7 + 1.5),
				pos - f_vec * (sz * 0.8 + 1.5),
				pos - s_vec * (sz * 0.65 + 1.5),
			])
			var poly_in: PoolVector2Array = PoolVector2Array([
				pos + f_vec * sz,
				pos + s_vec * (sz * 0.62),
				pos - f_vec * (sz * 0.72),
				pos - s_vec * (sz * 0.58),
			])
			draw_colored_polygon(poly_out, Color(0.0, 0.0, 0.0, 0.95))
			draw_colored_polygon(poly_in, Color(0.24, 0.92, 0.38, 0.98))

	# Green Armor Shield pulse ring on player arrival
	if elapsed >= fly_dur * 0.75:
		var rt: float = clamp((elapsed - fly_dur * 0.75) / (total_duration - fly_dur * 0.75), 0.0, 1.0)
		var ra: float = (1.0 - rt) * 0.92
		var radius: float = 24.0 + rt * 22.0
		draw_arc(last_player_pos, radius, 0.0, TAU, 28, Color(0.0, 0.0, 0.0, ra * 0.7), 6.5, true)
		draw_arc(last_player_pos, radius, 0.0, TAU, 28, Color(0.26, 0.95, 0.42, ra), 3.4, true)
''',
    )

    # 10. Tier 1..4 resources
    tiers = [
        {"t": 1, "tier_idx": 0, "val": 20, "armor": 1, "cd": 78, "dmg": 5, "pellets": 5, "spread": 0.32, "pierce": 1, "p_red": 0.35, "kb": 12, "crit": 0.15, "cdmg": 2.0, "range": 340, "scale": 0.7},
        {"t": 2, "tier_idx": 1, "val": 42, "armor": 2, "cd": 72, "dmg": 7, "pellets": 6, "spread": 0.30, "pierce": 1, "p_red": 0.30, "kb": 14, "crit": 0.20, "cdmg": 2.0, "range": 365, "scale": 0.8},
        {"t": 3, "tier_idx": 2, "val": 78, "armor": 3, "cd": 66, "dmg": 10, "pellets": 7, "spread": 0.28, "pierce": 2, "p_red": 0.25, "kb": 16, "crit": 0.25, "cdmg": 2.25, "range": 390, "scale": 0.9},
        {"t": 4, "tier_idx": 3, "val": 145, "armor": 4, "cd": 58, "dmg": 14, "pellets": 8, "spread": 0.26, "pierce": 2, "p_red": 0.20, "kb": 18, "crit": 0.30, "cdmg": 2.5, "range": 420, "scale": 1.0},
    ]

    sound_ext_lines = "\n".join(
        f'[ext_resource path="{snd}" type="AudioStream" id={idx + 2}]'
        for idx, snd in enumerate(assets["sounds"])
    )
    proj_ext_id = len(assets["sounds"]) + 2
    sound_refs = ", ".join(f"ExtResource( {idx + 2} )" for idx in range(len(assets["sounds"])))

    for cfg in tiers:
        t = cfg["t"]
        tdir = os.path.join(WEAP_DIR, str(t))

        # Armor passive effect
        write_text(
            os.path.join(tdir, f"super_shotgun_{t}_armor.tres"),
            f'''
[gd_resource type="Resource" load_steps=2 format=2]

[ext_resource path="res://items/global/effect.gd" type="Script" id=1]

[resource]
script = ExtResource( 1 )
key = "stat_armor"
text_key = ""
value = {cfg["armor"]}
custom_key = ""
storage_method = 0
effect_sign = 3
custom_args = [  ]
''',
        )

        # Stats
        write_text(
            os.path.join(tdir, f"super_shotgun_{t}_stats.tres"),
            f'''
[gd_resource type="Resource" load_steps={proj_ext_id + 1} format=2]

[ext_resource path="res://weapons/weapon_stats/ranged_weapon_stats.gd" type="Script" id=1]
{sound_ext_lines}
[ext_resource path="{assets["proj_scene"]}" type="PackedScene" id={proj_ext_id}]

[resource]
script = ExtResource( 1 )
cooldown = {cfg["cd"]}
damage = {cfg["dmg"]}
accuracy = 1.0
crit_chance = {cfg["crit"]}
crit_damage = {cfg["cdmg"]}
min_range = 0
max_range = {cfg["range"]}
knockback = {cfg["kb"]}
knockback_piercing = 0.0
can_have_positive_knockback = true
can_have_negative_knockback = false
effect_scale = 1.0
scaling_stats = [ [ "stat_ranged_damage", {cfg["scale"]} ] ]
lifesteal = 0.0
shooting_sounds = [ {sound_refs} ]
sound_db_mod = -10
is_healing = false
recoil = 34
recoil_duration = 0.12
additional_cooldown_every_x_shots = -1
additional_cooldown_multiplier = -1.0
speed_percent_modifier = 0
can_shoot_without_target = false
nb_projectiles = {cfg["pellets"]}
projectile_spread = {cfg["spread"]}
piercing = {cfg["pierce"]}
piercing_dmg_reduction = {cfg["p_red"]}
bounce = 0
bounce_dmg_reduction = 0.0
can_bounce = false
projectile_speed = 1650
increase_projectile_speed_with_range = false
projectile_scene = ExtResource( {proj_ext_id} )
''',
        )

        # WeaponData
        if t < 4:
            write_text(
                os.path.join(tdir, f"super_shotgun_{t}_data.tres"),
                f'''
[gd_resource type="Resource" load_steps=9 format=2]

[ext_resource path="res://items/global/weapon_data.gd" type="Script" id=1]
[ext_resource path="res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/super_shotgun.tscn" type="PackedScene" id=2]
[ext_resource path="res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/{t}/super_shotgun_{t}_stats.tres" type="Resource" id=3]
[ext_resource path="res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/{t + 1}/super_shotgun_{t + 1}_data.tres" type="Resource" id=4]
[ext_resource path="{assets["gun_set"]}" type="Resource" id=5]
[ext_resource path="{assets["heavy_set"]}" type="Resource" id=6]
[ext_resource path="res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/{t}/super_shotgun_{t}_armor.tres" type="Resource" id=7]
[ext_resource path="res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/super_shotgun_hook_effect.tres" type="Resource" id=8]

[resource]
script = ExtResource( 1 )
my_id = "weapon_super_shotgun_{t}"
unlocked_by_default = true
can_be_looted = true
name = "WEAPON_SUPER_SHOTGUN"
tier = {cfg["tier_idx"]}
value = {cfg["val"]}
effects = [ ExtResource( 7 ), ExtResource( 8 ) ]
tracking_text = ""
is_lockable = true
unlock_codex_descr_after_get_it = 1
is_cursed = false
curse_factor = 0.0
is_meca = false
is_mutant = false
weapon_id = "weapon_super_shotgun"
type = 1
sets = [ ExtResource( 5 ), ExtResource( 6 ) ]
scene = ExtResource( 2 )
stats = ExtResource( 3 )
upgrades_into = ExtResource( 4 )
''',
            )
        else:
            write_text(
                os.path.join(tdir, f"super_shotgun_{t}_data.tres"),
                f'''
[gd_resource type="Resource" load_steps=8 format=2]

[ext_resource path="res://items/global/weapon_data.gd" type="Script" id=1]
[ext_resource path="res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/super_shotgun.tscn" type="PackedScene" id=2]
[ext_resource path="res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/{t}/super_shotgun_{t}_stats.tres" type="Resource" id=3]
[ext_resource path="{assets["gun_set"]}" type="Resource" id=4]
[ext_resource path="{assets["heavy_set"]}" type="Resource" id=5]
[ext_resource path="res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/{t}/super_shotgun_{t}_armor.tres" type="Resource" id=6]
[ext_resource path="res://mods-unpacked/bread11-SuperShotgun/weapons/super_shotgun/super_shotgun_hook_effect.tres" type="Resource" id=7]

[resource]
script = ExtResource( 1 )
my_id = "weapon_super_shotgun_{t}"
unlocked_by_default = true
can_be_looted = true
name = "WEAPON_SUPER_SHOTGUN"
tier = {cfg["tier_idx"]}
value = {cfg["val"]}
effects = [ ExtResource( 6 ), ExtResource( 7 ) ]
tracking_text = ""
is_lockable = true
unlock_codex_descr_after_get_it = 1
is_cursed = false
curse_factor = 0.0
is_meca = false
is_mutant = false
weapon_id = "weapon_super_shotgun"
type = 1
sets = [ ExtResource( 4 ), ExtResource( 5 ) ]
scene = ExtResource( 2 )
stats = ExtResource( 3 )
''',
            )

    # 11. Mod README.md
    write_text(
        os.path.join(MOD_ROOT, "README.md"),
        r'''
# SuperShotgun (`bread11-SuperShotgun`)

Мод для **Brotato** (v1.2+, Mod Loader 6.3.0), добавляющий двустволку **«Супердробовик»** с подствольным **Мясным крюком** в духе *DOOM Eternal*.

## Особенности / Features
* **Тип и классы:** Дальний бой, Тир 1–4 (`Огнестрельное / Gun` + `Тяжёлое / Heavy`).
* **Пассивный бонус:** `+1 / +2 / +3 / +4` Брони по тирам.
* **Мясной крюк (Meat Hook):** при готовности крюка выпускает раскалённую цепь, подтягивает персонажа к врагу с краткой неуязвимостью, наносит сфокусированный залп картечью в упор и выполняет короткий отскок назад. Перезарядка крюка общая для игрока (чтобы билд из 6 стволов не дёргал управление без остановки).
* **Осколки брони (Armor Shards):** убийство зацепленной крюком цели в течение 2.5 с выбивает зелёные осколки брони — они дают краткий щит неуязвимости и сокращают оставшуюся перезарядку Мясного крюка на 50%.
* **Локализация:** Русский (`ru`) и Английский (`en`).

## Характеристики по тирам

| Параметр | Тир I | Тир II | Тир III | Тир IV |
| :--- | :---: | :---: | :---: | :---: |
| Урон × дробины | 5 × 5 | 7 × 6 | 10 × 7 | 14 × 8 |
| Скейлинг (Дальний урон) | 70% | 80% | 90% | 100% |
| Крит | ×2.0 (15%) | ×2.0 (20%) | ×2.25 (25%) | ×2.5 (30%) |
| Пробитие / Отталкивание | 1 / 12 | 1 / 14 | 2 / 16 | 2 / 18 |
| Дальность | 340 | 365 | 390 | 420 |
| Пассивная Броня | +1 | +2 | +3 | +4 |

## Сборка
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
```

Готовый архив `bread11-SuperShotgun.zip` копируется в `Brotato/mods/`.
''',
    )

    # 11b. .gitignore
    write_text(
        os.path.join(MOD_ROOT, ".gitignore"),
        r'''
# Windows / IDE
Thumbs.db
Desktop.ini
.DS_Store
.vscode/
.idea/
''',
    )

    # 12. Update root README.md table cleanly if not yet listed
    root_readme = os.path.join(REPO_ROOT, "README.md")
    if os.path.exists(root_readme):
        with open(root_readme, "r", encoding="utf-8") as f:
            txt = f.read()
        if "bread11-SuperShotgun" not in txt:
            row = '| <img src="./SuperShotgun/preview.png" width="64" alt="SuperShotgun" /> | **Super Shotgun / Супердробовик** | [SuperShotgun](./SuperShotgun) | Двустволка Тир 1–4 с Мясным крюком из DOOM Eternal (Огнестрельное + Тяжёлое): подтягивание на раскалённой цепи с неуязвимостью, залп в упор, отскок и осколки брони / Tier 1–4 ranged weapon (Gun + Heavy) with Meat Hook | — |'
            marker = "## Сборка любого мода"
            if marker in txt:
                txt = txt.replace(marker, row + "\n\n" + marker, 1)
            else:
                txt = txt.rstrip() + "\n" + row + "\n"
            with open(root_readme, "w", encoding="utf-8", newline="\n") as f:
                f.write(txt)
            print("Updated root README.md")


if __name__ == "__main__":
    assets = resolve_vanilla_assets()
    process_images()
    generate_mod_files(assets)
    print("Done generating bread11-SuperShotgun!")
