extends RefCounted

const Book=preload("res://scripts/help_book.gd")
var chapters=Book.Chapters
var technical=false
const LIMIT=6
var ui
var chapter=-1
var term=""
var page=0
var current=-1
var zoom=-1
var scroll=0
var rows=[]
var holder
var w
var h

func start(is_technical):
	technical=is_technical
	chapters=Book.Technical if technical else Book.Chapters
	reset()

func reset():
	chapter=-1
	term=""
	page=0
	current=-1
	zoom=-1
	scroll=0

func back():
	if zoom>=0: zoom=-1
	elif current>=0:
		current=-1
		scroll=0
	elif chapter>=0 or term: reset()
	else: return false
	ui.go("Réglages")
	return true

func draw(prefs):
	ui=prefs.ui
	w=prefs.w
	h=prefs.h
	if current>=0:
		var lesson=rows[current][1]
		if zoom>=0: enlarged(prefs.p,lesson[4+zoom])
		else: read_page(prefs,lesson)
		return
	if chapter<0:
		var field=ui.field(prefs.p,term,"Chercher un sujet, un format…" if technical else "Chercher un guide, un mot-clé…",0,0,w,search,48)
		field.clear_button_enabled=true
	else:
		prefs.badge(prefs.p,chapters[chapter][0],0,0)
		prefs.line(chapters[chapter][1],7,22,false,54)
	holder=ui.place(prefs.p,Control.new(),0,53,w,h-53)
	results()

func search(value):
	term=value
	page=0
	results()

func select_theme(id):
	reset()
	chapter=id
	ui.go("Réglages")

func turn(step):
	page+=step
	results()

func open_lesson(i):
	current=i
	page=floori(float(i)/LIMIT)
	scroll=0
	ui.go("Réglages")

func results():
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	rows=Book.entries(chapter,chapters)
	var words=Array(ui.prefs.fold(term).split(" ",false))
	if chapter<0 and not words:
		index_grid()
		return
	if words:
		rows=rows.filter(func(pair):
			var item=pair[1]
			var tags=ui.prefs.fold(item[1]+" "+item[2]+" "+item[3]+" "+chapters[pair[0]][1])
			if technical:
				for card in item.slice(4): tags+=" "+ui.prefs.fold(card[1]+" "+card[2]+" "+card[3])
			return words.all(func(word): return word in tags))
	var total=ceili(float(rows.size())/LIMIT)
	var count=rows.size()
	if not count:
		ui.prefs.badge(holder,"search",w/2-29,101,58)
		ui.label(holder,"Aucune fiche trouvée",0,174,w,36,21,ui.ink)
		ui.label(holder,"Essaie « coiffure », « QR » ou « photo ».",0,215,w,32,16,ui.prefs.muted,false)
		ui.btn(holder,"Voir tous les thèmes",12,275,w-24,50,select_theme.bind(-1),ui.card,ui.ink)
		return
	var top=0
	if total>1:
		ui.btn(holder,"‹",0,0,49,43,turn.bind(-1),ui.card,ui.ink,27).disabled=page==0
		ui.btn(holder,"›",w-49,0,49,43,turn.bind(1),ui.card,ui.ink,27).disabled=page==total-1
		ui.label(holder,"%d fiches    ·    Page %d / %d"%[count,page+1,total],50,0,w-100,43,16,ui.prefs.muted)
		top=53
	var step=minf(99,(h-53-top-(61 if chapter>=0 else 0))/LIMIT)
	for i in range(page*LIMIT,mini((page+1)*LIMIT,count)):
		var data=rows[i][1]
		var b=ui.btn(holder,"",0,top+(i%LIMIT)*step,w,step-8,open_lesson.bind(i),ui.card)
		var y=(step-8)/2
		if chapter>=0:
			ui.panel(b,12,y-19,38,38,ui.muted_theme,12)
			ui.label(b,"%02d"%(i+1),12,y-19,38,38,16,ui.tab_tint)
		else: ui.prefs.badge(b,chapters[rows[i][0]][0],12,y-19,38)
		ui.label(b,data[1],61,y-25,w-91,26,17,ui.ink,true,0)
		ui.label(b,data[2],61,y,w-89,24,14,ui.prefs.muted,false,0)
		ui.label(b,"›",w-32,y-18,24,36,25,ui.prefs.muted)
		b.accessibility_name=data[1]+", "+data[2]
	if chapter>=0: pdf_button(holder,"Exporter ce thème en PDF",0,h-105,w)

