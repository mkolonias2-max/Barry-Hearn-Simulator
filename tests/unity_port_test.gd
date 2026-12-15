extends SceneTree
var errors=0
const Portal=preload("res://table_port.gd")
func check(v:bool,msg:String):
	if not v:
		printerr("FAIL ",msg)
		errors+=1

func _initialize():
	call_deferred("run")

func run():
	var promoter=root.has_node("Promoter")
	var state=root.get_node("Promoter" if promoter else "CareerState")
	state.rng.seed=1219
	if promoter:
		state.new_career("Test")
		state.prepare_event()
		assert(state.open_match(state.fixtures()[0]))
	else:
		state.create_player("Tour test",[60,65,70,75,80,85,90,95,100,30,35])
		assert(state.enter_event())
	var link=Portal.new()
	var packet=link.prepare(state,promoter,false)
	assert(packet.players.size()==2 and packet.target>0)
	var args=OS.get_cmdline_user_args()
	if args.size()==1:
		var file=FileAccess.open(args[0],FileAccess.WRITE)
		file.store_string(JSON.stringify(packet))
		file.close()
		print("Exported test fixture")
		quit()
		return
	var table=preload("res://table_sim.gd").new()
	table.rack()
	var rows=[]
	for b in table.balls: rows.append({"live":true,"value":b.value,"x":b.p.x,"y":b.p.y})
	var result={"key":packet.key,"ticket":packet.ticket,"serial":1,"active":1,"phase":1,"high_break":[12,0],"scores":[12,0],"frames":[0,0],"balls":rows,"stats":[{"shots":3,"attempts":2,"pots":1,"highest":12},{}],"shot_count":3,"between_frames":false,"current_break":0}
	var stale=result.duplicate(true)
	stale.ticket="wrong"
	check(not link.accept(stale),"reject a stale return")
	check(link.accept(result),"save and leave")
	check(not link.accept(result),"duplicate checkpoint")
	var second=Portal.new()
	var active=second.prepare(state,promoter,false)
	check(active.resume.stats[0].pots==1,"stats preserved")
	if args.size()==2:
		var original=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
		result=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
		check(original.ticket==result.ticket and original.key==result.key and original.key==active.key,"C# fixture binding")
		result.ticket=active.ticket
	else:
		result["ticket"]=active.ticket
		result["frames"]=[active.target,0]
		result["finished"]=true
	check(second.accept(result),"complete fixture")
	check(not second.accept(result),"reject duplicate result")
	if promoter: check(not state.can_play() and not state.data.event.played.is_empty(),"fixture settled")
	else: check(state.data.history.size()==1,"history settled")
	if not promoter:
		var e=state.tournament_view()
		if not e.is_empty():
			for j in range(0,e.draw.size(),2):
				var a=int(e.draw[j])
				var b=int(e.draw[j+1])
				if not state.request_watch(a,b): continue
				var spec=Portal.new()
				var w=spec.prepare(state,false,true)
				result.ticket=w.ticket
				result.key=w.key
				result.frames=[0,w.target]
				check(spec.accept(result) and not state.can_watch_pair(a,b),"spectator result")
				break
	print("Unity competition bridge checked with ",errors," errors")
	quit(1 if errors>0 else 0)
