extends Control

const BG=Color("0b1518")
const PANEL=Color("15272b")
const LINE=Color("284147")
const MINT=Color("73e0ad")
const GOLD=Color("e9be78")
const INK=Color("e9f2ee")
const MUTED=Color("a1b9b8")
var content: VBoxContainer
var body: VBoxContainer
var sidebar: VBoxContainer
var header: HBoxContainer
var page="Overview"
var selected_player=-1
var status=""
var name_input:LineEdit
var nav_names=["Overview","Scouting","Stable","Development","Business","Tour","Rankings","Finance","History","Save games"]

func _ready():
	if OS.has_feature("mobile"): DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	get_window().content_scale_size=Vector2i(1280,720)
	theme=Theme.new()
	theme.default_font_size=18
	if Promoter.menu_seen and not Promoter.data.is_empty(): show_page("Overview")
	else: show_saves()

func style(c:Color,border:Color=Color.TRANSPARENT,radius:int=10)->StyleBoxFlat:
	var s=StyleBoxFlat.new()
	s.bg_color=c
	s.border_color=border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left=12
	s.content_margin_right=12
	s.content_margin_top=8
	s.content_margin_bottom=8
	return s

func text(parent:Control,value:String,size:int=18,c:Color=INK,wrap:bool=false)->Label:
	var l=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",c)
	if wrap: l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func button(parent:Control,title:String,action:Callable,accent:bool=false)->Button:
	var b=Button.new()
	b.text=title
	b.custom_minimum_size=Vector2(0,43)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_stylebox_override("normal",style(Color("225b46") if accent else Color("20353a"),Color("3a795e") if accent else LINE,7))
	b.add_theme_stylebox_override("hover",style(Color("326f57"),MINT,7))
	b.add_theme_stylebox_override("pressed",style(Color("163b2d"),MINT,7))
	b.add_theme_stylebox_override("disabled",style(Color("152023"),LINE,7))
	b.add_theme_color_override("font_color",INK)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func row(parent:Control)->HBoxContainer:
	var h=HBoxContainer.new()
	h.add_theme_constant_override("separation",10)
	parent.add_child(h)
	return h

func column(parent:Control)->VBoxContainer:
	var v=VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	parent.add_child(v)
	return v

func card(parent:Control)->VBoxContainer:
	var p=PanelContainer.new()
	p.add_theme_stylebox_override("panel",style(PANEL,LINE))
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	return column(p)

func grow(c:Control):
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func title(parent:Control,value:String):
	text(parent,value,22,INK)

func muted(parent:Control,value:String):
	text(parent,value,16,MUTED,true)

func reset():
	for n in get_children():
		remove_child(n)
		n.queue_free()
	var bg=ColorRect.new()
	bg.color=BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func scroll(parent:Control)->VBoxContainer:
	var s=ScrollContainer.new()
	s.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	s.size_flags_vertical=Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	var v=column(s)
	grow(v)
	return v

func shell():
	reset()
	var margin=MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]: margin.add_theme_constant_override("margin_"+side,14)
	var all=row(margin)
	var rail=PanelContainer.new()
	rail.custom_minimum_size.x=190
	rail.add_theme_stylebox_override("panel",style(Color("101f23"),LINE))
	all.add_child(rail)
	sidebar=column(rail)
	text(sidebar,"HEARN",33,MINT)
	text(sidebar,"SNOOKER MANAGEMENT",13,MUTED)
	var sep=HSeparator.new()
	sidebar.add_child(sep)
	for item in nav_names:
		var b=button(sidebar,item,func(): status=""; show_page(item),page==item)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	var spacer=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	sidebar.add_child(spacer)
	muted(sidebar,"OFFLINE CAREER  /  SLOT %d" % Promoter.slot)
	var main=column(all)
	grow(main)
	header=row(main)
	var left=column(header)
	grow(left)
	text(left,page.to_upper(),30,INK)
	muted(left,"%s  •  Season %d  /  Fortnight %02d" % [Promoter.data.name,Promoter.year(),Promoter.fortnight()])
	var cash=column(header)
	text(cash,Promoter.money(int(Promoter.data.cash)),29,MINT if int(Promoter.data.cash)>=0 else Color("ff9c93"))
	muted(cash,"AVAILABLE CASH")
	var next=button(header,"Advance fortnight  ›",func():
		if Promoter.advance(): status="Fortnight complete."; show_page("Overview")
		else: status="Finish or resume the active match first."; show_page(page)
	,true)
	next.disabled=not Promoter.data.fixture.is_empty()
	if not status.is_empty(): text(main,status,16,GOLD,true)
	var sep2=HSeparator.new()
	main.add_child(sep2)
	content=scroll(main)
	body=content

