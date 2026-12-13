extends RefCounted

# Pure planar physics; rendering never changes results.
const L = 1.785
const W = 0.89
const R = 0.02625
const DT = 1.0 / 240.0
const POCKET = 0.058
const DRAG = 0.49
const SPIN_TRANSFER = 0.74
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
			if a.v==Vector2.ZERO and b.v==Vector2.ZERO: continue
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
				a.v += n*rel*spin*SPIN_TRANSFER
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
	var v = (aim-n*candidate.cut*0.97+n*candidate.cut*effect*SPIN_TRANSFER)*impact
	var p: Vector2 = candidate.ghost+v*v.length()/(2.0*DRAG)
	for k in range(4):
		if abs(p.x)>L-R: p.x=sign(p.x)*(2.0*(L-R)-abs(p.x))
		if abs(p.y)>W-R: p.y=sign(p.y)*(2.0*(W-R)-abs(p.y))
	return p.clamp(Vector2(-L+R,-W+R),Vector2(L-R,W-R))

func legal_for_phase(phase:int)->Array[int]:
	var result:Array[int]=[]
	for j in range(1,balls.size()):
		if balls[j].live and (int(balls[j].value)==phase or (phase==0 and int(balls[j].value)>1)): result.append(j)
	return result

func next_phase(phase:int)->int:
	if phase==1: return 0
	if phase==0: return 1 if reds()>0 else 2
	return phase+1

func next_targets(i:int,phase:int=-1)->Array[int]:
	if phase<0: phase=1 if int(balls[i].value)==1 else (0 if reds()>0 else int(balls[i].value))
	var after=next_phase(phase)
	return legal_for_phase(after)

# Follow-through and pace are selected together. Favor a good angle on a high
# value colour, not merely a nearby ball that happens to be visible.
func continuation_quality(cue:Vector2,targets:Array[int],skills:Array,ignored:int=-1)->float:
	var best=0.0
	for c in pot_candidates(cue,targets,ignored):
		var chance=pot_probability(c,skills,cue)
		var value=int(balls[int(c.i)].value)
		var score=chance*(0.78+float(value)*0.032)
		best=maxf(best,score)
	return best

func predicted_position(c:Dictionary,speed:float,effect:float,phase:int,skills:Array)->float:
	var dest=predicted_cue(c,speed,effect)
	for hole in pockets:
		if dest.distance_to(hole)<POCKET*1.35: return -0.75
	var i=int(c.i)
	var old:Vector2=balls[i].p
	var was_live=bool(balls[i].live)
	balls[i].live=false
	if phase==0:
		# A colour played after a red returns to its spot before the next shot.
		balls[i].p=SPOTS.get(int(balls[i].value),old)
		balls[i].live=true
	var targets=legal_for_phase(next_phase(phase))
	var q=continuation_quality(dest,targets,skills) if not targets.is_empty() else 0.85
	balls[i].p=old
	balls[i].live=was_live
	return q

func position_quality(p:Vector2,targets:Array[int],ignored:int)->float:
	var best=0.0
	for candidate in pot_candidates(p,targets,ignored):
		best=maxf(best,clampf(1.0-float(candidate.difficulty)/4.3,0.0,1.0))
	return best

# Contact tolerance shrinks for long, thin shots; angle error grows with cue travel.
func pot_probability(c:Dictionary,skills:Array,cue:Vector2)->float:
	var routine=float(c.distance)<0.95 and float(c.cut)>0.72 and float(c.path)<1.1
	var skill=float(skills[1] if routine else skills[0])
	var ability=(skill*0.60+float(skills[4])*0.40)/20.0
	var difficulty=float(c.distance)*0.24+float(c.path)*0.23+pow(1.0-float(c.cut),1.25)*1.52
	var rail=0.16 if abs(cue.x)>L-0.10 or abs(cue.y)>W-0.10 else 0.0
	return clampf(1.06+ability*0.23-difficulty-rail,0.015,0.985)

func best_reply(cue:Vector2,legal:Array[int],skills:Array)->float:
	var best=0.0
	for c in pot_candidates(cue,legal):
		best=maxf(best,pot_probability(c,skills,cue))
	return best

