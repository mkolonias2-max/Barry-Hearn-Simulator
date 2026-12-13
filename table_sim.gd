extends RefCounted

# Pure planar physics; rendering never changes results.
const L = 1.785
const W = 0.89
const R = 0.02625
const DT = 1.0 / 240.0
const POCKET = 0.058
const DRAG = 0.49
const SPOTS = {2: Vector2(-1.05,0.29), 3: Vector2(-1.05,-0.29), 4: Vector2(-1.05,0), 5: Vector2(0,0), 6: Vector2(0.89,0), 7: Vector2(1.46,0)}
var pockets: Array[Vector2] = []
var balls: Array[Dictionary] = []
var sunk: Array[int] = []
var first_hit = -1
var spin = 0.0
var moving = false
var prior_positions: Array[Vector2] = []
var rng = RandomNumberGenerator.new()

func _init():
	for x in [-L,0.0,L]:
		for y in [-W,W]:
			pockets.append(Vector2(x,y))

func rack():
	balls.clear()
	add_ball(0,Vector2(-1.28,0.19))
	for value in range(2,8):
		add_ball(value,SPOTS[value])
	for row in range(5):
		for col in range(row+1):
			add_ball(1,Vector2(0.965+row*R*1.76,(col-row*0.5)*R*2.02))
	sunk.clear()
	first_hit = -1
	moving = false

func add_ball(value: int, p: Vector2):
	balls.append({"value":value,"p":p,"v":Vector2.ZERO,"live":true})

func strike(direction: Vector2, speed: float, effect: float):
	if moving or not balls[0].live: return
	first_hit = -1
	sunk.clear()
	spin = effect
	balls[0].v = direction.normalized()*speed
	moving = true

func step():
	if not moving: return
	prior_positions.clear()
	for b in balls: prior_positions.append(b.p)
	for b in balls:
		if not b.live: continue
		var v: Vector2 = b.v
		b.p += v * DT
		b.v = v.move_toward(Vector2.ZERO,DRAG*DT)
		var p: Vector2 = b.p
		for pocket in pockets:
			if p.distance_to(pocket) < POCKET:
				b.live = false
				b.v = Vector2.ZERO
				sunk.append(balls.find(b))
				break
		if not b.live: continue
		if abs(p.x) > L-R:
			b.p.x = sign(p.x)*(L-R)
			b.v.x *= -0.78
		if abs(p.y) > W-R:
			b.p.y = sign(p.y)*(W-R)
			b.v.y *= -0.78
	for i in range(balls.size()):
		var a = balls[i]
		if not a.live: continue
		for j in range(i+1,balls.size()):
			var b = balls[j]
			if not b.live: continue
			var d: Vector2 = b.p-a.p
			var dist = d.length()
			if dist >= R*2.0: continue
			var n = d.normalized() if dist > 0.00001 else Vector2.RIGHT
			# Recover the actual first contact along the relative movement.
			var old_d: Vector2 = prior_positions[j]-prior_positions[i]
			var travel: Vector2 = d-old_d
			var aa = travel.length_squared()
			if aa>0.00000000001 and old_d.length()>=R*2.0:
				var bb = 2.0*old_d.dot(travel)
				var cc = old_d.length_squared()-4.0*R*R
				var disc = bb*bb-4.0*aa*cc
				if disc>=0.0:
					var contact = (-bb-sqrt(disc))/(2.0*aa)
					if contact>=0.0 and contact<=1.0:
						n = (old_d+travel*contact).normalized()
			var correction = n*(R*2.0-dist+0.00001)*0.5
			a.p -= correction
			b.p += correction
			var rel: float = (a.v-b.v).dot(n)
			if rel <= 0.0: continue
			var impulse = n*rel*0.97
			a.v -= impulse
			b.v += impulse
			if i == 0 and first_hit < 0:
				first_hit = j
				a.v += n*rel*spin*0.26
				spin = 0.0
	moving = false
	for b in balls:
		if b.live and b.v.length() > 0.004:
			moving = true
			break
	if not moving:
		for b in balls: b.v = Vector2.ZERO

func reds() -> int:
	var count = 0
	for b in balls:
		if b.live and b.value == 1: count += 1
	return count

func free_position(p: Vector2, ignore: int) -> bool:
	for i in range(balls.size()):
		if i != ignore and balls[i].live and balls[i].p.distance_to(p) < R*2.02:
			return false
	return true

