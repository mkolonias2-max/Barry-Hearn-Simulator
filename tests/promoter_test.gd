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
	check(s.data.players.size()>=132,"Real roster and intake")
	check(s.data.prospects.size()>=4 and s.data.prospects.size()<=6,"Intake size")
	check(s.data.cash==1000000,"Fresh opening balance")
	var id=int(s.data.prospects[0])
	check(s.offer(id,3,30000,15).begins_with("Accepted"),"Sign prospect")
	check(s.data.signings==1,"Signing counted")
	check(not s.offer(int(s.data.prospects[1]),3,30000,15).begins_with("Accepted"),"Signing cap")
	check(s.set_training(id,0)=="Block scheduled.","Training scheduled")
	check(s.choose_action(0),"Choose commercial action")
	check(not s.choose_action(1),"One business action")
	var fs=s.fixtures()
	check(not fs.is_empty(),"Live tournament fixtures")
	var f=fs[0]
	check(s.open_match(f),"Open fixture")
	check(not s.advance(),"Cannot advance over active fixture")
	s.complete_match(true,3,0,50)
	check(s.data.event.played.has(f.key),"3D result recorded")
	check(s.resolve_current_round() and s.data.turn==1,"Round can resolve without advancing date")
	check(s.data.event.round==1,"Next round available within same fortnight")
	check(s.advance(),"Advance fortnight")
	check(s.data.turn==2,"Turn advanced once")
	check(s.data.history.size()>0,"Results persist")
	check(s.advance() and s.advance() and s.advance(),"Four-turn block elapsed")
	check(s.data.training.is_empty(),"Training completed")
	s.save_career()
	s.load_slot(2)
	check(s.data.is_empty(),"Separate slot")
	s.load_slot(1)
	check(s.data.turn==5 and s.data.contracts.has(str(id)),"Save restored")
	# Exercise every management screen from an actual saved career.
	var manager=load("res://Manager.tscn").instantiate()
	root.add_child(manager)
	for page in ["Overview","Scouting","Stable","Development","Business","Tour","Rankings","Finance","History"]:
		manager.show_page(page)
	manager.selected_player=id
	manager.show_page("Player")
	manager.show_saves()
	root.remove_child(manager)
	manager.free()
	if failures==0: print("Promoter checks passed")
	quit(0 if failures==0 else 1)
