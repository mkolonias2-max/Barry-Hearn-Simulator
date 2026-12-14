extends Node3D

const Sim = preload("res://table_sim.gd")
const ENGINE_REVISION = "15"
const Referee=preload("res://referee.gd")
const Arena=preload("res://arena.gd")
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
var arena:Node3D
var camera_index=0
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
var pre_stroke:Dictionary={}
var free_ball_available=false
var free_nomination=-1
var miss_sequence=0
var miss_warning=false
var cue_in_hand=false
var messages: Array[String] = []
var seed_value = 0
var career_match = false
var career_skills: Array = []
var previous_snapshot: Dictionary = {}
var career_names = ["You","Opponent"]
var return_button: Button
var instant_button: Button
var instant_pending = false
var instant_frame_pending = false
var instant_frame_button: Button
var skipped_frame_winner:int = -1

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

func make_world():
	arena=Arena.new()
	add_child(arena)
	arena.build(sim.pockets)
	camera=arena.camera

func update_camera():
	camera_index=(camera_index+1)%4
	arena.set_camera(camera_index)
	if camera_button!=null: camera_button.text=arena.camera_names[camera_index]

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
	top.offset_bottom = 128
	var top_style=StyleBoxFlat.new()
	top_style.bg_color=Color("101c26e8")
	top.add_theme_stylebox_override("panel",top_style)
	var topcol = VBoxContainer.new()
	topcol.add_theme_constant_override("separation",1)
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
	bottom.offset_top = -123
	var bottom_style=StyleBoxFlat.new()
	bottom_style.bg_color=Color("101c26ed")
	bottom.add_theme_stylebox_override("panel",bottom_style)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation",2)
	bottom.add_child(col)
	log_label = RichTextLabel.new()
	log_label.custom_minimum_size = Vector2(0,48)
	log_label.fit_content = false
	log_label.scroll_following = true
	log_label.add_theme_font_size_override("normal_font_size",16)
	col.add_child(log_label)
	var controls = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(controls)
	mode_button = button(controls,"Play",toggle_auto)
	shot_button = button(controls,"Next shot",next_shot)
	safety_button = button(controls,"Safety",choose_safety)
	speed_select = option(controls,["1x","2x","4x","8x","16x","32x"],2)
	speed_select.item_selected.connect(func(i): speed = float([1,2,4,8,16,32][i]))
	camera_button = button(controls,"Broadcast",update_camera)
	instant_frame_button = button(controls,"Instant frame",request_instant_frame)
	instant_button = button(controls,"Instant match",request_instant_result)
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
	instant_pending = false
	instant_frame_pending = false
	instant_button.text = "Instant match"
	automatic = false
	mode_button.text = "Play"
	messages.clear()
	begin_frame()

func begin_frame():
	skipped_frame_winner = -1
	pre_stroke={}
	force_safety=false
	chasing_snookers=false
	free_ball_available=false
	free_nomination=-1
	miss_sequence=0
	miss_warning=false
	cue_in_hand=false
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
			meshes.append(arena.make_ball(COLORS[b.value]))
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
		arena.sync_ball(i,b.p,b.live)

func update_score():
	score_label.text = "%s  %d   [%d – %d]   %d  %s" % [who(0),scores[0],frames[0],frames[1],scores[1],who(1)]
	var target = "colour" if phase==0 else BALL_NAMES[phase]
	status_label.text = "Best of %d  •  First to %d  •  Frames needed: %d / %d  •  %s  •  %s on  •  Break %d  •  %d reds" % [target_frames*2-1,target_frames,maxi(0,target_frames-frames[0]),maxi(0,target_frames-frames[1]),who(active),target,current_break,sim.reds()]
	if between_frames and skipped_frame_winner>=0:
		score_label.text = "%s   [%d – %d]   %s" % [who(0),frames[0],frames[1],who(1)]
		status_label.text = "Best of %d  •  First to %d  •  Frames needed: %d / %d  •  %s wins simulated frame" % [target_frames*2-1,target_frames,maxi(0,target_frames-frames[0]),maxi(0,target_frames-frames[1]),who(skipped_frame_winner)]
	if match_over:
		score_label.text = "%s   %d – %d   %s" % [who(0),frames[0],frames[1],who(1)]
		status_label.text = "FINAL RESULT  •  Best of %d  •  First to %d  •  %s wins" % [target_frames*2-1,target_frames,who(0 if frames[0]>=target_frames else 1)]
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
	if free_ball_available: snooker_label.text+="  •  FREE BALL"
	if miss_warning: snooker_label.text+="  •  FINAL MISS WARNING"
	skill_label.text+="   |   Engine r"+ENGINE_REVISION
	var pending:bool = instant_pending or instant_frame_pending
	instant_button.disabled = match_over or pending
	instant_frame_button.disabled = match_over or pending
	instant_frame_button.text = "Finishing shot…" if instant_frame_pending else ("Instant next frame" if between_frames and not match_over else "Instant frame")
	mode_button.disabled = match_over or pending
	shot_button.disabled = shot_in_progress or match_over or pending
	shot_button.text = "Next frame" if between_frames and not match_over else "Next shot"
	safety_button.disabled = career_match or shot_in_progress or between_frames or match_over or pending or active!=0
	if career_match: return_button.disabled=shot_in_progress or pending

