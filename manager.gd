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
		var caption=item
		if item=="Business" and (Promoter.data.opportunities.size()+Promoter.data.sponsor_offers.size())>0: caption+=" (%d)" % (Promoter.data.opportunities.size()+Promoter.data.sponsor_offers.size())
		if item=="Development" and Promoter.needs_review(): caption+=" !"
		if item=="Stable" and not Promoter.data.renewal_offers.is_empty(): caption+=" !"
		var b=button(sidebar,caption,func(): status=""; show_page(item),page==item)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	var spacer=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	sidebar.add_child(spacer)
	muted(sidebar,"v0.1.15  /  SLOT %d" % Promoter.slot)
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
	var next=button(header,"Review coaching  ›" if Promoter.needs_review() else "Advance fortnight  ›",func():
		if Promoter.needs_review():
			status="Coaching review required before advancing."
			show_page("Development")
		elif Promoter.advance():
			status="Fortnight complete."
			show_page("Development" if Promoter.needs_review() else "Overview")
		else: status="Finish or resume the active match first."; show_page(page)
	,true)
	next.disabled=not Promoter.data.fixture.is_empty()
	if not status.is_empty(): text(main,status,16,GOLD,true)
	var sep2=HSeparator.new()
	main.add_child(sep2)
	if page=="Stable":
		content=column(main)
		content.size_flags_vertical=Control.SIZE_EXPAND_FILL
	else: content=scroll(main)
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
	muted(v,"Build a stable. Develop champions. Transform the sport.  •  v0.1.15")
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
			button(p,"Import save",func(): transfer_dialog(n,true))
		else:
			title(p,str(d.name))
			muted(p,"Season %d  •  Fortnight %d" % [int((int(d.turn)-1)/26)+1,(int(d.turn)-1)%26+1])
			text(p,Promoter.money(int(d.cash)),26,MINT)
			button(p,"Continue career",func(): Promoter.load_slot(n); show_page("Overview"),true)
			button(p,"Export save",func(): transfer_dialog(n,false))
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
	metric(stats,"STABLE",str(Promoter.signed_ids().size())+"/10","Represented players")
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
	title(action,"Commercial inbox")
	var total=Promoter.data.opportunities.size()+Promoter.data.sponsor_offers.size()
	if total==0: muted(action,"No incoming offers. Advance whenever you are ready.")
	else:
		text(action,"%d new opportunities" % total,23,MINT)
		button(action,"Review incoming offers",func(): show_page("Business"),true)
	if not Promoter.data.action.is_empty(): muted(action,"Accepted: "+Promoter.data.action.name)
	var intake=card(r)
	title(intake,"Academy intake")
	text(intake,"%d / %d signings used" % [Promoter.data.signings,Promoter.sign_limit()],22,MINT)
	muted(intake,"Intake suspended this season" if Promoter.sign_limit()==0 else "%d shortlisted prospects" % Promoter.data.prospects.size())
	if int(Promoter.data.blocked_intake_year)==Promoter.year()+1: muted(intake,"Next season’s intake forfeited.")
	button(intake,"Review prospects",func(): show_page("Scouting"))
	var feed=card(r)
	title(feed,"Latest news")
	for i in range(mini(5,Promoter.data.news.size())): muted(feed,Promoter.data.news[i].text)
	if not Promoter.data.fixture.is_empty():
		var match_card=card(body)
		title(match_card,"Match in progress")
		button(match_card,"Resume 3D match",func(): Promoter.match_requested=true; get_tree().change_scene_to_file("res://Main.tscn"),true)

func trainer_tag(parent:Control,id:int):
	var tag:String=Promoter.trainer_label(id)
	var tint:Color=MINT if tag=="Exceptional trainer" else (GOLD if tag=="Poor trainer" else MUTED)
	text(parent,tag,17,tint)

func player_row(parent:Control,id:int,subtitle:String):
	var p=card(parent)
	var h=row(p)
	var left=column(h)
	grow(left)
	text(left,Promoter.player(id).name,23)
	muted(left,subtitle)
	trainer_tag(left,id)
	var right=column(h)
	text(right,"%.0f OVR" % Promoter.average(id),24,MINT)
	var potential:int=Promoter.potential_rating(id)
	if potential>=0: text(right,"~%d POT" % potential,20,GOLD)
	button(right,"Profile  ›",func(): selected_player=id; show_page("Player"))

