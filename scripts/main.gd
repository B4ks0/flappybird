extends Node2D
## Visual nodes are stored in the scenes and visible in the 2D editor.
const PIPE_SCENE = preload("res://scenes/pipe.tscn")
const WIDTH := 480.0
const FLOOR_Y := 696.0
const BIRD_X := 135.0
const RADIUS := 17.0
const PIPE_WIDTH := 76.0
const GRAVITY := 1150.0
const FLAP := -365.0
const SAVE_PATH := "user://flappybird.cfg"

enum State { READY, PLAYING, OVER }
var state: State = State.READY
var bird_y := 330.0
var velocity := 0.0
var pipes: Array[Dictionary] = []
var score := 0
var best := 0
var elapsed := 0.0
var spawn_time := 0.0
var ground_offset := 0.0
var dead_time := 0.0
@onready var score_label: Label = $UI/Root/Score
@onready var best_label: Label = $UI/Root/Best
@onready var panel: PanelContainer = $UI/Root/Menu
@onready var title_label: Label = $UI/Root/Menu/Column/Title
@onready var message_label: Label = $UI/Root/Menu/Column/Message
@onready var play_button: Button = $UI/Root/Menu/Column/PlayButton
@onready var bird: Node2D = $Bird
@onready var wing: Node2D = $Bird/Wing
@onready var pipe_container: Node2D = $Pipes
@onready var ground_stripes: Node2D = $Ground/Stripes
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		best = int(config.get_value("score", "best", 0))
	$Pipes/PreviewPipe.hide()
	play_button.pressed.connect(_start)
	_show_ready()

func _show_ready() -> void:
	score_label.text = "0"
	best_label.text = "REKOR  %d" % best
	panel.show()

func _start() -> void:
	state = State.PLAYING
	bird_y = 330.0
	velocity = FLAP
	for pipe in pipes:
		pipe.view.queue_free()
	pipes.clear()
	score = 0
	spawn_time = 0.0
	score_label.text = "0"
	panel.hide()
	_add_pipe(550.0)

func _unhandled_input(event: InputEvent) -> void:
	var tapped: bool = event is InputEventScreenTouch and event.pressed
	var clicked: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	var key_pressed: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_UP]
	if tapped or clicked or key_pressed:
		if state == State.READY:
			_start()
		elif state == State.PLAYING:
			velocity = FLAP
		elif dead_time > 0.5:
			_start()

func _physics_process(delta: float) -> void:
	elapsed += delta
	if state != State.OVER:
		ground_offset = fmod(ground_offset + 170.0 * delta, 32.0)
	if state == State.READY:
		bird_y = 316.0 + sin(elapsed * 3.5) * 9.0
	elif state == State.PLAYING:
		velocity += GRAVITY * delta
		bird_y += velocity * delta
		spawn_time += delta
		var speed := minf(170.0 + float(score) * 2.0, 230.0)
		if spawn_time >= 1.55:
			spawn_time -= 1.55
			_add_pipe(530.0)
		for pipe in pipes:
			pipe.x = float(pipe.x) - speed * delta
			pipe.view.position.x = float(pipe.x)
			if not pipe.passed and float(pipe.x) + PIPE_WIDTH < BIRD_X:
				pipe.passed = true
				score += 1
				score_label.text = str(score)
			var top_rect := Rect2(float(pipe.x) - 5.0, 0, PIPE_WIDTH + 10.0, float(pipe.center) - float(pipe.gap) / 2.0)
			var bottom_y := float(pipe.center) + float(pipe.gap) / 2.0
			var bottom_rect := Rect2(float(pipe.x) - 5.0, bottom_y, PIPE_WIDTH + 10.0, FLOOR_Y - bottom_y)
			if _hits(top_rect) or _hits(bottom_rect):
				_game_over()
				break
		if bird_y + RADIUS >= FLOOR_Y or bird_y - RADIUS <= 0:
			_game_over()
		while not pipes.is_empty() and float(pipes[0].x) < -100.0:
			var old_pipe: Dictionary = pipes.pop_front()
			old_pipe.view.queue_free()
	else:
		dead_time += delta
		velocity += GRAVITY * delta
		bird_y = minf(bird_y + velocity * delta, FLOOR_Y - RADIUS)
	bird.position.y = bird_y
	bird.rotation = clampf(velocity / 850.0, -0.35, 1.15) if state != State.READY else -0.08
	wing.position.y = sin(elapsed * 26.0) * 3.0 if state != State.OVER else 3.0
	ground_stripes.position.x = -ground_offset

func _add_pipe(x: float) -> void:
	var gap := maxf(198.0 - float(score) * 1.5, 166.0)
	var center := rng.randf_range(210.0, 480.0)
	var view: Node2D = PIPE_SCENE.instantiate()
	pipe_container.add_child(view)
	view.position.x = x
	var upper_height := center - gap / 2.0
	var lower_y := center + gap / 2.0
	_set_pipe_height(view.get_node("Upper"), upper_height)
	view.get_node("Upper/Lip").position.y = upper_height - 25.0
	view.get_node("Lower").position.y = lower_y
	_set_pipe_height(view.get_node("Lower"), FLOOR_Y - lower_y)
	pipes.append({"x": x, "center": center, "gap": gap, "passed": false, "view": view})

func _set_pipe_height(section: Node2D, height: float) -> void:
	for child_name in ["Outline", "Body", "Highlight", "Shade"]:
		var shape: Polygon2D = section.get_node(child_name)
		var points := shape.polygon
		points[2].y = height
		points[3].y = height
		shape.polygon = points

func _hits(rect: Rect2) -> bool:
	var nearest := Vector2(clampf(BIRD_X, rect.position.x, rect.end.x), clampf(bird_y, rect.position.y, rect.end.y))
	return nearest.distance_squared_to(Vector2(BIRD_X, bird_y)) < RADIUS * RADIUS

func _game_over() -> void:
	if state == State.OVER:
		return
	state = State.OVER
	dead_time = 0.0
	if score > best:
		best = score
		var config := ConfigFile.new()
		config.set_value("score", "best", best)
		config.save(SAVE_PATH)
	best_label.text = "REKOR  %d" % best
	title_label.text = "GAME OVER"
	message_label.text = "Skor kamu: %d   •   Rekor: %d\nAyo coba sekali lagi!" % [score, best]
	play_button.text = "MAIN LAGI"
	panel.show()
