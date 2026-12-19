"""Factory patches. Run explicitly to reset presets.json."""

from bank import ROOT, save
from copy import deepcopy

osc = [
    dict(wave=w, level=a, semi=n, pw=0.42, cents=0, phase=0, sync=False)
    for w, a, n in [("sine", 1, 0), ("triangle", 0.13, 12), ("square", 0.02, 0)]
]
base = dict(
    amp=[0.004, 0.34, 0.5, 0.13, 1.6],
    tone=[0.003, 0.24, 0.1, 0.13, 2],
    pitch=[0.001, 0.08, 0, 0.1, 2],
    semi=0,
    fine=0,
    pan=0,
    width=1,
    poly=12,
    mode="poly",
    priority="oldest",
    unison=1,
    spread=4,
    glide=0.024,
    filter="lowpass",
    cutoff=8200,
    slope=12,
    resonance=0.707,
    drive=0.83,
    tracking=0.18,
    lfo=[
        dict(shape=s, rate=r, delay=d, fade=f, phase=0, sync=0)
        for s, r, d, f in [
            ("sine", 4.8, 0.22, 0.13),
            ("triangle", 0.37, 0, 0.2),
            ("random", 0.62, 0, 0.42),
        ]
    ],
    routes=[],
    fx=[],
)
P = {}


def add(id, name, engine, db, **kw):
    P[id] = deepcopy(base) | dict(name=name, engine=engine, db=db) | kw


def ops(index, tail):
    return [
        dict(
            env=[0.001, decay, s, 0.18, 2],
            ratio=ratio,
            fixed=0,
            level=1,
            velocity=0.12 if i == 0 else 0.7,
            track=-0.12,
            feedback=fb,
            out=g,
            **{"from": row}
        )
        for i, (ratio, decay, s, g, fb, row) in enumerate(
            [
                (1, tail, 0.68, 0.94, 0, [0, index, 0.085, 0]),
                (2, 0.5, 0.06, 0, 0.08, [0, 0, 0, 0.11]),
                (3, 0.19, 0.04, 0.055, 0, [0, 0, 0, 0.05]),
                (6.96, 0.07, 0, 0.016, 0.06, [0] * 4),
            ]
        )
    ]


add(
    "bass",
    "Basse Feutre",
    "analog",
    -11,
    sample="bass",
    synth_gain=0.122,
    osc=osc,
    amp=[0.006, 0.41, 0.69, 0.085, 1.65],
    mode="mono",
    cutoff=1850,
    drive=1.6,
    routes=[["tone", "cutoff", 0.75, 1]],
    width=0,
)
add(
    "guitar",
    "Guitare Papier",
    "sample",
    -14,
    sample="nylon",
    amp=[0.001, 0.47, 0.72, 0.23, 1.5],
    cutoff=7100,
    strum_ms=[8, 18],
)
add(
    "piano",
    "Piano Velours",
    "fm",
    -24,
    ops=ops(0.34, 1.4),
    amp=[0.005, 1.4, 0.15, 0.22, 2],
    cutoff=6800,
    fx=[dict(type="chorus", mix=0.105, rate=0.55, depth=0.32)],
)
add(
    "flute",
    "Flûte Horizon",
    "wave",
    -20,
    tables=["air", "reed"],
    breath=0.043,
    morph=0.11,
    amp=[0.042, 0.32, 0.78, 0.118, 1.1],
    cutoff=6400,
    routes=[["lfo1", "pitch", 0.065, 1], ["lfo3", "morph", 0.11, 1], ["tone", "noise", 0.04, 1]],
)
for id, name, tail, db in [("ask", "Bulle Aller", 0.15, -19), ("reply", "Bulle Retour", 0.32, -21)]:
    add(
        id,
        name,
        "fm",
        db,
        ops=ops(0.055, 0.16),
        amp=[0.004, tail, 0.03, tail * 0.45, 2],
        sweep=5 if id == "ask" else -0.8,
        sweep_s=0.042,
        pan=-0.21 if id == "ask" else 0.32,
        cutoff=5200 if id == "ask" else 3150,
    )
