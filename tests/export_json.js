// Export MATDEF/REACTIONS (+ per-material liquid and gas tables) to JSON for the C++ engine
const fs = require('fs'), path = require('path');
const src = fs.readFileSync(process.argv[3] || path.join(__dirname, 'original_sim_v39.js'), 'utf8');
const S = new Function(src + '\nreturn { MATDEF, REACTIONS, LIQ, GASC, GLIFT, GJIT, GFLW, GSPD, GLAT, GSPL, GPROB, MID };')();
const out = S.MATDEF.map((m, i) => {
  const o = Object.assign({}, m);
  if (m.kind === 'liquid') { const q = S.LIQ[m.id] || [0.25, 0.35, 0.12]; if (o.coh === undefined) o.coh = q[0]; if (o.tens === undefined) o.tens = q[1]; if (o.visc === undefined) o.visc = q[2]; }
  const g = {};
  if (S.GASC[i]) { g.diffuse = S.GASC[i][0]; g.fade = S.GASC[i][1]; }
  for (const [k, T] of [['lift', S.GLIFT], ['jitter', S.GJIT], ['follow', S.GFLW], ['speed', S.GSPD], ['lateral', S.GLAT], ['split', S.GSPL]]) if (T[i] !== undefined) g[k] = T[i];
  if (S.GPROB[i]) g.prob = S.GPROB[i];
  if (Object.keys(g).length) o.gas = g;
  return o;
});
const dir = process.argv[2];
const pretty = a => '[\n' + a.map(x => '  ' + JSON.stringify(x)).join(',\n') + '\n]\n';
fs.writeFileSync(path.join(dir, 'materials.json'), pretty(out));
fs.writeFileSync(path.join(dir, 'reactions.json'), pretty(S.REACTIONS));
console.log('materials', out.length, 'reactions', S.REACTIONS.length, 'default gas', JSON.stringify(S.GASC[0]));
