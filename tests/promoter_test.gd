extends SceneTree
var failures=0
func check(ok:bool,msg:String):
	if not ok:
		failures+=1
		printerr("FAIL: "+msg)
func _initialize():
	call_deferred("run")
func run():
	var s=root.get_node("Promoter")
	s.rng.seed=1234
	s.new_career("Test")
	check(s.data.players.size()==134,"Real roster and six prospects")
	check(s.data.prospects.size()==6,"Six-player intake")
	verify_academy(s)
	verify_trainers(s)
	verify_intake_reroll(s)
	check(s.data.cash==1000000,"Fresh opening balance")
	check(s.data.opportunities.is_empty(),"No forced opening business action")
	var id=int(s.data.prospects[0])
	var other=int(s.data.prospects[1])
	# Real-world regression: close/reopen the app before recruiting.
	s.save_career()
	s.load_slot(1)
	check(s.signing_block_reason(id).is_empty(),"First prospect eligible after JSON reload")
	check(s.signing_block_reason(other).is_empty(),"Second prospect eligible after JSON reload")
	var scout_ui=load("res://Manager.tscn").instantiate()
	root.add_child(scout_ui)
	scout_ui.selected_player=id
	scout_ui.show_page("Player")
	var offer_button=find_button(scout_ui,"Submit offer")
	check(offer_button!=null and not offer_button.disabled,"Offer button enabled after reload")
	if offer_button!=null and not offer_button.disabled: offer_button.pressed.emit()
	check(s.data.contracts.has(str(id)),"First prospect signed using actual offer button")
	root.remove_child(scout_ui)
	scout_ui.free()
	check(s.data.training.has(str(id)),"Automatic coaching assigned")
	s.load_slot(1)
	check(s.signing_block_reason(other).is_empty(),"Second prospect still eligible after first signing and reload")
	check(s.offer(other,3,30000,15).begins_with("Accepted"),"Sign second without XP")
	check(s.data.blocked_intake_year==2,"Second signing forfeits next intake")
	check(s.set_sparring(id,other)=="Sparring arranged.","Stable sparring")
	check(int(s.data.sparring[str(other)])==id,"Mutual stable sparring")
	check(s.set_sparring(id,5)=="Sparring arranged.","Veteran sparring")
	check(not s.data.sparring.has(str(other)),"Old mutual link cleared")
	var t=s.data.training[str(id)]
	var skill=int(t.skill)
	var initial=int(t.baseline)
	var milestone:int=int(t.target)
	for tick in range(600):
		if bool(t.review): break
		s.finish_training()
	check(bool(t.review),"Automatic trainer-specific review")
	check(milestone==mini(initial+s.trainer_target(id),s.cap_for(id,skill)),"Trainer-specific milestone")
	check(int(s.player(id).skills[skill])==milestone,"No overshoot at milestone")
	check(not s.advance(),"Review blocks advance")
	for key in s.data.training.keys():
		var plan=s.data.training[key]
		if plan.review:
			var next=s.suggested_skill(int(key))
			check(s.review_training(int(key),next)=="Coaching focus confirmed.","Review confirmed")
	s.data.next_opportunity_turn=s.data.turn
	s.generate_opportunities()
	check(s.data.opportunities.size()==1,"Incoming opportunity generated")
	var offer_id=int(s.data.opportunities[0].id)
	check(s.accept_opportunity(offer_id)=="Opportunity accepted.","Optional offer accepted")
	check(s.data.opportunities.is_empty(),"Accepted removed from inbox")
	s.data.sponsor_offers[str(id)]={"brand":"Test Sponsor","annual":26000,"years":1,"expires":4,"reason":"Future-star potential","countered":false}
	check(s.negotiate_sponsor(id,26000,1)=="Sponsorship agreed.","Player sponsorship negotiation")
	var cash=int(s.data.cash)
	s.pay_sponsors()
	check(int(s.data.cash)==cash+150,"Agency earns commission only")
	check(int(s.data.sponsor_income[str(id)])==850,"Player receives balance")
	var fs=s.fixtures()
	check(not fs.is_empty(),"Live tournament fixtures")
	var f=fs[0]
	check(s.open_match(f),"Open fixture")
	check(not s.advance(),"Cannot advance over active fixture")
	s.complete_match(true,3,0,50)
	check(s.data.event.played.has(f.key),"3D result recorded")
	check(s.resolve_current_round() and s.data.turn==1,"Round resolves without date advance")
	check(s.advance(),"Advance fortnight without mandatory business selection")
	check(s.data.history.size()>0,"Results persist")
	s.save_career()
	s.load_slot(2)
	check(s.data.is_empty(),"Separate slot")
	s.load_slot(1)
	check(s.data.turn==2 and s.data.contracts.has(str(id)),"Save restored")
	check(s.data.sponsors.has(str(id)) and s.data.training.has(str(id)),"New systems persist")
	var manager=load("res://Manager.tscn").instantiate()
	root.add_child(manager)
	for page in ["Overview","Scouting","Stable","Development","Business","Tour","Rankings","Finance","History"]:
		manager.show_page(page)
	manager.selected_player=id
	manager.show_page("Player")
	manager.show_saves()
	root.remove_child(manager)
	manager.free()
	s.data.turn=27
	s.intake()
	check(s.data.prospects.is_empty() and s.sign_limit()==0,"No intake next season")
	s.data.turn=53
	s.intake()
	check(s.data.prospects.size()==6 and s.sign_limit()==2,"Intake resumes following year")
	# Extension terms are player-initiated; old deal remains until expiry.
	s.data.contracts[str(id)].end=int(s.data.turn)+2
	s.generate_renewals()
	check(s.data.renewal_offers.has(str(id)),"Player proposes extension before expiry")
	var renewal=s.data.renewal_offers[str(id)]
	var old_end=int(s.data.contracts[str(id)].end)
	check(s.renew(id,int(renewal.years),int(renewal.annual),int(renewal.commission))=="Renewal accepted.","Accept requested terms")
	check(int(s.data.contracts[str(id)].end)==old_end and s.data.contracts[str(id)].has("extension"),"Extension preserves current terms")
	s.data.cash=10000000
	for i in range(8):
		check(s.offer(i,1,350000,5).begins_with("Accepted"),"Fill stable")
	check(s.signed_ids().size()==10,"Stable reaches cap")
	var roster_ui=load("res://Manager.tscn").instantiate()
	root.add_child(roster_ui)
	roster_ui.show_page("Stable")
	check(not roster_ui.body.get_parent() is ScrollContainer,"Stable uses non-scrolling workspace")
	var roster_panel=roster_ui.body.get_child(0).get_child(0)
	var visible_rows=0
	for child in roster_panel.get_children():
		if child is Button and str(child.name).begins_with("StablePlayer"): visible_rows+=1
	check(visible_rows==10,"All ten stable rows created")
	root.remove_child(roster_ui)
	roster_ui.free()
	check(s.offer(8,1,350000,5)=="Stable is full (10 players).","Eleventh player blocked")
	s.data.cash=10000000
	var before=int(s.data.cash)
	var cost=s.release_cost(0)
	check(s.release_player(0)=="Player released. Stable place available.","Release frees stable place")
	check(s.signed_ids().size()==9 and int(s.data.cash)==before-cost,"Release charges buyout")
	check(s.player(0).pro,"Released player remains on tour")
	var code=s.export_save(1)
	check(not code.is_empty(),"Portable save exported")
	check(s.import_save(1,code)!="Career imported successfully.","Import cannot overwrite")
	check(s.import_save(2,code)=="Career imported successfully.","Portable save imports into empty slot")
	check(s.signed_ids().size()==9 and s.data.turn==53,"Imported state preserved")
	# Resume a previous-engine match snapshot with the new match scene.
	verify_resumed_match(s)
	if failures==0: print("Promoter checks passed")
	quit(0 if failures==0 else 1)

