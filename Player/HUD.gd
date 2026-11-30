extends CanvasLayer
class_name PlayerHUD


@export_node_path("Node3D") var weapon_path := NodePath("../Head/Camera/Weapon")

@onready var ammo_label: Label = $Root/AmmoPanel/Margin/VBox/AmmoLabel
@onready var reload_label: Label = $Root/AmmoPanel/Margin/VBox/ReloadLabel
@onready var crosshair: Control = $Root/Crosshair
@onready var hitmarker: Control = $Root/Crosshair/Hitmarker

var _hit_timer := 0.0
var _spread := 0.0
var _ticks: Array[ColorRect] = []
var _tick_rest_positions: Array[Vector2] = []


func _ready() -> void:
	hitmarker.visible = false
	reload_label.visible = false

	for child in crosshair.get_children():
		if child is ColorRect and child.name != &"CenterDot":
			_ticks.append(child)
			_tick_rest_positions.append(child.position)

	var weapon := get_node_or_null(weapon_path) as Weapon
	if weapon != null:
		weapon.ammo_changed.connect(_on_ammo_changed)
		weapon.reload_started.connect(_on_reload_started)
		weapon.reload_finished.connect(_on_reload_finished)
		weapon.weapon_fired.connect(_on_weapon_fired)
		weapon.target_hit.connect(_on_target_hit)
		_on_ammo_changed(weapon.current_ammo, weapon.max_ammo)


func _process(delta: float) -> void:
	if _hit_timer > 0.0:
		_hit_timer = maxf(0.0, _hit_timer - delta)
		if _hit_timer == 0.0:
			hitmarker.visible = false

	if _spread > 0.0:
		_spread = lerpf(_spread, 0.0, clampf(14.0 * delta, 0.0, 1.0))
		if _spread < 0.05:
			_spread = 0.0
		_apply_crosshair_spread()


func _on_ammo_changed(current_ammo: int, max_ammo: int) -> void:
	ammo_label.text = "%d / %d" % [current_ammo, max_ammo]
	if current_ammo == 0:
		ammo_label.modulate = Color(1.0, 0.3, 0.3, 1.0)
	elif current_ammo <= maxi(1, int(max_ammo * 0.25)):
		ammo_label.modulate = Color(1.0, 0.78, 0.25, 1.0)
	else:
		ammo_label.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _on_reload_started(_duration: float) -> void:
	reload_label.visible = true


func _on_reload_finished() -> void:
	reload_label.visible = false


func _on_weapon_fired() -> void:
	_spread = 8.0
	_apply_crosshair_spread()


func _on_target_hit() -> void:
	hitmarker.visible = true
	_hit_timer = 0.12


func _apply_crosshair_spread() -> void:
	for i in _ticks.size():
		var tick := _ticks[i]
		var rest := _tick_rest_positions[i]
		var dir := Vector2.ZERO
		match tick.name:
			&"Top":
				dir = Vector2(0.0, -1.0)
			&"Bottom":
				dir = Vector2(0.0, 1.0)
			&"Left":
				dir = Vector2(-1.0, 0.0)
			&"Right":
				dir = Vector2(1.0, 0.0)
		tick.position = rest + dir * _spread