func scouting():
	var p=card(body)
	title(p,"Annual youth intake")
	muted(p,"Six academy prospects. Sign up to two; using both signing slots forfeits next season’s intake. POT is a scouting estimate, not a guarantee of growth.")
	text(p,"%d / %d signed" % [Promoter.data.signings,Promoter.sign_limit()],21,GOLD)
	var reroll=button(p,"Reroll all prospects (%d/1)" % Promoter.intake_rerolls_left(),confirm_intake_reroll,true)
	var reroll_blocker:String=Promoter.intake_reroll_block_reason()
	reroll.disabled=not reroll_blocker.is_empty()
	muted(p,"One free full-shortlist reroll per eligible season. Use before signing; discarded players cannot be recovered." if reroll_blocker.is_empty() else reroll_blocker)
	if Promoter.sign_limit()==0: text(p,"No signings this year — both signing slots used last season.",22,GOLD)
	elif int(Promoter.data.blocked_intake_year)==Promoter.year()+1: text(p,"Next season’s intake is forfeited.",20,GOLD)
	for id in Promoter.data.prospects:
		var a=Promoter.player(id)
		var signed=Promoter.data.contracts.has(str(int(id)))
		var blocker=Promoter.signing_block_reason(int(id))
		player_row(body,int(id),"Age %d  •  %s" % [Promoter.age(int(id)),"Signed" if signed else ("Available for an offer" if blocker.is_empty() else blocker)])

func confirm_intake_reroll():
	if not Promoter.intake_reroll_block_reason().is_empty(): return
	var dialog=ConfirmationDialog.new()
	dialog.title="Reroll all six prospects?"
	dialog.dialog_text="This permanently discards the entire current shortlist and generates six new prospects. You have only one reroll this season."
	dialog.confirmed.connect(func(): status=Promoter.reroll_intake(); show_page("Scouting"))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(640,240))

func stable():
	var p=card(body)
	p.add_theme_constant_override("separation",3)
	var summary=row(p)
	var heading=text(summary,"YOUR STABLE  /  %d OF 10" % Promoter.signed_ids().size(),22,MINT)
	grow(heading)
	text(summary,"Tap any player to open profile",15,MUTED)
	var headings=HBoxContainer.new()
	headings.add_theme_constant_override("separation",8)
	p.add_child(headings)
	stable_cell(headings,"PLAYER",0,true,MUTED)
	stable_cell(headings,"AGE",52,false,MUTED)
	stable_cell(headings,"RANK",70,false,MUTED)
	stable_cell(headings,"OVR",59,false,MUTED)
	stable_cell(headings,"GUARANTEE / YR",155,false,MUTED)
	stable_cell(headings,"ENDS",66,false,MUTED)
	stable_cell(headings,"STATUS",125,false,MUTED)
	var ids=Promoter.signed_ids()
	ids.sort_custom(func(a,b): return Promoter.rank_of(a)<Promoter.rank_of(b))
	if ids.is_empty(): muted(p,"No signed players yet. Visit Scouting or Rankings.")
	for id in ids:
		var c:Dictionary=Promoter.data.contracts[str(id)]
		var line=Button.new()
		line.name="StablePlayer%d" % id
		line.custom_minimum_size.y=40
		line.add_theme_stylebox_override("normal",style(Color("1a3033"),LINE,5))
		line.add_theme_stylebox_override("hover",style(Color("255344"),MINT,5))
		line.add_theme_stylebox_override("pressed",style(Color("214439"),MINT,5))
		line.pressed.connect(func(): selected_player=id; show_page("Player"))
		p.add_child(line)
		var h=HBoxContainer.new()
		line.add_child(h)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left=9
		h.offset_right=-9
		h.add_theme_constant_override("separation",8)
		h.mouse_filter=Control.MOUSE_FILTER_IGNORE
		stable_cell(h,str(Promoter.player(id).name),0,true,INK)
		stable_cell(h,str(Promoter.age(id)),52,false,INK)
		stable_cell(h,"#"+str(Promoter.rank_of(id)),70,false,INK)
		stable_cell(h,"%.0f" % Promoter.average(id),59,false,MINT)
		stable_cell(h,Promoter.money(int(c.annual)),155,false,INK)
		stable_cell(h,"%dT" % maxi(0,int(c.end)-int(Promoter.data.turn)),66,false,INK)
		var renewal=Promoter.data.renewal_offers.get(str(id),{})
		var review=bool(Promoter.data.training.get(str(id),{}).get("review",false))
		var badge="RENEWAL" if not renewal.is_empty() and not bool(renewal.get("declined",false)) else ("REVIEW" if review else "PROFILE ›")
		stable_cell(h,badge,125,false,GOLD if badge!="PROFILE ›" else MUTED)