func verify_intake_reroll(s):
	var saved:Dictionary=s.data.duplicate(true)
	var saved_rng:int=s.rng.state
	var original:Array=s.data.prospects.duplicate()
	check(s.intake_rerolls_left()==1 and s.intake_reroll_block_reason().is_empty(),"First intake has one available reroll")
	var scout_ui=load("res://Manager.tscn").instantiate()
	root.add_child(scout_ui)
	scout_ui.show_page("Scouting")
	var reroll_button=find_button(scout_ui,"Reroll all prospects (1/1)")
	check(reroll_button!=null and not reroll_button.disabled,"Reroll button enabled")
	root.remove_child(scout_ui)
	scout_ui.free()
	var cash:int=int(s.data.cash)
	check(s.reroll_intake().begins_with("Youth intake rerolled"),"Reroll succeeds")
	check(s.data.prospects.size()==6 and s.intake_rerolls_left()==0,"Six replacements and no rerolls left")
	check(int(s.data.cash)==cash and int(s.data.signings)==0,"Reroll free and does not use signing slots")
	for raw_id in original:
		check(not s.is_shortlisted(int(raw_id)) and not s.signing_block_reason(int(raw_id)).is_empty(),"Discarded prospect cannot be signed")
	for raw_id in s.data.prospects:
		check(s.average(int(raw_id))>=60.0,"Rerolled prospect obeys minimum OVR")
	var replacement:Array=s.data.prospects.duplicate()
	s.reroll_intake()
	check(s.data.prospects==replacement,"Second reroll cannot change shortlist")
	s.load_slot(int(s.slot))
	check(s.intake_rerolls_left()==0 and s.data.prospects==replacement,"Reroll usage survives save reload")
	s.data.turn=27
	s.intake()
	check(s.intake_rerolls_left()==1,"Next eligible intake restores reroll")
	s.data.signings=1
	check(not s.intake_reroll_block_reason().is_empty(),"Cannot reroll after signing")
	s.data=saved
	s.rng.state=saved_rng
	s.save_career()

