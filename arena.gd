extends Node3D
# A separate presentation scene: coordinates match the planar table.
const L=1.785
const W=0.89
const R=0.02625
var wood:StandardMaterial3D
var cloth:StandardMaterial3D
var rubber:StandardMaterial3D
var brass:StandardMaterial3D
var dark:StandardMaterial3D
var cue:Node3D
var cue_origin:Vector3
var cue_direction:Vector2
var cue_age=0.0
var cue_duration=0.0
var shadows:Array[MeshInstance3D]=[]
var shadow_material:StandardMaterial3D
var camera:Camera3D
var camera_mode=0
var camera_names=["Broadcast","Corner","Overhead","Low angle"]

func mat(color:Color,rough:float=0.8,metal:float=0.0)->StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=rough
	m.metallic=metal
	return m

func grain(color_a:Color,color_b:Color,wood_grain:bool)->ImageTexture:
	var im=Image.create(256,256,false,Image.FORMAT_RGB8)
	var noise=FastNoiseLite.new()
	noise.seed=7653 if wood_grain else 218
	noise.frequency=0.075 if wood_grain else 0.60
	for y in range(256):
		for x in range(256):
			var n=noise.get_noise_2d(float(x)*0.20 if wood_grain else float(x),float(y)*3.2 if wood_grain else float(y))
			var stripe=sin(float(y)*0.37+n*2.6)*0.13 if wood_grain else 0.0
			im.set_pixel(x,y,color_a.lerp(color_b,clampf(0.5+n*0.55+stripe,0.0,1.0)))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func mesh_node(mesh:Mesh,p:Vector3,m:Material,parent:Node3D=null)->MeshInstance3D:
	var n=MeshInstance3D.new()
	n.mesh=mesh
	n.material_override=m
	(self if parent==null else parent).add_child(n)
	n.position=p
	return n

func box(p:Vector3,size:Vector3,m:Material,parent:Node3D=null)->MeshInstance3D:
	var shape=BoxMesh.new()
	shape.size=size
	return mesh_node(shape,p,m,parent)

func cyl(p:Vector3,top:float,bottom:float,h:float,m:Material,parent:Node3D=null)->MeshInstance3D:
	var shape=CylinderMesh.new()
	shape.top_radius=top
	shape.bottom_radius=bottom
	shape.height=h
	shape.radial_segments=40
	shape.rings=2
	return mesh_node(shape,p,m,parent)

func sphere(p:Vector3,r:float,m:Material,parent:Node3D=null)->MeshInstance3D:
	var shape=SphereMesh.new()
	shape.radius=r
	shape.height=r*2.0
	shape.radial_segments=20
	shape.rings=10
	return mesh_node(shape,p,m,parent)

func make_shadow_texture()->ImageTexture:
	var image=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var d=Vector2((float(x)-31.5)/31.5,(float(y)-31.5)/31.5).length()
			image.set_pixel(x,y,Color(0.015,0.035,0.02,0.52*pow(maxf(0.0,1.0-d),1.6)))
	return ImageTexture.create_from_image(image)

