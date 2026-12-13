extends Node3D

const Sim = preload("res://table_sim.gd")
const ENGINE_REVISION = "12"
const NAMES = ["Break Builder","Grinder","Long-Pot Ambusher","Technician","Escape Artist","Young Chaos Prodigy"]
const SKILLS = [
	[14,18,17,14,16,15,12,10,13,14,15],
	[12,13,14,16,14,12,14,18,17,16,15],
	[18,14,13,12,15,16,11,11,12,13,13],
	[13,16,16,14,18,14,13,12,14,14,16],
	[11,12,13,15,13,12,16,19,15,15,13],
	[16,16,14,11,13,17,10,10,11,12,12]]
const BALL_NAMES = ["white","red","yellow","green","brown","blue","pink","black"]
const COLORS = [Color.WHITE,Color("be161f"),Color("eacb16"),Color("218148"),Color("754324"),Color("2452be"),Color("e88aaa"),Color("121319")]
var sim = Sim.new()
var meshes: Array[MeshInstance3D] = []
var camera: Camera3D
var score_label: Label
var status_label: Label
var snooker_label: Label
var log_label: RichTextLabel
var mode_button: Button
var skill_label: Label
var player_select: OptionButton
var opponent_select: OptionButton
var length_select: OptionButton
var speed_select: OptionButton
var shot_button: Button
var safety_button: Button
var camera_button: Button
var active = 0
var scores = [0,0]
var frames = [0,0]
var selected = [1,2]
var target_frames = 3
var phase = 1 # 1 red; 0 nominated color; 2..7 final colors
var nominated = 1
var current_break = 0
var high_break = [0,0]
var shot_count = 0
var automatic = false
var shot_in_progress = false
var match_over = false
var between_frames = false
var delay = 0.0
var accumulator = 0.0
var speed = 4.0
var overhead = false
var force_safety = false
var chasing_snookers = false
var messages: Array[String] = []
var seed_value = 0
var career_match = false
var career_skills: Array = []
var previous_snapshot: Dictionary = {}
var career_names = ["You","Opponent"]
var return_button: Button

func _ready():
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	get_window().content_scale_size = Vector2i(1280,720)
	seed_value = int(Time.get_unix_time_from_system())
	sim.rng.seed = seed_value
	career_match = Promoter.match_requested and Promoter.can_play()
	if career_match:
		var opponent = Promoter.player(Promoter.opponent_id())
		var first = Promoter.player(int(Promoter.data.fixture.a))
		career_skills = [Promoter.match_skills(int(first.id)),Promoter.match_skills(int(opponent.id))]
		previous_snapshot = Promoter.data.get("match_snapshot",{}).duplicate(true)
		career_names = [first.name,opponent.name]
	make_world()
	make_ui()
	start_match()
	if career_match and not previous_snapshot.is_empty(): restore_match(previous_snapshot)
	checkpoint()

func material(c: Color, roughness: float = 0.8) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
	return m

func box_at(p: Vector3, size: Vector3, c: Color):
	var mesh = BoxMesh.new()
	mesh.size = size
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material(c)
	add_child(node)
	node.position = p
	return node

func make_world():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("10181e")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("dce5ef")
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-65,-25,0)
	light.light_energy = 1.1
	light.shadow_enabled = true
	add_child(light)
	box_at(Vector3(0,-0.27,0),Vector3(3.92,0.42,2.1),Color("35251d"))
	box_at(Vector3(0,-0.035,0),Vector3(3.57,0.07,1.78),Color("176746"))
	for s in [-1,1]:
		for x in [-0.90,0.90]:
			box_at(Vector3(x,0.035,s*0.94),Vector3(1.66,0.10,0.10),Color("114a35"))
			box_at(Vector3(x,-0.02,s*1.015),Vector3(1.76,0.18,0.09),Color("70452c"))
		box_at(Vector3(s*1.835,0.035,0),Vector3(0.10,0.10,1.60),Color("114a35"))
		box_at(Vector3(s*1.91,-0.02,0),Vector3(0.09,0.18,1.78),Color("70452c"))
	for p in sim.pockets:
		var mesh = CylinderMesh.new()
		mesh.top_radius = 0.057
		mesh.bottom_radius = 0.057
		mesh.height = 0.007
		var hole = MeshInstance3D.new()
		hole.mesh = mesh
		hole.material_override = material(Color("090d10"))
		add_child(hole)
		hole.position = Vector3(p.x,0.003,p.y)
	box_at(Vector3(-1.05,0.002,0),Vector3(0.003,0.003,1.77),Color("b8cdbb"))
	for j in range(32):
		var angle = PI*0.5+PI*j/31.0
		box_at(Vector3(-1.05+cos(angle)*0.292,0.003,sin(angle)*0.292),Vector3(0.008,0.002,0.008),Color("b8cdbb"))
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.0
	add_child(camera)
	camera.current = true
	update_camera()

