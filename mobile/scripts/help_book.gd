extends "res://scripts/guide_pdf.gd"

const Chapters=preload("res://scripts/help_topics.gd").CHAPTERS
const PACK="res://art/collection/help.pack"
static var archive:ZIPReader

# Load just the screenshot requested. The PDF keeps a single encoded copy
# of each illustration, even for screens shared by several lessons.
static func screenshot(key):
	if archive==null:
		var reader=ZIPReader.new()
		if reader.open(PACK)!=OK: return null
		archive=reader
	var img=Image.new()
	if img.load_png_from_buffer(archive.read_file(key+".png"))!=OK: return null
	return img

static func entries(chapter=-1):
	var result=[]
	for i in Chapters.size():
		if chapter<0 or chapter==i:
			for lesson in Chapters[i][3]: result.append([i,lesson])
	return result

func paragraph(x,y,width,value,size,leading,bold=false,color=INK):
	var line=""
	for word in value.split(" "):
		var next=word if not line else line+" "+word
		if line and FONTS[int(bold)].get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width-4:
			text(x,y,line,size,bold,color,width)
			y+=leading
			line=word
		else: line=next
	text(x,y,line,size,bold,color,width)

func card(step,y,data):
	var key=data[0]
	if not images.has(key):
		var img=screenshot(key)
		if img==null or not add_portrait(key,img): return false
	box(28,y,539,321,WHITE,18)
	counter(step,y+14,data[1],453)
	box(43,y+54,149,260,PHOTO,9)
	picture(key,46,y+57,143,254.22)
	paragraph(216,y+90,321,data[2],17,24)
	box(207,y+214,343,94,PAPER,14)
	text(221,y+236,"Conseil",14,true,accent)
	paragraph(221,y+257,315,data[3],14,18,false,MUTED)
	return true

func contents(count):
	masthead("GUIDES ILLUSTRÉS","Sommaire","Manuel de Mii Plaza",1,count+1)
	text(30,101,"Les guides de Mii Plaza",30,true,INK)
	text(30,127,"%d fiches illustrées   /   Touche un thème pour ouvrir sa première page."%count,15,false,MUTED,533)
	var links=[]
	var first=2
	for i in Chapters.size():
		var y=155+79*i
		var chapter=Chapters[i]
		var last=first+chapter[3].size()-1
		box(28,y,539,69,WHITE,16)
		counter(i+1,y+18,chapter[1])
		text(231,y+41,chapter[2],14,false,MUTED,197)
		text(430,y+41,"p. %d à %d"%[first,last],15,true,accent,112,2)
		links.append([y,69,first-1])
		first=last+1
	end_page()
	return links

func generate(rows,theme,full=false,button=null):
	var interactive=button!=null
	accent=theme
	var links=contents(rows.size()) if full else []
	var total=rows.size()+int(full)
	for pair in rows:
		if interactive:
			if not is_instance_valid(button) or not button.is_inside_tree(): return PackedByteArray()
			button.text="Création du PDF · %d / %d"%[pages.size()+1,total]
			await button.get_tree().process_frame
			if not is_instance_valid(button) or not button.is_visible_in_tree(): return PackedByteArray()
		var lesson=pair[1]
		masthead("GUIDES ILLUSTRÉS",Chapters[pair[0]][1],"Mii Plaza   /   Aide",pages.size()+1,total)
		text(30,93,lesson[1],26,true,INK,535)
		text(30,116,lesson[2],14,false,MUTED,535)
		if not card(1,132,lesson[4]) or not card(2,470,lesson[5]): return PackedByteArray()
		end_page()
	if links: link_contents(links)
	return finish()
