extends RefCounted

# A frozen export, indexed in bytes (never in Unicode code points).
const D=preload("res://scripts/avatar_data.gd")
const Store=preload("res://scripts/store.gd")
const Console=preload("res://scripts/console_mii.gd")
const FORMATS=["CharInfo","QR Plaza","Wii U / 3DS","Switch 2","Fichier"]
const FILE=".miiplaza"
const FILE_ID=4
const CHAR="CharInfo"
const MP="Code MP1"
const ZIP="Compressé"
const DOC="JSON"
const WIRE="QR brut"
const VER="Ver3"
const EXT="Extension"
const LABELS=[
	"Forme du visage","Teint","Rides","Maquillage","Coupe de cheveux","Couleur des cheveux","Coupe inversée",
	"Forme des yeux","Iris","Taille des yeux","Hauteur des yeux","Rotation des yeux","Écart des yeux","Position des yeux",
	"Forme des sourcils","Teinte des sourcils","Taille des sourcils","Hauteur des sourcils","Rotation des sourcils","Écart des sourcils","Position des sourcils",
	"Forme du nez","Taille du nez","Position du nez","Forme de la bouche","Teinte des lèvres","Largeur de la bouche","Hauteur de la bouche","Position de la bouche",
	"Teinte de la barbe","Barbe","Moustache","Taille de la moustache","Position de la moustache","Monture","Couleur des lunettes","Taille des lunettes","Position des lunettes",
	"Grain de beauté","Taille du grain","Position horizontale du grain","Position verticale du grain","Octet de réserve"]
const META=["Région de police","Couleur favorite","Genre","Taille du corps","Corpulence","Type de Mii","Région d’origine"]
const CORE={"color":39,"height":41,"weight":42,"name":16}
const PLAZA={
	"version":"Version du partage","name":"Nom","nick":"Surnom","birthday":"Anniversaire","mood":"Expression","pose":"Pose",
	"shirt":"Haut","accessory":"Accessoire","personality":"Personnalité","color":"Couleur favorite","height":"Taille","weight":"Corpulence",
	"meme_id":"Récompense du jeu","hide_lipstick":"Rouge à lèvres masqué","saved_cut":"Coiffure enregistrée",
	"island_hair":"Coiffure Île","legacy_hair":"Coiffure classique","island_front":"Frange Île","island_back":"Nuque Île",
	"hair_pin":"Attache","hair_part":"Raie","fringe":"Frange","back_hair":"Nuque","hair_tone":"Dégradé","tips":"Pointes",
	"ears":"Oreilles","island_beard":"Barbe Île","glasses3d":"Lunettes 3D","glass_tint":"Teinte des verres",
	"island_face":"Visage Île","island_nose":"Nez Île","island_eye":"Yeux Île","island_brow":"Sourcils Île",
	"island_mouth":"Bouche Île","island_stache":"Moustache Île","wrinkle_up":"Rides hautes","wrinkle_low":"Rides basses",
	"stubble3d":"Barbe naissante","blush3d":"Joues","lash":"Cils","lid":"Paupières","sparkle":"Reflet des yeux",
	"hide_eyeshadow":"Fard transparent","eyeshadow":"Couleur du fard"}
const CLOTHES={
	"island_top":"Haut Île","island_bottom":"Bas Île","island_shoes":"Chaussures Île","island_suit":"Tenue Île","island_print":"Motif Île",
	"hat_size":"Taille de la coiffe","hat_lift":"Hauteur de la coiffe","hat_depth":"Profondeur de la coiffe","hat_edge_dye":"Détails de la coiffe",
	"hat_dye":"Teinte du chapeau","neck_dye":"Teinte du tour de cou","bag_dye":"Teinte du sac","edge_dye":"Bordures",
	"layer":"Superposition","neck":"Tour de cou","bag":"Sac","hat":"Chapeau","weave":"Tissage","lift":"Hauteur",
	"outer":"Survêtement","lace":"Lacets","sole":"Semelles","collar":"Col","sleeve":"Manches","cut":"Coupe du bas",
	"shoe":"Chaussures","top":"Couleur du haut","trim":"Finitions","pants":"Couleur du bas","feet":"Teinte des chaussures",
	"ink1":"Encre 1","ink2":"Encre 2","ink3":"Encre 3","ink4":"Encre 4","art":"Motif dessiné"}
