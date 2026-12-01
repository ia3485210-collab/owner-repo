extends Node2D

const WORLD_SIZE := Vector2(1760, 1040)
const HOUSE_SIZE := Vector2(460, 300)
var house_origins: Array[Vector2] = [Vector2(170, 530), Vector2(1130, 530)]
var field_area := Rect2(315, 160, 350, 230)
var woodlot_area := Rect2(1390, 145, 265, 245)
var well_position := Vector2(900, 360)
var market_position := Vector2(900, 475)
const STOCK_TARGETS := {"food": 14, "water": 10, "wood": 8}
const WALK_SPEED := 78.0
const GROUND_DEPTH_SCALE := 0.71
const RESIDENT_ATLAS := preload("res://assets/residents.svg")
const HOME_INTERIOR := preload("res://assets/open_home.svg")

var residents: Array[Dictionary] = []
var stocks := {"food": 12, "water": 8, "wood": 10}
var camera: Camera2D
var sim_minutes := 360.0
var day_number := 1
var sim_speed := 1.0
var paused := false
var auto_camera := false
var selected_home := 0
var warm_hearths := true
var morning_routine_day: Array[int] = [0, 0]
var event_messages: Array[String] = []
var ui_clock: Label
var ui_status: Label
var ui_events: Label
var ui_residents: Label
var ui_stores: Label
var button_home_one: Button
var button_home_two: Button
var button_auto: Button
var button_layout: Button
var button_reset_layout: Button
var button_pause: Button
var speed_buttons: Array[Button] = []
var refresh_timer := 0.0
var terrain_details: Array[Dictionary] = []
var layout_mode := false
var paused_before_layout := false
var dragged_layout_object: Dictionary = {}
var layout_drag_offset := Vector2.ZERO

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process_unhandled_input(true)
	_load_layout()
	_seed_residents()
	_seed_terrain_details()
	_build_camera()
	_build_ui()
	_log_event("Day 1 begins. The settlement wakes.")
	queue_redraw()

func _process(delta: float) -> void:
	if not paused:
		var sim_delta := delta * sim_speed
		_advance_clock(sim_delta * 4.0)
		for i in range(residents.size()):
			_update_resident(i, sim_delta * 4.0, delta)
		_update_camera()
		refresh_timer += delta
		if refresh_timer >= 0.35:
			refresh_timer = 0.0
			_refresh_ui()
		queue_redraw()

func _load_layout() -> void:
	var config := ConfigFile.new()
	if config.load("user://village_layout.cfg") != OK:
		return
	for home_id in range(2):
		var saved_house: Variant = config.get_value("layout", "house_%d" % home_id, house_origins[home_id])
		if saved_house is Vector2:
			house_origins[home_id] = saved_house
	var saved_field: Variant = config.get_value("layout", "field", field_area.position)
	var saved_woodlot: Variant = config.get_value("layout", "woodlot", woodlot_area.position)
	var saved_well: Variant = config.get_value("layout", "well", well_position)
	var saved_market: Variant = config.get_value("layout", "market", market_position)
	if saved_field is Vector2:
		field_area.position = saved_field
	if saved_woodlot is Vector2:
		woodlot_area.position = saved_woodlot
	if saved_well is Vector2:
		well_position = saved_well
	if saved_market is Vector2:
		market_position = saved_market

func _save_layout() -> void:
	var config := ConfigFile.new()
	for home_id in range(2):
		config.set_value("layout", "house_%d" % home_id, house_origins[home_id])
	config.set_value("layout", "field", field_area.position)
	config.set_value("layout", "woodlot", woodlot_area.position)
	config.set_value("layout", "well", well_position)
	config.set_value("layout", "market", market_position)
	config.save("user://village_layout.cfg")

func _seed_residents() -> void:
	residents = [
		_make_resident("Zain", 0, Color("#718b70"), 0, "food", Vector2(380, 785)),
		_make_resident("Zainab", 0, Color("#947553"), 1, "water", Vector2(466, 785)),
		_make_resident("Ali", 1, Color("#7e8293"), 0, "food", Vector2(1340, 785)),
		_make_resident("Ayesha", 1, Color("#9b7566"), 1, "wood", Vector2(1426, 785))
	]

func _make_resident(person_name: String, home_id: int, shirt: Color, bed_side: int, preferred_job: String, start: Vector2) -> Dictionary:
	return {
		"name": person_name,
		"home": home_id,
		"shirt": shirt,
		"bed_side": bed_side,
		"position": start,
		"target": start,
		"facing_x": 1.0,
		"hunger": 20.0 + float(home_id * 5),
		"thirst": 16.0 + float(bed_side * 5),
		"energy": 86.0 - float(bed_side * 7),
		"wallet": 5,
		"job": preferred_job,
		"preferred_job": preferred_job,
		"action": "Waking up",
		"mode": "idle",
		"timer": 0.0,
		"decision_delay": randf_range(3.0, 8.0),
		"step": 0.0,
		"sleeping": false,
		"trade_partner": -1,
		"speech": "",
		"speech_timer": 0.0,
		"cargo": "",
		"route": [],
		"route_index": 0,
		"route_kind": ""
	}

func _build_camera() -> void:
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	camera.zoom = Vector2(1.55, 1.55)
	add_child(camera)
	camera.make_current()
	_update_camera(true)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var top := PanelContainer.new()
	top.position = Vector2(18, 14)
	top.size = Vector2(1244, 92)
	layer.add_child(top)
	var top_box := VBoxContainer.new()
	top_box.add_theme_constant_override("separation", 4)
	top.add_child(top_box)

	var title := Label.new()
	title.text = "LIVING WORLD  /  SETTLEMENT SIMULATION"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color("#d8dfd1"))
	top_box.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	top_box.add_child(row)
	ui_clock = Label.new()
	ui_clock.add_theme_font_size_override("font_size", 18)
	row.add_child(ui_clock)
	ui_stores = Label.new()
	ui_stores.add_theme_color_override("font_color", Color("#c2cdb9"))
	row.add_child(ui_stores)
	ui_status = Label.new()
	ui_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui_status.add_theme_color_override("font_color", Color("#b4c0ae"))
	row.add_child(ui_status)

	var lower := HBoxContainer.new()
	lower.position = Vector2(18, 646)
	lower.add_theme_constant_override("separation", 7)
	layer.add_child(lower)

	button_home_one = _make_button("HOME 01", true)
	button_home_one.pressed.connect(_select_home.bind(0))
	lower.add_child(button_home_one)

	button_home_two = _make_button("HOME 02", false)
	button_home_two.pressed.connect(_select_home.bind(1))
	lower.add_child(button_home_two)

	button_auto = _make_button("AUTO VIEW", false)
	button_auto.pressed.connect(_toggle_auto_camera)
	lower.add_child(button_auto)

	button_layout = _make_button("EDIT MAP", false)
	button_layout.pressed.connect(_toggle_layout_mode)
	lower.add_child(button_layout)
	button_reset_layout = _make_button("RESET MAP", false)
	button_reset_layout.visible = false
	button_reset_layout.pressed.connect(_reset_layout)
	lower.add_child(button_reset_layout)

	button_pause = _make_button("PAUSE", false)
	button_pause.pressed.connect(_toggle_pause)
	lower.add_child(button_pause)

	for entry in [["1x", 1.0], ["2x", 2.0], ["4x", 4.0]]:
		var speed_button := _make_button(entry[0], float(entry[1]) == sim_speed)
		speed_button.pressed.connect(_set_speed.bind(float(entry[1])))
		speed_buttons.append(speed_button)
		lower.add_child(speed_button)

	ui_residents = Label.new()
	ui_residents.position = Vector2(18, 122)
	ui_residents.add_theme_color_override("font_color", Color("#f0ead6"))
	ui_residents.add_theme_font_size_override("font_size", 13)
	layer.add_child(ui_residents)

	ui_events = Label.new()
	ui_events.position = Vector2(910, 122)
	ui_events.size = Vector2(350, 180)
	ui_events.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui_events.add_theme_color_override("font_color", Color("#e9e0c9"))
	ui_events.add_theme_font_size_override("font_size", 12)
	layer.add_child(ui_events)

	_refresh_ui()

