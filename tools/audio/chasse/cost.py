"""Desktop decode time and comparison to the other integrated scores."""
import re
import subprocess
import statistics
import json
from perform import WORK, ASSETS
from bank import save
from render import decode, metrics
from encode import NAMES

def run():
    report={}
    for rate in ('128','160','192'):
        cost=[]
        for _ in range(3):
            cmd=['ffmpeg','-hide_banner','-nostats','-benchmark']
            for name in NAMES:
                cmd+=['-threads','1','-i',WORK/rate/f'chasse_{name}.ogg']
            cmd+=['-map','0:a','-map','1:a','-f','null','-']
            result=subprocess.run(cmd,capture_output=True,text=True,check=True)
            data=re.search(r'utime=([.0-9]+)s stime=([.0-9]+)s rtime=([.0-9]+)s',result.stderr)
            assert data
            cost.append(round(float(data[1])+float(data[2]),4))
        report[rate]={'seconds_cpu':cost, 'median_s':statistics.median(cost)}
    def mix(folder,*stems):
        return sum(decode(ASSETS.parent/folder/(s+'.ogg')) for s in stems)
    report['editor_face']=metrics(mix('like_you','00_CORE','01_FACE')*.708)
    rhythm=mix('hand','share_drums','share_bass')
    report['share_choice']=metrics(rhythm*.881)
    report['share_config']=metrics((rhythm+mix('hand','share_ensemble'))*.881)
    report['share_reading']=metrics(mix('hand','share_reading')*.881)
    save(WORK/'comparison.json',report)
    print(json.dumps(report,indent=2))

if __name__ == '__main__':
    run()