func verify_trainers(s):
	var saved:Dictionary=s.data.duplicate(true)
	var saved_rng:int=s.rng.state
	var id:int=int(s.data.prospects[0])
	var p:Dictionary=s.player(id)
	p["trainer_grade"]="exceptional"
	check(s.trainer_label(id)=="Exceptional trainer" and s.trainer_target(id)==10,"Exceptional classification and double milestone")
	var exceptional_total:int=0
	var burst:bool=false
	for i in range(300):
		var gain:int=s.training_gain(id,0.5,1.0)
		exceptional_total+=gain
		if gain>=5: burst=true
	check(burst,"Exceptional trainers have breakthrough fortnights")
	p["trainer_grade"]="poor"
	check(s.trainer_label(id)=="Poor trainer" and s.trainer_target(id)==5,"Poor classification and normal milestone")
	var poor_total:int=0
	for i in range(300):
		var gain:int=s.training_gain(id,0.5,1.0)
		check(gain<=1,"Poor trainer gains at most one point")
		poor_total+=gain
	p["trainer_grade"]="average"
	var average_total:int=0
	for i in range(300): average_total+=s.training_gain(id,0.5,1.0)
	check(poor_total<average_total and average_total<exceptional_total,"Trainer grades materially change growth")
	for candidate in s.data.players:
		check(candidate.has("trainer_grade"),"Trainer classification exists on every player")
	s.data=saved
	s.rng.state=saved_rng

