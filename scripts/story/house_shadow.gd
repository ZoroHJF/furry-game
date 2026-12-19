extends RefCounted
## House1 scene after 踏上旅途1/4 is claimed. Lines stay in the dialog tables.


const MEET := "house_meet_01"
const DARK := "house_dark_01"
const AFTER := "house_after_01"
const SEAT := Vector2i(1, 1)

var host = null


func play() -> void:
	if host == null or not host.begin():
		return
	var ok := false
	if host.world() != null:
		ok = await host.play_surprise(["shadow"])
		if ok and host.alive():
			ok = await host.walk_beside_player("shadow")
		if ok and host.alive():
			ok = await host.await_story(MEET)
		if ok and host.alive():
			ok = await host.lead_player_to("shadow", SEAT)
		if ok and host.alive():
			host.set_dialog_over_fade(true)
			ok = await host.fade_screen(1.0)
		if ok and host.alive():
			ok = await host.await_story(DARK)
		if host.alive():
			ok = await host.fade_screen(0.0) and ok
			host.set_dialog_over_fade(false)
		if ok and host.alive():
			ok = await host.await_story(AFTER)
	if ok and host.alive():
		Game.set_flag("house_sore", 1)
	host.finish(ok, "house_shadow_done")
