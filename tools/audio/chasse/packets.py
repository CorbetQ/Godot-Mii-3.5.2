"""FFprobe as an independent oracle for the Android packet reader."""
from collections import Counter
import itertools
import json
from pathlib import Path
import struct
import subprocess
import tempfile

from perform import HERE, ASSETS, WORK, N
from bank import save


def test():
    results = {}
    src=HERE.parents[2]/'android/src/main/java/fr/corbetq/plaza'
    with tempfile.TemporaryDirectory() as tmp:
        tmp=Path(tmp)
        subprocess.run(['javac','--release','11','-d',tmp,src/'HomeMix.java',
            src/'HomePackets.java',HERE/'PacketReview.java'], check=True)
        for tag in ('base','theme'):
            file=ASSETS/f'chasse_{tag}.ogg'
            rows=json.loads(subprocess.check_output(['ffprobe','-loglevel','error','-select_streams','a',
                '-show_packets','-show_entries','packet=pos,data_hash','-show_data_hash',
                'sha256','-of','json',file]))['packets']
            # At changes of Vorbis block size, packet durations may omit
            # 448 frames of overlap. Count actual decoded frames per page.
            frames=json.loads(subprocess.check_output(['ffprobe','-loglevel','error','-select_streams','a',
                '-show_frames','-show_entries','frame=pkt_pos,nb_samples','-of','json',file]))['frames']
            samples=Counter()
            for frame in frames:
                samples[frame['pkt_pos']] += frame['nb_samples']
            ref=tmp/'pages'
            with open(ref,'wb') as out:
                end=0
                for pos, page in itertools.groupby(rows, key=lambda x:x['pos']):
                    batch=list(page)
                    end+=samples[pos]
                    out.write(struct.pack('>II',end,len(batch)))
                    for packet in batch:
                        out.write(bytes.fromhex(packet['data_hash'].split(':')[1]))
                assert end==N
            result = subprocess.check_output(['java','-Xmx80m','-cp',tmp,
                'fr.corbetq.plaza.PacketReview',file,ref],text=True).strip()
            results[tag]=result
            print(tag,result)
    save(WORK/'packets.json',results)


if __name__ == '__main__':
    test()