add(
    "strings",
    "Cordes Courtes",
    "sample",
    -0.5,
    sample="violin",
    amp=[0.002, 0.39, 0.78, 0.23, 1],
    cutoff=8600,
)
add("bow", "Archet", "sample", -4, sample="cello", amp=[0.105, 0.48, 0.8, 0.44, 1], cutoff=4900)
add(
    "pad",
    "Nappe Lecture",
    "wave",
    -33,
    unison=2,
    spread=4,
    tables=["triangle", "air"],
    breath=0.012,
    amp=[0.32, 0.42, 0.76, 0.58, 1.1],
    cutoff=2600,
    routes=[["lfo2", "morph", 0.25, 1], ["lfo3", "pitch", 0.022, 1]],
)
add(
    "wood",
    "Bois Tactile",
    "physical",
    -17,
    model="modal",
    modes=[[1, 1, 0.022], [1.81, 0.59, 0.009]],
    amp=[0.0006, 0.066, 0, 0.012, 1],
    cutoff=5100,
)
add(
    "kick",
    "Grosse Caisse",
    "analog",
    -12,
    osc=[osc[0]],
    sweep=12.3,
    sweep_s=0.053,
    fine=-8,
    amp=[0.0012, 0.155, 0, 0.005, 2.1],
    cutoff=790,
    width=0,
)
add(
    "glass",
    "Verre Mat",
    "fm",
    -22,
    ops=ops(0.18, 0.31),
    amp=[0.006, 0.29, 0.04, 0.12, 2],
    cutoff=3500,
    fx=[dict(type="eq", db=-3, hz=2200)],
)
add(
    "resonator",
    "Cristal",
    "physical",
    -28,
    model="modal",
    modes=[[1, 0.8, 0.078], [2.67, 0.31, 0.053], [4.54, 0.12, 0.021]],
    amp=[0.0009, 0.19, 0, 0.04, 1],
    cutoff=4100,
)
add(
    "paper",
    "Fil de papier",
    "physical",
    -17,
    model="pluck",
    damping=0.974,
    pluck=0.21,
    amp=[0.001, 0.36, 0.33, 0.13, 1.3],
)
for inst, db in [
    ("HandClap", -17),
    ("EggShaker", -19),
    ("Claves", -22),
    ("Bongos", -20),
    ("CajonFlamenco", -25),
]:
    add(
        inst,
        inst,
        "sample",
        db,
        sample=inst,
        amp=[0.0004, 0.15, 0.4, 0.06, 1.2],
        cutoff=11500,
        group=1,
        off_by=1,
    )
hall = dict(type="hall", name="Hall Lecture", decay=2.8, pre=0.032, hp=220, lp=7000, mix=0.24)
schema = {
    "db": ["dB", -60, 6, -18],
    "semi": ["semitones", -24, 24, 0],
    "fine": ["cents", -100, 100, 0],
    "pan": ["L/R", -1, 1, 0],
    "width": ["ratio", 0, 2, 1],
    "cutoff": ["Hz", 30, 21500, 8200],
    "drive": ["ratio", 0.1, 6, 0.83],
    "resonance": ["Q", 0.35, 8, 0.707],
    "unison": ["voices", 1, 8, 1],
    "spread": ["cents", 0, 50, 4],
    "poly": ["voices", 1, 32, 12],
    "glide": ["s", 0.002, 2, 0.024],
    "tracking": ["octave", -1, 1, 0.18],
    "morph": ["ratio", 0, 1, 0.23],
    "breath": ["ratio", 0, 0.28, 0.035],
    "damping": ["ratio", 0.5, 0.9997, 0.986],
    "pluck": ["ratio", 0.02, 0.98, 0.22],
}
specs = {
    "amp/tone/pitch": {
        "attack": ["s", 0.0001, 10, 0.004],
        "decay": ["s", 0.0001, 20, 0.34],
        "sustain": ["ratio", 0, 1, 0.5],
        "release": ["s", 0.0001, 20, 0.13],
        "curve": ["exponent", 0.15, 6, 1.6],
    },
    "lfo": {
        "rate": ["Hz", 0.01, 30, 1],
        "delay": ["s", 0, 8, 0],
        "fade": ["s", 0, 8, 0],
        "phase": ["cycles", 0, 1, 0],
        "sync": ["beats", 0, 8, 0],
    },
    "fx": {
        "mix": ["ratio", 0, 1, 1],
        "hz": ["Hz", 15, 22000, 1500],
        "feedback": ["ratio", -0.72, 0.72, 0.22],
        "decay": ["s", 0.08, 6, 2.8],
        "pre": ["s", 0, 0.3, 0.032],
    },
    "fm": {
        "ratio": ["multiple", 0.1, 16, 1],
        "fixed": ["Hz", 0, 12000, 0],
        "feedback": ["ratio", -0.79, 0.79, 0],
    },
    "osc": {"pw": ["ratio", 0.05, 0.95, 0.5], "phase": ["cycles", 0, 1, 0]},
    "routes": {"curve": ["exponent", 0.12, 6, 1]},
}
save(
    ROOT / "presets.json",
    dict(
        version=1,
        schema=schema,
        parameters=specs,
        patches=P,
        buses={
            "hall": hall,
            "room": dict(type="room", decay=0.43, pre=0.012, mix=0.105),
            "mix": [dict(type="highpass", hz=30), dict(type="eq", hz=290, db=-0.9, q=0.7)],
        },
    ),
)