func request_instant_result():
	if match_over or instant_pending or instant_frame_pending: return
	instant_pending = true
	automatic = false
	mode_button.text = "Play"
	if shot_in_progress:
		instant_button.text = "Finishing shot…"
		update_score()
		return
	instant_result()

func request_instant_frame():
	if match_over or instant_pending or instant_frame_pending: return
	automatic = false
	mode_button.text = "Play"
	if shot_in_progress:
		instant_frame_pending = true
		update_score()
		return
	instant_frame_result()

func frame_win_chance()->float:
	# Use the same skill/form weighting as the promoter fast-match engine.
	var diff:float = 0.0
	if career_match:
		var a:int = int(Promoter.data.fixture.a)
		var b:int = int(Promoter.data.fixture.b)
		var forms:Dictionary = Promoter.data.event.forms
		diff = Promoter.average(a)-Promoter.average(b)+float(forms.get(str(a),0))-float(forms.get(str(b),0))
	else:
		for i in range(11): diff += (float(SKILLS[selected[0]][i])-float(SKILLS[selected[1]][i]))*5.0/11.0
	return clampf(0.5+diff*0.012,0.14,0.86)

func live_frame_chance(chance:float)->float:
	if shot_count==0 and scores[0]==scores[1]: return chance
	var remaining:int = maxi(1,sim.points_remaining(phase))
	var margin:float = float(scores[0]-scores[1])/float(remaining)
	var live_chance:float = clampf(chance+margin*0.48,0.02,0.98)
	if margin>1.0: live_chance=maxf(live_chance,0.95)
	elif margin< -1.0: live_chance=minf(live_chance,0.05)
	return live_chance

func instant_frame_result():
	if match_over or shot_in_progress: return
	instant_frame_pending = false
	if between_frames: begin_frame()
	var winner:int = 0 if sim.rng.randf()<live_frame_chance(frame_win_chance()) else 1
	skipped_frame_winner = winner
	frames[winner] += 1
	between_frames = true
	automatic = false
	mode_button.text = "Play"
	free_ball_available = false
	miss_warning = false
	say("Frame %d: %s wins (instant simulation)." % [frames[0]+frames[1],who(winner)])
	if frames[winner]>=target_frames: complete_match(winner)
	update_score()
	checkpoint()

func instant_result():
	if match_over: return
	var chance:float = frame_win_chance()
	# Keep completed frames and account for the current score when simulating the live frame.
	if not between_frames and (shot_count>0 or scores[0]!=scores[1]):
		var frame_winner:int = 0 if sim.rng.randf()<live_frame_chance(chance) else 1
		frames[frame_winner] += 1
	while frames[0]<target_frames and frames[1]<target_frames:
		var frame_winner:int = 0 if sim.rng.randf()<chance else 1
		frames[frame_winner] += 1
	between_frames = true
	say("Remaining frames simulated. Recorded high breaks retained.")
	complete_match(0 if frames[0]>=target_frames else 1)
	update_score()

func toggle_auto():
	if match_over or instant_pending or instant_frame_pending: return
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
	free_nomination=-1
	if free_ball_available and not seek_snooker:
		free_nomination=Referee.choose_free_ball(sim,phase,skills)
		if free_nomination>=0:
			legal=[free_nomination]
			say("%s nominates %s as a free ball." % [who(active),BALL_NAMES[sim.balls[free_nomination].value]])
	capture_stroke()
	var plan=sim.plan(legal,skills,force_safety or shot_count==0 or seek_snooker,must_attack and not seek_snooker,seek_snooker,reply_legal,phase,current_break>0)
	free_ball_available=false
	cue_in_hand=false
	force_safety = false
	nominated = sim.balls[plan.i].value
	var description = "attempts the %s" % BALL_NAMES[nominated] if plan.pot else ("tries to lay a snooker on the %s" % BALL_NAMES[nominated] if seek_snooker else "plays safe / escape on %s" % BALL_NAMES[nominated])
	if bool(plan.get("develops_pack",false)): description+=" and tries to develop the reds"
	say("%s %s." % [who(active),description])
	arena.show_stroke(sim.balls[0].p,plan.dir,speed)
	sim.strike(plan.dir,plan.speed,plan.spin)
	shot_in_progress = true
	shot_count += 1
	update_score()