func stable_cell(h:Control,value:String,width:int,expand:bool,color:Color):
	var l=text(h,value,16,color)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.custom_minimum_size.x=width
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text=true
	if expand: grow(l)
	else: l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func player_detail():
	var id=selected_player
	if id<0 or id>=Promoter.data.players.size(): return
	var p=Promoter.player(id)
	var split=row(body)
	var a=card(split)
	var b=card(split)
	title(a,p.name)
	trainer_tag(a,id)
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
	if p.has("potential"):
		text(a,"Estimated potential: %d / 100" % Promoter.potential_rating(id),21,GOLD)
		muted(a,"Scouting estimate, not a guarantee. Work ethic, consistency and temperament are revealed through development and results.")
	title(b,"Representation contract")
	var signed=Promoter.data.contracts.has(str(id))
	var c:Dictionary=Promoter.data.contracts.get(str(id),{})
	if signed:
		muted(b,"%s/year • %d%% commission • expires turn %d" % [Promoter.money(int(c.annual)),c.commission,c.end])
		if c.has("extension"):
			var e:Dictionary=c.extension
			text(b,"Extension agreed",21,MINT)
			muted(b,"%s/year • %d%% • through turn %d" % [Promoter.money(int(e.annual)),e.commission,e.end])
		elif Promoter.data.renewal_offers.has(str(id)):
			var o:Dictionary=Promoter.data.renewal_offers[str(id)]
			if bool(o.declined): muted(b,"Extension declined. Player will leave at expiry.")
			else:
				text(b,"Player's extension offer",23,GOLD)
				muted(b,"%d years • %s/year • %d%% commission" % [o.years,Promoter.money(int(o.annual)),o.commission])
				button(b,"Accept player's terms",func(): status=Promoter.renew(id,int(o.years),int(o.annual),int(o.commission)); show_page("Player"),true)
				var term=spin(b,"Counter: years",1,10,1,int(o.years))
				var annual=spin(b,"Counter: guarantee (£)",5000,350000,500,int(o.annual))
				var commission=spin(b,"Counter: commission (%)",5,40,1,int(o.commission))
				var counter=button(b,"Counteroffer",func(): status=Promoter.renew(id,int(term.value),int(annual.value),int(commission.value)); show_page("Player"))
				counter.disabled=bool(o.countered)
				button(b,"Decline extension",func(): Promoter.decline_renewal(id); show_page("Player"))
		else: muted(b,"A renewal proposal will arrive close to expiry.")
		var cost=Promoter.release_cost(id)
		muted(b,"Release buyout: "+Promoter.money(cost))
		button(b,"Release player…",func(): confirm_release(id,cost))
	else:
		muted(b,"Negotiate a new representation agreement.")
		var term=spin(b,"Contract years",1,10,1,3)
		var annual=spin(b,"Annual guarantee (£)",5000,350000,5000,25000 if not p.pro else 100000)
		var commission=spin(b,"Prize commission (%)",5,40,1,15)
		if not p.pro and int(Promoter.data.signings)==1: muted(b,"Signing this second prospect forfeits next year’s intake.")
		var blocker=Promoter.signing_block_reason(id)
		if not blocker.is_empty(): text(b,blocker,18,GOLD,true)
		var submit=button(b,"Submit offer",func():
			status=Promoter.offer(id,int(term.value),int(annual.value),int(commission.value))
			show_page("Player")
		,true)
		submit.disabled=not blocker.is_empty()
	if signed:
		var train=card(body)
		title(train,"Individual development")
		training_control(train,id)

