extends SceneTree

const Sim = preload("res://table_sim.gd")
var failures = 0

func check(condition: bool, message: String):
	if not condition:
		failures += 1
		printerr("FAIL: "+message)

func settle(s):
	for tick in range(12000):
		if not s.moving: return
		s.step()
	check(false,"Shot did not settle")

func _initialize():
	var s = Sim.new()
	s.rack()
	check(s.balls.size()==22,"22 balls in rack")
	check(s.reds()==15,"15 reds in rack")
	s.balls.clear()
	s.add_ball(0,Vector2(-0.4,0.0))
	s.add_ball(1,Vector2(0,0))
	s.strike(Vector2.RIGHT,1.3,0.0)
	settle(s)
	check(s.first_hit==1,"First object ball collision recorded")
	check(s.balls[1].p.x>0.1,"Momentum transferred to object ball")
	s.balls.clear()
	s.add_ball(0,Vector2(0,-0.5))
	s.add_ball(1,Vector2(0,0.4))
	s.strike(Vector2.DOWN,1.6,0.0)
	settle(s)
	check(not s.balls[1].live and s.sunk.has(1),"Object ball enters middle pocket")
	s.respot(1)
	check(s.balls[1].live,"Respot restores ball")
	var a = Sim.new()
	var b = Sim.new()
	a.rack()
	b.rack()
	a.strike(Vector2(1,0.09),2.0,-0.2)
	b.strike(Vector2(1,0.09),2.0,-0.2)
	settle(a)
	settle(b)
	for i in range(a.balls.size()):
		check(a.balls[i].p==b.balls[i].p and a.balls[i].live==b.balls[i].live,"Fixed-step repeatability")
	var made=0
	for k in range(40):
		var trial=Sim.new()
		trial.rng.seed=k+10
		trial.add_ball(0,Vector2(-0.15,0.05))
		trial.add_ball(1,Vector2(0,0.48))
		var legal: Array[int]=[1]
		var plan=trial.plan(legal,[15,16,15,15,16,15,15,15,16,15,15])
		check(plan.pot,"Routine red selected as pot")
		trial.strike(plan.dir,plan.speed,plan.spin)
		settle(trial)
		if trial.sunk.has(1) and not trial.sunk.has(0): made+=1
	print("Routine pot conversion: %d/40" % made)
	check(made>=34,"Routine pot conversion >=85%")
	var difficult=Sim.new()
	difficult.add_ball(0,Vector2(-1.55,0))
	difficult.add_ball(1,Vector2(1.25,0))
	var hard_legal:Array[int]=[1]
	var hard=difficult.plan(hard_legal,[19,19,19,19,19,19,19,19,19,19,19])
	check(not hard.pot,"Elite player declines speculative long thin pot")
	var forced=Sim.new()
	forced.add_ball(0,Vector2(-0.15,0.05))
	forced.add_ball(1,Vector2(0,0.48))
	var force_legal:Array[int]=[1]
	check(not forced.plan(force_legal,[19,19,19,19,19,19,19,19,19,19,19],true).pot,"Forced safety never attacks")
	# A playable medium pot should beat a speculative safety.
	var medium=Sim.new()
	medium.add_ball(0,Vector2(-0.35,-0.5))
	medium.add_ball(1,Vector2(0,0.20))
	var medium_legal:Array[int]=[1]
	check(medium.plan(medium_legal,[18,18,18,18,18,18,18,18,18,18,18]).pot,"Reasonable medium pot is attacked")
	check(not medium.plan(medium_legal,[18,18,18,18,18,18,18,18,18,18,18],false,false,true).pot,"Chaser seeks snooker instead of pot")
	var rules=Sim.new()
	rules.rack()
	check(rules.points_remaining(1)==147,"Full rack remaining")
	rules.balls[7].live=false
	check(rules.points_remaining(0)==146,"After first red, colour still available")
	for i in range(7,rules.balls.size()): rules.balls[i].live=false
	check(rules.points_remaining(2)==27,"Colours remaining")
	check(rules.snookers_required(27,2)==0,"Clearance can tie")
	check(rules.snookers_required(28,2)==1,"One snooker needed")
	check(rules.snookers_required(39,2)==3,"Three snookers needed")
	check(rules.snookers_required(40,2)==4,"Four snooker concession threshold")
	check(rules.points_remaining(5)==18,"Blue pink black remaining")
	check(rules.snookers_required(29,5)==3,"Higher-value foul units")
	var cover=Sim.new()
	cover.add_ball(0,Vector2(-0.5,0))
	cover.add_ball(1,Vector2(0.6,0))
	cover.add_ball(4,Vector2(0.05,0.065))
	var one_red:Array[int]=[1]
	check(cover.snooker_quality(cover.balls[0].p,one_red)>=1.0,"One blocked extreme edge of sole ball on is a snooker")
	cover.add_ball(1,Vector2(-0.2,-0.7))
	var two_reds:Array[int]=[1,3]
	check(cover.snooker_quality(cover.balls[0].p,two_reds)<1.0,"One fully accessible red prevents snooker")
	# A tempting ball beside a pocket must not be sacrificed by a chaser.
	var chase=Sim.new()
	chase.rng.seed=42
	chase.add_ball(0,Vector2(0,-0.1))
	chase.add_ball(2,Vector2(0,0.73))
	chase.add_ball(3,Vector2(-0.5,0.3))
	chase.add_ball(4,Vector2(0.35,0.45))
	var yellow:Array[int]=[1]
	var chase_plan=chase.plan(yellow,[18,18,18,18,18,18,18,18,18,18,18],true,false,true)
	check(not chase_plan.pot,"Snooker mode forbids deliberate pots")
	chase.strike(chase_plan.dir,chase_plan.speed,chase_plan.spin)
	settle(chase)
	check(chase.first_hit==1 and chase.sunk.is_empty(),"Snooker mode preserves easy yellow and contacts legally")
	# A sequence of reds/colours is a better check than isolated potting.
	var chain=Sim.new()
	chain.rng.seed=121
	chain.add_ball(0,Vector2(0,-0.4))
	chain.add_ball(5,Vector2(0,0.58))
	chain.add_ball(1,Vector2(0,0.10))
	var red:Array[int]=[2]
	check(chain.next_targets(2,1)==[1],"After red select a colour")
	chain.balls[2].live=false
	check(chain.next_targets(1,0).is_empty(),"After last red and nominated colour, yellow is next")
	chain.add_ball(2,Vector2(-1.05,0.29))
	check(chain.next_targets(1,0)==[3],"Last nominated colour leads to yellow, not next higher colour")
	# Score a red and a colour using physics, retaining actual cue position.
	var visit=Sim.new()
	visit.rng.seed=7
	visit.add_ball(0,Vector2(-0.2,-0.25))
	visit.add_ball(1,Vector2(0,0.55))
	visit.add_ball(5,Vector2(0,-0.55))
	var elite=[19,20,20,19,20,20,19,18,19,19,19]
	var first=visit.plan([1],elite,false,false,false,[],1,false)
	check(first.pot,"Break starter selected")
	visit.strike(first.dir,first.speed,first.spin)
	settle(visit)
	check(visit.sunk.has(1) and not visit.sunk.has(0),"Opening red potted legally")
	if visit.sunk.has(1) and visit.balls[0].live and visit.balls[2].live:
		var second=visit.plan([2],elite,false,false,false,[],0,true)
		check(second.pot,"Position retained for colour")
		visit.strike(second.dir,second.speed,second.spin)
		settle(visit)
		check(visit.sunk.has(2) and not visit.sunk.has(0),"Consecutive colour potted legally")
	# A direct screw route to a tight pair must be shortlisted for development.
	var pack=Sim.new()
	pack.add_ball(0,Vector2(0,-0.30))
	pack.add_ball(7,Vector2(0,0.40))
	pack.add_ball(1,Vector2(0.036,-0.56))
	pack.add_ball(1,Vector2(0.0886,-0.56))
	var tight=pack.packed_reds()
	check(tight.size()==2,"Tight pair identified")
	var colours:Array[int]=[1]
	var routes=pack.pot_candidates(pack.balls[0].p,colours)
	var route_found=false
	for c in routes:
		if Vector2(c.out).dot(Vector2.DOWN)>0.95:
			route_found=pack.split_route(c,2.8,-1.0,tight)>0.12
			if route_found: break
	check(route_found,"Screw off black detects pack contact")
	var preview_found=false
	for c in routes:
		for pace in [1.9,2.1,2.4,2.8,3.2,3.6]:
			var option=c.duplicate()
			option["speed"]=pace
			option["spin"]=-1.0
			var result=pack.preview_attack(option,0,[19,19,19,19,19,20,19,19,19,19,19],tight,pack.open_red_count())
			if result.ok and int(result.moved)>0: preview_found=true
	check(preview_found,"Physics preview pots black and moves packed reds")
	pack.balls[3].p=Vector2(0.7,-0.3)
	check(pack.packed_reds().is_empty(),"Loose reds do not need a split")
	if failures==0: print("Physics checks passed")
	quit(0 if failures==0 else 1)
