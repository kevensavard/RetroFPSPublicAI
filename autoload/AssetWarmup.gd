extends Node

# Attempt to load external textures used by weapon models so they get imported and packaged
# This avoids preloading scenes at parse time while still warming the import cache

const POSSIBLE_TEXTURES := [
	"res://assets/RetroWeaponsPack/Guns/Pistol_01/textures/Pistol_01_Albedo.png",
	"res://assets/RetroWeaponsPack/Guns/Pistol_01/textures/Pistol_01_Normal.png",
	"res://assets/RetroWeaponsPack/Guns/Pistol_01/textures/Pistol_01_Metallic.png",
	"res://assets/RetroWeaponsPack/Guns/Shotgun_01/textures/Shotgun_01_Albedo.png",
	"res://assets/RetroWeaponsPack/Guns/Shotgun_01/textures/Shotgun_01_Normal.png",
	"res://assets/RetroWeaponsPack/Guns/Shotgun_01/textures/Shotgun_01_Metallic.png",
	"res://assets/RetroWeaponsPack/Guns/SMG_01/textures/SMG_01_Albedo.png",
	"res://assets/RetroWeaponsPack/Guns/SMG_01/textures/SMG_01_Normal.png",
	"res://assets/RetroWeaponsPack/Guns/SMG_01/textures/SMG_01_Metallic.png",
]

func _ready() -> void:
	for path in POSSIBLE_TEXTURES:
		if ResourceLoader.exists(path):
			var tex := load(path)
			if tex:
				print("[AssetWarmup] Loaded texture:", path)
			else:
				print("[AssetWarmup] Failed to load texture:", path)


