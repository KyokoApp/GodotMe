extends SceneTree

class TestTarget extends StaticBody3D:
	var hit_count := 0
	var damage_received := 0.0
	var received_source: Object
	var hit_point := Vector3.ZERO
	func receive_fireball_hit(damage: float, source: Object, point: Vector3, _direction: Vector3) -> void:
		hit_count += 1
		damage_received += damage
		received_source = source
		hit_point = point

## Load exactly the raw PCKs the installed launcher would mount, then confirm
## the actual game scene builds its camera and 3D tree meshes.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_fail("Missing directory containing packages")
		return
	var dir := String(args[0])
	for name in ["core", "characters", "enemies", "world", "ui", "audio"]:
		var path := dir.path_join("%s_100.pck" % name)
		if not ProjectSettings.load_resource_pack(path):
			_fail("Unable to mount " + path)
			return
	var scene := load("res://game/Main.tscn") as PackedScene
	if scene == null:
		_fail("Main scene did not load")
		return
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var cameras := root.find_children("CameraRig", "Node3D", true, false)
	if cameras.size() != 1:
		_fail("Expected one player camera")
		return
	for pattern in ["Tree3D_*", "Grass3D_*", "Rock3D_*", "Bush3D_*", "Cottage", "CottageWarmLight", "Nature3D"]:
		if not root.find_children(pattern, "", true, false).is_empty():
			_fail("Removed nature object is still present: " + pattern)
			return
	var players := root.find_children("Player", "CharacterBody3D", true, false)
	if players.size() != 1:
		_fail("Missing player")
		return
	var player = players[0]
	var maps := root.find_children("MiniMap", "Control", true, false)
	if maps.size() != 1 or maps[0].get("player") != player:
		_fail("Minimap is missing or not tracking player")
		return
	var map = maps[0]
	var mapped_center: Vector2 = map.world_to_map(Vector2.ZERO)
	var mapped_east: Vector2 = map.world_to_map(Vector2(20, 0))
	if mapped_east.x <= mapped_center.x or absf(mapped_east.y - mapped_center.y) > 0.01:
		_fail("Minimap does not map world positions correctly")
		return
	var visuals := player.find_children("TravellerModel", "Node3D", true, false)
	if visuals.is_empty() or visuals[0].find_children("*", "MeshInstance3D", true, false).is_empty():
		_fail("3D character did not load")
		return
	var animators := visuals[0].find_children("*", "AnimationPlayer", true, false)
	var skeletons := visuals[0].find_children("*", "Skeleton3D", true, false)
	if animators.is_empty() or skeletons.is_empty():
		_fail("Character rig/animator missing")
		return
	var animator := animators[0] as AnimationPlayer
	# Validate the requested humanoid map against the actual source rig.
	var bow_map_script = load("res://game/characters/BowBoneMap.gd")
	if bow_map_script == null:
		_fail("Bow target bone map missing from mounted pack")
		return
	var bow_target_map: BoneMap = bow_map_script.make_target_map()
	var source_bow_rig: Skeleton3D = skeletons[0]
	if bow_target_map.get_skeleton_bone_name("Hips") != &"pelvis" or bow_target_map.get_skeleton_bone_name("LeftHand") != &"hand_l" or not bow_map_script.missing_bones(source_bow_rig).is_empty():
		_fail("Bow humanoid map does not match mannequin rig: %s" % bow_map_script.missing_bones(source_bow_rig))
		return
	if not animator.has_animation("Idle_Loop") or not animator.has_animation("Jog_Fwd_Loop") or not animator.has_animation("Jump_Start") or not animator.has_animation("Jump_Land"):
		_fail("Missing locomotion clips; found %s" % str(animator.get_animation_list()))
		return
	# Allow spawn fall and landing transition to finish first.
	for i in range(35):
		await physics_frame
	if animator.current_animation != "Idle_Loop" or not animator.is_playing():
		_fail("Idle not playing; current=%s active=%s playing=%s" % [animator.current_animation, player.get("_active_animation"), animator.is_playing()])
		return
	# Send real multitouch events through the viewport, not only direct calls.
	var view_size := root.get_visible_rect().size
	var down := InputEventScreenTouch.new()
	down.index = 3
	down.position = Vector2(view_size.x * 0.2, view_size.y * 0.75)
	down.pressed = true
	root.push_input(down, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = down.position + Vector2(0, -50)
	drag.relative = Vector2(0, -50)
	root.push_input(drag, true)
	if player.move_input.y > -0.3:
		_fail("Touch joystick did not respond; viewport=%s pos=%s stick=%d input=%s processing=%s" % [view_size, down.position, player.stick_touch, player.move_input, player.is_processing_input()])
		return
	var up := InputEventScreenTouch.new()
	up.index = 3
	up.position = drag.position
	up.pressed = false
	root.push_input(up, true)
	if player.move_input.length() > 0.01:
		_fail("Touch joystick did not reset")
		return
	for i in range(10):
		await physics_frame
	var start: Vector3 = player.global_position
	player.set_move_input(Vector2(0, -1))
	for i in range(15):
		await physics_frame
	if animator.current_animation != "Jog_Fwd_Loop" or not animator.is_playing():
		_fail("Run not playing; current=%s active=%s playing=%s" % [animator.current_animation, player.get("_active_animation"), animator.is_playing()])
		return
	var skeleton := skeletons[0] as Skeleton3D
	var bones_before: Array[Quaternion] = []
	for bone in range(skeleton.get_bone_count()):
		bones_before.append(skeleton.get_bone_pose_rotation(bone))
	for i in range(15):
		await physics_frame
	var bone_changed := false
	for bone in range(skeleton.get_bone_count()):
		if absf(bones_before[bone].dot(skeleton.get_bone_pose_rotation(bone))) < 0.99999:
			bone_changed = true
			break
	if not bone_changed:
		_fail("Run clip plays but skeleton pose does not change")
		return
	if absf(animator.speed_scale - Vector2(player.velocity.x, player.velocity.z).length() / 5.9) > 0.05:
		_fail("Run cycle is not scaled to measured stride speed")
		return
	player.set_move_input(Vector2.ZERO)
	var stop_start := Vector2(player.velocity.x, player.velocity.z).length()
	for i in range(4):
		await physics_frame
	var stop_mid := Vector2(player.velocity.x, player.velocity.z).length()
	for i in range(11):
		await physics_frame
	var stop_end := Vector2(player.velocity.x, player.velocity.z).length()
	if stop_start < 4.0 or stop_mid >= stop_start or stop_mid < 1.5 or stop_end > 0.2:
		_fail("Stop is not a gradual ~0.2s deceleration: %s %s %s" % [stop_start, stop_mid, stop_end])
		return
	if player.global_position.distance_to(start) < 0.2:
		_fail("Player did not move")
		return
	# The avatar's local +Z is its facing direction; it must follow motion,
	# not point back towards the camera while moving forward.
	var visual := player.get_node("CharacterVisual") as Node3D
	var facing := visual.global_transform.basis.z.normalized()
	var travelled: Vector3 = (player.global_position - start).normalized()
	if facing.dot(travelled) < 0.8:
		_fail("Character is facing away from its movement direction")
		return
	# Artwork and hit targets share geometry at both standard and small sizes.
	for screen in [Vector2(1280, 720), Vector2(640, 360)]:
		var attack: Vector2 = player.attack_button_center(screen)
		var jump: Vector2 = player.jump_button_center(screen)
		var skill: Rect2 = player.skill_button_rect(screen)
		var scale: float = player.hud_scale(screen)
		if attack.distance_to(jump) <= 108.0 * scale or skill.has_point(attack) or not Rect2(Vector2.ZERO, screen).encloses(player.skill_menu_rect(screen)):
			_fail("HUD controls overlap or leave viewport at %s" % screen)
			return
	var before_jump: float = player.global_position.y
	var jump_tap := InputEventScreenTouch.new()
	jump_tap.index = 8
	jump_tap.position = player.jump_button_center(view_size)
	jump_tap.pressed = true
	root.push_input(jump_tap, true)
	for i in range(12):
		await physics_frame
	if player.global_position.y < before_jump + 0.05:
		_fail("Player did not jump")
		return
	if animator.current_animation not in ["Jump_Start", "Jump_Loop"]:
		_fail("Jump animation did not play; current=%s" % animator.current_animation)
		return
	for i in range(90):
		await physics_frame
	if animator.current_animation != "Idle_Loop":
		_fail("Character did not return to idle after landing; current=%s" % animator.current_animation)
		return
	# Idle must continue animating the upper body, rather than freezing.
	var spine := skeleton.find_bone("spine_02")
	var idle_pose := skeleton.get_bone_pose_rotation(spine)
	for i in range(45):
		await physics_frame
	if absf(idle_pose.dot(skeleton.get_bone_pose_rotation(spine))) > 0.9999999:
		_fail("Idle upper body is static")
		return
	# The touch overlay must fill the viewport, otherwise controls are invisible.
	var overlays := root.find_children("TouchOverlay", "Control", true, false)
	if overlays.size() != 1 or overlays[0].size.x < 400 or overlays[0].size.y < 300:
		_fail("Touch controls are missing or have zero size: %s" % (str(overlays[0].size) if not overlays.is_empty() else "missing"))
		return
	# The supplied library mannequin replaces all previous character meshes.
	if visuals[0].find_children("Mannequin", "MeshInstance3D", true, false).is_empty():
		_fail("Supplied mannequin did not load")
		return
	# Audio is raw PCM in the audio pack, not an editor-only import.
	var charge_audio := player.get_node_or_null("MagicChargeAudio") as AudioStreamPlayer
	var release_audio := player.get_node_or_null("MagicReleaseAudio") as AudioStreamPlayer
	if charge_audio == null or release_audio == null or charge_audio.stream == null or release_audio.stream == null:
		_fail("Magic audio streams missing from mounted packages")
		return
	# The cube is a separate spinning visual while the follow root stays stable.
	var pet = player.get_node_or_null("CubePet")
	if pet == null or not pet.get("ready_model"):
		_fail("Cube companion did not load")
		return
	if player.get_node_or_null("DragonPet") != null:
		_fail("Dragon companion should be replaced")
		return
	var pet_model: MeshInstance3D = pet.get("model")
	if pet_model == null or not pet_model.mesh is BoxMesh or (pet_model.mesh as BoxMesh).size.distance_to(Vector3.ONE * 0.18) > 0.001:
		_fail("Cube companion mesh or size incorrect")
		return
	var cube_material := pet_model.material_override as StandardMaterial3D
	var ink_outline := pet_model.get_node_or_null("ToonOutline") as MultiMeshInstance3D
	var ink_cracks := pet_model.get_node_or_null("CrackLines") as MeshInstance3D
	if cube_material == null or absf(cube_material.albedo_color.r - cube_material.albedo_color.b) > 0.05 or cube_material.diffuse_mode != BaseMaterial3D.DIFFUSE_TOON:
		_fail("Cube is not gray with toon shading")
		return
	if ink_outline == null or ink_outline.multimesh.instance_count != 12 or ink_cracks == null or ink_cracks.mesh == null:
		_fail("Cube toon outlines or crack mesh missing")
		return
	var starting_rotation := pet_model.quaternion
	for i in range(24):
		await physics_frame
	if absf(starting_rotation.dot(pet_model.quaternion)) > 0.999:
		_fail("Cube companion did not rotate")
		return
	# Pet tracks the player's visual yaw and shoulder, not the camera yaw.
	player.set_move_input(Vector2.RIGHT)
	for i in range(24):
		await physics_frame
	var pet_offset: Vector3 = pet.global_position - player.global_position
	var expected_offset: Vector3 = Basis(Vector3.UP, visual.rotation.y) * Vector3(0.48, 1.40, 0.15)
	if absf(angle_difference(visual.rotation.y, pet.rotation.y)) > 0.05:
		_fail("Cube did not follow the player's facing direction")
		return
	if pet_offset.distance_to(expected_offset) > 0.09:
		_fail("Cube did not follow the player's shoulder: %s" % pet_offset)
		return
	player.set_move_input(Vector2.ZERO)
	for i in range(24):
		await physics_frame
	var initial_pet_yaw: float = pet.global_rotation.y
	var shoulder_before: Vector3 = pet.global_position - player.global_position
	player._orbit(Vector2(-200.0, 0.0))
	for i in range(35):
		await physics_frame
	if absf(angle_difference(initial_pet_yaw, pet.global_rotation.y)) > 0.02 or (pet.global_position - player.global_position).distance_to(shoulder_before) > 0.07:
		_fail("Camera orbit detached or rotated the pet without player movement")
		return
	var camera: Camera3D = player.get_node("CameraRig/SpringArm/Camera3D")
	if camera.get_parent().get_parent().get_parent() != player or absf(player.get_node("CameraRig").position.y - 1.35) > 0.01:
		_fail("Gameplay camera focus is not attached to the player")
		return
	# One touch plays just one regular sword clip; duplicates and holding do not
	# launch magic or chain into a second attack. Re-tapping after recovery works.
	var melee_tap := InputEventScreenTouch.new()
	melee_tap.index = 22
	melee_tap.position = player.attack_button_center(view_size)
	melee_tap.pressed = true
	root.push_input(melee_tap, true)
	var duplicate := InputEventMouseButton.new()
	duplicate.device = InputEvent.DEVICE_ID_EMULATION
	duplicate.position = melee_tap.position
	duplicate.button_index = MOUSE_BUTTON_LEFT
	duplicate.pressed = true
	root.push_input(duplicate, true)
	for i in range(5):
		await physics_frame
	if animator.current_animation != "Sword_Regular_A" or player.get("_shot_timer") > 0.0:
		_fail("Attack touch did not start the single sword animation")
		return
	var started: float = animator.current_animation_position
	player.request_melee() # Extra press cannot restart the held clip.
	for i in range(90):
		await physics_frame
	if absf(animator.current_animation_position - started) > 0.01 or not player.get("_melee_charging"):
		_fail("Held attack did not remain on its first frame")
		return
	if pet.get("_charge") < 0.45 or pet_model.material_override.emission_energy_multiplier < 0.5:
		_fail("Held cube did not progressively charge")
		return
	if not root.find_children("MagicProjectile", "Node3D", true, false).is_empty():
		_fail("Holding sword spawned magic")
		return
	# Release works even if the finger ends outside the button.
	melee_tap.position = Vector2.ZERO
	melee_tap.pressed = false
	root.push_input(melee_tap, true)
	for i in range(12):
		await physics_frame
	if player.get("_melee_charging") or animator.current_animation_position <= started or not pet.get("_slash_recording"):
		_fail("Release did not start the swing and slash trail")
		return
	await process_frame
	var trail: MeshInstance3D = pet.get_node_or_null("SwordSlashTrail")
	if trail == null or trail.mesh == null:
		_fail("Released sword did not generate a visible trail mesh")
		return
	for i in range(50):
		await physics_frame
	if pet.get("_slash_recording") or not pet.get("_slash_points").is_empty():
		_fail("Sword trail did not fade after release")
		return
	if animator.current_animation != "Idle_Loop" or not root.find_children("MagicProjectile", "Node3D", true, false).is_empty():
		_fail("Single sword attack chained or spawned magic")
		return
	melee_tap.position = player.attack_button_center(view_size)
	melee_tap.pressed = true
	root.push_input(melee_tap, true)
	await physics_frame
	if animator.current_animation != "Sword_Regular_A":
		_fail("Second tap did not start one fresh sword swing")
		return
	melee_tap.pressed = false
	root.push_input(melee_tap, true)
	for i in range(55):
		await physics_frame
	# The cube travels smoothly to the visible right hand for every skin,
	# follows during the slowed wind-up and waits two seconds after the swing.
	for skin in ["mannequin", "male", "female"]:
		if not player.set_skin(skin, false):
			_fail("Failed to select hand tracking skin: " + skin)
			return
		pet.reset_hand_follow()
		await process_frame
		var initial_cube: Vector3 = pet.global_position
		player.request_melee()
		if absf(animator.speed_scale - 0.35) > 0.01:
			_fail("Sword wind-up is not slowed")
			return
		if pet.global_position.distance_to(initial_cube) > 0.001:
			_fail("Cube teleported when attack began: " + skin)
			return
		await physics_frame
		await process_frame
		if pet.get("hand_state") not in [1, 2]:
			_fail("Cube did not begin its hand transition: " + skin)
			return
		for i in range(18):
			await physics_frame
		await process_frame
		var hand: Vector3 = player.right_hand_world_position()
		var attachment := pet_model.get_parent() as BoneAttachment3D
		var active_rig: Skeleton3D = player.visible_hand_skeleton()
		if attachment == null or attachment.get_parent() != active_rig or attachment.bone_name != "hand_r":
			_fail("Cube is not attached to the visible right-hand bone: " + skin)
			return
		if pet_model.global_position.distance_to(hand) > 0.035:
			_fail("Cube is not tracking the visible right fist: " + skin)
			return
		var knuckle := active_rig.find_bone("middle_01_r")
		if knuckle < 0:
			_fail("Missing right-hand knuckle bone: " + skin)
			return
		var hand_index := active_rig.find_bone("hand_r")
		var expected_bone: Transform3D = active_rig.global_transform * active_rig.get_bone_global_pose(hand_index)
		if expected_bone.origin.distance_to(attachment.global_position) > 0.04:
			_fail("BoneAttachment is not following the active hand bone: " + skin)
			return
		var finger_origin := active_rig.get_bone_rest(knuckle).origin
		var local_cube: Vector3 = attachment.to_local(pet_model.global_position)
		var cube_basis := pet_model.transform.basis.orthonormalized()
		var cube_projection := 0.09 * (absf(cube_basis.x.y) + absf(cube_basis.y.y) + absf(cube_basis.z.y))
		var visible_gap := local_cube.y - finger_origin.y - cube_projection
		if absf(local_cube.x) > 0.01 or absf(local_cube.z) > 0.01 or visible_gap < 0.095 or visible_gap > 0.17:
			_fail("Cube is not in front of the fist with a small visible gap: %s %.3f" % [skin, visible_gap])
			return
		for i in range(6):
			await physics_frame
		await process_frame
		if pet_model.get_parent() != attachment or pet_model.global_position.distance_to(player.right_hand_world_position()) > 0.035:
			_fail("Cube lost hand attachment while the arm moved: " + skin)
			return
		for i in range(60):
			if player.get("_melee_timer") <= 0.0:
				break
			await physics_frame
		if player.get("_melee_timer") > 0.0:
			_fail("Sword attack did not finish")
			return
		for i in range(55):
			await physics_frame
		await process_frame
		if pet.get("hand_state") != 3 or pet_model.get_parent() != attachment or pet_model.global_position.distance_to(player.right_hand_world_position()) > 0.035:
			_fail("Cube did not stay at the hand after attack: " + skin)
			return
		if skin == "female":
			# Magic still originates from the visible cube while it is attached.
			if pet.muzzle_position().distance_to(pet_model.global_position) > 0.001:
				_fail("Magic muzzle did not follow attached cube")
				return
			player.request_shot()
			for i in range(25):
				await physics_frame
			var attached_shots := root.find_children("MagicProjectile", "Node3D", true, false)
			if attached_shots.is_empty() or attached_shots.back().global_position.distance_to(pet_model.global_position) > 3.0:
				_fail("Magic did not launch from the attached cube")
				return
		if skin == "mannequin":
			# A fresh attack while holding must restart the full two-second wait.
			player.request_melee()
			for i in range(90):
				if player.get("_melee_timer") <= 0.0:
					break
				await physics_frame
			await process_frame
			if pet.get("hand_state") != 3 or pet.get("_hold_left") < 1.75:
				_fail("A repeated attack did not restart the hand hold")
				return
		for i in range(150):
			await physics_frame
		await process_frame
		var shoulder: Vector3 = Basis(Vector3.UP, visual.rotation.y) * Vector3(0.48, 1.40, 0.15)
		if pet.get("hand_state") != 0 or pet_model.get_parent() != pet or (pet.global_position - player.global_position).distance_to(shoulder) > 0.09:
			_fail("Cube did not return smoothly after the hand hold: " + skin)
			return
	player.set_skin("mannequin", false)
	# The cube's visual spin must not change the player-centered firing aim.
	var aim_at_side := Basis(Vector3.UP, float(player.get("_yaw"))) * Vector3.FORWARD
	player.request_shot()
	for i in range(25):
		await physics_frame
	if absf(angle_difference(initial_pet_yaw, pet.global_rotation.y)) > 0.02:
		_fail("Firing rotated the pet away from the player")
		return
	var side_shots := root.find_children("MagicProjectile", "Node3D", true, false)
	if side_shots.is_empty() or side_shots.back().velocity.normalized().dot(aim_at_side) < 0.97:
		_fail("Fireball did not follow the player's camera aim")
		return
	for i in range(75):
		await physics_frame
	player._orbit(Vector2(200.0, 0.0))
	for i in range(35):
		await physics_frame
	# Fire via the mobile button, checking casting animation and VFX lifecycle.
	var fire := InputEventScreenTouch.new()
	fire.index = 9
	fire.position = player.magic_button_center(view_size)
	fire.pressed = true
	root.push_input(fire, true)
	for i in range(8):
		await physics_frame
	if not root.find_children("MagicCastRing", "MeshInstance3D", true, false).is_empty():
		_fail("Foot ring should not appear during fireball")
		return
	if animator.current_animation != "Idle_Loop":
		_fail("Player should stay idle and cube should stay active while firing")
		return
	for i in range(19):
		await physics_frame
	if root.find_children("MagicReleaseSparks", "Node3D", true, false).is_empty():
		_fail("Release spark burst missing")
		return
	if root.find_children("FireCore", "MeshInstance3D", true, false).is_empty():
		_fail("Cube fireball visual missing")
		return
	var launched := root.find_children("MagicProjectile", "Node3D", true, false)
	if launched.is_empty() or launched.back().global_position.distance_to(pet.muzzle_position()) > 3.0:
		_fail("Fireball did not originate near cube")
		return
	var camera_aim := Vector3.FORWARD
	var player_line_point: Vector3 = player.global_position + camera_aim * 8.0
	var mouth: Vector3 = pet.muzzle_position()
	var toward_player_line := Vector2(player_line_point.x - mouth.x, player_line_point.z - mouth.z).normalized()
	var fired_velocity: Vector3 = launched.back().velocity
	var fired_heading := Vector2(fired_velocity.x, fired_velocity.z).normalized()
	if toward_player_line.dot(fired_heading) < 0.998:
		_fail("Shoulder shot is not aligned to the player-centered aim line")
		return
	for i in range(12):
		await physics_frame
	if root.find_children("MagicProjectile", "Node3D", true, false).is_empty():
		_fail("Casting did not spawn a magic projectile")
		return
	for i in range(90):
		await physics_frame
	if not root.find_children("MagicProjectile", "Node3D", true, false).is_empty() or not root.find_children("MagicCastRing", "Node3D", true, false).is_empty() or not root.find_children("MagicReleaseSparks", "Node3D", true, false).is_empty() or animator.current_animation != "Idle_Loop":
		_fail("Magic did not clean up or return to idle")
		return
	# The cube's follow root remains aligned while its visual rotates freely.
	var repeat_yaw: float = pet.global_rotation.y
	player.request_shot()
	for i in range(25):
		await physics_frame
	if absf(angle_difference(repeat_yaw, pet.global_rotation.y)) > 0.03:
		_fail("Cube tracking root changed direction on a repeated shot")
		return
	for i in range(90):
		await physics_frame
	# Open one skill slot, choose the Binbun row and verify the menu closes.
	var open_skill := InputEventScreenTouch.new()
	open_skill.index = 17
	open_skill.position = player.skill_button_rect(view_size).get_center()
	open_skill.pressed = true
	root.push_input(open_skill, true)
	# Mobile can emit a synthetic mouse event after a real screen touch. It
	# must not toggle the picker closed a second time.
	var emulated_mouse := InputEventMouseButton.new()
	emulated_mouse.device = InputEvent.DEVICE_ID_EMULATION
	emulated_mouse.button_index = MOUSE_BUTTON_LEFT
	emulated_mouse.position = open_skill.position
	emulated_mouse.pressed = true
	root.push_input(emulated_mouse, true)
	await physics_frame
	if not player.skill_menu_open or player.selected_skill != 0:
		_fail("Single skill button did not open picker")
		return
	player.request_shot()
	if player.get("_shot_timer") > 0.0:
		_fail("Skill picker allowed a shot through the menu")
		return
	var select_binbun := InputEventScreenTouch.new()
	select_binbun.index = 18
	select_binbun.position = player.skill_option_rect(view_size, 1).get_center()
	select_binbun.pressed = true
	root.push_input(select_binbun, true)
	emulated_mouse.position = select_binbun.position
	root.push_input(emulated_mouse, true)
	await physics_frame
	if player.selected_skill != 1 or player.skill_menu_open:
		_fail("Skill picker did not select Binbun and close")
		return
	# The shot keeps its selection even if it changes before release.
	player.request_shot()
	player.select_skill(0)
	for i in range(27):
		await physics_frame
	if root.find_children("BinbunFireVisual", "Node3D", true, false).is_empty():
		_fail("Selected Binbun projectile did not spawn")
		return
	var chosen: Node = root.find_children("BinbunProjectile", "Node3D", true, false).back()
	if chosen.get_parent().name != "MagicProjectile" or chosen.find_child("Flames_01", true, false) == null:
		_fail("Binbun projectile is not attached to the ballistic fireball")
		return
	for i in range(90):
		await physics_frame
	if player.selected_skill != 0:
		_fail("Skill selection was not retained after casting")
		return
	# Select and cast each original Effekseer effect from the mounted PCK.
	for index in range(2, 5):
		var open := InputEventScreenTouch.new()
		open.position = player.skill_button_rect(view_size).get_center()
		open.index = 28
		open.pressed = true
		root.push_input(open, true)
		var choice := InputEventScreenTouch.new()
		choice.position = player.skill_option_rect(view_size, index).get_center()
		choice.index = 29
		choice.pressed = true
		root.push_input(choice, true)
		await physics_frame
		if player.selected_skill != index or player.skill_menu_open:
			_fail("Effekseer selection failed for %d" % index)
			return
		player.request_shot()
		for i in range(27):
			await physics_frame
		var effect_name: String = player.skill_name(index)
		var emitters := root.find_children(effect_name + "Emitter", "EffekseerEmitter3D", true, false)
		if emitters.size() != 1 or emitters[0].get("effect") == null or not emitters[0].call("is_playing"):
			_fail("Original Effekseer emitter missing for " + effect_name)
			return
		var effect: Resource = emitters[0].get("effect")
		var references: Dictionary = effect.get("subresources")
		for key in references:
			if references[key] == null:
				_fail("Missing original effect resource: " + str(key))
				return
		for i in range(95):
			await physics_frame
	player.select_skill(0)
	# Verify the real physics sweep against a temporary damage-capable target.
	var target := TestTarget.new()
	target.name = "TestTarget"
	player.get_parent().add_child(target)
	target.global_position = player.global_position + Vector3(0, 1.3, -4.0)
	var target_shape := CollisionShape3D.new()
	var target_box := BoxShape3D.new()
	target_box.size = Vector3(4.0, 4.0, 0.2)
	target_shape.shape = target_box
	target.add_child(target_shape)
	await physics_frame
	player.request_shot()
	for i in range(75):
		await physics_frame
	if target.hit_count != 1 or absf(target.damage_received - 10.0) > 0.01 or target.received_source != player:
		_fail("Fireball did not hit exactly once with the correct source and damage: hits=%d damage=%f" % [target.hit_count, target.damage_received])
		return
	if absf(target.hit_point.z - target.global_position.z) > 0.2:
		_fail("Fireball collision point does not match target")
		return
	for i in range(25):
		await physics_frame
	if target.hit_count != 1:
		_fail("Fireball damaged one target more than once")
		return
	target.queue_free()
	# Player walks or runs normally while the independently animated pet attacks.
	for amount in [0.4, 1.0]:
		player.set_move_input(Vector2(0, -amount))
		for i in range(15):
			await physics_frame
		var moving_start: Vector3 = player.global_position
		player.request_shot()
		for i in range(18):
			await physics_frame
		var expected := "Walk_Loop" if amount < 0.55 else "Jog_Fwd_Loop"
		if animator.current_animation != expected or player.global_position.distance_to(moving_start) < 0.2:
			_fail("Moving spell stopped locomotion: %s" % animator.current_animation)
			return
		if pet.global_position.distance_to(player.global_position) > 1.6:
			_fail("Cube did not follow the moving player")
			return
		for i in range(10):
			await physics_frame
		if not player.get("_spell_fired"):
			_fail("Moving throw did not release the projectile")
			return
		player.set_move_input(Vector2.ZERO)
		for i in range(65):
			await physics_frame
	# Player body faces travel, pet tracks the player, and aim comes from camera.
	for item in [["mannequin", Vector2.LEFT], ["male", Vector2.RIGHT], ["female", Vector2.DOWN]]:
		if not player.set_skin(item[0], false):
			_fail("Could not select skin for directional cast test")
			return
		player.global_position = Vector3(0, player.global_position.y, 0)
		player.velocity = Vector3.ZERO
		player.set_move_input(item[1])
		for i in range(25):
			await physics_frame
		var move_start: Vector3 = player.global_position
		player.request_shot()
		for i in range(18):
			await physics_frame
		var travel: Vector3 = (player.global_position - move_start).normalized()
		var hips_forward := visual.global_transform.basis.z.normalized()
		if hips_forward.dot(travel) < 0.85:
			_fail("Hips do not face travel while casting: %s" % item[0])
			return
		if absf(angle_difference(visual.rotation.y, pet.rotation.y)) > 0.05:
			_fail("Pet does not follow player rotation on skin: %s" % item[0])
			return
		var follow_expected: Vector3 = Basis(Vector3.UP, visual.rotation.y) * Vector3(0.48, 1.40, 0.15)
		if (pet.global_position - player.global_position).distance_to(follow_expected) > 0.09:
			_fail("Pet left shoulder during player turn: %s" % item[0])
			return
		await process_frame
		var run_clip: Animation = animator.get_animation("Jog_Fwd_Loop")
		var spine_index := skeleton.find_bone("spine_02")
		var matched_track := false
		for track in range(run_clip.get_track_count()):
			var path := run_clip.track_get_path(track)
			if run_clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and path.get_subname_count() > 0 and str(path.get_subname(path.get_subname_count() - 1)) == "spine_02":
				var expected_spine := run_clip.rotation_track_interpolate(track, animator.current_animation_position)
				if absf(expected_spine.dot(skeleton.get_bone_pose_rotation(spine_index))) < 0.98:
					_fail("Moving spell modified the locomotion spine: %s" % item[0])
					return
				matched_track = true
				break
		if not matched_track:
			_fail("Run animation is missing its spine track")
			return
		for i in range(10):
			await physics_frame
		var shots := root.find_children("MagicProjectile", "Node3D", true, false)
		if shots.is_empty():
			_fail("Directional cast did not release a projectile")
			return
		var shot = shots.back()
		var shot_heading: Vector3 = shot.velocity.normalized()
		if shot_heading.dot(Vector3.FORWARD) < 0.95:
			_fail("Cube did not shoot toward the camera aim")
			return
		player.set_move_input(Vector2.ZERO)
		for i in range(80):
			await physics_frame
	player.set_skin("mannequin", false)
	# Let ground effects from moving shots finish before the isolated floor test.
	for i in range(110):
		await physics_frame
	# Free projectile must follow gravity even without a target.
	var free_ball = Node3D.new()
	free_ball.set_script(load("res://game/characters/Fireball.gd"))
	player.get_parent().add_child(free_ball)
	free_ball.global_position = Vector3(0, 10, 0)
	free_ball.launch(Vector3.RIGHT, player)
	var effects = load("res://game/characters/FireEffects.gd")
	effects.add_flames(free_ball, Vector3.RIGHT)
	var starting_core = free_ball.find_child("FireCore", true, false) as MeshInstance3D
	if starting_core == null:
		_fail("Projectile flame missing at birth")
		return
	var starting_material := starting_core.material_override as ShaderMaterial
	var start_flame_size: float = starting_material.get_shader_parameter("size_start")
	if start_flame_size < 0.02 or start_flame_size > 0.05:
		_fail("Flame did not start small: %f" % start_flame_size)
		return
	var initial_y: float = free_ball.velocity.y
	# Horizontal firing retains the same vertical arc and lifetime; doubling
	# horizontal velocity therefore doubles unobstructed horizontal range.
	if absf(free_ball.velocity.x - 24.0) > 0.01 or absf(initial_y - 0.7) > 0.01:
		_fail("Projectile speed or vertical arc changed unexpectedly")
		return
	for i in range(6):
		await physics_frame
	await process_frame
	var mid_flame_size: float = starting_material.get_shader_parameter("size_start")
	if mid_flame_size <= start_flame_size or mid_flame_size >= 0.18:
		_fail("Flame growth did not pass through an intermediate size: %f" % mid_flame_size)
		return
	for i in range(9):
		await physics_frame
	if free_ball.velocity.y >= initial_y - 0.3 or free_ball.global_position.x < 5.0:
		_fail("Fireball did not advance with gravity")
		return
	var plume = free_ball.find_child("FireCore", true, false) as MeshInstance3D
	if plume == null or plume.material_override == null:
		_fail("Flame plume shader missing")
		return
	await process_frame
	var material := plume.material_override as ShaderMaterial
	var grown_flame_size: float = material.get_shader_parameter("size_start")
	if grown_flame_size < 0.17 or grown_flame_size > 0.20 or grown_flame_size < start_flame_size * 3.0:
		_fail("Flame did not grow to normal size smoothly: %f" % grown_flame_size)
		return
	var trail_velocity: Vector3 = material.get_shader_parameter("em_velocity")
	if trail_velocity.distance_to(free_ball.velocity) > 0.5:
		_fail("Flame plume is not following projectile velocity")
		return

	free_ball.queue_free()
	# Strike the actual physics floor and verify impact effects appear only there.
	var downward = Node3D.new()
	downward.set_script(load("res://game/characters/Fireball.gd"))
	player.get_parent().add_child(downward)
	downward.global_position = Vector3(5, 2, 0)
	downward.launch(Vector3.DOWN, player)
	for i in range(16):
		await physics_frame
	var ground_impacts := root.find_children("FireGroundImpact", "Node3D", true, false)
	if ground_impacts.size() != 1:
		_fail("Ground collision did not create exactly one impact")
		return
	var impact = ground_impacts[0]
	if absf(impact.global_position.y) > 0.2 or impact.find_children("ImpactEmbers", "CPUParticles3D", true, false).is_empty() or impact.find_children("FireImpactAudio", "AudioStreamPlayer3D", true, false).is_empty():
		_fail("Ground impact effect or audio is missing or misplaced")
		return
	if impact.find_child("ImpactFlameBurst", true, false) == null or impact.find_child("ImpactShockwave", true, false) != null:
		_fail("Ground fire burst missing or an unwanted ring remains")
		return
	if impact.find_child("FireImpactAudio", true, false).stream == null:
		_fail("Ground impact audio missing from PCK")
		return
	for i in range(75):
		await physics_frame
	if not root.find_children("FireGroundImpact", "Node3D", true, false).is_empty():
		_fail("Ground impact did not clean up")
		return
	# The ground and collision grow together, and the old movement boundary is gone.
	var visual_ground := root.find_children("LowerMeadow", "MeshInstance3D", true, false)
	if visual_ground.size() != 1 or (visual_ground[0].mesh as PlaneMesh).size.x < 700.0:
		_fail("Visual ground does not extend beyond the playable map")
		return
	if not FileAccess.file_exists("res://game/world/textures/stone_anime.png"):
		_fail("Stone ground texture missing from package")
		return
	var environments := root.find_children("NightEnvironment", "WorldEnvironment", true, false)
	if environments.size() != 1 or not environments[0].environment.fog_enabled:
		_fail("Horizon fog is missing")
		return
	var grounds := root.find_children("GroundCollision", "StaticBody3D", true, false)
	if grounds.size() != 1:
		_fail("Ground collision missing")
		return
	var shape := grounds[0].get_child(0).shape as BoxShape3D
	if shape == null or absf(shape.size.x * shape.size.z / (44.0 * 36.0) - 20.0) > 0.01:
		_fail("World area is not twenty times the original")
		return
	player.global_position = Vector3(30.0, 0.05, 0.0)
	player.velocity = Vector3.ZERO
	for i in range(10):
		await physics_frame
	if player.global_position.x < 29.0 or player.global_position.y < -0.1:
		_fail("Player cannot stand beyond the old world boundary")
		return
	# The expanded visual horizon must not extend the playable map.
	player.global_position = Vector3(shape.size.x, 0.05, 0.0)
	await physics_frame
	await physics_frame
	var radius: float = player.world_radius
	if absf(Vector2(player.global_position.x, player.global_position.z).length() - radius) > 0.2:
		_fail("Player did not stop at the circular boundary")
		return
	player.global_position = Vector3(radius, 0.05, radius)
	await physics_frame
	await physics_frame
	if absf(Vector2(player.global_position.x, player.global_position.z).length() - radius) > 0.2:
		_fail("Diagonal boundary is not circular")
		return
	if absf(float(map.world_radius) - radius) > 0.01 or absf(map.size.x - map.size.y) > 0.01:
		_fail("Minimap and world circle do not match")
		return
	var edge_x: Vector2 = map.world_to_map(Vector2(radius, 0))
	var edge_z: Vector2 = map.world_to_map(Vector2(0, radius))
	if absf(edge_x.distance_to(mapped_center) - edge_z.distance_to(mapped_center)) > 0.01:
		_fail("Minimap circle uses inconsistent scales")
		return
	if environments[0].environment.background_mode != Environment.BG_SKY or not FileAccess.file_exists("res://game/world/night_sky.gdshader"):
		_fail("Moonlit sky missing")
		return
	# Exercise the actual menu, both packaged bodies, retarget mapping and return.
	var menus := root.find_children("Wardrobe", "Control", true, false)
	if menus.size() != 1:
		_fail("Wardrobe missing")
		return
	var menu = menus[0]
	menu.open_wardrobe()
	await create_timer(0.8).timeout
	if not player.wardrobe_open or pet.visible or not menu.get_node("CharacterScreen").visible:
		_fail("Wardrobe did not open")
		return
	for skin in ["male", "female"]:
		menu._select_skin(skin)
		await process_frame
		await process_frame
		if not bow_map_script.missing_bones(player.get("_skin_skeleton")).is_empty():
			_fail("Bow humanoid map does not match %s rig: %s" % [skin, bow_map_script.missing_bones(player.get("_skin_skeleton"))])
			return
		if player.selected_skin != skin or player.get("_skin_bones").size() < 60:
			_fail("Failed to load or map skin: " + skin)
			return
		if player.find_children("SelectedSkin", "Node3D", true, false).is_empty():
			_fail("Selected body not visible: " + skin)
			return
	# The target body must actually follow source animation, not just load a rig.
	player.set_wardrobe_open(false)
	player.set_move_input(Vector2(0, -1))
	for i in range(8):
		await physics_frame
	var rig: Skeleton3D = player.get("_skin_skeleton")
	var leg := rig.find_bone("thigh_l")
	if leg < 0:
		_fail("Skin thigh bone missing")
		return
	var first_pose := rig.get_bone_pose_rotation(leg)
	for i in range(12):
		await physics_frame
	if first_pose.is_equal_approx(rig.get_bone_pose_rotation(leg)):
		_fail("Skin did not follow running animation")
		return
	player.set_move_input(Vector2.ZERO)
	player.set_wardrobe_open(true)
	var cfg := ConfigFile.new()
	if cfg.load("user://retraveller/appearance.cfg") != OK or cfg.get_value("appearance", "skin") != "female":
		_fail("Selected skin not persisted")
		return
	menu._select_skin("mannequin")
	menu.close_wardrobe()
	await create_timer(0.7).timeout
	if player.wardrobe_open or not pet.visible or not cameras[0].get_node("SpringArm/Camera3D").current:
		_fail("Wardrobe did not restore gameplay camera")
		return
	# Sample every physics frame of the cast exit on all three appearances.
	# Check for a simultaneous rest-pose reset and gross one-frame arm jumps.
	player.global_position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	for skin in ["mannequin", "male", "female"]:
		if not player.set_skin(skin, false):
			_fail("Could not select transition test skin: " + skin)
			return
		player.set_move_input(Vector2.ZERO)
		for i in range(45):
			await physics_frame
		var test_rig: Skeleton3D = player.get("_source_skeleton") if skin == "mannequin" else player.get("_skin_skeleton")
		var left := test_rig.find_bone("upperarm_l")
		var right := test_rig.find_bone("upperarm_r")
		if left < 0 or right < 0:
			_fail("Missing upper arms for " + skin)
			return
		var prev_left := test_rig.get_bone_pose_rotation(left)
		var prev_right := test_rig.get_bone_pose_rotation(right)
		player.request_shot()
		if player.get("_shot_timer") <= 0.0:
			_fail("Could not start transition test shot: " + skin)
			return
		for i in range(90):
			await physics_frame
			var ql := test_rig.get_bone_pose_rotation(left)
			var qr := test_rig.get_bone_pose_rotation(right)
			if absf(prev_left.dot(ql)) < 0.92 or absf(prev_right.dot(qr)) < 0.92:
				_fail("Large single-frame arm snap on %s frame %d" % [skin, i])
				return
			var rest_l := test_rig.get_bone_rest(left).basis.get_rotation_quaternion()
			var rest_r := test_rig.get_bone_rest(right).basis.get_rotation_quaternion()
			if i > 2 and absf(ql.dot(rest_l)) > 0.9999999 and absf(qr.dot(rest_r)) > 0.9999999:
				_fail("Both arms reset to rest pose on %s frame %d" % [skin, i])
				return
			prev_left = ql
			prev_right = qr
	player.set_skin("mannequin", false)
	print("CONTENT_SMOKE_OK cameras=%d circular_world=true nature_removed=true player_moved=true player_jumped=true" % cameras.size())
	game.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	printerr("CONTENT_SMOKE_FAILED: " + message)
	quit(1)
