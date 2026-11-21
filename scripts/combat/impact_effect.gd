extends Node2D
## 只播放短时像素火花与可选音效，不承担命中或伤害计算。
const DEPTH: Script = preload("res://scripts/visual/depth.gd")
const MAX_EFFECTS: int = 24
const VISUAL_DURATION: float = 0.12
const MAX_AUDIO_DURATION: float = 2.0
var elapsed: float = 0.0
var surface_normal: Vector2 = Vector2.LEFT
var actor_hit: bool = false
var audio: AudioStreamPlayer2D
var draw_offset: Vector2 = DEPTH.HAND_OFFSET

static func spawn(parent: Node, point: Vector2, normal: Vector2, hit_actor: bool, stream: AudioStream = null, volume_db: float = -18.0, render_offset: Vector2 = DEPTH.HAND_OFFSET) -> Node2D:
	if not is_instance_valid(parent) or not parent.is_inside_tree() or parent.is_queued_for_deletion():
		return null
	if parent.get_tree().get_nodes_in_group("combat_feedback").size() >= MAX_EFFECTS:
		return null
	var effect: Node2D = load("res://scripts/combat/impact_effect.gd").new()
	effect.top_level = true
	effect.position = point
	effect.draw_offset = render_offset
	effect.surface_normal = normal.normalized() if not normal.is_zero_approx() else Vector2.LEFT
	effect.actor_hit = hit_actor
	parent.add_child(effect)
	if stream != null:
		effect.audio = AudioStreamPlayer2D.new()
		effect.audio.name = "ImpactAudio"
		effect.audio.stream = stream
		effect.audio.volume_db = clampf(volume_db, -60.0, 0.0)
		effect.add_child(effect.audio)
		effect.audio.play()
	return effect

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("combat_feedback")
	DEPTH.apply(self, global_position.y)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= MAX_AUDIO_DURATION or (elapsed >= VISUAL_DURATION and (audio == null or not audio.playing)):
		queue_free()
		return
	modulate.a = clampf(1.0 - elapsed / VISUAL_DURATION, 0.0, 1.0)
	queue_redraw()

func _draw() -> void:
	draw_set_transform(draw_offset)
	var color: Color = Color("8ce9da") if actor_hit else Color("e7be7b")
	var travel: float = minf(elapsed / VISUAL_DURATION, 1.0)
	for i: int in range(4):
		var direction: Vector2 = surface_normal.rotated(-0.9 + float(i) * 0.6)
		var start: Vector2 = (direction * travel * 6.0).round()
		var end: Vector2 = start + (direction * (3.0 - travel * 2.0)).round()
		draw_line(start, end, color, 1.0)
	if elapsed < 0.05:
		draw_rect(Rect2(-1, -1, 2, 2), Color("fff1c6"))
