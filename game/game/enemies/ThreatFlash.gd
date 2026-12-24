extends Node3D
## A golden star on every enemy whose blow is about to reach the player, early
## enough to dodge or to parry it. Asks the enemies (blow_in), so it is always as
## honest as the parry itself. Three stars are made once and reused.
const SHADER := preload("res://game/enemies/threat_flash.gdshader")
const LEAD := 0.50 # Seconds before the blow. The parry window is the last 0.30.
const TIME := 0.42
const SLOTS := 3
const RANGE := 20.0

var flashes := 0 # For the tests.
var last_lead := INF
var player: Node3D
var _stars: Array[MeshInstance3D] = []
var _ages: Array[float] = []
var _hosts: Array = []
var _next := 0
var _known := {} # Enemy -> the blow it announced last, as seconds that were left.
var _warm := 3

func _ready() -> void:
	name = "ThreatFlash"
	top_level = true
	global_transform = Transform3D.IDENTITY
	var card := QuadMesh.new()
	card.size = Vector2(2.0, 2.0)
	for i in SLOTS:
		var star := MeshInstance3D.new()
		star.mesh = card
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.render_priority = 2
		star.material_override = material
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.visible = false
		add_child(star)
		_stars.append(star)
		_ages.append(INF)
		_hosts.append(null)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if not enemy.has_method("blow_in") or enemy.global_position.distance_squared_to(player.global_position) > RANGE * RANGE:
			continue
		var left: float = enemy.call("blow_in")
		if left == INF:
			_known.erase(enemy)
		elif left <= LEAD and left > 0.0 and left > float(_known.get(enemy, -1.0)) + 0.02:
			# Either the first sign of this blow or already the next one of the series.
			_show(enemy, left)
			_known[enemy] = left
		elif _known.has(enemy):
			_known[enemy] = left

func _show(enemy: Node3D, left: float) -> void:
	flashes += 1
	last_lead = left
	_hosts[_next] = enemy
	_ages[_next] = 0.0
	_stars[_next].global_position = _spot(enemy)
	(_stars[_next].material_override as ShaderMaterial).set_shader_parameter("size", 1.0 if enemy.get("bar_height") == null else 1.7)
	_next = (_next + 1) % SLOTS

func _spot(enemy: Node3D) -> Vector3:
	return enemy.call("glint_at") if enemy.has_method("glint_at") else enemy.global_position + Vector3.UP * 1.45

func _process(delta: float) -> void:
	if _warm > 0: # Seen once, very small, under the opening curtain.
		_warm -= 1
		var camera := get_viewport().get_camera_3d()
		_stars[0].visible = _warm > 0 and camera != null
		if _stars[0].visible:
			_stars[0].global_position = camera.global_position - camera.global_basis.z * 3.0
			(_stars[0].material_override as ShaderMaterial).set_shader_parameter("size", 0.02)
			(_stars[0].material_override as ShaderMaterial).set_shader_parameter("progress", 0.3)
		return
	for i in SLOTS:
		if _ages[i] == INF:
			continue
		_ages[i] += delta / Engine.time_scale
		if _ages[i] >= TIME or not is_instance_valid(_hosts[i]):
			_ages[i] = INF
			_stars[i].visible = false
			continue
		_stars[i].visible = true
		_stars[i].global_position = _spot(_hosts[i])
		(_stars[i].material_override as ShaderMaterial).set_shader_parameter("progress", _ages[i] / TIME)