func predict_object(c:Dictionary,speed:float)->Vector2:
	var impact=sqrt(maxf(0.0,speed*speed-2.0*DRAG*float(c.distance)))
	var v=Vector2(c.out)*impact*float(c.cut)*0.97
	var p:Vector2=balls[int(c.i)].p+v*v.length()/(2.0*DRAG)
	for k in range(4):
		if abs(p.x)>L-R: p.x=sign(p.x)*(2.0*(L-R)-abs(p.x))
		if abs(p.y)>W-R: p.y=sign(p.y)*(2.0*(W-R)-abs(p.y))
	return p.clamp(Vector2(-L+R,-W+R),Vector2(L-R,W-R))

func plan_safety(legal:Array[int],skills:Array,seek_snooker:bool=false,reply_legal:Array[int]=[])->Dictionary:
	var cue:Vector2=balls[0].p
	var candidates:Array=[]
	var targets=reply_legal if not reply_legal.is_empty() else legal
	for i in legal:
		var p:Vector2=balls[i].p
		var direct=(p-cue).normalized()
		for cut in [-1.25,-1.05,-0.8,-0.5,0.0,0.5,0.8,1.05,1.25]:
			var n=direct.rotated(cut)
			var ghost=p-n*R*2.0
			if abs(ghost.x)>L-R or abs(ghost.y)>W-R or not clear_path(cue,ghost,0,i): continue
			var aim=(ghost-cue).normalized()
			var distance=cue.distance_to(ghost)
			for energy in [0.08,0.18,0.35,0.65,1.0,2.1,3.8]:
				var speed=sqrt(2.0*DRAG*(distance+energy))+0.04
				var c={"i":i,"ghost":ghost,"out":n,"aim":aim,"cut":aim.dot(n),"distance":distance}
				if float(c.cut)<0.10: continue
				for effect in [-0.9,0.0,0.9]:
					var dest=predicted_cue(c,speed,effect)
					var obj=predict_object(c,speed)
					var rating=dest.distance_to(obj)*0.52
					if p.x>0.0: rating+=(-dest.x)*0.45
					else: rating+=dest.x*0.32
					for hole in pockets:
						if dest.distance_to(hole)<0.13: rating-=3.0
						if obj.distance_to(hole)<0.10: rating-=1.5
					if abs(dest.x)>L-0.14 or abs(dest.y)>W-0.14: rating+=0.18
					if seek_snooker:
						var previous:Vector2=balls[i].p
						balls[i].p=obj
						rating+=snooker_quality(dest,targets)*4.0
						balls[i].p=previous
					candidates.append({"i":i,"dir":aim,"speed":speed,"spin":effect,"pot":false,"dest":dest,"obj":obj,"rating":rating})
	candidates.sort_custom(func(a,b): return a.rating>b.rating)
	if seek_snooker:
		return verified_snooker_safety(candidates,legal,targets,skills)
	var best:Dictionary={}
	var best_value=-INF
	for c in candidates.slice(0,14):
		var i=int(c.i)
		var old:Vector2=balls[i].p
		balls[i].p=c.obj
		var reply=best_reply(c.dest,targets,skills)
		var snooker=snooker_quality(c.dest,targets) if seek_snooker else 0.0
		balls[i].p=old
		var value=float(c.rating)*0.20-reply*1.35+snooker*2.0
		if value>best_value:
			best_value=value
			best=c.duplicate()
			best["reply"]=reply
	if not best.is_empty():
		best["utility"]=best_value
		return best
	return {}

