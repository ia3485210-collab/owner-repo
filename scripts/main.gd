extends Node2D

const WORLD_SIZE := Vector2(1760, 1040)
const HOUSE_SIZE := Vector2(460, 300)
const HOUSE_ORIGINS := [Vector2(170, 530), Vector2(1130, 530)]
const FIELD_AREA := Rect2(315, 160, 350, 230)
const WOODLOT_AREA := Rect2(1390, 145, 265, 245)
const WELL_POSITION := Vector2(900, 360)
const MARKET_POSITION := Vector2(900, 475)
const STOCK_TARGETS := {"food": 14, "water": 10, "wood": 8}
const WALK_SPEED := 78.0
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
var event_messages: Array[String] = []
var ui_clock: Label
var ui_status: Label
var ui_events: Label
var ui_residents: Label
var ui_stores: Label
var button_home_one: Button
var button_home_two: Button
var button_auto: Button
var button_pause: Button
var speed_buttons: Array[Button] = []
var refresh_timer := 0.0
var terrain_details: Array[Dictionary] = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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

func _seed_residents() -> void:
	residents = [
		_make_resident("Mara", 0, Color("#718b70"), 0, "food", Vector2(380, 785)),
		_make_resident("Eren", 0, Color("#947553"), 1, "water", Vector2(466, 785)),
		_make_resident("Sana", 1, Color("#7e8293"), 0, "food", Vector2(1340, 785)),
		_make_resident("Idris", 1, Color("#9b7566"), 1, "wood", Vector2(1426, 785))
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

	if String(person.mode) == "moving" or String(person.mode) == "eat" or String(person.mode) == "drink" or String(person.mode) == "rest":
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
	if hour >= 21 or hour < 6 or float(person.energy) < 24.0:
		_start_sleep(index)
	elif float(person.thirst) > 69.0 and int(stocks.water) > 0:
		_start_need_action(index, "drink")
	elif float(person.hunger) > 67.0 and int(stocks.food) > 0:
		_start_need_action(index, "eat")
	elif float(person.energy) < 38.0:
		_start_need_action(index, "rest")
	elif hour >= 8 and hour < 18 and _surplus_cargo() != "" and randf() < 0.025:
		_start_market_trip(index)
	elif hour >= 18 and hour < 21 and randf() < 0.04:
		_start_neighbor_visit(index)
	else:
		_start_work(index)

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
		Vector2(HOUSE_ORIGINS[int(person.home)].x + HOUSE_SIZE.x * 0.5, 866.0),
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
	_set_outbound_route(index, MARKET_POSITION + Vector2(-30.0, 22.0), "market")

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
			return Vector2(FIELD_AREA.position.x + 75.0 + float(column) * 180.0, FIELD_AREA.position.y + 48.0 + float(row) * 100.0)
		"water":
			var side := -45.0 if column == 0 else 45.0
			return WELL_POSITION + Vector2(side, 48.0 + float(row) * 35.0)
		_:
			return Vector2(1500.0 + float(column) * 95.0, 335.0 + float(row) * 50.0)

func _door_inside(home_id: int) -> Vector2:
	return Vector2(HOUSE_ORIGINS[home_id].x + HOUSE_SIZE.x * 0.5, HOUSE_ORIGINS[home_id].y + 276.0)

func _door_outside(home_id: int) -> Vector2:
	return Vector2(HOUSE_ORIGINS[home_id].x + HOUSE_SIZE.x * 0.5, HOUSE_ORIGINS[home_id].y + 307.0)

func _set_route(index: int, points: Array[Vector2]) -> void:
	var person: Dictionary = residents[index]
	person.route = points
	person.route_index = 0
	if not points.is_empty():
		person.target = points[0]

func _set_outbound_route(index: int, destination: Vector2, route_kind: String) -> void:
	var person: Dictionary = residents[index]
	var home_id := int(person.home)
	var door_x: float = float(HOUSE_ORIGINS[home_id].x) + HOUSE_SIZE.x * 0.5
	var road_x := 860.0
	var approach_y := 410.0
	match route_kind:
		"food":
			road_x = 480.0
			approach_y = 390.0
		"wood":
			road_x = 1495.0
			approach_y = 390.0
		"water":
			road_x = 870.0
			approach_y = 410.0
		"market":
			road_x = 860.0
			approach_y = 480.0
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
	var door_x: float = float(HOUSE_ORIGINS[home_id].x) + HOUSE_SIZE.x * 0.5
	var route: Array[Vector2] = []
	var route_kind := String(person.route_kind)
	if route_kind == "visit":
		var visit_home := 1 - home_id
		var visit_x: float = float(HOUSE_ORIGINS[visit_home].x) + HOUSE_SIZE.x * 0.5
		route.append(_door_inside(visit_home))
		route.append(_door_outside(visit_home))
		route.append(Vector2(visit_x, 866.0))
		route.append(Vector2(door_x, 866.0))
	else:
		var road_x := 860.0
		var approach_y := 410.0
		match route_kind:
			"food":
				road_x = 480.0
				approach_y = 390.0
			"wood":
				road_x = 1495.0
				approach_y = 390.0
			"water":
				road_x = 870.0
				approach_y = 410.0
			"market":
				road_x = 860.0
				approach_y = 480.0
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
	if mode == "moving" and (String(person.action) == "Returning home" or String(person.action) == "Heading home"):
		person.mode = "idle"
		person.action = "At home"
		person.decision_delay = 10.0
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
	elif mode == "moving":
		if String(person.action) == "Visiting the other home":
			person.action = "Talking with neighbors"
			person.mode = "visit"
			person.timer = 20.0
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
	elif mode == "idle":
		person.action = "At home"
	else:
		person.mode = "idle"
		person.action = "At home"

func _home_rect(home_id: int) -> Rect2:
	return Rect2(HOUSE_ORIGINS[home_id], HOUSE_SIZE)

func _is_inside_home(person: Dictionary) -> bool:
	var home := _home_rect(int(person.home))
	return home.grow(12.0).has_point(person.position)

func _update_camera(force: bool = false) -> void:
	if camera == null:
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
		camera.global_position = desired_position
	else:
		camera.global_position = camera.global_position.lerp(desired_position, 0.08)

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
	_draw_terrain()
	_draw_work_areas()
	for home_id in range(2):
		_draw_home(home_id)
	_draw_market()
	for resident_index in range(residents.size()):
		_draw_resident(residents[resident_index], resident_index)
	_draw_night_tint()
	_draw_evening_lights()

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
	# Shared path and yard
	draw_rect(Rect2(0, 845, WORLD_SIZE.x, 42), Color("#c3b28e"))
	draw_rect(Rect2(800, 410, 115, 470), Color("#c3b28e"))
	draw_rect(Rect2(800, 410, 430, 70), Color("#b4a27e"))
	draw_rect(Rect2(820, 420, 385, 48), Color("#cbbb98"))
	# Packed-earth lanes lead from the main road to each place where people work.
	draw_rect(Rect2(452, 365, 56, 505), Color("#b7a47f"))
	draw_rect(Rect2(1467, 365, 56, 505), Color("#b7a47f"))
	draw_rect(Rect2(842, 335, 56, 85), Color("#b7a47f"))
	draw_rect(Rect2(842, 477, 56, 36), Color("#b7a47f"))
	# Small scattered stones and worn earth make the roads read as village tracks, not marked lanes.
	for stone in range(44):
		var x := float((stone * 157 + 29) % int(WORLD_SIZE.x - 8))
		var y := 849.0 + float((stone * 19) % 35)
		var width := 3.0 + float(stone % 3)
		var stone_color := Color("#ab9a79") if stone % 2 == 0 else Color("#d1c09d")
		draw_rect(Rect2(x, y, width, 2.0), stone_color)
		draw_rect(Rect2(x + 1.0, y, maxf(1.0, width - 2.0), 1.0), Color("#dfd0ad"))
	for stone in range(25):
		var y := 420.0 + float((stone * 67) % 435)
		var x := 804.0 + float((stone * 43) % 100)
		var size := 2.0 + float(stone % 2)
		draw_rect(Rect2(x, y, size, 4.0 + float(stone % 3)), Color("#b5a27e"))
	for stone in range(20):
		var y := 385.0 + float((stone * 53) % 455)
		var left_x := 454.0 + float((stone * 31) % 46)
		var right_x := 1469.0 + float((stone * 37) % 46)
		draw_rect(Rect2(left_x, y, 3.0, 4.0), Color("#c5b18a"))
		draw_rect(Rect2(right_x, y + 13.0, 3.0, 4.0), Color("#ad9a78"))
	# Worn doorstep landings bridge each door to the shared road.
	for home_id in range(2):
		var door_x: float = float(HOUSE_ORIGINS[home_id].x) + HOUSE_SIZE.x * 0.5
		draw_rect(Rect2(door_x - 25.0, 828.0, 50.0, 19.0), Color("#b6a27e"))
		draw_rect(Rect2(door_x - 18.0, 834.0, 36.0, 7.0), Color("#cabb98"))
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
	draw_rect(Rect2(FIELD_AREA.position - Vector2(10, 10), FIELD_AREA.size + Vector2(20, 20)), Color("#67543c"))
	draw_rect(FIELD_AREA, Color("#94774e"))
	# Low split-rail edging gives the crop plot a clear, hand-built boundary.
	for post in range(11):
		var x := FIELD_AREA.position.x - 13.0 + float(post) * 37.0
		draw_rect(Rect2(x, FIELD_AREA.position.y - 15.0, 4.0, 10.0), Color("#73543a"))
		draw_rect(Rect2(x, FIELD_AREA.end.y + 5.0, 4.0, 10.0), Color("#73543a"))
		if post < 10:
			draw_rect(Rect2(x + 3.0, FIELD_AREA.position.y - 12.0, 34.0, 3.0), Color("#9a7650"))
			draw_rect(Rect2(x + 3.0, FIELD_AREA.end.y + 8.0, 34.0, 3.0), Color("#9a7650"))
	for row in range(6):
		var y := FIELD_AREA.position.y + 18 + row * 32
		draw_line(Vector2(FIELD_AREA.position.x, y), Vector2(FIELD_AREA.end.x, y), Color("#c09a64"), 4.0)
		for column in range(8):
			var x := FIELD_AREA.position.x + 18 + column * 40
			_draw_crop(Vector2(x, y - 13), row + column)
	# Woodlot and stacked logs
	for point in [Vector2(1435, 195), Vector2(1510, 160), Vector2(1585, 205), Vector2(1460, 300), Vector2(1590, 330)]:
		_draw_tree(point)
	draw_rect(Rect2(1415, 370, 155, 25), Color("#604a34"))
	for log_index in range(5):
		draw_rect(Rect2(1425 + log_index * 27, 373, 21, 15), Color("#9b754d"))
		draw_rect(Rect2(1428 + log_index * 27, 375, 4, 10), Color("#c29a67"))
	# Well
	draw_rect(Rect2(WELL_POSITION - Vector2(32, 27), Vector2(64, 57)), Color("#564d3c"))
	draw_rect(Rect2(WELL_POSITION - Vector2(23, 18), Vector2(46, 38)), Color("#42696a"))
	draw_rect(Rect2(WELL_POSITION - Vector2(27, 23), Vector2(54, 7)), Color("#c1ad83"))
	draw_line(WELL_POSITION + Vector2(-18, -45), WELL_POSITION + Vector2(-18, -17), Color("#584530"), 6.0)
	draw_line(WELL_POSITION + Vector2(18, -45), WELL_POSITION + Vector2(18, -17), Color("#584530"), 6.0)
	draw_line(WELL_POSITION + Vector2(-20, -44), WELL_POSITION + Vector2(20, -44), Color("#876a49"), 5.0)
	# Berry bushes
	for point in [Vector2(720, 225), Vector2(760, 275), Vector2(705, 320), Vector2(755, 345)]:
		_draw_bush(point)
	# A timber chopping block and scattered chips make the wood worksite readable.
	draw_rect(Rect2(1630, 347, 34, 13), Color("#6d5037"))
	draw_rect(Rect2(1634, 345, 26, 10), Color("#a17a4e"))
	draw_rect(Rect2(1638, 347, 4, 6), Color("#d2b27d"))
	for chip in [Vector2(1622, 365), Vector2(1666, 356), Vector2(1628, 342)]:
		draw_rect(Rect2(chip, Vector2(5, 2)), Color("#d0af78"))

func _draw_home(home_id: int) -> void:
	var home := _home_rect(home_id)
	var tint := Color("#ffffff") if home_id == 0 else Color("#f3f1e9")
	draw_texture_rect(HOME_INTERIOR, home, false, tint)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(home.position.x + 173.0, home.position.y - 19.0), "HOME 0%d" % (home_id + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f3ead0"))

func _draw_market() -> void:
	if int(sim_minutes / 60.0) < 8 or int(sim_minutes / 60.0) >= 18:
		return
	draw_rect(Rect2(MARKET_POSITION - Vector2(44, 16), Vector2(88, 44)), Color("#654c36"))
	draw_rect(Rect2(MARKET_POSITION - Vector2(51, 27), Vector2(102, 14)), Color("#8c5447"))
	draw_rect(Rect2(MARKET_POSITION - Vector2(36, 13), Vector2(72, 35)), Color("#c9b27e"))
	draw_rect(Rect2(MARKET_POSITION + Vector2(-8, -8), Vector2(16, 21)), Color("#edc24e"))
	draw_string(ThemeDB.fallback_font, MARKET_POSITION + Vector2(-44, 43), "TRADER", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f4ead3"))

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
	if bool(person.sleeping):
		# From above, the sleeper is tucked under a quilt with only their face showing.
		draw_rect(Rect2(p + Vector2(-19, -34), Vector2(38, 39)), Color("#514335"))
		draw_rect(Rect2(p + Vector2(-16, -32), Vector2(32, 34)), Color("#65736b"))
		draw_rect(Rect2(p + Vector2(-14, -30), Vector2(28, 29)), Color("#879184"))
		draw_rect(Rect2(p + Vector2(-12, -40), Vector2(24, 10)), Color("#d1c4a5"))
		draw_rect(Rect2(p + Vector2(-8, -38), Vector2(16, 6)), Color("#e1d7c2"))
		draw_rect(Rect2(p + Vector2(-4, -35), Vector2(8, 3)), Color("#d5aa5a"))
		draw_rect(Rect2(p + Vector2(-12, -20), Vector2(24, 2)), Color("#a9b09a"))
		draw_rect(Rect2(p + Vector2(-2, -10), Vector2(4, 3)), Color("#758276"))
	else:
		var walking := String(person.mode) == "moving" or p.distance_to(person.target) > 3.0
		var frame := 1 if walking and int(floor(float(person.step) * 1.5)) % 2 == 0 else 0
		var atlas_x := float(resident_index * 2 + frame) * 32.0
		var facing_scale := Vector2(-1.0, 1.0) if float(person.facing_x) < 0.0 else Vector2.ONE
		draw_set_transform(p, 0.0, facing_scale)
		draw_texture_rect_region(
			RESIDENT_ATLAS,
			Rect2(Vector2(-16, -48), Vector2(32, 48)),
			Rect2(atlas_x, 0.0, 32.0, 48.0)
		)
		if String(person.mode) == "work":
			_draw_work_prop(person)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := ThemeDB.fallback_font
	if bool(person.sleeping):
		draw_string(font, p + Vector2(17, -31), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#30382f"))
		draw_string(font, p + Vector2(16, -32), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#e2ddc7"))
	draw_string(font, p + Vector2(-33, -47), String(person.name), HORIZONTAL_ALIGNMENT_LEFT, 76, 12, Color("#30382f"))
	draw_string(font, p + Vector2(-34, -48), String(person.name), HORIZONTAL_ALIGNMENT_LEFT, 76, 12, Color("#eee8d7"))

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