func build(pockets:Array):
	wood=mat(Color.WHITE,0.29,0.0)
	wood.albedo_texture=grain(Color("382016"),Color("925535"),true)
	cloth=mat(Color.WHITE,0.97)
	cloth.albedo_texture=grain(Color("12613d"),Color("237c4e"),false)
	cloth.uv1_scale=Vector3(4,4,4)
	rubber=mat(Color("125536"),0.84)
	brass=mat(Color("c9a66c"),0.32,0.65)
	dark=mat(Color("080e10"),0.86)
	shadow_material=mat(Color.WHITE,1.0)
	shadow_material.albedo_texture=make_shadow_texture()
	shadow_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_material.no_depth_test=false
	var env=WorldEnvironment.new()
	var environment=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("111821")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("c9d7e7")
	environment.ambient_light_energy=0.46
	env.environment=environment
	add_child(env)
	var light=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-67,-24,0)
	light.light_energy=0.92
	light.light_color=Color("fff1d9")
	light.shadow_enabled=true
	light.directional_shadow_max_distance=12.0
	light.shadow_bias=0.025
	add_child(light)
	for x in [-1.12,1.12]:
		var lamp=OmniLight3D.new()
		lamp.position=Vector3(x,2.15,0.20)
		lamp.omni_range=5.0
		lamp.light_energy=0.82
		lamp.light_color=Color("ecf5ff")
		add_child(lamp)
	var rim=OmniLight3D.new()
	rim.position=Vector3(0,1.0,-2.4)
	rim.omni_range=5.5
	rim.light_energy=0.65
	rim.light_color=Color("8ca8df")
	add_child(rim)
	# Full-height table cabinet, slate, fine rails, leg assemblies.
	box(Vector3(0,-0.16,0),Vector3(3.91,0.25,2.12),wood)
	box(Vector3(0,-0.31,0),Vector3(3.73,0.12,1.98),wood)
	box(Vector3(0,-0.245,0),Vector3(3.94,0.027,2.14),brass)
	box(Vector3(0,-0.035,0),Vector3(2.0*L,0.07,2.0*W),cloth)
	for x in [-1.53,-0.52,0.52,1.53]:
		for z in [-0.78,0.78]:
			cyl(Vector3(x,-0.48,z),0.108,0.09,0.27,wood)
			cyl(Vector3(x,-0.66,z),0.064,0.095,0.17,wood)
			cyl(Vector3(x,-0.775,z),0.106,0.11,0.055,wood)
			cyl(Vector3(x,-0.80,z),0.104,0.104,0.025,brass)
	for side in [-1,1]:
		for x in [-0.90,0.90]:
			rail(Vector3(x,0,side*(W+0.07)),1.64,side,false)
		rail(Vector3(side*(L+0.07),0,0),1.58,side,true)
	for pocket in pockets:
		var at=Vector3(pocket.x,0.004,pocket.y)
		cyl(at,0.067,0.067,0.007,dark)
		# A dark well and a shallow leather collar; keep the physics mouth open.
		var collar=TorusMesh.new()
		collar.inner_radius=0.059
		collar.outer_radius=0.078
		collar.rings=32
		collar.ring_segments=12
		mesh_node(collar,at+Vector3(0,0.008,0),mat(Color("30251d"),0.66))
		cyl(at+Vector3(0,-0.16,0),0.073,0.042,0.20,dark)
		var cap=box(Vector3(pocket.x+signf(pocket.x)*0.045,-0.07,pocket.y+signf(pocket.y)*0.065),Vector3(0.14,0.095,0.13),brass)
		cap.rotation.y=0.12*signf(pocket.x)*signf(pocket.y)
	var marking=mat(Color("d3e2cc"),0.9)
	box(Vector3(-1.05,0.0015,0),Vector3(0.0025,0.001,1.72),marking)
	# A continuous D arc, rather than visible individual dots.
	for j in range(72):
		var angle=PI*0.5+PI*(float(j)+0.5)/72.0
		var point=Vector3(-1.05+cos(angle)*0.292,0.0016,sin(angle)*0.292)
		var segment=box(point,Vector3(0.0135,0.001,0.0026),marking)
		segment.rotation.y=-angle-PI*0.5
	for point in [Vector2(-1.05,0.29),Vector2(-1.05,-0.29),Vector2(-1.05,0),Vector2.ZERO,Vector2(0.89,0),Vector2(1.46,0)]:
		cyl(Vector3(point.x,0.001,point.y),0.0037,0.0037,0.001,marking)
	build_venue()
	build_cue()
	camera=Camera3D.new()
	add_child(camera)
	camera.current=true
	set_camera(0)

func rail(p:Vector3,length:float,side:int,ends:bool):
	var root=Node3D.new()
	add_child(root)
	root.position=p
	if ends: root.rotation.y=PI*0.5
	# Local +Z points away from the table on the positive side.
	box(Vector3(0,-0.035,side*0.068),Vector3(length,0.14,0.15),wood,root)
	box(Vector3(0,0.051,side*0.067),Vector3(length,0.026,0.14),wood,root)
	box(Vector3(0,0.025,side*0.132),Vector3(length,0.015,0.009),brass,root)
	# Extruded trapezoid cushion with an actual sloped face.
	var verts=PackedVector3Array()
	var cross=[Vector2(-0.070*side,0.018),Vector2(-0.037*side,0.065),Vector2(0.014*side,0.065),Vector2(0.014*side,0.0)]
	for j in range(4):
		var a:Vector2=cross[j]
		var b:Vector2=cross[(j+1)%4]
		var p0=Vector3(-length/2.0,a.y,a.x)
		var p1=Vector3(length/2.0,a.y,a.x)
		var p2=Vector3(length/2.0,b.y,b.x)
		var p3=Vector3(-length/2.0,b.y,b.x)
		verts.append_array(PackedVector3Array([p0,p1,p2,p0,p2,p3]))
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in verts: st.add_vertex(v)
	st.generate_normals()
	var cushion_material=rubber.duplicate() as StandardMaterial3D
	cushion_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh_node(st.commit(),Vector3.ZERO,cushion_material,root)

