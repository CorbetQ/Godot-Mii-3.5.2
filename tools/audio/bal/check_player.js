// Run the actual 128-frame worklet without a browser. No npm dependencies.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
global.sampleRate = 48000;
let last;
global.AudioWorkletProcessor = class {
    constructor() { this.port = {postMessage(data) { last = data; }}; }
};
let player;
const bank = fs.readFileSync(path.join(__dirname, "../../../android/src/main/res/raw/neighbors.bin"));
global.registerProcessor = (name, Processor) => {
    assert.equal(name, "bal");
    player = new Processor({processorOptions: {bank: Uint8Array.from(bank).buffer, count: 15}});
};
require("./bal.js");
const out = [[new Float32Array(128), new Float32Array(128)]];
let peak = 0;
function advance(time) {
    const target = Math.round(time * sampleRate);
    assert.equal(target % 128, 0);
    while (player.frame < target) {
        assert(player.process([], out));
        for (const x of out[0][0]) peak = Math.max(peak, Math.abs(x));
    }
}
const change = n => player.port.onmessage({data: n});
advance(37.2);
change(16);
advance(39.8);
assert.equal(last.tier, 2);
assert.equal(last.deadline, 40 * sampleRate);
assert.equal(last.requested, 3);
advance(40.04);
assert.equal(last.tier, 3);
assert(last.voices & 16);
change(500);
advance(44.04);
assert.equal(last.version, 8);
advance(96.04);
assert.equal(last.version, 9);
change(0);
change(500);
advance(100.04);
assert.equal(last.deadline, -1);
assert(peak > .1 && peak < .9);
console.log("BAL1 15 → 16 à 40 s, P7 A → B, annulation et fin de boucle OK");