func show_page(p:String):
	page=p
	if p=="Save games":
		show_saves()
		return
	shell()
	match p:
		"Overview": overview()
		"Scouting": scouting()
		"Stable": stable()
		"Development": development()
		"Business": business()
		"Tour": tour()
		"Rankings": rankings()
		"Finance": finance()
		"History": history()
		"Player": player_detail()

func show_saves():
	reset()
	var margin=MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]: margin.add_theme_constant_override("margin_"+side,36)
	var v=column(margin)
	text(v,"BARRY HEARN SIMULATOR",43,MINT)
	muted(v,"Build a stable. Develop champions. Transform the sport.")
	var cards=row(v)
	for n in range(1,4):
		var p=card(cards)
		text(p,"CAREER  %02d" % n,24,GOLD)
		var d=Promoter.read_slot(n)
		if d.is_empty():
			title(p,"New promoter")
			muted(p,"Fresh finances, real tour players and an annual youth intake.")
			var field=LineEdit.new()
			field.placeholder_text="Promoter name"
			field.text="Barry Hearn"
			field.custom_minimum_size.y=46
			p.add_child(field)
			button(p,"Start new career",func():
				Promoter.load_slot(n)
				Promoter.new_career(field.text.strip_edges() if not field.text.strip_edges().is_empty() else "Barry Hearn")
				show_page("Overview")
			,true)
		else:
			title(p,str(d.name))
			muted(p,"Season %d  •  Fortnight %d" % [int((int(d.turn)-1)/26)+1,(int(d.turn)-1)%26+1])
			text(p,Promoter.money(int(d.cash)),26,MINT)
			button(p,"Continue career",func(): Promoter.load_slot(n); show_page("Overview"),true)
	if not Promoter.data.is_empty():
		button(v,"Return to current career",func(): show_page("Overview"))

func metric(parent:Control,label:String,value:String,sub:String):
	var p=card(parent)
	text(p,label,15,MUTED)
	text(p,value,30,MINT)
	muted(p,sub)

func overview():
	var stats=row(body)
	metric(stats,"REPUTATION",str(Promoter.data.rep)+"/100","Public standing")
	metric(stats,"TV LEVERAGE",str(Promoter.data.tv)+"/100","Broadcast power")
	metric(stats,"HEAT",str(Promoter.data.heat)+"/100","Pressure on the business")
	metric(stats,"STABLE",str(Promoter.signed_ids().size()),"Represented players")
	var split=row(body)
	var l=column(split)
	grow(l)
	var r=column(split)
	grow(r)
	var next=card(l)
	title(next,"The next month")
	for offset in range(2):
		var t=int(Promoter.data.turn)+offset
		var e=Promoter.calendar_at(t)
		text(next,"FORTNIGHT %02d" % ((t-1)%26+1),14,GOLD)
		text(next,"No tour event" if e.is_empty() else e.name,20,INK,true)
		if not e.is_empty(): muted(next,e.kind+"  •  "+str(e.field)+" players")
	button(next,"Tour calendar",func(): show_page("Tour"))
	var action=card(l)
	title(action,"This fortnight's business")
	if Promoter.data.action.is_empty():
		muted(action,"Choose a business action or advance without one.")
		button(action,"Plan business action",func(): show_page("Business"),true)
	else:
		text(action,Promoter.data.action.name,21,MINT)
		muted(action,"Scheduled for the next advance.")
	var intake=card(r)
	title(intake,"Academy intake")
	text(intake,"%d / %d signings used" % [Promoter.data.signings,Promoter.sign_limit()],22,MINT)
	muted(intake,"%d prospects to assess  •  %d XP" % [Promoter.data.prospects.size(),Promoter.data.xp])
	button(intake,"Review prospects",func(): show_page("Scouting"))
	var feed=card(r)
	title(feed,"Latest news")
	for i in range(mini(5,Promoter.data.news.size())): muted(feed,Promoter.data.news[i].text)
	if not Promoter.data.fixture.is_empty():
		var match_card=card(body)
		title(match_card,"Match in progress")
		button(match_card,"Resume 3D match",func(): Promoter.match_requested=true; get_tree().change_scene_to_file("res://Main.tscn"),true)