func _process(delta):
	if arena!=null: arena.animate_stroke(delta)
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
			if instant_pending and not match_over: instant_result()
			elif instant_frame_pending:
				instant_frame_pending = false
				# The pending request was for the current frame, not the next one.
				if not between_frames and not match_over: instant_frame_result()
				else: update_score()
			checkpoint()
			delay = 0.65
	elif automatic and not match_over:
		delay -= delta*minf(speed,8.0)
		if delay<=0.0:
			next_shot()

func skills_for(i:int)->Array:
	return career_skills[i] if career_match else SKILLS[selected[i]]

func capture_stroke():
	pre_stroke={"balls":sim.balls.duplicate(true),"phase":phase,"remaining":sim.points_remaining(phase),"deficit":absi(scores[0]-scores[1]),"in_hand":cue_in_hand}

func handle_foul(foul:int,wrong_contact:bool,old_phase:int):
	var offender=active
	var incoming=1-active
	scores[incoming]+=foul
	current_break=0
	var old=Sim.new()
	old.balls=pre_stroke.get("balls",sim.balls).duplicate(true)
	var old_legal=old.legal_for_phase(old_phase)
	var straight=Referee.full_contact(old,old_legal)
	var next_phase=Referee.next_on(sim,old_phase)
	var needed_before=int(pre_stroke.get("deficit",0))>int(pre_stroke.get("remaining",old.points_remaining(old_phase)))
	var needed_after=absi(scores[0]-scores[1])>sim.points_remaining(next_phase)
	var miss=Referee.is_miss(wrong_contact,needed_before,needed_after,miss_sequence,straight)
	say(("Foul and a miss" if miss else "Foul")+" — %d points to %s." % [foul,who(incoming)])
	free_ball_available=false
	free_nomination=-1
	if old_phase==7:
		if scores[0]!=scores[1]:
			finish_frame()
			return
		miss_sequence=0
		miss_warning=false
		active=incoming
		phase=7
		sim.respot(6)
		Referee.place_in_d(sim,phase,skills_for(active))
		cue_in_hand=true
		return
	if miss and straight and miss_warning and miss_sequence>=2:
		say("Third consecutive miss after warning. %s forfeits the frame." % who(offender))
		finish_frame(incoming)
		return
	var white_in_hand=not sim.balls[0].live
	var free_after=false
	if white_in_hand:
		free_after=Referee.place_in_d(sim,next_phase,skills_for(incoming))
	else:
		free_after=sim.snooker_quality(sim.balls[0].p,sim.legal_for_phase(next_phase))>=1.0
	var response=Referee.response(sim,old,next_phase,old_phase,skills_for(offender),skills_for(incoming),miss,miss_sequence+1 if straight else 0,free_after)
	if response=="restore" and miss:
		sim.balls=old.balls.duplicate(true)
		phase=old_phase
		active=offender
		cue_in_hand=bool(pre_stroke.get("in_hand",false))
		if straight:
			miss_sequence+=1
			if miss_sequence>=2:
				miss_warning=true
				say("Referee warns: another miss from this position loses the frame.")
		else:
			miss_sequence=0
			miss_warning=false
		say("%s requests replacement of all balls. %s plays again." % [who(incoming),who(offender)])
	elif response=="again":
		active=offender
		phase=next_phase
		miss_sequence=0
		miss_warning=false
		cue_in_hand=white_in_hand
		if white_in_hand: Referee.place_in_d(sim,phase,skills_for(active))
		say("%s asks %s to play again from the position left." % [who(incoming),who(offender)])
	else:
		active=incoming
		phase=next_phase
		miss_sequence=0
		miss_warning=false
		cue_in_hand=white_in_hand
		free_ball_available=free_after
		say("%s accepts the position." % who(incoming))
		if free_ball_available: say("Referee: FREE BALL.")
	sim.moving=false

