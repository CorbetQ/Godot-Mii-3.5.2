extends RefCounted
# Small PDF 1.4 writer for the offline guide. All strings go through the font's
# glyph map, never into PDF operators. Positions are points from the top left.
const W=595
const H=842
const FONTS=[preload("res://art/Regular.ttf"),preload("res://art/Bold.ttf")]
const INK="212938"
const PAPER="f4f6fa"
const PHOTO="e9eff7"
const WHITE="ffffff"
const LINE="dde4ef"
const MUTED="506078"
const GREEN="006956"
var accent=""
var objects:Array[PackedByteArray]=[]
var pages=[]
var content=""
var images={}
var used=[{},{}]
var widths=[{},{}]

func _init():
	# Reserve the page tree and both Type 0 font dictionaries.
	for n in 3: objects.append(PackedByteArray())

func _object(body):
	objects.append(body.to_ascii_buffer())
	return objects.size()

func _stream(info,data,jpeg=false):
	var bytes=data if jpeg else data.compress(FileAccess.COMPRESSION_DEFLATE)
	var codec="DCTDecode" if jpeg else "FlateDecode"
	var obj=("<< %s /Length %d /Filter /%s >>\nstream\n"%[info,bytes.size(),codec]).to_ascii_buffer()
	obj.append_array(bytes)
	obj.append_array("\nendstream".to_ascii_buffer())
	objects.append(obj)
	return objects.size()

func _embed_font(index):
	var raw=FONTS[index].data
	var name="NunitoBold" if index else "NunitoRegular"
	var file=_stream("/Length1 %d"%raw.size(),raw)
	var descriptor=_object(("<< /Type /FontDescriptor /FontName /%s /Flags 32 /FontBBox [-1050 -500 2100 1400] "+
		"/ItalicAngle 0 /Ascent 1011 /Descent -353 /CapHeight 705 /StemV %d /FontFile2 %d 0 R >>")%[name,120 if index else 80,file])
	var cmap="/CIDInit /ProcSet findresource begin\n12 dict begin\nbegincmap\n/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def\n/CMapName /Plaza%d def\n/CMapType 2 def\n1 begincodespacerange\n<0000> <FFFF>\nendcodespacerange\n"%index
	var ids=used[index].keys()
	ids.sort()
	var metrics=""
	for first in range(0,ids.size(),100):
		var batch=ids.slice(first,first+100)
		cmap+="%d beginbfchar\n"%batch.size()
		for gid in batch:
			metrics+="%d [%d] "%[gid,widths[index][gid]]
			cmap+="<%04X> <%04X>\n"%[gid,used[index][gid]]
		cmap+="endbfchar\n"
	cmap+="endcmap\nCMapName currentdict /CMap defineresource pop\nend end"
	var unicode=_stream("",cmap.to_ascii_buffer())
	var descendant=_object(("<< /Type /Font /Subtype /CIDFontType2 /BaseFont /%s /CIDSystemInfo << /Registry (Adobe) "+
		"/Ordering (Identity) /Supplement 0 >> /CIDToGIDMap /Identity /FontDescriptor %d 0 R /W [%s] >>")%[name,descriptor,metrics])
	objects[1+index]=("<< /Type /Font /Subtype /Type0 /BaseFont /%s /Encoding /Identity-H /DescendantFonts [%d 0 R] /ToUnicode %d 0 R >>"%[name,descendant,unicode]).to_ascii_buffer()

func _fill(hex):
	var c=Color(hex)
	content+="%.3f %.3f %.3f rg\n"%[c.r,c.g,c.b]

func text(x,y,value,size,bold=false,color=INK,space=0,align=0):
	var font=int(bold)
	var rid=FONTS[font].get_rids()[0]
	var server=TextServerManager.get_primary_interface()
	var encoded=""
	var length=0
	# Retain the original Unicode name for copy/paste even if Nunito
	# cannot display all its characters on a printed page.
	var display=escaped(value)
	if display!=value:
		var actual=str(value).to_utf16_buffer()
		actual.bswap16()
		content+="/Span << /ActualText <FEFF%s> >> BDC\n"%actual.hex_encode()
	for ch in display:
		var code=ch.unicode_at(0)
		var gid=server.font_get_glyph_index(rid,64,code,0)
		if not used[font].has(gid):
			used[font][gid]=code
			widths[font][gid]=roundi(server.font_get_glyph_advance(rid,64,gid).x*1000/64)
		encoded+="%04X"%gid
		length+=widths[font][gid]
	if not length: return
	if space>0:
		size=minf(size,space*1000.0/length)
		x+=(space-length*size/1000.0)*align*0.5
	_fill(color)
	content+="BT /F%d %.3f Tf %.2f %.2f Td <%s> Tj ET\n"%[font,size,x,H-y,encoded]
	if display!=value: content+="EMC\n"

static func escaped(value):
	var s=""
	for ch in str(value):
		s+=ch if FONTS[0].has_char(ch.unicode_at(0)) and FONTS[1].has_char(ch.unicode_at(0)) else "[U+%04X]"%ch.unicode_at(0)
	return s

