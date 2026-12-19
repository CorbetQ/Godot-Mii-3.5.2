extends SceneTree

const S=preload("res://scripts/share_music.gd")
const A=S.CHOICE
const B=S.CONFIG
const C=S.READING
var errors=[]

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok:
		printerr("Share audio: ",msg)
		errors.append(msg)

func run():
	for row in [["Partage",0,"",A],["Partage",1,"",A],["Partage",2,"",C],["Partage",3,"",B],
			["Partage",4,"",C],["Partage",5,"",A],["Partage",5,"edit",B],["Partage",6,"",B],
			["Partage",6,"result",C],["Wi-Fi local",0,"host",C],["Wi-Fi local",0,"result",C],
			["Wi-Fi local",0,"preview",B],["Wi-Fi local",0,"moving",B],["Wi-Fi local",0,"scan",B],
			["Wi-Fi local",0,"pair",B],["QR animation",0,"list",B],["QR animation",0,"code",C],
			["QR animation",0,"preview",C],["Choisir un Mii",0,"Partage",B],["Couture",0,"code",C],
			["PlazaPass",0,"incoming",C],["Importation",0,"backup",0],["Atelier",0,"",0]]:
		check(S.decide(row[0],row[1],row[2])==row[3],str(row))
	check(S.decide("Partage",1,"",-1,false,true)==B,"active scan")
	check(S.decide("Partage",5,"edit",0)==C,"guide")
	check(S.decide("Partage",0,"",-1,true)==C,"visible code")
	check(S.map_frame(720000,S.FAST,S.SLOW)==960000 and S.map_frame(3792000,S.SLOW,S.FAST)==2844000,"phase")
	for n in [0,1,S.FAST-1,S.FAST-22500,9*S.FAST+7]:
		var start=S.start_frame(n,S.FAST,S.SLOW)
		check((start+3840)%S.SLOW==S.map_frame(n+3840,S.FAST,S.SLOW),"midpoint")
	var player=S.new()
	root.add_child(player)
	player.request(C)
	var limit=Time.get_ticks_msec()+6000
	while not player.slow.playing and Time.get_ticks_msec()<limit: await process_frame
	check(player.slow.playing and not player.fast.playing,"direct C")
	for dest in [A,B,C,B,A,C]:
		var id=player.fast.get_stream_playback() if player.fast.playing else null
		player.request(dest)
		var old=player.since
		player.request(dest)
		check(old==player.since,"idempotent")
		if id and dest!=C:
			check(id==player.fast.get_stream_playback() and old%11250==0,"continuous eighth")
		limit=Time.get_ticks_msec()+3000
		while player.span and Time.get_ticks_msec()<limit: await process_frame
		check(player.gains==S.MIXES[dest] and player.slow.playing==(dest==C) and player.fast.playing==(dest!=C),"fade to "+str(dest))
	player.request(B)
	await create_timer(.04).timeout
	for id in [C,B,C,A]: player.request(id)
	await create_timer(.48).timeout
	check(player.gains==S.MIXES[A] and not player.slow.playing,"rapid reversal")
	player.fast.seek(59.78)
	await create_timer(.04).timeout
	player.request(B)
	await create_timer(1.48).timeout
	check(not player.span and player.gains.z==1,"last beat")
	player.stop_all()
	player.queue_free()

	var ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var audio=ui.soundtrack
	var score=audio.sharing
	check(not score.requested and score.pending.is_empty(),"no unused bank at startup")
	ui.go("Partage")
	ui.go("Accueil")
	limit=Time.get_ticks_msec()+6000
	while not score.pending.is_empty() and Time.get_ticks_msec()<limit: await process_frame
	check(score.pending.is_empty() and not score.fast.playing and not score.slow.playing,"quiet cancellation during loading")
	ui.go("Partage")
	check(score.state==A and not audio.editor.active,"choice")
	ui.select_share(1)
	ui.audio_scanning=true
	audio.sync(ui)
	check(score.state==B,"active camera")
	ui.received("audio_cancel","")
	check(score.state==A,"cancel scan")
	ui.select_share(2)
	check(score.state==C,"display code")
	ui.navigate_back()
	check(score.state==A,"back")
	ui.link.open(ui)
	check(score.state==A,"console")
	ui.set_console_gender(1)
	check(score.state==B,"gender")
	ui.link.turn(ui,0)
	check(score.state==C,"notice")
	await process_frame
	var count=audio.sfx.count
	ui.link.turn(ui,1)
	await process_frame
	check(count==audio.sfx.count,"silent pagination")
	audio.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(score.suspended,"external PDF")
	ui.received("audio_focus","lost")
	audio.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(score.suspended,"focus still held")
	ui.received("audio_focus","gain")
	check(not score.suspended and score.state==C,"resume")
	ui.received("audio_focus","noisy")
	check(score.suspended,"unplug")
	audio.feedback("Retour")
	check(not score.suspended,"explicit input")
	ui.navigate_back()
	ui.navigate_back()
	check(score.state==B,"return from guide")
	ui.model_share.open(ui)
	check(score.state==B,"GLB settings")
	ui.model_share.failed=true
	audio.sync(ui)
	check(score.state==C,"final error")
	ui.db.settings.share_music=false
	ui.apply_preferences()
	check(not score.state and audio.enabled,"opt out")
	ui.db.settings.share_music=true
	ui.db.settings.music_level=0
	ui.db.settings.sounds_level=0
	ui.apply_preferences()
	audio.sfx.event("success")
	check(not score.state and not audio.sfx.playing and audio.sfx.queued=="","zero")
	ui.db.settings.music_level=80
	ui.apply_preferences()
	audio.monitor_movie(true)
	check(not score.state,"movie")
	audio.monitor_movie(false)
	ui.go("Accueil")
	check(not score.state and not audio.screen,"leave")
	ui.queue_free()
	await process_frame
	print("Share music failures: ",errors)
	quit(0 if errors.is_empty() else 1)
