extends SceneTree
## Exercise final render nodes after real stream-out and re-entry.
var failures := 0

func _initialize()->void:
	call_deferred("_run")

func _expect(value:bool, why:String)->void:
	if not value:
		failures+=1
		push_error(why)

func _run()->void:
	root.get_node("GameSession").set("boot_menu_shown",true)
	var world=preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.game_menu.hide_for_game()
	await process_frame
	# Keep gameplay focus and pedestrian leases from rewriting test focus.
	world.process_mode=Node.PROCESS_MODE_DISABLED
	var city:Node3D=world.city_details
	for lease in city.get("_pedestrian_reservations").keys():
		city.call("release_pedestrian_parcel",lease)
	# Dummy rendering cannot read back MultiMesh buffers. Exercise actual
	# transforms with the same test under Forward+.
	var readback:=DisplayServer.get_name()!="headless"
	var fixtures:={"Hydrant":0,"Outreach":0}
	for child in city.get_children():
		if not child is MultiMeshInstance3D: continue
		for label in fixtures:
			if str(child.name).begins_with(label+"Sector"):
				var m:MultiMesh=child.multimesh
				_expect(m.mesh is ArrayMesh and m.mesh.get_surface_count()<=3,"fixture material budget")
				for i in (m.instance_count if readback else 0):
					var p:=m.get_instance_transform(i).origin
					_expect(absf(p.x-snappedf(p.x,58.))>8. and absf(p.z-snappedf(p.z,58.))>8.,"fixture in carriageway")
					if maxf(absf(p.x),absf(p.z))<232.:
						_expect(is_equal_approx(p.y,.14),"fixture misses paving")
				fixtures[label]+=m.instance_count
	_expect(fixtures=={"Hydrant":25,"Outreach":41},"lost fixtures")
	for attempt in 2:
		city.call("set_focus",Vector3.ZERO)
		var backs:=city.find_children("RearServiceElevation","Node3D",true,false)
		_expect(backs.size()==2,"missing rear elevations")
		for rear in backs:
			var owner=rear.get_parent()
			var door:MeshInstance3D=rear.get_child(0)
			var levels:MultiMeshInstance3D=rear.get_child(1)
			_expect(door.mesh is ArrayMesh and door.mesh.get_surface_count()<=5,"dock mesh")
			_expect(is_equal_approx(door.position.z,owner.building_depth+.08),"rear datum")
			_expect(rear.find_children("*","CollisionObject3D",true,false).is_empty(),"decor changes collision")
			var stack:=levels.multimesh
			_expect(stack.instance_count>0 and stack.mesh is ArrayMesh,"missing rear stack")
			if readback:
				var last:=stack.get_instance_transform(stack.instance_count-1)*stack.mesh.get_aabb()
				_expect(absf(last.end.y-owner.building_height)<.02,"roof seam")
		_expect(city.find_children("MillStreetElevation","Node3D",true,false).size()==1,"mill side")
		_expect(city.find_children("*Street","MeshInstance3D",true,false).size()>=3,"flank coverage")
		if attempt==0:
			city.call("set_focus",Vector3(-205.,1.,-205.))
			await process_frame
			await process_frame
			_expect(city.find_children("RearServiceElevation","Node3D",true,false).is_empty(),"stale rear meshes")
	print("EXCHANGE RETURNS readback=",readback," fixtures=",fixtures," failures=",failures)
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	quit(int(failures>0))
