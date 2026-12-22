// BAL1 audition worklet. No microphone, storage or communication with the phone.
// Keep event timing and the shared four-line room in sync with PlazaDance.java.
const rate = 48000, bar = rate * 2, period = bar * 48, ramp = 36000;
const curve = t => t >= 1 ? 1 : t * t * (3 - 2 * t);

class Bal extends AudioWorkletProcessor {
    constructor({processorOptions: {bank, count}}) {
        super();
        const data = new DataView(bank);
        let at = 0;
        function read(method, bytes) {
            const v = data[method](at);
            at += bytes;
            return v;
        }
        const u32 = () => read("getUint32", 4), u16 = () => read("getUint16", 2);
        const f32 = () => read("getFloat32", 4);
        if (sampleRate !== rate || u32() !== 0x42414c31 || u32() !== period) throw Error("BAL1");
        this.thresholds = Array.from({length: 8}, u16);
        this.levels = Array.from({length: 10}, f32);
        const room = f32(), takes = u32(), notes = u32();
        const pcm = Array.from({length: takes}, () => {
            const sample = new Int16Array(u32());
            for (let i = 0; i < sample.length; ++i) sample[i] = u16();
            return sample;
        });
        this.score = Array.from({length: notes}, () => {
            const start = u32(), off = start + u32(), release = u32(), mask = u16();
            return {start, off, end: off + release, release, mask, instrument: data.getUint8(at++),
                    pcm: pcm[data.getUint8(at++)], step: read("getFloat64", 8),
                    l: f32(), r: f32(), wet: f32()};
        });
        this.lines = [1423, 1723, 1951, 2161].map(n => new Float32Array(n));
        this.decay = this.lines.map(q => .5 * .001 ** (q.length / (rate * room)));
        this.low = new Float32Array(4);
        this.head = new Uint16Array(4);
        this.dc = 0;
        this.running = [];
        this.attack = this.frame = this.voices = 0;
        this.changed = -ramp;
        this.first = this.deadline = this.tier = this.count = -1;
        this.change(count);
        this.port.onmessage = ({data}) => this.change(data);
    }

    edition() {
        return this.tier < 6 ? this.tier : 6 + (this.tier - 6)*2 + (Math.floor(this.frame / period) & 1);
    }

    change(count) {
        if (!Number.isInteger(count) || count < 0 || count === this.count) return;
        this.count = count;
        let dest = 7;
        while (this.thresholds[dest] > count) dest--;
        this.requested = dest;
        if (this.tier === -1) {
            this.tier = dest;
            this.from = this.version = this.edition();
        }
        if (dest === this.tier) {
            this.first = this.deadline = -1;
            return;
        }
        if (this.first < 0) this.first = this.frame;
        const wait = Math.max(this.frame, Math.min(this.first + rate, this.frame + 16800));
        const grid = this.tier === 0 && dest === 1 ? bar : bar*2;
        this.deadline = Math.ceil(wait / grid) * grid;
    }

    delay(j, input, feedback) {
        const k = this.head[j], line = this.lines[j];
        line[k] = input + this.decay[j] * feedback;
        this.head[j] = k + 1 === line.length ? 0 : k+1;
    }

    process(_, [[left, right]]) {
        const live = this.running, low = this.low;
        for (let i=0; i<left.length; i++, this.frame++) {
            const t = this.frame % period;
            if (t % bar === 0) {
                if (this.frame === this.deadline) {
                    this.tier = this.requested;
                    this.deadline = this.first = -1;
                }
                if (!t) this.attack = 0;
                const next = this.edition();
                if (next !== this.version) {
                    this.from = this.version;
                    this.version = next;
                    this.changed = this.frame;
                }
            }
            while (this.attack < this.score.length && this.score[this.attack].start === t)
                live.push(this.score[this.attack++]);
            const g = curve((this.frame - this.changed) / ramp);
            let l=0, r=0, send=0;
            for (let j=0; j<live.length;) {
                const e = live[j], now = t < e.start ? t + period : t;
                const old = e.mask & (1 << this.from) ? this.levels[this.from] : 0;
                const next = e.mask & (1 << this.version) ? this.levels[this.version] : 0;
                const amp = old + (next - old) * g;
                if (amp > 0) {
                    this.voices |= 1 << e.instrument;
                    const x=(now-e.start)*e.step, n=Math.floor(x);
                    const sample=e.pcm[n] + (e.pcm[n+1]-e.pcm[n]) * (x-n);
                    const env = now < e.off ? 1 : curve((e.end-now)/e.release);
                    const y = sample * amp * env / 32768;
                    l += y*e.l;
                    r += y*e.r;
                    send += y*e.wet;
                }
                if (now+1 === e.end) {
                    live[j] = live[live.length-1];
                    live.pop();
                } else ++j;
            }
            this.dc += .021*(send-this.dc);
            const input = .5*(send-this.dc);
            for (let j=0; j<4; j++) {
                low[j] += .58*(this.lines[j][this.head[j]]-low[j]);
                if (Math.abs(low[j]) < 1e-14) low[j] = 0;
            }
            const a=low[0], b=low[1], c=low[2], d=low[3];
            left[i] = l+a+.65*c-.4*b;
            right[i] = r+b+.65*d-.4*c;
            this.delay(0,input,a+b+c+d);
            this.delay(1,input,a-b+c-d);
            this.delay(2,input,a+b-c-d);
            this.delay(3,input,a-b-c+d);
            if ((this.frame+1) % 1920 === 0) {
                this.port.postMessage({frame:this.frame+1, tier:this.tier, requested:this.requested,
                    version:this.version, voices:this.voices, deadline:this.deadline});
                this.voices = 0;
            }
        }
        return true;
    }
}
registerProcessor("bal", Bal);
