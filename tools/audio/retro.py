"""Re-orchestrate the original scores for the Android console looks.

Run from anywhere with Python, NumPy and SciPy. No external recording needed.
The phone only schedules the compiled notes and interpolates short samples.
"""
from pathlib import Path
import argparse
from collections import defaultdict
import io
import json
import math
import struct
import sys
import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'audio/like-you'))
import score
import instruments

RATE = 48000
CHASSE = ROOT / "tools/audio/chasse/score.json"
RAW = ROOT / "android/src/main/res/raw"
HOME, LEAD, PAD = 4, 7, 8
HOME_PARTS = {HOME, LEAD, PAD}
HOME_PERIOD = 4_800_000
# Calibrated against the output of the Java mixer. B, P, H, M in order.
HOME_MIX = {
    "nes":  (.22, .82, .061, .397),
    "gb":   (.21, .85, .058, .410),
    "vb":   (.20, .83, .056, .280),
    "snes": (.26, .79, .041, .173),
    "n64":  (.24, .69, .035, .159),
}
# noise / drum, bass, top line, harmonic or answering voices, optional pad
BUDGET = {
    "nes":  (1, 1, 1, 1, 0),  # no DPCM
    "gb":   (1, 1, 1, 1, 0),
    "vb":   (1, 1, 1, 3, 0),
    "snes": (2, 1, 1, 3, 1),
    "n64":  (3, 1, 2, 4, 2),
}
ROOTS = dict(bass=42, keys=63, pluck=63, pizz=69, cello=57, funk=57,
             marimba=65, bubble=72, whistle=72, bell=77, xylo=72, brass=60)
DRUMS = ["kick", "snare", "hat", "bongo", "stick"]


def clock(style, hz, bass):
    """Integer timer reloads. Nominal NTSC CPU, handheld oscillator or VSU."""
    tick = {"nes": 1789773 / (32 if bass else 16),
            "gb": 65536 if bass else 131072, "vb": 5000000 / 32}[style]
    return tick / min(2048, max(1, round(tick / hz)))


def noise(style, name):
    """LFSR percussion lane, clock sweep for a short unpitched thump."""
    n = 9000
    state = 0x7fff if style != "gb" else 0x7f
    bits = np.empty(n)
    tap = 6 if style == "vb" else 1
    for i in range(n):
        state = (state >> 1) | (((state ^ (state >> tap)) & 1) << 14)
        bits[i] = 1 if state & 1 else -1
    t = np.arange(n) / RATE
    rate, decay = {"kick": (930, .033), "snare": (4800, .036), "hat": (14900, .018),
                   "stick": (7800, .011), "bongo": (2300, .022)}[name]
    if style == "gb":
        rate *= .76
        decay *= .75
    if style == "vb":
        rate *= 1.26
    pos = (rate * t + (32 * (1 - np.exp(-t / .012)) if name == "kick" else 0)).astype(int)
    wave = bits[pos] * np.rint(15 * np.exp(-t / decay)) / 15
    if name == "hat":
        wave = np.diff(wave, prepend=0)
    return signal.resample_poly(wave, 1, 2)