func _make_button(caption: String, active: bool) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(92, 38)
	button.add_theme_font_size_override("font_size", 11)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#222b26") if not active else Color("#4b604c")
	normal.border_color = Color("#526052")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#3a4b3d")
	button.add_theme_stylebox_override("hover", hover)
	return button

func _advance_clock(minutes: float) -> void:
	var old_minutes := sim_minutes
	sim_minutes += minutes
	if sim_minutes >= 1440.0:
		sim_minutes -= 1440.0
		day_number += 1
		_log_event("Day %d begins." % day_number)
	if old_minutes < 1080.0 and sim_minutes >= 1080.0:
		if int(stocks.wood) >= 2:
			stocks.wood -= 2
			warm_hearths = true
			_log_event("Both hearths are stocked for the night.")
		else:
			warm_hearths = false
			_log_event("There is no firewood left for the night.")

func _update_resident(index: int, game_minutes: float, real_delta: float) -> void:
	var person: Dictionary = residents[index]
	person.hunger = minf(100.0, float(person.hunger) + game_minutes * 0.047)
	person.thirst = minf(100.0, float(person.thirst) + game_minutes * 0.061)
	if bool(person.sleeping) and String(person.mode) == "sleep":
		person.energy = minf(100.0, float(person.energy) + game_minutes * (0.16 if warm_hearths else 0.09))
		var sleep_hour := int(sim_minutes / 60.0)
		if sleep_hour >= 6 and sleep_hour < 21 and float(person.energy) >= 95.0:
			person.sleeping = false
			person.mode = "idle"
			person.action = "At home"
			person.target = person.position
		return
	else:
		person.energy = maxf(0.0, float(person.energy) - game_minutes * 0.025)
	person.step = float(person.step) + real_delta * 8.0
	if float(person.speech_timer) > 0.0:
		person.speech_timer = maxf(0.0, float(person.speech_timer) - real_delta)
		if float(person.speech_timer) == 0.0:
			person.speech = ""

	if float(person.timer) > 0.0:
		person.timer = maxf(0.0, float(person.timer) - game_minutes)
		if float(person.timer) == 0.0:
			_finish_activity(index)
		return

	var pos: Vector2 = person.position
	var target: Vector2 = person.target
	if pos.distance_to(target) > 3.0:
		var direction := target - pos
		if absf(direction.x) > 3.0:
			person.facing_x = signf(direction.x)
		person.position = pos.move_toward(target, WALK_SPEED * real_delta * sim_speed)
		return

	if String(person.mode) == "moving" or String(person.mode) == "eat" or String(person.mode) == "drink" or String(person.mode) == "rest" or String(person.mode) == "home_routine" or String(person.mode) == "morning":
		var route: Array = person.route
		var route_index := int(person.route_index)
		if String(person.mode) == "moving" and route_index + 1 < route.size():
			person.route_index = route_index + 1
			person.target = route[route_index + 1]
			return
		person.route = []
		person.route_index = 0
		_arrive_at_destination(index)
		return

	if float(person.decision_delay) > 0.0:
		person.decision_delay = maxf(0.0, float(person.decision_delay) - game_minutes)
		return

	var hour := int(sim_minutes / 60.0)
	var home_id := int(person.home)
	if hour >= 6 and hour < 8 and morning_routine_day[home_id] != day_number:
		_start_morning_routine(home_id)
		return
	if hour >= 21 or hour < 6 or float(person.energy) < 24.0:
		_start_sleep(index)
	elif float(person.thirst) > 69.0 and int(stocks.water) > 0:
		_start_need_action(index, "drink")
	elif float(person.hunger) > 67.0 and int(stocks.food) > 0:
		_start_need_action(index, "eat")
	elif float(person.energy) < 38.0:
		_start_need_action(index, "rest")
	elif hour >= 7 and hour < 21 and randf() < 0.12:
		_start_home_routine(index)
	elif hour >= 8 and hour < 18 and _surplus_cargo() != "" and randf() < 0.025:
		_start_market_trip(index)
	elif hour >= 18 and hour < 21 and randf() < 0.04:
		_start_neighbor_visit(index)
	else:
		_start_work(index)

func _start_morning_routine(home_id: int) -> void:
	morning_routine_day[home_id] = day_number
	var first_index := home_id * 2
	var cook_index := first_index + ((day_number + home_id) % 2)
	var wake_index := first_index + (1 - ((day_number + home_id) % 2))
	var home := _home_rect(home_id)
	var bed := home.position + Vector2(122.0, 96.0)
	var cook: Dictionary = residents[cook_index]
	var sleeper: Dictionary = residents[wake_index]
	cook.sleeping = false
	cook.mode = "morning"
	cook.action = "Waking up spouse"
	cook.target = bed + Vector2(0.0, 8.0)
	cook.speech = "Time to get up."
	cook.speech_timer = 5.0
	sleeper.sleeping = false
	sleeper.mode = "morning"
	sleeper.action = "Waking up"
	sleeper.target = bed + Vector2(0.0, 8.0)
	sleeper.speech = "Okay, I am up."
	sleeper.speech_timer = 5.0

func _start_home_routine(index: int) -> void:
	var person: Dictionary = residents[index]
	var home := _home_rect(int(person.home))
	var hour := int(sim_minutes / 60.0)
	person.sleeping = false
	person.mode = "home_routine"
	person.speech = ""
	person.speech_timer = 0.0
	if hour >= 7 and hour < 11 and randf() < 0.42:
		person.action = "Washing up"
		person.target = home.position + Vector2(370.0, 205.0)
	elif float(person.energy) > 40.0 and randf() < 0.45:
		if randf() < 0.5:
			person.action = "Using the phone in bed"
			person.target = home.position + Vector2(122.0, 146.0)
		else:
			person.action = "Using the phone on the sofa"
			person.target = home.position + Vector2(198.0, 215.0)
	else:
		person.action = "Tidying the home"
		person.target = home.position + Vector2(295.0, 208.0)

func _start_sleep(index: int) -> void:
	var person: Dictionary = residents[index]
	var home := _home_rect(int(person.home))
	var bed_center := Vector2(home.position.x + 122.0, home.position.y + 96.0)
	var side := -12.0 if int(person.bed_side) == 0 else 12.0
	person.action = "Going to sleep"
	person.mode = "moving"
	person.sleeping = false
	_route_home(index, bed_center + Vector2(side, 8.0))

func _start_need_action(index: int, need: String) -> void:
	var person: Dictionary = residents[index]
	var home := _home_rect(int(person.home))
	person.sleeping = false
	person.mode = need
	person.action = "Getting a meal" if need == "eat" else "Getting water"
	if need == "rest":
		person.target = home.position + Vector2(198.0, 210.0)
	else:
		person.target = home.position + Vector2(350.0, 152.0)

func _start_neighbor_visit(index: int) -> void:
	var person: Dictionary = residents[index]
	var other_home := 1 - int(person.home)
	var target_home := _home_rect(other_home)
	person.trade_partner = (index + 2) % 4
	person.sleeping = false
	person.mode = "moving"
	person.action = "Visiting the other home"
	person.route_kind = "visit"
	var route: Array[Vector2] = [
		_door_inside(int(person.home)),
		_door_outside(int(person.home)),
		Vector2(house_origins[int(person.home)].x + HOUSE_SIZE.x * 0.5, 866.0),
		Vector2(target_home.position.x + HOUSE_SIZE.x * 0.5, 866.0),
		_door_outside(other_home),
		_door_inside(other_home),
		Vector2(target_home.position.x + 210.0, target_home.position.y + 245.0)
	]
	_set_route(index, route)

func _surplus_cargo() -> String:
	for resource in ["food", "water", "wood"]:
		if int(stocks[resource]) > int(STOCK_TARGETS[resource]) + 1:
			return resource
	return ""

func _start_market_trip(index: int) -> void:
	var person: Dictionary = residents[index]
	var cargo := _surplus_cargo()
	if cargo == "":
		return
	person.cargo = cargo
	person.sleeping = false
	person.mode = "moving"
	person.action = "Selling surplus at market"
	_set_outbound_route(index, market_position + Vector2(-30.0, 22.0), "market")

func _start_work(index: int) -> void:
	var person: Dictionary = residents[index]
	var job := _choose_job(index)
	person.job = job
	person.sleeping = false
	person.mode = "moving"
	var destination := _work_spot(index, job)
	if job == "food":
		person.action = "Working the field"
	elif job == "water":
		person.action = "Collecting water"
	else:
		person.action = "Cutting firewood"
	_set_outbound_route(index, destination, job)