const PALETTES={39:D.COLORS,46:D.SKIN,50:D.HAIR,53:D.EYES,60:D.HAIR,70:D.LIPS,74:D.HAIR,80:D.HAIR}
var data={}
var png=PackedByteArray()
var spans=[]
var lookup={}
var layout
var extras
var imported=false
var kind=0
var problem=""
var node_count=0
var standalone=false

# Android registers plugin methods in JNISingleton's Java map, separately
# from Object.has_method(). Desktop test doubles can use regular methods.
static func supports(bridge,method):
	if not bridge: return false
	if bridge.has_method("has_java_method"): return bridge.has_java_method(method)
	return bridge.has_method(method)

func capture(d,info,format_id,bridge):
	kind=format_id
	imported=d.raw!=""
	if kind==0:
		data[CHAR]=info
	elif kind==FILE_ID:
		read_file(Store.file_bytes(d))
	elif kind==1:
		var raw=Store.file_bytes(d)
		if raw.is_empty(): return
		var packed=raw.compress(FileAccess.COMPRESSION_DEFLATE)
		var text=Store.plaza_qr(packed)
		data={MP:text.to_ascii_buffer(),ZIP:packed,DOC:raw}
		spans.resize(raw.size())
		index_json(raw,0,"")
		if supports(bridge,"makeqr"):
			var image=bridge.makeqr(text)
			if not image.is_empty(): png=Marshalls.base64_to_raw(image)
	else:
		if not supports(bridge,"inspectqr"):
			problem="Le module de QR console est absent. Ouvre ce Mii dans l’application Android à jour."
			return
		var avatar=Console.convert(d,kind==3)
		var sex=Console.gender(d)
		var base=Console.payload(Console.convert(avatar) if kind==3 else avatar,sex)
		var extended=Console.payload(avatar,sex) if kind==3 else ""
		var response=bridge.inspectqr(base,extended)
		if response.is_empty():
			problem="Le module Android n’a pas pu générer le QR de ce Mii. Réessaie ou choisis un autre profil."
			return
		problem="Données de conversion incomplètes. Relance le calcul."
		var parts=response.split(":")
		if parts.size()!=(6 if kind==3 else 4): return
		var layers=[]
		for part in parts: layers.append(Marshalls.base64_to_raw(part) if part else PackedByteArray())
		if layers[1].size()!=(144 if kind==3 else 112) or layers[2].size()!=96 or layers[3].size()!=192: return
		if kind==3 and (layers[4].size()!=15 or layers[5].size()!=8): return
		for field in layers[3]:
			if field!=0 and (field<45 or field>=45+LABELS.size()): return
		if kind==3:
			for field in layers[5]:
				if field<45 or field>=45+LABELS.size(): return
		problem=""
		png=layers[0]
		data={WIRE:layers[1],VER:layers[2]}
		layout=layers[3]
		if kind==3:
			data[EXT]=layers[4]
			extras=layers[5]

static func binary(n):
	var s=""
	for bit in range(7,-1,-1): s+=str((n>>bit)&1)
	return s

# title, description, inclusive highlight, optional destination layer + index
static func item(title,body,first,last,target="",at=0):
	return [title,body,first,last,target,at]

func describe(layer,i):
	var bytes=data[layer]
	match layer:
		CHAR: return char_field(bytes,i)
		MP: return base64_field(bytes,i)
		ZIP: return compressed(bytes,i)
		DOC,FILE: return json_field(bytes,i)
		WIRE: return wire_field(i)
		VER: return ver_field(bytes,i)
		EXT: return extension(i)
	return []