def table(style, kind):
    """Render a short, band-softened cycle from the console's native steps."""
    if style == "vb":
        x = np.arange(32) * np.pi / 16
        shape = [np.sin(x) + .27*np.sin(2*x) + .1*np.sin(3*x),
                 np.tanh(2.4*np.sin(x)) + .15*np.sin(5*x),
                 np.sin(x + .64*np.sin(x)), np.sin(x) + .35*np.sin(3*x + .25),
                 np.sin(x) + .36*np.sin(2*x) + .13*np.sin(5*x)][kind]
        wave = np.rint(31.5 * (1 + shape / max(abs(shape)))) - 31.5
    elif kind == 0:
        if style == "gb":
            phase = np.arange(32)*np.pi/16
            wave = np.rint(7.5 + 6*np.sin(phase) + 1.5*np.sin(phase*2)) - 7.5
        else:
            wave = np.r_[np.arange(16), np.arange(15,-1,-1)] - 7.5
    else:
        wave = (np.arange(8) < {1:4, 2:2, 3:1}[kind]).astype(float)
    wave -= wave.mean()
    wave = np.repeat(wave, 128 // len(wave))
    # Smooth the most piercing upper partials for headphones.
    f = np.fft.rfft(wave)
    f *= np.exp(-np.power(np.arange(len(f)) / 8., 2))
    return np.fft.irfft(f)


def sample(style, kind):
    """Small original PCM instruments. Quantize residuals per 16-sample block."""
    if kind in DRUMS:
        x = instruments.percussion(kind, 0)
    else:
        x = instruments.voice(kind, ROOTS[kind], 2.45, 0, 0.)
    hz = 16000 if style == "snes" else 24000
    y = signal.resample_poly(x, hz, RATE).astype(float)
    if style == "snes":
        # BRR-inspired 15/16 predictor, followed by a soft four-tap read.
        residual = np.diff(y, prepend=0) + np.r_[0, y[:-1]]/16
        blocks = np.pad(residual, (0, -len(y)%16)).reshape(-1,16)
        scale = np.exp2(np.ceil(np.log2(np.maximum(abs(blocks).max(axis=1)/7, 1.e-5))))[:,None]
        decoded = (np.clip(np.rint(blocks/scale), -8, 7) * scale).ravel()
        y = signal.lfilter([1], [1,-15/16], decoded)
        y = np.convolve(y, [.08, .42, .42, .08], "same")
    else:
        # Differential PCM colour with a gentler, higher-bandwidth residual.
        blocks = np.pad(np.diff(y, prepend=0),(0, -len(y)%16)).reshape(-1,16)
        scale = np.maximum(abs(blocks).max(axis=1)/7,1.e-5)[:,None]
        decoded = np.rint(blocks/scale) * scale
        decoded += (blocks-decoded).mean(axis=1)[:,None]
        y = np.cumsum(decoded.ravel())
    if kind not in DRUMS and kind != "bass":
        delay = round(hz*(.113 if style == "snes" else .067))
        y[delay:] += y[:-delay]*(.20 if style == "snes" else .115)
    return y, hz


class Bank:
    def __init__(self, style):
        self.style = style
        self.widths = BUDGET[style]
        self.parts = {}
        self.waves = {}
        self.pcm = style in ("snes", "n64")

    def instrument(self, kind, pitch, soften=False):
        bass = kind == "bass"
        osc = not self.pcm and kind not in DRUMS
        if kind == "pad":
            # One gently filtered held waveform per lane, with no keyboard
            # attack, hidden counterline or echo from a previous chord.
            key = "pad"
            hz = 440 * 2**((pitch-69)/12)
            if not self.pcm:
                hz = clock(self.style, hz, False)
            if key not in self.waves:
                if self.pcm:
                    phase = np.arange(128)*np.pi/64
                    y = np.sin(phase)+(.20 if self.style=="snes" else .13)*np.sin(2*phase)
                    y += .055*np.sin(3*phase)
                elif self.style=="vb":
                    y = table(self.style, 0)
                else:
                    # Use a soft 50%-duty pulse (Game Boy and NES).
                    y = table(self.style, 1)
                    y = np.fft.irfft(np.fft.rfft(y)*np.exp(-(np.arange(65)/3.)**2))
                self.wave(key,y,True)
            return (*self.waves[key],round(4096*128*hz/RATE),True)
        if osc:
            if bass:
                key = 0
            elif self.style == "vb":
                key = 1 + list(ROOTS).index(kind)%4
            elif self.style == "gb":
                key = 3 if kind in ("pizz", "xylo", "bubble") else 1 if kind in ("keys", "pluck", "brass") else 2
            else:
                key = 2 if kind in ("pizz", "pluck", "xylo", "brass", "bubble", "funk") else 1
            pitch_hz = clock(self.style, 440 * 2**((pitch-69)/12), bass)
            step = 128*pitch_hz/RATE
            index = key
            if soften and self.style in ("nes","gb"):
                key = ("rounded",index)
            if key not in self.waves:
                y = table(self.style, index)
                if key != index:
                    # Soften upper pulse harmonics on exposed solo notes.
                    y = np.fft.irfft(np.fft.rfft(y)*np.exp(-(np.arange(65)/5.2)**2))
                self.wave(key, y, True)
        else:
            key = kind
            hz = 24000 if self.style != "snes" else 16000
            if key not in self.waves:
                data, hz = sample(self.style,kind) if self.pcm else (noise(self.style,kind), hz)
                self.wave(key, data, False)
            step = (1 if kind in DRUMS else 2**((pitch-ROOTS[kind])/12)) * hz / RATE
        return (*self.waves[key], round(step*4096), osc)

    def wave(self, key, y, loop):
        y = y / np.max(abs(y))
        values = np.rint(32000*y).astype(">i2")
        self.waves[key] = (len(self.waves), values, loop)

    def inherit(self, path):
        """Keep ALL non-home PCM, timing and gains from the installed bank.

        This allows an offline home-only build without running any generator
        for the Workshop, the game, saving or Sharing.
        """
        src = io.BytesIO(path.read_bytes())
        def read(fmt):
            return struct.unpack(">"+fmt, src.read(struct.calcsize(">"+fmt)))
        magic, width, parts, nw = read("4sBBB")
        if magic not in (b"MRP1", b"MRP2") or width != sum(self.widths):
            raise ValueError(f"{path}: wrong console bank")
        waves = []
        for i in range(nw):
            length, loop = read("I?")
            waves.append((np.frombuffer(src.read(2*length), ">i2"), loop))
        for _ in range(parts):
            part, period, count = read("BIH")
            events = []
            for j in range(count):
                begin,end,step,idx,lane,left,right,decay = read("IIIBBfff")
                if part not in HOME_PARTS:
                    if ('old',idx) not in self.waves:
                        self.waves['old',idx] = len(self.waves), *waves[idx]
                    events.append((begin,end,step,self.waves['old',idx][0],lane,left,right,decay))
            if part not in HOME_PARTS:
                self.parts[part] = period, events
        if src.read() or set(self.parts) - HOME_PARTS != {0,1,2,3,5,6,*range(10,24)}:
            raise ValueError(f"{path}: incomplete or trailing data")

    def write(self, file):
        data = io.BytesIO()
        def write(fmt,*args):
            data.write(struct.pack(">"+fmt,*args))
        # Deduplicate the shared samples, independently of generator order.
        waves = [(loop, values.tobytes()) for _,values,loop in self.waves.values()]
        unique = sorted(set(waves))
        ids = [unique.index(key) for key in waves]
        assert len(unique) <= 32
        write("4sBBB", b'MRP2', sum(self.widths), len(self.parts), len(unique))
        for loop, payload in unique:
            write("I?", len(payload)//2, loop)
            data.write(payload)
        for part, (period,events) in sorted(self.parts.items()):
            assert 0 < len(events) <= 2500
            write("BIH",part,period,len(events))
            for event in sorted((*e[:3], ids[e[3]], *e[4:]) for e in events):
                write("IIIBBfff",*event)
        file.write_bytes(data.getvalue())
        print(file.name, len(data.getvalue()), "bytes,", sum(len(v[1]) for v in self.parts.values()), "notes")


class Part:
    def __init__(self, bank, index, seconds, period):
        self.bank = bank
        self.part = index
        self.seconds = seconds
        self.period = period
        self.events = defaultdict(list)

    def note(self, section, channel, at, kind, pitch, beats, amp, pan=0, priority=1):
        if channel >= self.bank.widths[section]:
            return
        lane = sum(self.bank.widths[:section])+channel
        start = round(at * self.seconds * RATE)
        if not 0 <= start < self.period:
            return
        stop = min(self.period, start + round(beats * self.seconds*RATE))
        self.events[lane].append((start,priority,stop,kind,pitch,amp,pan))

    def hit(self, at, kind, volume, pan=0):
        # Core owns percussion. A solo must fit the remaining voice(s).
        if self.part >= 11:
            return
        name = {"clap":"snare", "shake":"hat"}.get(kind,kind)
        lane = min(self.bank.widths[0]-1, 0 if name=="kick" else 1 if name=="snare" else 2)
        weight = dict(kick=1.2, snare=1.6, hat=2.2, bongo=1,stick=1)
        if name == "snare" and not self.bank.pcm:
            volume *= .73
        duration = 12000 if self.part == HOME else .4
        self.note(0,lane,at,name,0,duration,volume*weight[name],pan,
                  dict(kick=5,snare=4,hat=1,bongo=2,stick=3)[name])

    def play(self, at, kind, n, d, v, pan=0, slide=0, echo=False):
        if kind=="bass":
            self.note(1,0,at,kind,n,d+.09,v,0)
        elif self.part==10 and kind in ("keys","bubble"):
            if kind=="keys":
                self.backing[round(at*4)/4].append((n,d))
            else:
                self.note(4,0,at,kind,n,d,v,pan)
        else:
            # One melodic lane on the older chips. Drop quiet doublings first.
            if v < .078 and self.part>=11:
                return
            lane = 1 if kind == "bubble" and self.part>=11 and self.bank.widths[2]==2 else 0
            self.note(2,lane,at,kind,n,d+.08,v*1.14,pan,
                      1 if kind in ("bubble","bell") else 2)
            if self.bank.style == "n64" and d > .36:
                self.note(2,1,at+.016,"bell",n,min(d,.45),.048,-pan)
            if self.bank.style == "gb" and d > .32:
                self.note(2,0,at+d*.79,"bubble",n,.15,v*.46,-pan,0)

    def chord(self, at, notes, length, amp, kind="keys", pan=-.2):
        width = self.bank.widths[3]
        if width == 1:
            # Give a single pulse the chord by alternating its chord tones.
            # A shorter reversed ripple in the DMG accompaniment.
            gap = min(.15 if self.bank.style == "gb" else .21,length/len(notes))
            if self.bank.style == "gb":
                notes = notes[::-1]
            for i,n in enumerate(notes):
                self.note(3,0,at+i*gap,kind,n,gap*.92,amp,pan)
        else:
            for i,n in enumerate(notes):
                self.note(3,i,at+i*.018,kind,n,length,amp*.82,pan+.17*i)

    def print_fx(self, _):
        return None

    def finish(self):
        events = []
        bank = self.bank
        for lane, lane_notes in self.events.items():
            ordered = []
            for item in sorted(lane_notes):
                if ordered and item[0]-ordered[-1][0]<RATE*.018:
                    if item[1]>ordered[-1][1]:
                        ordered[-1] = item
                else:
                    ordered.append(item)
            stop = self.period
            for start,_,end,kind,pitch,amp,pan in reversed(ordered):
                wave, samples, loop, step, osc = bank.instrument(kind,pitch, self.part == LEAD)
                if self.part in HOME_PARTS and kind not in DRUMS:
                    # Check the final fixed-point read step as well as the
                    # oscillator reload. Ignore intentional timbral vibrato.
                    if loop:
                        actual = step * RATE / (4096 * 128)
                    else:
                        rate = 16000 if bank.style == "snes" else 24000
                        actual = step * RATE / (4096 * rate) * 440 * 2**((ROOTS[kind]-69)/12)
                    cents = 1200 * math.log2(actual / (440 * 2**((pitch-69)/12)))
                    if abs(cents) > 8:
                        raise ValueError(f"{bank.style} {kind} {pitch}: {cents:+.2f} cents")
                end = min(end,stop,start+((len(samples)-1)*4096//step if not loop else self.period))
                if end-start < RATE*.012:
                    continue
                stop=start
                if bank.style=="nes":
                    pan=0
                if bank.style=="gb":
                    pan=0 if abs(pan)<.14 else math.copysign(.28,pan)
                if bank.style=="vb":
                    pan=round(pan*15)/15
                decay = 0.
                if osc and kind != "pad":
                    decay = {"bass":1.2, "whistle":2, "brass":3, "cello":3,
                             "marimba":7, "pluck":8, "xylo":10, "bubble":8}.get(kind,5)
                    amp *= .62 if kind!="bass" else .83
                elif kind in DRUMS and not bank.pcm:
                    amp *= .55
                elif not osc:
                    amp *= 1.1
                gain = amp * ({"nes":.71,"gb":.71,"vb":.79,"snes":.77,"n64":.79}[bank.style])
                if self.part==3: gain*=.71
                if bank.pcm and self.part in (0,1,2): gain *= .81
                if self.part>=10 and not bank.pcm: gain *= 1.11
                events.append((start,end,step,wave,lane,gain*(1-pan),gain*(1+pan),decay))
        bank.parts[self.part] = self.period, events


def workshop(b):
    for i in range(10):
        p = Part(b,10+i,60/132,4189091)
        if i:
            score.variation(p,i)
        else:
            p.backing = defaultdict(list)
            score.backing(p)
            for beat, items in p.backing.items():
                p.chord(beat,[n for n,_ in items],items[0][1]+.08,.099)
            if b.style == "n64":
                for bar in range(1,49):
                    p.note(4,1,(bar-1)*4,"cello",score.harmony(bar)[1][0],1.2,.09,-.24)
        p.finish()
    class Collect(Part):
        def __init__(self,*args,**kwargs):
            super().__init__(b,5+index,60/132,round(2.78*RATE))
            self.chords = []
        def play(self, at, kind, n, d, v, pan=0, slide=0, echo=False):
            if kind=="keys":
                self.chords.append(n)
            else:
                super().play(at,kind,n,d,v,pan)
        def print_fx(self, _):
            self.chord(2.44,self.chords,1.18,.15)
            self.finish()
    take = score.Take
    try:
        score.Take = Collect
        for index in (0,1):
            score.save(index*3)
    finally:
        score.Take = take


def sharing(b):
    share = json.loads((ROOT / "tools/audio/score.json").read_text())["tracks"]
    for part in range(4):
        slow = part==3
        p = Part(b,part,60/(96 if slow else 128),3840000 if slow else 2880000)
        for group, notes in share.items():
            if not slow and part!=({"drums":0,"bass":1}.get(group,2)):
                continue
            if slow and group=="drums":
                continue
            chords=defaultdict(list)
            for item in notes:
                x = {**item, **(item.get("reading",{}) if slow else {})}
                at,n,d = x["beat"],x["note"],x["duration_beats"]
                vol=x["velocity"]/100*x["level"]
                pan=x["pan"]
                if group=="drums":
                    k={"EggShaker":"hat","kick":"kick","HandClap":"snare",
                       "Claves":"stick","Bongos":"bongo"}[x["id"]]
                    p.hit(at,k,vol*dict(kick=.4,snare=.23,hat=.065,stick=.12,bongo=.14)[k],pan)
                elif group=="bass":
                    p.note(1,0,at,"bass",n,d+.08,.39*vol)
                elif group in ("keys","nylon"):
                    chords[at].append((n,d))
                elif group=="air":
                    p.note(4,0 if pan<=0 else 1,at,"keys",n,d,.078*vol,pan)
                else:
                    if b.style=="n64":
                        instrument={"question":"pizz","answer":"keys","glint":"bell"}[group]
                        if group=="question":
                            p.note(2,1,at+.03,"whistle",n,d+.08,.098*vol,-pan)
                    else:
                        instrument={"question":"whistle","answer":"marimba","glint":"bubble"}[group]
                    p.note(2,0,at,instrument,n,d+.12,.29*vol,pan,1 if group=="glint" else 2)
            for beat, items in chords.items():
                p.chord(beat,[n for n,_ in items],items[0][1]+.08,.105,
                        "keys" if group=="keys" else "pluck",-.21 if group=="keys" else .1)
        p.finish()


def chasing(b, master):
    """Fold one frame-based score onto 4, 6, 8 or 12 physical lanes."""
    if (master["frames"],master["rate"],master["beat"]) != (HOME_PERIOD,RATE,25000):
        raise ValueError("Chassé-croisé clock")
    narrow = b.style in ("nes","gb")
    bed = Part(b,HOME,1/RATE,HOME_PERIOD)
    melody = Part(b,LEAD,1/RATE,HOME_PERIOD)
    spare = Part(b,PAD,1/RATE,HOME_PERIOD) if narrow else None
    tracks = master["tracks"]
    bass,drums,pads,lead = HOME_MIX[b.style]

    for e in tracks["bass"]:
        pitch = e["note"]
        # The 11-bit VSU divider bottoms out at 76.29 Hz. Fold D2 and
        # lower into the neighbouring octave instead of clipping the timer
        # (which would retune Bb1, B1, C2, Db2 and D2 to the same pitch).
        if b.style == "vb" and pitch < 39:
            pitch += 12
        bed.note(1,0,e["start"],"bass",pitch,e["duration"],
                 bass*e["velocity"]/88)
    for name,key,level in (("kick","kick",.18), ("shaker","hat",.041),
                           ("brush","snare",.09), ("rim","stick",.071),
                           ("skin","bongo",.115)):
        for e in tracks[name]:
            bed.hit(e["start"],key,drums*level*e["velocity"]/72)

    # Guide tones (third & seventh or their harmonic substitutes) never
    # arpeggiate. On four-voice chips pulse 2 changes role in Settings.
    for chord in master["chords"]:
        tones = list(chord["guide"])
        if b.style == "snes":
            # Add the extension first, preferring the upper colour tone.
            tones.append(next(n for n in reversed(chord["pad"]) if n not in tones))
        elif b.style == "n64":
            tones = chord["pad"]
        end = chord["start"] + chord["duration"]
        for i,pitch in enumerate(tones):
            part,section,channel = (spare,2,0) if narrow and i==1 else (bed,3,i)
            note = next(e for e in tracks["pad"] if e["note"] == pitch
                        and chord["start"] <= e["start"] < end)
            part.note(section,channel,note["start"],"pad",pitch,end-note["start"],
                      pads*note["velocity"]/63,(-.22,.22,-.09,.09)[i])

    # The lead is monophonic even on PCM devices, so answering families
    # remain distinct. Additional lanes retain score-written countermelodies.
    support = {"nes": [], "gb": [], "snes": [(4,0)], "vb": [(3,2)],
               "n64": [(2,1),(4,0),(4,1)]}[b.style]
    occupied = [0]*len(support)
    for start,_,name,e in sorted(
            ((e["start"],-e["velocity"],name,e)
             for name in master["families"]["M"] for e in tracks[name]),
            key=lambda row: row[:3]):
        primary = e["lead"]
        if primary:
            section,lane = 2,0
        else:
            lane = next((i for i,free in enumerate(occupied) if free <= start),None)
            if lane is None:
                continue
            occupied[lane] = start + e["duration"]
            section,lane = support[lane]
        kind,weight,pan = {
            "keys":("keys",1.,-.16),
            "clarinet":("whistle",.85,.19),
            "violin":("pizz",1.17,-.18),
            "viola":("pizz",1.14,.2),
            "cello":("cello",1.08,.12),
            "ep":("keys",.92,-.17),
            "mallet":("marimba",1.07,.23),
        }[name]
        if e["art"] == "bow":
            kind,weight = "whistle",.73
        elif b.style == "nes" and name == "keys":
            kind = "pluck"
        elif b.style == "n64" and name == "ep":
            kind = "pluck"
        gain = lead*weight*(e["velocity"]/82)*(1. if primary else .62)
        melody.note(section,lane,start,kind,e["note"],e["duration"],gain,pan)
    bed.finish()
    melody.finish()
    if spare:
        spare.finish()


def game(b):
    for i,n in enumerate((60,64,67,72)):
        p=Part(b,20+i,1,RATE//4)
        p.note(2,0,0,"marimba",n,.25,.19)
        p.finish()


def rebuild(home_only=False, out=RAW):
    master = json.loads(CHASSE.read_text())
    out.mkdir(exist_ok=True,parents=True)
    for style in BUDGET:
        bank = Bank(style)
        name = "retro_"+style+".bin"
        chasing(bank,master)
        if home_only:
            bank.inherit(RAW / name)
        else:
            game(bank)
            workshop(bank)
            sharing(bank)
        bank.write(out / name)


if __name__=="__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--home-only", action="store_true", help="keep every other bank part intact")
    cli.add_argument("--out", type=Path, default=RAW)
    args = cli.parse_args()
    rebuild(args.home_only,args.out)