func _work_spot(index: int, job: String) -> Vector2:
	var column := index % 2
	var row := int(index / 2)
	match job:
		"food":
			return Vector2(field_area.position.x + field_area.size.x * (0.28 + float(column) * 0.44), field_area.position.y + field_area.size.y * (0.28 + float(row) * 0.44))
		"water":
			var side := -45.0 if column == 0 else 45.0
			return well_position + Vector2(side, 48.0 + float(row) * 35.0)
		_:
			return Vector2(woodlot_area.position.x + woodlot_area.size.x * (0.35 + float(column) * 0.30), woodlot_area.position.y + woodlot_area.size.y * (0.60 + float(row) * 0.20))

func _door_inside(home_id: int) -> Vector2:
	return Vector2(house_origins[home_id].x + HOUSE_SIZE.x * 0.5, house_origins[home_id].y + 276.0)

func _door_outside(home_id: int) -> Vector2:
	return Vector2(house_origins[home_id].x + HOUSE_SIZE.x * 0.5, house_origins[home_id].y + 307.0)

func _set_route(index: int, points: Array[Vector2]) -> void:
	var person: Dictionary = residents[index]
	person.route = points
	person.route_index = 0
	if not points.is_empty():
		person.target = points[0]

func _set_outbound_route(index: int, destination: Vector2, route_kind: String) -> void:
	var person: Dictionary = residents[index]
	var home_id := int(person.home)
	var door_x: float = house_origins[home_id].x + HOUSE_SIZE.x * 0.5
	var road_x := _work_road_x(route_kind)
	var approach_y := _work_approach_y(route_kind)
	person.route_kind = route_kind
	var route: Array[Vector2] = [
		_door_inside(home_id),
		_door_outside(home_id),
		Vector2(door_x, 866.0),
		Vector2(road_x, 866.0),
		Vector2(road_x, approach_y),
		destination
	]
	_set_route(index, route)

func _route_home(index: int, destination: Vector2) -> void:
	var person: Dictionary = residents[index]
	var home_id := int(person.home)
	var door_x: float = float(house_origins[home_id].x) + HOUSE_SIZE.x * 0.5
	var route: Array[Vector2] = []
	var route_kind := String(person.route_kind)
	if route_kind == "visit":
		var visit_home := 1 - home_id
		var visit_x: float = float(house_origins[visit_home].x) + HOUSE_SIZE.x * 0.5
		route.append(_door_inside(visit_home))
		route.append(_door_outside(visit_home))
		route.append(Vector2(visit_x, 866.0))
		route.append(Vector2(door_x, 866.0))
	else:
		var road_x := _work_road_x(route_kind)
		var approach_y := _work_approach_y(route_kind)
		if String(person.action) == "Going to sleep" and _is_inside_home(person):
			route.append(destination)
		else:
			route.append(Vector2(road_x, person.position.y))
			route.append(Vector2(road_x, approach_y))
			route.append(Vector2(road_x, 866.0))
			route.append(Vector2(door_x, 866.0))
			route.append(_door_outside(home_id))
			route.append(_door_inside(home_id))
			route.append(destination)
	if route_kind == "visit":
		route.append(_door_outside(home_id))
		route.append(_door_inside(home_id))
		route.append(destination)
	_set_route(index, route)

func _work_road_x(route_kind: String) -> float:
	match route_kind:
		"food":
			return field_area.position.x + field_area.size.x * 0.5
		"wood":
			return woodlot_area.position.x + woodlot_area.size.x * 0.5
		"water":
			return well_position.x
		"market":
			return market_position.x
	return 860.0

func _work_approach_y(route_kind: String) -> float:
	match route_kind:
		"food":
			return field_area.end.y + 20.0
		"wood":
			return woodlot_area.end.y + 20.0
		"water":
			return well_position.y + 64.0
		"market":
			return market_position.y + 43.0
	return 410.0

func _work_path_top_y(route_kind: String) -> float:
	match route_kind:
		"food":
			return field_area.end.y
		"wood":
			return woodlot_area.end.y
		"water":
			return well_position.y + 45.0
		"market":
			return market_position.y + 34.0
	return 390.0

func _choose_job(index: int) -> String:
	var food_gap := (float(STOCK_TARGETS.food) - float(stocks.food)) / float(STOCK_TARGETS.food)
	var water_gap := (float(STOCK_TARGETS.water) - float(stocks.water)) / float(STOCK_TARGETS.water)
	var wood_gap := (float(STOCK_TARGETS.wood) - float(stocks.wood)) / float(STOCK_TARGETS.wood)
	var crew := {"food": 0, "water": 0, "wood": 0}
	for resident in residents:
		var action := String(resident.action)
		if String(resident.mode) == "work" or action in ["Working the field", "Collecting water", "Cutting firewood"]:
			var assigned_job := String(resident.job)
			crew[assigned_job] = int(crew[assigned_job]) + 1
	var food_score := food_gap - float(crew.food) * 0.24
	var water_score := water_gap - float(crew.water) * 0.24
	var wood_score := wood_gap - float(crew.wood) * 0.24
	var preferred_job := String(residents[index].preferred_job)
	if preferred_job == "food":
		food_score += 0.14
	elif preferred_job == "water":
		water_score += 0.14
	else:
		wood_score += 0.14
	if food_score >= water_score and food_score >= wood_score:
		return "food"
	if water_score >= wood_score:
		return "water"
	return "wood"

func _arrive_at_destination(index: int) -> void:
	var person: Dictionary = residents[index]
	var mode := String(person.mode)
	if mode == "moving" and String(person.action) == "Going to sleep":
		person.mode = "sleep"
		person.action = "Sleeping"
		person.sleeping = true
		return
	if mode == "home_routine":
		person.timer = 10.0 if String(person.action) == "Washing up" else 16.0
		return
	if mode == "morning":
		person.timer = 3.0 if String(person.action) in ["Waking up spouse", "Waking up"] else (18.0 if String(person.action) == "Preparing breakfast" else 12.0)
		return
	if mode == "moving" and (String(person.action) == "Returning home" or String(person.action) == "Heading home"):
		var arrived_from_work := String(person.action) == "Returning home"
		person.mode = "idle"
		person.action = "At home"
		person.decision_delay = 10.0
		if arrived_from_work:
			_set_couple_greeting(index)
		return
	if mode == "moving" and String(person.action) == "Selling surplus at market":
		var cargo := String(person.cargo)
		if cargo != "" and int(stocks[cargo]) > int(STOCK_TARGETS[cargo]) + 1:
			stocks[cargo] -= 1
			person.wallet = int(person.wallet) + 3
			_log_event("%s sells surplus %s." % [String(person.name), cargo])
		else:
			_log_event("The market has no surplus %s to buy." % cargo)
		person.mode = "sell"
		person.action = "At market"
		person.timer = 6.0
		return
	if mode == "eat":
		if int(stocks.food) > 0:
			stocks.food -= 1
			person.hunger = maxf(0.0, float(person.hunger) - 63.0)
			_log_event("%s eats at home." % String(person.name))
		person.action = "Eating"
		person.timer = 8.0
	elif mode == "drink":
		if int(stocks.water) > 0:
			stocks.water -= 1
			person.thirst = maxf(0.0, float(person.thirst) - 76.0)
		person.action = "Drinking"
		person.timer = 6.0
	elif mode == "rest":
		person.action = "Resting indoors"
		person.timer = 22.0
	elif mode == "home_routine":
		person.timer = 10.0 if String(person.action) == "Washing up" else 16.0
	elif mode == "moving":
		if String(person.action) == "Visiting the other home":
			person.action = "Talking with neighbors"
			person.mode = "visit"
			person.timer = 20.0
			person.speech = "Nice to see you."
			person.speech_timer = 5.0
		else:
			person.action = "Working"
			person.mode = "work"
			person.timer = 26.0