func char_field(bytes,i):
	if i<16:
		var source="Repris du fichier importé" if imported else "Généré pour cet export"
		return item("Identifiant du Mii",source+". Les octets 0 à 15 forment ensemble son identifiant.",0,15)
	if i<38: return name_unit(bytes,16,i)
	if i<45:
		var hints=["Jeu de caractères de la console.","Indice de palette de 0 à 11.","0 pour masculin, 1 pour féminin.","Curseur de 0 à 127.","Curseur de 0 à 127.","Attribut de la console, 0 pour un Mii ordinaire.","Code de région enregistré par la console."]
		var k=CORE.find_key(i)
		return item(META[i-38],hints[i-38],i,i,DOC if k else "",k)
	var key=D.KEYS[i-45]
	var hint="Indice de 0 à %d."%D.MAX_VALUES[i-45]
	if key in ["flip","mole"]: hint="0 pour non, 1 pour oui."
	if key=="snout": hint="Conservé à l’import, sans effet dans l’éditeur."
	return item(LABELS[i-45],"%s  ·  %s"%[key,hint],i,i,DOC,key)

func name_unit(bytes,start,i):
	var lo=i-((i-start)%2)
	var hi=lo+1
	var u=bytes.decode_u16(lo)
	if u>=0xdc00 and u<=0xdfff and lo>start: lo-=2
	if u>=0xd800 and u<=0xdbff and hi<start+19: hi+=2
	var desc="Octet %s de l’unité UTF-16LE %04X."%["faible" if (i-start)%2==0 else "fort",u]
	var glyph="« "+bytes.slice(lo,hi+1).get_string_from_utf16()+" »" if u else "fin ou remplissage"
	return item("Nom  ·  "+glyph,desc,lo,hi,DOC if start==16 else WIRE,"name" if start==16 else i)

func base64_field(bytes,i):
	if i<4: return item("Signature MP1:", "« %s » fait partie du préfixe qui identifie le format Plaza version 1."%String.chr(bytes[i]),0,3)
	var q=4+((i-4)/4)*4
	if bytes[i]==61: return item("Remplissage Base64","Le signe « = » complète le dernier groupe de quatre caractères.",q,q+3)
	var bit=(i-4)*6
	var lo=bit/8
	var end=mini(bit+5,data[ZIP].size()*8-1)
	var span="octet %d, bits %d à %d"%[lo,7-bit%8,7-end%8]
	if end/8>lo: span="octets %d et %d (bits %d–0 et 7–%d)"%[lo,lo+1,7-bit%8,7-end%8]
	var text="« %s » encode une partie du flux compressé, %s."%[String.chr(bytes[i]),span]
	return item("Caractère Base64",text,q,q+3,ZIP,lo)

func compressed(bytes,i):
	var n=bytes.size()
	var link=4+i*8/6
	if i<2:
		return item("En-tête zlib","Méthode DEFLATE et taille de fenêtre." if i==0 else "Indicateurs de compression et contrôle de l’en-tête.",0,1,MP,link)
	if i>=n-4: return item("Contrôle Adler-32","Octet %d sur 4 du contrôle du JSON décompressé, poids fort en premier."%(i-n+5),n-4,n-1,MP,link)
	return item("Flux DEFLATE","Les bits codent des symboles ou des répétitions. Pour retrouver les champs, ouvre JSON.",i,i,MP,link)

# Store.encode emits compact JSON. Track delimiters, strings (including
# escaped quotes), object paths and array indices directly on its UTF-8 bytes.
func mark(lo,hi,path,role):
	var span=[lo,hi,path,role]
	for j in range(lo,hi+1): spans[j]=span

func token_end(raw,i):
	if raw[i]==34:
		i+=1
		while i<raw.size() and raw[i]!=34:
			i+=2 if raw[i]==92 else 1
		return i+1
	while i<raw.size() and raw[i] not in [9,10,13,32,44,93,125]: i+=1
	return i

