"""Fresh CI emulator only. Exercise installed APK and collect diagnostic captures."""
import io, re, subprocess as sp, sys, time
from pathlib import Path
from PIL import Image
import xml.etree.ElementTree as ET

package = "fr.corbetq.plaza"
out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
def adb(*args, binary=False):
    data = sp.check_output(['adb', *args], timeout=70)
    return data if binary else data.decode().strip()

def dump():
    for _ in range(6):
        result = adb("exec-out", "uiautomator", "dump", "/dev/tty")
        if "<hierarchy" in result:
            return ET.fromstring(result[result.index("<hierarchy"):result.index("</hierarchy>")+12])
        time.sleep(1)
    raise RuntimeError("UI tree unavailable")

def shot(name):
    time.sleep(1.6)
    for attempt in range(12):
        data = adb("exec-out", "screencap","-p",binary=True)
        (out / (name+".png")).write_bytes(data)
        if name not in ("atelier","bibliotheque","reprise","graphismes"):
            break
        # The default character has a warm complexion. Exclude its full-size
        # stage when checking the editor tiles and exclude captions in all views.
        im = Image.open(io.BytesIO(data)).convert("RGB")
        im.thumbnail((180,370))
        area = im.crop((0,int(im.height*.70),im.width,im.height)) if name=="atelier" else im
        warm = sum(1 for r,g,b in area.getdata() if r>g+15 and g>b+17 and g>84)
        if warm>100:
            print(name, "portrait visible", attempt, warm)
            break
        time.sleep(1)
    else:
        raise AssertionError("Portrait non rendu dans "+name)
    tree=dump()
    ET.ElementTree(tree).write(out / (name+".xml"),encoding="utf-8")
    assert any(n.get("package")==package for n in tree.iter()),name
    return tree

def tap(tree,label):
    for n in tree.iter():
        txt=n.get("content-desc","")
        if txt.startswith(label) and n.get("clickable")=="true":
            x,y,r,b=map(int,re.findall(r'\d+',n.get("bounds")))
            adb("shell","input","tap",str((x+r)//2),str((y+b)//2))
            return
    raise RuntimeError(label+" missing: "+str([n.get("content-desc") for n in tree.iter() if n.get("content-desc")]))

def start():
    adb("shell","am","start","-W","-n",package+"/.MainActivity")
    time.sleep(4)

try:
    start()
    home=shot("accueil")
    tap(home,"Modifier " if any(n.get("content-desc","").startswith("Modifier ") for n in home.iter()) else "Créer mon Mii")
    editor=shot("atelier")
    tap(editor,"Enregistrer")
    profile=shot("fiche")
    adb("shell","am","force-stop",package)
    start()
    home=shot("reprise")
    assert any(n.get("content-desc", "").startswith("Modifier ") for n in home.iter()), "Mii absent après redémarrage"
    tap(home,"Bibliothèque")
    library=shot("bibliotheque")
    tap(library,"Partage")
    share=shot("partage")
    tap(share,"Réglages")
    prefs=shot("reglages")
    tap(prefs,"Graphismes")
    shot("graphismes")
    adb("shell","input","keyevent","KEYCODE_HOME")
    time.sleep(2)
    start()
    shot("apres-pause")
finally:
    (out/"logcat.txt").write_text(adb("logcat","-d","-t","5500"))