func _finish_activity(index: int) -> void:
	var person: Dictionary = residents[index]
	var mode := String(person.mode)
	if mode == "work":
		var job := String(person.job)
		if job == "food":
			stocks.food += 3
			_log_event("%s brings in food." % String(person.name))
		elif job == "water":
			stocks.water += 3
			_log_event("%s fills the water store." % String(person.name))
		else:
			stocks.wood += 2
			_log_event("%s adds firewood." % String(person.name))
		person.wallet = int(person.wallet) + 2
		person.action = "Returning home"
		person.mode = "moving"
		var home := _home_rect(int(person.home))
		_route_home(index, Vector2(home.position.x + HOUSE_SIZE.x * 0.5, home.position.y + 250.0))
	elif mode == "visit":
		var partner_index := int(person.trade_partner)
		if partner_index >= 0 and partner_index < residents.size() and int(stocks.food) > 0:
			var partner: Dictionary = residents[partner_index]
			if int(partner.wallet) > 0:
				partner.wallet = int(partner.wallet) - 1
				person.wallet = int(person.wallet) + 1
				stocks.food -= 1
				_log_event("%s trades a meal with %s." % [String(person.name), String(partner.name)])
		person.social = 0.0
		person.speech = ""
		person.speech_timer = 0.0
		person.action = "Heading home"
		person.mode = "moving"
		var home := _home_rect(int(person.home))
		_route_home(index, Vector2(home.position.x + HOUSE_SIZE.x * 0.5, home.position.y + 250.0))
	elif mode == "sleep":
		person.action = "Sleeping"
		person.sleeping = true
		person.timer = 0.0
	elif mode == "sell":
		var cargo := String(person.cargo)
		if cargo != "" and int(stocks[cargo]) > int(STOCK_TARGETS[cargo]) + 1:
			stocks[cargo] -= 1
			person.wallet = int(person.wallet) + 3
			_log_event("%s sells surplus %s." % [String(person.name), cargo])
		person.cargo = ""
		person.action = "Returning home"
		person.mode = "moving"
		var home := _home_rect(int(person.home))
		_route_home(index, Vector2(home.position.x + HOUSE_SIZE.x * 0.5, home.position.y + 250.0))
	elif mode == "eat" or mode == "drink" or mode == "rest":
		person.mode = "idle"
		person.action = "At home"
		person.decision_delay = 10.0
	elif mode == "home_routine":
		person.mode = "idle"
		person.action = "At home"
		person.decision_delay = 20.0
	elif mode == "morning":
		var action := String(person.action)
		var home_id := int(person.home)
		var home := _home_rect(home_id)
		if action == "Waking up spouse":
			person.action = "Preparing breakfast"
			person.target = home.position + Vector2(370.0, 132.0)
		elif action == "Waking up":
			person.action = "Getting ready"
			person.target = home.position + Vector2(370.0, 205.0)
		elif action == "Preparing breakfast":
			var partner_index := home_id * 2 + (1 if index == home_id * 2 else 0)
			if int(stocks.food) > 0:
				stocks.food -= 1
				person.hunger = maxf(0.0, float(person.hunger) - 28.0)
				residents[partner_index].hunger = maxf(0.0, float(residents[partner_index].hunger) - 28.0)
				_log_event("%s makes breakfast for the household." % String(person.name))
				person.speech = "Breakfast is ready."
				residents[partner_index].speech = "Coming!"
				residents[partner_index].speech_timer = 5.0
				person.speech_timer = 5.0
			else:
				_log_event("There is no food left for breakfast.")
			person.mode = "idle"
			person.action = "At home"
			person.decision_delay = 24.0
		else:
			person.mode = "idle"
			person.action = "At home"
			person.decision_delay = 24.0
	elif mode == "visit":
		person.speech = ""
		person.speech_timer = 0.0
		person.mode = "idle"
		person.action = "At home"
		person.decision_delay = 10.0
	elif mode == "idle":
		person.action = "At home"
	else:
		person.mode = "idle"
		person.action = "At home"

func _set_couple_greeting(index: int) -> void:
	var partner_index := index + 1 if index % 2 == 0 else index - 1
	if partner_index < 0 or partner_index >= residents.size():
		return
	var person: Dictionary = residents[index]
	var partner: Dictionary = residents[partner_index]
	if int(partner.home) != int(person.home) or bool(partner.sleeping) or not _is_inside_home(partner):
		return
	var lines: Array[String] = ["How was work?", "I saved you dinner.", "Good to see you.", "Long day today."]
	person.speech = lines[randi_range(0, lines.size() - 1)]
	person.speech_timer = 5.0
	partner.speech = "I am home now." if String(person.action) == "Returning home" else "Come in, sit down."
	partner.speech_timer = 5.0

func _home_rect(home_id: int) -> Rect2:
	return Rect2(house_origins[home_id], HOUSE_SIZE)

func _is_inside_home(person: Dictionary) -> bool:
	var home := _home_rect(int(person.home))
	return home.grow(12.0).has_point(person.position)

func _update_camera(force: bool = false) -> void:
	if camera == null:
		return
	if layout_mode:
		camera.zoom = Vector2.ONE * 0.64
		camera.global_position = _project_ground_point(WORLD_SIZE * 0.5)
		return
	var focus := selected_home
	if auto_camera:
		var active_person := -1
		for i in range(residents.size()):
			var action := String(residents[i].action)
			if action != "Sleeping" and action != "At home":
				active_person = i
				break
		if active_person >= 0:
			focus = int(residents[active_person].home)
		else:
			focus = int(floor(sim_minutes / 240.0)) % 2
	var home := _home_rect(focus)
	var observer: Dictionary = residents[focus * 2]
	for i in range(residents.size()):
		if int(residents[i].home) == focus and not bool(residents[i].sleeping):
			observer = residents[i]
			if String(observer.action) != "At home":
				break
	var inside := _is_inside_home(observer)
	var desired_zoom := 1.72 if inside else 0.92
	var home_center := home.get_center()
	var desired_position := home_center if inside else home_center.lerp(observer.position, 0.42)
	camera.zoom = Vector2.ONE * desired_zoom
	if force:
		camera.global_position = _project_ground_point(desired_position)
	else:
		camera.global_position = camera.global_position.lerp(_project_ground_point(desired_position), 0.08)

func _project_ground_point(point: Vector2) -> Vector2:
	return Vector2(point.x, point.y * GROUND_DEPTH_SCALE)

func _toggle_layout_mode() -> void:
	if layout_mode:
		layout_mode = false
		paused = paused_before_layout
		button_layout.text = "EDIT MAP"
		_save_layout()
		_update_camera(true)
	else:
		paused_before_layout = paused
		paused = true
		layout_mode = true
		button_layout.text = "DONE"
		_update_camera(true)
	_update_button_states()
	_set_layout_controls()
	_refresh_ui()
	queue_redraw()

func _set_layout_controls() -> void:
	for button in [button_home_one, button_home_two, button_auto, button_pause]:
		button.disabled = layout_mode
	for button in speed_buttons:
		button.disabled = layout_mode
	button_reset_layout.visible = layout_mode

func _reset_layout() -> void:
	var default_houses: Array[Vector2] = [Vector2(170, 530), Vector2(1130, 530)]
	for home_id in range(2):
		var previous: Vector2 = house_origins[home_id]
		_shift_people_with_house(home_id, Rect2(previous, HOUSE_SIZE).grow(12.0), default_houses[home_id] - previous)
		house_origins[home_id] = default_houses[home_id]
	var default_field := Rect2(315, 160, 350, 230)
	var old_field := field_area
	field_area = default_field
	_shift_people_with_site("food", old_field, field_area.position - old_field.position)
	var default_woodlot := Rect2(1390, 145, 265, 245)
	var old_woodlot := woodlot_area
	woodlot_area = default_woodlot
	_shift_people_with_site("wood", old_woodlot, woodlot_area.position - old_woodlot.position)
	var old_well_bounds := _layout_bounds("well", 0, well_position)
	well_position = Vector2(900, 360)
	_shift_people_with_site("water", old_well_bounds, well_position - old_well_bounds.get_center())
	var old_market_bounds := _layout_bounds("market", 0, market_position)
	market_position = Vector2(900, 475)
	_shift_people_with_site("market", old_market_bounds, market_position - old_market_bounds.get_center())
	_save_layout()
	_update_camera(true)
	_refresh_ui()
	queue_redraw()

func _layout_event_world_position(event_position: Vector2) -> Vector2:
	var projected_position := get_canvas_transform().affine_inverse() * event_position
	projected_position.y /= GROUND_DEPTH_SCALE
	return projected_position

