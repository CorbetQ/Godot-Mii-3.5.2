"""Wait for the first 3D portrait on the clean Android CI emulator."""
import io, pathlib, subprocess, sys, time
from PIL import Image
start = time.monotonic()
while time.monotonic() - start < 70:
    data = subprocess.check_output(["adb", "exec-out", "screencap", "-p"], timeout=15)
    pathlib.Path(sys.argv[1]).write_bytes(data)
    im = Image.open(io.BytesIO(data)).convert("RGB")
    im.thumbnail((180,370))
    if sum(1 for r,g,b in im.getdata() if r>g+15 and g>b+17 and g>84)>100:
        print(sys.argv[1], "portrait visible", round(time.monotonic()-start,1), "s après am start")
        break
    time.sleep(1)
else:
    raise RuntimeError("Premier portrait absent après 70 s")
