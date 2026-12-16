extends RefCounted

# A read-only view over the exact bytes used for sharing. Never round a
# number through a float or replace an escape sequence when saving a file.
const Map=preload("res://scripts/byte_map.gd")
const MAX_BYTES=1024*1024
var standalone=false
var source=""
var raw=PackedByteArray()
var rows=[]
var matches=[]
var table=false
var query=""
var cursor=0
var detail=-1
var ui
var frame
var pane
var toolbar
var tabs
var w
var h
var capacity
var inspector
var prefs:
	get: return ui.prefs

func open_file(bytes):
	if bytes.is_empty(): return "Le fichier est vide"
	if bytes.size()>MAX_BYTES: return "Fichier JSON trop volumineux · 1 Mio maximum"
	if bytes.has(0): return "Fichier attendu en UTF-8"
	var start=3 if bytes.slice(0,3)==PackedByteArray([239,187,191]) else 0
	var text=bytes.slice(start).get_string_from_utf8()
	if text.to_utf8_buffer()!=bytes.slice(start): return "Fichier attendu en UTF-8"
	var parser=JSON.new()
	if parser.parse(text)!=OK: return "JSON invalide à la ligne %d"%(parser.get_error_line()+1)
	var s=Map.new()
	s.standalone=true
	s.spans.resize(bytes.size())
	var end=s.index_json(bytes,start,"")
	if end<0 or s.spacing(bytes,end,"")!=bytes.size():
		return "JSON invalide ou trop complexe (12 000 valeurs, 32 niveaux)"
	s.data[Map.DOC]=bytes
	standalone=true
	open(s,Map.DOC,0,start)
	return ""

func open(s,layer,offset,start=0):
	source=layer
	raw=s.data[layer]
	var key=""
	var level=0
	var i=start
	var stack=[]
	while i<raw.size():
		var span=s.spans[i]
		var token=raw.slice(i,span[1]+1).get_string_from_utf8()
		var role=span[3]
		if role=="Clé": key=token
		elif role=="Séparateur": rows.back().comma=true
		elif role=="Valeur" or role.begins_with("Début") or role.begins_with("Fin"):
			var opening=role.begins_with("Début")
			var closing=role.begins_with("Fin")
			var type="Nombre"
			if token.begins_with('"'): type="Texte"
			elif token in ["true","false"]: type="Booléen"
			elif token=="null": type="Null"
			elif opening or closing: type="Objet" if token in ["{","}"] else "Liste"
			if closing: level-=1
			var path=span[2] if span[2] else "$"
			var row={"at":i,"end":span[1],"depth":level,"path":path,"type":type,
				"key":key,"token":token,"comma":false,"cell":not closing and not opening}
			row.title="" if standalone or closing else Map.field_title(path.trim_prefix("avatar."))
			if closing:
				var first=stack.pop_back()
				rows[first].end=span[1]
				rows[first].cell=first==rows.size()-1
			if opening:
				stack.append(rows.size())
				level+=1
			if offset>=i: cursor=rows.size()
			rows.append(row)
			key=""
		i=span[1]+1
	filter()

func save():
	ui.deliver("Document.json" if standalone else "Mii-Plaza.json",raw,"application/json","save")

func filter():
	matches.clear()
	var term=query.strip_edges()
	for i in rows.size():
		var row=rows[i]
		if table and not row.cell: continue
		if term and row.path.findn(term)<0 and row.token.findn(term)<0 and row.type.findn(term)<0 and row.title.findn(term)<0: continue
		matches.append(i)

func search(text):
	query=text
	cursor=0
	filter()
	render()

func switch_mode(sheet):
	if sheet==table: return
	table=sheet
	draw_tabs()
	filter()
	render()

func back():
	if detail<0: return false
	detail=-1
	render()
	return true

func show(i):
	detail=i
	cursor=i
	render()

func page(index):
	cursor=matches[index]
	render()

