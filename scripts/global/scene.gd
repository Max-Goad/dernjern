extends Node

enum Action {
	PUSH = 0,
	POP = 1,
	CHANGE = 2,
}

## Utility class used to assist with the loading transition between scenes
class Loading:
	const PROGRESS_START := 0.0
	const PROGRESS_COMPLETE := 1.0
	enum State { IN_PROGRESS, WAITING_FOR_READY, COMPLETE }

	## Whether loading should be used when changing scenes or not
	var enabled: bool = false
	## The state the loading is currently in
	var state: State = State.COMPLETE
	## The path to a scene which should be used while loading
	var scene: StringName : set = _set_scene
	## The progress of the scene being loaded (from 0.0 to 1.0)
	var progress: float = PROGRESS_START
	## Whether the new scene will notify when its ready or not
	var wait_for_ready_notification: bool = false
	## Whether the new scene has notified it is ready
	var new_scene_ready: bool = false

	#region Private
	@warning_ignore("unused_private_class_variable")
	var _scene_awaiting_load: StringName
	var _packed_scene: PackedScene = null
	func _set_scene(p):
		scene = p
		_packed_scene = ResourceLoader.load(scene)
	#endregion

# Scenes are stored as their file paths
var scene_stack : Array[StringName] = []

var completed_actions: Array[Action] = []
var on_push_triggers: Array[Trigger] = []
var on_pop_triggers: Array[Trigger] = []
var on_change_triggers: Array[Trigger] = []

var loading: Scene.Loading

signal loading_complete

#region Public Functions
func push_scene(path: StringName):
	scene_stack.push_back(path)
	if loading.enabled:
		_move_loading_state_to_in_progress(path)
	else:
		get_tree().change_scene_to_file(path)
		completed_actions.push_back(Action.PUSH)

func pop_scene():
	scene_stack.pop_back()
	if scene_stack.size() > 0:
		get_tree().change_scene_to_file(scene_stack.back())
		completed_actions.push_back(Action.POP)
	else:
		get_tree().quit()

# Pop + Push (skipping parent scene load)
# TODO: Should a change trigger a PUSH notification?
func change_scene(path: StringName):
	scene_stack.pop_back()
	scene_stack.push_back(path)
	get_tree().change_scene_to_file(path)
	completed_actions.push_back(Action.CHANGE)

# Runs this trigger the next time a scene is pushed
# Note: The trigger is only run on the frame AFTER the push occurs
#		(The active scene will be the newly pushed scene)
func on_push(trigger: Trigger):
	if trigger.get_parent():
		trigger.reparent(self)
	else:
		add_child(trigger)
	on_push_triggers.push_back(trigger)

# Runs this trigger the next time a scene is popped
# Note: The trigger is only run on the frame AFTER the pop occurs
#		(The active scene will be the scene under the popped scene)
func on_pop(trigger: Trigger):
	if trigger.get_parent():
		trigger.reparent(self)
	else:
		add_child(trigger)
	on_pop_triggers.push_back(trigger)

# Runs this trigger the next time a scene is changed
# Note: The trigger is only run on the frame AFTER the change occurs
#		(The active scene will be the newly changed scene)
func on_change(trigger: Trigger):
	if trigger.get_parent():
		trigger.reparent(self)
	else:
		add_child(trigger)
	on_change_triggers.push_back(trigger)

func wait(timeout: float) -> Signal:
	return get_tree().create_timer(timeout).timeout

func wait_then(timeout: float, callback: Callable) -> void:
	get_tree().create_timer(timeout).timeout.connect(callback)
#endregion

#region Engine Functions
func _ready() -> void:
	# The scene code shouldn't be pausable
	process_mode = Node.PROCESS_MODE_ALWAYS
	loading = Loading.new()
	# The root of the scene stack should be whatever scene we start with
	scene_stack.push_back(get_tree().current_scene.scene_file_path)

func _process(_d: float) -> void:
	if loading.enabled:
		_poll_scene_load()
	while not completed_actions.is_empty():
		var action = completed_actions.pop_front()
		match action:
			Action.PUSH:
				while not on_push_triggers.is_empty():
					var trigger = on_push_triggers.pop_front()
					await trigger.execute()
			Action.POP:
				while not on_pop_triggers.is_empty():
					var trigger = on_pop_triggers.pop_front()
					await trigger.execute()
			Action.CHANGE:
				while not on_change_triggers.is_empty():
					var trigger = on_change_triggers.pop_front()
					await trigger.execute()
#endregion

#region Private Functions
func _move_loading_state_to_in_progress(path: StringName):
	assert(loading.enabled, "Can't start loading if loading not enabled")
	assert(loading.scene and loading._packed_scene, "Can't start loading without a loading scene set")
	assert(loading.state == Loading.State.COMPLETE, "Incorrect loading state transition!")
	# Set loading information
	loading.state = Loading.State.IN_PROGRESS
	loading.progress = Loading.PROGRESS_START
	loading._scene_awaiting_load = path
	loading.new_scene_ready = false
	# Pause current scene (we'll be unloading it shortly)
	get_tree().paused = true
	# Spawn loading scene at root (over current scene)
	var loading_scene = loading._packed_scene.instantiate()
	get_tree().root.add_child(loading_scene)
	# Start background loading desired next scene
	ResourceLoader.load_threaded_request(loading._scene_awaiting_load, "", true, ResourceLoader.CACHE_MODE_REUSE)

func _move_loading_state_to_waiting_for_ready():
	assert(loading.enabled, "Incorrect loading struct values")
	loading.state = Loading.State.WAITING_FOR_READY
	loading.progress = Loading.PROGRESS_COMPLETE
	# Change scenes
	scene_stack.push_back(loading._scene_awaiting_load)
	var loaded_scene = ResourceLoader.load_threaded_get(loading._scene_awaiting_load)
	get_tree().change_scene_to_packed(loaded_scene)
	# Notify scene change
	# TODO: What about a scene "change" instead of a "push"?
	completed_actions.push_back(Action.PUSH)
	# Unpause tree
	get_tree().paused = false

func _move_loading_state_to_complete():
	if loading.state == Loading.State.IN_PROGRESS:
		_move_loading_state_to_waiting_for_ready()
	if loading.state == Loading.State.WAITING_FOR_READY:
		loading = Loading.new() # reset the loading structure
		loading_complete.emit()

func _poll_scene_load():
	match loading.state:
		Loading.State.IN_PROGRESS:
			_poll_in_progress()
		Loading.State.WAITING_FOR_READY:
			if loading.new_scene_ready:
				_move_loading_state_to_complete()
		Loading.State.COMPLETE:
			pass # Do nothing

func _poll_in_progress():
	var progress = []
	var status = ResourceLoader.load_threaded_get_status(loading._scene_awaiting_load, progress)
	match status:
		ResourceLoader.ThreadLoadStatus.THREAD_LOAD_IN_PROGRESS:
			loading.progress = progress[0]
		ResourceLoader.ThreadLoadStatus.THREAD_LOAD_LOADED:
			if loading.wait_for_ready_notification:
				_move_loading_state_to_waiting_for_ready()
			else:
				_move_loading_state_to_complete()
		ResourceLoader.ThreadLoadStatus.THREAD_LOAD_FAILED:
			# TODO: What do we do? Kill loading screen and stay on current screen?
			pass
		ResourceLoader.ThreadLoadStatus.THREAD_LOAD_INVALID_RESOURCE:
			# TODO: What do we do? Kill loading screen and stay on current screen?
			pass
#endregion
