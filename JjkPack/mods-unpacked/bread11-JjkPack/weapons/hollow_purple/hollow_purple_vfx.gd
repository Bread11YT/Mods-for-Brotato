extends Node2D

var origin: Vector2 = Vector2.ZERO
var aim_dir: Vector2 = Vector2.RIGHT
var elapsed: float = 0.0
var total_duration: float = 0.24


func setup(p_origin: Vector2, p_dir: Vector2) -> void:
	origin = p_origin
	aim_dir = p_dir.normalized() if p_dir.length_squared() > 0.01 else Vector2.RIGHT
	z_index = 4


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= total_duration:
		queue_free()
		return
	update()


func _draw() -> void:
	var t: float = clamp(elapsed / total_duration, 0.0, 1.0)
	var perp: Vector2 = Vector2(-aim_dir.y, aim_dir.x)

	if t < 0.45:
		var merge_t: float = t / 0.45
		var sep: float = 22.0 * (1.0 - merge_t)
		var r: float = 9.0 + 4.0 * merge_t
		var blue_p: Vector2 = origin + perp * sep
		var red_p: Vector2 = origin - perp * sep
		draw_circle(blue_p, r + 1.5, Color(0.0, 0.0, 0.0, 0.75))
		draw_circle(blue_p, r, Color(0.22, 0.62, 1.0, 0.92))
		draw_circle(red_p, r + 1.5, Color(0.0, 0.0, 0.0, 0.75))
		draw_circle(red_p, r, Color(0.96, 0.24, 0.28, 0.92))
	else:
		var bt: float = (t - 0.45) / 0.55
		var a: float = 1.0 - bt
		var rad: float = 18.0 + bt * 34.0
		draw_arc(origin, rad, 0.0, TAU, 28, Color(0.0, 0.0, 0.0, a * 0.75), 7.0, true)
		draw_arc(origin, rad, 0.0, TAU, 28, Color(0.72, 0.28, 1.0, a * 0.95), 4.0, true)
		draw_circle(origin, max(12.0 * a, 1.0), Color(0.95, 0.85, 1.0, a * 0.85))
