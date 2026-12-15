extends "res://scripts/console_recipe.gd"

const Book=preload("res://scripts/console_book.gd")
var step=-1
var generating=false

func open(ui):
	step=-1
	ui.console_gender=Console.gender(ui.current())
	ui.select_share(5)

func select(ui,id):
	target=id
	step=-1
	ui.go("Partage")

func turn(ui,id):
	step=id
	ui.go("Partage")

func show(ui):
	var d=ui.current()
	var copy=converted(d)
	if step>=0: return sheet(ui,copy)
	if target!=1: copy=progress(copy,ui.console_gender,STEPS.size()-1)
	var p=ui.page
	var w=ui.W
	var h=ui.H
	var col=(w-44)/3
	for i in 3:
		ui.tab(p,TARGETS[i],16+i*(col+6),139,col,45,select.bind(ui,i),target==i)
	if ui.active().size()>1:
		for i in 2: ui.btn(p,["‹","›"][i],16 if i==0 else w-62,196,46,43,ui.cycle_share.bind(2*i-1),ui.card,ui.ink,23)
	ui.label(p,copy.name,68,195,w-136,45,21,ui.ink)
	var half=(w-40)/2
	var height=h-526
	for i in 2:
		var tile=ui.panel(p,16+i*(half+8),250,half,height,ui.card,16,0,1)
		var view=ui.stage(tile,1,1,half-2,height-38)
		view.fit_portrait(view.put(d if i==0 else copy,half/2,height,height))
		ui.label(tile,"Original" if i==0 else TARGETS[target],4,height-38,half-8,32,16,ui.ink)
	for i in 2:
		ui.tab(p,GENDERS[i],16+i*(half+8),h-264,half,44,ui.set_console_gender.bind(i),ui.console_gender==i)
	if target==1:
		ui.label(p,"Échange par QR dans l’éditeur Mii officiel",10,h-211,w-20,44,16,ui.ink)
		ui.btn(p,"Afficher le QR",16,h-155,half,52,ui.console_code,ui.accent,ui.WHITE)
		ui.btn(p,"Lire un QR",24+half,h-155,half,52,ui.select_share.bind(1),ui.card,ui.ink)
	else:
		ui.label(p,"Recréer ce Mii sur "+TARGETS[target],10,h-217,w-20,30,17,ui.ink)
		ui.label(p,"10 étapes illustrées   ·   6 pages   ·   Hors ligne",10,h-188,w-20,24,14,ui.ink,false)
		ui.btn(p,"Ouvrir la fiche",16,h-155,half,52,turn.bind(ui,0),ui.card,ui.ink)
		pdf_button(ui,24+half,h-155,half,52)

func pdf_button(ui,x,y,w,h):
	var button=ui.btn(ui.page,"Exporter en PDF",x,y,w,h,export_pdf.bind(ui,"save"),ui.accent,ui.WHITE,16)
	button.name="GuidePDF"

func export_pdf(ui,operation):
	if generating or target==1: return
	var owner=ui.page
	var button=owner.get_node("GuidePDF")
	var name="Fiche-Mii-"+TARGETS[target]+"-"+GENDERS[ui.console_gender].left(1)+".pdf"
	generating=true
	button.disabled=true
	var bytes=await Book.new().generate(owner,ui.current(),target,ui.console_gender,ui.RED,button)
	generating=false
	if not is_instance_valid(owner) or not owner.is_inside_tree() or owner!=ui.page: return
	button.disabled=false
	button.text="Exporter en PDF"
	if bytes.is_empty():
		ui.toast("Portrait indisponible. Réessaie ou utilise la fiche texte.")
		return
	ui.deliver(name,bytes,"application/pdf",operation)

func save_guide(ui,d):
	var lines=PackedStringArray([d.name+"  ·  "+TARGETS[target],"Commence avec le Mii par défaut ("+GENDERS[ui.console_gender]+"). Choisis chaque modèle avant de le régler."])
	for i in STEPS.size():
		var g=selector(d,i)
		lines.append("\n%d. %s"%[i+1,STEPS[i]]+("  ·  Page "+str(page_number(g)) if g else ""))
		if i>0 and adjustments(d,ui.console_gender,i).is_empty(): lines.append("Conserver le réglage de départ.")
		for item in rows(d,ui.console_gender,i):
			lines.append(item[0]+"  ·  "+item[1])
	lines.append("\nVérifie le nom et la couleur, puis enregistre ton Mii.")
	ui.deliver("Fiche-Mii-"+TARGETS[target]+".txt","\n".join(lines).to_utf8_buffer(),"text/plain","save")

