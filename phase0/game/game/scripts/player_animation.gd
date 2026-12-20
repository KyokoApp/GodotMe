extends AnimationTree

var playback: AnimationNodeStateMachinePlayback
var animation_state := "idle"

func _ready() -> void:
	# Gerak placeholder ringan, diganti animasi model pada tahap berikutnya.
	var player := get_node("../AnimationPlayer") as AnimationPlayer
	var library := AnimationLibrary.new()
	library.add_animation("idle", _make_bob(1.4, 0.025))
	library.add_animation("lari", _make_bob(0.32, 0.11))
	player.add_animation_library("", library)
	var states := AnimationNodeStateMachine.new()
	for state_name in ["idle", "lari"]:
		var node := AnimationNodeAnimation.new()
		node.animation = state_name
		states.add_node(state_name, node)
	var forward := AnimationNodeStateMachineTransition.new()
	forward.xfade_time = 0.12
	states.add_transition("idle", "lari", forward)
	var backward := AnimationNodeStateMachineTransition.new()
	backward.xfade_time = 0.12
	states.add_transition("lari", "idle", backward)
	tree_root = states
	active = true
	playback = get("parameters/playback")
	playback.start("idle")

func _make_bob(duration: float, height: float) -> Animation:
	var animation := Animation.new()
	animation.length = duration
	animation.loop_mode = Animation.LOOP_LINEAR
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath("Visual:position"))
	animation.track_insert_key(track, 0.0, Vector3.ZERO)
	animation.track_insert_key(track, duration * 0.5, Vector3(0.0, height, 0.0))
	animation.track_insert_key(track, duration, Vector3.ZERO)
	return animation

func set_moving(moving: bool) -> void:
	var next := "lari" if moving else "idle"
	if playback != null and animation_state != next:
		animation_state = next
		playback.travel(next)
