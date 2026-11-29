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

func _ready() -> void:
	_seed_residents()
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
		_make_resident("Mara", 0, Color("#718b70"), 0, Vector2(376, 846)),
		_make_resident("Eren", 0, Color("#947553"), 1, Vector2(420, 852)),
		_make_resident("Sana", 1, Color("#7e8293"), 0, Vector2(1336, 846)),
		_make_resident("Idris", 1, Color("#9b7566"), 1, Vector2(1380, 852))
	]

func _make_resident(person_name: String, home_id: int, shirt: Color, bed_side: int, start: Vector2) -> Dictionary:
	return {
		"name": person_name,
		"home": home_id,
		"shirt": shirt,
		"bed_side": bed_side,
		"position": start,
		"target": start,
		"hunger": 20.0 + float(home_id * 5),
		"thirst": 16.0 + float(bed_side * 5),
		"energy": 86.0 - float(bed_side * 7),
		"wallet": 5,
		"job": "food",
		"action": "Waking up",
		"mode": "idle",
		"timer": 0.0,
		"decision_delay": randf_range(3.0, 8.0),
		"step": 0.0,
		"sleeping": false,
		"trade_partner": -1,
		"cargo": ""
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
		person.position = pos.move_toward(target, WALK_SPEED * real_delta * sim_speed)
		return

	if String(person.mode) == "moving" or String(person.mode) == "eat" or String(person.mode) == "drink" or String(person.mode) == "rest":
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
	person.sleeping = true
	person.target = bed_center + Vector2(side, 8.0)

func _start_need_action(index: int, need: String) -> void:
	var person: Dictionary = residents[index]
	var home := _home_rect(int(person.home))
	person.sleeping = false
	person.mode = need
	person.action = "Getting a meal" if need == "eat" else "Getting water"
	person.target = Vector2(home.position.x + 350.0, home.position.y + 216.0)

func _start_neighbor_visit(index: int) -> void:
	var person: Dictionary = residents[index]
	var other_home := 1 - int(person.home)
	var target_home := _home_rect(other_home)
	person.trade_partner = (index + 2) % 4
	person.sleeping = false
	person.mode = "moving"
	person.action = "Visiting the other home"
	person.target = Vector2(target_home.position.x + 210.0, target_home.position.y + 245.0)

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
	person.target = MARKET_POSITION + Vector2(-30.0, 22.0)

func _start_work(index: int) -> void:
	var person: Dictionary = residents[index]
	var job := _choose_job()
	person.job = job
	person.sleeping = false
	person.mode = "moving"
	if job == "food":
		person.action = "Working the field"
		person.target = Vector2(480.0 + randf_range(-45.0, 45.0), 260.0 + randf_range(-30.0, 30.0))
	elif job == "water":
		person.action = "Collecting water"
		person.target = WELL_POSITION + Vector2(randf_range(-22.0, 22.0), randf_range(-14.0, 14.0))
	else:
		person.action = "Cutting firewood"
		person.target = Vector2(1500.0 + randf_range(-55.0, 55.0), 260.0 + randf_range(-45.0, 45.0))

func _choose_job() -> String:
	var food_gap := (float(STOCK_TARGETS.food) - float(stocks.food)) / float(STOCK_TARGETS.food)
	var water_gap := (float(STOCK_TARGETS.water) - float(stocks.water)) / float(STOCK_TARGETS.water)
	var wood_gap := (float(STOCK_TARGETS.wood) - float(stocks.wood)) / float(STOCK_TARGETS.wood)
	if food_gap >= water_gap and food_gap >= wood_gap:
		return "food"
	if water_gap >= wood_gap:
		return "water"
	return "wood"

func _arrive_at_destination(index: int) -> void:
	var person: Dictionary = residents[index]
	var mode := String(person.mode)
	if mode == "moving" and String(person.action) == "Going to sleep":
		person.mode = "sleep"
		person.action = "Sleeping"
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
		person.target = Vector2(home.position.x + HOUSE_SIZE.x * 0.5, home.position.y + HOUSE_SIZE.y + 18.0)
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
		person.target = Vector2(home.position.x + HOUSE_SIZE.x * 0.5, home.position.y + HOUSE_SIZE.y + 18.0)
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
		person.target = Vector2(home.position.x + HOUSE_SIZE.x * 0.5, home.position.y + HOUSE_SIZE.y + 18.0)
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
	for i in range(speed_buttons.size()):
		var selected := [1.0, 2.0, 4.0][i] == value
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
	ui_clock.text = "DAY %d   %02d:%02d" % [day_number, hour, minute]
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

func _draw() -> void:
	_draw_terrain()
	_draw_work_areas()
	_draw_night_tint()
	for home_id in range(2):
		_draw_home(home_id)
	_draw_market()
	for person in residents:
		_draw_resident(person)

func _draw_terrain() -> void:
	draw_rect(Rect2(-100, -100, WORLD_SIZE.x + 200, WORLD_SIZE.y + 200), Color("#77936d"))
	for y in range(0, int(WORLD_SIZE.y), 24):
		for x in range(0, int(WORLD_SIZE.x), 24):
			var variation := int((x * 13 + y * 7) % 11)
			var color := Color("#78936d") if variation < 7 else Color("#748d68")
			draw_rect(Rect2(x, y, 24, 24), color)
			if variation == 1 or variation == 8:
				draw_rect(Rect2(x + 5, y + 8, 3, 2), Color("#8ca477"))
				draw_rect(Rect2(x + 15, y + 16, 2, 2), Color("#667f5e"))
			elif variation == 4:
				draw_rect(Rect2(x + 12, y + 4, 3, 2), Color("#849c70"))
	# Shared path and yard
	draw_rect(Rect2(0, 845, WORLD_SIZE.x, 42), Color("#c3b28e"))
	draw_rect(Rect2(800, 410, 115, 470), Color("#c3b28e"))
	draw_rect(Rect2(800, 410, 430, 70), Color("#b4a27e"))
	draw_rect(Rect2(820, 420, 385, 48), Color("#cbbb98"))
	for stone in range(9):
		draw_rect(Rect2(835 + stone * 41, 432, 28, 4), Color("#e1d5b6"))
	# Trees and stones frame the settlement
	for point in [Vector2(80, 180), Vector2(120, 335), Vector2(740, 130), Vector2(1000, 165), Vector2(1700, 200), Vector2(1670, 420), Vector2(85, 675), Vector2(1660, 685)]:
		_draw_tree(point)

func _draw_night_tint() -> void:
	var hour := int(sim_minutes / 60.0)
	var amount := 0.0
	if hour >= 20 or hour < 5:
		amount = 0.34
	elif hour >= 18 or hour < 7:
		amount = 0.18
	if amount > 0.0:
		draw_rect(Rect2(-100, -100, WORLD_SIZE.x + 200, WORLD_SIZE.y + 200), Color(0.07, 0.10, 0.19, amount))

func _draw_work_areas() -> void:
	# Furrowed crop field
	draw_rect(Rect2(FIELD_AREA.position - Vector2(10, 10), FIELD_AREA.size + Vector2(20, 20)), Color("#67543c"))
	draw_rect(FIELD_AREA, Color("#94774e"))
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

func _draw_home(home_id: int) -> void:
	var home := _home_rect(home_id)
	var trim := Color("#766246") if home_id == 0 else Color("#625944")
	var floor := Color("#c7b998") if home_id == 0 else Color("#bdb392")
	# Foundation and visible floor tiles
	draw_rect(home.grow(10.0), Color("#28342d"))
	draw_rect(home, floor)
	for y in range(int(home.position.y + 5), int(home.end.y - 5), 19):
		for x in range(int(home.position.x + 5), int(home.end.x - 5), 25):
			var tile := Color("#cfc1a1") if int((x + y) / 25) % 2 == 0 else Color("#c4b491")
			draw_rect(Rect2(x, y, 24, 18), tile)
			draw_line(Vector2(x, y + 18), Vector2(x + 24, y + 18), Color("#ac9c7b"), 1.0)
	# Back wall, exposed side walls, and roofless partition
	draw_rect(Rect2(home.position.x - 5, home.position.y - 8, home.size.x + 10, 11), Color("#594836"))
	draw_rect(Rect2(home.position.x - 2, home.position.y - 5, home.size.x + 4, 4), Color("#a58a61"))
	draw_rect(Rect2(home.position.x - 6, home.position.y, 8, home.size.y), trim)
	draw_rect(Rect2(home.end.x - 2, home.position.y, 8, home.size.y), trim)
	var divider_x := home.position.x + 245.0
	draw_rect(Rect2(divider_x, home.position.y + 4, 7, 92), trim)
	draw_rect(Rect2(divider_x, home.position.y + 125, 7, 165), trim)
	draw_rect(Rect2(divider_x + 2, home.position.y + 98, 13, 27), Color("#b39a70"))
	# Sleeping space and one shared double bed
	var bed := home.position + Vector2(122, 98)
	draw_rect(Rect2(bed.x - 46, bed.y - 30, 92, 62), Color("#594a37"))
	draw_rect(Rect2(bed.x - 41, bed.y - 25, 82, 52), Color("#e0d7c2"))
	draw_rect(Rect2(bed.x - 36, bed.y - 20, 30, 14), Color("#f3ead6"))
	draw_rect(Rect2(bed.x + 6, bed.y - 20, 30, 14), Color("#f3ead6"))
	draw_rect(Rect2(bed.x - 37, bed.y - 2, 35, 24), Color("#71867c") if home_id == 0 else Color("#7e7888"))
	draw_rect(Rect2(bed.x + 2, bed.y - 2, 35, 24), Color("#6b7e79") if home_id == 0 else Color("#817887"))
	draw_line(Vector2(bed.x, bed.y - 1), Vector2(bed.x, bed.y + 21), Color("#d3c7ad"), 2.0)
	# Wash basin and storage
	draw_rect(Rect2(home.position + Vector2(18, 20), Vector2(72, 48)), Color("#77776d"))
	draw_rect(Rect2(home.position + Vector2(24, 25), Vector2(59, 36)), Color("#c8cabc"))
	draw_rect(Rect2(home.position + Vector2(40, 34), Vector2(29, 19)), Color("#76918b"))
	draw_rect(Rect2(home.position + Vector2(150, 24), Vector2(59, 40)), Color("#6b5740"))
	draw_rect(Rect2(home.position + Vector2(156, 29), Vector2(47, 29)), Color("#a08258"))
	draw_rect(Rect2(home.position + Vector2(156, 43), Vector2(47, 3)), Color("#604d37"))
	# Kitchen counter, shelves and jars
	draw_rect(Rect2(home.position + Vector2(276, 20), Vector2(158, 48)), Color("#67533c"))
	draw_rect(Rect2(home.position + Vector2(282, 25), Vector2(146, 37)), Color("#b39769"))
	draw_rect(Rect2(home.position + Vector2(288, 31), Vector2(34, 21)), Color("#665743"))
	draw_rect(Rect2(home.position + Vector2(294, 35), Vector2(22, 12)), Color("#c4b895"))
	draw_rect(Rect2(home.position + Vector2(335, 31), Vector2(18, 26)), Color("#718984"))
	draw_rect(Rect2(home.position + Vector2(365, 31), Vector2(24, 25)), Color("#c2a875"))
	draw_rect(Rect2(home.position + Vector2(401, 31), Vector2(19, 25)), Color("#926a49"))
	# Dining table, chairs and meal
	draw_rect(Rect2(home.position + Vector2(292, 115), Vector2(102, 62)), Color("#5c4934"))
	draw_rect(Rect2(home.position + Vector2(299, 122), Vector2(88, 48)), Color("#ae8d5e"))
	draw_rect(Rect2(home.position + Vector2(307, 130), Vector2(24, 18)), Color("#dcc79b"))
	draw_rect(Rect2(home.position + Vector2(344, 131), Vector2(18, 16)), Color("#87936c"))
	draw_rect(Rect2(home.position + Vector2(371, 130), Vector2(10, 18)), Color("#a45f3f"))
	for chair in [Vector2(305, 105), Vector2(365, 105), Vector2(305, 180), Vector2(365, 180)]:
		draw_rect(Rect2(home.position + chair, Vector2(18, 10)), Color("#715b41"))
	# Hearth glows after dusk
	var hearth := home.position + Vector2(403, 116)
	draw_rect(Rect2(hearth, Vector2(39, 40)), Color("#625446"))
	draw_rect(Rect2(hearth + Vector2(6, 7), Vector2(27, 26)), Color("#3c3830"))
	if int(sim_minutes / 60.0) >= 18 or int(sim_minutes / 60.0) < 6:
		draw_rect(Rect2(hearth + Vector2(15, 14), Vector2(10, 13)), Color("#f0b85e"))
		draw_rect(Rect2(hearth + Vector2(18, 10), Vector2(5, 8)), Color("#db7e40"))
	# Front wall with open doorway and shallow step
	draw_rect(Rect2(home.position.x - 5, home.end.y - 6, 170, 10), trim)
	draw_rect(Rect2(home.position.x + 198, home.end.y - 6, home.size.x - 190, 10), trim)
	var door_x := home.position.x + home.size.x * 0.5
	draw_rect(Rect2(door_x - 17, home.end.y - 7, 34, 13), Color("#876b49"))
	draw_rect(Rect2(door_x - 22, home.end.y + 6, 44, 7), Color("#c6b58b"))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(home.position.x + 170, home.position.y - 20), "HOME 0%d" % (home_id + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f3ead0"))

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

func _draw_resident(person: Dictionary) -> void:
	var p: Vector2 = person.position
	var bob := sin(float(person.step)) * 2.0 if String(person.mode) == "moving" else 0.0
	p.y += bob
	# Ground shadow
	draw_rect(Rect2(p + Vector2(-12, 10), Vector2(25, 6)), Color("#28382b"))
	# Block legs, boots, and a layered work jacket.
	draw_rect(Rect2(p + Vector2(-7, 3), Vector2(6, 12)), Color("#383a35"))
	draw_rect(Rect2(p + Vector2(2, 3), Vector2(6, 12)), Color("#383a35"))
	draw_rect(Rect2(p + Vector2(-8, 11), Vector2(7, 4)), Color("#292e2b"))
	draw_rect(Rect2(p + Vector2(1, 11), Vector2(7, 4)), Color("#292e2b"))
	draw_rect(Rect2(p + Vector2(-10, -11), Vector2(22, 16)), Color("#3b3e37"))
	draw_rect(Rect2(p + Vector2(-9, -10), Vector2(19, 14)), person.shirt)
	draw_rect(Rect2(p + Vector2(-8, -9), Vector2(4, 11)), person.shirt.lightened(0.15))
	draw_rect(Rect2(p + Vector2(-1, -8), Vector2(2, 12)), Color("#d2c5a5"))
	draw_rect(Rect2(p + Vector2(-7, 3), Vector2(15, 3)), Color("#494338"))
	# Square sleeves, cuffs, and muted yellow hands.
	draw_rect(Rect2(p + Vector2(-14, -9), Vector2(6, 13)), person.shirt.darkened(0.12))
	draw_rect(Rect2(p + Vector2(9, -9), Vector2(6, 13)), person.shirt.darkened(0.12))
	draw_rect(Rect2(p + Vector2(-14, 2), Vector2(6, 4)), Color("#b89450"))
	draw_rect(Rect2(p + Vector2(9, 2), Vector2(6, 4)), Color("#b89450"))
	# Warm, muted plastic head with a clean pixel outline and simple face.
	draw_rect(Rect2(p + Vector2(-9, -27), Vector2(19, 19)), Color("#433b31"))
	draw_rect(Rect2(p + Vector2(-7, -26), Vector2(15, 16)), Color("#d8ad57"))
	draw_rect(Rect2(p + Vector2(-6, -25), Vector2(12, 2)), Color("#e7c778"))
	draw_rect(Rect2(p + Vector2(-4, -19), Vector2(2, 2)), Color("#3a332b"))
	draw_rect(Rect2(p + Vector2(3, -19), Vector2(2, 2)), Color("#3a332b"))
	draw_rect(Rect2(p + Vector2(-2, -13), Vector2(5, 1)), Color("#9e7547"))
	if bool(person.sleeping):
		draw_rect(Rect2(p + Vector2(-16, 13), Vector2(33, 4)), Color("#ded2b2"))
	var font := ThemeDB.fallback_font
	draw_string(font, p + Vector2(-35, -35), String(person.name), HORIZONTAL_ALIGNMENT_LEFT, 75, 12, Color("#f3ecd8"))

func _draw_tree_label(area: Rect2, label: String) -> void:
	draw_string(ThemeDB.fallback_font, area.position + Vector2(0, -10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#354238"))
