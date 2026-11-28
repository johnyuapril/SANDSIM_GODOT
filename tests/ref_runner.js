// 같은 시나리오를 원본 JS 시뮬로 돌린다
const fs = require('fs'), path = require('path');
const src = fs.readFileSync(process.argv[2], 'utf8');
const sc = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
const S = new Function(src + '\nreturn { MID, setGridScale, createSim, setSeed(s){ seed = s >>> 0; }, getSeed(){ return seed; }, MATDEF };')();
if (sc.res && sc.res !== 1) S.setGridScale(sc.res);
const sim = S.createSim();
if (sc.seed !== undefined) S.setSeed(sc.seed);
const fnv = (u8, h = 2166136261) => { for (let i = 0; i < u8.length; i++) { h ^= u8[i]; h = Math.imul(h, 16777619) >>> 0; } return h >>> 0; };
const bytes = a => new Uint8Array(a.buffer, a.byteOffset, a.byteLength);
let tS = 0, nS = 0;
for (const op of sc.ops) {
  const m = op.m !== undefined ? S.MID[op.m] : 0;
  switch (op.op) {
    case 'rect': sim.rect(op.x0, op.y0, op.x1, op.y1, m, op.p ?? 1); break;
    case 'paint': sim.paint(op.x, op.y, op.r ?? 1, m, op.p ?? 1); break;
    case 'set': sim.setCell(op.x, op.y, m); break;
    case 'explode': sim.explode(op.x, op.y, op.r ?? 5, op.p ?? 3); break;
    case 'ignite': sim.igniteArea(op.x, op.y, op.r ?? 3); break;
    case 'zap': sim.zap(op.x, op.y); break;
    case 'step': { const t0 = performance.now(); for (let k = 0; k < (op.n ?? 1); k++) sim.step(); tS += performance.now() - t0; nS += op.n ?? 1; break; }
    case 'hash': {
      const hm = fnv(sim.mat); let hf = fnv(sim.conc, hm); hf = fnv(bytes(sim.life), hf); hf = fnv(bytes(sim.burn), hf); hf = fnv(bytes(sim.vel), hf); hf = fnv(bytes(sim.hv), hf);
      const c = sim.counts().perMat; let s = '';
      c.forEach((n, i) => { if (n && i !== S.MID.air) s += ` ${S.MATDEF[i].id}=${n}`; });
      console.log(`frame ${sim.frame} mat ${hm.toString(16).padStart(8, '0')} full ${hf.toString(16).padStart(8, '0')} seed ${S.getSeed()} parts ${sim.particles.length} |${s}`);
    }
  }
}
console.error(`steps ${nS}, ${(nS ? tS / nS : 0).toFixed(2)} ms/step`);
