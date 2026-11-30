extends StaticBody3D
class_name TargetDummy


@export var max_health := 100.0
@export var respawn_time := 3.0

@onready var pivot: Node3D = $Pivot
@onready var torso: MeshInstance3D = $Pivot/Torso
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var health_label: Label3D = $HealthLabel

var health: float
var _is_down := false
var _base_color := Color(0.85, 0.25, 0.2, 1.0)
var _torso_mat: StandardMaterial3D
var _rock_tween: Tween
var _flash_tween: Tween


func _ready() -> void:
	health = max_health
	var existing_mat := torso.get_surface_override_material(0) as StandardMaterial3D
	if existing_mat != null:
		_torso_mat = existing_mat.duplicate() as StandardMaterial3D
	else:
		_torso_mat = StandardMaterial3D.new()
	_base_color = _torso_mat.albedo_color
	torso.set_surface_override_material(0, _torso_mat)
	_update_label()


func take_damage(amount: float, _hit_position: Vector3 = Vector3.ZERO, _hit_normal: Vector3 = Vector3.UP) -> void:
	if _is_down:
		return

	health = maxf(0.0, health - amount)
	_update_label()
	_flash_hit()

	if health <= 0.0:
		_knock_down()
	else:
		_rock_back()


func _flash_hit() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_torso_mat.albedo_color = Color(1.0, 0.95, 0.85, 1.0)
	_torso_mat.emission_enabled = true
	_torso_mat.emission = Color(1.0, 0.4, 0.2, 1.0)
	_torso_mat.emission_energy_multiplier = 1.5

	_flash_tween = create_tween()
	_flash_tween.tween_property(_torso_mat, "albedo_color", _base_color, 0.14)
	_flash_tween.parallel().tween_property(_torso_mat, "emission_energy_multiplier", 0.0, 0.14)


func _rock_back() -> void:
	if _rock_tween != null and _rock_tween.is_valid():
		_rock_tween.kill()
	_rock_tween = create_tween()
	_rock_tween.tween_property(pivot, "rotation:x", deg_to_rad(-20.0), 0.06).set_ease(Tween.EASE_OUT)
	_rock_tween.tween_property(pivot, "rotation:x", 0.0, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)


func _knock_down() -> void:
	_is_down = true
	collision_shape.set_deferred("disabled", true)
	health_label.text = "DOWN"
	health_label.modulate = Color(1.0, 0.35, 0.35, 1.0)

	if _rock_tween != null and _rock_tween.is_valid():
		_rock_tween.kill()
	_rock_tween = create_tween()
	_rock_tween.tween_property(pivot, "rotation:x", deg_to_rad(-88.0), 0.25).set_ease(Tween.EASE_IN)
	_rock_tween.tween_interval(respawn_time)
	_rock_tween.tween_callback(_respawn)


func _respawn() -> void:
	health = max_health
	_is_down = false
	collision_shape.set_deferred("disabled", false)
	_update_label()

	var stand_tween := create_tween()
	stand_tween.tween_property(pivot, "rotation:x", 0.0, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _update_label() -> void:
	health_label.text = "%d / %d" % [ceili(health), ceili(max_health)]
	var ratio := health / maxf(1.0, max_health)
	if ratio > 0.5:
		health_label.modulate = Color(0.4, 1.0, 0.5, 1.0)
	elif ratio > 0.25:
		health_label.modulate = Color(1.0, 0.8, 0.25, 1.0)
	else:
		health_label.modulate = Color(1.0, 0.35, 0.3, 1.0)