# A ball on is fully accessible only when both extreme edges are unobstructed.
# Use tangent rays for the cue ball's center, with the combined ball radius.
func snooker_quality(cue:Vector2,legal:Array[int])->float:
	var covered_balls=0
	var total=0
	var blocked_edges=0
	var nearest_cover=INF
	for i in legal:
		if i<1 or i>=balls.size() or not balls[i].live: continue
		var p:Vector2=balls[i].p
		var delta=p-cue
		var distance=delta.length()
		if distance<=R*2.0: return 0.0
		total+=1
		var angle=asin(clampf(R*2.0/distance,0.0,1.0))
		var tangent_length=sqrt(maxf(0.0,distance*distance-4.0*R*R))
		var ball_blocked=false
		for side in [-1.0,1.0]:
			var direction=delta.normalized().rotated(angle*side)
			var blocked=false
			for j in range(1,balls.size()):
				if j==i or legal.has(j) or not balls[j].live: continue
				var offset=Vector2(balls[j].p)-cue
				var along=offset.dot(direction)
				if along<=0.0 or along>=tangent_length: continue
				if (offset-direction*along).length()<2.0*R:
					blocked=true
					nearest_cover=minf(nearest_cover,offset.length())
			if blocked:
				ball_blocked=true
				blocked_edges+=1
		if ball_blocked: covered_balls+=1
	if total==0: return 0.0
	if covered_balls==total: return 1.0+clampf(0.15-nearest_cover,0.0,0.1)
	return float(covered_balls)/total*0.60+float(blocked_edges)/(2.0*total)*0.25

func points_remaining(phase:int)->int:
	if phase==0: return reds()*8+34
	if phase==1: return reds()*8+27
	var points=0
	for b in balls:
		if b.live and int(b.value)>=phase: points+=int(b.value)
	return points

func snookers_required(deficit:int,phase:int)->int:
	# Minimum conventional foul count, using the value of the ball on (at least four).
	return ceili(float(maxi(0,deficit-points_remaining(phase)))/float(maxi(4,phase)))

# Test the real ball trajectories, not just estimated stopping positions.
# A deliberate snooker attempt must preserve the object balls whenever possible.
func preview_safety(c:Dictionary,legal:Array[int],targets:Array[int])->Dictionary:
	var trial=get_script().new()
	trial.balls=balls.duplicate(true)
	trial.strike(c.dir,float(c.speed),float(c.spin))
	for tick in range(3600):
		if not trial.moving: break
		trial.step()
	var legal_contact=legal.has(trial.first_hit) and not trial.moving
	var no_pot=trial.sunk.is_empty()
	var cover=trial.snooker_quality(trial.balls[0].p,targets) if trial.balls[0].live else 0.0
	var distance=0.0
	if legal_contact: distance=trial.balls[0].p.distance_to(trial.balls[trial.first_hit].p)
	return {"legal":legal_contact,"no_pot":no_pot,"cover":cover,"distance":distance,"sunk_count":trial.sunk.size()}

func verified_snooker_safety(candidates:Array,legal:Array[int],targets:Array[int],skills:Array)->Dictionary:
	# Include gentle containing shots, even if the rough ranking prefers distance.
	var shortlist:Array=candidates.slice(0,12)
	var gentle=candidates.duplicate()
	gentle.sort_custom(func(a,b): return float(a.speed)<float(b.speed))
	for c in gentle.slice(0,10):
		if not shortlist.has(c): shortlist.append(c)
	var best:Dictionary={}
	var fallback:Dictionary={}
	var best_value=-INF
	var fallback_value=-INF
	for candidate in shortlist:
		var c:Dictionary=candidate.duplicate()
		# Apply the player's cueing error before previewing; do not perturb again.
		c.dir=Vector2(c.dir).rotated(rng.randfn(0,0.00014*(21-float(skills[7]))))
		var result=preview_safety(c,legal,targets)
		var value=float(result.cover)*5.0+float(result.distance)*0.12
		if result.legal and result.no_pot and value>best_value:
			best=c
			best_value=value
		var fallback_score=value+(4.0 if result.legal else 0.0)-float(result.sunk_count)*6.0
		if fallback_score>fallback_value:
			fallback=c
			fallback_value=fallback_score
	if not best.is_empty():
		best["verified_no_pot"]=true
		best["utility"]=best_value
		return best
	# A snookered striker may need an escape; never convert that into a pot attempt.
	return fallback

# Run the actual physics for a small, ranked shortlist of nominal scoring shots.
# Planning sees no random execution error: the selected shot is struck only once
# with the player's skill-dependent error. No rerolls or artificial points.
# Identify clustered reds, rather than disturbing balls that are already open.
func packed_reds()->Array[int]:
	var result:Array[int]=[]
	var reds_on=legal_for_phase(1)
	for i in reds_on:
		for j in reds_on:
			if i!=j and Vector2(balls[i].p).distance_to(balls[j].p)<R*2.7:
				result.append(i)
				break
	return result