func box(x,y,w,h,hex,r=0):
	if w<=0 or h<=0: return
	_fill(hex)
	var b=H-y-h
	if r<=0:
		content+="%.2f %.2f %.2f %.2f re f\n"%[x,b,w,h]
		return
	r=minf(r,minf(w,h)*0.5)
	var k=r*0.447715
	var e=x+w
	var t=b+h
	content+="%.2f %.2f m %.2f %.2f l %.2f %.2f %.2f %.2f %.2f %.2f c\n"%[x+r,b,e-r,b,e-k,b,e,b+k,e,b+r]
	content+="%.2f %.2f l %.2f %.2f %.2f %.2f %.2f %.2f c\n"%[e,t-r,e,t-k,e-k,t,e-r,t]
	content+="%.2f %.2f l %.2f %.2f %.2f %.2f %.2f %.2f c\n"%[x+r,t,x+k,t,x,t-k,x,t-r]
	content+="%.2f %.2f l %.2f %.2f %.2f %.2f %.2f %.2f c f\n"%[x,b+r,x,b+k,x+k,b,x+r,b]

func add_portrait(key,image):
	image.convert(Image.FORMAT_RGB8)
	var bytes=image.save_jpg_to_buffer(0.94)
	if bytes.is_empty(): return false
	images[key]=_stream("/Type /XObject /Subtype /Image /ColorSpace /DeviceRGB /BitsPerComponent 8 /Width %d /Height %d"%[image.get_width(),image.get_height()],bytes,true)
	return true

func portrait(key,x,y,size):
	picture(key,x,y,size,size)

func picture(key,x,y,w,h):
	content+="q %.2f 0 0 %.2f %.2f %.2f cm /I%d Do Q\n"%[w,h,x,H-y-h,images[key]]

func masthead(kicker,badge,footer,n,total):
	box(0,0,W,H,PAPER)
	box(0,0,W,56,accent)
	box(28,12,32,32,WHITE,10)
	text(28,36,"M",22,true,accent,32,1)
	text(71,35,"Mii Plaza",20,true,WHITE)
	text(270,34,kicker,11,true,WHITE,155,2)
	box(438,13,129,30,WHITE,15)
	text(438,33,badge,12,true,accent,129,1)
	box(30,806,535,1,LINE)
	text(30,826,footer,12,true,MUTED,240)
	if total<=6:
		for j in total: box((W-total*17)/2.0+j*17,819,13,5,accent if j<n else "cdd6e3",2.5)
	else:
		box(249,819,100,5,"cdd6e3",2.5)
		box(249,819,100.0*n/total,5,accent,2.5)
	text(452,826,"Page %d sur %d"%[n,total],12,true,MUTED,113,2)

func counter(n,y,title,width=292):
	box(46,y,34,32,accent,11)
	text(46,y+22,"%02d"%n,16,true,WHITE,34,1)
	text(91,y+23,title,20,true,INK,width)

func end_page():
	var stream=_stream("",content.to_ascii_buffer())
	pages.append(_object("<< /Type /Page /Parent 1 0 R /Contents %d 0 R >>"%stream))
	content=""

func link_contents(rows):
	var refs=""
	for item in rows:
		var y=H-item[0]
		var link=_object("<< /Type /Annot /Subtype /Link /Rect [28 %d 567 %d] /Border [0 0 0] /Dest [%d 0 R /Fit] >>"%[y-item[1],y,pages[item[2]]])
		refs+="%d 0 R "%link
	var index=pages[0]-1
	objects[index]=objects[index].get_string_from_ascii().replace("/Type /Page ","/Type /Page /Annots ["+refs+"] ").to_ascii_buffer()

func finish():
	var children=""
	var pictures=""
	for id in pages: children+="%d 0 R "%id
	for key in images:
		var id=images[key]
		if key==images.find_key(id): pictures+="/I%d %d 0 R "%[id,id]
	objects[0]=("<< /Type /Pages /MediaBox [0 0 %d %d] /Count %d /Kids [%s] /Resources << /Font << /F0 2 0 R /F1 3 0 R >> /XObject << %s >> >> >>"%[W,H,pages.size(),children,pictures]).to_ascii_buffer()
	for n in 2: _embed_font(n)
	var root=_object("<< /Type /Catalog /Pages 1 0 R /Lang (fr-FR) /PageLayout /OneColumn >>")
	var data="%PDF-1.4\n%".to_ascii_buffer()
	data.append_array(PackedByteArray([226,227,207,211,10]))
	var xref="xref\n0 %d\n0000000000 65535 f \n"%(objects.size()+1)
	for i in objects.size():
		xref+="%010d 00000 n \n"%data.size()
		data.append_array(("%d 0 obj\n"%(i+1)).to_ascii_buffer())
		data.append_array(objects[i])
		data.append_array("\nendobj\n".to_ascii_buffer())
	var trailer="trailer\n<< /Size %d /Root %d 0 R >>\nstartxref\n%d\n"%[objects.size()+1,root,data.size()]
	data.append_array((xref+trailer+"%%EOF\n").to_ascii_buffer())
	return data
