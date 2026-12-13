extends SceneTree
## Offline procedural skin pigment, relief and roughness. Each map covers
## 18 cm in the head's local space and follows the undeformed facial landmarks.
## godot --headless --path game --script ../art/tools/complexion.gd
const Cast = preload("res://characters/visuals/cast.gd")
const SIZE := 448
const FOLDER := "res://characters/faces/skin/"
# Albedo under neutral light, characteristic mole (millimetres), old crease or scar.
const FEATURES := {
	"Mara": ["87523e", Vector3(-38,65,1.32), Vector2.ZERO],
	"Iven": ["d1a081", Vector3(51,76,1.45), Vector2(-48,76)],
	"Tova": ["c79370", Vector3(29,53,1.05), Vector2(47,75)],
	"Runa": ["a36a50", Vector3(-45,83,1.49), Vector2.ZERO],
	"Edda": ["674437", Vector3(32,73,1.55), Vector2(-52,69)],
	"Liv": ["e2b9a2", Vector3(-25,46,1.28), Vector2.ZERO],
	"Nils": ["ae7652", Vector3(36,83,1.57), Vector2(-40,65)],
	"Signe": ["9c664d", Vector3(46,71,1.12), Vector2.ZERO],
	"Kari": ["98674d", Vector3(-51,73,1.25), Vector2.ZERO],
	"Astrid": ["774134", Vector3(-30,58,1.43), Vector2(50,78)],
	"Oskar": ["886447", Vector3(-41,62,1.24), Vector2(43,81)],
	"Soren": ["ce9374", Vector3(38,65,1.36), Vector2.ZERO],
}
func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	for id: String in FEATURES:
		bake(id)
	quit()

func bake(id: String) -> void:
	var face: Array = Cast.PEOPLE[id]
	var age: float = face[6]
	var beard: float = face[5]
	var freckles: float = face[3]
	var cold: float = face[4]
	var mole: Vector3 = FEATURES[id][1]
	var scar: Vector2 = FEATURES[id][2]
	var base := Color(FEATURES[id][0])
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var pigment := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	var relief := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	var heights := PackedFloat32Array()
	heights.resize(SIZE*SIZE)
	var mottling := FastNoiseLite.new()
	mottling.seed = id.hash()
	mottling.frequency = 0.107
	mottling.fractal_octaves = 4
	var fibers := FastNoiseLite.new()
	fibers.seed = id.hash()+15
	fibers.frequency = .75
	fibers.fractal_octaves = 2
	var tilt := rng.randf_range(-.1,.14)
	var eye_width := rng.randf_range(29.,33.)
	for j in SIZE:
		var y := 159. - (j+.5)*180./SIZE
		for i in SIZE:
			var x := (i+.5)*180./SIZE-90.
			var a := absf(x)
			var local_y := y + tilt*(a-32.) + .76*sin(.084*x)
			var noise := mottling.get_noise_2d(x,y)
			var pores := fibers.get_noise_2d(x,y)
			var fine := rng.randf_range(-1.,1.)
			var cheek := exp(-pow((a-42.)/25.,2)-pow((y-75.)/18.,2))
			var nose := exp(-pow(x/17.,2)-pow((y-70.)/12.,2))
			var eye := exp(-pow((a-eye_width)/18.,2)-pow((local_y-101.)/12.,2))
			var groove := .0
			var wrinkle := local_y - 93. + 5.*sin((a-16.)*.121)
			groove += (.35+age)*exp(-pow((a-30.)/15.,2)-pow((wrinkle+noise*.54)/1.26,2))
			groove += age*exp(-pow((a-32.)/12.,2)-pow((wrinkle+3.1+noise)/.52,2))
			var fold := a-17.-.47*(62.-y)+.0027*pow(62.-y,2)+noise*.75
			groove += age*exp(-pow(fold/1.5,2)-pow((y-47.)/16.,2))
			if a>41. and y>80.:
				for slope: float in [.29,.56,-.11]:
					groove += age*exp(-pow((a-50.)/7.,2)-pow((local_y-102.+(a-43.)*slope+noise)/.49,2))
			if y>121.:
				groove += age*exp(-pow((y-133.)/8.,2)-pow(x/36.,2))*pow(.5+.5*sin(y*1.14+noise*.74+cos(x*.14)),10)
			var scar_line := 0.
			if scar.x != 0.:
				var dy := y-scar.y
				scar_line = exp(-pow((x-scar.x+.45*dy+noise*.85)/.74,2)-pow(dy/10.,2))
			var spot := 1.-smoothstep(.4,1.23,Vector2(x-mole.x,y-mole.y).length()/mole.z)
			var blush := cold*(cheek*.7 + nose*.47)*(.8+noise*.44)
			var hairline := smoothstep(3.,46.,a)
			var stubble := beard*(1.-smoothstep(9.+46.*hairline,22.+56.*hairline,y))
			var tint := base*(1.+noise*.12+pores*.074+fine*.023-.13*eye-.135*groove-.43*spot+.18*scar_line)
			tint *= Color(1.+.074*blush,1.-.173*blush,1.-.085*blush)
			tint = tint.lerp(Color("3f3838"),stubble*(.38+.27*fine+.33*pores))
			pigment.set_pixel(i,j,tint)
			heights[j*SIZE+i]=(.09+.047*age)*pores+.028*fine-.112*groove-.083*scar_line+.031*spot
	# Random, clustered freckles with individual sizes and soft edges.
	for k in int(650.*freckles+97.*age):
		var cx := roundi(SIZE*.5 + rng.randfn(0.,84.))
		var cy := roundi(SIZE*.46 + rng.randfn(0.,19.+24.*age))
		var radius := rng.randf_range(1.,3.5)
		var strength := rng.randf_range(.09,.41)
		for j in range(maxi(0,cy-4),mini(SIZE,cy+5)):
			for i in range(maxi(0,cx-4),mini(SIZE,cx+5)):
				var spot := 1.-smoothstep(.07,1.,Vector2(i-cx,j-cy).length()/radius)
				pigment.set_pixel(i,j,pigment.get_pixel(i,j)*(1.-strength*spot))
	for j in SIZE:
		for i in SIZE:
			var n := j*SIZE+i
			var dx := heights[mini(n+1,heights.size()-1)] - heights[maxi(n-1,0)]
			var dy := heights[mini(n+SIZE,heights.size()-1)] - heights[maxi(n-SIZE,0)]
			var roughness := .54+.11*age+.15*absf(i*2./SIZE-1.)+heights[n]
			relief.set_pixel(i,j, Color(.5-dx,.5+dy,roughness))
	var path := FOLDER + id.to_lower()
	if pigment.save_png(path+".png") != OK or relief.save_png(path+"_relief.png") != OK:
		push_error(path)
		quit(1)
	print("Baked ",id)