func open_red_count()->int:
	var count=0
	for i in legal_for_phase(1):
		var p:Vector2=balls[i].p
		for hole in pockets:
			if clear_path_ex(p,hole,0,i,-1):
				count+=1
				break
	return count

func available_red_count(cue:Vector2,skills:Array)->int:
	var ids:Dictionary={}
	for c in pot_candidates(cue,legal_for_phase(1)):
		if pot_probability(c,skills,cue)>=0.46: ids[int(c.i)]=true
	return ids.size()

# Predict the cue ball's post-impact path, including cushion rebounds.
# Only the subsequent full physics preview decides whether a split works.
func split_route(c:Dictionary,speed:float,effect:float,packed:Array[int])->float:
	var n:Vector2=c.out
	var aim:Vector2=c.aim
	var impact=sqrt(maxf(0.0,speed*speed-2.0*DRAG*float(c.distance)))
	var v=(aim-n*float(c.cut)*0.97+n*float(c.cut)*effect*SPIN_TRANSFER)*impact
	var p:Vector2=c.ghost
	for k in range(3):
		var magnitude=v.length()
		if magnitude<0.08: break
		var dir=v/magnitude
		var travel=magnitude*magnitude/(2.0*DRAG)
		var tx=INF
		var ty=INF
		if absf(dir.x)>0.0001: tx=(signf(dir.x)*(L-R)-p.x)/dir.x
		if absf(dir.y)>0.0001: ty=(signf(dir.y)*(W-R)-p.y)/dir.y
		var segment=minf(travel,minf(tx,ty))
		if segment<=0.00001: break
		var first=INF
		for id in packed:
			var offset=Vector2(balls[id].p)-p
			var along=offset.dot(dir)
			var lateral=(offset-dir*along).length()
			if along>0.0 and along<segment+R*2.0 and lateral<R*2.0:
				var entry=maxf(0.0,along-sqrt(maxf(0.0,4.0*R*R-lateral*lateral)))
				first=minf(first,entry)
		if first<=segment:
			var collision_speed=sqrt(maxf(0.0,magnitude*magnitude-2.0*DRAG*first))
			return clampf(collision_speed/1.1,0.0,1.4)
		if segment>=travel-0.00001: break
		p+=dir*segment
		v=dir*sqrt(maxf(0.0,magnitude*magnitude-2.0*DRAG*segment))
		if tx<=ty: v.x*=-0.78
		else: v.y*=-0.78
		p=p.clamp(Vector2(-L+R+0.0001,-W+R+0.0001),Vector2(L-R-0.0001,W-R-0.0001))
	return 0.0

func preview_attack(c:Dictionary,phase:int,skills:Array,packed:Array[int]=[],open_before:int=0)->Dictionary:
	var trial=get_script().new()
	trial.balls=balls.duplicate(true)
	trial.strike(c.aim,float(c.speed),float(c.spin))
	for tick in range(2400):
		if not trial.moving: break
		trial.step()
	var i=int(c.i)
	var on=int(balls[i].value)
	if trial.moving or trial.first_hit<0 or int(trial.balls[trial.first_hit].value)!=on or not trial.sunk.has(i): return {"ok":false}
	for j in trial.sunk:
		if int(trial.balls[j].value)!=on: return {"ok":false}
		if phase==0: trial.respot(j)
	var after=trial.next_phase(phase)
	var targets=trial.legal_for_phase(after)
	var q=trial.continuation_quality(trial.balls[0].p,targets,skills) if not targets.is_empty() else 0.85
	# Penalise cue ball on a cushion: bridge and cueing options become restricted.
	var white:Vector2=trial.balls[0].p
	if abs(white.x)>L-0.085 or abs(white.y)>W-0.085: q*=0.83
	var opened=0
	var moved=0
	var available=0
	if not packed.is_empty() and phase==0:
		opened=trial.open_red_count()-open_before
		for id in packed:
			if trial.balls[id].live and Vector2(trial.balls[id].p).distance_to(balls[id].p)>R*1.6: moved+=1
		available=trial.available_red_count(white,skills)
	return {"ok":true,"position":q,"opened":opened,"moved":moved,"available":available}