func resolve_shot():
	var old_phase=phase
	var on=nominated if phase==0 else phase
	var free=free_nomination
	var wrong_contact=sim.first_hit<0
	if not wrong_contact:
		wrong_contact=sim.first_hit!=free if free>=0 else int(sim.balls[sim.first_hit].value)!=on
	var foul=0
	var points=0
	if wrong_contact:
		foul=maxi(4,on)
		if sim.first_hit>=0: foul=maxi(foul,int(sim.balls[sim.first_hit].value))
		if free>=0: foul=maxi(foul,int(sim.balls[free].value))
	var free_potted=false
	var actual_potted=0
	for i in sim.sunk:
		var value:int=sim.balls[i].value
		if i==free: free_potted=true
		elif value==on: actual_potted+=1
		else: foul=maxi(foul,maxi(4,maxi(on,value)))
	if free>=0:
		points=on*(actual_potted+(1 if free_potted else 0)) if on==1 else (on if free_potted or actual_potted>0 else 0)
	else: points=on*actual_potted
	if free>=0 and foul==0 and points==0 and sim.balls[0].live:
		var legal=sim.legal_for_phase(phase)
		var count=0
		for i in range(1,sim.balls.size()):
			if sim.balls[i].live: count+=1
		if count>2:
			var cover=sim.snooker_quality(sim.balls[0].p,legal)
			var live=sim.balls[free].live
			sim.balls[free].live=false
			var without=sim.snooker_quality(sim.balls[0].p,legal)
			sim.balls[free].live=live
			if cover>=1.0 and without<1.0: foul=maxi(4,maxi(on,int(sim.balls[free].value)))
	for i in sim.sunk:
		var value:int=sim.balls[i].value
		if i==free or (value>1 and (phase<=1 or foul>0)): sim.respot(i)
	free_nomination=-1
	free_ball_available=false
	if foul>0:
		handle_foul(foul,wrong_contact,old_phase)
		if between_frames or match_over: return
	elif points>0:
		miss_sequence=0
		miss_warning=false
		scores[active]+=points
		current_break+=points
		high_break[active]=maxi(high_break[active],current_break)
		if chasing_snookers: say("%s accidentally pots %d points during a snooker attempt." % [who(active),points])
		else: say("%s pots %d points. Break: %d." % [who(active),points,current_break])
		if phase==1: phase=0
		elif phase==0: phase=1 if sim.reds()>0 else 2
		elif phase==7:
			if scores[0]==scores[1]:
				sim.respot(6)
				end_visit()
				Referee.place_in_d(sim,7,skills_for(active))
				cue_in_hand=true
				say("Scores level — respotted black.")
			else:
				finish_frame()
				return
		else:
			# A free ball alone does not remove the actual colour on.
			if free<0 or actual_potted>0: phase+=1
	else:
		miss_sequence=0
		miss_warning=false
		say("No pot. Visit ends.")
		end_visit()
		phase=Referee.next_on(sim,phase)
	pre_stroke={}
	if check_concession(): return
	var targets=sim.legal_for_phase(phase)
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

func finish_frame(forced_winner:int=-1):
	var winner = forced_winner if forced_winner>=0 else (0 if scores[0]>scores[1] else 1)
	frames[winner] += 1
	say("%s wins the frame %d–%d." % [who(winner),scores[winner],scores[1-winner]])
	between_frames = true
	if frames[winner]>=target_frames: complete_match(winner)
	sync_meshes()
	update_score()

func complete_match(winner:int):
	if match_over: return
	match_over = true
	instant_pending = false
	instant_frame_pending = false
	automatic = false
	mode_button.text = "Play"
	instant_button.text = "Instant match"
	say("MATCH: %s wins %d–%d." % [who(winner),frames[winner],frames[1-winner]])
	if career_match:
		Promoter.complete_match(winner==0,frames[0],frames[1],high_break[0])
		return_button.disabled = false
		return_button.text="Return to career"

func checkpoint():
	if not career_match or match_over or shot_in_progress: return
	var balls: Array=[]
	for b in sim.balls: balls.append({"value":b.value,"x":b.p.x,"y":b.p.y,"live":b.live})
	Promoter.data["match_snapshot"]={"engine_revision":ENGINE_REVISION,"miss_sequence":miss_sequence,"miss_warning":miss_warning,"free_ball_available":free_ball_available,"cue_in_hand":cue_in_hand,"balls":balls,"scores":scores.duplicate(),"frames":frames.duplicate(),"active":active,"phase":phase,"nominated":nominated,"current_break":current_break,"high_break":high_break.duplicate(),"shot_count":shot_count,"between_frames":between_frames,"skipped_frame_winner":skipped_frame_winner,"rng_state":str(sim.rng.state),"messages":Array(messages)}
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
	skipped_frame_winner=int(s.get("skipped_frame_winner",-1))
	miss_sequence=int(s.get("miss_sequence",0))
	miss_warning=bool(s.get("miss_warning",false))
	free_ball_available=bool(s.get("free_ball_available",false))
	cue_in_hand=bool(s.get("cue_in_hand",false))
	sim.rng.state=int(str(s.rng_state))
	messages.assign(s.messages)
	say("Match resumed — engine r"+ENGINE_REVISION+".")
	sync_meshes()
	if not between_frames: check_concession()
	update_score()
