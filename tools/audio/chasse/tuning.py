"""Measure solo note pitch after rendering, before instrument automation."""
from collections import defaultdict
import numpy as np
from perform import S, Rack, PATCHES, WORK, play
from bank import save
from tuning_test import measure


def analyse():
    data = defaultdict(list)
    for i, (name, notes) in enumerate(S['tracks'].items()):
        if name in S['families']['P'] or name == 'mallet':
            continue  # Non-pitched drums and the intentionally inharmonic modal transient.
        rack = Rack(S['seed']+1009*i)
        rack.presets.update(PATCHES)
        for e in notes:
            x = play(rack,name,e)
            onset, deviation = measure(x,e['note'])
            data[name].append((onset,deviation))
    result = {}
    for key, rows in data.items():
        onset,cents = np.abs(rows).T
        r = result[key] = dict(events=len(rows),median_cents=round(float(np.median(cents)),2),
                    p95_cents=round(float(np.percentile(cents,95)),2),
                    worst_cents=round(float(cents.max()),2),
                    p95_attack_ms=round(float(np.percentile(onset,95)),2))
        print(key,r,flush=True)
    save(WORK/'tuning.json',result)
    return result


if __name__ == '__main__':
    for name,row in analyse().items():
        assert row['p95_cents'] < 15 and row['worst_cents'] < 35, (name,row)