func _unhandled_input(event: InputEvent) -> void:
	if not layout_mode:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var mouse_position := _layout_event_world_position(event.position)
			dragged_layout_object = _layout_object_at(mouse_position)
			if not dragged_layout_object.is_empty():
				layout_drag_offset = Vector2(dragged_layout_object.position) - mouse_position
				get_viewport().set_input_as_handled()
		else:
			var release_mouse := _layout_event_world_position(event.position)
			if not dragged_layout_object.is_empty():
				var kind := String(dragged_layout_object.kind)
				var index := int(dragged_layout_object.index)
				var proposed := _snap_layout_position(_clamp_layout_position(kind, release_mouse + layout_drag_offset))
				var blocked := _layout_position_overlaps(kind, index, proposed)
				if not blocked:
					_apply_layout_position(kind, index, proposed)
				dragged_layout_object.clear()
				_save_layout()
				queue_redraw()
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and not dragged_layout_object.is_empty():
		var kind := String(dragged_layout_object.kind)
		var index := int(dragged_layout_object.index)
		var proposed := _snap_layout_position(_clamp_layout_position(kind, _layout_event_world_position(event.position) + layout_drag_offset))
		if not _layout_position_overlaps(kind, index, proposed):
			_apply_layout_position(kind, index, proposed)
			_update_camera(true)
			queue_redraw()
		get_viewport().set_input_as_handled()

func _layout_object_at(point: Vector2) -> Dictionary:
	for home_id in range(2):
		if _home_rect(home_id).has_point(point):
			return {"kind": "house", "index": home_id, "position": house_origins[home_id]}
	if field_area.has_point(point):
		return {"kind": "field", "index": 0, "position": field_area.position}
	if woodlot_area.has_point(point):
		return {"kind": "woodlot", "index": 0, "position": woodlot_area.position}
	if Rect2(well_position - Vector2(48.0, 56.0), Vector2(96.0, 112.0)).has_point(point):
		return {"kind": "well", "index": 0, "position": well_position}
	if Rect2(market_position - Vector2(58.0, 44.0), Vector2(116.0, 88.0)).has_point(point):
		return {"kind": "market", "index": 0, "position": market_position}
	return {}

func _snap_layout_position(point: Vector2) -> Vector2:
	return Vector2(roundf(point.x / 16.0) * 16.0, roundf(point.y / 16.0) * 16.0)

func _clamp_layout_position(kind: String, point: Vector2) -> Vector2:
	match kind:
		"house":
			return Vector2(clampf(point.x, 24.0, WORLD_SIZE.x - HOUSE_SIZE.x - 24.0), clampf(point.y, 160.0, 535.0))
		"field":
			return Vector2(clampf(point.x, 40.0, WORLD_SIZE.x - field_area.size.x - 40.0), clampf(point.y, 40.0, 845.0 - field_area.size.y - 16.0))
		"woodlot":
			return Vector2(clampf(point.x, 40.0, WORLD_SIZE.x - woodlot_area.size.x - 40.0), clampf(point.y, 40.0, 845.0 - woodlot_area.size.y - 16.0))
		"well":
			return Vector2(clampf(point.x, 64.0, WORLD_SIZE.x - 64.0), clampf(point.y, 80.0, 760.0))
		"market":
			return Vector2(clampf(point.x, 64.0, WORLD_SIZE.x - 64.0), clampf(point.y, 80.0, 760.0))
	return point

func _layout_bounds(kind: String, index: int, point: Vector2) -> Rect2:
	match kind:
		"house":
			return Rect2(point, HOUSE_SIZE)
		"field":
			return Rect2(point, field_area.size)
		"woodlot":
			return Rect2(point, woodlot_area.size)
		"well":
			return Rect2(point - Vector2(48.0, 56.0), Vector2(96.0, 112.0))
		"market":
			return Rect2(point - Vector2(58.0, 44.0), Vector2(116.0, 88.0))
	return Rect2(point, Vector2.ZERO)

func _layout_position_overlaps(kind: String, index: int, point: Vector2) -> bool:
	var candidate := _layout_bounds(kind, index, point).grow(8.0)
	for home_id in range(2):
		if kind == "house" and index == home_id:
			continue
		if candidate.intersects(Rect2(house_origins[home_id], HOUSE_SIZE)):
			return true
	if kind != "field" and candidate.intersects(field_area):
		return true
	if kind != "woodlot" and candidate.intersects(woodlot_area):
		return true
	if kind != "well" and candidate.intersects(_layout_bounds("well", 0, well_position)):
		return true
	if kind != "market" and candidate.intersects(_layout_bounds("market", 0, market_position)):
		return true
	return false

func _apply_layout_position(kind: String, index: int, point: Vector2) -> void:
	var previous := Vector2.ZERO
	var old_bounds := Rect2()
	match kind:
		"house":
			previous = house_origins[index]
			old_bounds = Rect2(previous, HOUSE_SIZE).grow(12.0)
			house_origins[index] = point
			_shift_people_with_house(index, old_bounds, point - previous)
		"field":
			previous = field_area.position
			old_bounds = field_area
			field_area.position = point
			_shift_people_with_site("food", old_bounds, point - previous)
		"woodlot":
			previous = woodlot_area.position
			old_bounds = woodlot_area
			woodlot_area.position = point
			_shift_people_with_site("wood", old_bounds, point - previous)
		"well":
			previous = well_position
			old_bounds = _layout_bounds("well", 0, previous)
			well_position = point
			_shift_people_with_site("water", old_bounds, point - previous)
		"market":
			previous = market_position
			old_bounds = _layout_bounds("market", 0, previous)
			market_position = point
			_shift_people_with_site("market", old_bounds, point - previous)
	if not dragged_layout_object.is_empty():
		dragged_layout_object.position = point

func _shift_people_with_house(home_id: int, old_bounds: Rect2, offset: Vector2) -> void:
	for resident_index in range(residents.size()):
		var person: Dictionary = residents[resident_index]
		var position: Vector2 = person.position
		if old_bounds.has_point(position):
			person.position = position + offset
			person.target = Vector2(person.target) + offset
			var route: Array = person.route
			for point_index in range(route.size()):
				route[point_index] = Vector2(route[point_index]) + offset
			person.route = route
		elif int(person.home) == home_id and String(person.action) in ["Returning home", "Heading home", "Going to sleep"]:
			var home := _home_rect(home_id)
			_route_home(resident_index, Vector2(home.position.x + HOUSE_SIZE.x * 0.5, home.position.y + 250.0))

func _shift_people_with_site(route_kind: String, old_bounds: Rect2, offset: Vector2) -> void:
	var actions := {
		"food": "Working the field",
		"water": "Collecting water",
		"wood": "Cutting firewood",
		"market": "Selling surplus at market"
	}
	for person in residents:
		if String(person.route_kind) != route_kind:
			continue
		if String(person.mode) == "work" or String(person.mode) == "sell":
			if old_bounds.grow(40.0).has_point(person.position):
				person.position = Vector2(person.position) + offset
				person.target = Vector2(person.target) + offset
		elif String(person.mode) == "moving" and String(person.action) == String(actions[route_kind]):
			var route: Array = person.route
			if route.size() >= 3:
				var branch_index := route.size() - 3
				route[branch_index] = Vector2(route[branch_index]) + Vector2(offset.x, 0.0)
				route[branch_index + 1] = Vector2(route[branch_index + 1]) + offset
				route[branch_index + 2] = Vector2(route[branch_index + 2]) + offset
				person.route = route
				var route_index := int(person.route_index)
				if route_index >= branch_index:
					person.target = route[route_index]

func _select_home(home_id: int) -> void:
	selected_home = home_id
	auto_camera = false
	_update_button_states()
	_update_camera(true)

func _toggle_auto_camera() -> void:
	auto_camera = not auto_camera
	_update_button_states()
	_update_camera(true)

func _toggle_pause() -> void:
	paused = not paused
	button_pause.text = "RESUME" if paused else "PAUSE"
	_update_button_states()

func _set_speed(value: float) -> void:
	sim_speed = value
	var speed_values: Array[float] = [1.0, 2.0, 4.0]
	for i in range(speed_buttons.size()):
		var selected: bool = speed_values[i] == value
		_set_button_active(speed_buttons[i], selected)