func select_attack(legal:Array[int],skills:Array,phase:int,in_break:bool)->Dictionary:
	var cue:Vector2=balls[0].p
	var candidates=pot_candidates(cue,legal)
	var options:Array=[]
	var split_options:Array=[]
	var packed:Array[int]=[]
	if phase==0: packed=packed_reds()
	var open_before=open_red_count() if not packed.is_empty() else 0
	var need=clampf((6.0-float(open_before))/5.0,0.0,1.0) if packed.size()>=2 else 0.0
	# A nearly intact pack merits development even if some outside reds have pocket routes.
	if packed.size()>=6: need=maxf(need,0.45)
	var positional=0.75+float(skills[1]+skills[2])/40.0
	for c in candidates:
		var chance=pot_probability(c,skills,cue)
		if chance<0.24: continue
		# Filter clearly speculative long shots, but do not discard good starters.
		var minimum=sqrt(2.0*DRAG*(float(c.distance)+(float(c.path)+0.045)/maxf(0.06,pow(float(c.cut)*0.97,2)))+0.07)
		if minimum>4.5: continue
		var max_spin=float(skills[5])/20.0
		var factors=[1.0,1.16,1.38,1.65,1.95,2.25,2.65] if need>0.0 else [1.0,1.16,1.38,1.65]
		for factor in factors:
			var speed=minf(4.5,minimum*factor)
			for effect in [-max_spin,-max_spin*0.5,0.0,max_spin*0.5,max_spin]:
				var position=predicted_position(c,speed,effect,phase,skills)
				var value=int(balls[int(c.i)].value)
				var rating=chance*(1.9+position*positional+float(value)*0.065)-0.07*(factor-1.0)
				var option:Dictionary=c.duplicate()
				option["speed"]=speed
				option["spin"]=effect
				option["chance"]=chance
				option["rating"]=rating
				options.append(option)
				if need>0.0:
					var contact=split_route(c,speed,effect,packed)
					if contact>0.12:
						var split=option.duplicate()
						split["split_rating"]=chance*(1.0+contact*need*1.6)+maxf(0.0,position)*0.4
						split_options.append(split)
	options.sort_custom(func(a,b): return float(a.rating)>float(b.rating))
	# Keep variety: don't let twenty variants of one pot crowd out every other ball.
	var shortlist:Array=[]
	var counts:Dictionary={}
	for option in options:
		var key=str(option.i)
		if int(counts.get(key,0))>=4: continue
		shortlist.append(option)
		counts[key]=int(counts.get(key,0))+1
		if shortlist.size()>=10: break
	# Reserve a separate shortlist so ordinary pots cannot crowd out split shots.
	split_options.sort_custom(func(a,b): return float(a.split_rating)>float(b.split_rating))
	var split_counts:Dictionary={}
	var added=0
	for option in split_options:
		var key=str(option.i)
		if int(split_counts.get(key,0))>=4: continue
		var duplicate=false
		for existing in shortlist:
			if int(existing.i)==int(option.i) and Vector2(existing.aim).is_equal_approx(Vector2(option.aim)) and is_equal_approx(float(existing.speed),float(option.speed)) and is_equal_approx(float(existing.spin),float(option.spin)):
				duplicate=true
				break
		if duplicate: continue
		shortlist.append(option)
		split_counts[key]=int(split_counts.get(key,0))+1
		added+=1
		if added>=10: break
	var best:Dictionary={}
	var quality=-INF
	for c in shortlist:
		var result=preview_attack(c,phase,skills,packed,open_before)
		if not result.ok: continue
		var chance=float(c.chance)
		var points=int(balls[int(c.i)].value)
		var position=float(result.position)
		var score=chance*(1.65+position*(positional+0.85)+points*0.075)
		# Mid-break a route to the next ball is especially important.
		if in_break: score+=position*0.25
		if need>0.0:
			var insurance=float(result.available)
			var development=maxf(0.0,float(result.opened))*0.30+minf(4.0,float(result.moved))*0.08
			var retain=clampf(position/0.55,0.0,1.0) if insurance>0 else 0.0
			score+=chance*need*retain*development*(0.6+float(skills[1])/20.0)
			score+=minf(3.0,insurance)*0.10*need
			if insurance==0: score-=0.5*need
		if score>quality:
			quality=score
			best=c.duplicate()
			best["position"]=position
			best["utility"]=score
			best["develops_pack"]=int(result.moved)>0 and int(result.available)>0
		if need==0.0 and chance>0.88 and position>0.88: break
	return best

