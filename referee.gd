extends RefCounted

static func full_contact(table,legal:Array[int])->bool:
	var white:Vector2=table.balls[0].p
	for i in legal:
		var p:Vector2=table.balls[i].p
		var d=p-white
		if d.length()<=2.0*table.R+0.0001: return true
		if table.clear_path_ex(white,p-d.normalized()*2.0*table.R,0,i,-1): return true
	return false

static func next_on(table,phase:int)->int:
	return 1 if table.reds()>0 else (2 if phase<=1 else phase)

static func is_miss(wrong:bool,before:bool,after:bool,sequence:int,straight:bool)->bool:
	if not wrong: return false
	if sequence>0 and straight: return true
	return not before and not after

static func response(table,original,phase:int,old_phase:int,offender:Array,incoming:Array,miss:bool,sequence:int,free_ball:bool)->String:
	var legal=table.legal_for_phase(phase)
	var old_legal=original.legal_for_phase(old_phase)
	var cue:Vector2=table.balls[0].p
	var old_cue:Vector2=original.balls[0].p
	var own=table.best_reply(cue,legal,incoming)
	if free_ball:
		var other:Array[int]=[]
		for i in range(1,table.balls.size()):
			if table.balls[i].live and not legal.has(i): other.append(i)
		own=maxf(own,table.best_reply(cue,other,incoming))
	var opponent=table.best_reply(cue,legal,offender)
	var old_opponent=original.best_reply(old_cue,old_legal,offender)
	var cover=table.snooker_quality(cue,legal)
	var old_cover=original.snooker_quality(old_cue,old_legal)
	if own>=0.58: return "take"
	if miss and sequence>=2 and full_contact(original,old_legal): return "restore"
	var take_value=own*1.6-cover*0.42
	var again_value=0.25-opponent*1.6+cover*0.50
	var restore_value=0.23-old_opponent*1.6+old_cover*0.55
	if miss and restore_value>maxf(take_value,again_value)+0.04: return "restore"
	if again_value>take_value+0.03: return "again"
	return "take"

static func choose_free_ball(table,phase:int,skills:Array)->int:
	var legal=table.legal_for_phase(phase)
	var best=-1
	var quality=table.best_reply(table.balls[0].p,legal,skills)
	for i in range(1,table.balls.size()):
		if not table.balls[i].live or legal.has(i): continue
		var candidate:Array[int]=[i]
		var value=table.best_reply(table.balls[0].p,candidate,skills)
		if value>quality+0.025:
			best=i
			quality=value
	return best

static func place_in_d(table,phase:int,skills:Array)->bool:
	var legal=table.legal_for_phase(phase)
	var best=Vector2(-1.25,0.19)
	var best_score=-INF
	var accessible=false
	for x in [-1.05,-1.12,-1.20,-1.27,-1.33]:
		for y in [-0.28,-0.21,-0.14,-0.07,0.0,0.07,0.14,0.21,0.28]:
			var p=Vector2(x,y)
			if p.distance_to(Vector2(-1.05,0))>0.292 or not table.free_position(p,0): continue
			var cover=table.snooker_quality(p,legal)
			if cover<1.0: accessible=true
			var score=table.best_reply(p,legal,skills)+(1.0 if cover<1.0 else 0.0)
			if score>best_score:
				best_score=score
				best=p
	table.balls[0].p=best
	table.balls[0].v=Vector2.ZERO
	table.balls[0].live=true
	return not accessible
