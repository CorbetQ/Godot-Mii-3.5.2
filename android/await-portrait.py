"""Wait for the first 3D portrait on the clean Android CI emulator."""
import io, pathlib, subprocess, sys, time
from PIL import Image
start = time.monotonic()
deadline = start + 70
while time.monotonic() < deadline:
    # Screen capture waits on a GPU fence. SwiftShader can hold it for
    # more than 15 s during cold compilation, even when Android is responsive.
    # Share the portrait deadline across retries, including readback time.
    try:
        data = subprocess.check_output(
            ["adb", "exec-out", "screencap", "-p"],
            timeout=max(1, min(45, deadline - time.monotonic())),
        )
        im = Image.open(io.BytesIO(data)).convert("RGB")
    except (subprocess.TimeoutExpired, subprocess.CalledProcessError, OSError) as exc:
        print("Nouvelle tentative de capture", type(exc).__name__, flush=True)
        time.sleep(1)
        continue
    pathlib.Path(sys.argv[1]).write_bytes(data)
    im.thumbnail((180,370))
    if sum(1 for r,g,b in im.getdata() if r>g+15 and g>b+17 and g>84)>100:
        print(sys.argv[1], "portrait visible", round(time.monotonic()-start,1), "s après am start")
        break
    time.sleep(1)
else:
    raise RuntimeError("Premier portrait absent après 70 s")
