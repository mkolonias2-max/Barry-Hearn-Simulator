extends Node

const Roster=preload("res://real_roster.gd")
const SKILLS=["Long Potting","Break-Building Efficiency","Cue Ball Control","Positional Recovery","Cue Action","Cue Ball Effects Strength","Rest Play / Bridging","Defense & Escape","Shot Selection","Tempo Control","Endgame (Colours)"]
const ROUND_NAMES=["Last 128","Last 64","Last 32","Last 16","Quarter-final","Semi-final","Final"]
const INTAKE_SIZE=6
# Private academy personality rolls: never displayed as guaranteed scouting information.
const ACADEMY_TRAITS=["dedicated","natural","late_bloomer","balanced","balanced","inconsistent","complacent","pressure_prone"]
const PRIZE_SHARES=[0.036,0.06,0.10,0.16,0.25,0.40,0.60,1.0]
const CALENDAR = [
	{"name":"Championship League (Ranking)","start":1,"duration":2,"kind":"Ranking","field":128,"entry":"open","prize":33000,"formats":[5,5,5,5,5,5,5],"major":false},
	{"name":"Shanghai Masters","start":3,"duration":1,"kind":"Invitational","field":24,"entry":"world","prize":210000,"formats":[11,11,11,11,11,19,21],"major":false},
	{"name":"China Open","start":4,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":250000,"formats":[9,9,9,9,9,19,19],"major":false},
	{"name":"Wuhan Open","start":5,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":140000,"formats":[9,9,9,9,9,11,19],"major":false},
	{"name":"British Open","start":6,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[7,7,7,7,9,11,19],"major":false},
	{"name":"English Open","start":7,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[7,7,7,7,9,11,17],"major":false},
	{"name":"Shenzhen Open","start":8,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":177000,"formats":[9,9,9,9,9,11,19],"major":false},
	{"name":"Northern Ireland Open","start":9,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[7,7,7,7,9,11,17],"major":false},
	{"name":"International Championship","start":10,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":175000,"formats":[11,11,11,11,11,17,19],"major":false},
	{"name":"Champion of Champions","start":11,"duration":1,"kind":"Invitational","field":16,"entry":"champions","prize":150000,"formats":[7,7,7,7,11,11,19],"major":false},
	{"name":"UK Championship","start":12,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":312500,"formats":[11,11,11,11,11,11,19],"major":true},
	{"name":"Shoot Out","start":13,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":50000,"formats":[1,1,1,1,1,1,1],"major":false},
	{"name":"Scottish Open","start":14,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[7,7,7,7,9,11,17],"major":false},
	{"name":"Championship League (Invitational)","start":15,"duration":1,"kind":"Invitational","field":25,"entry":"world","prize":33000,"formats":[5,5,5,5,5,5,5],"major":false},
	{"name":"Masters","start":16,"duration":1,"kind":"Invitational","field":16,"entry":"world","prize":350000,"formats":[11,11,11,11,11,11,19],"major":true},
	{"name":"German Masters","start":17,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[9,9,9,9,9,11,19],"major":false},
	{"name":"Welsh Open","start":18,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":100000,"formats":[7,7,7,7,9,11,17],"major":false},
	{"name":"World Grand Prix","start":19,"duration":1,"kind":"Ranking","field":32,"entry":"season","prize":180000,"formats":[7,7,7,7,9,11,19],"major":false},
	{"name":"Players Championship","start":20,"duration":1,"kind":"Ranking","field":16,"entry":"season","prize":150000,"formats":[11,11,11,11,11,11,19],"major":false},
	{"name":"World Open","start":21,"duration":1,"kind":"Ranking","field":128,"entry":"open","prize":175000,"formats":[9,9,9,9,9,11,19],"major":false},
	{"name":"Tour Championship","start":22,"duration":1,"kind":"Ranking","field":12,"entry":"season","prize":150000,"formats":[19,19,19,19,19,19,19],"major":false},
	{"name":"World Championship","start":23,"duration":3,"kind":"Ranking","field":128,"entry":"open","prize":625000,"formats":[19,19,19,19,25,33,35],"major":true},
	{"name":"World Seniors Championship","start":26,"duration":1,"kind":"Seniors","field":24,"entry":"seniors","prize":50000,"formats":[7,7,7,7,7,9,9],"major":false}]
var data: Dictionary={}
var rng=RandomNumberGenerator.new()
var slot=1
var menu_seen=false
var match_requested=false

func _ready():
	rng.randomize()

func path(n:int)->String:
	return "user://hearn_%d.json" % n

func read_slot(n:int)->Dictionary:
	for file_name in [path(n),path(n)+".bak"]:
		if not FileAccess.file_exists(file_name): continue
		var f=FileAccess.open(file_name,FileAccess.READ)
		if f==null: continue
		var parsed=JSON.parse_string(f.get_as_text())
		if parsed is Dictionary and parsed.has("players") and parsed.has("turn"): return parsed
	return {}

func load_slot(n:int):
	slot=n
	data=read_slot(n)
	menu_seen=true
	match_requested=false
	if not data.is_empty():
		rng.state=int(str(data.rng_state))
		migrate()
		save_career()

func save_career():
	if data.is_empty(): return
	data.rng_state=str(rng.state)
	var p=path(slot)
	var f=FileAccess.open(p+".tmp",FileAccess.WRITE)
	if f==null: return
	f.store_string(JSON.stringify(data))
	f.close()
	var a=ProjectSettings.globalize_path(p)
	if FileAccess.file_exists(p):
		if FileAccess.file_exists(p+".bak"): DirAccess.remove_absolute(a+".bak")
		DirAccess.rename_absolute(a,a+".bak")
	DirAccess.rename_absolute(a+".tmp",a)

func new_career(name:String):
	data={"name":name,"turn":1,"cash":1000000,"rep":20,"tv":10,"heat":0,"xp":0,"players":[],"ledger":[],"contracts":{},"prospects":[],"signings":0,"extra_slot":false,"training":{},"action":{},"event":{},"fixture":{},"match_snapshot":{},"news":[],"history":[],"transactions":[],"champions":[],"season_winners":[]}
	for i in range(Roster.NAMES.size()):
		var skill:Array=[]
		var level=clampf(92.0-i*0.25,59.0,94.0)
		for k in range(11): skill.append(clampi(roundi(rng.randfn(level,5.5)),35,99))
		var n:String=Roster.NAMES[i]
		if Roster.PROFILES.has(n): skill=Roster.PROFILES[n].duplicate()
		data.players.append({"id":i,"name":n,"age":Roster.AGES[i],"skills":skill,"focus":rng.randf_range(0.65,1.25),"volatility":rng.randf_range(0.7,1.6),"pro":true})
		var points=roundi(650000.0*pow(1.0-float(i)/128.0,2.2))+500
		for j in range(8): data.ledger.append({"id":i,"points":int(points/8),"turn":-rng.randi_range(0,51)})
	migrate()
	intake()
	prepare_event()
	note("Welcome to the tour. Your first academy intake is ready.")
	save_career()

func year()->int:
	return int((int(data.turn)-1)/26)+1

func fortnight()->int:
	return (int(data.turn)-1)%26+1

func player(id:int)->Dictionary:
	return data.players[id]

func money(value:int)->String:
	var s=str(absi(value))
	var result=""
	for i in range(s.length()):
		if i>0 and (s.length()-i)%3==0: result+=","
		result+=s[i]
	return ("-£" if value<0 else "£")+result

func note(message:String):
	data.news.push_front({"turn":int(data.turn),"text":message})
	if data.news.size()>120: data.news.pop_back()

func transaction(amount:int,reason:String):
	data.cash=int(data.cash)+amount
	data.transactions.push_front({"turn":int(data.turn),"amount":amount,"reason":reason})

func age(id:int)->int:
	return int(player(id).age)+year()-int(player(id).get("intake_year",1))

func intake():
	data.prospects=[]
	data.signings=0
	data.extra_slot=false
	if year()==int(data.blocked_intake_year):
		note("No academy intake this season: both signing slots were used last year.")
		return
	for k in range(INTAKE_SIZE):
		add_academy_prospect()
	note("Annual intake: %d prospects shortlisted, with two representation slots available." % INTAKE_SIZE)

func intake_rerolls_left()->int:
	if sign_limit()==0 or data.prospects.is_empty(): return 0
	return 0 if int(data.get("intake_reroll_year",0))==year() else 1

func intake_reroll_block_reason()->String:
	if sign_limit()==0 or data.prospects.is_empty(): return "No active academy intake."
	if intake_rerolls_left()==0: return "This year's reroll has been used."
	if int(data.signings)>0: return "Reroll the entire shortlist before signing any prospect."
	for raw_id in data.prospects:
		if bool(player(int(raw_id)).pro): return "Reroll unavailable after signing a prospect."
	return ""

func reroll_intake()->String:
	var blocker:String=intake_reroll_block_reason()
	if not blocker.is_empty(): return blocker
	# Keep historical player IDs stable. Discarded unsigned players are no longer eligible.
	data.prospects=[]
	data["intake_reroll_year"]=year()
	for i in range(INTAKE_SIZE): add_academy_prospect()
	note("Academy reroll used: six new prospects shortlisted. Original shortlist discarded.")
	save_career()
	return "Youth intake rerolled. Six new prospects available."

func add_academy_prospect():
	var first=["Ethan","Luca","Oliver","Rhys","Leo","Noah","Sam","Dylan","Alex","Finlay","Hugo","Kai"]
	var last=["Pike","Mercer","Voss","Bennett","Keane","Rowe","Hart","Maddox","Vale","Cole","Nolan","West"]
	var id:int=data.players.size()
	var skill:Array=[]
	var potential:Array=[]
	var roll:float=rng.randf()
	var base:int=rng.randi_range(60,68)
	if roll<0.07: base=rng.randi_range(75,81)
	elif roll<0.30: base=rng.randi_range(69,74)
	# Exact target overall, with distinct individual skill profiles.
	for i in range(11):
		skill.append(clampi(base+rng.randi_range(-12,12),40,95))
	var total:int=0
	for rating in skill: total+=int(rating)
	while total!=base*11:
		var index:int=rng.randi_range(0,10)
		var step:int=1 if total<base*11 else -1
		var adjusted:int=clampi(int(skill[index])+step,40,95)
		total+=adjusted-int(skill[index])
		skill[index]=adjusted
	var talent_roll:float=rng.randf()
	var ceiling:int=rng.randi_range(79,89)
	if talent_roll<0.10: ceiling=rng.randi_range(94,99)
	elif talent_roll<0.35: ceiling=rng.randi_range(89,95)
	elif talent_roll>0.85: ceiling=rng.randi_range(73,80)
	ceiling=maxi(ceiling,base+5)
	for i in range(11):
		potential.append(clampi(ceiling+rng.randi_range(-7,7),int(skill[i]),100))
	var name:String=first[rng.randi_range(0,first.size()-1)]+" "+last[rng.randi_range(0,last.size()-1)]
	var prospect:Dictionary={"id":id,"name":name,"age":rng.randi_range(16,19),"intake_year":year(),"skills":skill,"potential":potential,"focus":rng.randf_range(0.85,1.15),"volatility":rng.randf_range(0.85,1.25),"pro":false}
	assign_academy_traits(prospect)
	assign_trainer_grade(prospect)
	data.players.append(prospect)
	data.prospects.append(id)

func assign_academy_traits(p:Dictionary):
	if not p.has("academy_trait"):
		p["academy_trait"]=ACADEMY_TRAITS[rng.randi_range(0,ACADEMY_TRAITS.size()-1)]
	if not p.has("scout_error"):
		p["scout_error"]=rng.randi_range(-5,5)

func assign_trainer_grade(p:Dictionary):
	if p.has("trainer_grade"): return
	var roll:float=rng.randf()
	p["trainer_grade"]="exceptional" if roll<0.15 else ("poor" if roll<0.35 else "average")

func trainer_label(id:int)->String:
	match str(player(id).get("trainer_grade","average")):
		"exceptional": return "Exceptional trainer"
		"poor": return "Poor trainer"
	return "Average trainer"

func trainer_target(id:int)->int:
	return 10 if str(player(id).get("trainer_grade","average"))=="exceptional" else 5

func migrate_trainers():
	for p in data.players: assign_trainer_grade(p)
	if int(data.get("trainer_version",0))>=1: return
	data["trainer_version"]=1
	# Keep the focus, earned improvements and any review already awaiting a decision.
	for key in data.training:
		var plan:Dictionary=data.training[key]
		var id:int=int(key)
		if bool(plan.get("review",false)): continue
		var skill:int=int(plan.skill)
		if trainer_target(id)==10:
			plan.target=maxi(int(plan.target),mini(int(plan.baseline)+10,cap_for(id,skill)))

func training_gain(id:int,chance:float,growth:float)->int:
	var p:Dictionary=player(id)
	match str(p.get("trainer_grade","average")):
		"poor":
			return 1 if rng.randf()<clampf(chance*0.35,0.04,0.32) else 0
		"exceptional":
			if rng.randf()>=clampf(chance*1.65,0.20,0.98): return 0
			# Breakthrough fortnights can complete an entire ten-point focus.
			if rng.randf()<0.20: return rng.randi_range(5,10)
			return rng.randi_range(2,5)
	if rng.randf()>=chance: return 0
	var gain:int=1
	if p.has("academy_trait"):
		if age(id)<=27: gain+=1
		if growth>1.3 and rng.randf()<0.6: gain+=1
	return gain

func potential_rating(id:int)->int:
	var p:Dictionary=player(id)
	if not p.has("potential"): return -1
	var total:float=0.0
	for cap in p.potential: total+=float(cap)
	return clampi(roundi(total/11.0)+int(p.get("scout_error",0)),ceili(average(id)),100)

func academy_growth(id:int)->float:
	var p:Dictionary=player(id)
	match str(p.get("academy_trait","")):
		"dedicated": return 1.65
		"natural": return 1.45
		"late_bloomer": return 0.75 if age(id)<21 else 1.85
		"inconsistent": return 1.6 if rng.randf()<0.45 else 0.55
		"complacent": return 0.55
		"pressure_prone": return 0.85
	return 1.0

func academy_event_form(p:Dictionary,major:bool)->float:
	match str(p.get("academy_trait","")):
		"dedicated": return 2.0
		"natural": return 3.0
		"inconsistent": return rng.randfn(0.0,7.0)
		"complacent": return -2.0
		"pressure_prone": return -7.0 if major else -1.0
	return 0.0

func migrate_academy():
	if int(data.get("academy_version",0))>=1: return
	data["academy_version"]=1
	# Existing signed players keep their exact abilities and established ceilings.
	for p in data.players:
		if p.has("potential"): assign_academy_traits(p)
	for raw_id in data.prospects:
		var id:int=int(raw_id)
		var p:Dictionary=player(id)
		if bool(p.pro): continue
		var total:int=0
		for rating in p.skills: total+=int(rating)
		var index:int=0
		while total<660:
			if int(p.skills[index])<100:
				p.skills[index]=int(p.skills[index])+1
				total+=1
				if p.has("potential"): p.potential[index]=maxi(int(p.potential[index]),int(p.skills[index]))
			index=(index+1)%11
	if not data.prospects.is_empty() and year()!=int(data.blocked_intake_year):
		while data.prospects.size()<INTAKE_SIZE:
			add_academy_prospect()
		note("Academy expanded: six scouting options and a minimum 60 OVR for unsigned prospects.")

func average(id:int)->float:
	var sum=0.0
	for v in player(id).skills: sum+=float(v)
	return sum/11.0

func ranking(one_year:bool=false)->Array:
	var totals:Dictionary={}
	for l in data.ledger:
		if int(data.turn)-int(l.turn)<52 and (not one_year or int(l.turn)>=(year()-1)*26+1):
			var id=int(l.id)
			totals[id]=int(totals.get(id,0))+int(l.points)
	var list:Array=[]
	for p in data.players:
		if p.pro: list.append({"id":int(p.id),"points":int(totals.get(int(p.id),0))})
	list.sort_custom(func(a,b): return a.points>b.points if a.points!=b.points else a.id<b.id)
	return list

func rank_of(id:int)->int:
	var pos=1
	for r in ranking():
		if r.id==id: return pos
		pos+=1
	return 0

func signed_ids()->Array:
	var ids:Array=[]
	for k in data.contracts.keys(): ids.append(int(k))
	return ids

func sign_limit()->int:
	return 0 if year()==int(data.blocked_intake_year) else 2

func is_shortlisted(id:int)->bool:
	for candidate in data.prospects:
		if int(candidate)==id: return true
	return false

func signing_block_reason(id:int)->String:
	if id<0 or id>=data.players.size(): return "Player unavailable."
	if data.contracts.has(str(id)): return "Already represented."
	if data.contracts.size()>=10: return "Stable is full (10 players)."
	if not bool(player(id).pro):
		if sign_limit()==0: return "This year's intake is forfeited."
		if not is_shortlisted(id): return "Player is not on this year's shortlist."
		if int(data.signings)>=sign_limit(): return "Both intake signings have been used."
	return ""

func normalize_saved_ids():
	var shortlist:Array=[]
	for candidate in data.prospects:
		var id=int(candidate)
		if id>=0 and id<data.players.size() and not shortlist.has(id): shortlist.append(id)
	data.prospects=shortlist
	for i in range(data.players.size()):
		data.players[i].id=i
	if not data.event.is_empty():
		data.event.draw=data.event.draw.map(func(v): return int(v))
	for key in ["a","b"]:
		if data.fixture.has(key): data.fixture[key]=int(data.fixture[key])

func offer(id:int,years:int,annual:int,commission:int)->String:
	var blocker=signing_block_reason(id)
	if not blocker.is_empty(): return blocker
	var p=player(id)
	var youth=not bool(p.pro)
	var minimum=roundi(average(id)*180.0) if youth else roundi(average(id)*average(id)*12.0)
	var burden=float(minimum)*(1.0+maxi(0,years-3)*0.065+maxi(0,commission-12)*0.022)
	if annual<burden: return "Offer rejected. Increase the annual guarantee or reduce the commission/term."
	var bonus=annual/4
	if int(data.cash)<bonus: return "Insufficient cash for the signing payment."
	transaction(-int(bonus),"Signing payment: "+p.name)
	data.contracts[str(id)]={"annual":annual,"commission":commission,"start":int(data.turn),"end":int(data.turn)+years*26}
	p.pro=true
	if youth:
		data.signings=int(data.signings)+1
		if int(data.signings)>=2:
			data.blocked_intake_year=year()+1
			note("Both academy signing slots used. Next season’s intake is forfeited.")
	start_auto_training(id)
	note(p.name+" signs a %d-year representation deal." % years)
	save_career()
	return "Accepted. Contract signed."

func generate_renewals():
	for id in signed_ids():
		var key=str(id)
		var c:Dictionary=data.contracts[key]
		if c.has("extension") or int(c.end)-int(data.turn)>2 or data.renewal_offers.has(key): continue
		var form=recent_form(id)
		var annual=roundi(maxf(float(c.annual)*1.04,average(id)*average(id)*9.0)*(1.0+mini(int(form.wins),8)*0.025)/500.0)*500
		data.renewal_offers[key]={"annual":annual,"years":rng.randi_range(2,4),"commission":int(c.commission),"expires":int(c.end),"countered":false,"declined":false}
		note(player(id).name+" has proposed a contract extension: "+money(annual)+"/year.")

func renew(id:int,years:int,annual:int,commission:int)->String:
	var key=str(id)
	if not data.contracts.has(key) or not data.renewal_offers.has(key): return "Wait for the player's extension offer."
	var o:Dictionary=data.renewal_offers[key]
	if bool(o.declined) or int(data.turn)>=int(o.expires): return "Offer no longer available."
	if years<1 or years>10 or annual<5000 or commission<5 or commission>40: return "Invalid terms."
	var original=years==int(o.years) and annual==int(o.annual) and commission==int(o.commission)
	if not original:
		if bool(o.countered): return "The original offer is final."
		o.countered=true
		var value=float(annual)/maxi(1,int(o.annual))-(commission-int(o.commission))*0.025-maxi(0,years-int(o.years))*0.035
		if rng.randf()>clampf(0.55+(value-0.9)*2.0,0.0,0.98):
			save_career()
			return "Counteroffer rejected. Original terms remain available."
	var start=int(data.contracts[key].end)
	# Extension preserves the original agreement until its expiry.
	data.contracts[key]["extension"]={"annual":annual,"commission":commission,"start":start,"end":start+years*26}
	data.renewal_offers.erase(key)
	note(player(id).name+" agrees a %d-year extension." % years)
	save_career()
	return "Renewal accepted."

func decline_renewal(id:int):
	var key=str(id)
	if data.renewal_offers.has(key):
		data.renewal_offers[key].declined=true
		note(player(id).name+" will leave when the current contract expires.")
		save_career()

func release_cost(id:int)->int:
	var c:Dictionary=data.contracts.get(str(id),{})
	if c.is_empty(): return 0
	# Buy out the remaining guaranteed salary, including an agreed extension.
	var remaining=maxi(0,int(c.end)-int(data.turn))
	var cost=roundi(float(c.annual)*remaining/26.0)
	if c.has("extension"):
		var e:Dictionary=c.extension
		cost+=roundi(float(e.annual)*(int(e.end)-int(e.start))/26.0)
	return cost

func remove_representation(id:int):
	var key=str(id)
	clear_sparring(id)
	data.contracts.erase(key)
	data.training.erase(key)
	data.sponsors.erase(key)
	data.sponsor_offers.erase(key)
	data.renewal_offers.erase(key)
	# Keep player identity, ranking, prize history and past income intact.

func release_player(id:int)->String:
	if not data.contracts.has(str(id)): return "Player not represented."
	var cost=release_cost(id)
	if int(data.cash)<cost: return "Insufficient cash for the remaining guarantee."
	if cost>0: transaction(-cost,"Contract buyout: "+player(id).name)
	remove_representation(id)
	note(player(id).name+" has been released.")
	save_career()
	return "Player released. Stable place available."

func migrate():
	normalize_saved_ids()
	if not data.has("renewal_offers"): data["renewal_offers"]={}
	if int(data.get("systems_version",0))>=2:
		migrate_academy()
		migrate_trainers()
		generate_renewals()
		return
	data["systems_version"]=2
	data["blocked_intake_year"]=year()+1 if int(data.get("signings",0))>=2 else 0
	data["opportunities"]=[]
	data["next_opportunity_turn"]=int(data.turn)+rng.randi_range(3,6)
	data["sponsor_offers"]={}
	data["sponsors"]={}
	data["sponsor_next"]={}
	data["sponsor_income"]={}
	data["sparring"]={}
	# Preserve the existing shortlist and expand it without deleting players.
	migrate_academy()
	migrate_trainers()
	for id in signed_ids():
		var old:Dictionary=data.training.get(str(id),{})
		start_auto_training(id,int(old.get("skill",-1)))
	generate_renewals()

func cap_for(id:int,skill:int)->int:
	return int(player(id).get("potential",[100,100,100,100,100,100,100,100,100,100,100])[skill])

func suggested_skill(id:int)->int:
	var best=-1
	var room=0
	for i in range(11):
		var difference=cap_for(id,i)-int(player(id).skills[i])
		if difference>room:
			best=i
			room=difference
	return best

func start_auto_training(id:int,skill:int=-1):
	if skill<0 or int(player(id).skills[skill])>=cap_for(id,skill): skill=suggested_skill(id)
	if skill<0:
		data.training.erase(str(id))
		return
	var current=int(player(id).skills[skill])
	data.training[str(id)]={"skill":skill,"baseline":current,"target":mini(current+trainer_target(id),cap_for(id,skill)),"review":false}

func needs_review()->bool:
	for t in data.training.values():
		if bool(t.get("review",false)): return true
	return false

func review_training(id:int,skill:int)->String:
	var key=str(id)
	if not data.contracts.has(key) or not data.training.has(key): return "No coaching plan."
	if not bool(data.training[key].review): return "The current focus is still in progress."
	if skill<0 or skill>=11: return "Choose a skill."
	if int(player(id).skills[skill])>=cap_for(id,skill): return "That skill has reached its current development ceiling."
	start_auto_training(id,skill)
	note(player(id).name+" continues coaching: "+SKILLS[skill]+".")
	save_career()
	return "Coaching focus confirmed."

func sparring_candidates(id:int)->Array:
	var list:Array=[]
	for other in signed_ids():
		if other!=id: list.append(other)
	for entry in ranking():
		var other=int(entry.id)
		if other!=id and not list.has(other) and age(other)>=35: list.append(other)
	return list

func clear_sparring(id:int):
	var key=str(id)
	if not data.sparring.has(key): return
	var other=int(data.sparring[key])
	data.sparring.erase(key)
	if int(data.sparring.get(str(other),-1))==id: data.sparring.erase(str(other))

func set_sparring(id:int,other:int)->String:
	if not data.contracts.has(str(id)): return "Player not represented."
	if other<0:
		clear_sparring(id)
		save_career()
		return "Sparring arrangement ended."
	if not sparring_candidates(id).has(other): return "Partner unavailable."
	clear_sparring(id)
	if data.contracts.has(str(other)):
		clear_sparring(other)
		data.sparring[str(other)]=id
	data.sparring[str(id)]=other
	note(player(id).name+" will practise with "+player(other).name+".")
	save_career()
	return "Sparring arranged."

func finish_training():
	for id in signed_ids():
		var key=str(id)
		if not data.training.has(key): continue
		var t:Dictionary=data.training[key]
		if bool(t.review): continue
		var p=player(id)
		var i=int(t.skill)
		var old=int(p.skills[i])
		var cap=cap_for(id,i)
		var growth:float=academy_growth(id)
		var chance=clampf((0.93-old*0.0065)*float(p.focus)*growth,0.08,0.95)
		var partner=int(data.sparring.get(key,-1))
		if partner>=0:
			var available=data.contracts.has(str(partner)) or int(data.cash)>=500
			if available:
				if not data.contracts.has(str(partner)): transaction(-500,"Veteran sparring: "+player(partner).name+" / "+p.name)
				chance=clampf(chance+0.08+maxf(0.0,float(player(partner).skills[i])-old)*0.004,0.08,0.97)
		transaction(-1500,"Continuous coaching: "+p.name)
		var gain:int=training_gain(id,chance,growth)
		p.skills[i]=mini(int(t.target),mini(cap,old+gain))
		if p.skills[i]>old: note("%s: %s %d → %d" % [p.name,SKILLS[i],old,p.skills[i]])
		if int(p.skills[i])>=int(t.target):
			if suggested_skill(id)<0:
				data.training.erase(key)
				note(p.name+" has reached every development ceiling.")
			else:
				t.review=true
				note("%s: coaching review — %s %d → %d. Keep this focus or change?" % [p.name,SKILLS[i],t.baseline,p.skills[i]])

func opportunity_templates()->Array:
	return [{"index":0,"name":"Promoted night","cost":25000,"description":"A venue has offered a date for a live snooker evening."},{"index":1,"name":"Televised showcase","cost":80000,"description":"A broadcaster is looking for a showcase event."},{"index":2,"name":"TV negotiations","cost":10000,"description":"A broadcaster has invited you to discuss a rights package."},{"index":4,"name":"Academy investment","cost":30000,"description":"A coaching facility has proposed a development partnership."}]

func generate_opportunities():
	for offer in data.opportunities.duplicate():
		if int(data.turn)>int(offer.expires):
			data.opportunities.erase(offer)
			note(offer.name+" opportunity expired.")
	if int(data.turn)>=int(data.next_opportunity_turn):
		var options=opportunity_templates()
		var offer:Dictionary=options[rng.randi_range(0,options.size()-1)].duplicate()
		offer["id"]=int(data.turn)
		offer["expires"]=int(data.turn)+2
		data.opportunities.append(offer)
		data.next_opportunity_turn=int(data.turn)+rng.randi_range(3,7)
		note("Incoming commercial opportunity: "+offer.name+".")

func accept_opportunity(id:int)->String:
	if not data.action.is_empty(): return "A commercial agreement is already scheduled."
	for offer in data.opportunities.duplicate():
		if int(offer.id)!=id: continue
		if int(data.turn)>int(offer.expires): return "Opportunity expired."
		if int(data.cash)<int(offer.cost): return "Insufficient cash."
		data.action=offer.duplicate()
		data.opportunities.erase(offer)
		save_career()
		return "Opportunity accepted."
	return "Opportunity unavailable."

func decline_opportunity(id:int):
	for offer in data.opportunities.duplicate():
		if int(offer.id)==id: data.opportunities.erase(offer)
	save_career()

func resolve_action():
	if data.action.is_empty():
		data.heat=maxi(0,int(data.heat)-1)
		return
	var a:Dictionary=data.action
	transaction(-int(a.cost),a.name)
	var revenue=0
	match int(a.index):
		0:
			revenue=roundi(rng.randf_range(0.6,1.4)*(18000+int(data.rep)*750))
			data.rep+=rng.randi_range(1,3)
			data.heat+=1
		1:
			revenue=roundi(rng.randf_range(0.45,1.35)*(38000+int(data.rep)*1300+int(data.tv)*900))
			data.rep+=3
			data.tv+=rng.randi_range(2,5)
			data.heat+=4
		2:
			if rng.randf()<clampf(0.20+float(data.tv)*0.012,0.2,0.9):
				revenue=50000+int(data.tv)*4500
				data.tv+=4
			else: data.tv+=1
		3:
			# Legacy accepted sponsorship pitch, retained only for old saves.
			if rng.randf()<clampf(0.22+float(data.rep)*0.011,0.2,0.9): revenue=35000+int(data.rep)*3000
		4: data.rep+=2
		5: data.heat=maxi(0,int(data.heat)-4)
	if revenue>0: transaction(revenue,a.name+" revenue")
	data.xp=int(data.xp)+(4 if int(a.index)==4 else 1)
	data.rep=clampi(int(data.rep),0,100)
	data.tv=clampi(int(data.tv),0,100)
	data.heat=clampi(int(data.heat),0,100)
	note("%s — %s net." % [a.name,money(revenue-int(a.cost))])
	data.action={}

func recent_form(id:int)->Dictionary:
	var wins=0
	var played=0
	for m in data.history:
		if int(data.turn)-int(m.turn)>8: break
		if int(m.a)==id or int(m.b)==id:
			played+=1
			if (int(m.a)==id and int(m.af)>int(m.bf)) or (int(m.b)==id and int(m.bf)>int(m.af)): wins+=1
	return {"wins":wins,"played":played}

func sponsor_appeal(id:int)->Dictionary:
	var p=player(id)
	var form=recent_form(id)
	var potential=0.0
	for i in range(11): potential+=cap_for(id,i)
	potential/=11.0
	var promising=age(id)<=22 and p.has("potential") and potential>=82.0 and average(id)>=48.0
	var performing=int(form.wins)>=3 and float(form.wins)/maxi(1,int(form.played))>=0.60
	return {"eligible":promising or performing,"reason":"Recent tournament results" if performing else "Future-star potential","wins":int(form.wins),"potential":potential}

func generate_sponsors():
	for key in data.sponsor_offers.keys():
		if int(data.turn)>int(data.sponsor_offers[key].expires):
			data.sponsor_offers.erase(key)
			data.sponsor_next[key]=int(data.turn)+6
	for id in signed_ids():
		var key=str(id)
		if data.sponsor_offers.has(key) or data.sponsors.has(key) or int(data.sponsor_next.get(key,0))>int(data.turn): continue
		var appeal=sponsor_appeal(id)
		if not appeal.eligible: continue
		var chance=clampf(0.13+float(appeal.wins)*0.018,0.13,0.42)
		if rng.randf()>=chance: continue
		var brands=["Northstar Cues","Crown Chalk","Meridian Sportswear","Apex Table Co.","Greenline Leisure","Sterling Cases"]
		var value=roundi((8000.0+average(id)*180.0+float(appeal.wins)*2000.0)*rng.randf_range(0.85,1.35)/500.0)*500
		data.sponsor_offers[key]={"brand":brands[rng.randi_range(0,brands.size()-1)],"annual":value,"years":rng.randi_range(1,2),"expires":int(data.turn)+3,"reason":appeal.reason,"countered":false}
		note("%s has received a sponsorship offer from %s." % [player(id).name,data.sponsor_offers[key].brand])

func negotiate_sponsor(id:int,annual:int,years:int)->String:
	var key=str(id)
	if not data.sponsor_offers.has(key): return "No sponsorship offer."
	var offer:Dictionary=data.sponsor_offers[key]
	if int(data.turn)>int(offer.expires): return "Offer expired."
	if annual<=0 or years<1 or years>3: return "Invalid terms."
	var original=annual==int(offer.annual) and years==int(offer.years)
	if not original:
		if bool(offer.countered): return "The sponsor has made its final offer."
		offer.countered=true
		var ratio=float(annual)/maxi(1,int(offer.annual))
		var chance=clampf(1.0-maxf(0.0,ratio-1.0)*2.5-maxi(0,years-int(offer.years))*0.16,0.0,0.98)
		if rng.randf()>=chance:
			save_career()
			return "Counteroffer rejected. The original offer remains available."
	data.sponsors[key]={"brand":offer.brand,"annual":annual,"end":int(data.turn)+years*26}
	data.sponsor_offers.erase(key)
	note("%s signs a sponsorship with %s worth %s per year." % [player(id).name,offer.brand,money(annual)])
	save_career()
	return "Sponsorship agreed."

func decline_sponsor(id:int):
	var key=str(id)
	data.sponsor_offers.erase(key)
	data.sponsor_next[key]=int(data.turn)+6
	save_career()

func pay_sponsors():
	for key in data.sponsors.keys():
		var deal:Dictionary=data.sponsors[key]
		if not data.contracts.has(key) or int(data.turn)>=int(deal.end):
			data.sponsors.erase(key)
			continue
		var gross=roundi(int(deal.annual)/26.0)
		var cut=roundi(gross*int(data.contracts[key].commission)/100.0)
		data.sponsor_income[key]=int(data.sponsor_income.get(key,0))+gross-cut
		transaction(cut,player(int(key)).name+" — "+deal.brand+" sponsorship commission")

func calendar_at(turn:int)->Dictionary:
	var t=(turn-1)%26+1
	for item in CALENDAR:
		if t>=item.start and t<item.start+item.duration:
			var e=item.duplicate(true)
			e.absolute_start=turn-t+int(item.start)
			return e
	return {}

func round_start(e:Dictionary,r:int)->int:
	var offset=0
	if int(e.duration)==2: offset=[0,0,1,1,1,1,1][r]
	if int(e.duration)==3: offset=[0,0,1,1,2,2,2][r]
	return int(e.absolute_start)+offset

func prepare_event():
	if not data.event.is_empty(): return
	var e=calendar_at(int(data.turn))
	if e.is_empty() or int(e.absolute_start)!=int(data.turn): return
	var ids:Array=[]
	var limit=int(e.field)
	if e.entry=="champions":
		for item in data.champions:
			if int(data.turn)-int(item.turn)<26 and not ids.has(int(item.id)) and ids.size()<limit: ids.append(int(item.id))
	if e.entry=="open":
		for id in signed_ids():
			if ids.size()<limit: ids.append(id)
	for r in ranking(e.entry=="season"):
		if e.entry=="seniors" and age(r.id)<40: continue
		if not ids.has(r.id) and ids.size()<limit: ids.append(r.id)
	var count=2
	while count<ids.size(): count*=2
	var byes=count-ids.size()
	var draw:Array=[]
	for i in range(mini(byes,ids.size())):
		draw.append(ids[i])
		draw.append(-1)
	var rest=ids.slice(mini(byes,ids.size()))
	for i in range(rest.size()-1,0,-1):
		var j=rng.randi_range(0,i)
		var temp=rest[i]
		rest[i]=rest[j]
		rest[j]=temp
	draw.append_array(rest)
	while draw.size()<count: draw.append(-1)
	var r=6
	while count>2:
		count=int(count/2)
		r-=1
	data.event={"info":e,"draw":draw,"round":r,"played":{},"forms":{}}
	for id in ids:
		var p=player(id)
		data.event.forms[str(id)]=rng.randfn(0.0,5.0*float(p.volatility))+(float(p.focus)-1.0)*5.0+academy_event_form(p,bool(e.get("major",false)))
		if rng.randf()<0.025: data.event.forms[str(id)]+=rng.randf_range(12.0,24.0)
		if rng.randf()<0.025: data.event.forms[str(id)]-=rng.randf_range(12.0,24.0)

func can_play()->bool:
	return not data.get("fixture",{}).is_empty()

func fixtures()->Array:
	var result:Array=[]
	if data.event.is_empty(): return result
	var e:Dictionary=data.event
	if round_start(e.info,int(e.round))>int(data.turn): return result
	for i in range(0,e.draw.size(),2):
		var a=int(e.draw[i])
		var b=int(e.draw[i+1])
		if a<0 or b<0: continue
		var key=str(i)
		result.append({"a":a,"b":b,"key":key,"result":e.played.get(key,{})})
	return result

func open_match(f:Dictionary)->bool:
	if not f.result.is_empty(): return false
	if not data.fixture.is_empty() and str(data.fixture.key)!=str(f.key): return false
	data.fixture={"a":f.a,"b":f.b,"key":f.key}
	match_requested=true
	save_career()
	return true

func opponent_id()->int:
	return int(data.fixture.b)

func best_of()->int:
	return int(data.event.info.formats[int(data.event.round)])

func match_skills(id:int)->Array:
	var result:Array=[]
	var form=float(data.event.forms.get(str(id),0))
	for value in player(id).skills: result.append(clampf(float(value)+form,1,100)/5.0)
	return result

# Additive counters use raw numerators and denominators, never averaged percentages.
const STAT_KEYS=["shots","model_shots","long_attempts","long_pots","pot_attempts","pot_success","balls_potted","safety_attempts","safety_success","escape_attempts","escape_success","snookers_laid","fouls","foul_points","breaks","break_points","fifties","centuries","maximums","frames_measured","frames_won","frames_lost","matches_won","matches_lost"]

func merge_match_stats(a:Dictionary,b:Dictionary)->Dictionary:
	var result:Dictionary={}
	for k in STAT_KEYS: result[k]=int(a.get(k,0))+int(b.get(k,0))
	result["highest_break"]=maxi(int(a.get("highest_break",0)),int(b.get("highest_break",0)))
	return result

func stats_for(id:int,scope:int)->Dictionary:
	var key=str(id)
	if scope==1: return data.event.get("statistics",{}).get(key,{}).duplicate(true)
	var all:Dictionary=data.get("match_statistics",{})
	var bucket:Dictionary=all.get(key,{})
	if scope==2: return bucket.get("seasons",{}).get(str(year()),{}).duplicate(true)
	return bucket.get("career",{}).duplicate(true)

func record_match_stats(id:int,raw:Dictionary,wins:int,losses:int,won:bool):
	var key=str(id)
	var delta=raw.duplicate(true)
	delta["frames_won"]=wins
	delta["frames_lost"]=losses
	delta["matches_won"]=1 if won else 0
	delta["matches_lost"]=0 if won else 1
	if not data.has("match_statistics"): data["match_statistics"]={}
	var all:Dictionary=data.match_statistics
	if not all.has(key): all[key]={"career":{},"seasons":{}}
	var bucket:Dictionary=all[key]
	bucket["career"]=merge_match_stats(bucket.get("career",{}),delta)
	var season_key=str(year())
	bucket.seasons[season_key]=merge_match_stats(bucket.seasons.get(season_key,{}),delta)
	if not data.event.is_empty():
		if not data.event.has("statistics"): data.event["statistics"]={}
		data.event.statistics[key]=merge_match_stats(data.event.statistics.get(key,{}),delta)

func complete_match(won:bool,a_frames:int,b_frames:int,high_break:int,statistics:Array=[]):
	if data.fixture.is_empty(): return
	var f:Dictionary=data.fixture
	record_match_stats(int(f.a),statistics[0] if statistics.size()>0 else {},a_frames,b_frames,won)
	record_match_stats(int(f.b),statistics[1] if statistics.size()>1 else {},b_frames,a_frames,not won)
	data.event.played[str(f.key)]={"a":int(f.a),"b":int(f.b),"winner":int(f.a) if won else int(f.b),"af":a_frames,"bf":b_frames}
	data.fixture={}
	data.match_snapshot={}
	match_requested=false
	save_career()

func fast_match(a:int,b:int)->Dictionary:
	var target=int((best_of()+1)/2)
	var e:Dictionary=data.event
	var diff=average(a)-average(b)+float(e.forms.get(str(a),0))-float(e.forms.get(str(b),0))
	var chance=clampf(0.5+diff*0.012,0.14,0.86)
	var af=0
	var bf=0
	while af<target and bf<target:
		if rng.randf()<chance: af+=1
		else: bf+=1
	return {"a":a,"b":b,"winner":a if af>bf else b,"af":af,"bf":bf}

func prize(id:int,r:int,e:Dictionary):
	if id<0: return
	var amount=roundi(float(e.prize)*PRIZE_SHARES[r])
	if e.kind=="Ranking": data.ledger.append({"id":id,"points":amount,"turn":int(e.absolute_start)})
	if data.contracts.has(str(id)):
		var cut=roundi(amount*int(data.contracts[str(id)].commission)/100.0)
		transaction(cut,player(id).name+" — "+e.name)
		if r>=4: data.rep=mini(100,int(data.rep)+1)
	if r==7:
		data.season_winners.push_front({"turn":int(data.turn),"event":e.name,"id":id,"prize":amount})
		if e.kind!="Seniors": data.champions.append({"id":id,"turn":int(data.turn)})
		note(player(id).name+" wins the "+e.name+".")

func resolve_round():
	var e:Dictionary=data.event
	var r=int(e.round)
	var next:Array=[]
	for i in range(0,e.draw.size(),2):
		var a=int(e.draw[i])
		var b=int(e.draw[i+1])
		if a<0 or b<0:
			next.append(maxi(a,b))
			continue
		var result:Dictionary=e.played.get(str(i),{})
		if result.is_empty():
			result=fast_match(a,b)
			record_match_stats(a,{},int(result.af),int(result.bf),int(result.winner)==a)
			record_match_stats(b,{},int(result.bf),int(result.af),int(result.winner)==b)
		var winner=int(result.winner)
		var loser=b if winner==a else a
		prize(loser,r,e.info)
		next.append(winner)
		data.history.push_front({"turn":int(data.turn),"event":e.info.name,"round":ROUND_NAMES[r],"a":a,"b":b,"af":result.af,"bf":result.bf})
		if data.contracts.has(str(a)) or data.contracts.has(str(b)):
			note("%s %d–%d %s | %s" % [player(a).name,result.af,result.bf,player(b).name,ROUND_NAMES[r]])
	if next.size()==1:
		prize(int(next[0]),7,e.info)
		data.event={}
	else:
		e.draw=next
		e.round=r+1
		e.played={}

func resolve_current_round()->bool:
	if not data.fixture.is_empty() or data.event.is_empty(): return false
	if round_start(data.event.info,int(data.event.round))>int(data.turn): return false
	resolve_round()
	save_career()
	return true

func advance()->bool:
	if not data.fixture.is_empty() or needs_review(): return false
	resolve_action()
	while not data.event.is_empty() and round_start(data.event.info,int(data.event.round))<=int(data.turn): resolve_round()
	finish_training()
	pay_sponsors()
	for key in data.contracts.keys():
		var c:Dictionary=data.contracts[key]
		transaction(-roundi(int(c.annual)/26.0),player(int(key)).name+" guarantee")
		if int(data.turn)+1>=int(c.end):
			if c.has("extension"):
				data.contracts[key]=c.extension
				data.renewal_offers.erase(key)
				note(player(int(key)).name+" begins the agreed extension.")
			else:
				note(player(int(key)).name+" contract expired.")
				remove_representation(int(key))
	transaction(-4000,"Office and operating costs")
	data.turn=int(data.turn)+1
	if fortnight()==1: intake()
	prepare_event()
	generate_opportunities()
	generate_sponsors()
	generate_renewals()
	save_career()
	return true

func export_save(n:int)->String:
	var saved:Dictionary=data if n==slot and not data.is_empty() else read_slot(n)
	if saved.is_empty(): return ""
	var json=JSON.stringify({"format":"BHS-save","version":1,"career":saved})
	return "BHS1:"+Marshalls.raw_to_base64(json.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))

func valid_save(d:Dictionary)->bool:
	for k in ["name","turn","cash","rep","tv","heat","players","contracts","training","prospects","signings","event","fixture","match_snapshot","ledger","history","transactions","champions","season_winners","news","rng_state","xp","action"]:
		if not d.has(k): return false
	if not d.players is Array or d.players.is_empty() or not d.contracts is Dictionary or d.contracts.size()>10: return false
	if not d.training is Dictionary or not d.event is Dictionary or not d.fixture is Dictionary: return false
	for i in range(d.players.size()):
		var p=d.players[i]
		if not p is Dictionary or not p.has("skills") or not p.skills is Array or p.skills.size()!=11 or int(p.get("id",-1))!=i: return false
		for k in ["name","age","focus","volatility","pro"]:
			if not p.has(k): return false
	for key in d.contracts:
		if not str(key).is_valid_int() or int(key)<0 or int(key)>=d.players.size(): return false
		var c=d.contracts[key]
		if not c is Dictionary: return false
		for k in ["annual","commission","start","end"]:
			if not c.has(k): return false
	return int(d.turn)>=1

func import_save(n:int,code:String)->String:
	if n<1 or n>3: return "Invalid save slot."
	if not read_slot(n).is_empty(): return "Import into an empty slot to protect your existing career."
	var plain=code.strip_edges()
	if plain.begins_with("BHS1:"):
		var compressed=Marshalls.base64_to_raw(plain.substr(5))
		if compressed.is_empty(): return "Invalid compressed save code."
		var decoded=compressed.decompress_dynamic(64*1024*1024,FileAccess.COMPRESSION_GZIP)
		if decoded.is_empty(): return "Cannot decompress save code."
		plain=decoded.get_string_from_utf8()
	var wrapper=JSON.parse_string(plain)
	if not wrapper is Dictionary or wrapper.get("format","")!="BHS-save" or int(wrapper.get("version",0))!=1: return "Invalid Barry Hearn save."
	if not wrapper.get("career",null) is Dictionary or not valid_save(wrapper.career): return "Save data is incomplete or invalid."
	slot=n
	data=wrapper.career
	menu_seen=true
	match_requested=false
	rng.state=int(str(data.rng_state))
	migrate()
	save_career()
	return "Career imported successfully."
