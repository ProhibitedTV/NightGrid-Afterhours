extends "res://tests/first_shift_smoke.gd"
## Uses the real referral, courier handoff, journal controls and civic addresses.
## Positions are fixtures. Pay, chapter transitions and dispatch are live.
const Case = preload("res://scripts/payroll_case.gd")
const Ledger = preload("res://scripts/progression_ledger.gd")
const Reputation = preload("res://scripts/scene_reputation.gd")
var menu
var session
var capture := ""
var failed := false

func expect(ok: bool, what: String) -> bool:
	if not ok:
		failed = true
		push_error("PAYROLL: "+what)
	return ok

func boot() -> void:
	session.boot_menu_shown = true
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	menu = world.game_menu
	menu.hide_for_game()
	world.day_night.paused = true
	world.day_night.set_hour(14.0)
	world.civic_services.set_hour(14.0)
	world.venue_system.set_hour(14.0)

func page() -> void:
	menu.open_journal(world._journal_context())

func press(action: String) -> bool:
	var key: String = "payroll_"+world.payroll.step+"_"+action
	var btn := menu.get_buttons().get(key) as Button
	if not expect(is_instance_valid(btn) and not btn.disabled and btn.focus_mode == Control.FOCUS_ALL,"unavailable "+key):
		return false
	btn.pressed.emit()
	return true

func visit(site: String) -> void:
	menu.hide_for_game()
	world.player.global_position = world.civic_services.position_for(site)
	world.city_details.set_focus(world.player.global_position)
	world._snap_camera()
	page()

func still(label: String) -> void:
	if capture.is_empty():
		return
	for i in 4:
		await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png(capture.path_join(label+".png"))==OK,label)

func branches() -> void:
	for ally in Case.ALLIES:
		var ledger := Ledger.new()
		var file := Case.new()
		expect(file.advance("start","",false,ledger)=="invalid","referral required")
		ledger.credit_once("story:night_shift_contact",100)
		for target in [["start",""],["collect","freight_control"],["read","harbor_library"]]:
			expect(file.advance(target[0],target[1],false,ledger)==target[0],"first chain")
		ledger.set_balance(Ledger.MAX_CASH)
		expect(file.advance(ally,"",false,ledger)=="blocked" and file.partner=="" and file.step=="choose","choice rollback")
		ledger.set_balance(0)
		expect(file.advance(ally,"",false,ledger)=="allied" and ledger.balance==70,"signed")
		var place: String = Case.ALLIES[ally].site
		expect(file.site()==place and Reputation.scores(ledger)[ally]==20,"alliance destination and reputation")
		expect(file.advance(ally,"",false,ledger)=="invalid","second choice rejected")
		for target in [["accept",place],["verify","dock_watch"],["stamp","power_annex"],["pickup","dock_watch"]]:
			expect(file.advance(target[0],target[1],false,ledger)==target[0],"signed release")
		ledger.set_balance(Ledger.MAX_CASH)
		expect(file.advance("deliver",place,false,ledger)=="blocked" and file.step=="handoff","final rollback")
		ledger.set_balance(70)
		expect(file.advance("deliver",place,false,ledger)=="deliver" and file.step=="complete","finish")
		expect(file.advance("deliver",place,false,ledger)=="invalid" and ledger.balance==190,"exact payment")
		expect(Reputation.scores(ledger)[ally]==50 and file.note()==Case.ALLIES[ally].ending,"specific aftermath")