func signage(value:String,p:Vector3,size:int,color:Color):
	var label=Label3D.new()
	label.text=value
	label.font_size=size
	label.pixel_size=0.003
	label.modulate=color
	label.outline_size=0
	label.no_depth_test=false
	add_child(label)
	label.position=p

func build_venue():
	var carpet=mat(Color("19242e"),0.95)
	carpet.albedo_texture=grain(Color("b1b5b9"),Color("e4e6e9"),false)
	carpet.uv1_scale=Vector3(12,12,12)
	box(Vector3(0,-0.85,0),Vector3(15,0.07,12),carpet)
	var stage=mat(Color("253b41"),0.85)
	box(Vector3(0,-0.835,0),Vector3(5.2,0.04,3.25),stage)
	var border=mat(Color("3e7771"),0.65)
	for z in [-1.65,1.65]: box(Vector3(0,-0.81,z),Vector3(5.2,0.016,0.035),border)
	var navy=mat(Color("192833"),0.75)
	var panel=mat(Color("102226"),0.65)
	for x in [-2.25,0,2.25]:
		box(Vector3(x,-0.43,-2.05),Vector3(2.18,0.77,0.12),panel)
		box(Vector3(x,-0.033,-2.0),Vector3(2.18,0.035,0.10),brass)
	signage("H E A R N",Vector3(0,-0.30,-1.978),74,Color("d9b677"))
	signage("S N O O K E R   T O U R",Vector3(0,-0.55,-1.978),35,Color("b8e4d7"))
	signage("WORLD  TOUR",Vector3(-2.2,-0.41,-1.978),42,Color("b8d7ce"))
	signage("CHAMPIONSHIP",Vector3(2.2,-0.41,-1.978),42,Color("b8d7ce"))
	# Tiered stands and stylised audience silhouettes; instanced geometry.
	var seat=BoxMesh.new()
	seat.size=Vector3(0.35,0.36,0.28)
	var head=SphereMesh.new()
	head.radius=0.085
	head.height=0.17
	head.radial_segments=12
	head.rings=6
	var torso=CapsuleMesh.new()
	torso.radius=0.15
	torso.height=0.37
	torso.radial_segments=12
	torso.rings=4
	var seat_positions:Array[Vector3]=[]
	var head_positions:Array[Vector3]=[]
	var torso_positions:Array[Vector3]=[]
	var palette:Array[Color]=[]
	var rand=RandomNumberGenerator.new()
	rand.seed=8493
	for tier in range(3):
		var z=-2.6-float(tier)*0.58
		var y=-0.69+float(tier)*0.28
		box(Vector3(0,y-0.18,z),Vector3(7.7,0.34,0.58),navy)
		for j in range(18):
			var x=(float(j)-8.5)*0.42
			seat_positions.append(Vector3(x,y+0.15,z-0.12))
			if rand.randf()<0.76:
				head_positions.append(Vector3(x,y+0.60,z))
				torso_positions.append(Vector3(x,y+0.37,z))
				palette.append([Color("344b62"),Color("51494b"),Color("3c4d48"),Color("6b6d74")][rand.randi_range(0,3)])
	instances(seat,seat_positions,mat(Color("283f52"),0.84))
	instances(head,head_positions,mat(Color("a58b79"),0.9))
	instances(torso,torso_positions,mat(Color.WHITE,0.9),palette)
	# Side walls and architectural light strips, visible from lower cameras.
	box(Vector3(0,0.78,-4.55),Vector3(12,3.4,0.22),navy)
	for x in [-4.6,4.6]:
		box(Vector3(x,0.5,-1.4),Vector3(0.18,3.0,6.1),navy)
	var strip=mat(Color("9bbcd0"),0.55)
	strip.emission_enabled=true
	strip.emission=Color("547a9a")
	strip.emission_energy_multiplier=0.7
	box(Vector3(0,1.5,-4.40),Vector3(8.7,0.035,0.035),strip)
	# Player chairs alongside the table.
	for x in [-2.24,2.24]:
		box(Vector3(x,-0.54,0.20),Vector3(0.36,0.10,0.40),navy)
		box(Vector3(x,-0.30,0.40),Vector3(0.36,0.38,0.10),navy)
		for dx in [-0.13,0.13]:
			for dz in [-0.13,0.13]:
				cyl(Vector3(x+dx,-0.70,0.20+dz),0.016,0.016,0.26,brass)