func player_row(parent:Control,id:int,subtitle:String):
	var p=card(parent)
	var h=row(p)
	var left=column(h)
	grow(left)
	text(left,Promoter.player(id).name,23)
	muted(left,subtitle)
	var right=column(h)
	text(right,"%.0f OVR" % Promoter.average(id),24,MINT)
	button(right,"Profile  ›",func(): selected_player=id; show_page("Player"))

func scouting():
	var p=card(body)
	title(p,"Annual youth intake")
	muted(p,"Sign one prospect per year. A development milestone can unlock a second signing.")
	text(p,"%d / %d signed  •  %d XP" % [Promoter.data.signings,Promoter.sign_limit(),Promoter.data.xp],21,GOLD)
	var unlock=button(p,"Unlock second signing — 20 XP",func(): Promoter.unlock_slot(); show_page("Scouting"))
	unlock.disabled=bool(Promoter.data.extra_slot) or int(Promoter.data.xp)<20
	for id in Promoter.data.prospects:
		var a=Promoter.player(id)
		var signed=Promoter.data.contracts.has(str(id))
		player_row(body,id,"Age %d  •  %s" % [Promoter.age(id),"Signed" if signed else "Academy prospect"])

func stable():
	var p=card(body)
	title(p,"Your represented players")
	muted(p,"Negotiate renewals, inspect attributes and monitor their world rankings.")
	if Promoter.signed_ids().is_empty(): muted(p,"No signed players yet. Visit Scouting or Rankings.")
	for id in Promoter.signed_ids():
		var c=Promoter.data.contracts[str(id)]
		player_row(body,id,"World #%d  •  %s/year  •  %d%% commission  •  %d turns remaining" % [Promoter.rank_of(id),Promoter.money(int(c.annual)),c.commission,int(c.end)-int(Promoter.data.turn)])