func _update_button_states() -> void:
	_set_button_active(button_home_one, not auto_camera and selected_home == 0)
	_set_button_active(button_home_two, not auto_camera and selected_home == 1)
	_set_button_active(button_auto, auto_camera)
	_set_button_active(button_layout, layout_mode)
	_set_button_active(button_pause, paused)

func _set_button_active(button: Button, active: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#52634d") if active else Color("#222a25")
	style.border_color = Color("#667660")
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	button.add_theme_stylebox_override("normal", style)

func _refresh_ui() -> void:
	if ui_clock == null:
		return
	var hour := int(sim_minutes / 60.0)
	var minute := int(fmod(sim_minutes, 60.0))
	var period := "AM" if hour < 12 else "PM"
	var hour_12 := hour % 12
	if hour_12 == 0:
		hour_12 = 12
	ui_clock.text = "DAY %d   %02d:%02d %s" % [day_number, hour_12, minute, period]
	ui_stores.text = "FOOD  %d     WATER  %d     FIREWOOD  %d     COINS  %d" % [
		int(stocks.food), int(stocks.water), int(stocks.wood), _total_coins()
	]
	var focus_name := "HOME 01" if selected_home == 0 else "HOME 02"
	if layout_mode:
		ui_status.text = "EDIT MAP   /   DRAG TO MOVE   /   DONE TO RESUME"
	else:
		ui_status.text = ("AUTO VIEW" if auto_camera else focus_name) + ("   /   PAUSED" if paused else "")
	var lines: Array[String] = []
	for person in residents:
		lines.append("%s   %s   H %02d  T %02d  E %02d   %d coins" % [
			String(person.name), String(person.action),
			int(person.hunger), int(person.thirst), int(person.energy), int(person.wallet)
		])
	ui_residents.text = "\n".join(lines)
	ui_events.text = "\n".join(event_messages)

func _total_coins() -> int:
	var total := 0
	for person in residents:
		total += int(person.wallet)
	return total

func _log_event(message: String) -> void:
	event_messages.push_front(message)
	while event_messages.size() > 5:
		event_messages.pop_back()

func _seed_terrain_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 820415
	var tones: Array[Color] = [Color("#718867"), Color("#82966f"), Color("#879a73"), Color("#687f61")]
	for i in range(520):
		var point := Vector2(rng.randi_range(24, int(WORLD_SIZE.x - 24)), rng.randi_range(24, int(WORLD_SIZE.y - 24)))
		terrain_details.append({
			"position": point,
			"tone": tones[rng.randi_range(0, tones.size() - 1)],
			"kind": rng.randi_range(0, 2),
			"size": rng.randi_range(2, 5)
		})

func _draw() -> void:
	_set_ground_draw_transform()
	_draw_terrain()
	_draw_work_areas()
	for home_id in range(2):
		_draw_home(home_id)
	_draw_market()
	for resident_index in range(residents.size()):
		_draw_resident(residents[resident_index], resident_index)
	_draw_night_tint()
	_draw_evening_lights()
	if layout_mode:
		_draw_layout_guides()
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _set_ground_draw_transform() -> void:
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(0.0, GROUND_DEPTH_SCALE), Vector2.ZERO))

func _draw_terrain() -> void:
	draw_rect(Rect2(-100, -100, WORLD_SIZE.x + 200, WORLD_SIZE.y + 200), Color("#778b6b"))
	for detail in terrain_details:
		var point: Vector2 = detail.position
		var tone: Color = detail.tone
		var size := float(detail.size)
		match int(detail.kind):
			0:
				draw_rect(Rect2(point, Vector2(size, 2.0)), tone)
				draw_rect(Rect2(point + Vector2(2.0, -3.0), Vector2(2.0, 3.0)), tone.lightened(0.08))
			1:
				draw_rect(Rect2(point, Vector2(size + 2.0, 2.0)), tone.darkened(0.04))
			2:
				draw_rect(Rect2(point, Vector2(2.0, 2.0)), tone.lightened(0.05))
	# The street and its house approaches stay connected as the layout changes.
	draw_rect(Rect2(0, 845, WORLD_SIZE.x, 42), Color("#c3b28e"))
	for home_id in range(2):
		var door_x: float = house_origins[home_id].x + HOUSE_SIZE.x * 0.5
		var house_bottom: float = house_origins[home_id].y + HOUSE_SIZE.y
		draw_rect(Rect2(door_x - 25.0, house_bottom - 3.0, 50.0, 866.0 - house_bottom + 3.0), Color("#b7a47f"))
	# Each work lane follows its destination when moved in Edit Map.
	for route_kind in ["food", "wood", "water", "market"]:
		var road_x := _work_road_x(route_kind)
		var top_y := _work_path_top_y(route_kind)
		draw_rect(Rect2(road_x - 24.0, top_y, 48.0, 866.0 - top_y), Color("#b7a47f"))
		draw_rect(Rect2(road_x - 21.0, top_y, 2.0, 866.0 - top_y), Color("#c9b793"))
	# Small scattered stones and worn earth make the roads read as village tracks, not marked lanes.
	for stone in range(44):
		var x := float((stone * 157 + 29) % int(WORLD_SIZE.x - 8))
		var y := 849.0 + float((stone * 19) % 35)
		var width := 3.0 + float(stone % 3)
		var stone_color := Color("#ab9a79") if stone % 2 == 0 else Color("#d1c09d")
		draw_rect(Rect2(x, y, width, 2.0), stone_color)
		draw_rect(Rect2(x + 1.0, y, maxf(1.0, width - 2.0), 1.0), Color("#dfd0ad"))
	for route_kind in ["food", "wood", "water", "market"]:
		var road_x := _work_road_x(route_kind)
		var top_y := _work_path_top_y(route_kind)
		var path_height := maxf(1.0, 866.0 - top_y)
		for stone in range(18):
			var y := top_y + float((stone * 71) % int(path_height))
			var x := road_x - 20.0 + float((stone * 29) % 40)
			var stone_tone := Color("#c5b18a") if stone % 2 == 0 else Color("#ad9a78")
			draw_rect(Rect2(x, y, 3.0, 4.0), stone_tone)
	# A short landing carries each doorstep into the street.
	for home_id in range(2):
		var door_x: float = house_origins[home_id].x + HOUSE_SIZE.x * 0.5
		var house_bottom: float = house_origins[home_id].y + HOUSE_SIZE.y
		draw_rect(Rect2(door_x - 25.0, house_bottom - 3.0, 50.0, 18.0), Color("#b6a27e"))
		draw_rect(Rect2(door_x - 18.0, house_bottom + 2.0, 36.0, 7.0), Color("#cabb98"))
	# A few worn grass edges soften the broad packed-earth junction.
	for tuft in [Vector2(790, 475), Vector2(795, 492), Vector2(918, 478), Vector2(920, 500), Vector2(786, 690), Vector2(918, 726)]:
		draw_rect(Rect2(tuft, Vector2(6, 2)), Color("#82966e"))
	# Trees and stones frame the settlement
	for point in [Vector2(80, 180), Vector2(120, 335), Vector2(740, 130), Vector2(1000, 165), Vector2(1700, 200), Vector2(1670, 420), Vector2(85, 675), Vector2(1660, 685)]:
		_draw_tree(point)

func _draw_night_tint() -> void:
	var hour := sim_minutes / 60.0
	var amount := 0.0
	if hour >= 21.0 or hour < 5.0:
		amount = 0.30
	elif hour >= 18.0:
		amount = lerpf(0.0, 0.30, (hour - 18.0) / 3.0)
	elif hour < 7.0:
		amount = lerpf(0.30, 0.0, (hour - 5.0) / 2.0)
	if amount > 0.0:
		draw_rect(Rect2(-100, -100, WORLD_SIZE.x + 200, WORLD_SIZE.y + 200), Color(0.07, 0.10, 0.19, amount))