# Index the original UTF-8 bytes, including whitespace and object order.
# The shared decoder checks the avatar. This pass only describes the file.
func read_file(raw):
	if raw.is_empty() or raw.size()>16384 or raw.has(0): return {}
	var text=raw.get_string_from_utf8()
	if text.to_utf8_buffer()!=raw: return {}
	var d=Store.decode(text)
	if not d: return {}
	spans.resize(raw.size())
	var end=index_json(raw,0,"")
	if end<0 or spacing(raw,end,"")!=raw.size(): return {}
	data[FILE]=raw
	kind=FILE_ID
	return d

func spacing(raw,i,path):
	var start=i
	while i<raw.size() and raw[i] in [9,10,13,32]: i+=1
	if i>start: mark(start,i-1,path,"Espacement")
	return i

func index_json(raw,i,path,depth=0):
	i=spacing(raw,i,path)
	node_count+=1
	if depth>(32 if standalone else 16) or i>=raw.size() or node_count>12000: return -1
	lookup[path]=i
	if raw[i] not in [123,91]:
		var stop=token_end(raw,i)
		if stop<=i or stop>raw.size(): return -1
		mark(i,stop-1,path,"Valeur")
		return stop
	var obj=raw[i]==123
	var container="objet" if obj else "tableau"
	mark(i,i,path,"Début · "+container)
	i=spacing(raw,i+1,path)
	var n=0
	while i<raw.size() and raw[i] not in [125,93]:
		if n>0:
			if raw[i]!=44: return -1
			mark(i,i,path,"Séparateur")
			i=spacing(raw,i+1,path)
			if i>=raw.size(): return -1
		var child=path+"[%d]"%n
		if obj:
			if raw[i]!=34: return -1
			var end=token_end(raw,i)
			if end>=raw.size(): return -1
			var key=JSON.parse_string(raw.slice(i,end).get_string_from_utf8())
			if not key is String or key.length()>(512 if standalone else 128): return -1
			if standalone and (key.is_empty() or "." in key or "[" in key or "]" in key):
				child=path+"["+JSON.stringify(key)+"]"
			else: child=(path+"." if path else "")+key
			if child.length()>1024: return -1
			mark(i,end-1,child,"Clé")
			end=spacing(raw,end,child)
			if end>=raw.size() or raw[end]!=58: return -1
			mark(end,end,child,"Lien clé / valeur")
			i=end+1
		i=index_json(raw,i,child,depth+1)
		if i<0: return -1
		i=spacing(raw,i,path)
		n+=1
	if i>=raw.size(): return -1
	mark(i,i,path,"Fin · "+container)
	return i+1

static func field_title(key):
	if key in D.KEYS: return LABELS[D.KEYS.find(key)]
	if key.begins_with("custom."): return "Couleur personnalisée"
	if key.begins_with("outfit."): return CLOTHES.get(key.trim_prefix("outfit."),"Tenue")
	return PLAZA.get(key,"")

func json_field(raw,i):
	var s=spans[i]
	var path=s[2] if s[2] else "document"
	var key=path.trim_prefix("avatar.")
	var offset=CORE.get(key,D.KEYS.find(key)+45 if key in D.KEYS else -1)
	var value=raw.slice(s[0],s[1]+1).get_string_from_utf8()
	var desc="%s  ·  %s  ·  %d/%d en UTF-8"%[s[3],value.left(30),i-s[0]+1,s[1]-s[0]+1]
	if s[3]=="Espacement": desc="Mise en forme du JSON  ·  "+{9:"tabulation",10:"saut de ligne",13:"retour chariot",32:"espace"}[raw[i]]
	if s[3]=="Valeur" and key=="raw":
		desc="Identifiant source retiré pour le partage." if value=='""' else "Données CharInfo sources en Base64."
	if s[3]=="Valeur" and key!="raw":
		var title=field_title(key)
		if title:
			var part=value.left(19)+"…" if value.length()>20 else value
			desc="%s  ·  %s  ·  %d/%d en UTF-8"%[title,part,i-s[0]+1,s[1]-s[0]+1]
		if key=="outfit.art" and i>s[0] and i<s[1]:
			var cell=i-s[0]-1
			desc="Motif du vêtement  ·  ligne %d, colonne %d  ·  encre %s"%[1+cell/12,1+cell%12,String.chr(raw[i])]
	return item(path,desc,s[0],s[1],CHAR if offset>=0 else "",offset)