func player_detail():
	var id=selected_player
	if id<0 or id>=Promoter.data.players.size(): return
	var p=Promoter.player(id)
	var split=row(body)
	var a=card(split)
	var b=card(split)
	title(a,p.name)
	muted(a,"Age %d  •  %s  •  Overall %.1f" % [Promoter.age(id),"World #%d" % Promoter.rank_of(id) if p.pro else "Academy prospect",Promoter.average(id)])
	for i in range(11):
		var h=row(a)
		var n=text(h,Promoter.SKILLS[i],15,MUTED)
		n.custom_minimum_size.x=205
		var bar=ProgressBar.new()
		bar.max_value=100
		bar.value=p.skills[i]
		bar.show_percentage=false
		bar.custom_minimum_size=Vector2(65,13)
		grow(bar)
		h.add_child(bar)
		text(h,str(int(p.skills[i])),17,INK)
	if p.has("potential"): muted(a,"Scouting assessment: development ceiling varies by skill; character is revealed through results.")
	title(b,"Representation contract")
	var signed=Promoter.data.contracts.has(str(id))
	muted(b,"Current agreement" if signed else "Negotiate a new deal. Longer contracts and higher commissions require better terms.")
	var c:Dictionary=Promoter.data.contracts.get(str(id),{})
	var term=spin(b,"Contract years",1,10,1,int((int(c.get("end",int(Promoter.data.turn)+78))-int(Promoter.data.turn))/26) if signed else 3)
	var annual=spin(b,"Annual guarantee (£)",5000,350000,5000,int(c.get("annual",25000 if not p.pro else 100000)))
	var commission=spin(b,"Prize commission (%)",5,40,1,int(c.get("commission",15)))
	button(b,"Submit renewal" if signed else "Submit offer",func():
		status=Promoter.renew(id,int(term.value),int(annual.value),int(commission.value)) if signed else Promoter.offer(id,int(term.value),int(annual.value),int(commission.value))
		show_page("Player")
	,true)
	if signed:
		var train=card(body)
		title(train,"Individual development")
		training_control(train,id)

func spin(parent:Control,label:String,min_value:int,max_value:int,step:int,value:int)->SpinBox:
	muted(parent,label)
	var s=SpinBox.new()
	s.min_value=min_value
	s.max_value=max_value
	s.step=step
	s.value=value
	s.custom_minimum_size.y=43
	parent.add_child(s)
	return s

func training_control(p:Control,id:int):
	var key=str(id)
	if Promoter.data.training.has(key):
		var t=Promoter.data.training[key]
		muted(p,"%s • finishes turn %d" % [Promoter.SKILLS[int(t.skill)],int(t.end)])
		return
	var h=row(p)
	var select=OptionButton.new()
	for i in range(11): select.add_item(Promoter.SKILLS[i])
	select.custom_minimum_size.y=43
	grow(select)
	h.add_child(select)
	button(h,"Book 4 turns • £6k",func(): status=Promoter.set_training(id,select.selected); show_page(page))

func development():
	var p=card(body)
	title(p,"Coaching centre")
	muted(p,"Four-turn blocks, up to three players at once. Growth is probabilistic; no injury mechanics.")
	text(p,"%d / 3 occupied" % Promoter.data.training.size(),24,MINT)
	for id in Promoter.signed_ids():
		var t=card(body)
		title(t,Promoter.player(id).name)
		training_control(t,id)

func business():
	var p=card(body)
	title(p,"Commercial decisions")
	muted(p,"One promotional or business decision per fortnight. Costs and uncertain returns resolve on advance.")
	if not Promoter.data.action.is_empty():
		text(p,"Scheduled: "+Promoter.data.action.name,22,MINT)
		button(p,"Cancel scheduled action",func(): Promoter.cancel_action(); show_page("Business"))
	var month=card(body)
	title(month,"Upcoming month")
	for offset in range(2):
		var absolute=int(Promoter.data.turn)+offset
		var e=Promoter.calendar_at(absolute)
		muted(month,"Fortnight %02d  •  %s" % [(absolute-1)%26+1,"No event" if e.is_empty() else e.name])
	for i in range(Promoter.action_options().size()):
		var a=Promoter.action_options()[i]
		var c=card(body)
		var h=row(c)
		var l=column(h)
		grow(l)
		title(l,a.name)
		muted(l,a.description)
		var r=column(h)
		text(r,Promoter.money(int(a.cost)),21,GOLD)
		var b=button(r,"Schedule",func(): Promoter.choose_action(i); show_page("Business"),true)
		b.disabled=not Promoter.data.action.is_empty() or int(Promoter.data.cash)<int(a.cost)