func _draw_evening_lights() -> void:
	var hour := int(sim_minutes / 60.0)
	if hour < 18 and hour >= 6:
		return
	for home_id in range(2):
		var home := _home_rect(home_id)
		var window := home.position + Vector2(78.0, 64.0)
		var hearth := home.position + Vector2(411.0, 130.0)
		# Warm light sits inside the bedroom window and at the hearth after dusk.
		draw_rect(Rect2(window + Vector2(-4.0, -4.0), Vector2(94.0, 54.0)), Color(0.93, 0.69, 0.36, 0.08))
		draw_rect(Rect2(window + Vector2(5.0, 5.0), Vector2(76.0, 38.0)), Color(0.96, 0.76, 0.44, 0.16))
		draw_rect(Rect2(hearth + Vector2(-8.0, -7.0), Vector2(38.0, 31.0)), Color(0.92, 0.55, 0.24, 0.12))
		draw_rect(Rect2(hearth + Vector2(6.0, 7.0), Vector2(16.0, 13.0)), Color("#e9a34e"))
		draw_rect(Rect2(hearth + Vector2(10.0, 3.0), Vector2(8.0, 10.0)), Color("#f0c66d"))

func _draw_work_areas() -> void:
	# Furrowed crop field
	draw_rect(Rect2(field_area.position - Vector2(10, 10), field_area.size + Vector2(20, 20)), Color("#67543c"))
	draw_rect(field_area, Color("#94774e"))
	# Low split-rail edging gives the crop plot a clear, hand-built boundary.
	for post in range(11):
		var x := field_area.position.x - 13.0 + float(post) * 37.0
		draw_rect(Rect2(x, field_area.position.y - 15.0, 4.0, 10.0), Color("#73543a"))
		draw_rect(Rect2(x, field_area.end.y + 5.0, 4.0, 10.0), Color("#73543a"))
		if post < 10:
			draw_rect(Rect2(x + 3.0, field_area.position.y - 12.0, 34.0, 3.0), Color("#9a7650"))
			draw_rect(Rect2(x + 3.0, field_area.end.y + 8.0, 34.0, 3.0), Color("#9a7650"))
	for row in range(6):
		var y := field_area.position.y + 18 + row * 32
		draw_line(Vector2(field_area.position.x, y), Vector2(field_area.end.x, y), Color("#c09a64"), 4.0)
		for column in range(8):
			var x := field_area.position.x + 18 + column * 40
			_draw_crop(Vector2(x, y - 13), row + column)
	# Woodlot and stacked logs
	var wood_origin := woodlot_area.position
	var wood_end := woodlot_area.end
	for point in [wood_origin + Vector2(45, 50), wood_origin + Vector2(120, 15), wood_origin + Vector2(195, 60), wood_origin + Vector2(70, 155), wood_origin + Vector2(200, 185)]:
		_draw_tree(point)
	draw_rect(Rect2(wood_origin.x + 25.0, wood_end.y - 20.0, 155.0, 25.0), Color("#604a34"))
	for log_index in range(5):
		draw_rect(Rect2(wood_origin.x + 35.0 + log_index * 27.0, wood_end.y - 17.0, 21, 15), Color("#9b754d"))
		draw_rect(Rect2(wood_origin.x + 38.0 + log_index * 27.0, wood_end.y - 15.0, 4, 10), Color("#c29a67"))
	# Well
	draw_rect(Rect2(well_position - Vector2(32, 27), Vector2(64, 57)), Color("#564d3c"))
	draw_rect(Rect2(well_position - Vector2(23, 18), Vector2(46, 38)), Color("#42696a"))
	draw_rect(Rect2(well_position - Vector2(27, 23), Vector2(54, 7)), Color("#c1ad83"))
	draw_line(well_position + Vector2(-18, -45), well_position + Vector2(-18, -17), Color("#584530"), 6.0)
	draw_line(well_position + Vector2(18, -45), well_position + Vector2(18, -17), Color("#584530"), 6.0)
	draw_line(well_position + Vector2(-20, -44), well_position + Vector2(20, -44), Color("#876a49"), 5.0)
	# Berry bushes sit beside the field wherever it is placed.
	for point in [field_area.position + Vector2(field_area.size.x + 55.0, 65.0), field_area.position + Vector2(field_area.size.x + 95.0, 115.0), field_area.position + Vector2(field_area.size.x + 40.0, 160.0), field_area.position + Vector2(field_area.size.x + 90.0, 185.0)]:
		_draw_bush(point)
	# A timber chopping block and scattered chips make the wood worksite readable.
	draw_rect(Rect2(wood_origin.x + 240.0, wood_origin.y + 202.0, 34, 13), Color("#6d5037"))
	draw_rect(Rect2(wood_origin.x + 244.0, wood_origin.y + 200.0, 26, 10), Color("#a17a4e"))
	draw_rect(Rect2(wood_origin.x + 248.0, wood_origin.y + 202.0, 4, 6), Color("#d2b27d"))
	for chip in [wood_origin + Vector2(232, 220), wood_origin + Vector2(276, 211), wood_origin + Vector2(238, 197)]:
		draw_rect(Rect2(chip, Vector2(5, 2)), Color("#d0af78"))

