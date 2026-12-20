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
                (7, 0.07, 0, 0.012, 0.06, [0] * 4),
            ]
        )
    ]


def bubble(short):
    """Round sine reply with a short, soft wooden attack."""
    operators = ops(0.08 if short else 0.045, 0.63)
    operators[1].update(env=[0.001, 0.104, 0.015, 0.044, 2.4], feedback=0)
    operators[2].update(ratio=4, out=0.11 if short else 0.04, env=[0.001, 0.065, 0, 0.025, 2.7])
    operators[3].update(ratio=2, out=0.24, feedback=0, env=[0.001, 0.46, 0.36, 0.085, 1.53])
    return operators


add(
    "bass",
    "Basse Feutre",
    "analog",
    -11,
    sample="bass",
    # Keep the finger transient and lock the supporting oscillator to the take.
    synth_gain=0.04,
    align_phase=True,
    glide=0.011,
    osc=[osc[0], osc[0] | dict(semi=12, level=0.49), osc[2] | dict(level=0.18)],
    amp=[0.006, 0.62, 0.64, 0.092, 1.41],
    mode="mono",
    tone=[0.004, 0.182, 0.08, 0.08, 1.5],
    cutoff=1070,
    drive=1.12,
    routes=[["tone", "cutoff", 0.89, 1]],
    width=0,
)
add(
    "guitar",
    "Guitare Papier",
    "sample",
    -12.5,
    sample="nylon",
    amp=[0.004, 0.53, 0.74, 0.19, 1.42],
    cutoff=7000,
    tracking=0,
    strum_ms=[8, 18],
)
add(
    "piano",
    "Piano Velours",
    "fm",
    -26,
    ops=ops(0.18, 1.4),
    amp=[0.005, 1.4, 0.24, 0.181, 1.8],
    tone=[0.003, 0.205, 0, 0.064, 1.85],
    cutoff=1180,
    routes=[["tone", "cutoff", 0.75, 1], ["tone", "index", 0.2, 1]],
    drive=0.53,
    fx=[dict(type="chorus", mix=0.072, rate=0.39, depth=0.092)],
)
add(
    "flute",
    "Flûte Horizon",
    "wave",
    -22.5,
    tables=["sine", "air"],
    breath=0.021,
    morph=0.25,
    amp=[0.026, 0.49, 0.70, 0.135, 1.25],
    cutoff=1260,
    tracking=0,
    drive=0.5,
    routes=[["lfo1", "pitch", 0.025, 1], ["lfo3", "morph", 0.07, 1], ["tone", "noise", 0.022, 1]],
)
for id, name, tail, db in [("ask", "Bulle Aller", 0.40, -20), ("reply", "Bulle Retour", 0.61, -21)]:
    add(
        id,
        name,
        "fm",
        db,
        ops=bubble(id == "ask"),
        amp=[0.007, tail, 0.39, tail * 0.34, 1.32],
        sweep=0.32 if id == "ask" else 0.06,
        sweep_s=0.025,
        pan=-0.12 if id == "ask" else 0.17,
        cutoff=1900 if id == "ask" else 1450,
        drive=0.53,
    )
