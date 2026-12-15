extends RefCounted

# Match data is the only content shared with the separate Unity process.
# Slot, draw, players and token must all still match before committing a result.
const MAP={"attempts":"pot_attempts","pots":"pot_success","safeties":"safety_success","escapes":"escape_success","highest":"highest_break","wins":"matches_won","losses":"matches_lost"}
const EXPECTED=[0,2,3,4,5,6,7,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1]
var model
var promoter:bool
var watching:bool
var packet:Dictionary
var consumed=false
var home:String
var slot:int

func numbers(source:Dictionary,reverse:bool=false)->Dictionary:
	var out:Dictionary=source.duplicate(true)
	if promoter:
		for key in MAP:
			var before=key if reverse else MAP[key]
			var after=MAP[key] if reverse else key
			if out.has(before): out[after]=out[before]
			out.erase(before)
	return out

func identify()->Dictionary:
	var e:Dictionary
	var ids:Array
	var best:int
	if promoter:
		if not model.can_play() or model.data.event.is_empty(): return {}
		e=model.data.event
		ids=[int(model.data.fixture.a),int(model.data.fixture.b)]
		best=model.best_of()
	elif watching:
		var r:Dictionary=model.watch_request
		if r.is_empty() or not model.can_watch_pair(int(r.a),int(r.b)): return {}
		e=model.tournament_view()
		ids=[int(r.a),int(r.b)]
		best=int(r.best_of)
	else:
		if not model.can_play() or model.opponent_id()<0: return {}
		e=model.data.event
		ids=[0,model.opponent_id()]
		best=model.best_of()
	var r=int(e.round)
	var event=str(e.info.name)
	var key="%d|%d|%s|%d|%d|%d|%d" % [int(model.slot),int(model.data.turn),event,r,ids[0],ids[1],best]
	return {"key":key,"title":event,"round":str(model.ROUND_NAMES[clampi(r,0,6)]),"target":int((best+1)/2),"a":ids[0],"b":ids[1],"info":e.info}

func prepare(state,is_promoter:bool,watch:bool)->Dictionary:
	model=state
	promoter=is_promoter
	watching=watch
	home="res://Manager.tscn" if promoter else "res://Career.tscn"
	slot=model.slot
	var meta=identify()
	if meta.is_empty(): return {}
	var open:Dictionary={} if watch else model.data.get("unity_open",{})
	var ticket=Crypto.new().generate_random_bytes(16).hex_encode()
	if str(open.get("key",""))==meta.key and str(open.get("ticket","")).length()==32: ticket=str(open.ticket)
	var people=[]
	for id in [meta.a,meta.b]:
		var form=model.match_skills(id) if promoter else model.effective_skills(id)
		var history=[]
		for scope in range(1,4):
			history.append(numbers(model.stats_for(id,scope) if promoter else model.shot_stats_for(id,scope,meta.info)))
		people.append({"id":id,"name":str(model.player(id).name),"skills":form,"history":history})
	var plans=[]
	var selected=0
	if not promoter and not watching:
		var person=model.player(0)
		selected=int(person.plan)
		for index in range(model.PLANS.size()):
			person.plan=index
			plans.append({"name":model.PLANS[index],"skills":model.effective_skills(0)})
		person.plan=selected
	packet={"key":meta.key,"ticket":ticket,"target":meta.target,"watch":watch,"promoter":promoter,"title":meta.title,
		"round":meta.round,"timed":meta.title=="Shoot Out","players":people,"plans":plans,"plan":selected,"seed":maxi(1,int(ticket.left(7).hex_to_int()))}
	if not watch:
		var saved:Dictionary=model.data.get("match_snapshot",{})
		if saved.get("balls",[]).size()==22:
			var prior=saved.duplicate(true)
			prior["ticket"]=ticket
			prior["key"]=meta.key
			prior["plan"]=selected
			prior["seed"]=int(saved.get("seed",packet.seed))
			var stats:Array=saved.get("statistics",[{},{}]) if promoter else [saved.get("metrics",{}).get("0",{}),saved.get("metrics",{}).get("1",{})]
			prior["stats"]=[numbers(stats[0]),numbers(stats[1])]
			packet["resume"]=prior
		model.data["unity_open"]={"key":meta.key,"ticket":ticket}
		model.save_career()
	return packet

