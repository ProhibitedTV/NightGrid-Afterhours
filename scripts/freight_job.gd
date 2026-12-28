extends RefCounted
## Fixed road-side loading stops at existing civic warehouses.
const MAX_RUNS=100000
const RADIUS=5.5
const ROUTES=[
	{"from":"freight_control","to":"cold_storage","pickup":Vector2(-213.5,-170.75),"drop":Vector2(-192.5,119.25),"reward":65,"name":"Cold Chain transfer"},
	{"from":"cold_storage","to":"union_supply","pickup":Vector2(-192.5,119.25),"drop":Vector2(76.5,177.25),"reward":75,"name":"Cooperative supplies"},
	{"from":"union_supply","to":"freight_control","pickup":Vector2(76.5,177.25),"drop":Vector2(-213.5,-170.75),"reward":90,"name":"Return freight"}
]
var active:=false
var failure_reason := ""
var sequence:=0
var vehicle_id:=0
var route:Dictionary={}
var previous:=Vector2.ZERO
var meters:=0.0

static func offer(completed:int)->Dictionary:
	if completed<0 or completed>=MAX_RUNS:
		return {}
	return ROUTES[completed%ROUTES.size()].duplicate()

static func near_pickup(at: Vector2, completed: int) -> bool:
	return completed >= 0 and completed < MAX_RUNS and near(at, ROUTES[completed % ROUTES.size()].pickup)

static func near(at:Vector2,target:Vector2)->bool:
	return at.is_finite() and at.distance_to(target)<=RADIUS

func begin(completed:int,at:Vector2,id:int,condition:float,speed:float)->bool:
	var next:=offer(completed)
	if active or next.is_empty() or id<=0 or not near(at,next["pickup"]) or not roadworthy(condition,speed):
		return false
	active=true
	failure_reason=""
	sequence=completed+1
	vehicle_id=id
	route=next
	previous=at
	meters=0.0
	return true

## Current civilian Kestrel has a rear cabin, unlike the two-seat Cinder.
static func supports_vehicle(model_id:String,police:bool)->bool:
	return model_id.is_empty() and not police

static func roadworthy(condition:float,speed:float)->bool:
	return is_finite(condition) and condition>18.0 and is_finite(speed) and absf(speed)<=2.0

func cancel()->void:
	active=false
	vehicle_id=0
	route={}

func tick(at:Vector2,id:int,condition:float,delta:float)->bool:
	if not active:
		return false
	if id!=vehicle_id:
		failure_reason="Original vehicle required."
	elif not is_finite(condition) or condition<=18.0:
		failure_reason="Cargo vehicle is no longer roadworthy."
	elif not at.is_finite() or not is_finite(delta) or delta<=0.0 or delta>.1:
		failure_reason="Invalid trip update."
	elif at.distance_to(previous)>maxf(2.0,delta*100.0):
		failure_reason="Route interrupted by displacement."
	if not failure_reason.is_empty():
		cancel()
		return false
	meters+=at.distance_to(previous)
	previous=at
	return true

func ready_to_deliver(at:Vector2,id:int,condition:float,speed:float)->bool:
	return active and id==vehicle_id and roadworthy(condition,speed) and near(at,route["drop"]) and at.distance_to(previous)<=2.0 and meters>=Vector2(route["pickup"]).distance_to(route["drop"])-2.0*RADIUS
