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
	if failures==0: print("Physics checks passed")
	quit(0 if failures==0 else 1)