func confirm_release(id:int,cost:int):
	var dialog=ConfirmationDialog.new()
	dialog.title="Release "+Promoter.player(id).name+"?"
	dialog.dialog_text="This ends representation and coaching. Remaining guarantee: "+Promoter.money(cost)+". The player remains on tour."
	dialog.confirmed.connect(func(): status=Promoter.release_player(id); show_page("Stable"))
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(640,240))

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
	trainer_tag(p,id)
	var key=str(id)
	if not Promoter.data.training.has(key):
		muted(p,"All available development ceilings reached.")
		return
	var t:Dictionary=Promoter.data.training[key]
	var skill=int(t.skill)
	var current=int(Promoter.player(id).skills[skill])
	text(p,Promoter.SKILLS[skill]+"  •  %d / %d" % [current,int(t.target)],20,MINT)
	var progress=ProgressBar.new()
	progress.min_value=int(t.baseline)
	progress.max_value=int(t.target)
	progress.value=current
	progress.show_percentage=false
	progress.custom_minimum_size.y=14
	p.add_child(progress)
	if bool(t.review):
		text(p,"Coaching review: %d → %d" % [t.baseline,current],22,GOLD)
		muted(p,"What should we focus on next? Keep the same or try something new?")
		var h=row(p)
		var keep=button(h,"Keep same focus",func(): status=Promoter.review_training(id,skill); show_page(page),true)
		keep.disabled=current>=Promoter.cap_for(id,skill)
		var select=OptionButton.new()
		var choices:Array=[]
		for i in range(11):
			if i!=skill and int(Promoter.player(id).skills[i])<Promoter.cap_for(id,i):
				choices.append(i)
				select.add_item(Promoter.SKILLS[i])
		grow(select)
		h.add_child(select)
		var change=button(h,"Change focus",func(): status=Promoter.review_training(id,choices[select.selected]); show_page(page))
		change.disabled=choices.is_empty()
	else: muted(p,"Automatic coaching continues until +%d points or the development ceiling." % (int(t.target)-int(t.baseline)))
	var partner=int(Promoter.data.sparring.get(key,-1))
	muted(p,"Sparring partner: "+("None" if partner<0 else Promoter.player(partner).name))
	var options=OptionButton.new()
	options.add_item("No partner")
	var ids:Array=[-1]
	for other in Promoter.sparring_candidates(id):
		ids.append(other)
		options.add_item("%s • %s" % [Promoter.player(other).name,"Stable / free" if Promoter.data.contracts.has(str(other)) else "Veteran / £500 per fortnight"])
	options.select(maxi(0,ids.find(partner)))
	var spar=row(p)
	grow(options)
	spar.add_child(options)
	button(spar,"Set partner",func(): status=Promoter.set_sparring(id,ids[options.selected]); show_page(page))

func development():
	var p=card(body)
	title(p,"Coaching centre")
	muted(p,"All represented players train automatically. Coaching costs £1,500 per fortnight per active player. Review each completed focus: usually +5 points, or +10 for exceptional trainers. Arrange sparring to accelerate development.")
	if Promoter.signed_ids().is_empty(): muted(p,"Sign a player to begin their coaching programme.")
	var ids=Promoter.signed_ids()
	ids.sort_custom(func(a,b): return bool(Promoter.data.training.get(str(a),{}).get("review",false)) and not bool(Promoter.data.training.get(str(b),{}).get("review",false)))
	for id in ids:
		var t=card(body)
		var profile_button=button(t,Promoter.player(id).name+"  •  Profile  ›",func(): selected_player=id; show_page("Player"))
		profile_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		training_control(t,id)