func draw(owner,parent,y):
	ui=owner.ui
	inspector=weakref(owner)
	w=owner.w
	h=owner.h-y
	frame=ui.place(parent,Control.new(),0,y,w,h)
	toolbar=ui.place(frame,Control.new(),0,0,w,101)
	draw_tabs()
	ui.btn(toolbar,"Ouvrir .json",w-130,0,130,43,ui.pick.bind("inspect_json"),prefs.soft,prefs.tint,15)
	var field=ui.field(toolbar,query,"Chercher un champ ou une valeur",0,53,w,search,100)
	field.clear_button_enabled=true
	render()

func draw_tabs():
	if is_instance_valid(tabs):
		tabs.hide()
		tabs.queue_free()
	tabs=ui.place(toolbar,Control.new(),0,0,w-136,43)
	var col=(w-142)/2.0
	ui.tab(tabs,"Code",0,0,col,43,switch_mode.bind(false),not table)
	ui.tab(tabs,"Tableur",col+6,0,col,43,switch_mode.bind(true),table)

func render():
	if is_instance_valid(pane):
		pane.hide()
		pane.queue_free()
	toolbar.visible=detail<0
	if detail>=0:
		pane=ui.place(frame,Control.new(),0,0,w,h)
		draw_detail(rows[detail])
		return
	pane=ui.place(frame,Control.new(),0,104,w,h-104)
	var height=h-104
	var space=height-56
	var header=37 if table else 0
	capacity=maxi(1,int((space-header)/(52 if table else 40)))
	var line_height=(space-header)/capacity
	var first=mini(matches.bsearch(cursor),maxi(0,matches.size()-1))
	first=(first/capacity)*capacity
	var end=mini(matches.size(),first+capacity)
	ui.panel(pane,0,0,w,space,ui.card,15,2,1)
	if table:
		ui.label(pane,"Champ",14,1,w*0.48-12,35,15,prefs.muted,true,0)
		ui.label(pane,"Type",w*0.48,1,w*0.21,35,15,prefs.muted)
		ui.label(pane,"Valeur",w*0.71,1,w*0.29-30,35,15,prefs.muted,true,0)
	if matches.is_empty():
		ui.label(pane,"Aucun résultat",10,space/2-36,w-20,34,20,ui.ink)
		ui.label(pane,"Essaie un autre champ ou une valeur.",10,space/2,w-20,30,15,prefs.muted,false)
	for pos in range(first,end):
		var i=matches[pos]
		var y=header+(pos-first)*line_height
		var b=ui.btn(pane,"",3,y,w-6,line_height,show.bind(i),"00000000",ui.ink,14,9)
		var row=rows[i]
		b.accessibility_name="%s, %s, %s"%[row.path,row.type,row.token.left(120)]
		if pos>first or table: ui.panel(b,9,0,w-24,1,ui.visuals.skin.line,0)
		if table: cell(b,row,line_height)
		else: code(b,row,i+1,line_height)
	var n=matches.size()
	ui.btn(pane,"‹",0,height-46,56,46,page.bind(first-capacity),ui.card,ui.ink,23).disabled=first==0
	ui.btn(pane,"›",w-56,height-46,56,46,page.bind(end),ui.card,ui.ink,23).disabled=end==n
	ui.label(pane,"%d – %d sur %d"%[first+1,end,n] if n else "0 résultat",60,height-51,w-120,27,17,ui.ink)
	var label="Fichier JSON" if standalone else ("QR Plaza" if source==Map.DOC else ".miiplaza")
	ui.label(pane,"%s   ·   %d octets"%[label,raw.size()],60,height-25,w-120,25,14,prefs.muted,false)

func tone(type):
	match type:
		"Nombre": return "90caff" if ui.dark else "15549c"
		"Texte": return "6ae2bd" if ui.dark else "006850"
		"Booléen": return "d0b4ff" if ui.dark else "6b32aa"
		"Null": return prefs.muted
	return ui.ink