func _run() -> void:
	session = root.get_node("GameSession")
	capture = OS.get_environment("NIGHTGRID_PAYROLL_CAPTURE")
	if not capture.is_empty() and (DisplayServer.get_name()=="headless" or not capture.is_absolute_path() or DirAccess.make_dir_recursive_absolute(capture)!=OK):
		quit(1)
		return
	branches()
	boot()
	await process_frame
	world._accept_opening()
	if not talk_to_mara():
		return
	world.player.global_position = world.venue_system.venue_position("moon_noodles")
	world._use_nearby()
	world.player.global_position = world.civic_services.position_for("freight_control")
	world._use_nearby()
	if not talk_to_mara() or not expect(world.story_mission.status=="complete","referral receipt"):
		quit(1)
		return
	var before: int = world.cash
	var legacy: Dictionary = session.make_snapshot(world._capture_snapshot())
	legacy.erase("payroll_case")
	expect(session.is_valid_snapshot(legacy),"old campaign slot")
	page()
	press("start")
	world._on_menu_action("payroll_waybill_collect")
	expect(world.payroll.step=="waybill","remote contact")
	menu.hide_for_game()
	world._open_phone(false)
	menu._choice("phone_app_opportunities")
	var case_route := "phone_route_contract:"+Case.ID
	expect(menu.get_buttons().has(case_route),"phone case route")
	menu._choice(case_route)
	expect(world.payroll.guided and menu.screen != "phone","case pin")
	visit("freight_control")
	press("collect")
	expect(world.world_audio.get("_last_event")=="PICKUP","paper cue")
	var reading: Vector3 = world.civic_services.position_for("harbor_library")
	expect(world.navigation_waypoint==Vector2(reading.x,reading.z),"next waypoint")
	press("abandon")
	expect(world.navigation_waypoint==null and world.payroll.step=="abandoned","case pin removed")
	press("retry")
	press("collect")
	world.civic_services.set_hour(3.)
	visit("harbor_library")
	expect(not menu.get_buttons().has("payroll_ledger_read"),"closed contact")
	world.civic_services.set_hour(14.)
	page()
	press("read")
	var choice: Button = menu.get_buttons()["payroll_choose_community"]
	await process_frame
	choice.grab_focus()
	await process_frame
	for direction in [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_UP]:
		var arrow := InputEventJoypadButton.new()
		arrow.button_index = direction
		arrow.pressed = true
		Input.parse_input_event(arrow)
		Input.flush_buffered_events()
		arrow = arrow.duplicate()
		arrow.pressed = false
		Input.parse_input_event(arrow)
		Input.flush_buffered_events()
		await process_frame
		var expected := "music" if direction == JOY_BUTTON_DPAD_DOWN else "community"
		expect(root.gui_get_focus_owner()==menu.get_buttons()["payroll_choose_"+expected],"controller choice focus "+expected+" got "+str(root.gui_get_focus_owner()))
	await still("choice")
	press("community")
	world._on_menu_action("payroll_choose_underground")
	expect(world.payroll.partner=="community" and world.cash==before+70,"stale alternate choice")
	expect(world.world_audio.get("_last_event")=="DELIVERY","signing cue")
	expect(world._payroll_page().note.contains("Recognized"),"partner job unlocked")
	press("route")
	var path := "user://tests/waybill-%d.json"%OS.get_process_id()
	if not expect(session.save_snapshot_to(world._capture_snapshot(),path),"disk checkpoint"):
		quit(1)
		return
	var saved: Dictionary = session.read_snapshot_from(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for edit in [{"step":"complete"},{"partner":"music"},{"version":2},{"guided":1},{"step":"bad"}]:
		var bad := saved.duplicate(true)
		bad.payroll_case.merge(edit,true)
		expect(not session.is_valid_snapshot(bad),"invalid checkpoint "+str(edit))
	var forged := saved.duplicate(true)
	forged.erase("payroll_case")
	expect(not session.is_valid_snapshot(forged),"orphaned receipt")
	forged=saved.duplicate(true)
	forged.progression.receipts.append("payroll:ally:missing")
	expect(not session.is_valid_snapshot(forged),"unknown case receipt")
	forged=saved.duplicate(true)
	forged.navigation_waypoint=[1,2]
	expect(not session.is_valid_snapshot(forged),"conflicting routes")
	world.queue_free()
	await process_frame
	session.pending_restore=saved.duplicate(true)
	boot()
	await process_frame
	var partner: Vector3 = world.civic_services.position_for("union_supply")
	expect(world.payroll.step=="commission" and world.cash==before+70 and world.navigation_waypoint==Vector2(partner.x,partner.z),"restore and reacquire")
	var pin := Vector2(11,22)
	world.set_navigation_waypoint(pin,false)
	visit("union_supply")
	press("accept")
	visit("dock_watch")
	await still("choice-of-release")
	press("take")
	expect(world.payroll.step=="escape" and world.heat>=1.0 and world.wanted.last_reason=="THEFT" and not world.dispatch.active.is_empty(),"witnessed removal")
	visit("union_supply")
	world._on_menu_action("payroll_escape_deliver")
	expect(world.cash==before+70 and world.payroll.step=="escape","pursuit blocks delivery")
	menu.hide_for_game()
	world._respawn()
	expect(world.payroll.step=="failed" and world.payroll.partner=="community","recovery keeps ally")
	page()
	press("retry")
	visit("union_supply")
	press("accept")
	visit("dock_watch")
	press("take")
	world.heat=world.wanted.decay(world.heat,25.)
	visit("union_supply")
	press("deliver")
	expect(world.payroll.step=="complete" and world.cash==before+90,"recovery charge and no repeat signing")
	menu.hide_for_game()
	world._apply_snapshot(saved)
	world.set_navigation_waypoint(pin,false)
	visit("union_supply")
	press("accept")
	visit("dock_watch")
	press("verify")
	visit("power_annex")
	press("stamp")
	visit("dock_watch")
	press("pickup")
	visit("union_supply")
	press("deliver")
	world._on_menu_action("payroll_handoff_deliver")
	expect(world.cash==before+190 and world.heat==0 and world.navigation_waypoint==pin,"lawful branch, exact payout, manual pin")
	expect(world._payroll_page().note.contains(Case.ALLIES.community.reply),"respected reply")
	await still("aftermath")
	menu.hide_for_game()
	var final_save: Dictionary = session.make_snapshot(world._capture_snapshot())
	expect(session.is_valid_snapshot(final_save),"complete save")
	world._apply_snapshot(final_save)
	expect(world.payroll.step=="complete" and world.payroll.actions(true,false).is_empty(),"no reward replay")
	world._apply_snapshot(legacy)
	expect(world.payroll.step=="offer" and world.payroll.partner=="","legacy restore clears future")
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	print("PAYROLL CASE ","FAIL" if failed else "PASS")
	quit(1 if failed else 0)