func tour():
	var p=card(body)
	title(p,"Live tournament desk")
	if Promoter.data.event.is_empty(): muted(p,"No tournament in progress.")
	else:
		var e=Promoter.data.event
		title(p,e.info.name+"  /  "+Promoter.ROUND_NAMES[int(e.round)])
		muted(p,"Best of %d • %d players remaining" % [Promoter.best_of(),e.draw.size()])
		if not Promoter.data.fixture.is_empty():
			button(p,"Resume saved match",func(): Promoter.match_requested=true; get_tree().change_scene_to_file("res://Main.tscn"),true)
		var fixtures=Promoter.fixtures()
		var resolve=button(p,"Resolve this round only  ›",func():
			if Promoter.resolve_current_round(): show_page("Tour")
		,true)
		resolve.disabled=fixtures.is_empty() or not Promoter.data.fixture.is_empty()
		fixtures.sort_custom(func(a,b):
			var aa=Promoter.data.contracts.has(str(a.a)) or Promoter.data.contracts.has(str(a.b))
			var bb=Promoter.data.contracts.has(str(b.a)) or Promoter.data.contracts.has(str(b.b))
			return aa and not bb
		)
		for f in fixtures:
			var h=row(p)
			var n=text(h,Promoter.player(f.a).name+"  vs  "+Promoter.player(f.b).name,18,MINT if Promoter.data.contracts.has(str(f.a)) or Promoter.data.contracts.has(str(f.b)) else INK)
			grow(n)
			if f.result.is_empty():
				var btn=button(h,"Watch 3D",func():
					if Promoter.open_match(f): get_tree().change_scene_to_file("res://Main.tscn")
				)
				btn.disabled=not Promoter.data.fixture.is_empty()
			else: text(h,"%d–%d" % [f.result.af,f.result.bf],19,GOLD)
	var schedule=card(body)
	title(schedule,"Season calendar")
	for e in Promoter.CALENDAR:
		var h=row(schedule)
		text(h,"%02d–%02d" % [e.start,e.start+e.duration-1],17,GOLD)
		var n=text(h,e.name,18)
		grow(n)
		muted(h,e.kind)

func rankings():
	var p=card(body)
	title(p,"World rankings")
	muted(p,"Rolling two-year ranking prize money • simulated historical opening balances")
	var rank=0
	for entry in Promoter.ranking():
		rank+=1
		var h=row(p)
		var label=text(h,"%03d" % rank,17,GOLD)
		label.custom_minimum_size.x=55
		var n=text(h,Promoter.player(entry.id).name,18,MINT if Promoter.data.contracts.has(str(entry.id)) else INK)
		grow(n)
		text(h,Promoter.money(int(entry.points)),18)
		button(h,"Profile",func(): selected_player=entry.id; show_page("Player"))

func finance():
	var p=card(body)
	title(p,"Business ledger")
	text(p,Promoter.money(int(Promoter.data.cash)),34,MINT)
	var total=0
	for id in Promoter.signed_ids(): total+=int(Promoter.data.contracts[str(id)].annual)
	muted(p,"Annual player guarantees: "+Promoter.money(total)+" • operating costs £4,000/fortnight")
	for i in range(mini(150,Promoter.data.transactions.size())):
		var t=Promoter.data.transactions[i]
		var h=row(p)
		var n=text(h,"T%d  •  %s" % [t.turn,t.reason],17)
		grow(n)
		text(h,Promoter.money(int(t.amount)),18,MINT if int(t.amount)>=0 else Color("ee9e94"))

func history():
	var p=card(body)
	title(p,"Tournament champions")
	for i in range(mini(100,Promoter.data.season_winners.size())):
		var w=Promoter.data.season_winners[i]
		text(p,"T%d  •  %s — %s" % [w.turn,w.event,Promoter.player(w.id).name],18)
	var h=card(body)
	title(h,"Match archive")
	for i in range(mini(200,Promoter.data.history.size())):
		var m=Promoter.data.history[i]
		muted(h,"%s • %s" % [m.event,m.round])
		text(h,"%s  %d–%d  %s" % [Promoter.player(m.a).name,m.af,m.bf,Promoter.player(m.b).name],18)
