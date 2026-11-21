extends Resource
## 静态配置；运行时弹药与计时不写入此资源。
@export var weapon_id: String = "ar08"
@export var display_name: String = "AR-08 / 突击步枪"
@export_enum("firearm", "held_prop") var equipment_kind: String = "firearm"
@export var can_fire: bool = true
@export var uses_energy: bool = false
@export_enum("rifle", "pistol", "one_handed") var grip_profile: String = "rifle"
@export var weapon_texture: Texture2D
## Optional three-times detail art in the same model coordinate system.
@export var detail_texture: Texture2D
## Pixel region on the weapon texture reserved for the energy indicator.
@export var energy_glow_region: Rect2i
## Transparent keeps the original indicator pixels in the ready state.
@export var energy_ready_color := Color.TRANSPARENT
@export_range(0.1, 2.0, 0.05) var visual_scale: float = 0.65
@export var texture_pivot: Vector2 = Vector2(8, 8)
@export var primary_grip: Vector2 = Vector2(6, 3)
@export var support_grip: Vector2 = Vector2(12, 0)
@export var muzzle_offset: Vector2 = Vector2(30, 0)
@export var magazine_size: int = 30
@export var starting_reserve: int = 120
@export var fire_rate: float = 8.0
@export var reload_duration: float = 1.4
@export var damage: float = 25.0
@export var projectile_speed: float = 900.0
@export_range(0.01, 10.0, 0.01) var projectile_lifetime: float = 1.8
@export var fire_sound: AudioStream
@export var hit_sound: AudioStream
@export var wall_hit_sound: AudioStream
@export_range(-60.0, 0.0, 0.5) var fire_volume_db: float = -15.0
@export_range(-60.0, 0.0, 0.5) var hit_volume_db: float = -18.0
@export_range(0.0, 4.0, 0.1) var recoil_pixels: float = 2.0
@export_range(1.0, 60.0, 1.0) var recoil_recovery: float = 28.0