func verify_academy(s):
	var saved:Dictionary=s.data.duplicate(true)
	var saved_rng:int=s.rng.state
	var elite:int=0
	for sample in range(60):
		s.intake()
		check(s.data.prospects.size()==6,"Six prospects every eligible intake")
		for raw_id in s.data.prospects:
			var id:int=int(raw_id)
			var p:Dictionary=s.player(id)
			var ovr:float=s.average(id)
			check(ovr>=60.0,"Minimum 60 actual overall")
			if ovr>=75.0: elite+=1
			check(s.potential_rating(id)>=ceili(ovr) and s.potential_rating(id)<=100,"Valid visible potential")
			check(p.has("academy_trait"),"Persistent hidden trait")
			for i in range(11): check(int(p.potential[i])>=int(p.skills[i]),"Ceiling never below current skill")
	check(elite>0 and elite<100,"Occasional elite recruits, not every player")
	s.data=saved.duplicate(true)
	s.rng.state=saved_rng
	s.data.erase("academy_version")
	s.data.prospects=s.data.prospects.slice(0,2)
	var legacy_id:int=int(s.data.prospects[0])
	s.player(legacy_id).skills=[50,50,50,50,50,50,50,50,50,50,50]
	s.migrate()
	check(s.data.prospects.size()==6 and s.average(legacy_id)>=60.0,"Existing unsigned shortlist expands and upgrades")
	var count:int=s.data.players.size()
	s.migrate()
	check(s.data.players.size()==count,"Migration is idempotent")
	s.data=saved
	s.rng.state=saved_rng

func find_button(node:Node,caption:String)->Button:
	if node is Button and node.text==caption: return node
	for child in node.get_children():
		var found=find_button(child,caption)
		if found!=null: return found
	return null

func verify_resumed_match(s):
	s.new_career("Resume regression")
	var fixtures=s.fixtures()
	check(not fixtures.is_empty(),"Fixture available for resume test")
	if fixtures.is_empty(): return
	check(s.open_match(fixtures[0]),"Open fixture for old checkpoint")
	var table=preload("res://table_sim.gd").new()
	table.rack()
	var saved_balls:Array=[]
	for i in range(table.balls.size()):
		var b=table.balls[i]
		saved_balls.append({"value":b.value,"x":b.p.x,"y":b.p.y,"live":i<7})
	s.data.match_snapshot={"balls":saved_balls,"scores":[68,33],"frames":[1,1],"active":1,"phase":2,"nominated":2,"current_break":0,"high_break":[68,33],"shot_count":55,"between_frames":false,"rng_state":str(table.rng.state),"messages":["Old checkpoint"]}
	s.save_career()
	var slot=int(s.slot)
	s.load_slot(slot)
	s.match_requested=true
	var match_scene=load("res://Main.tscn").instantiate()
	root.add_child(match_scene)
	check(match_scene.frames==[1,1] and match_scene.scores==[68,33],"Old match preserves completed frames and score")
	check(match_scene.arena.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"Broadcast camera defaults to perspective")
	check(match_scene.arena.shadows.size()==22,"All balls have contact shadows")
	match_scene.update_camera()
	check(match_scene.arena.camera_mode==1,"Corner camera available")
	match_scene.update_camera()
	check(match_scene.arena.camera.projection==Camera3D.PROJECTION_ORTHOGONAL,"Overhead camera optional")
	check(match_scene.snooker_label.text.contains("2 SNOOKERS"),"New scoreboard active in old saved match")
	check(s.data.match_snapshot.get("engine_revision","")==match_scene.ENGINE_REVISION,"Resumed checkpoint uses new engine revision")
	# The actual resumed match must play a non-potting snooker attempt.
	match_scene.next_shot()
	check(match_scene.chasing_snookers,"Trailing striker enters snooker mode")
	for tick in range(12000):
		if not match_scene.sim.moving: break
		match_scene.sim.step()
	check(match_scene.sim.sunk.is_empty(),"Resumed chaser preserves remaining balls")
	match_scene.shot_in_progress=false
	match_scene.resolve_shot()
	# Four snookers required, now on yellow, no scoring visit in progress.
	match_scene.phase=2
	match_scene.active=1
	match_scene.current_break=0
	match_scene.scores=[73,33]
	match_scene.next_shot()
	check(match_scene.between_frames and match_scene.frames==[2,1],"Resumed match automatically concedes at four snookers")
	check(not match_scene.shot_in_progress,"Conceded frame does not play another shot")
	verify_referee(match_scene)
	verify_instant_frame(s,match_scene)
	root.remove_child(match_scene)
	match_scene.free()
	verify_fast_full_match(s)