func respot(i: int):
	var value: int = balls[i].value
	var p: Vector2 = SPOTS.get(value,Vector2(-1.25,0.19))
	if not free_position(p,i):
		for v in range(7,1,-1):
			if free_position(SPOTS[v],i):
				p = SPOTS[v]
				break
	if not free_position(p,i):
		for k in range(1,120):
			var q = p+Vector2(k*R*0.5,0)
			if q.x < L-R and free_position(q,i):
				p = q
				break
	balls[i].p = p
	balls[i].v = Vector2.ZERO
	balls[i].live = true

func clear_path(a: Vector2,b: Vector2, ignore_a: int,ignore_b: int) -> bool:
	var d = b-a
	if d.length_squared() < 0.000001: return false
	for i in range(balls.size()):
		if i == ignore_a or i == ignore_b or not balls[i].live: continue
		var t = clampf((balls[i].p-a).dot(d)/d.length_squared(),0.0,1.0)
		if balls[i].p.distance_to(a+d*t) < R*2.03: return false
	return true

# Geometric candidates plus a one-shot positional lookahead. Physics alone pots balls.
func pot_candidates(cue: Vector2, legal: Array[int], ignored: int = -1) -> Array:
	var result: Array = []
	for i in legal:
		if i==ignored or not balls[i].live: continue
		var p: Vector2 = balls[i].p
		for hole in pockets:
			var out = (hole-p).normalized()
			var ghost = p-out*R*2.0
			if abs(ghost.x)>L-R or abs(ghost.y)>W-R: continue
			var aim = (ghost-cue).normalized()
			var cut = aim.dot(out)
			if cut<0.24 or not clear_path_ex(cue,ghost,0,i,ignored) or not clear_path_ex(p,hole,0,i,ignored): continue
			var distance = cue.distance_to(ghost)
			var path = p.distance_to(hole)
			var difficulty = distance*0.75+path*0.65+(1.0-cut)*2.5
			result.append({"i":i,"aim":aim,"distance":distance,"cut":cut,"path":path,"out":out,"ghost":ghost,"difficulty":difficulty})
	return result

func clear_path_ex(a: Vector2,b: Vector2,ignore_a: int,ignore_b: int,ignore_c: int) -> bool:
	var d = b-a
	if d.length_squared()<0.000001: return false
	for i in range(balls.size()):
		if i==ignore_a or i==ignore_b or i==ignore_c or not balls[i].live: continue
		var t = clampf((balls[i].p-a).dot(d)/d.length_squared(),0.0,1.0)
		if balls[i].p.distance_to(a+d*t)<R*2.0: return false
	return true

func predicted_cue(candidate: Dictionary, speed: float, effect: float) -> Vector2:
	var n: Vector2 = candidate.out
	var aim: Vector2 = candidate.aim
	var impact = sqrt(maxf(0.0,speed*speed-2.0*DRAG*candidate.distance))
	var v = (aim-n*candidate.cut*0.97+n*candidate.cut*effect*0.26)*impact
	var p: Vector2 = candidate.ghost+v*v.length()/(2.0*DRAG)
	for k in range(4):
		if abs(p.x)>L-R: p.x=sign(p.x)*(2.0*(L-R)-abs(p.x))
		if abs(p.y)>W-R: p.y=sign(p.y)*(2.0*(W-R)-abs(p.y))
	return p.clamp(Vector2(-L+R,-W+R),Vector2(L-R,W-R))

func next_targets(i: int) -> Array[int]:
	var result: Array[int] = []
	var value: int = balls[i].value
	for j in range(1,balls.size()):
		if j==i or not balls[j].live: continue
		var v: int = balls[j].value
		if value==1 and v>1: result.append(j)
		elif value>1 and reds()>0 and v==1: result.append(j)
		elif value>1 and reds()==0 and v==value+1: result.append(j)
	return result

func position_quality(p: Vector2, targets: Array[int], ignored: int) -> float:
	var best = 0.0
	for candidate in pot_candidates(p,targets,ignored):
		best = maxf(best,clampf(1.0-float(candidate.difficulty)/4.3,0.0,1.0))
	for hole in pockets:
		if p.distance_to(hole)<POCKET*1.6: best-=0.8
	return best