func index_grid():
	ui.label(holder,("%d fiches techniques" if technical else "%d fiches illustrées")%rows.size(),1,0,w-185 if technical else w-2,34,18 if technical else 20,ui.ink,true,0)
	if technical:
		ui.btn(holder,"Explorer un Mii   ›",w-177,-4,177,42,ui.prefs.open.bind("Explorateur"),ui.accent,ui.WHITE,16)
	var span=(w+12)/2
	var step=(h-53-44-56)/4
	for i in chapters.size():
		var item=chapters[i]
		var b=ui.btn(holder,"",(i%2)*span,44+floori(i/2.0)*step,span-12,step-11,select_theme.bind(i),ui.card,ui.ink,16,17)
		var cy=(step-11)/2
		ui.prefs.badge(b,item[0],13,cy-33,37)
		ui.label(b,item[1],57,cy-32,span-74,35,18,ui.ink,true,0)
		ui.label(b,item[2],14,cy+6,span-37,25,14,ui.prefs.muted,false,0)
		b.accessibility_name=item[1]+", "+item[2]+", %d fiches"%item[3].size()
	pdf_button(holder,"Manuel technique en PDF" if technical else "Manuel complet en PDF",0,h-105,w)

func pdf_button(parent,title,x,y,width):
	var b=ui.btn(parent,title,x,y,width,52,export_pdf,ui.accent,ui.WHITE,16,16)
	b.name="ManualPDF"

func export_pdf():
	var b=ui.prefs.p.find_child("ManualPDF",true,false)
	if not is_instance_valid(b) or b.disabled: return
	var original=b.text
	b.disabled=true
	var full=chapter<0 and current<0
	var name="Manuel" if full else ("Theme-%02d"%(chapter+1))
	if current>=0: name=rows[current][1][0]
	if technical: name="Technique-"+name
	var selected=[rows[current]] if current>=0 else rows
	var bytes=await Book.new().generate(selected,ui.RED,full,b,technical)
	if not is_instance_valid(b) or not b.is_inside_tree(): return
	b.disabled=false
	b.text=original
	if not bytes: return ui.toast("Impossible de créer le PDF")
	ui.deliver("Mii-Plaza-"+name+".pdf",bytes,"application/pdf","save")

func illustration(parent,key,x,y,width,height,action,description):
	var b=ui.btn(parent,"",x,y,width,height,action,ui.surface)
	b.accessibility_name=description
	var img=Book.screenshot(key)
	if img==null:
		ui.label(b,"Indisponible",0,height/2-15,width,30,14,ui.ink)
		return
	var image=TextureRect.new()
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture=ImageTexture.create_from_image(img)
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.place(b,image,0,0,width,height)
	if zoom<0:
		ui.panel(b,width-23,height-23,28,28,ui.card,14,2,1)
		ui.symbol(b,"search",width-17,height-17,16,ui.tab_tint)

func enlarge(i,scroller):
	zoom=i
	scroll=scroller.scroll_vertical
	ui.go("Réglages")

func enlarged(p,card):
	var width=minf(w,(h-58)*9/16)
	illustration(p,card[0],(w-width)/2,0,width,h-58,back,"Fermer l’illustration de "+card[1])
	ui.btn(p,"Fermer l’illustration",0,h-48,w,48,back,ui.card,ui.ink)

func paragraph(parent,body,x,y,width,size,color,bold):
	var l=ui.label(parent,body,x,y,width,1,size,color,bold,0)
	l.add_theme_font_size_override("font_size",size)
	l.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.clip_text=false
	l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	l.add_theme_constant_override("line_spacing",1)
	l.size.y=l.get_minimum_size().y
	return l.size.y

func read_page(prefs,lesson):
	prefs.line(lesson[1],0,21)
	prefs.line(lesson[2],29,14,true)
	var scroller=ui.place(prefs.p,ScrollContainer.new(),-3,62,w+8,h-125)
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus=true
	var body=Control.new()
	scroller.add_child(body)
	var width=w-9
	var y=2
	for i in 2:
		var card=lesson[4+i]
		var panel=ui.panel(body,3,y,width,200,ui.card,17,2,1)
		var height=clampf((h-148)/2,218,292)
		var image_width=minf(131,(height-28)*9/16)
		var x=image_width+25
		var available=width-x-12
		ui.panel(panel,x,12,31,30,ui.RED,10)
		ui.label(panel,"%02d"%(i+1),x,12,31,30,15,ui.WHITE)
		ui.label(panel,card[1],x+38,10,available-38,34,17,ui.ink,true,0)
		var at=51+paragraph(panel,card[2],x,49,available,18 if ui.reading else 15,ui.ink,false)
		at+=8+paragraph(panel,card[3],x,at+8,available,16 if ui.reading else 14,ui.tab_tint,true)
		panel.size.y=maxf(height,at+13)
		var iy=(panel.size.y-image_width*16/9)/2
		illustration(panel,card[0],12,iy,image_width,image_width*16/9,enlarge.bind(i,scroller),"Agrandir · "+card[1])
		y+=panel.size.y+11
	body.custom_minimum_size=Vector2(width+5,y-7)
	scroller.set_deferred("scroll_vertical",scroll)
	ui.btn(prefs.p,"‹",0,h-52,51,52,open_lesson.bind(current-1),ui.card,ui.ink,28).disabled=current==0
	pdf_button(prefs.p,"Exporter la fiche en PDF",61,h-52,w-122)
	ui.btn(prefs.p,"›",w-51,h-52,51,52,open_lesson.bind(current+1),ui.card,ui.ink,28).disabled=current==rows.size()-1