func business():
	var p=card(body)
	title(p,"Incoming commercial opportunities")
	muted(p,"Offers arrive occasionally throughout the season. You may accept, decline or ignore them; no decision is required to advance.")
	if not Promoter.data.action.is_empty(): text(p,"Accepted: "+Promoter.data.action.name,22,MINT)
	if Promoter.data.opportunities.is_empty(): muted(p,"No current business offers.")
	for a in Promoter.data.opportunities:
		var c=card(body)
		title(c,a.name)
		muted(c,a.description+" • Expires after turn %d." % int(a.expires))
		var h=row(c)
		text(h,Promoter.money(int(a.cost)),21,GOLD)
		var accept=button(h,"Accept opportunity",func(): status=Promoter.accept_opportunity(int(a.id)); show_page("Business"),true)
		accept.disabled=not Promoter.data.action.is_empty() or int(Promoter.data.cash)<int(a.cost)
		button(h,"Decline",func(): Promoter.decline_opportunity(int(a.id)); show_page("Business"))
	var month=card(body)
	title(month,"Upcoming month")
	for offset in range(2):
		var absolute=int(Promoter.data.turn)+offset
		var e=Promoter.calendar_at(absolute)
		muted(month,"Fortnight %02d  •  %s" % [(absolute-1)%26+1,"No event" if e.is_empty() else e.name])
	var sponsors=card(body)
	title(sponsors,"Player sponsorships")
	muted(sponsors,"Sponsors approach your players on the strength of results or future potential. Negotiate the annual fee and duration. Your representation commission applies to sponsorship income.")
	if Promoter.data.sponsor_offers.is_empty(): muted(sponsors,"No new player sponsorship offers.")
	for key in Promoter.data.sponsor_offers.keys():
		var id=int(key)
		var offer:Dictionary=Promoter.data.sponsor_offers[key]
		var c=card(body)
		title(c,Promoter.player(id).name+"  /  "+offer.brand)
		muted(c,offer.reason+" • Original offer: "+Promoter.money(int(offer.annual))+"/year, "+str(int(offer.years))+" year(s).")
		muted(c,"Expires after turn %d%s" % [int(offer.expires)," • Final offer only" if offer.countered else ""])
		var terms=row(c)
		var left=column(terms)
		grow(left)
		var right=column(terms)
		grow(right)
		var annual=spin(left,"Annual sponsorship (£)",500,500000,500,int(offer.annual))
		var years=spin(right,"Years",1,3,1,int(offer.years))
		var h=row(c)
		button(h,"Accept original",func(): status=Promoter.negotiate_sponsor(id,int(offer.annual),int(offer.years)); show_page("Business"),true)
		var counter=button(h,"Submit counteroffer",func(): status=Promoter.negotiate_sponsor(id,int(annual.value),int(years.value)); show_page("Business"))
		counter.disabled=bool(offer.countered)
		button(h,"Decline",func(): Promoter.decline_sponsor(id); show_page("Business"))
	var active=card(body)
	title(active,"Active sponsorship contracts")
	if Promoter.data.sponsors.is_empty(): muted(active,"No active player sponsorships.")
	for key in Promoter.data.sponsors:
		var deal:Dictionary=Promoter.data.sponsors[key]
		text(active,"%s  •  %s" % [Promoter.player(int(key)).name,deal.brand],20,MINT)
		muted(active,Promoter.money(int(deal.annual))+"/year • Ends at turn "+str(int(deal.end))+" • Player net received "+Promoter.money(int(Promoter.data.sponsor_income.get(key,0))))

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

func transfer_dialog(n:int,importing:bool):
	var dialog=AcceptDialog.new()
	dialog.title="Import portable career" if importing else "Export portable career"
	dialog.ok_button_text="Close"
	add_child(dialog)
	var v=column(dialog)
	v.custom_minimum_size=Vector2(760,420)
	muted(v,"Paste a previously exported save code." if importing else "Copy this compressed save code to a notes app or text file. It contains your full career and match checkpoint.")
	var editor=TextEdit.new()
	editor.custom_minimum_size=Vector2(730,300)
	editor.size_flags_vertical=Control.SIZE_EXPAND_FILL
	editor.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	v.add_child(editor)
	if importing:
		button(v,"Paste from clipboard",func(): editor.text=DisplayServer.clipboard_get())
		var result=text(v,"",16,GOLD,true)
		button(v,"Import into slot %d" % n,func():
			var message=Promoter.import_save(n,editor.text)
			if message=="Career imported successfully.":
				status=message
				show_page("Overview")
			else: result.text=message
		,true)
	else:
		editor.text=Promoter.export_save(n)
		editor.editable=false
		button(v,"Copy complete save code",func(): DisplayServer.clipboard_set(editor.text))
		if not OS.has_feature("mobile"):
			button(v,"Export save file…",func(): export_file(n,editor.text))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(800,510))

func export_file(n:int,code:String):
	var picker=FileDialog.new()
	picker.access=FileDialog.ACCESS_FILESYSTEM
	picker.file_mode=FileDialog.FILE_MODE_SAVE_FILE
	picker.filters=PackedStringArray(["*.bhs ; Barry Hearn career"])
	picker.current_file="career_%d.bhs" % n
	picker.file_selected.connect(func(path):
		var f=FileAccess.open(path,FileAccess.WRITE)
		if f!=null: f.store_string(code)
		picker.queue_free()
	)
	picker.canceled.connect(picker.queue_free)
	add_child(picker)
	picker.popup_centered(Vector2i(850,500))