func instances(mesh:Mesh,positions:Array[Vector3],m:Material,colors:Array[Color]=[]):
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=not colors.is_empty()
	if not colors.is_empty() and m is StandardMaterial3D: m.vertex_color_use_as_albedo=true
	mm.mesh=mesh
	mm.instance_count=positions.size()
	for i in range(positions.size()):
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,positions[i]))
		if not colors.is_empty(): mm.set_instance_color(i,colors[i])
	var n=MultiMeshInstance3D.new()
	n.multimesh=mm
	n.material_override=m
	add_child(n)

func make_ball(color:Color)->MeshInstance3D:
	var m=mat(color,0.13,0.0)
	var mesh=SphereMesh.new()
	mesh.radius=R
	mesh.height=2*R
	mesh.radial_segments=40
	mesh.rings=24
	var ball=mesh_node(mesh,Vector3.ZERO,m)
	var plane=PlaneMesh.new()
	plane.size=Vector2(0.115,0.115)
	var shadow=mesh_node(plane,Vector3(0,0.0025,0),shadow_material)
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadows.append(shadow)
	return ball

func sync_ball(i:int,p:Vector2,live:bool):
	if i>=shadows.size(): return
	shadows[i].visible=live
	shadows[i].position=Vector3(p.x,0.0025,p.y)

func build_cue():
	cue=Node3D.new()
	add_child(cue)
	var maple=mat(Color("d3b17e"),0.38)
	var ebony=mat(Color("34231a"),0.26)
	var shaft=cyl(Vector3(0,0,-0.49),0.005,0.009,0.90,maple,cue)
	shaft.rotation.x=PI*0.5
	var butt=cyl(Vector3(0,0,-1.18),0.009,0.015,0.48,ebony,cue)
	butt.rotation.x=PI*0.5
	var tip=cyl(Vector3(0,0,-0.028),0.0048,0.0048,0.013,mat(Color("5082a6"),0.85),cue)
	tip.rotation.x=PI*0.5
	var ferrule=cyl(Vector3(0,0,-0.04),0.005,0.005,0.018,mat(Color("e5dfc6"),0.35),cue)
	ferrule.rotation.x=PI*0.5
	cue.visible=false

func show_stroke(p:Vector2,direction:Vector2,play_speed:float):
	cue_origin=Vector3(p.x,R+0.004,p.y)
	cue_direction=direction.normalized()
	cue_age=0.0
	cue_duration=0.30/sqrt(maxf(1.0,play_speed))
	cue.visible=play_speed<=8.0
	cue.rotation.y=atan2(cue_direction.x,cue_direction.y)
	cue.position=cue_origin-Vector3(cue_direction.x,0,cue_direction.y)*0.02

func animate_stroke(delta:float):
	if not cue.visible: return
	cue_age+=delta
	var fraction=cue_age/maxf(0.01,cue_duration)
	if fraction>=1.0:
		cue.visible=false
		return
	var retract=0.015+0.15*fraction
	cue.position=cue_origin-Vector3(cue_direction.x,0,cue_direction.y)*retract

func set_camera(index:int):
	camera_mode=index%camera_names.size()
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	match camera_mode:
		0:
			camera.position=Vector3(0.20,2.55,3.35)
			camera.fov=40.0
			camera.look_at(Vector3(0,-0.18,0),Vector3.UP)
		1:
			camera.position=Vector3(3.25,2.40,3.00)
			camera.fov=40.0
			camera.look_at(Vector3(0,-0.15,0),Vector3.UP)
		2:
			camera.projection=Camera3D.PROJECTION_ORTHOGONAL
			camera.size=3.45
			camera.position=Vector3(0,5.2,0.01)
			camera.look_at(Vector3.ZERO,Vector3.UP)
		3:
			camera.position=Vector3(-2.75,1.45,3.75)
			camera.fov=43.0
			camera.look_at(Vector3(0,-0.14,0),Vector3.UP)
