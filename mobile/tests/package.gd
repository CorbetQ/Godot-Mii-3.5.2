extends SceneTree
# Inspect the built APK, independently of any assets available to the editor.
const Portrait=preload("res://scripts/portrait.gd")

func _initialize():
	var args=OS.get_cmdline_user_args()
	var apk=ZIPReader.new()
	if args.size()!=1 or apk.open(args[0])!=OK:
		printerr("Expected an APK path")
		quit(2)
		return
	var entries=apk.get_files()
	var failures=[]
	for file in Portrait.Catalog.HASHES:
		var path="assets/portraits/"+file
		if entries.count(path)!=1 or not Portrait.matches(file,apk.read_file(path)):
			failures.append(file)
	for group in ["island","face","hair","help","technical"]:
		var file="art/collection/"+group+".pack"
		var bytes=FileAccess.get_file_as_bytes("res://"+file)
		if bytes.is_empty() or apk.read_file("assets/"+file)!=bytes: failures.append(file)
	apk.close()
	print("APK portraits verified: ",Portrait.Catalog.HASHES.size()-failures.size()," / ",Portrait.Catalog.HASHES.size())
	if failures: printerr("Missing or altered portraits: ",failures.slice(0,5))
	quit(0 if failures.is_empty() else 1)