func valid(p:Dictionary)->bool:
	if consumed or model.slot!=slot or packet.is_empty(): return false
	if str(p.get("ticket",""))!=packet.ticket or str(p.get("key",""))!=packet.key: return false
	if not watching and str(model.data.get("unity_open",{}).get("ticket",""))!=packet.ticket: return false
	if identify().get("key","")!=packet.key: return false
	if int(p.get("serial",0))<1 or int(p.get("serial",0))<int(packet.get("resume",{}).get("serial",0)): return false
	if int(p.get("active",-1)) not in [0,1] or int(p.get("phase",-1)) not in range(8): return false
	for k in ["scores","frames","stats","high_break"]:
		if not p.get(k) is Array or p[k].size()!=2: return false
	for i in range(2):
		if not p.stats[i] is Dictionary or int(p.frames[i])<0 or int(p.frames[i])>packet.target: return false
		if int(p.scores[i])<0 or int(p.high_break[i])<0 or int(p.high_break[i])>155: return false
		for n in p.stats[i].values():
			if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or n<0 or n>10000000: return false
		if int(p.frames[i])<int(packet.get("resume",{}).get("frames",[0,0])[i]): return false
	var win0=int(p.frames[0])==packet.target
	var win1=int(p.frames[1])==packet.target
	if (win0 and win1) or bool(p.get("finished",false))!=(win0 or win1): return false
	if not p.get("balls") is Array or p.balls.size()!=22: return false
	for i in range(22):
		var b=p.balls[i]
		if not b is Dictionary or int(b.get("value",-1))!=EXPECTED[i] or not b.has("live"): return false
		if not absf(float(b.get("x",5)))<1.90 or not absf(float(b.get("y",5)))<1.0: return false
	if not p.balls[0].live and not win0 and not win1 and not p.get("between_frames",false): return false
	return true

func accept(p:Dictionary)->bool:
	if not valid(p): return false
	consumed=true
	var af=int(p.frames[0])
	var bf=int(p.frames[1])
	var lines=[numbers(p.stats[0],true),numbers(p.stats[1],true)]
	if not watching:
		model.data.erase("unity_open")
		if not promoter: model.player(0).plan=clampi(int(p.get("plan",0)),0,model.PLANS.size()-1)
	if p.get("finished",false):
		if promoter:
			model.complete_match(af>bf,af,bf,int(p.high_break[0]),lines)
		else:
			var details={str(packet.players[0].id):lines[0],str(packet.players[1].id):lines[1],"instant_result":bool(p.get("instant",false))}
			if watching: model.save_watch_result(af,bf,details)
			else: model.complete_match(af>bf,af,bf,int(p.high_break[0]),details)
	elif watching:
		model.watch_request={}
	else:
		var snapshot=p.duplicate(true)
		snapshot["messages"]=[str(p.get("message",""))]
		snapshot["rng_state"]=str(int(p.get("seed",1)))
		snapshot["nominated"]=maxi(1,int(p.phase))
		snapshot["miss_warning"]=int(p.get("miss_sequence",0))>=2
		if promoter: snapshot["statistics"]=lines
		else: snapshot["metrics"]={"0":lines[0],"1":lines[1]}
		model.data["match_snapshot"]=snapshot
		model.match_requested=false
		model.save_career()
	return true

func launch(node,state,is_promoter:bool,watch:bool)->bool:
	var bridge=Engine.get_singleton("TableBridge")
	if not bridge or prepare(state,is_promoter,watch).is_empty(): return false
	var ticket:String=packet.ticket
	var raw:String=bridge.saved(ticket)
	if not raw.is_empty():
		var interrupted=JSON.parse_string(raw)
		if interrupted is Dictionary and valid(interrupted):
			if interrupted.get("finished",false):
				if accept(interrupted):
					bridge.retire(ticket)
					return true
			else: packet["resume"]=interrupted
	if not bridge.launch(ticket,JSON.stringify(packet)): return false
	var reply="waiting"
	while reply=="waiting":
		await node.get_tree().create_timer(0.13).timeout
		reply=bridge.status(ticket)
	raw=bridge.saved(ticket)
	if not raw.is_empty():
		var update=JSON.parse_string(raw)
		if update is Dictionary and accept(update):
			bridge.retire(ticket)
			if reply=="classic" and not watching and not update.finished:
				node.previous_snapshot=model.data.match_snapshot.duplicate(true)
				model.match_requested=true
				return false
			return true
	if reply=="interrupted": return true
	if not watching:
		model.data.erase("unity_open")
		model.save_career()
	return false