func verify_referee(m):
	var Ref=preload("res://referee.gd")
	check(Ref.is_miss(true,false,false,0,true),"Wrong first contact is miss")
	check(not Ref.is_miss(true,true,false,0,true),"Snookers required exception")
	check(not Ref.is_miss(true,false,true,0,true),"Snookers required after stroke exception")
	check(Ref.is_miss(true,true,true,1,true),"Restored full-ball sequence overrides score exception")
	check(not Ref.is_miss(false,false,false,0,true),"Legal first contact not miss")
	m.match_over=false
	m.between_frames=false
	m.frames=[0,0]
	m.target_frames=5
	m.scores=[0,0]
	m.active=0
	m.phase=2
	m.current_break=0
	m.miss_sequence=2
	m.miss_warning=true
	m.sim.rack()
	for i in range(1,m.sim.balls.size()): m.sim.balls[i].live=i==1 or i==6
	m.sim.balls[0].p=Vector2(-0.5,0.0)
	m.sim.balls[1].p=Vector2(0.5,0.0)
	m.capture_stroke()
	m.sim.first_hit=-1
	m.sim.sunk.clear()
	m.resolve_shot()
	check(m.frames==[0,1] and m.between_frames,"Third warned miss forfeits frame")
	check(m.scores==[0,4],"Foul points retained")
	m.between_frames=false
	m.frames=[0,0]
	m.scores=[0,0]
	m.active=0
	m.phase=2
	m.current_break=0
	m.miss_sequence=0
	m.miss_warning=false
	m.free_nomination=6
	m.sim.rack()
	for i in range(7,m.sim.balls.size()): m.sim.balls[i].live=false
	m.capture_stroke()
	m.sim.first_hit=6
	m.sim.balls[6].live=false
	m.sim.sunk.assign([6])
	m.resolve_shot()
	check(m.scores==[2,0] and m.phase==2 and m.sim.balls[6].live,"Free ball scores ball-on value and is respotted; actual yellow remains on")

func prepare_instant_black(m):
	m.begin_frame()
	set_instant_black(m)

func set_instant_black(m):
	for i in range(1,m.sim.balls.size()): m.sim.balls[i].live=i==6
	m.sim.balls[0].p=Vector2(-0.15,0.05)
	m.sim.balls[6].p=Vector2(0,0.48)
	m.phase=7
	m.active=0
	m.scores=[51,48]
	m.shot_count=1
	m.sim.rng.seed=10

func drain_instant_sim(m):
	var deadline:int=Time.get_ticks_msec()+15000
	while m.fast_mode!=0 and Time.get_ticks_msec()<deadline:
		m.process_fast_sim()
	check(m.fast_mode==0,"Instant shot simulation finishes within bounded test time")