func update_camera():
	camera.position = Vector3(0,5.2,0.01) if overhead else Vector3(0,4.0,3.6)
	camera.look_at(Vector3(0,0,0),Vector3.UP)
	camera.size = 3.0 if overhead else 2.85

func label(parent: Control, txt: String, size: int) -> Label:
	var n = Label.new()
	n.text = txt
	n.add_theme_font_size_override("font_size",size)
	parent.add_child(n)
	return n

func button(parent: Control, txt: String, action: Callable) -> Button:
	var n = Button.new()
	n.text = txt
	n.custom_minimum_size = Vector2(100,48)
	n.add_theme_font_size_override("font_size",19)
	n.pressed.connect(action)
	parent.add_child(n)
	return n

func option(parent: Control, items: Array, index: int) -> OptionButton:
	var n = OptionButton.new()
	n.custom_minimum_size = Vector2(130,44)
	n.add_theme_font_size_override("font_size",17)
	for item in items: n.add_item(str(item))
	n.select(index)
	parent.add_child(n)
	return n

func make_ui():
	var layer = CanvasLayer.new()
	add_child(layer)
	var base = Control.new()
	layer.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top = PanelContainer.new()
	base.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 136
	var topcol = VBoxContainer.new()
	top.add_child(topcol)
	var settings = HBoxContainer.new()
	settings.alignment = BoxContainer.ALIGNMENT_CENTER
	topcol.add_child(settings)
	if career_match:
		label(settings,Promoter.data.event.info.name+"  •  "+Promoter.ROUND_NAMES[int(Promoter.data.event.round)],22)
		return_button = button(settings,"Save & exit",func():
			if not shot_in_progress:
				checkpoint()
				get_tree().change_scene_to_file("res://Manager.tscn")
		)
	else:
		label(settings,"YOU",18)
		player_select = option(settings,NAMES,1)
		label(settings,"VS",18)
		opponent_select = option(settings,NAMES,2)
		length_select = option(settings,["Bo3","Bo5","Bo7","Bo9"],1)
		button(settings,"New match",start_match)
	score_label = label(topcol,"",28)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label = label(topcol,"",18)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	snooker_label=label(topcol,"",20)
	snooker_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	snooker_label.add_theme_color_override("font_color",Color("e9be78"))
	var bottom = PanelContainer.new()
	base.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -170
	var col = VBoxContainer.new()
	bottom.add_child(col)
	log_label = RichTextLabel.new()
	log_label.custom_minimum_size = Vector2(0,80)
	log_label.fit_content = false
	log_label.scroll_following = true
	log_label.add_theme_font_size_override("normal_font_size",19)
	col.add_child(log_label)
	var controls = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(controls)
	mode_button = button(controls,"Play",toggle_auto)
	shot_button = button(controls,"Next shot",next_shot)
	safety_button = button(controls,"Safety",choose_safety)
	speed_select = option(controls,["1x","2x","4x","8x","16x","32x"],2)
	speed_select.item_selected.connect(func(i): speed = float([1,2,4,8,16,32][i]))
	camera_button = button(controls,"Camera",func(): overhead = not overhead; update_camera())
	skill_label = label(col,"",15)
	skill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func start_match():
	if career_match:
		target_frames = int((Promoter.best_of()+1)/2)
	else:
		selected = [player_select.selected,opponent_select.selected]
		target_frames = length_select.selected+2
	frames = [0,0]
	high_break = [0,0]
	match_over = false
	automatic = false
	mode_button.text = "Play"
	messages.clear()
	begin_frame()

func begin_frame():
	sim.rack()
	scores = [0,0]
	active = (frames[0]+frames[1])%2
	phase = 1
	current_break = 0
	shot_count = 0
	shot_in_progress = false
	between_frames = false
	delay = 0.0
	accumulator = 0.0
	if meshes.is_empty():
		for b in sim.balls:
			var sphere = SphereMesh.new()
			sphere.radius = Sim.R
			sphere.height = Sim.R*2.0
			sphere.radial_segments = 24
			sphere.rings = 12
			var node = MeshInstance3D.new()
			node.mesh = sphere
			node.material_override = material(COLORS[b.value],0.19)
			add_child(node)
			meshes.append(node)
	sync_meshes()
	say("Frame %d — %s to break." % [frames[0]+frames[1]+1,who(active)])
	update_score()

func who(i: int) -> String:
	return career_names[i] if career_match else ("You" if i==0 else "Opponent")

func say(s: String):
	messages.append(s)
	if messages.size()>8: messages.pop_front()
	log_label.text = "\n".join(messages)
	log_label.scroll_to_line(maxi(0,log_label.get_line_count()-3))