func cell(b,r,line):
	var path=r.path
	var at=path.rfind(".")
	var group=r.title if r.title else (path.left(at) if at>=0 else "")
	var field=path.substr(at+1)
	ui.label(b,field,11,0,w*0.48-16,line*0.56 if group else line,16,ui.ink,true,0)
	if group: ui.label(b,group,11,line*0.49,w*0.48-16,line*0.44,14,prefs.muted,false,0)
	var color=tone(r.type)
	ui.panel(b,w*0.48-2,(line-26)/2,w*0.21-2,26,color+"19",8)
	ui.label(b,r.type,w*0.48-2,0,w*0.21-2,line,14,color)
	var text=r.token.left(120)
	if r.type=="Texte" and r.token.length()>2: text=r.token.substr(1,r.token.length()-2).left(120)
	if r.token in ["{","["]: text=r.token+("}" if r.token=="{" else "]")
	ui.label(b,text,w*0.71-2,0,w*0.29-31,line,16,ui.ink,false,0)
	ui.label(b,"›",w-30,0,19,line,17,prefs.muted)

func code(b,r,num,line):
	ui.label(b,str(num),0,1,39,line-2,14,prefs.muted,false,2)
	var x=53+mini(6,r.depth)*14
	if r.key:
		var key=r.key.left(110)
		var key_width=minf(ui.Bold.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+3,w-x-94)
		var k=ui.label(b,key,x,0,key_width,line,16,prefs.tint,true,0)
		k.add_theme_font_size_override("font_size",16)
		ui.label(b,":",x+key_width,0,8,line,16,ui.ink,false)
		x+=key_width+14
	var value=r.token.left(110)+("," if r.comma else "")
	var val=ui.label(b,value,x,0,w-x-18,line,16,tone(r.type),false,0)
	val.add_theme_font_size_override("font_size",16)

func draw_detail(r):
	ui.btn(pane,"‹  "+("Tableur" if table else "Code"),0,0,107,44,back,ui.card,ui.ink)
	ui.label(pane,r.type,117,0,w-122,44,18,tone(r.type),true,2)
	ui.panel(pane,0,56,w,85,ui.card,14,2,1)
	ui.label(pane,r.title if r.title else "Chemin JSON",14,64,w-28,32,19,ui.ink,true,0)
	ui.label(pane,r.path,14,99,w-28,31,16,prefs.muted,false,0)
	ui.label(pane,"Valeur JSON",0,152,w,33,16,prefs.muted,true,0)
	var area=ui.place(pane,TextEdit.new(),0,191,w,h-305)
	area.editable=false
	area.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	area.add_theme_font_override("font",ui.visuals.PIXEL if ui.visuals.pixels() else ui.Regular)
	area.add_theme_color_override("selection_color",Color(Color(ui.visuals.skin.marker),0.32))
	ui.visuals.skin.tone(ui,area,ui.card,w,h-305)
	area.add_theme_font_size_override("font_size",18 if ui.reading else 16)
	area.add_theme_color_override("font_readonly_color",Color(ui.ink))
	var bg=ui.style(ui.card,12,1,1)
	bg.set_content_margin_all(14)
	area.add_theme_stylebox_override("read_only",bg)
	var value=raw.slice(r.at,r.end+1).get_string_from_utf8()
	area.text=value if r.path.length()<32 else r.path+"\n\n"+value
	area.accessibility_name="Valeur de "+r.path
	var where="Octet %d"%r.at if r.at==r.end else "Octets %d – %d"%[r.at,r.end]
	ui.label(pane,where+"  ·  UTF-8",0,h-109,w,42,16,prefs.muted)
	ui.btn(pane,"Copier la valeur",0,h-52,w if standalone else w/2-5,50,copy.bind(value),ui.accent,ui.WHITE)
	if not standalone:
		ui.btn(pane,"Voir les octets",w/2+5,h-52,w/2-5,50,inspector.get_ref().view_bytes.bind(r.at),ui.card,ui.ink)

func copy(value):
	DisplayServer.clipboard_set(value)
	ui.toast("Valeur JSON copiée")