func _draw_home(home_id: int) -> void:
	var home := _home_rect(home_id)
	var tint := Color("#ffffff") if home_id == 0 else Color("#f3f1e9")
	draw_texture_rect(HOME_INTERIOR, home, false, tint)
	if not layout_mode:
		var font := ThemeDB.fallback_font
		var title_position := Vector2(home.position.x + 173.0, home.position.y - 19.0)
		draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(0.0, 1.0 / GROUND_DEPTH_SCALE), _project_ground_point(title_position)))
		draw_string(font, Vector2.ZERO, "HOME 0%d" % (home_id + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f3ead0"))
		_set_ground_draw_transform()

func _draw_market() -> void:
	if not layout_mode and (int(sim_minutes / 60.0) < 8 or int(sim_minutes / 60.0) >= 18):
		return
	draw_rect(Rect2(market_position - Vector2(44, 16), Vector2(88, 44)), Color("#654c36"))
	draw_rect(Rect2(market_position - Vector2(51, 27), Vector2(102, 14)), Color("#8c5447"))
	draw_rect(Rect2(market_position - Vector2(36, 13), Vector2(72, 35)), Color("#c9b27e"))
	draw_rect(Rect2(market_position + Vector2(-8, -8), Vector2(16, 21)), Color("#edc24e"))
	if not layout_mode:
		draw_string(ThemeDB.fallback_font, market_position + Vector2(-44, 43), "TRADER", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f4ead3"))

func _draw_layout_guides() -> void:
	var objects: Array[Dictionary] = []
	for home_id in range(2):
		objects.append({"kind": "house", "index": home_id, "position": house_origins[home_id], "label": "HOME 0%d" % (home_id + 1)})
	objects.append({"kind": "field", "index": 0, "position": field_area.position, "label": "FIELD"})
	objects.append({"kind": "woodlot", "index": 0, "position": woodlot_area.position, "label": "WOODLOT"})
	objects.append({"kind": "well", "index": 0, "position": well_position, "label": "WELL"})
	objects.append({"kind": "market", "index": 0, "position": market_position, "label": "TRADER"})
	for item in objects:
		var kind := String(item.kind)
		var index := int(item.index)
		var bounds := _layout_bounds(kind, index, Vector2(item.position))
		var selected := not dragged_layout_object.is_empty() and String(dragged_layout_object.kind) == kind and int(dragged_layout_object.index) == index
		var guide_color := Color("#f0d58f") if selected else Color("#d6d1b5")
		draw_rect(bounds, guide_color, false, 2.0)
		draw_string(ThemeDB.fallback_font, bounds.position + Vector2(3.0, -5.0), String(item.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, guide_color)

func _draw_tree(point: Vector2) -> void:
	draw_rect(Rect2(point + Vector2(-16, 13), Vector2(34, 9)), Color("#526a4d"))
	draw_rect(Rect2(point + Vector2(-4, 8), Vector2(10, 31)), Color("#76563b"))
	draw_rect(Rect2(point + Vector2(-23, -13), Vector2(45, 37)), Color("#365943"))
	draw_rect(Rect2(point + Vector2(-15, -22), Vector2(33, 40)), Color("#4a704d"))
	draw_rect(Rect2(point + Vector2(-5, -28), Vector2(22, 24)), Color("#5c8052"))
	draw_rect(Rect2(point + Vector2(-13, -16), Vector2(7, 6)), Color("#81905d"))
	draw_rect(Rect2(point + Vector2(4, -23), Vector2(7, 5)), Color("#829260"))
	draw_rect(Rect2(point + Vector2(14, -7), Vector2(6, 7)), Color("#718956"))

func _draw_crop(point: Vector2, variant: int) -> void:
	var green := Color("#65834d") if variant % 2 == 0 else Color("#78935a")
	draw_rect(Rect2(point + Vector2(-3, -7), Vector2(6, 15)), green)
	draw_rect(Rect2(point + Vector2(-8, -5), Vector2(7, 5)), Color("#8da86a"))
	draw_rect(Rect2(point + Vector2(2, -9), Vector2(8, 5)), Color("#92a96d"))
	if variant % 4 == 0:
		draw_rect(Rect2(point + Vector2(-1, -12), Vector2(3, 4)), Color("#d0b967"))

func _draw_bush(point: Vector2) -> void:
	draw_rect(Rect2(point + Vector2(-18, 7), Vector2(38, 8)), Color("#465d40"))
	draw_rect(Rect2(point + Vector2(-14, -6), Vector2(30, 18)), Color("#4d7448"))
	draw_rect(Rect2(point + Vector2(-8, -12), Vector2(20, 13)), Color("#668b54"))
	draw_rect(Rect2(point + Vector2(-4, -7), Vector2(4, 4)), Color("#b77552"))
	draw_rect(Rect2(point + Vector2(8, 1), Vector2(4, 4)), Color("#b77552"))

func _draw_resident(person: Dictionary, resident_index: int) -> void:
	var p: Vector2 = person.position
	var facing := -1.0 if float(person.facing_x) < 0.0 else 1.0
	draw_set_transform_matrix(Transform2D(
		Vector2(facing, 0.0),
		Vector2(0.0, 1.0 / GROUND_DEPTH_SCALE),
		_project_ground_point(p)
	))
	if bool(person.sleeping):
		# From above, the sleeper is tucked under a quilt with only their face showing.
		draw_rect(Rect2(Vector2(-19, -34), Vector2(38, 39)), Color("#514335"))
		draw_rect(Rect2(Vector2(-16, -32), Vector2(32, 34)), Color("#65736b"))
		draw_rect(Rect2(Vector2(-14, -30), Vector2(28, 29)), Color("#879184"))
		draw_rect(Rect2(Vector2(-12, -40), Vector2(24, 10)), Color("#d1c4a5"))
		draw_rect(Rect2(Vector2(-8, -38), Vector2(16, 6)), Color("#e1d7c2"))
		draw_rect(Rect2(Vector2(-4, -35), Vector2(8, 3)), Color("#d5aa5a"))
		draw_rect(Rect2(Vector2(-12, -20), Vector2(24, 2)), Color("#a9b09a"))
		draw_rect(Rect2(Vector2(-2, -10), Vector2(4, 3)), Color("#758276"))
	else:
		var walking := String(person.mode) == "moving" or p.distance_to(person.target) > 3.0
		var frame := 1 if walking and int(floor(float(person.step) * 1.5)) % 2 == 0 else 0
		var atlas_x := float(resident_index * 2 + frame) * 32.0
		draw_texture_rect_region(
			RESIDENT_ATLAS,
			Rect2(Vector2(-16, -48), Vector2(32, 48)),
			Rect2(atlas_x, 0.0, 32.0, 48.0)
		)
		if String(person.mode) == "work":
			_draw_work_prop(person)
		elif String(person.mode) == "home_routine" or String(person.mode) == "morning":
			_draw_home_activity(person)
	var font := ThemeDB.fallback_font
	if bool(person.sleeping):
		draw_string(font, Vector2(17, -31), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#30382f"))
		draw_string(font, Vector2(16, -32), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#e2ddc7"))
	draw_string(font, Vector2(-33, -47), String(person.name), HORIZONTAL_ALIGNMENT_LEFT, 76, 12, Color("#30382f"))
	draw_string(font, Vector2(-34, -48), String(person.name), HORIZONTAL_ALIGNMENT_LEFT, 76, 12, Color("#eee8d7"))
	if String(person.speech) != "":
		var speech_size := font.get_string_size(String(person.speech), HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var bubble := Rect2(Vector2(-speech_size.x * 0.5 - 8.0, -75.0), Vector2(speech_size.x + 16.0, 21.0))
		draw_rect(bubble, Color("#f2ead7"))
		draw_rect(bubble, Color("#514a3c"), false, 1.0)
		draw_string(font, bubble.position + Vector2(8.0, 15.0), String(person.speech), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#302e28"))
	_set_ground_draw_transform()

func _draw_home_activity(person: Dictionary) -> void:
	var p := Vector2.ZERO
	match String(person.action):
		"Using the phone in bed", "Using the phone on the sofa":
			# Tiny dark handset at the resident's hand.
			draw_rect(Rect2(p + Vector2(10, -30), Vector2(5, 9)), Color("#292f32"))
			draw_rect(Rect2(p + Vector2(11, -28), Vector2(3, 4)), Color("#9eb5a1"))
		"Tidying the home":
			# A short broom and a few swept dust flecks.
			draw_line(p + Vector2(12, -12), p + Vector2(17, -34), Color("#806344"), 2.0)
			draw_line(p + Vector2(9, -12), p + Vector2(18, -12), Color("#c2a86f"), 2.0)
		"Washing up":
			# Small water glints near the wash basin.
			draw_rect(Rect2(p + Vector2(14, -26), Vector2(3, 3)), Color("#d7e7d8"))
			draw_rect(Rect2(p + Vector2(18, -21), Vector2(2, 2)), Color("#d7e7d8"))
		"Getting ready":
			# A folded towel at the hand marks the morning washroom stop.
			draw_rect(Rect2(p + Vector2(10, -25), Vector2(9, 7)), Color("#e0ddc9"))
			draw_rect(Rect2(p + Vector2(12, -23), Vector2(5, 2)), Color("#90a49a"))
		"Waking up", "Waking up spouse":
			# A small yawn mark gives the wake-up moment a distinct pose cue.
			draw_arc(p + Vector2(13, -34), 3.0, 0.0, TAU, 8, Color("#e6dfcb"), 1.0)
		"Preparing breakfast":
			# A pan and rising steam make the breakfast task readable at a glance.
			draw_rect(Rect2(p + Vector2(9, -27), Vector2(11, 7)), Color("#51483c"))
			draw_rect(Rect2(p + Vector2(11, -26), Vector2(7, 4)), Color("#d2a65e"))
			draw_line(p + Vector2(12, -31), p + Vector2(10, -36), Color("#e7ddc2"), 1.0)
			draw_line(p + Vector2(17, -31), p + Vector2(19, -36), Color("#e7ddc2"), 1.0)

func _draw_work_prop(person: Dictionary) -> void:
	var bob := sin(float(person.step) * 5.0) * 2.0
	var hand := Vector2(14.0, -25.0 + bob)
	match String(person.job):
		"food":
			# Short handled sickle, with a warm metal edge.
			draw_line(hand, hand + Vector2(7.0, 8.0), Color("#554638"), 3.0)
			draw_rect(Rect2(hand + Vector2(5.0, 6.0), Vector2(6.0, 3.0)), Color("#c9c1a2"))
			draw_rect(Rect2(hand + Vector2(8.0, 4.0), Vector2(3.0, 3.0)), Color("#e0d7bd"))
		"water":
			# A dark wooden pail with a visible rim and cool water.
			draw_rect(Rect2(hand + Vector2(1.0, 5.0), Vector2(10.0, 9.0)), Color("#654b35"))
			draw_rect(Rect2(hand + Vector2(3.0, 7.0), Vector2(6.0, 5.0)), Color("#66898a"))
			draw_rect(Rect2(hand, Vector2(12.0, 3.0)), Color("#b99765"))
			draw_line(hand + Vector2(2.0, 3.0), hand + Vector2(3.0, 6.0), Color("#d1b47a"), 1.0)
		_:
			# A small hand axe used at the woodlot.
			draw_line(hand + Vector2(4.0, 11.0), hand + Vector2(8.0, 1.0), Color("#725238"), 3.0)
			draw_rect(Rect2(hand + Vector2(5.0, -1.0), Vector2(9.0, 5.0)), Color("#b8b8a3"))
			draw_rect(Rect2(hand + Vector2(11.0, 0.0), Vector2(3.0, 3.0)), Color("#ddd6bd"))

func _draw_tree_label(area: Rect2, label: String) -> void:
	draw_string(ThemeDB.fallback_font, area.position + Vector2(0, -10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#354238"))