func sync_meshes():
	for i in range(meshes.size()):
		var b = sim.balls[i]
		meshes[i].visible = b.live
		meshes[i].position = Vector3(b.p.x,Sim.R,b.p.y)

func update_score():
	score_label.text = "%s  %d   [%d – %d]   %d  %s" % [who(0),scores[0],frames[0],frames[1],scores[1],who(1)]
	var target = "colour" if phase==0 else BALL_NAMES[phase]
	status_label.text = "Best of %d   •   %s   •   %s on   •   Break %d   •   %d reds" % [target_frames*2-1,who(active),target,current_break,sim.reds()]
	skill_label.text = "%s vs %s   |   Highest breaks %d / %d" % [who(0) if career_match else NAMES[selected[0]],who(1) if career_match else NAMES[selected[1]],high_break[0],high_break[1]]
	if not between_frames and not match_over:
		var remaining=sim.points_remaining(phase)
		var behind=0 if scores[0]<scores[1] else 1
		var needed=sim.snookers_required(scores[1-behind]-scores[behind],phase)
		snooker_label.text="%d POINTS REMAINING" % remaining
		if needed>0:
			snooker_label.text+="  •  %s NEEDS %d SNOOKER%s" % [who(behind),needed,"" if needed==1 else "S"]
			if active==behind: snooker_label.text+="  •  SNOOKER MODE"
	else: snooker_label.text="FRAME COMPLETE"
	skill_label.text+="   |   Engine r"+ENGINE_REVISION
	shot_button.disabled = shot_in_progress or match_over
	safety_button.disabled = career_match or shot_in_progress or between_frames or match_over or active!=0
	if career_match: return_button.disabled=shot_in_progress

func toggle_auto():
	if match_over: return
	automatic = not automatic
	mode_button.text = "Pause" if automatic else "Play"
	if automatic and not shot_in_progress: delay = 0.0

func choose_safety():
	if active!=0 or shot_in_progress or between_frames or match_over: return
	force_safety = true
	next_shot()

func next_shot():
	if match_over or shot_in_progress: return
	if between_frames:
		begin_frame()
		checkpoint()
		return
	var legal: Array[int] = []
	for i in range(1,sim.balls.size()):
		var b = sim.balls[i]
		if not b.live: continue
		if (phase==0 and b.value>1) or b.value==phase:
			legal.append(i)
	if legal.is_empty():
		finish_frame()
		return
	var skills: Array = career_skills[active] if career_match else SKILLS[selected[active]]
	if check_concession(): 
		checkpoint()
		return
	var remaining=sim.points_remaining(phase)
	var deficit=scores[1-active]-scores[active]
	var seek_snooker=sim.snookers_required(deficit,phase)>0
	var must_attack=deficit>remaining*0.55 and deficit<=remaining
	# On a colour after a red, the opponent's next ball is a red (or yellow).
	var reply_legal:Array[int]=[]
	if phase==0:
		for i in range(1,sim.balls.size()):
			if sim.balls[i].live and int(sim.balls[i].value)==(1 if sim.reds()>0 else 2): reply_legal.append(i)
	chasing_snookers=seek_snooker
	var plan=sim.plan(legal,skills,force_safety or shot_count==0 or seek_snooker,must_attack and not seek_snooker,seek_snooker,reply_legal,phase,current_break>0)
	force_safety = false
	nominated = sim.balls[plan.i].value
	var description = "attempts the %s" % BALL_NAMES[nominated] if plan.pot else ("tries to lay a snooker on the %s" % BALL_NAMES[nominated] if seek_snooker else "plays safe / escape on %s" % BALL_NAMES[nominated])
	say("%s %s." % [who(active),description])
	sim.strike(plan.dir,plan.speed,plan.spin)
	shot_in_progress = true
	shot_count += 1
	update_score()

func _process(delta):
	if shot_in_progress:
		accumulator += minf(delta,0.1)*speed
		var steps = 0
		while accumulator>=Sim.DT and sim.moving and steps<1200:
			sim.step()
			accumulator -= Sim.DT
			steps += 1
		sync_meshes()
		if not sim.moving:
			accumulator = 0.0
			shot_in_progress = false
			resolve_shot()
			checkpoint()
			delay = 0.65
	elif automatic and not match_over:
		delay -= delta*minf(speed,8.0)
		if delay<=0.0:
			next_shot()