add(
    "strings",
    "Cordes Courtes",
    "sample",
    -2.5,
    sample="violin",
    amp=[0.003, 0.27, 0.46, 0.12, 1],
    cutoff=4900,
)
add(
    "bow",
    "Archet",
    "sample",
    -9,
    sample="cello",
    amp=[0.048, 0.51, 0.73, 0.24, 1.1],
    cutoff=2000,
    tracking=0.09,
    fx=[dict(type="eq", db=-3, hz=2070, q=0.8)],
)
add(
    "pad",
    "Nappe Lecture",
    "wave",
    -30,
    unison=2,
    spread=4,
    tables=["sine", "air"],
    morph=0.53,
    breath=0.012,
    amp=[0.32, 0.82, 0.79, 0.39, 1.3],
    cutoff=1560,
    width=1.65,
    routes=[["lfo2", "morph", 0.19, 1]],
)
add(
    "wood",
    "Bois Tactile",
    "physical",
    -14,
    model="modal",
    modes=[[1, 1, 0.032], [1.81, 0.47, 0.011]],
    amp=[0.0006, 0.066, 0, 0.012, 1],
    cutoff=2600,
)
add(
    "kick",
    "Grosse Caisse",
    "analog",
    -16,
    # A short felt beater and second harmonic translate to small speakers.
    osc=[osc[0], osc[0] | dict(semi=12, level=0.38), osc[0] | dict(semi=24, level=0.12)],
    sweep=12.3,
    sweep_s=0.034,
    fine=-8,
    amp=[0.0008, 0.155, 0, 0.005, 1.8],
    tone=[0.0004, 0.015, 0, 0.005, 1.8],
    routes=[["tone", "noise", 0.33, 1], ["tone", "cutoff", 1.4, 1]],
    cutoff=860,
    drive=1.55,
    tracking=0,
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
    ("HandClap", -15),
    ("EggShaker", -14),
    ("Claves", -24),
    ("Bongos", -21),
    ("CajonFlamenco", -23),
]:
    add(
        inst,
        inst,
        "sample",
        db,
        sample=inst,
        amp=[0.0004, 0.15, 0.4, 0.06, 1.2],
        cutoff={"HandClap": 7600, "Claves": 5100}.get(inst, 11100),
        group=1,
        off_by=1,
    )
# A soft synthetic noise tail gives the dry hand hit a little stereo air.
P["HandClap"].update(
    engine="analog", osc=[], unison=2, spread=0, width=1.7,
    tone=[0.002, 0.178, 0, 0.065, 1.25],
    routes=[["tone", "noise", 0.35, 1]], filter="bandpass", cutoff=4580, resonance=0.82,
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
        "lookahead_ms": ["ms", 0, 50, 0],
        "hold_ms": ["ms", 0, 100, 12],
        "reflection": ["ratio", 0, 0.65, 0],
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
            "room": dict(type="room", decay=1.5, pre=0.017, hp=165, lp=7300, mix=0.2),
            "mix": [dict(type="highpass", hz=30), dict(type="eq", hz=565, db=2.3, q=0.64)],
            # Keep each detector on its own track, upstream of the room send.
            # Nothing in the ensemble can move the gain of the A rhythm section.
            "tracks": {
                "drums": [
                    dict(type="highpass", hz=89),
                    dict(type="compress", db=-13, ratio=1.8, lookahead_ms=5, hold_ms=18),
                ],
                "bass": [
                    dict(type="highpass", hz=89),
                    dict(type="eq", hz=135, db=-3.3, q=0.69),
                    dict(type="compress", db=-14, ratio=2.3, lookahead_ms=11, hold_ms=28),
                    dict(type="eq", hz=710, db=6.6, q=0.63),
                ],
                "nylon": [
                    dict(type="highpass", hz=116),
                    dict(type="eq", hz=1040, db=5.3, q=0.66),
                    dict(type="compress", db=-18, ratio=2.2, lookahead_ms=7),
                    dict(type="width", amount=1.1, reflection=0.22),
                ],
                "keys": [
                    dict(type="highpass", hz=108),
                    dict(type="compress", db=-17, ratio=1.8, lookahead_ms=9),
                    dict(type="width", amount=1.1, reflection=0.36),
                ],
                "air": [dict(type="highpass", hz=143), dict(type="width", amount=1.4, reflection=0.4)],
                "question": [
                    dict(type="highpass", hz=195),
                    dict(type="width", amount=1.5, reflection=0.48),
                ],
                "answer": [
                    dict(type="highpass", hz=170),
                    dict(type="compress", db=-15, ratio=2.2, lookahead_ms=7, hold_ms=20),
                    dict(type="width", amount=1.34, reflection=0.43),
                ],
            },
        },
    ),
)
