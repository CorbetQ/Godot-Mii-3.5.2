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
    deadline = time.monotonic() + 55
    while time.monotonic() < deadline:
        result = adb("exec-out", "uiautomator", "dump", "/dev/tty")
        if "<hierarchy" in result and "</hierarchy>" in result:
            tree = ET.fromstring(result[result.index("<hierarchy"):result.index("</hierarchy>")+12])
            if any(n.get("package")==package for n in tree.iter()):
                return tree
        time.sleep(1)
    (out / "no-ui.png").write_bytes(adb("exec-out", "screencap", "-p", binary=True))
    raise RuntimeError("Mii Plaza UI unavailable after 55 s")

def shot(name):
    time.sleep(1.6)
    retro_home = name in ("retro-nes","retro-snes","retro-vb","retro-gb","retro-n64")
    for attempt in range(40):
        data = adb("exec-out", "screencap","-p",binary=True)
        (out / (name+".png")).write_bytes(data)
        if retro_home:
            # SwiftShader may display the menu before the first GLES frame.
            # Sample only the face area, including four-colour displays where
            # the standard warm complexion check cannot work.
            im = Image.open(io.BytesIO(data)).convert("RGB")
            w,h = im.size
            face = im.crop((w*2//5,h*15//100,w*3//5,h*26//100))
            hist = face.getcolors(face.width*face.height)
            if sum(count>=60 for count,_ in hist) >= 3:
                print(name,"portrait visible",attempt,flush=True)
                break
            time.sleep(1)
            continue
        if name not in ("accueil","accueil-500","atelier","bibliotheque","reprise","graphismes"):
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
        txt=n.get("content-desc","") or n.get("text","")
        if txt.startswith(label) and n.get("clickable")=="true":
            x,y,r,b=map(int,re.findall(r'\d+',n.get("bounds")))
            adb("shell","input","tap",str((x+r)//2),str((y+b)//2))
            return
    raise RuntimeError(label+" missing: "+str([n.get("content-desc") for n in tree.iter() if n.get("content-desc")]))

def share_qr(share):
    tap(share, "Code QR")
    enlarge = "Agrandir le code QR"
    close = "Fermer le code QR"
    def control(tree, label):
        return next((n for n in tree.iter() if n.get("content-desc")==label and
                     n.get("clickable")=="true" and n.get("package")==package), None)
    for _ in range(6):
        if control(dump(), enlarge) is not None:
            break
        time.sleep(0.5)
    tap(shot("partage-qr"), enlarge)
    panel = control(shot("partage-qr-agrandi"), close)
    assert panel is not None, "Agrandissement du QR indisponible"
    # Check the two upper finder patterns on the rendered screen. A title
    # or a clickable empty image alone must not pass the test.
    bounds = tuple(map(int, re.findall(r'\d+', panel.get("bounds"))))
    frame = Image.open(out / "partage-qr-agrandi.png").convert("L").crop(bounds)
    binary = frame.point(lambda v: 1 if v < 128 else 0).tobytes()
    for y in range(frame.height):
        row = binary[y*frame.width:(y+1)*frame.width]
        runs = list(re.finditer(b"\x01+", row))
        if len(runs) < 6:
            continue
        pitch = len(runs[0][0])
        if pitch < 3:
            continue
        marker = b"\x01"*pitch + b"\x00"*pitch + b"\x01"*(3*pitch) + b"\x00"*pitch + b"\x01"*pitch
        if row.startswith(marker, runs[0].start()) and row.endswith(marker, 0, runs[-1].end()):
            assert min(runs[0].start(), frame.width-runs[-1].end()) >= 4*pitch
            print("QR agrandi", pitch, "px par module")
            break
    else:
        raise AssertionError("Repères du QR absents ou flous")
    adb("shell","input","keyevent","KEYCODE_BACK")
    assert control(dump(), enlarge) is not None, "Le premier retour doit fermer le zoom"
    adb("shell","input","keyevent","KEYCODE_BACK")
    share = dump()
    assert control(share, "Code QR") is not None, "Retour au partage attendu"
    return share

def start():
    adb("shell","am","start","-W","-n",package+"/.MainActivity")
    time.sleep(4)

def retro_profiles(state,write):
    """Reuse the disposable CI-only profile on a cold launch for each console."""
    import json
    tag="log.tag.PlazaAudio"
    previous=adb("shell","getprop",tag)
    try:
        adb("shell","setprop",tag,"D")
        for key,index,voices,primary in (
            ("nes",1,4,0x982220), ("snes",2,8,0x52318c),
            ("gb",3,4,0x0b251b), ("vb",8,6,0xff0000), ("n64",4,12,0xffce31)):
            adb("shell","am","force-stop",package)
            state["settings"].update(style=key,console=index,dark=False,music=True,music_level=70)
            write(json.dumps(state,ensure_ascii=False).encode())
            start()
            pid=adb("shell","pidof",package)
            name="retro-"+key
            dump()  # Wait for the app window before capturing a cold launch.
            tree=shot(name)
            assert any(n.get("content-desc")=="Réglages" for n in tree.iter()),name
            # A large flat region of the title bar must match this profile.
            pixels=Image.open(out/(name+".png")).convert("RGB")
            rgb=tuple((primary>>n)&255 for n in (16,8,0))
            count=sum(all(abs(a-b)<=1 for a,b in zip(p,rgb))
                      for p in pixels.crop((0,0,pixels.width,pixels.height//4)).getdata())
            assert count>1500,(name,count)
            # On SwiftShader a bad palette fetch left NES scenery black
            # and SNES faces magenta. Check both the sky and sprite.
            w,h=pixels.size
            face=pixels.crop((w*2//5,h*15//100,w*3//5,h*26//100))
            hist=face.getcolors(face.width*face.height)
            sky=pixels.crop((w//7,h*16//100,w//3,h*27//100))
            if key in ("nes","snes"):
                assert sum(b>140 and b>r+15 for r,g,b in sky.getdata())>500, (key,"sky")
                assert sum(r>150 and r>g+8 and g>b+8 for r,g,b in face.getdata())>150, (key,"skin")
            if key in ("gb","vb"):
                assert sum(n>=60 for n,_ in hist)==4, (key,"shades",len(hist))
            message=f"retro_playing profile=retro_{key} mode=0 voices={voices}"
            for _ in range(12):
                log=adb("logcat","-d","--pid="+pid,"-s","PlazaAudio:D")
                if message in log:
                    break
                time.sleep(1)
            (out/(name+"-audio.txt")).write_text(log)
            assert message in log,(name,log[-500:])
            print(name,count,message)
            if key=="gb":
                tap(tree,"Partage")
                shot("retro-gb-partage")
            if key=="snes":
                tap(tree,"Réglages")
                tap(shot("retro-snes-reglages"),"Musique et sons")
                shot("retro-snes-son")
    finally:
        adb("shell","setprop",tag,previous or "I")


def crowded_square(retro_only=False):
    """Only overwrite the profile generated by this test on a fresh Actions AVD."""
    import json, os
    if os.environ.get("GITHUB_ACTIONS")!="true":
        return
    assert adb("get-serialno").startswith("emulator-") and any(adb("shell","getprop",key)=="1" for key in ("ro.kernel.qemu","ro.boot.qemu"))
    path="/data/user/0/"+package+"/files/plaza.json"
    adb("shell","am","force-stop",package)
    original=adb("exec-out","cat",path,binary=True)
    state=json.loads(original)
    assert len(state["people"])==1
    base=state["people"][0]
    state["people"]=[
        dict(base,name=f"Mii {n+1}",hair_color=n%8, color=n%12,
             island_hair=1+n%70, island_eye=1+n//70)
        for n in range(500)
    ]
    def write(blob):
        # Use the existing inode, owner, mode and SELinux label.
        sp.run(["adb","shell","-T","cat > "+path],input=blob,check=True,timeout=45)
    tag="log.tag.PlazaAudio"
    previous=adb("shell","getprop",tag)
    try:
        if retro_only:
            retro_profiles(json.loads(original),write)
            return
        assert state["settings"]["power_saver"] is False
        adb("shell","setprop",tag,"D")
        state["settings"].update(music=True,music_level=70,crowd_limit=500)
        write(json.dumps(state,ensure_ascii=False).encode())
        start()
        pid=adb("shell","pidof",package)
        tap(shot("accueil-500"),"Ma Plaza")
        shot("arrivees")
        time.sleep(30)
        plaza=shot("place-500")
        (out/"place-memory.txt").write_text(adb("shell","dumpsys","meminfo",package))
        tap(plaza,"Loupe")
        zoom=shot("place-loupe")
        # Locale-independent back gesture. Check that the view reset in place.
        assert any(n.get("content-desc") == "→" for n in zoom.iter())
        adb("shell","input","keyevent","KEYCODE_BACK")
        reset=shot("place-retour")
        assert any(n.get("content-desc") == "Loupe" for n in reset.iter())
        adb("shell","input","keyevent","KEYCODE_BACK")
        shot("apres-place")
        # The mixer reports its cursor after a real AudioTrack write on entry,
        # Loupe and Back. A single initial block and advancing positions prove
        # the camera did not restart the piece or retrigger a lower tier.
        log=adb("logcat","-d","--pid="+pid,"-s","PlazaAudio:D")
        (out/"place-audio.txt").write_text(log)
        snapshots=re.findall(r"plaza_playing population=(\d+) tier=(\d+) requested=(\d+) frame=(\d+)",log)
        assert len(snapshots)>=3 and all(s[:3]==("500","7","7") for s in snapshots),log[-900:]
        frames=[int(s[3]) for s in snapshots]
        assert frames[0]==480 and all(a<b for a,b in zip(frames,frames[1:])),frames
        assert "home_playing" in log.rsplit("plaza_playing",1)[1],log[-900:]
        print("Bal des voisins P7, curseurs",frames)
        retro_profiles(json.loads(original),write)
    finally:
        adb("shell","setprop",tag,previous or "I")
        adb("shell","am","force-stop",package)
        write(original)

try:
    start()
    home=shot("accueil")
    tap(home,"Modifier " if any(n.get("content-desc","").startswith("Modifier ") for n in home.iter()) else "Créer mon Mii")
    editor=shot("atelier")
    tap(editor,"Enregistrer")
    profile=shot("fiche")
    if "--retro" in sys.argv:
        crowded_square(retro_only=True)
        sys.exit(0)
    adb("shell","am","force-stop",package)
    start()
    home=shot("reprise")
    assert any(n.get("content-desc", "").startswith("Modifier ") for n in home.iter()), "Mii absent après redémarrage"
    tap(home,"Bibliothèque")
    library=shot("bibliotheque")
    tap(library,"Partage")
    share=share_qr(shot("partage"))
    tap(share,"Réglages")
    prefs=shot("reglages")
    tap(prefs,"Graphismes")
    graphics=shot("graphismes")
    tap(graphics,"Suivre l’économiseur")
    time.sleep(1)
    adb("shell","input","keyevent","KEYCODE_HOME")
    time.sleep(2)
    start()
    shot("apres-pause")
    crowded_square()
finally:
    (out/"logcat.txt").write_text(adb("logcat","-d","-t","5500"))