func resolve_shot():
	var on = nominated if phase==0 else phase
	var foul = 0
	var points = 0
	if sim.first_hit<0:
		foul = maxi(4,on)
	elif sim.balls[sim.first_hit].value!=on:
		foul = maxi(4,maxi(on,sim.balls[sim.first_hit].value))
	for i in sim.sunk:
		var value: int = sim.balls[i].value
		if value!=on:
			foul = maxi(foul,maxi(4,maxi(on,value)))
		else:
			points += value
	for i in sim.sunk:
		var value: int = sim.balls[i].value
		if value==0 or (value>1 and (phase<=1 or foul>0)):
			sim.respot(i)
	if foul>0:
		scores[1-active] += foul
		say("Foul — %d points to %s." % [foul,who(1-active)])
		end_visit()
		phase = 1 if sim.reds()>0 else (2 if phase<=1 else phase)
	elif points>0:
		scores[active] += points
		current_break += points
		high_break[active] = maxi(high_break[active],current_break)
		if chasing_snookers:
			say("%s accidentally pots %d points during a snooker attempt." % [who(active),points])
		else: say("%s pots %d points. Break: %d." % [who(active),points,current_break])
		if phase==1:
			phase = 0
		elif phase==0:
			phase = 1 if sim.reds()>0 else 2
		elif phase==7:
			if scores[0]==scores[1]:
				sim.respot(6)
				end_visit()
				say("Scores level — respotted black.")
			else:
				finish_frame()
				return
		else:
			phase += 1
	else:
		say("No pot. Visit ends.")
		end_visit()
		phase = 1 if sim.reds()>0 else (2 if phase<=1 else phase)
	# A final-black foul ends the frame, unless scores are tied.
	if on==7 and phase==7 and foul>0:
		if scores[0]!=scores[1]:
			finish_frame()
			return
		say("Scores level — black remains in play.")
	if check_concession(): return
	if not between_frames and not match_over and not sim.balls.is_empty():
		var targets:Array[int]=[]
		for i in range(1,sim.balls.size()):
			if sim.balls[i].live and (int(sim.balls[i].value)==phase or (phase==0 and int(sim.balls[i].value)>1)): targets.append(i)
		if not targets.is_empty() and sim.snooker_quality(sim.balls[0].p,targets)>=1.0: say("%s is snookered." % who(active))
	sync_meshes()
	update_score()

func check_concession()->bool:
	if between_frames or match_over: return false
	var behind=0 if scores[0]<scores[1] else 1
	var needed=sim.snookers_required(scores[1-behind]-scores[behind],phase)
	if phase==7 and absi(scores[0]-scores[1])>7 and (active==behind or current_break==0):
		say("Only black remains; the frame is decided.")
		finish_frame()
		return true
	# Allow a scoring visit to finish, including centuries and maximum attempts.
	if needed>=4 and (active==behind or current_break==0):
		say("%s concedes — %d snookers required." % [who(behind),needed])
		finish_frame()
		return true
	return false

func end_visit():
	current_break = 0
	active = 1-active

func finish_frame():
	var winner = 0 if scores[0]>scores[1] else 1
	frames[winner] += 1
	say("%s wins the frame %d–%d." % [who(winner),scores[winner],scores[1-winner]])
	between_frames = true
	if frames[winner]>=target_frames:
		match_over = true
		automatic = false
		mode_button.text = "Play"
		say("MATCH: %s wins %d–%d." % [who(winner),frames[winner],frames[1-winner]])
		if career_match:
			Promoter.complete_match(winner==0,frames[0],frames[1],high_break[0])
			return_button.disabled = false
			return_button.text="Return to career"
	sync_meshes()
	update_score()

func checkpoint():
	if not career_match or match_over or shot_in_progress: return
	var balls: Array=[]
	for b in sim.balls: balls.append({"value":b.value,"x":b.p.x,"y":b.p.y,"live":b.live})
	Promoter.data["match_snapshot"]={"engine_revision":ENGINE_REVISION,"balls":balls,"scores":scores.duplicate(),"frames":frames.duplicate(),"active":active,"phase":phase,"nominated":nominated,"current_break":current_break,"high_break":high_break.duplicate(),"shot_count":shot_count,"between_frames":between_frames,"rng_state":str(sim.rng.state),"messages":Array(messages)}
	Promoter.save_career()

func restore_match(s: Dictionary):
	sim.balls.clear()
	for b in s.balls:
		sim.add_ball(int(b.value),Vector2(float(b.x),float(b.y)))
		sim.balls.back().live=bool(b.live)
	sim.moving=false
	scores=[int(s.scores[0]),int(s.scores[1])]
	frames=[int(s.frames[0]),int(s.frames[1])]
	active=int(s.active)
	phase=int(s.phase)
	nominated=int(s.nominated)
	current_break=int(s.current_break)
	high_break=[int(s.high_break[0]),int(s.high_break[1])]
	shot_count=int(s.shot_count)
	between_frames=bool(s.between_frames)
	sim.rng.state=int(str(s.rng_state))
	messages.assign(s.messages)
	say("Match resumed — engine r"+ENGINE_REVISION+".")
	sync_meshes()
	if not between_frames: check_concession()
	update_score()