func verify_instant_frame(s,m):
	m.target_frames=int((s.best_of()+1)/2)
	m.frames=[0,0]
	m.high_break=[68,33]
	m.match_statistics=[{},{}]
	prepare_instant_black(m)
	m.request_instant_frame()
	check(m.fast_mode==1,"Instant frame queues actual strokes")
	drain_instant_sim(m)
	if m.fast_mode!=0: return
	check(m.frames[0]+m.frames[1]==1 and m.between_frames and not m.match_over,"Instant frame completes exactly one frame")
	check(m.high_break[0]>=68 and m.high_break[1]>=33,"Instant frame preserves earned breaks")
	check(int(m.match_statistics[0].get("shots",0))+int(m.match_statistics[1].get("shots",0))>0,"Actual strokes measured")
	check(s.can_play() and int(s.data.match_snapshot.get("statistics",[{},{}])[0].get("frames_measured",0))==1,"Instant frame checkpoint persists statistics")
	m.restore_match(s.data.match_snapshot)
	check(m.frames[0]+m.frames[1]==1 and int(m.match_statistics[0].get("frames_measured",0))==1,"Simulated frame survives reload")
	m.request_instant_frame()
	set_instant_black(m)
	drain_instant_sim(m)
	if m.fast_mode!=0: return
	check(m.frames[0]+m.frames[1]==2 and not m.match_over,"Instant next frame does not skip extra frames")
	m.next_shot()
	check(not m.between_frames and m.frames[0]+m.frames[1]==2,"Normal play resumes after frame simulation")
	var fixture_key:String=str(s.data.fixture.key)
	var id:int=int(s.data.fixture.a)
	m.frames=[m.target_frames-1,m.target_frames-1]
	prepare_instant_black(m)
	m.request_instant_result()
	drain_instant_sim(m)
	if m.fast_mode!=0: return
	check(maxi(int(m.frames[0]),int(m.frames[1]))==m.target_frames and m.match_over,"Instant match ends at winning target")
	check(not s.can_play() and s.data.event.played.has(fixture_key),"Deciding simulated frame records career result")
	var lifetime:Dictionary=s.stats_for(id,3)
	check(int(lifetime.get("frames_measured",0))==3,"Lifetime measured frames persist")
	var final_frames:Array=m.frames.duplicate()
	m.request_instant_frame()
	check(m.frames==final_frames,"Completed match cannot award extra frames")
	check(not m.stats_panel.visible,"Statistics initially hidden")
	m.toggle_statistics(0,3)
	check(m.stats_panel.visible and m.stats_heading.text.contains("Lifetime"),"Lifetime statistics opens")
	m.toggle_statistics(0,3)
	check(not m.stats_panel.visible,"Same button hides statistics")

func verify_fast_full_match(s):
	s.match_requested=false
	var scene=load("res://Main.tscn").instantiate()
	root.add_child(scene)
	scene.target_frames=18
	scene.sim.rng.seed=1234
	var started:int=Time.get_ticks_msec()
	scene.request_instant_result()
	check(scene.fast_mode==2,"Full best-of-35 instant match starts")
	drain_instant_sim(scene)
	var elapsed:int=Time.get_ticks_msec()-started
	print("Fast shot model best-of-35: %d ms" % elapsed)
	check(elapsed<5000,"Full long match finishes within five seconds on build runner")
	check(scene.match_over and maxi(int(scene.frames[0]),int(scene.frames[1]))==18,"Full match reaches correct winning target")
	var shots:int=0
	for side in range(2):
		var d:Dictionary=scene.match_statistics[side]
		shots+=int(d.get("shots",0))
		check(int(d.get("model_shots",0))==int(d.get("shots",0)),"All instant shots individually counted")
		check(int(d.get("pot_success",0))<=int(d.get("pot_attempts",0)),"Pot accuracy denominator valid")
		check(int(d.get("safety_success",0))<=int(d.get("safety_attempts",0)),"Safety denominator valid")
		check(int(d.get("escape_success",0))<=int(d.get("escape_attempts",0)),"Escape denominator valid")
		check(int(d.get("long_pots",0))<=int(d.get("long_attempts",0)),"Long pot denominator valid")
		check(int(d.get("frames_measured",0))==int(scene.frames[0])+int(scene.frames[1]),"Every simulated frame records shot data")
	check(shots>100,"Full match generates substantial shot data")
	root.remove_child(scene)
	scene.free()
