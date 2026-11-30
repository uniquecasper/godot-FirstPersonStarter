extends Node3D
class_name Weapon


signal ammo_changed(current_ammo: int, max_ammo: int)
signal reload_started(duration: float)
signal reload_finished()
signal weapon_fired()
signal target_hit()

@export_group("Weapon Stats")
@export var damage := 25.0
@export var weapon_range := 100.0
@export var max_ammo := 12
@export var fire_rate := 0.16
@export var reload_time := 1.4
@export_flags_3d_physics var hit_mask := 1

@export_group("Sway & Recoil")
@export var sway_amount := 0.0025
@export var sway_rotation_amount := 0.003
@export var max_sway := 0.04
@export var sway_smooth := 12.0
@export var bob_frequency := 10.0
@export var bob_amplitude := 0.012
@export var recoil_kick_z := 0.08
@export var recoil_kick_rot := 0.12
@export var recoil_recovery := 14.0

@onready var model: Node3D = $Model
@onready var muzzle: Node3D = $Model/Muzzle
@onready var muzzle_flash: MeshInstance3D = $Model/Muzzle/MuzzleFlash
@onready var muzzle_light: OmniLight3D = $Model/Muzzle/MuzzleLight
@onready var camera: Camera3D = get_parent() as Camera3D

var current_ammo: int
var _is_reloading := false
var _fire_cooldown := 0.0
var _reload_timer := 0.0
var _flash_timer := 0.0
var _mouse_delta := Vector2.ZERO
var _bob_time := 0.0
var _recoil_offset := Vector3.ZERO
var _recoil_rot := Vector3.ZERO
var _rest_position := Vector3.ZERO
var _rest_rotation := Vector3.ZERO


func _ready() -> void:
	current_ammo = max_ammo
	_rest_position = model.position
	_rest_rotation = model.rotation
	muzzle_flash.visible = false
	muzzle_light.visible = false
	ammo_changed.emit(current_ammo, max_ammo)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_mouse_delta += event.relative


func _process(delta: float) -> void:
	_update_timers(delta)
	_handle_input()
	_update_viewmodel(delta)


func _update_timers(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer == 0.0:
			muzzle_flash.visible = false
			muzzle_light.visible = false

	if _is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()


func _handle_input() -> void:
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return

	if Input.is_action_just_pressed(&"reload"):
		start_reload()
		return

	if Input.is_action_just_pressed(&"shoot"):
		try_shoot()


func try_shoot() -> void:
	if _is_reloading or _fire_cooldown > 0.0:
		return

	if current_ammo <= 0:
		start_reload()
		return

	_shoot()


func _shoot() -> void:
	current_ammo -= 1
	_fire_cooldown = fire_rate
	ammo_changed.emit(current_ammo, max_ammo)
	weapon_fired.emit()

	# Muzzle flash
	muzzle_flash.visible = true
	muzzle_light.visible = true
	muzzle_flash.rotation.z = randf() * TAU
	_flash_timer = 0.05

	# Recoil kick
	_recoil_offset.z += recoil_kick_z
	_recoil_rot.x += recoil_kick_rot

	# Center-screen raycast
	if camera == null:
		return

	var origin: Vector3 = camera.global_position
	var direction: Vector3 = -camera.global_transform.basis.z
	var target: Vector3 = origin + direction * weapon_range

	var query := PhysicsRayQueryParameters3D.create(origin, target, hit_mask)
	var player_body := get_owner()
	if player_body is CollisionObject3D:
		query.exclude = [player_body.get_rid()]

	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		var hit_pos: Vector3 = result.position
		var hit_normal: Vector3 = result.normal
		var collider: Object = result.collider
		_spawn_impact_marker(hit_pos)
		if collider != null and collider.has_method(&"take_damage"):
			collider.take_damage(damage, hit_pos, hit_normal)
			target_hit.emit()

	if current_ammo == 0:
		start_reload()


func start_reload() -> void:
	if _is_reloading or current_ammo >= max_ammo:
		return
	_is_reloading = true
	_reload_timer = reload_time
	reload_started.emit(reload_time)


func _finish_reload() -> void:
	_is_reloading = false
	current_ammo = max_ammo
	ammo_changed.emit(current_ammo, max_ammo)
	reload_finished.emit()


func _update_viewmodel(delta: float) -> void:
	# Weapon sway opposite to mouse movement
	var sway_x := clampf(-_mouse_delta.x * sway_amount, -max_sway, max_sway)
	var sway_y := clampf(_mouse_delta.y * sway_amount, -max_sway, max_sway)
	var sway_rot_y := clampf(-_mouse_delta.x * sway_rotation_amount, -0.1, 0.1)
	var sway_rot_x := clampf(-_mouse_delta.y * sway_rotation_amount, -0.1, 0.1)
	_mouse_delta = _mouse_delta.lerp(Vector2.ZERO, clampf(sway_smooth * delta, 0.0, 1.0))

	# Movement bobbing
	var bob_offset := Vector3.ZERO
	var player_body := get_owner() as CharacterBody3D
	if player_body != null and player_body.is_on_floor():
		var horiz_speed := Vector2(player_body.velocity.x, player_body.velocity.z).length()
		if horiz_speed > 0.5:
			_bob_time += delta * bob_frequency * clampf(horiz_speed / 10.0, 0.5, 1.6)
			bob_offset.x = cos(_bob_time * 0.5) * bob_amplitude
			bob_offset.y = absf(sin(_bob_time)) * bob_amplitude
		else:
			_bob_time = 0.0

	# Recoil decay
	var rec_weight := clampf(recoil_recovery * delta, 0.0, 1.0)
	_recoil_offset = _recoil_offset.lerp(Vector3.ZERO, rec_weight)
	_recoil_rot = _recoil_rot.lerp(Vector3.ZERO, rec_weight)

	# Reload pose
	var reload_offset := Vector3(0.0, -0.14, 0.05) if _is_reloading else Vector3.ZERO
	var reload_rot := Vector3(-0.55, 0.25, 0.25) if _is_reloading else Vector3.ZERO

	var target_pos := _rest_position + Vector3(sway_x, sway_y, 0.0) + bob_offset + _recoil_offset + reload_offset
	var target_rot := _rest_rotation + Vector3(sway_rot_x, sway_rot_y, 0.0) + _recoil_rot + reload_rot

	var smooth_weight := clampf(sway_smooth * delta, 0.0, 1.0)
	model.position = model.position.lerp(target_pos, smooth_weight)
	model.rotation = model.rotation.lerp(target_rot, smooth_weight)


func _spawn_impact_marker(hit_pos: Vector3) -> void:
	var marker := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.045
	sphere.height = 0.09
	marker.mesh = sphere

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.75, 0.2, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.55, 0.1, 1.0)
	mat.emission_energy_multiplier = 2.0
	marker.material_override = mat

	get_tree().current_scene.add_child(marker)
	marker.global_position = hit_pos

	var tween := marker.create_tween()
	tween.tween_property(marker, "scale", Vector3.ZERO, 0.22)
	tween.tween_callback(marker.queue_free)