func plan(legal: Array[int], skills: Array, safety_only: bool = false, must_attack: bool = false) -> Dictionary:
	var cue: Vector2 = balls[0].p
	var best: Dictionary = {}
	var quality = -INF
	if not safety_only:
		var candidates = pot_candidates(cue,legal)
		candidates.sort_custom(func(a,b): return a.difficulty<b.difficulty)
		for c in candidates.slice(0,8):
			var speed = sqrt(2.0*DRAG*(c.distance+(c.path+0.12)/maxf(0.06,pow(c.cut*0.97,2)))+0.12)
			if speed>4.5: continue
			var routine = c.distance<0.95 and c.cut>0.72 and c.path<1.1
			var skill = float(skills[1] if routine else skills[0])
			var accuracy = skill*0.62+float(skills[4])*0.38
			var pot_quality = clampf(1.08-c.difficulty*0.18+(accuracy-12.0)*0.024,0.05,0.99)
			var targets = next_targets(c.i)
			var max_spin = float(skills[5])/20.0
			for effect in [-max_spin,0.0,max_spin]:
				var predicted = predicted_cue(c,speed,effect)
				var position = position_quality(predicted,targets,c.i) if not targets.is_empty() else 0.65
				var score = pot_quality*2.4+position*(0.25+float(skills[1]+skills[2])/45.0)+float(balls[c.i].value)*0.025
				if score>quality:
					quality=score
					best=c.duplicate()
					best["speed"]=speed
					best["spin"]=effect
					best["chance"]=pot_quality
	if not best.is_empty() and (must_attack or best.chance>=0.33+float(skills[8])*0.012):
		var routine = best.distance<0.95 and best.cut>0.72 and best.path<1.1
		var pot_skill = float(skills[1] if routine else skills[0])
		var control = pot_skill*0.56+float(skills[4])*0.34+float(skills[9])*0.10
		if reds()==0: control=control*0.8+float(skills[10])*0.2
		# Error in millimetres at contact, not a large fixed angular error.
		var mm = (0.13+(20.0-control)*0.075)*(0.65 if routine else 1.0+best.difficulty*0.32)
		if abs(cue.x)>L-0.10 or abs(cue.y)>W-0.10: mm+=(20.0-float(skills[6]))*0.05
		var angle_error = mm/1000.0/maxf(0.07,best.distance)
		var spin_error = (20.0-float(skills[2]+skills[3])*0.5)*0.009
		return {"i":best.i,"dir":Vector2(best.aim).rotated(rng.randfn(0,angle_error)),"speed":best.speed*clampf(1.0+rng.randfn(0,0.004+(20.0-float(skills[2]))*0.0008),0.94,1.06),"spin":clampf(best.spin+rng.randfn(0,spin_error),-1.0,1.0),"pot":true}
	# Thin contact safety: send the white away from the scoring end.
	var safe: Dictionary = {}
	var safe_score = -INF
	for i in legal:
		var p: Vector2 = balls[i].p
		var direct = (p-cue).normalized()
		for cut in [-0.86,-0.65,0.65,0.86,0.0]:
			var n = direct.rotated(cut)
			var ghost = p-n*R*2.0
			if not clear_path(cue,ghost,0,i): continue
			var aim = (ghost-cue).normalized()
			var distance = cue.distance_to(ghost)
			var speed = sqrt(2.0*DRAG*(distance+0.7))+0.12
			var candidate = {"ghost":ghost,"out":n,"aim":aim,"cut":aim.dot(n),"distance":distance}
			for effect in [-0.8,0.0]:
				var dest = predicted_cue(candidate,speed,effect)
				var target = -1.30 if p.x>0.0 else 1.30
				var rating = -abs(dest.x-target)-abs(dest.y)*0.15
				for hole in pockets:
					if dest.distance_to(hole)<0.12: rating-=2.0
				if rating>safe_score:
					safe_score=rating
					safe={"i":i,"dir":aim,"speed":speed,"spin":effect,"pot":false}
	if not safe.is_empty():
		safe.dir=Vector2(safe.dir).rotated(rng.randfn(0,0.0003*(21-float(skills[7]))))
		return safe
	# Escape via one cushion, then direct desperation attempt.
	for i in legal:
		var p: Vector2 = balls[i].p
		for side in [-1,1]:
			var reflected = Vector2(p.x,2.0*side*(W-R)-p.y)
			var dir = (reflected-cue).normalized()
			var hit = (side*(W-R)-cue.y)/dir.y if abs(dir.y)>0.001 else -1.0
			if hit>0 and abs((cue+dir*hit).x)<L-R and clear_path(cue,cue+dir*hit,0,i):
				return {"i":i,"dir":dir.rotated(rng.randfn(0,0.001*(21-skills[7]))),"speed":2.7,"spin":0.0,"pot":false}
	return {"i":legal[0],"dir":(Vector2(balls[legal[0]].p)-cue).normalized(),"speed":2.1,"spin":0.0,"pot":false}