func plan(legal:Array[int],skills:Array,safety_only:bool=false,must_attack:bool=false,seek_snooker:bool=false,reply_legal:Array[int]=[],phase:int=-1,in_break:bool=false)->Dictionary:
	var cue:Vector2=balls[0].p
	if phase<0: phase=1 if int(balls[legal[0]].value)==1 else (0 if reds()>0 else int(balls[legal[0]].value))
	var best:Dictionary={}
	if not safety_only and not seek_snooker:
		best=select_attack(legal,skills,phase,in_break)
	var safety:Dictionary={}
	var threshold=0.28+float(skills[8])/20.0*0.08
	if must_attack or in_break: threshold=0.24
	var attack_clear=not best.is_empty() and float(best.chance)>=threshold
	if not attack_clear:
		safety=plan_safety(legal,skills,seek_snooker,reply_legal)
	if attack_clear:
		var routine=float(best.distance)<0.95 and float(best.cut)>0.72 and float(best.path)<1.1
		var control=float(skills[1] if routine else skills[0])*0.56+float(skills[4])*0.34+float(skills[9])*0.10
		if reds()==0: control=control*0.8+float(skills[10])*0.2
		var distance=float(best.distance)
		var cut=float(best.cut)
		var path=float(best.path)
		var mm=(0.12+(20.0-control)*0.07)*(0.62 if routine else 1.0+distance*0.8+path*0.8+(1.0-cut)*4.0)
		if abs(cue.x)>L-0.10 or abs(cue.y)>W-0.10: mm+=(20.0-float(skills[6]))*0.08
		var angle=rng.randfn(0,mm/1000.0/maxf(0.07,distance))
		if not routine and rng.randf()>float(best.chance):
			angle+=(1.0 if rng.randf()<0.5 else -1.0)*(0.003+0.005*rng.randf())/maxf(0.15,distance)
		var spin_error=(20.0-float(skills[2]+skills[3])*0.5)*0.009
		return {"i":best.i,"dir":Vector2(best.aim).rotated(angle),"speed":best.speed*clampf(1.0+rng.randfn(0,0.003+(20.0-float(skills[2]))*0.0007),0.94,1.06),"spin":clampf(best.spin+rng.randfn(0,spin_error),-1.0,1.0),"pot":true,"develops_pack":bool(best.get("develops_pack",false))}
	if not safety.is_empty():
		if not seek_snooker: safety.dir=Vector2(safety.dir).rotated(rng.randfn(0,0.00014*(21-float(skills[7]))))
		return safety
	# Escape off one cushion: validate both legs, account for cushion loss.
	for i in legal:
		var p:Vector2=balls[i].p
		for side in [-1,1]:
			var reflected=Vector2(p.x,2.0*side*(W-R)-p.y)
			var dir=(reflected-cue).normalized()
			var hit=(side*(W-R)-cue.y)/dir.y if abs(dir.y)>0.001 else -1.0
			var rebound=cue+dir*hit
			if hit>0 and abs(rebound.x)<L-R and clear_path(cue,rebound,0,i) and clear_path(rebound,p,0,i):
				return {"i":i,"dir":dir.rotated(rng.randfn(0,0.0008*(21-float(skills[7])))),"speed":minf(4.0,sqrt(2.0*DRAG*(hit+rebound.distance_to(p)/0.61+0.5))),"spin":0.0,"pot":false}
	return {"i":legal[0],"dir":(Vector2(balls[legal[0]].p)-cue).normalized(),"speed":2.1,"spin":0.0,"pot":false}