func wire_field(i):
	if i<8: return item("Nonce en clair","L’octet %d de Ver3 sert à construire le nonce de chiffrement."%(i+12),0,7,VER,i+12)
	if i<96:
		var at=i-8 if i<20 else i
		var field=ver_field(data[VER],at)
		return item("Ver3 chiffré  ·  "+field[0],"AES-CCM protège l’octet %d de Ver3. Sa valeur en clair est 0x%02X."%[at,data[VER][at]],i,i,VER,at)
	if i<112 or i>=128:
		var start=96 if i<112 else 128
		return item("Authentification AES-CCM","Octet %d sur 16 de la balise qui vérifie %s."%[i-start+1,"Ver3" if i<112 else "l’extension Switch 2"],start,start+15)
	if i==112: return item("Signature Switch 2","0x11 annonce un second bloc authentifié.",112,112)
	return item("Extension chiffrée","AES-CCM protège l’octet %d de l’extension Switch 2."%(i-113),i,i,EXT,i-113)

func ver_field(bytes,i):
	var pos=i+8 if i<12 else (i-12 if i<20 else i)
	if i>=26 and i<46: return name_unit(bytes,26,i)
	if i>=48 and i<72:
		var parts=[]
		var bit=(i-48)*8
		while bit<(i-47)*8:
			var first=bit
			var key=layout[bit]
			while bit<(i-47)*8 and layout[bit]==key: bit+=1
			var field="Réservé" if not key else LABELS[key-45]
			var bits=str(first%8) if bit-first==1 else "%d–%d"%[first%8,(bit-1)%8]
			parts.append(bits+" "+field.to_lower())
		return item("Réglages Ver3  ·  bits 0 à 7","  /  ".join(parts),i,i,WIRE,i)
	for row in [[0,0,"Version","Format Ver3 de la 3DS et de la Wii U."],[1,1,"Droits","La copie du Mii est autorisée."],[2,3,"Origine","Paramètres de provenance compatibles 3DS."],[4,11,"Identifiant système","Généré pour cet export."],[12,15,"Identifiant Mii","Entre aussi dans le nonce en clair."],[16,21,"Identifiant de console","Valeur aléatoire pour cet export."],[22,23,"Réservé","Complété par des zéros."],[24,24,"Genre","Bit 0 du profil. Date de naissance non renseignée."],[25,25,"Couleur favorite","Indice de palette sur les bits 2 à 5."],[46,46,"Taille","Curseur de 0 à 127."],[47,47,"Corpulence","Curseur de 0 à 127."],[72,91,"Nom du créateur","Zone UTF-16LE laissée vide."],[92,93,"Réservé","Complété par des zéros."],[94,95,"CRC-16","Contrôle des 94 premiers octets, poids fort en premier."]]:
		if i>=row[0] and i<=row[1]: return item(row[2],row[3],row[0],row[1],WIRE,pos)
	return []

func extension(i):
	if i==0: return item("Version de l’extension","Format 1 des données supplémentaires Switch 2.",0,0,WIRE,113)
	if i>8: return item("Réserve Switch 2","Ces six octets sont laissés à zéro.",9,14,WIRE,i+113)
	var k=extras[i-1]
	return item(LABELS[k-45],"Valeur étendue du champ %s, octet %d du CharInfo converti."%[D.KEYS[k-45],k],i,i,WIRE,i+113)
