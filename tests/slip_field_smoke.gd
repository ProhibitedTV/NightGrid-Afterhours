extends SceneTree

const Bay=preload("res://scripts/slip_basin.gd")

func _initialize() -> void:
	verify()
	quit()

static func verify() -> void:
	var a:=Bay.new()
	var b:=Bay.new()
	var face:=Bay.Face.new()
	var sites:=[Vector3(73,0,-318),Vector3(112,0,-333)]
	var catches:=[0,0]
	var open:=[false,false]
	var min_height:=1.
	var max_height:=-1.
	for tick in 1800:
		a.advance(1./60.)
		b.advance(1./120.)
		b.advance(1./120.)
		for index in 2:
			var at: Vector3=sites[index]
			a.sample(at,face)
			assert(absf(face.height-Bay.SEA-b.lift(at))<.0001)
			assert(face.direction.z>.9 and face.speed>3. and face.speed<9.)
			var gradient:=(a.lift(at+Vector3.BACK*.02)-a.lift(at-Vector3.BACK*.02))/.04
			assert(absf(face.slope.z-gradient)<.002)
			min_height=minf(min_height,face.height)
			max_height=maxf(max_height,face.height)
			var ready:=Bay.takeoff(face,Vector3.BACK,2.)
			if ready and not open[index]:
				catches[index]+=1
			open[index]=ready
			assert(not Bay.takeoff(face,Vector3.FORWARD,3.))
			assert(not Bay.takeoff(face,Vector3.BACK,0.))
		a.sample(Bay.berth("jet"),face)
		assert(absf(face.height-Bay.SEA)<.065 and not Bay.takeoff(face,Vector3.BACK,3.))
	assert(catches[0]>=5 and catches[1]>=5)
	assert(max_height-min_height>1.4)
	a.time=Bay.CLOCK-.00001
	var before:=a.lift(sites[0])
	a.advance(.00002)
	assert(absf(before-a.lift(sites[0]))<.001)
	# Verify depth and wind boundaries, continuous ramp runup and wake support.
	var ramp:=Vector3(51.,0.,Bay.RAMP_Z)
	assert(is_equal_approx(Bay.depth(ramp),.283))
	assert(Bay.depth(Vector3(149.,0.,-322.))==0.)
	assert(Bay.depth(Vector3(113.,0.,-380.1))==0.)
	a.time=2.
	b.time=a.time
	for tick in 180:
		a.sea_state("storm",1./60.)
		b.sea_state("storm",1./120.)
		b.sea_state("storm",1./120.)
		assert(absf(a.lift(ramp)-b.lift(ramp))<.0001)
	assert(a.wind==1. and absf(a.runup(ramp))>.001)
	assert(a.runup(ramp+Vector3.BACK*3.)==0.)
	var transom:=Vector3(85.,0.,-326.)
	var cusp:=transom+Vector3.BACK*6.+Vector3.RIGHT*(.35355*6.+.34*2.)
	var undisturbed:=a.lift(cusp)
	a.set_wash(transom,Vector3.BACK,2.,1.)
	assert(a.lift(cusp)>undisturbed+.065)
	assert(a.wash(transom+Vector3.FORWARD)==0.)
	assert(a.wash(transom+Vector3.BACK*26.)==0.)
	a.set_wash(transom,Vector3.BACK,2.,0.)
	assert(is_equal_approx(a.lift(cusp),undisturbed))
	print("SLIP FIELD PASS windows ",catches," height ",min_height," to ",max_height)
