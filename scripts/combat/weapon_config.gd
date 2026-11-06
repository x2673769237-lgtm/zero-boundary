extends Resource
## 静态配置；运行时弹药与计时不写入此资源。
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