func sheet(ui,d):
	var p=ui.page
	var w=ui.W
	var h=ui.H
	var g=selector(d,step)
	var items=rows(d,ui.console_gender,step)
	var bottom=h-155
	var top=bottom-278
	var height=top-232
	ui.label(p,STEPS[step],16,132,w-249,44,21,ui.ink,true,0)
	ui.label(p,"%d / %d"%[step+1,STEPS.size()],w-229,132,63,44,15,ui.ink)
	ui.btn(p,"Fiche texte",w-162,132,96,44,save_guide.bind(ui,d),ui.card,ui.ink,14)
	var share=ui.btn(p,"",w-60,132,44,44,export_pdf.bind(ui,"share"),ui.card,ui.ink)
	ui.symbol(share,"share",10,10,24)
	share.accessibility_name="Partager le PDF"
	ui.panel(p,16,179,w-32,5,"575b66" if ui.dark else "e5e8ed",3)
	ui.panel(p,16,179,(w-32)*(step+1)/STEPS.size(),5,ui.accent,3)
	var box=ui.panel(p,16,196,w-32,height,ui.card,16,0,1)
	var half=(w-32)/2
	var view=ui.stage(box,2,2,half-4,height-4)
	var preview=initial(ui.console_gender) if step==0 else progress(d,ui.console_gender,step)
	var actor=view.put(preview,half/2,height,height)
	if step==0: view.fit_full_body(actor,6)
	else: view.fit_portrait(actor)
	if g:
		var count=cell_count(g,step)
		var first=page_number(g)
		var pitch=minf(25,minf((half-28)/g[1],(height-56)/g[2]))
		var label="Page "+str(first) if step!=7 else model_name(d,step)
		ui.label(box,label,half,6,half,32,16,ui.ink)
		for j in count:
			var x=half+(half-pitch*g[1])/2+(j%g[1])*pitch
			var y=38+(height-45-g[2]*pitch)/2+floori(float(j)/g[1])*pitch
			var chosen=j==g[0]%count
			var size=pitch*(0.94 if chosen else 0.63)
			ui.panel(box,x+(pitch-size)/2,y+(pitch-size)/2,size,size,ui.accent if chosen else ("515868" if ui.dark else "d3d9e3"),4)
	else:
		var message="Mii de départ" if step==0 else "Aucun ajout"
		ui.label(box,message,half+3,height/2-36,half-6,36,19,ui.ink)
		ui.label(box,GENDERS[ui.console_gender] if step==0 else STEPS[step],half,height/2,half,32,16,ui.ink,false)
	var hint="Choisis le modèle, puis ajuste depuis sa position initiale."
	if step==0: hint="Crée un Mii "+["masculin","féminin"][ui.console_gender]+" à partir de zéro sur "+TARGETS[target]+"."
	elif adjustments(d,ui.console_gender,step).is_empty(): hint="Garde ce réglage de départ. Passe à la suite."
	elif items[0][0]=="Modèle de départ": hint="Garde le modèle de départ et ajuste les réglages ci-dessous."
	ui.label(p,hint,10,top-34,w-20,33,14,ui.ink,false)
	var gap=minf(47,265.0/items.size())
	for i in items.size():
		var y=top+gap*i
		var item=items[i]
		ui.label(p,item[0],20,y,w*0.42,gap,15,ui.ink,false,0)
		if item.size()==3: ui.panel(p,w*0.46,y+gap/2-9,18,18,item[2],9,0,1)
		ui.label(p,item[1],w*0.52,y,w*0.48-20,gap,15,ui.ink,true,2)
		if i<items.size()-1: ui.panel(p,20,y+gap-1,w-40,1,"444958" if ui.dark else "e1e4eb",0)
	ui.btn(p,"Retour",16,bottom,92,50,turn.bind(ui,step-1),ui.card,ui.ink)
	pdf_button(ui,116,bottom,w-265,50)
	var last=step==STEPS.size()-1
	ui.btn(p,"Terminer" if last else "Suivant",w-141,bottom,125,50,turn.bind(ui,-1 if last else step+1),ui.accent,ui.WHITE)
