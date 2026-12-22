"""Pack the population simulator into a single page for offline listening."""
import base64
import sys
from pathlib import Path

here = Path(__file__).resolve().parent
bank = here.parents[2] / "android/src/main/res/raw/neighbors.bin"
data = base64.b64encode(bank.read_bytes()).decode("ascii")
player = (here / "index.html").read_text()
worker = (here / "bal.js").read_text()
assert player.count("<!--BAL-PACK-->") == 1 and "</script" not in worker
embed = f'<script type="text/plain" id="worker">{worker}</script>'
embed += f'<script type="text/plain" id="bank">{data}</script>'
Path(sys.argv[1]).write_text(player.replace("<!--BAL-PACK-->", embed))
