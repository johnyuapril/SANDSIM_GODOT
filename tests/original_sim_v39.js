// ============================================================================
// 물질 정의: 성질만 적는다. 이름이 붙은 조합은 없다.
//  kind: gas(기체, 위로) powder(가루, 아래·대각선) liquid(액체, 아래·옆으로) static(고정) fire(불꽃)
//  dens: 무게. 무거운 쪽이 아래로 자리를 바꾼다.
//  flow: 액체가 한 프레임에 옆으로 퍼지는 최대 칸
//  dur: 폭발에 깨지는 내구 등급, loose: 깨지면 무엇이 되는가
//  burn: { ignite: 옮겨붙을 확률, hp:[최소,최대] 타는 프레임, to: 다 타면, smoke: 연기 확률, explode:{r,p} }
//  heatTo/heatP: 뜨거운 것에 닿으면 무엇으로 바뀌나, 확률
//  quench: 불을 끄는 확률 (물)
//  conduct: 전기가 통함
//  life/expireTo: 수명(프레임)과 수명이 다하면 무엇이 되나
//  tags: 반응 표에서 [태그]로 묶어 부르는 이름
// ============================================================================
const MATDEF = [
  { id:'air',       name:'공기',     kind:'gas',    dens:1,   color:[14,15,22] },
  { id:'sand',      name:'모래',     kind:'powder', dens:6,   color:[212,184,112], dur:1, tags:['corrode'], grav:0.9 },
  { id:'dirtwall',  name:'흙벽',     kind:'static', dens:8,   color:[104,74,48],  dur:3, loose:'dirt', tags:['corrode'] },
  { id:'dirt',      name:'흙',       kind:'powder', dens:7,   color:[134,98,62],  dur:1, tags:['corrode'], },
  { id:'rock',      name:'바위',     kind:'static', dens:10,  color:[92,95,106],  dur:7, loose:'gravel', tags:['corrode_slow'] },
  { id:'gravel',    name:'자갈',     kind:'powder', dens:9,   color:[124,124,132], dur:2, tags:['corrode_slow'] },
  { id:'water',     name:'물',       kind:'liquid', dens:4,   color:[38,92,205],  flow:6, conduct:true, heatTo:'steam', heatP:0.10, quench:0.55, grav:1.5 },
  { id:'oil',       name:'기름',     kind:'liquid', dens:2,   color:[132,98,44],  flow:4, burn:{ ignite:0.55, hp:[60,110], to:'air', smoke:0.04 }, grav:0.5 },
  { id:'acid',      name:'산',       kind:'liquid', dens:4.3,   color:[126,232,64], flow:5, conduct:true, grav:0.6 },
  { id:'fire',      name:'불꽃',     kind:'fire',   dens:0.2, color:[255,140,40], life:[8,20] },
  { id:'steam',     name:'증기',     kind:'gas',    dens:0.3, color:[188,198,214], life:[160,360], expireTo:'water', expireP:0.3 },
  { id:'smoke',     name:'연기',     kind:'gas',    dens:0.6, color:[150,146,142], life:[320,560] },
  { id:'ice',       name:'얼음',     kind:'static', dens:3.6,   color:[168,218,246], dur:4, loose:'iceshard', heatTo:'water', heatP:0.12, crack:0.35, grip:0.25 },
  { id:'iceshard',  name:'얼음조각', kind:'powder', dens:3.6,   color:[208,236,252], dur:1, heatTo:'water', heatP:0.18, grip:0.4 },
  { id:'wood',      name:'나무',     kind:'static', dens:6,   color:[122,82,42],  dur:3, loose:'air', tags:['corrode'], burn:{ ignite:0.6, hp:[60,110], to:'air', smoke:0.35 } },
  { id:'gunpowder', name:'화약',     kind:'powder', dens:6,   color:[84,76,74],   dur:1, burn:{ ignite:0.95, hp:[2,4], to:'air', explode:{ r:6, p:5 } } },
  { id:'poison',    name:'독',       kind:'liquid', dens:3.5, color:[150,70,200], flow:4, heatTo:'toxgas', heatP:0.08, grav:0.9 },
  { id:'toxgas',    name:'독 연기',  kind:'gas',    dens:1.4, color:[118,150,58], life:[1200,1800], burn:{ ignite:0.5, hp:[4,8], to:'air', minConc:150, sweep:2 } },   // 공기보다 무거워 바닥으로 가라앉아 낮은 곳에 고인다
  { id:'slime',     name:'점액',     kind:'liquid', dens:3,   color:[86,196,146], flow:1, burn:{ ignite:0.12, hp:[320,520], to:'air', smoke:0.05 }, stick:0.93, grav:0.1, flowF:0.15, damp:0.4, spread:3 },   // 끈적함: 옆으로 미는 힘이 약하고 금방 멈추며, 수면 고르기는 바로 옆 칸까지만(더미가 천천히 퍼짐)
  { id:'lava',      name:'용암',     kind:'liquid', dens:9,   color:[255,96,24],  flow:1, hot:true, coolTo:'lavarock', grav:0.2, flowF:0.25, damp:0.55, spread:3 },
  { id:'frost',     name:'냉기',     kind:'gas',    dens:1.3, color:[170,230,255], life:[120,220] },
  { id:'fgas',      name:'가연성 가스', kind:'gas', dens:0.5, color:[150,170,90], life:[500,800], burn:{ ignite:0.9, hp:[1,2], to:'air', explode:{ r:2, p:1 } } },
  { id:'metal',     name:'쇳가루',   kind:'powder', dens:12,  color:[150,160,178], dur:1, conduct:true, grip:0.8 },
  { id:'steel',     name:'강철',     kind:'static', dens:12,  color:[96,104,120], dur:6, loose:'metal', conduct:true, grip:0.6 },
  { id:'glass',     name:'유리',     kind:'static', dens:7,   color:[176,214,222], dur:2, loose:'glassshard', crack:0.6, grip:0.45 },
  { id:'glassshard',name:'유리조각', kind:'powder', dens:7,   color:[200,232,238], dur:1, slide:0.4, grip:0.6 },
  { id:'blood',     name:'피',       kind:'liquid', dens:4.2, color:[128,16,22],  flow:3, conduct:true, quench:0.45, heatTo:'smoke', heatP:0.04, grav:0.7 },
  { id:'lavarock',  name:'용암석',   kind:'static', dens:10,  color:[58,50,52],   dur:6, loose:'gravel', tags:['corrode_slow'] },   // 용암이 식어 굳은 검은 돌(현무암)
  { id:'fgas2',     name:'가연성 가스 B', kind:'gas', dens:0.5, color:[176,170,84], life:[500,800], burn:{ ignite:0.9, hp:[1,2], to:'air', explode:{ r:2, p:1 } } },   // 흐름장 없이 확률로 한 칸씩 움직이는 비교용 가스
  { id:'soot',      name:'매연',     kind:'gas',    dens:0.6, color:[124,118,112], life:[620,780] },   // 불에 타면서 나오는 연기(조절 창으로 값 조절)
  { id:'acidgas',   name:'산 가스',  kind:'gas',    dens:0.8, color:[150,200,90], life:[400,500], burn:{ ignite:0.9, hp:[1,2], to:'air' } },   // 참고: 공기에 닿은 산이 증발해 생김. 잘 타는 가스
];

// 반응 표: "두 칸이 닿으면 확률 p로 a→oa, b→ob". [태그]는 그 태그를 가진 모든 물질.
// 출력이 입력과 같으면 그 칸은 그대로 남는다(촉매).
// 불·열·전기는 위 물질 성질(burn, heatTo, quench, conduct)로 계산하므로 여기에 없다.
const REACTIONS = [
  { a:'acid',  b:'[corrode]',      oa:'acid',  ob:'smoke', p:0.05,   name:'산이 녹임' },
  { a:'acid',  b:'[corrode]',      oa:'air',   ob:'smoke', p:0.012,  name:'산이 녹이며 소모됨' },
  { a:'acid',  b:'[corrode_slow]', oa:'acid',  ob:'smoke', p:0.006,  name:'산이 바위를 천천히 녹임' },
  { a:'acid',  b:'ice',            oa:'acid',  ob:'water', p:0.03,   name:'산이 얼음을 녹임' },
  { a:'acid',  b:'water',          oa:'water', ob:'acid',  p:0.2,    name:'산과 물이 섞임', swap:true },
  { a:'water', b:'ice',            oa:'ice',   ob:'ice',   p:0.0015, name:'얼음이 물을 얼림' },
  { a:'steam', b:'ice',            oa:'water', ob:'ice',   p:0.08,   name:'증기가 얼음에 맺힘' },
  { a:'steam', b:'rock',           oa:'water', ob:'rock',  p:0.002,  name:'증기가 바위에 맺힘' },
  { a:'acid',  b:'air',            oa:'acidgas', ob:'air', p:0.005,  name:'산이 공기 중으로 증발' },   // 참고 반응(빠르기는 우리 산 반응과 같은 비율로 낮춤)
  { a:'acid',  b:'acidgas',        oa:'acidgas', ob:'air', p:0.006,  name:'산이 산 가스 쪽으로 증발' },
  { a:'acid',  b:'metal',          oa:'acid',  ob:'fgas',  p:0.03,   name:'산이 쇳가루를 녹여 가스' },
  // 물에 녹는 액체(산·피·독)는 칸마다 진하기(conc)를 가진다: 물과 닿으면 진하기를 나눠 갖고(dilute), 서로 자리를 바꾸며 퍼진다
  { a:'poison',b:'water',          oa:'water', ob:'poison', p:0.2,    name:'독과 물이 섞임', swap:true },
  { a:'blood', b:'water',          oa:'water', ob:'blood',  p:0.2,    name:'피와 물이 섞임', swap:true },
  { a:'frost', b:'water',          oa:'frost', ob:'ice',   p:0.2,    name:'냉기가 물을 얼림' },
  { a:'frost', b:'fire',           oa:'air',   ob:'air',   p:0.5,    name:'냉기가 불꽃을 끔' },
  { a:'frost', b:'lava',           oa:'air',   ob:'lavarock',  p:0.3,    name:'냉기가 용암을 굳힘' },
  { a:'frost', b:'steam',          oa:'air',   ob:'water', p:0.2,    name:'냉기가 증기를 물로' },
  { a:'frost', b:'poison',         oa:'frost', ob:'ice',   p:0.05,   name:'냉기가 독을 얼림' },
  // 확장 반응(참고한 반응 표의 기능을 우리 물질로): fast = 이웃 8칸을 다 봄, blob = [a쪽 반경, b쪽 반경] 덩어리째 바뀜,
  //  dir = 'up'이면 b가 a 위에 있을 때만, cat = 이 물질이 근처에 있어야(촉매), minAge = a가 이만큼 산 뒤에만, lonely = 바뀐 b가 옆으로 외톨이면 지움
  { a:'lava',  b:'water',          oa:'lavarock',  ob:'steam', p:0.5,    name:'용암이 물에 닿아 덩어리째 굳음', fast:true, blob:[1, 1] },
  { a:'acid',  b:'gunpowder',      oa:'smoke', ob:'fgas',  p:0.05,   name:'산이 화약을 녹여 가스' },
  { a:'blood', b:'acid',           oa:'smoke', ob:'acid',  p:0.04,   name:'산이 피를 태움' },
  { a:'water', b:'sand',           oa:'water', ob:'dirt',  p:0.0006, name:'젖은 모래가 흙이 됨', dir:'down' },
  { a:'oil',   b:'water',          oa:'oil',   ob:'water', p:0.15,   name:'기름이 물 위로 뜸', dir:'up', swap:true },
  { a:'slime', b:'water',          oa:'slime', ob:'slime', p:0.0008, name:'점액이 물을 굳힘', cat:'poison' },
  { a:'steam', b:'steam',          oa:'water', ob:'steam', p:0.002,  name:'오래된 증기가 뭉쳐 물방울', minAge:0.6 },
  { a:'frost', b:'water',          oa:'frost', ob:'ice',   p:0.15,   name:'냉기 표면에 얇은 얼음', lonely:true },
];

// 해상도 배율 RES: 칸을 RES배 촘촘하게(320·RES × 160·RES). 화면 크기는 그대로.
// 칸 단위로 정한 값(수명, 반경, 칸 수 한도)은 setGridScale이 함께 늘린다. 시뮬은 한 프레임에 RES번 돈다.
let RES = 1, BW = 600, BH = 340, W = BW, H = BH;
const CS = 32;                               // 청크 크기
let CW = Math.ceil(W / CS), CHN = Math.ceil(H / CS);
const KIND = { gas:0, powder:1, liquid:2, static:3, fire:4 };
const N = MATDEF.length;
const MID = {}; MATDEF.forEach((m, i) => MID[m.id] = i);
const AIR = MID.air, FIRE = MID.fire, SMOKE = MID.smoke, SOOT = MID.soot;
const SMOKY = new Uint8Array(N); SMOKY[SMOKE] = 1; SMOKY[SOOT] = 1;   // 연기류: 산소가 아님, 흐름을 타고 퍼짐

// 물질 성질을 숫자 배열로 펼쳐 둔다(빠른 조회)
// 액체 물성(게임용 상대값, 실제 측정값 아님): coh 응집력(외톨이 방울이 끌려가는 세기), tens 표면장력(덩어리에서 떨어져 나가는 이동을 막는 세기), visc 점도(이웃과 속도를 나누는 비율)
const LIQ = { water: [0.25, 0.35, 0.12], oil: [0.3, 0.25, 0.2], blood: [0.35, 0.4, 0.2], acid: [0.22, 0.3, 0.1], poison: [0.3, 0.35, 0.15], lava: [0.5, 0.5, 0.4] };
const cohOf = new Float32Array(N), tensOf = new Float32Array(N), viscOf = new Float32Array(N);
const stickOf = new Float32Array(N), gripOf = new Float32Array(N), slideOf = new Float32Array(N), needsO2 = new Uint8Array(N), crackOf = new Float32Array(N), dampOf = new Float32Array(N), spreadOf = new Float32Array(N);
const kindOf = new Uint8Array(N), densOf = new Float32Array(N), flowOf = new Uint8Array(N), gravOf = new Float32Array(N), flowSpdOf = new Float32Array(N);
const durOf = new Uint8Array(N), looseOf = new Int16Array(N), heatToOf = new Int16Array(N), heatPOf = new Float32Array(N);
const fireTOf = new Uint8Array(N).fill(70);   // 불의 세기(불 세기 방식): 산소가 있으면 이 값으로 다시 채워지고, 클수록 잘 번진다
{ const T = { oil: 95, wood: 55, gunpowder: 80, fgas: 70, fgas2: 70, toxgas: 60, acidgas: 60, slime: 50 }; MATDEF.forEach((m, i) => { if (T[m.id] !== undefined) fireTOf[i] = T[m.id]; }); }
const quenchOf = new Float32Array(N), conductOf = new Uint8Array(N), hotOf = new Uint8Array(N), coolToOf = new Int16Array(N);
const ignCOf = new Uint8Array(N), sweepOf = new Uint8Array(N).fill(5), igniteOf = new Float32Array(N), burnMin = new Uint16Array(N), burnMax = new Uint16Array(N), burnToOf = new Int16Array(N), smokeOf = new Float32Array(N);
const explR = new Uint8Array(N), explP = new Uint8Array(N);
const lifeMin = new Uint16Array(N), lifeMax = new Uint16Array(N), expireToOf = new Int16Array(N), expirePOf = new Float32Array(N);
const tagsOf = MATDEF.map(m => new Set(m.tags || []));
MATDEF.forEach((m, i) => {
  kindOf[i] = KIND[m.kind]; densOf[i] = m.dens; flowOf[i] = m.flow || 0;
  // 떨어지는 빠르기(가속) 배율: 끈적하거나 무거운 액체는 천천히 붙는다
  gravOf[i] = m.grav !== undefined ? m.grav : 1;
  flowSpdOf[i] = m.flowF !== undefined ? m.flowF : 0.9; dampOf[i] = m.damp !== undefined ? m.damp : 0.8; spreadOf[i] = Math.round((m.spread !== undefined ? m.spread : 30) * RES);   // 수면 고르기로 한 번에 훑는 거리   // 옆 흐름 힘·감쇠(기본 0.9, 0.8)
  { const q = LIQ[m.id] || (m.kind === 'liquid' ? [0.25, 0.35, 0.12] : [0, 0, 0]); cohOf[i] = m.coh !== undefined ? m.coh : q[0]; tensOf[i] = m.tens !== undefined ? m.tens : q[1]; viscOf[i] = m.visc !== undefined ? m.visc : q[2]; }
  stickOf[i] = m.stick || 0; gripOf[i] = m.grip !== undefined ? m.grip : 1;   // grip: 이 물질 표면의 마찰(끈적한 액체가 얼마나 붙는지)
                  // 천장·벽에 붙어 있으면 이 확률로 떨어지지 않고 버팀(깨울 때마다 다시 굴림)
  slideOf[i] = m.slide !== undefined ? m.slide : 0.5;   // 가루가 대각선으로 미끄러질 확률(기본 50%)
  needsO2[i] = m.burn && !m.burn.explode ? 1 : 0;
  crackOf[i] = m.crack || 0;                 // 깨지면 붙은 같은 물질로 금이 번질 확률(유리)
  durOf[i] = m.dur || 0; looseOf[i] = m.loose ? MID[m.loose] : -1;
  heatToOf[i] = m.heatTo ? MID[m.heatTo] : -1; heatPOf[i] = m.heatP || 0;
  quenchOf[i] = m.quench || 0; conductOf[i] = m.conduct ? 1 : 0; hotOf[i] = m.hot ? 1 : 0; coolToOf[i] = m.coolTo ? MID[m.coolTo] : -1;
  if (m.burn) {
    ignCOf[i] = m.burn.minConc || 0; sweepOf[i] = m.burn.sweep || 5; igniteOf[i] = m.burn.ignite; burnMin[i] = m.burn.hp[0]; burnMax[i] = m.burn.hp[1];
    burnToOf[i] = MID[m.burn.to || 'air']; smokeOf[i] = m.burn.smoke || 0;
    if (m.burn.explode) { explR[i] = m.burn.explode.r; explP[i] = m.burn.explode.p; }
  } else burnToOf[i] = -1;
  if (m.life) { lifeMin[i] = m.life[0]; lifeMax[i] = m.life[1]; }
  expireToOf[i] = m.expireTo ? MID[m.expireTo] : AIR; expirePOf[i] = m.expireP || 0;
});
const BASE = { lifeMin: lifeMin.slice(), lifeMax: lifeMax.slice(), burnMin: burnMin.slice(), burnMax: burnMax.slice(), explR: explR.slice() };
// 시뮬을 만들기 전에 부른다. 한 프레임에 RES번 step하므로 수명(단계 수)도 RES배로 늘려 실제 시간을 맞춘다.
function setGridScale(r) {
  RES = r; W = BW * r; H = BH * r; CW = Math.ceil(W / CS); CHN = Math.ceil(H / CS);
  for (let i = 0; i < N; i++) {
    lifeMin[i] = BASE.lifeMin[i] * r; lifeMax[i] = BASE.lifeMax[i] * r;
    burnMin[i] = BASE.burnMin[i] * r; burnMax[i] = BASE.burnMax[i] * r; explR[i] = BASE.explR[i] * r;
  }
}

// 반응 표를 (물질a, 물질b) 쌍 조회표로 펼친다. 태그는 여기서 한 번만 풀린다.
function matchSet(sel) {
  if (sel[0] === '[') { const t = sel.slice(1, -1); return MATDEF.map((m, i) => i).filter(i => tagsOf[i].has(t)); }
  return [MID[sel]];
}
const RX = new Array(N * N).fill(null), hasFast = new Uint8Array(N);
REACTIONS.forEach((r, ri) => {
  for (const a of matchSet(r.a)) for (const b of matchSet(r.b)) {
    const oa = MID[r.oa], ob = MID[r.ob];
    if (r.fast) { hasFast[a] = 1; hasFast[b] = 1; }
    const ex = { fast: !!r.fast, blob: r.blob || null, dir: r.dir || null, cat: r.cat ? MID[r.cat] : -1, minAge: r.minAge || 0, lonely: !!r.lonely, swap: !!r.swap };
    (RX[a * N + b] = RX[a * N + b] || []).push(Object.assign({ p: r.p, oa, ob, name: r.name, flip: false }, ex));
    if (a !== b) (RX[b * N + a] = RX[b * N + a] || []).push(Object.assign({ p: r.p, oa: ob, ob: oa, name: r.name, flip: true }, ex, { blob: r.blob ? [r.blob[1], r.blob[0]] : null }));
  }
});
const RXA = new Uint8Array(N * N); for (let q = 0; q < N * N; q++) RXA[q] = RX[q] ? 1 : 0;
const ANYA = new Uint8Array(N); for (let q = 0; q < N * N; q++) if (RX[q]) ANYA[(q / N) | 0] = 1;   // 이 물질이 a인 반응이 하나라도 있는지   // 반응 쌍이 있는지(빠른 조회용)
// 기체 농도 성질: [옆 빈칸으로 나눠 퍼지는 확률, 매 단계 농도가 1 줄어드는 확률]. 연기는 빨리 퍼지고 빨리 옅어지며, 독 연기는 천천히 퍼지고 오래 남는다
const GPROB = []; GPROB[MID.fgas2] = [50, 100, 100, 90];   // 확률식 기체 이동 값 [전체, 위, 옆, 아래](%)
// 연기 조절값(실험장 조절 창에서 바로 바꿀 수 있음)
const SOOT_DEF = { gs: 50, gu: 100, gh: 100, gd: 90, rate: 0.045, endRate: 0.01, life: 0.25, fade: 0, lift: 0.35, lat: 0.25, jit: 0.7, heat: 0.05, burnHeat: 0.02, upMax: 1.3, swirl: 2.2, press: 5, scatter: 0.15, cap: 4000 };
const ST = Object.assign({}, SOOT_DEF);                 // 매연(불 연기) + 공기 흐름
const SMK = Object.assign({}, SOOT_DEF, { life: 0.125 });   // 일반 연기: 고정값  // 일반 연기: 고정값(수명은 예전 연기와 같게)
const FG_DEF = { lift: 0.2, flow: 0.25, jit: 0.5, speed: 2.5, split: 0.04, fade: 0.04, life: 0.25, ignite: 0.9, sweep: 5, boomConc: 96 };
const FGT = Object.assign({}, FG_DEF);
const TOX_DEF = { move: 0.5, scan: 8, split: 0.025, fade: 0.03, life: 1, ignite: 0.5, minConc: 150, sweep: 2, poison: 1 };
const TXT = Object.assign({}, TOX_DEF);
const lifeK = new Float32Array(N).fill(1), boomC = new Uint8Array(N).fill(96);   // 수명 배율, 터지는 최소 농도(물질별)
const GLIFT = [], GSPL = [], GJIT = [], GFLW = [], GSPD = [], GLAT = []; GSPD[MID.fgas] = 2.5; GLAT[MID.smoke] = 0.25; GSPL[MID.soot] = 0; GJIT[MID.fgas] = 0.5; GFLW[MID.fgas] = 0.25; GJIT[MID.steam] = 1.2; GSPL[MID.smoke] = 0; GSPL[MID.fgas] = 0.04; GSPL[MID.steam] = 0.02;  GLIFT[MID.fgas] = 0.2; GLIFT[MID.steam] = 0.3;   // 흐름을 타는 가벼운 기체와 그 뜨는 힘(칸/단계)
const CMIN = 40, GASC = [], DX8 = [-1, 0, 1, -1, 1, -1, 0, 1], DY8 = [-1, -1, -1, 0, 0, 1, 1, 1]; GASC[0] = [0.05, 0.1];
for (const [id, d, f] of [["smoke", 0, 0.15], ["soot", 0, 0.15], ["steam", 0.08, 0.15], ["toxgas", 0.025, 0.03], ["frost", 0.05, 0.3], ["fgas", 0.04, 0.04], ["fgas2", 0.04, 0.04]]) { const k = MATDEF.findIndex(q => q.id === id); if (k >= 0) GASC[k] = [d, f]; }
// 조절 창 값 → 물질 표(매 단계 반영)
function applyTunes() {
  const FG = MID.fgas, TX = MID.toxgas;
  GASC[SOOT][1] = ST.fade; lifeK[SOOT] = ST.life; GASC[SMOKE][1] = SMK.fade; lifeK[SMOKE] = SMK.life;
  GPROB[SOOT] = GPROB[SMOKE] = [ST.gs, ST.gu, ST.gh, ST.gd];   // 매연·연기: 확률식 이동(확률식)
  GLIFT[FG] = FGT.lift; GFLW[FG] = FGT.flow; GJIT[FG] = FGT.jit || 1e-4; GSPD[FG] = FGT.speed; GSPL[FG] = FGT.split; GASC[FG] = [FGT.split, FGT.fade]; lifeK[FG] = FGT.life;
  igniteOf[FG] = FGT.ignite; sweepOf[FG] = FGT.sweep; boomC[FG] = FGT.boomConc;
  GASC[TX] = [TXT.split, TXT.fade]; lifeK[TX] = TXT.life; igniteOf[TX] = TXT.ignite; ignCOf[TX] = TXT.minConc; sweepOf[TX] = TXT.sweep;
}

// 난수 (재현 가능한 xorshift)
let seed = 2463534242;
function rnd() { seed ^= seed << 13; seed >>>= 0; seed ^= seed >>> 17; seed ^= seed << 5; seed >>>= 0; return seed / 4294967296; }
function rint(a, b) { return a + Math.floor(rnd() * (b - a + 1)); }

// 물에 녹는 액체 무리(물·피·독·산과 그 묽은 것): 서로 무게로 층이 나뉘지 않고 섞여 묽어진다(그리기도 이웃 색을 섞어 고르게)
const SOLU = new Uint8Array(N); for (const id of ['acid', 'blood', 'poison']) if (MID[id] !== undefined) SOLU[MID[id]] = 1;   // 물에 녹는 액체: 진하기(conc 0~255)를 가진다
const MIXG = new Uint8Array(N); for (const id of ['water', 'acid', 'blood', 'poison']) if (MID[id] !== undefined) MIXG[MID[id]] = 1;
function createSim() {
  const S = W * H;
  const vel = new Float32Array(S), dir = new Int8Array(S), hv = new Float32Array(S), stainM = new Uint8Array(S), stainA = new Uint8Array(S), fallN = new Uint8Array(S), creep = new Float32Array(S);   // 낙하 속도, 기체 옆 방향, 액체 옆 속도
  const conc = new Uint8Array(S), fireT = new Uint8Array(S);   // fireT: 타는 칸의 불 세기(0~100)   // 기체 농도(0~255): 퍼질수록 옅어지고, 옅을수록 덜 보이고 덜 해롭다
  const mat = new Uint8Array(S), life = new Uint16Array(S), burn = new Uint16Array(S), elec = new Uint8Array(S), shade = new Uint8Array(S), stamp = new Uint8Array(S);
  let curStamp = 1, frame = 0;
  // 청크마다 "이번 프레임에 볼 영역"과 "다음 프레임에 볼 영역"
  const NC = CW * CHN;
  const cur = { x0: new Int16Array(NC), y0: new Int16Array(NC), x1: new Int16Array(NC), y1: new Int16Array(NC) };
  const nxt = { x0: new Int16Array(NC), y0: new Int16Array(NC), x1: new Int16Array(NC), y1: new Int16Array(NC) };
  function clearRects(R) { R.x0.fill(32767); R.y0.fill(32767); R.x1.fill(-1); R.y1.fill(-1); }
  clearRects(cur); clearRects(nxt);
  const events = new Map();
  function ev(name, n = 1) { events.set(name, (events.get(name) || 0) + n); }
  const particles = [];
  const TSZ = 64, TW = Math.ceil(W / TSZ), tileDirty = new Uint8Array(TW * Math.ceil(H / TSZ)).fill(1);   // 강체 충돌 모양을 다시 만들 타일
  const hooks = {}, cracks = [], crackFx = [], boltFx = []; let crackCarve = false;
  const broken = [];   // 고정 물질이 사라진 칸(무너짐 검사용)
  const explQueue = [];
  let lastActiveCells = 0, lastActiveChunks = 0;

  function markRect(x0, y0, x1, y1) {
    if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0; if (x1 >= W) x1 = W - 1; if (y1 >= H) y1 = H - 1;
    const cx0 = (x0 / CS) | 0, cx1 = (x1 / CS) | 0, cy0 = (y0 / CS) | 0, cy1 = (y1 / CS) | 0;
    for (let cy = cy0; cy <= cy1; cy++) for (let cx = cx0; cx <= cx1; cx++) {
      const c = cy * CW + cx;
      const bx0 = cx * CS, by0 = cy * CS, bx1 = bx0 + CS - 1, by1 = by0 + CS - 1;
      const a = x0 > bx0 ? x0 : bx0, b = y0 > by0 ? y0 : by0, d = x1 < bx1 ? x1 : bx1, e = y1 < by1 ? y1 : by1;
      if (a < nxt.x0[c]) nxt.x0[c] = a; if (b < nxt.y0[c]) nxt.y0[c] = b;
      if (d > nxt.x1[c]) nxt.x1[c] = d; if (e > nxt.y1[c]) nxt.y1[c] = e;
    }
  }
  const NX0 = nxt.x0, NY0 = nxt.y0, NX1 = nxt.x1, NY1 = nxt.y1;
  // 깨우기: 3×3이 청크 하나 안에 들어가면(거의 항상) markRect를 거치지 않고 바로 넓힌다. 결과는 markRect와 같음
  function wake(x, y) {
    const x0 = x - 1, y0 = y - 1, x1 = x + 1, y1 = y + 1;
    if (x0 >= 0 && y0 >= 0 && x1 < W && y1 < H) {
      const cx = x0 >> 5, cy = y0 >> 5;   // CS = 32
      if ((x1 >> 5) === cx && (y1 >> 5) === cy) {
        const c = cy * CW + cx;
        if (x0 < NX0[c]) NX0[c] = x0; if (y0 < NY0[c]) NY0[c] = y0;
        if (x1 > NX1[c]) NX1[c] = x1; if (y1 > NY1[c]) NY1[c] = y1;
        return;
      }
    }
    markRect(x0, y0, x1, y1);
  }

  function setCell(x, y, m, c) {
    const i = y * W + x;
    const o3 = kindOf[mat[i]] === 3, n3 = kindOf[m] === 3;
    if (o3 && !n3 && broken.length < 4000) broken.push(i);
    if (!crackCarve && crackOf[mat[i]] && m !== mat[i] && cracks.length < 2000) cracks.push(i, mat[i]);   // 금: 다음 단계에 이웃으로 번짐
    if (o3 !== n3) tileDirty[(y >> 6) * TW + (x >> 6)] = 1;
    stainA[i] = 0; fallN[i] = 0; creep[i] = 0;
    rowVer[y]++; mat[i] = m; burn[i] = 0; fireT[i] = 0; elec[i] = 0; vel[i] = 0; dir[i] = 0; hv[i] = 0; shade[i] = (rnd() * 255) | 0;
    life[i] = lifeMax[m] ? (lifeK[m] !== 1 ? Math.min(65535, rint(lifeMin[m], lifeMax[m]) * lifeK[m] | 0) || 1 : rint(lifeMin[m], lifeMax[m])) : 0;
    conc[i] = c !== undefined && SOLU[m] ? c : (kindOf[m] === 0 && m !== AIR) || SOLU[m] ? 255 : 0;
    stamp[i] = curStamp;
    wake(x, y);
  }
  // 수면 고르기 스캔 기억: 한 단계 안에서 같은 줄이 바뀌지 않았다면, 앞서 '막힘'으로 끝난 구간 안의 칸은 다시 훑지 않아도 결과가 같다
  const rowVer = new Uint32Array(H), lvF = new Int32Array(H * 2).fill(-1), lvV = new Uint32Array(H * 2), lvM = new Uint8Array(H * 2), lvLo = new Int32Array(H * 2), lvHi = new Int32Array(H * 2);
  function swap(i, j, xi, yi, xj, yj) {
    let t;
    rowVer[yi]++; rowVer[yj]++;
    t = mat[i]; mat[i] = mat[j]; mat[j] = t;
    t = life[i]; life[i] = life[j]; life[j] = t;
    t = conc[i]; conc[i] = conc[j]; conc[j] = t;
    t = burn[i]; burn[i] = burn[j]; burn[j] = t; t = fireT[i]; fireT[i] = fireT[j]; fireT[j] = t;
    t = elec[i]; elec[i] = elec[j]; elec[j] = t;
    t = shade[i]; shade[i] = shade[j]; shade[j] = t;
    t = vel[i]; vel[i] = vel[j]; vel[j] = t; t = dir[i]; dir[i] = dir[j]; dir[j] = t; t = hv[i]; hv[i] = hv[j]; hv[j] = t; t = fallN[i]; fallN[i] = fallN[j]; fallN[j] = t; t = creep[i]; creep[i] = creep[j]; creep[j] = t;
    stamp[i] = curStamp; stamp[j] = curStamp;
    wake(xi, yi); wake(xj, yj);
  }
  function ignite(x, y) {
    const i = y * W + x, m = mat[i];
    if (stainA[i] > 40 && stainM[i] === MID.water) return false;   // 젖은 것은 불이 붙지 않음(마르면 다시 붙음)
    if (needsO2[m]) {   // 공기에 닿은 겉면만 불이 붙는다: 겉이 타서 없어지면 다음 겹이 드러나 타 들어간다(속까지 한꺼번에 달아오르지 않음)
      let o2 = false; for (const d of [-1, 1, -W, W]) { const jj = i + d; if (jj >= 0 && jj < W * H && ((kindOf[mat[jj]] === 0 && !SMOKY[mat[jj]]) || kindOf[mat[jj]] === 4)) { o2 = true; break; } }
      if (!o2) return false;
    }
    if (igniteOf[m] > 0 && burn[i] === 0 && conc[i] >= ignCOf[m]) { burn[i] = rint(burnMin[m], burnMax[m]); fireT[i] = fireTOf[m]; wake(x, y); ev('불붙음: ' + MATDEF[m].name); return true; }   // 기체는 짙을 때만(임계 농도) 불붙음
    return false;
  }

  // 뜨거운 칸(불꽃 또는 타는 칸)이 이웃 하나에 영향을 준다. 반환값 true = 스스로 꺼짐
  function heatNeighbor(x, y, isFlame) {
    const nx = x + rint(-1, 1), ny = y + rint(-1, 1);
    if (nx < 0 || ny < 0 || nx >= W || ny >= H || (nx === x && ny === y)) return false;
    const j = ny * W + nx, nm = mat[j];
    // 불꽃은 잘 꺼지고, 타는 칸(기름 등)은 물에 닿아도 쉽게 꺼지지 않는다
    if (quenchOf[nm] > 0 && rnd() < quenchOf[nm] * (isFlame ? 1 : 0.6)) {
      if (heatToOf[nm] >= 0 && rnd() < (isFlame ? 0.6 : 0.25)) { setCell(nx, ny, heatToOf[nm]); ev(MATDEF[nm].name + '이(가) 끓어 ' + MATDEF[heatToOf[nm]].name); }
      ev(isFlame ? '물이 불꽃을 끔' : '물이 타는 것을 끔');
      return true;
    }
    if (igniteOf[nm] > 0 && burn[j] === 0) { if (rnd() < igniteOf[nm]) ignite(nx, ny); return false; }
    if (heatToOf[nm] >= 0 && quenchOf[nm] === 0 && rnd() < heatPOf[nm]) {
      ev(MATDEF[nm].name + ' → ' + MATDEF[heatToOf[nm]].name + ' (열)');
      setCell(nx, ny, heatToOf[nm]);
    }
    return false;
  }

  // 가루 틈에 갇힌 액체 칸인가(아래·옆에 같은 액체·빈 칸·다른 액체가 없음): 가루가 이 칸과 자리를 바꾸면 물이 위로 밀려 올라가므로 막는다
  // 이 칸의 줄이 수면 아래인가: 같은 줄을 좌우로 가루·액체를 지나 훑어, 어느 쪽이든 빈 칸(공기)이 나오면 수면 위(물 밖 더미)다.
  //  벽이나 훑는 거리 끝까지 공기가 없으면 물속. 가루가 물을 밀어 올릴 때 물이 수면 위 더미 속으로 따라 올라가지 않게 쓴다
  //  (공기 칸 바로 아래가 물이면 그 줄이 곧 수면 → 물속으로 본다. 수면보다 한 줄 넘게 올라가지 않음)
  let usExit = -1;   // underSurface가 false일 때 찾은 더미 바깥 빈 칸(물을 빼낼 곳)
  function underSurface(j) { const y0 = (j / W) | 0, x0 = j - y0 * W, L = 64 * RES; usExit = -1;
    for (const s of [-1, 1]) for (let d = 1, x = x0 + s; d <= L && x >= 0 && x < W; d++, x += s) { const c = y0 * W + x, k = kindOf[mat[c]]; if (k === 1 || k === 2) continue;
      if ((k === 0 || k === 4) && !(y0 + 1 < H && kindOf[mat[c + W]] === 2)) { usExit = c; return false; } break; }
    return true; }
  function liqPocket(b, bx) { if (b + W >= W * H) return false; const o = c => kindOf[c] === 0 || kindOf[c] === 2 || kindOf[c] === 4; return !(o(mat[b + W]) || (bx > 0 && o(mat[b - 1])) || (bx + 1 < W && o(mat[b + 1]))); }
  // 아래로 떨어지는 물질(가루·액체)이 dst 자리로 갈 수 있나
  function canFallInto(m, d) {
    const kd = kindOf[d];
    if (kd === 0 || kd === 4) return true;                       // 기체·불꽃은 밀어낸다
    if (kd === 2 && densOf[m] > densOf[d] && !(MIXG[m] && MIXG[d])) return rnd() < 0.26;   // 더 가벼운 액체 속으로 가라앉음(시도마다 26%). 서로 녹는 액체끼리는 층이 나뉘지 않음
    return false;
  }

  function near(x, y, m, r) { for (let yy = y - r; yy <= y + r; yy++) for (let xx = x - r; xx <= x + r; xx++) if (xx >= 0 && yy >= 0 && xx < W && yy < H && mat[yy * W + xx] === m) return true; return false; }
  function blobSet(cx, cy, r, from, to) { for (let yy = cy - r; yy <= cy + r; yy++) for (let xx = cx - r; xx <= cx + r; xx++) { if (xx < 0 || yy < 0 || xx >= W || yy >= H || (xx - cx) ** 2 + (yy - cy) ** 2 > r * r + r) continue; if (mat[yy * W + xx] === from) setCell(xx, yy, to); } }
  // 반응 하나 시도. true = 이 칸이 바뀌어 더 할 일 없음
  function tryReact(i, x, y, nx, ny, fastOnly) {
    const m = mat[i], j = ny * W + nx, mb = mat[j], list = RX[m * N + mb];
    if (!list) return false;
    for (let q = 0; q < list.length; q++) {
      const r = list[q];
      if (fastOnly && !r.fast) continue;
      if (r.dir) { const bBelow = ny > y; if ((r.dir === 'down') !== (r.flip ? !bBelow : bBelow) || ny === y) continue; }   // dir 'down' = b가 a 아래
      if (r.minAge && lifeMax[m] && life[i] > lifeMax[m] * (1 - r.minAge)) continue;
      if (r.cat >= 0 && !near(x, y, r.cat, 2 * RES) && !near(nx, ny, r.cat, 2 * RES)) continue;
      wake(x, y);   // 지금 일어날 수 있는 반응이 있을 때만 깨어 있음(방향이 안 맞는 쌍 때문에 계속 깨어 있지 않게)
      if (rnd() >= (r.swap ? r.p : r.p * (SOLU[m] ? conc[i] / 255 : 1) * (SOLU[mb] ? conc[j] / 255 : 1))) continue;   // 묽은 산·독·피는 진하기만큼 약하게 반응
      if (r.swap) { swap(i, j, x, y, nx, ny); ev(r.name); return true; }
      if (r.blob) { const R1 = r.blob[0] * RES, R2 = r.blob[1] * RES; if (R1) blobSet(x, y, R1, m, r.oa); if (R2) blobSet(nx, ny, R2, mb, r.ob); }
      if (r.oa !== m && mat[i] === m) setCell(x, y, r.oa);
      if (r.ob !== mb && mat[j] === mb) setCell(nx, ny, r.ob);
      if (r.lonely && kindOf[r.ob] === 3) { const L = nx > 0 && mat[j - 1] === r.ob, Rr = nx + 1 < W && mat[j + 1] === r.ob; if (!L && !Rr) setCell(nx, ny, mb); }
      ev(r.name);
      return mat[i] !== m;
    }
    return false;
  }
  // 물에 녹는 액체의 희석: 물과 닿으면 진하기를 반씩 나눠 그 물칸도 같은 액체(묽은)가 되고, 같은 액체끼리는 진하기를 고르게 맞춘다.
  // 양(진하기 합)은 그대로라 물을 많이 부을수록 연해진다. 아주 옅어진 칸은 옆 칸에 합쳐지고, 외톨이면 결국 물이 된다.
  const WATER_ID = MID.water, CTH = 20;
  function dilute(i, x, y, m) {
    const q = (rnd() * 4) | 0, nx = x + (q === 0 ? -1 : q === 1 ? 1 : 0), ny = y + (q === 2 ? -1 : q === 3 ? 1 : 0);
    if (nx < 0 || ny < 0 || nx >= W || ny >= H) return;
    const j = ny * W + nx, d = mat[j], c = conc[i];
    if (d === WATER_ID) {
      if (c >= 2 * CTH) { if (rnd() < 0.06) { const h = c >> 1; setCell(nx, ny, m, h); conc[i] = c - h; wake(x, y); } }
      else if (c < CTH && rnd() < 0.004) { setCell(x, y, WATER_ID); }
    } else if (d === m && conc[j] !== c) {
      if (c < CTH && c + conc[j] <= 255 && rnd() < 0.3) { conc[j] += c; setCell(x, y, WATER_ID); return; }
      if (rnd() < 0.3) { const t = c + conc[j], h = t >> 1; conc[i] = t - h; conc[j] = h; wake(x, y); }
    }
  }
  function stepCell(x, y) {
    const i = y * W + x;
    let m = mat[i];
    if (m === AIR) return;
    const k = kindOf[m];
    if (k === 3 && !ANYA[m] && !burn[i] && !elec[i] && !hotOf[m]) return;   // 할 일이 없는 단단한 칸(반응·불·전기 없음)은 건너뜀
    let K = 1;   // 흐름 기체 최적화: 두 단계에 한 번만 계산(반응·불·움직임 모두), 그때 두 단계 몫을 적용
    if (k === 0 && HALF_GAS && GLIFT[m] !== undefined && burn[i] === 0 && !elec[i] && !ALT_GAS) { fallN[i] ^= 1; if (fallN[i]) { wake(x, y); if (m === SOOT) smokeCnt++; return; } K = 2; }

    if (SOLU[m]) { dilute(i, x, y, m); if (mat[i] !== m) return; }
    // 1) 반응 표: 이웃 하나를 골라 본다(빠른 반응이 있는 쌍은 이웃 8칸을 다 본다)
    {
      const nx = x + rint(-1, 1), ny = y + rint(-1, 1);
      if (nx >= 0 && ny >= 0 && nx < W && ny < H && (nx !== x || ny !== y)) {
        if (tryReact(i, x, y, nx, ny)) return;
      }
      if (hasFast[m]) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
        const ax = x + dx, ay = y + dy; if ((dx || dy) && ax >= 0 && ay >= 0 && ax < W && ay < H && RXA[m * N + mat[ay * W + ax]] && tryReact(i, x, y, ax, ay, true)) return;   // 반응 쌍이 없는 이웃은 함수 호출 생략(결과 같음)
      }
    }

    // 2) 전기
    if (elec[i] > 0) {
      elec[i]--; wake(x, y);
      const nx = x + rint(-1, 1), ny = y + rint(-1, 1);
      if (nx >= 0 && ny >= 0 && nx < W && ny < H) {
        const nm = mat[ny * W + nx];
        if (igniteOf[nm] > 0 && rnd() < 0.25) { if (ignite(nx, ny)) ev('감전으로 불붙음'); }
      }
      if (heatToOf[m] >= 0 && rnd() < 0.003) { setCell(x, y, heatToOf[m]); ev('감전된 ' + MATDEF[m].name + '이(가) 끓음'); return; }
    }

    // 3) 타는 중
    if (burn[i] > 0) {
      wake(x, y);
      // 산소: 타는 칸은 이웃에 공기(또는 기체·불꽃)가 있어야 계속 탄다. 물속·밀폐된 곳에서는 서서히 꺼진다(화약·가스처럼 스스로 타는 것은 예외)
      if (ALT_FIRE) {   // v39 산소: 바로 위 세 칸 중 빈 곳(공기·기체·불꽃)이 있으면 불 세기를 다시 채우고, 막혔으면 1씩 줄어 0이 되면 꺼짐
        if (!fireT[i]) fireT[i] = fireTOf[m];
        if (needsO2[m]) { let o2 = false; if (y > 0) for (let dx = -1; dx <= 1; dx++) { const xx = x + dx; if (xx < 0 || xx >= W) continue; const q = mat[i - W + dx], kq = kindOf[q]; if ((kq === 0 && !SMOKY[q]) || kq === 4) { o2 = true; break; } }
          if (o2) fireT[i] = fireTOf[m]; else if (--fireT[i] === 0) { burn[i] = 0; ev('산소가 없어 꺼짐'); return; } }
      }
      else if (needsO2[m] && (frame + i) % 4 === 0) { let o2 = false; for (const d of [-1, 1, -W, W]) { const jj = i + d; if (jj >= 0 && jj < W * H && ((kindOf[mat[jj]] === 0 && !SMOKY[mat[jj]]) || kindOf[mat[jj]] === 4)) { o2 = true; break; } } if (!o2 && rnd() < 0.35) { burn[i] = 0; ev('산소가 없어 꺼짐'); return; } }
      if (stainA[i] > 40 && stainM[i] === MID.water) { burn[i] = 0; ev('젖어서 꺼짐'); return; }
      if (ALT_FIRE) { const pt = fireT[i] / 100; if ((rnd() < pt && heatNeighbor(x, y, false)) || (rnd() < pt && heatNeighbor(x, y, false))) { burn[i] = 0; return; } }   // 불 세기만큼 옆으로 번짐
      else if (heatNeighbor(x, y, false) || heatNeighbor(x, y, false)) { burn[i] = 0; return; }
      if (k === 3 && rnd() < 0.6) {   // 그을음: 타는 칸 옆의 아직 안 타는 단단한 칸이 검게 그을린다
        const R3 = 3 * RES, dx = ((rnd() * (2 * R3 + 1)) | 0) - R3, dy = ((rnd() * (2 * R3 + 1)) | 0) - R3, nx = x + dx, ny = y + dy, dd = Math.max(Math.abs(dx), Math.abs(dy));   // 열이 스며든 깊이만큼 옅게
        const j = ny * W + nx;
        if (nx >= 0 && ny >= 0 && nx < W && ny < H && kindOf[mat[j]] === 3 && burn[j] === 0 && !(stainM[j] === MID.water && stainA[j] > 0)) { const cap = 255 - dd * 40; if (cap > 0) { stainA[j] = Math.min(cap, (stainM[j] === FIRE ? stainA[j] : 0) + 70); stainM[j] = FIRE; } }
      }
      { const gk = ((y / VS) | 0) * VGW + ((x / VS) | 0); DV[gk] -= ST.burnHeat; }   // 타는 칸의 열: 상승 기류
      if (k === 0) {   // 타는 기체: 불길이 기체 속을 순식간에 훑고 지나간다(한 단계에 몇 칸씩, 옅게 흩어진 기체 사이의 빈틈도 건너뜀)
        const R = sweepOf[m] * RES;
        for (let q = 0; q < 14; q++) { const nx = x + ((rnd() * (2 * R + 1)) | 0) - R, ny = y + ((rnd() * (2 * R + 1)) | 0) - R;
          if (nx < 0 || ny < 0 || nx >= W || ny >= H) continue; const j = ny * W + nx;
          if (kindOf[mat[j]] === 0 && igniteOf[mat[j]] > 0 && burn[j] === 0 && conc[j] >= ignCOf[mat[j]]) { burn[j] = rint(burnMin[mat[j]], burnMax[mat[j]]); wake(nx, ny); } }
      }
      if (y > 0 && rnd() < 0.35) { const a = mat[i - W];   // 불꽃: 위가 빈 칸이거나, 타지 않는 기체(연기·독 연기 등)면 그 기체를 위로 밀어내고 피어난다
        if (a === AIR) setCell(x, y - 1, FIRE);
        else if (kindOf[a] === 0 && (igniteOf[a] === 0 || conc[i - W] < ignCOf[a])) { if (y > 1 && mat[i - 2 * W] === AIR) swap(i - W, i - 2 * W, x, y - 1, x, y - 2); else if (rnd() < 0.3) setCell(x, y - 1, AIR); if (mat[i - W] === AIR) setCell(x, y - 1, FIRE); } }
      if (smokeOf[m] > 0 && y > 1 && rnd() < smokeOf[m] * smokeK * ST.rate) { const sx = x + ((rnd() * 3) | 0) - 1; if (sx >= 0 && sx < W) { const j = i - W + sx - x; if (mat[j] === AIR) setCell(sx, y - 1, SOOT); else if (kindOf[mat[j]] === 4 && y > 2 && mat[j - W] === AIR) setCell(sx, y - 2, SOOT); } }   // 매연: 바로 위 세 칸 중 하나가 비었을 때만 생김(확률식)
      if (--burn[i] === 0) {
        if (explR[m] && (k !== 0 || conc[i] >= boomC[m])) explQueue.push({ x, y, r: explR[m], p: explP[m], by: MATDEF[m].name });   // 옅은 기체는 터지지 않고 확 타기만 함
        else if (k === 0) { setCell(x, y, FIRE); return; }
        ev('다 탐: ' + MATDEF[m].name);
        setCell(x, y, burnToOf[m]);
        return;
      }
    }

    // 3-1) 늘 뜨거운 물질(용암): 이웃을 불꽃처럼 달군다. 물에 식으면 굳는다
    if (hotOf[m]) {
      { const busy = c => c !== m && (kindOf[c] !== 3 || heatToOf[c] >= 0 || igniteOf[c] > 0); if ((y > 0 && busy(mat[i - W])) || (y + 1 < H && busy(mat[i + W])) || (x > 0 && busy(mat[i - 1])) || (x + 1 < W && busy(mat[i + 1]))) wake(x, y); }   // 둘레가 모두 같은 용암·바위면 잠듦
      if (heatNeighbor(x, y, true) && coolToOf[m] >= 0 && rnd() < 0.3) { setCell(x, y, coolToOf[m]); ev(MATDEF[m].name + '이(가) 식어 ' + MATDEF[coolToOf[m]].name); return; }
      if (y > 0 && mat[i - W] === AIR && rnd() < 0.02) setCell(x, y - 1, FIRE);
    }

    // 4) 움직임
    if (k === 3) return; // 고정
    if (k === 4) { // 불꽃
      wake(x, y);
      if (heatNeighbor(x, y, true)) { setCell(x, y, rnd() < 0.5 ? MID.steam : AIR); return; }
      if (ALT_GAS) { altFire(i, x, y, m); return; }
      if (--life[i] === 0) { setCell(x, y, rnd() < ST.endRate * smokeK ? SOOT : AIR); return; }
      { const gk = ((y / VS) | 0) * VGW + ((x / VS) | 0); DV[gk] -= ST.heat; velUsed = frame; }   // 불꽃의 열: 그 자리 흐름에 상승 기류
      const fgk = ((y / VS) | 0) * VGW + ((x / VS) | 0), fu = VU[fgk];
      const nx = x + (fu > 0.4 && rnd() < 0.5 ? 1 : fu < -0.4 && rnd() < 0.5 ? -1 : rint(-1, 1)), ny = y - (rnd() < 0.7 ? 1 : 0);   // 불꽃도 흐름을 탐
      if (nx >= 0 && ny >= 0 && nx < W) { const j = ny * W + nx; if (j !== i && kindOf[mat[j]] === 0 && mat[j] === AIR) swap(i, j, x, y, nx, ny); }
      return;
    }
    if (k === 0) { // 기체(공기 제외)
      wake(x, y);
      // 최적화: 흐름을 타는 기체(연기·가연성 가스·증기)는 두 단계에 한 번만 계산하고, 그때 두 단계 몫을 한꺼번에 적용한다(모양·빠르기는 같게)
      if (lifeMax[m] && (K === 1 ? --life[i] === 0 : (life[i] <= 2 ? (life[i] = 0, true) : (life[i] -= 2, false)))) { setCell(x, y, rnd() < expirePOf[m] * conc[i] / 255 ? expireToOf[m] : AIR);   // 옅게 퍼진 증기는 그만큼 적게 물이 됨(양 보존)
        if (mat[i] !== AIR) ev(MATDEF[m].name + '이(가) 식어 ' + MATDEF[mat[i]].name); return; }
      if (ALT_GAS) { altGas(i, x, y, m); return; }
      // 농도: ① 옆 빈칸으로 절반을 나눠 퍼진다(짙은 칸만) ② 같은 기체끼리는 농도가 고르게 섞인다 ③ 천천히 옅어지고,
      //  너무 옅어진 칸은 옆의 같은 기체에 합쳐지거나 사라진다. 전체 양은 나눔·합침에서 보존된다
      if (burn[i] === 0) { const g = GASC[m] || GASC[0], r = rnd() * 4 | 0, nx = x + (r === 0 ? -1 : r === 1 ? 1 : 0), ny = y + (r === 2 ? -1 : r === 3 ? 1 : 0);
        if (g[1] > 0 && rnd() < g[1] * K) { if (conc[i] <= 1) { setCell(x, y, AIR); return; } conc[i]--; }
        if (nx >= 0 && ny >= 0 && nx < W && ny < H) { const j = ny * W + nx, d = mat[j];
          if (d === AIR && conc[i] >= 2 * CMIN && rnd() < g[0] * K * (m === SOOT ? smokeK * smokeK : 1)) { const c = conc[i], lf = life[i]; setCell(nx, ny, m); conc[j] = c >> 1; conc[i] = c - (c >> 1); life[j] = lf; return; }
          if (d === m) { if (conc[i] < CMIN && conc[i] + conc[j] <= 255) { conc[j] += conc[i]; setCell(x, y, AIR); return; }
            const t = conc[i] + conc[j]; conc[i] = t >> 1; conc[j] = t - (t >> 1); } } }
      // 기체(확률식 원리): 단계의 절반만 움직인다. 움직일 때는 ① 위가 비었으면 위로 ② 아니면 가던 옆 방향으로,
      //  막히면 반대쪽으로 가며 방향을 뒤집음 ③ 그것도 막히면 아래가 빈 공기일 때만 아래로.
      //  더 무거운 기체 칸과는 가끔(1/4) 자리를 바꿔 가벼운 기체가 위로 빠져나간다. 공기보다 무거운 기체(냉기)는 위아래를 뒤집어 적용
      if (GLIFT[m] !== undefined) {   // 연기·가연성 가스·증기: 저해상도 속도장(소용돌이치는 흐름)을 따라 흘러간다. 자리마다 흐름이 달라 늘어나고 갈라지고 말린다
        velUsed = frame; if (m === SOOT) { smokeCnt++; if (smokeK < 1 && rnd() < (1 - smokeK) * 0.012 * K) { setCell(x, y, AIR); return; } } const gi = ((y / VS) | 0) * VGW + ((x / VS) | 0); GDA[gi] += conc[i] * K; const hot = lifeMax[m] ? Math.min(1, life[i] / (lifeMax[m] * lifeK[m])) : 0;
        // 흐름은 격자 칸 사이를 부드럽게 이어서 읽는다(칸 경계에서 줄무늬가 생기지 않게). 칸마다 흔들림을 크게 줘서 같이 움직이는 칸들이 줄 맞춰 이동하지 않게
        const fx = x / VS - 0.5, fy = y / VS - 0.5, ix = fx < 0 ? 0 : fx | 0, iy = fy < 0 ? 0 : fy | 0, tx = fx - ix < 0 ? 0 : fx - ix, ty = fy - iy < 0 ? 0 : fy - iy, g0 = iy * VGW + ix;
        const fu = (VU[g0] * (1 - tx) + VU[g0 + 1] * tx) * (1 - ty) + (VU[g0 + VGW] * (1 - tx) + VU[g0 + VGW + 1] * tx) * ty, fv = (VV[g0] * (1 - tx) + VV[g0 + 1] * tx) * (1 - ty) + (VV[g0 + VGW] * (1 - tx) + VV[g0 + VGW + 1] * tx) * ty;
        const jt = GJIT[m] || 0.7, fl = GFLW[m] || 1;   // 가스는 흐름을 덜 타고 제멋대로 더 빨리 떠다닌다(잉크처럼 실타래가 지지 않게)
        const sp = GSPD[m] || 1;   // 게임용 속도 배율(물리 비율은 그대로, 화면 크기에 맞춰 빠르게)
        const SQ = K === 2 ? 1.4142 : 1;   // 두 단계 몫: 고른 힘은 2배, 무작위 흔들림은 √2배(두 번 흔든 것과 같은 퍼짐)
        if (GLAT[m]) {   // 연기: 뜨는 힘(열 상승기류·뜨거움)은 그대로, 옆 흐름·소용돌이·흔들림만 약하게(날파리처럼 정신없이 움직이지 않게)
          const SP = m === SOOT ? ST : SMK, lt = SP.lat, sj = SP.jit, dv = DV[gi]; let bx = hv[i] + K * fu * lt + (rnd() - 0.5) * sj * lt * SQ, by = vel[i] + K * ((fv - dv) * lt + dv - SP.lift * hot * hot) + (rnd() - 0.5) * sj * lt * SQ;
          hv[i] = bx; vel[i] = by; }
        const dm = jt > 1 ? (K === 2 ? 0.36 : 0.6) : 1;
        let ax = GLAT[m] ? hv[i] : hv[i] * dm + (K * fu * fl + (rnd() - 0.5) * jt * SQ) * sp, ay = GLAT[m] ? vel[i] : vel[i] * dm + (K * (fv * fl - (SMOKY[m] ? 0.35 * hot * hot : GLIFT[m])) + (rnd() - 0.5) * jt * SQ) * sp;   // 갓 생긴 뜨거운 연기는 위로, 나머지는 물질마다 일정한 뜨는 힘
        const CAP = 2 + K; if (ax > CAP) ax = CAP; else if (ax < -CAP) ax = -CAP; if (ay > CAP) ay = CAP; else if (ay < -CAP) ay = -CAP;
        let ci = i, cx = x, cy = y;
        for (let n = 0; n < K; n++) {
          let mx = 0, my = 0; if (ax >= 1) { mx = 1; ax -= 1; } else if (ax <= -1) { mx = -1; ax += 1; } if (ay >= 1) { my = 1; ay -= 1; } else if (ay <= -1) { my = -1; ay += 1; }
          if (!mx && !my) break;
          let nx = cx + mx, ny = cy + my;
          if (!gFree(nx, ny)) { if (my && gFree(cx + (mx || (rnd() < 0.5 ? -1 : 1)), cy)) { nx = cx + (mx || (nx === cx ? (rnd() < 0.5 ? -1 : 1) : mx)); ny = cy; } else if (mx && gFree(cx, ny)) { nx = cx; } else { nx = -1; } }   // 막히면 벽·천장을 따라 미끄러짐
          if (nx < 0 && SMOKY[m] && rnd() < (m === SOOT ? ST : SMK).scatter) {   // 연기끼리 막히면 빈 이웃 칸(아래·옆 포함)으로 비켜 난다: 천장에 쌓인 연기가 아래로 차오름
            const r0 = rnd() * 8 | 0; for (let q = 0; q < 8; q++) { const d = (r0 + q) & 7, tx2 = cx + DX8[d], ty2 = cy + DY8[d]; if (gFree(tx2, ty2)) { nx = tx2; ny = ty2; break; } } }
          if (nx < 0 && MERGE_GAS && rnd() < 0.5) { const tx2 = cx + mx, ty2 = cy + my;   // 사방이 막혀 비켜 갈 곳이 없을 때만(가스가 꽉 몰린 곳) 부딪힌 같은 가스와 한 칸으로 합친다. 가장자리는 합쳐지지 않아 모양이 그대로
            if (tx2 >= 0 && ty2 >= 0 && tx2 < W && ty2 < H) { const j = ty2 * W + tx2; if (mat[j] === m && burn[j] === 0 && conc[j] + conc[ci] <= 255) { const cs = conc[j] + conc[ci]; life[j] = ((life[j] * conc[j] + life[ci] * conc[ci]) / cs) | 0 || 1; conc[j] = cs; setCell(cx, cy, AIR); return; } } }
          if (nx < 0 && GJIT[m]) {   // 같은 기체에 막히면 그 줄을 따라 훑어 첫 빈 칸으로(덩어리 전체가 함께 떠오르고 퍼짐)
            let tx2 = cx + mx, ty2 = cy + my, kk = 0; while (kk < 6 && tx2 >= 0 && ty2 >= 0 && tx2 < W && ty2 < H && mat[ty2 * W + tx2] === m) { tx2 += mx; ty2 += my; kk++; }
            if (kk > 0 && gFree(tx2, ty2)) { nx = tx2; ny = ty2; } }
          if (nx >= 0 && gFree(nx, ny)) { const j = ny * W + nx;
            if (conc[ci] >= 2 * CMIN && rnd() < GSPL[m]) { const c = conc[ci], lf = life[ci]; setCell(nx, ny, m); conc[j] = c >> 1; conc[ci] = c - (c >> 1); life[j] = lf; hv[j] = ax; vel[j] = ay; fallN[j] = fallN[ci]; }
            else { swap(ci, j, cx, cy, nx, ny); ci = j; cx = nx; cy = ny; } }
          else { ax *= 0.5; ay *= 0.5; break; }
        }
        hv[ci] = ax; vel[ci] = ay;
        return;
      }
      if (GPROB[m]) {   // 확률식 기체 이동(가연성 가스 B): 물질별 확률 [전체, 위, 옆, 아래](%). 한 번에 한 칸, 속도·흐름 없음
        if (m === SOOT) { smokeCnt++; if (smokeK < 1 && rnd() < (1 - smokeK) * 0.012) { setCell(x, y, AIR); return; } }
        const q = GPROB[m]; if (rnd() * 101 >= q[0]) return;   // 이번 단계에 움직일지
        const can = (xx, yy) => { if (xx < 0 || yy < 0 || xx >= W || yy >= H) return false; const t = mat[yy * W + xx]; if (t === AIR) return true;
          if (kindOf[t] !== 0 || t === m) return false; return rnd() * 101 > 74 && densOf[t] > densOf[m]; };   // 다른 기체: 가끔, 상대가 더 무거우면 자리 바꿈
        if (rnd() * 101 < q[1] && can(x, y - 1)) { swap(i, i - W, x, y, x, y - 1); return; }
        if (rnd() * 101 < q[2]) { const d = dir[i] || (rnd() < 0.5 ? -1 : 1);   // 가던 방향 먼저, 막히면 반대로(방향 뒤집음)
          if (can(x + d, y)) { swap(i, i + d, x, y, x + d, y); dir[i + d] = d; return; }
          if (can(x - d, y)) { swap(i, i - d, x, y, x - d, y); dir[i - d] = -d; return; } }
        if (rnd() * 101 < q[3] && y + 1 < H && mat[i + W] === AIR) { swap(i, i + W, x, y, x, y + 1); return; }   // 아래는 완전히 빈 칸일 때만
        return;
      }
      const lightG = densOf[m] < 0.8;   // 연기·증기처럼 가벼운 기체는 매 단계 움직이고, 흔들리며 빠르게 솟는다
      if (rnd() >= (lightG ? 1 : m === MID.toxgas ? TXT.move : 0.5)) return;
      const up = densOf[m] > densOf[AIR] ? 1 : -1;
      if (lightG && y > 1 && rnd() < 0.5) {   // 솟구침: 위 또는 위 대각선으로 한 번 더(기둥이 위로 갈수록 흔들리며 넓어짐)
        const sx = rnd() < 0.6 ? (rnd() < 0.5 ? -1 : 1) : 0, nx = x + sx;
        if (nx >= 0 && nx < W && mat[(y - 1) * W + nx] === AIR && (sx === 0 || mat[i + sx] === AIR)) { swap(i, i - W + sx, x, y, nx, y - 1); return; }
      }
      gM = m; gUp = up; const into = gasInto;
      if (into(x, y + up)) { swap(i, i + up * W, x, y, x, y + up); return; }
      let d = dir[i] || (rnd() < 0.5 ? -1 : 1);
      if (into(x + d, y)) { swap(i, i + d, x, y, x + d, y); dir[i + d] = d; return; }
      if (into(x - d, y)) { swap(i, i - d, x, y, x - d, y); dir[i - d] = -d; return; }
      if (up > 0) {   // 무거운 기체: 같은 기체에 막혀 있으면 그 줄을 따라 훑어 처음 만나는 빈 칸으로 빠져나간다(고인 기체가 낮은 곳으로 평평하게 퍼짐)
        for (const s of [d, -d]) { let nx = x + s, k = 1;
          const KM = m === MID.toxgas ? TXT.scan : 8; while (k <= KM && nx >= 0 && nx < W && mat[y * W + nx] === m) { nx += s; k++; }
          if (k > 1 && k <= KM && nx >= 0 && nx < W && mat[y * W + nx] === AIR) { swap(i, y * W + nx, x, y, nx, y); dir[y * W + nx] = s; return; } }
      }
      dir[i] = d;
      const dn = y - up; if (dn >= 0 && dn < H && mat[dn * W + x] === AIR && rnd() < (up < 0 ? 0.9 : 0.12)) swap(i, i - up * W, x, y, x, dn);   // 무거운 기체는 위로 잘 떠오르지 않고 바닥을 따라 넓게 깔림
      return;
    }
    // 가루·액체 (확률식 원리를 직접 구현)
    //  떨어질 때: 낙하 속도가 매 단계 쌓이고, 1을 넘는 만큼 2마다 한 칸씩 더 내려간다.
    //    더 내려갈 때 옆 속도가 1 이상이면 그쪽으로, 아니면 가끔 좌우로 살짝 흩어진다(1/8씩).
    //    가루는 막 떨어지기 시작할 때 아주 가끔 머뭇거린다.
    //  내려앉으면 낙하 속도는 0. 액체는 '한쪽만 비어 있으면' 그쪽으로 옆 속도를 더하고(흐름 힘),
    //    옆 속도가 1 이상인 동안 한 칸씩 가며 매번 감쇠한다. 옆 속도가 작으면 대각선 아래로 미끄러지며 옆 속도 ±1을 얻는다.
    //  가루는 옆으로 흐르지 않고 대각선 아래로만 미끄러진다(그래서 더미가 생김)
    if (k === 2 && m !== MID.lava && rnd() < 0.08) {   // 얼룩: 닿은 단단한 칸에 액체 색이 밴다(물은 젖음, 곧 마름)
      const r4 = (rnd() * 3) | 0, j = r4 === 0 ? (y + 1 < H ? i + W : -1) : r4 === 1 ? (x > 0 ? i - 1 : -1) : (x + 1 < W ? i + 1 : -1);
      if (j >= 0 && kindOf[mat[j]] === 3) { stainM[j] = m; stainA[j] = 255; }
    }
    if (k === 2) { liquidStep(i, x, y, m); return; }
    // 뜨기: 자기보다 무거운 액체 속에 잠긴 가루(얼음조각 등)는 위의 액체와 자리를 바꿔 천천히 떠오른다
    if (k === 1 && y > 0) { const a = mat[i - W]; if (kindOf[a] === 2 && densOf[a] > densOf[m]) { if (rnd() < 0.35) swap(i, i - W, x, y, x, y - 1); else wake(x, y); return; } }
    // 모래 틈에 갇힌 외톨이 물 칸(옆·아래가 모두 막힘) 위의 가루는 그 물과 자리를 바꾸며 가라앉지 않는다(물이 더미 위로 밀려 올라가지 않게. 그 물은 아래로 스며 내려감)
    const pocket = k === 1 && y + 2 < H && kindOf[mat[i + W]] === 2 && (liqPocket(i + W, x) || !underSurface(i + W));
    // 수면 위 더미 속 물 위에 얹힌 가루: 물을 위로 밀어 올리지 않고, 같은 줄 더미 바깥으로 빼낸다(더미 옆으로 배어 나와 흘러내림). 그 뒤 가루가 그 자리로 내려앉음
    if (pocket && usExit >= 0 && densOf[m] > densOf[mat[i + W]] && rnd() < 0.2) { const ex = usExit % W, ey = (usExit / W) | 0; swap(i + W, usExit, x, y + 1, ex, ey); swap(i, i + W, x, y, x, y + 1); return; }
    if (!pocket && y + 1 < H && canFallInto(m, mat[i + W])) {
      if (stickOf[m] > 0 && vel[i] === 0 && ((y > 0 && kindOf[mat[i - W]] === 3) || (x > 0 && kindOf[mat[i - 1]] === 3) || (x + 1 < W && kindOf[mat[i + 1]] === 3)) && rnd() < stickOf[m]) return;   // 천장·벽에 들러붙어 버팀(잠듦)
      let v = vel[i];
      if (k === 1 && v < 1 && rnd() < 0.05) { wake(x, y); return; }
      v += 0.25 * gravOf[m]; if (v > 12) v = 12;
      let ci = i + W, cy = y + 1, cx = x;
      if (kindOf[mat[ci]] === 2) { swap(i, ci, x, y, x, cy); vel[ci] = 0.3; return; }   // 더 가벼운 액체 속으로는 천천히
      swap(i, ci, x, y, x, cy); vel[ci] = v;
      if (k === 2) dir[ci] = 0;
      let dx = 0;
      for (let extra = v - 1; extra > 0 && cy + 1 < H; extra -= 2) {
        const h = hv[ci];
        if (h >= 1 || h <= -1) dx = h > 0 ? 1 : -1;
        else if (rnd() < 0.5) { const r = rnd(); dx = r < 0.125 ? -1 : r < 0.25 ? 1 : 0; }
        const nx = cx + dx; if (nx < 0 || nx >= W) break;
        const j = (cy + 1) * W + nx;
        if (!canFallInto(m, mat[j]) || kindOf[mat[j]] === 2 || (dx && kindOf[mat[cy * W + nx]] === 3)) break;
        swap(ci, j, cx, cy, nx, cy + 1); ci = j; cx = nx; cy++;
      }
      return;
    }
    if (k === 1 && !pocket && y + 1 < H && kindOf[mat[i + W]] === 2 && densOf[m] > densOf[mat[i + W]]) wake(x, y);   // 물 위에 얹힌 가루는 확률로 못 가라앉았을 뿐 → 잠들지 않고 다음에 다시 시도
    const vHit = vel[i]; vel[i] = 0;
    // 떨어지던 액체가 아직 떨어지는 액체 위에 얹히면 칸이 아니라 튀는 입자가 된다(물줄기가 부딪히며 흩어짐)
    const below = y + 1 < H ? mat[i + W] : -1, belowFalling = below >= 0 && kindOf[below] === 2 && vel[i + W] > 0;
    if (k === 2 && vHit >= 0.25 * gravOf[m] && belowFalling && particles.length < 6000 * RES * RES) {
      const a = (rnd() - 0.5) * 2.6, vh = Math.min(vHit, 4.5); particles.push({ x: x + 0.5, y: y + 0.5, vx: Math.sin(a) * vh * 0.35 + hv[i] * 0.5, vy: -vh * (0.1 + rnd() * 0.25), m, burn: burn[i], c: conc[i] }); setCell(x, y, AIR); return;
    }
    const open = nx => nx >= 0 && nx < W && (kindOf[mat[y * W + nx]] === 0 || kindOf[mat[y * W + nx]] === 4);
    if (k === 2 && !belowFalling) {
      // 옆 흐름: 한쪽만 비었을 때만 그쪽으로 flow만큼 옆 속도를 더한다. 1을 넘으면 한 칸 가고 감쇠.
      // 옆 속도가 1 이상이면 막힐 때까지 한 칸씩 가며 매번 감쇠. 아무 데도 못 갔으면 대각선 아래로 미끄러지며 옆 속도 ±1
      const L = open(x - 1), Rr = open(x + 1), fl = flowSpdOf[m], dmp = dampOf[m];
      let h = hv[i], ci = i, cx = x;
      if (Rr && !L) { h += fl; if (h >= 1) { swap(ci, ci + 1, cx, y, cx + 1, y); ci++; cx++; h *= dmp; } }
      else if (L && !Rr) { h -= fl; if (h <= -1) { swap(ci, ci - 1, cx, y, cx - 1, y); ci--; cx--; h *= dmp; } }
      if (h >= 1 || h <= -1) { const sdx = h > 0 ? 1 : -1; while ((h >= 1 || h <= -1) && open(cx + sdx)) { swap(ci, ci + sdx, cx, y, cx + sdx, y); ci += sdx; cx += sdx; h *= dmp; if (y + 1 < H && kindOf[mat[ci + W]] === 0) break; } }   // 받침이 없는 곳에 나서면 멈추고 다음 단계에 떨어짐(허공으로 얇은 판처럼 뻗어 나가지 않게)
      hv[ci] = h;
      if (ci !== i) { dir[ci] = 0; return; }
      if (h >= 1 || h <= -1) return;
    }
    if (y + 1 < H && (k === 2 || rnd() < slideOf[m])) {   // 대각선 아래(가루는 끈기만큼 가끔만)
      const s0 = rnd() < 0.5 ? -1 : 1;
      for (let t = 0; t < 2; t++) {
        const dx = t === 0 ? s0 : -s0, nx = x + dx;
        if (nx < 0 || nx >= W) continue;
        const jj = i + W + dx;
        if (canFallInto(m, mat[jj]) && kindOf[mat[i + dx]] !== 3 && !(k === 1 && kindOf[mat[jj]] === 2 && (liqPocket(jj, nx) || !underSurface(jj)))) { swap(i, jj, x, y, nx, y + 1); if (k === 2) { hv[jj] = dx; dir[jj] = 0; } return; }
      }
    } else if (k === 1 && y + 1 < H && ((x > 0 && canFallInto(m, mat[i + W - 1])) || (x + 1 < W && canFallInto(m, mat[i + W + 1])))) wake(x, y);   // 미끄러질 자리가 있을 때만 깨어 있음(없으면 잠듦)
    if (k === 2 && dir[i] < 4) { dir[i]++; wake(x, y); }   // 못 움직여도 몇 프레임은 더 깨어 있어 옆 속도가 쌓일 기회를 준다
  }

  // 액체 한 칸의 움직임 (참고한 액체 동작을 우리 코드로 다시 짬)
  //  1) 아래로 들어갈 수 있으면 한 칸 내려가고 낙하 속도 += 중력×0.25. (속도-1)이 0보다 큰 동안 2씩 빼며 한 칸씩 더 내려간다.
  //     더 내려갈 때마다 50% 확률로 옆 방향을 다시 정한다(옆 속도가 1 미만이면 1/8 왼쪽, 1/8 오른쪽, 나머지 곧장. 1 이상이면 그 방향).
  //     더 내려가다 무언가에 막히면 낙하 속도는 0이 된다.
  //  2) 아래가 막혔을 때 그 칸이 '이번 프레임에 아직 갱신되지 않은, 떨어지는 액체'이고 나도 떨어지던 중이면 튀는 입자가 된다.
  //  3) 아래가 막혀 있고 그 아래 칸이 액체가 아니거나 멈춰 있으면: 한쪽만 들어갈 수 있을 때 그쪽으로 옆 속도 += 흐름(0.9),
  //     1을 넘으면 한 칸 가고 옆 속도 ×= 감쇠(0.8).
  //  4) (떨어졌든 아니든) 옆 속도가 1 이상이면 막힐 때까지 그 방향으로 한 칸씩 가며 매번 ×감쇠.
  //  5) 이번에 아무 데도 안 갔고 옆 속도도 1 미만이면 대각선 아래(무작위 쪽 먼저)로 가며 옆 속도를 ±1로.
  //  6) 끝내 못 움직이면 몇 프레임만 더 깨어 있다가 잠든다.
  // 아래 칸 j가 아직 갱신 안 된 떨어지는 액체면 입자로(칸이 가진 속도 그대로 입자가 됨)
  const COH_LAYERS = 8, CREEP_K = 3, NECK = 0, SAG = 0.25, HANG = true;   // 점액이 표면에서 몇 겹까지 서로 붙잡는지(기본 해상도 기준)
  function tryParticle(wasFalling, j, ci, cx, cy, v, m) {
    if (wasFalling && !stickOf[m] && kindOf[mat[j]] === 2 && stamp[j] !== curStamp && vel[j] > 0 && particles.length < 6000 * RES * RES) {   // 끈적한 액체(접착력 있음)는 튀지 않음
      particles.push({ x: cx + 0.5, y: cy + 0.5, vx: hv[ci], vy: v, m, burn: burn[ci], c: conc[ci] });
      setCell(cx, cy, AIR); return true;   // 칸은 비운다(예전엔 주석에 묻혀 칸이 남아 물이 복제됐음)
    }
    return false;
  }
  function canSide(m, nx, cy) { return nx >= 0 && nx < W && canFallInto(m, mat[cy * W + nx]); }
  // 끈적한 액체는 옆으로 흘러도 받쳐진 곳(아래가 막힘)이나 표면에 닿는 곳으로만 간다: 가장자리에서 허공으로 튀어 나가 흩어지지 않고, 대각선으로 처져 표면을 타고 내려감
  function sideOK(m, nx, cy) { if (!canSide(m, nx, cy)) return false; if (!stickOf[m] || cy + 1 >= H) return true; const j = cy * W + nx; return !canFallInto(m, mat[j + W]) || touchesSolid(j, nx); }
  // 한 칸 옆걸음: 받쳐진 곳뿐 아니라, 떠나는 칸 바로 아래가 같은 점액이면(덩어리 어깨) 옆으로 나가 처질 수 있다. 입구에 선 점액 면이 유리벽처럼 버티지 않고 넘쳐 흐름
  // 응집력(표면장력): 끈적하지 않은 액체가 옆 빈 칸으로 나갈 때, 나간 자리 둘레(떠나는 칸 빼고 8칸)에 같은 액체가 하나도 없으면
  //  떨어져 나가지 않는다(가끔만 새어 나감). 물이 한 칸 두께의 듬성한 막으로 끝없이 번져 모래알처럼 되지 않고 덩어리로 남는다
  const COH_R = 4;
  function sameN(m, x, y, skip1, skip2) {   // 둘레 8칸의 같은 액체 수(두 칸은 빼고 셈)
    let n = 0; for (let dy = -1; dy <= 1; dy++) { const yy = y + dy; if (yy < 0 || yy >= H) continue;
      for (let dx = -1; dx <= 1; dx++) { const xx = x + dx; if ((!dx && !dy) || xx < 0 || xx >= W) continue; const q = yy * W + xx; if (q !== skip1 && q !== skip2 && mat[q] === m) n++; } }
    return n; }
  // 표면장력: 옆으로 옮길 때 같은 액체와 닿는 칸 수(경계 길이의 반대)가 줄면 그 이동을 막는다(막는 세기 = 물성 tens).
  //  · 혼자 떨어진 방울(붙은 이웃 없음)은 막지 않음  · 더 낮은 곳으로 흘러가는 길이면 막지 않음(흐름·수압 우선)
  function cohOK(m, j, nx, ny, from) {
    if (stickOf[m] > 0) return true;
    const fx = from % W, fy = (from / W) | 0, before = sameN(m, fx, fy, j, -1);
    if (before === 0) return true;
    const after = sameN(m, nx, ny, from, -1), sd = nx > fx ? 1 : -1;
    if (after >= before - 1) {
      // 겉면 칸(위가 트였고 아래는 같은 액체): 같은 줄 이웃 옆으로만(겉면이 한 칸짜리 돌기로 흩어지지 않게)
      if (ny > 0 && mat[from - W] !== m && ny + 1 < H && mat[j + W] === m) {
        const l = nx > 0 && j - 1 !== from && mat[j - 1] === m, r = nx + 1 < W && j + 1 !== from && mat[j + 1] === m;
        if (l || r || downhill(m, nx, ny, sd)) return true;
        return rnd() >= Math.min(0.97, tensOf[m] * 2.7);
      }
      return true;
    }
    if (downhill(m, nx, ny, sd)) return true;
    const loss = (before - after) / before;   // 잃는 접촉 비율이 클수록, 표면장력이 셀수록 막힘
    return rnd() >= Math.min(0.97, tensOf[m] * 2.7 * (after === 0 ? 1 : loss));
  }
  // 외톨이 방울(둘레 8칸에 같은 액체가 하나 이하)은 가까운(COH_R·RES칸 안) 같은 액체 쪽으로 한 칸 끌려간다: 흩어진 방울이 다시 모임
  function cohPull(i, x, y, m) {
    if (stickOf[m] > 0 || rnd() >= cohOf[m] * 2) return false;
    // 겉면의 외톨이 칸(위는 트였고 아래는 같은 액체, 양옆은 다른 것): 같은 줄의 가까운 겉면 칸 쪽으로 미끄러져 붙는다
    if (y > 0 && y + 1 < H && mat[i - W] !== m && mat[i + W] === m && !(x > 0 && mat[i - 1] === m) && !(x + 1 < W && mat[i + 1] === m) && !downhill(m, x, y, -1) && !downhill(m, x, y, 1)) {
      const R = COH_R * 2 * RES, s0 = rnd() < 0.5 ? -1 : 1;
      for (let d = 2; d <= R; d++) for (let t = 0; t < 2; t++) { const s = t ? -s0 : s0, xx = x + s * d; if (xx < 0 || xx >= W) continue;
        const q = y * W + xx; if (mat[q] !== m) continue;
        const a = i + s; if (canFallInto(m, mat[a]) && mat[a + W] === m) { swap(i, a, x, y, x + s, y); return true; }
        return false; }
      return false;
    }
    let n = 0; for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { if (!dx && !dy) continue; const xx = x + dx, yy = y + dy; if (xx >= 0 && yy >= 0 && xx < W && yy < H && mat[yy * W + xx] === m && ++n > 1) return false; }
    const R = COH_R * RES, s0 = rnd() < 0.5 ? -1 : 1;
    for (let d = 2; d <= R; d++) for (let t = 0; t < 2; t++) { const s = t ? -s0 : s0, xx = x + s * d; if (xx < 0 || xx >= W) continue;
      if (mat[y * W + xx] === m || (y + 1 < H && mat[(y + 1) * W + xx] === m) || (y > 0 && mat[(y - 1) * W + xx] === m)) {
        const nx = x + s; if (nx < 0 || nx >= W) return false; const a = y * W + nx;
        if (y + 1 < H && canFallInto(m, mat[a + W])) { if (canFallInto(m, mat[a])) { swap(i, a + W, x, y, nx, y + 1); return true; } return false; }   // 그쪽 대각선 아래로 흘러감
        if (canFallInto(m, mat[a])) { swap(i, a, x, y, nx, y); return true; }
        return false; } }
    return false;
  }
  // 내리막: 그쪽으로 겉면(빈 칸이고 아래는 받쳐짐)을 따라가다 아래가 빈 곳(더 낮은 곳)이 나오는가. 같은 높이 빈틈만 있으면 거짓
  // 압력 전달: 이어진 같은 액체(상하좌우)를 너비 우선으로 훑어 높은 겉면 칸(위가 빈)과 낮은 빈자리(액체와 옆·위로 맞닿고 받쳐진 빈 칸)를 모은 뒤,
  //  가장 높은 겉면 칸을 가장 낮은 빈자리로 옮긴다(높이 차가 2줄 이상인 동안, 한 번에 최대 PMOVE칸). 아래 통로로 이어진 웅덩이들이 높이를 맞춘다
  let pBudget = 0, PQ = null, pMark = null, pStamp = 0; const PMAX = 40000, PMOVE = 48, pSrc = [], pTgt = [];
  let sMark = null, sGen = 1, sRow = 0, pLast = -1, pDeep = -1, pStep0 = 0; const pAgain = [], pTgtO = [], pTgtP = [];
  const pTop = (a, m) => kindOf[a] === 0 || (kindOf[a] === 1 && densOf[a] < densOf[m]);   // 위가 비었거나 떠 있는 가벼운 가루(얼음조각)면 겉면
  // 이어진 액체는 종류가 달라도(물·산·묽은 산·기름 등) 한 덩어리로 보고 수면을 맞춘다(물 위를 묽은 산 막이 덮어도 막 너머로 퍼짐).
  //  위아래 층(무거운 것이 아래)은 보통 가라앉기 규칙이 정한다. 용암은 따로(물과 섞이면 반응하므로)
  const LAVA_ID = MID.lava;
  function pLiq(t, lava) { return kindOf[t] === 2 && !stickOf[t] && ((t === LAVA_ID) === lava); }
  function pressLevel(i0, m) {
    if (!pMark) { pMark = new Uint32Array(W * H); PQ = new Int32Array(PMAX); sMark = new Uint32Array(W * H); }
    const lava = m === LAVA_ID;
    pStamp++; let qh = 0, qt = 0; PQ[qt++] = i0; pMark[i0] = pStamp; pSrc.length = 0; pTgt.length = 0; pDeep = i0;
    while (qh < qt) {
      const q = PQ[qh++], qx = q % W, qy = (q / W) | 0, qm = mat[q]; sMark[q] = sGen; if (q > pDeep) pDeep = q;
      if (qy > 0 && pTop(mat[q - W], qm)) pSrc.push(q);
      for (let k = 0; k < 4; k++) {
        const nx = k === 0 ? qx - 1 : k === 1 ? qx + 1 : qx, ny = k === 2 ? qy - 1 : k === 3 ? qy + 1 : qy;
        if (nx < 0 || ny < 0 || nx >= W || ny >= H) continue; const j = ny * W + nx; if (pMark[j] === pStamp) continue;
        const t = mat[j];
        if (pLiq(t, lava)) { pMark[j] = pStamp; if (qt < PMAX) PQ[qt++] = j; continue; }
        if (k !== 3 && kindOf[t] === 0 && ny + 1 < H) { const u = mat[j + W], ku = kindOf[u];   // 받쳐진 빈 칸: 아래가 가루·단단한 것, 또는 멈춘 액체(떨어지는 물줄기 옆 허공은 아님)
          if (ku === 1 || ku === 3 || (ku === 2 && vel[j + W] <= 0)) { pMark[j] = pStamp; pTgt.push(j); } }
      }
    }
    if (!pSrc.length || !pTgt.length) return 0;
    pSrc.sort((a, b) => a - b);   // 위(작은 번호)부터
    // 빈자리를 '위가 트인 수면'과 '천장 아래 갇힌 빈 곳'으로 나눠 번갈아 채운다(한쪽만 먼저 다 채우느라 보이는 수면이 멈춰 있지 않게)
    pTgtO.length = 0; pTgtP.length = 0; for (const t of pTgt) (t >= W && kindOf[mat[t - W]] === 0 ? pTgtO : pTgtP).push(t);
    pTgtO.sort((a, b) => b - a); pTgtP.sort((a, b) => b - a);   // 아래(큰 번호)부터
    // 옮기는 양: 높이 차가 클수록 많이(빠르게), 비슷해질수록 조금씩(천천히 잦아듦)
    const head = (((pTgt.length ? Math.max(pTgtO[0] || 0, pTgtP[0] || 0) : 0) / W) | 0) - ((pSrc[0] / W) | 0), lim = Math.max(1, Math.min(PMOVE, head));
    let n = 0, a = 0, bo = 0, bp = 0, turn = 0;
    while (a < pSrc.length && n < lim && (bo < pTgtO.length || bp < pTgtP.length)) {
      const useO = bp >= pTgtP.length || (bo < pTgtO.length && (turn & 1) === 0); turn++;
      const tI = useO ? pTgtO[bo] : pTgtP[bp], sI = pSrc[a], sy = (sI / W) | 0, ty = (tI / W) | 0;
      if (ty < sy + 2) { if (useO) bo = pTgtO.length; else bp = pTgtP.length; continue; }
      if (!pLiq(mat[sI], lava) || !pTop(mat[sI - W], mat[sI])) { a++; turn--; continue; } if (kindOf[mat[tI]] !== 0) { if (useO) bo++; else bp++; turn--; continue; }   // 빈자리: 빈 칸, 또는 더 가벼운 액체(무거운 액체가 밀어내고 들어감: 물 밑에 깔린 산도 수평을 맞춤)
      swap(sI, tI, sI % W, sy, tI % W, ty); vel[tI] = 0; hv[tI] = 0; dir[tI] = 0; wake(sI % W, sy); pLast = tI; n++; a++; if (useO) bo++; else bp++;
    }
    return n;
  }
  // 수면 훑기: 잠든 웅덩이도 빠짐없이, 화면 전체를 몇 줄씩 돌며 액체 덩어리마다 한 번씩 수면 맞추기를 한다
  //  (겉면 칸이 먼저 잠들어 버려 높이가 안 맞은 채 굳거나, 턱 아래 빈 곳이 안 채워지는 일이 없게)
  function pressSweep() {
    if (!pMark) { pMark = new Uint32Array(W * H); PQ = new Int32Array(PMAX); sMark = new Uint32Array(W * H); }
    let calls = 0; const rows = Math.max(8, (H / 10) | 0);   // 열 단계마다 화면 전체를 한 바퀴
    // 지난 단계에 옮긴 덩어리는 높이가 맞을 때까지 이어서 맞춘다
    for (let k = pAgain.length - 1; k >= 0 && calls < 4; k--) { const e = pAgain.pop(); let i = e[0], m = mat[i]; if (kindOf[m] !== 2 || stickOf[m]) { i = e[1]; m = mat[i]; if (kindOf[m] !== 2 || stickOf[m]) continue; }
      if (pMark[i] > pStep0) continue;   // 이번 단계에 이미 맞춘 덩어리(같은 덩어리를 여러 번 겹쳐 옮기지 않게)
      calls++; pLast = -1; if (pressLevel(i, m) && pLast >= 0) pAgain.unshift([pLast, pDeep]); }   // 옮긴 자리가 흘러가 버려도, 처음 덩어리 안쪽 칸으로 다시 찾아 끊기지 않고 이어서
    calls = Math.min(calls, 2);
    for (let r = 0; r < rows && calls < 3; r++) {
      const y = sRow; sRow++; if (sRow >= H) { sRow = 1; sGen++; }
      if (y < 1 || y + 1 >= H) continue; const b = y * W;
      for (let x = 0; x < W && calls < 3; x++) { const i = b + x, m = mat[i];
        if (kindOf[m] !== 2 || stickOf[m] || sMark[i] === sGen || pMark[i] > pStep0 || !pTop(mat[i - W], m)) continue;
        calls++; pLast = -1; if (pressLevel(i, m) && pLast >= 0 && pAgain.length < 8) pAgain.push([pLast, pDeep]); }
    }
  }
  function downhill(m, cx, cy, s) { if (cy + 1 >= H) return false; const R = spreadOf[m] * 6;   // 넓은 단(段)도 끝까지 봄
    for (let d = 1, x = cx + s; d <= R && x >= 0 && x < W; d++, x += s) { const t = mat[cy * W + x]; if (t === m) continue; const kk = kindOf[t]; if (kk !== 0 && kk !== 4) return false; if (canFallInto(m, mat[(cy + 1) * W + x])) return true; }   // 같은 액체 칸은 건너서 봄   // 지나는 길은 빈 칸(기체)만: 옆의 다른 액체와 겉면에서 자리를 바꾸며 떨지 않게
    return false; }
  function sideStep(m, nx, cy, fx) { if (sideOK(m, nx, cy)) return true; return stickOf[m] > 0 && canSide(m, nx, cy) && cy + 1 < H && mat[(cy + 1) * W + fx] === m; }
  // 접착력(마찰)과 응집력: 같은 액체로 이어진 칸들을 가까운 곳부터 훑어(최대 COH_LAYERS겹) 표면(단단한 것·가루·강체)에 닿은 칸을 찾는다.
  //  찾으면 그 표면의 마찰(grip)만큼, 표면에서 멀수록 약하게 붙잡힌다. 표면과 이어지지 않은 덩어리는 그냥 떨어진다(공중에 뜨지 않음).
  //  매번 지금 모양으로 새로 찾으므로, 떨어져 나간 덩어리가 예전 연결을 기억해 버티는 일이 없다
  const CQ = new Int32Array(4096), CD = new Uint8Array(4096), CV = new Uint32Array(4096), noAnc = new Uint32Array(S); let cGen = 0;
  function cohesion(i0, x0, y0, m) {
    if (noAnc[i0] === frame) return 0;   // 이번 단계에 이미 '표면과 안 이어짐'으로 확인된 덩어리
    const R = COH_LAYERS * RES, SW = 2 * R + 1; let head = 0, tail = 0; cGen++;
    const vis = (x, y) => (y - y0 + R) * SW + (x - x0 + R);
    CQ[tail] = i0; CD[tail++] = 0; CV[vis(x0, y0)] = cGen;
    while (head < tail) {
      const i = CQ[head], d = CD[head++], x = i % W, y = (i / W) | 0;
      let grip = 0;
      for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
        if (!dx && !dy) continue; const nx = x + dx, ny = y + dy; if (nx < 0 || ny < 0 || nx >= W || ny >= H) continue;
        const j = ny * W + nx, t = mat[j], kt = kindOf[t];
        if (kt === 1 || kt === 3) { if (gripOf[t] > grip && !(i === i0 && dy === 1 && dx === 0)) grip = gripOf[t]; }
        else if (t === m && d < R && (dx === 0 || dy === 0) && nx - x0 <= R && x0 - nx <= R && ny - y0 <= R && y0 - ny <= R) {
          const vv = vis(nx, ny); if (CV[vv] !== cGen && tail < 4096) { CV[vv] = cGen; CQ[tail] = j; CD[tail++] = d + 1; }
        }
      }
      if (grip > 0) return stickOf[m] * grip * Math.pow(0.96, d / RES);
    }
    for (let k = 0; k < tail; k++) noAnc[CQ[k]] = frame;   // 같이 훑은 칸들도 이번 단계엔 다시 훑지 않음
    return 0;
  }
  // 끈적한 줄기: 맨 아래 칸이 한 칸 떨어질 때 위로 이어진 같은 점액 기둥을 통째로 한 칸 끌어내린다(꿀 줄기처럼 끊기지 않음).
  //  위로 훑다가 표면에 직접 붙은 칸(닻)이나 단단한 것에 막히면, 그 옆의 점액을 줄기 안으로 끌어와 줄기가 늘어난다(덩어리가 가늘어지며 늘어남).
  //  더 끌어올 것이 없으면 줄기가 아래쪽 6할 지점에서 끊어지고, 위에 남은 줄기는 탄성으로 되감겨 올라간다
  const TLIM = 160 * RES;
  function isAnchor(j, x) {
    const a = kindOf[mat[j - W]], b = j + W < W * H ? kindOf[mat[j + W]] : 1, l = x > 0 ? kindOf[mat[j - 1]] : 1, r = x + 1 < W ? kindOf[mat[j + 1]] : 1;
    return a === 1 || a === 3 || b === 1 || b === 3 || l === 1 || l === 3 || r === 1 || r === 3;
  }
  function solidAt(j) { const k = kindOf[mat[j]]; return k === 1 || k === 3; }
  function touchesSolid(j, x) { return solidAt(j - W) || solidAt(j + W) || x > 0 && solidAt(j - 1) || x + 1 < W && solidAt(j + 1); }
  function threadFall(i, x, y, m, held) {
    // 위로 훑으며: 표면에 붙은 칸(닻) 수, 옆에서 끌어올 수 있는 점액이 있는 가장 높은 자리
    let k = 0, j = i - W, nA = 0, pq = -1, pd = 0;
    let root = false;
    while (k < TLIM && j >= W && mat[j] === m) {
      if (isAnchor(j, x)) { root = true; break; }   // 표면(천장·벽·바위)에 직접 붙은 칸은 끌려 내려가지 않는다(얇은 막으로 남음): 여기가 줄기의 뿌리
      else { const s0 = rnd() < 0.5 ? -1 : 1;
        for (let q = 0; q < 2; q++) { const sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue;
          const c = j + sd; if (pq < 0 && mat[c] === m && stamp[c] !== curStamp && !isAnchor(c, nx)) { pq = k + 1; pd = sd; break; } } }
      j -= W; k++;
    }
    // i 위로 k칸이 이어져 있고, j는 멈춘 곳. 표면에 붙은 칸이 많을수록 마찰로 천천히 끌려 내려간다
    if (root) {   // 천장에 매달린 덩어리: 짧으면 표면장력으로 버티고, 길게 늘어질수록(무게) 빨리 처진다
      // 덩어리 밑면의 가장자리 칸은 늘어나지 않는다: 가운데 칸만 늘어나며 옆 점액을 끌어가 덩어리 밑이 뾰족하게 모여 한 줄기가 된다
      // 처마: 같은 줄을 옆으로 따라가면 바닥에 놓인 점액(웅덩이)과 이어진다 → 웅덩이가 입구 밖으로 넘쳐 나온 부분이라 뒤에서 미는 무게로 처져 흘러나간다
      let lip = false;
      for (const sd of [-1, 1]) { for (let d = 1, c = i + sd; d <= 10 * RES && x + d * sd >= 0 && x + d * sd < W && mat[c] === m; d++, c += sd) if (solidAt(c + W)) { lip = true; break; } if (lip) break; }
      const heavy = lip || k >= 8 * RES;   // 위에 두껍게 쌓인 덩어리(천장까지 찬 웅덩이 등)는 무게로 통째로 처져 내려온다: 방울 모으기 규칙은 얇게 매달린 덩어리에만
      const mL = x > 0 && mat[i - 1] === m, mR = x + 1 < W && mat[i + 1] === m;
      const wide = mL ? x > 1 && mat[i - 2] === m : mR && x + 2 < W && mat[i + 2] === m;   // 이 줄에서 덩어리 폭이 3칸 이상(좁은 고드름은 가장자리 규칙 없이 그대로 처짐)
      if (!heavy && mL !== mR && wide) { vel[i] = 0; wake(x, y); return; }
      // 근처에 이미 더 늘어난 줄기가 있으면 그쪽이 먼저: 한 덩어리에서 여러 가닥이 빗살처럼 나오지 않고 방울 하나로 모인다
      if (!heavy) for (let d = 1, b = i + W; d <= 2 * RES; d++) {
        if (x - d >= 0 && mat[b - d] === m || x + d < W && mat[b + d] === m) { vel[i] = 0; wake(x, y); return; }
      }
      if (rnd() >= Math.max(lip ? 0.3 : 0, Math.min(1, (k - 3 * RES) / (12 * RES)))) { vel[i] = 0; wake(x, y); return; }
    } else if (held) {   // 벽에 붙은 막: 붙잡힌 정도만큼 천천히
      if (creep[i] < 1) { wake(x, y); return; } creep[i] -= 1;
    }
    if (nA > 0 && rnd() * (1 + nA * 0.08) > 1) { vel[i] = 0; wake(x, y); return; }
    const free = j >= 0 && k < TLIM && canFallInto(m, mat[j]);
    let cut = k, snap = false;
    if (!free) { if (pq > 0) cut = pq; else { cut = Math.floor(k * 0.6); snap = k > 2; } }
    swap(i, i + W, x, y, x, y + 1);
    for (let q = 1, c = i - W; q <= cut; q++, c -= W) swap(c, c + W, x, y - q, x, y - q + 1);
    if (!free && pq > 0) {   // 옆 점액이 줄기 안으로 끌려 들어옴(늘어남): 그 줄의 점액이 통째로 한 칸씩 안쪽으로 당겨져 바깥 면이 좁아진다(구멍이 남지 않음)
      const t = i - pq * W, ty = y - pq; let c = t, cx = x;
      while (true) { const nx = cx + pd; if (nx < 0 || nx >= W) break; const n = c + pd;
        if (mat[n] !== m || isAnchor(n, nx) && cx !== x) break; swap(n, c, nx, ty, cx, ty); c = n; cx = nx; if (Math.abs(cx - x) > 24 * RES) break; }
    }
    else if (snap) { const r = i - (cut + 1) * W; creep[r] = -1; wake(x, y - cut - 1); }   // 끊김: 남은 줄기 되감김 시작
    else if (free && k >= 2 && !held && nA === 0) {
      // 떨어지는 가는 막대(끊어져 나온 줄기)는 표면장력으로 동그랗게 뭉친다: 맨 위 칸이 맨 아래 칸 옆으로 옮겨가 아래가 불룩한 방울이 됨
      for (let n = 0; n < 3 && k - n >= 2; n++) {
      const t = i - (k - 1 - n) * W, ty = y - k + 1 + n;   // 끌어내린 뒤 기둥 맨 위 칸
      if (mat[t] === m && !(x > 0 && mat[t - 1] === m) && !(x + 1 < W && mat[t + 1] === m)) {
        const s0 = rnd() < 0.5 ? -1 : 1; let done = false;
        for (let r = 0, b = i + W; r < k - n - 1 && !done && r < 4 * RES; r++, b -= W)   // 아래 줄부터 빈 옆자리를 찾아 방울을 키운다
          for (let q = 0; q < 2; q++) { const sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue;
            if (mat[b + sd] === AIR && (r === 0 || mat[b + sd + W] === m)) { const sh = shade[t], tc = conc[t]; setCell(x, ty, AIR); setCell(nx, y + 1 - r, m, tc); shade[b + sd] = sh; done = true; break; } }
        if (!done) break;
      } else break;
      }
    }
    vel[i + W] = 0;
  }
  // 끊어진 줄기의 남은 부분이 탄성으로 되감긴다: 맨 아래 칸이 사라지고 그만큼이 줄기 뿌리 옆에 붙는다(한 단계에 두 칸)
  function recoil(i, x, y, m) {
    let b = i, by = y;
    for (let n = 0; n < 2; n++) {
      if (by < 1 || mat[b - W] !== m || !(by + 1 < H && canFallInto(m, mat[b + W]))) { creep[b] = 0; return; }
      let t = b - W, ty = by - 1; while (ty > 0 && mat[t - W] === m && !isAnchor(t, x)) { t -= W; ty--; }
      // 뿌리(t) 옆이나 그 아래 대각 빈칸에 붙인다
      let dst = -1, dx = 0, dy = 0; const s0 = rnd() < 0.5 ? -1 : 1;
      for (let q = 0; q < 4 && dst < 0; q++) { const sd = q & 1 ? -s0 : s0, oy = q < 2 ? 0 : 1, nx = x + sd, ny = ty + oy;
        if (nx < 0 || nx >= W || ny >= by) continue; const c = ny * W + nx; if (mat[c] === AIR) { dst = c; dx = nx; dy = ny; } }
      if (dst < 0) { creep[b] = 0; return; }
      const sh = shade[b], bc = conc[b]; setCell(x, by, AIR); setCell(dx, dy, m, bc); shade[dst] = sh;
      b -= W; by--; creep[b] = -1; stamp[b] = curStamp;
    }
    wake(x, by);
  }
  // ── 점액(끈적한 액체): 단순한 규칙 몇 개로만 움직인다 ──
  //  ① 표면에 닿은 칸은 그 표면의 마찰만큼 붙잡혀 확률로 천천히 미끄러진다(접착). 표면에서 떨어지게 되면 표면 쪽 대각선으로 붙어 간다
  //  ② 위로 같은 점액이 이어져 있으면 줄기째 끌어내린다(threadFall: 끊기지 않는 줄기·늘어나다 끊기는 방울)
  //  ③ 받쳐져 있으면 아래 → 대각선 → 옆 순서로, 점성만큼 낮은 확률로 움직인다. 받쳐지지 않은(매달린) 덩어리는 옆으로 퍼지지 않는다
  //  ④ 표면에 닿지 않은 칸은 옆에 표면에 닿는 빈칸이 있으면 그리로 붙는다(적심)
  const S_DIAG = 0.5, S_SIDE = 0.25, S_LEVEL = 0.2;
  function gripAround(i, x) {
    let gmax = 0;
    for (let q = 0; q < 4; q++) { const j = q === 0 ? i - W : q === 1 ? i + W : q === 2 ? (x > 0 ? i - 1 : -1) : (x + 1 < W ? i + 1 : -1);
      if (j < 0 || j >= W * H) continue; const t = mat[j], k = kindOf[t]; if ((k === 1 || k === 3) && gripOf[t] > gmax) gmax = gripOf[t]; }
    return gmax;
  }
  function supportedBelow(i, m) {   // 아래로 같은 점액을 따라가 결국 무언가에 받쳐지는가(매달린 덩어리가 아닌가)
    let j = i + W, k = 0; while (k < 64 && j < W * H && mat[j] === m) { j += W; k++; }
    return k >= 64 || j >= W * H || kindOf[mat[j]] !== 0 && kindOf[mat[j]] !== 4;
  }
  let gM = 0, gUp = -1;   // gasInto가 쓰는 현재 기체·방향(칸마다 함수를 새로 만들지 않게)
  function gasInto(nx, ny) { if (nx < 0 || ny < 0 || nx >= W || ny >= H) return false; const d = mat[ny * W + nx], kd = kindOf[d], m = gM, up = gUp;
    if (d === AIR) return true; if (kd === 0) return rnd() < 0.26 && (up < 0 ? densOf[d] > densOf[m] : densOf[d] < densOf[m]); if (kd === 2 && up < 0) return rnd() < 0.15; return false; }
  function slimeStep(i, x, y, m) {
    if (creep[i] < 0) { recoil(i, x, y, m); return; }
    const grip = gripAround(i, x), st = stickOf[m];
    // ④ 적심
    if (grip === 0 && rnd() < 0.15) {
      const s0 = rnd() < 0.5 ? -1 : 1;
      for (let q = 0; q < 5; q++) {
        const sd = q === 0 ? 0 : (q & 1 ? s0 : -s0), dy = q < 3 ? 1 : 0, nx = x + sd, ny = y + dy;
        if (nx < 0 || nx >= W || ny >= H) continue; const c = ny * W + nx;
        if (kindOf[mat[c]] === 0 && touchesSolid(c, nx)) { swap(i, c, x, y, nx, ny); vel[c] = 0; return; }
      }
    }
    if (y + 1 < H && canFallInto(m, mat[i + W])) {
      if (grip > 0) {   // ① 접착: 마찰만큼 붙잡혀 가끔만 미끄러짐
        if (rnd() >= 0.25 * (1 - st * grip) + 0.01) { wake(x, y); return; }
        if (y + 2 < H && !touchesSolid(i + W, x)) {   // 곧장 내려가면 표면에서 떨어짐 → 표면 쪽 대각선으로
          const sL = x > 0 && solidAt(i - 1), sR = x + 1 < W && solidAt(i + 1), s0 = sL && !sR ? -1 : sR && !sL ? 1 : (rnd() < 0.5 ? -1 : 1);
          for (let q = 0; q < 2; q++) { const sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue; const d = i + W + sd;
            if (kindOf[mat[d]] === 0 && touchesSolid(d, nx)) { swap(i, d, x, y, nx, y + 1); return; } }
        }
      }
      if (y > 0 && mat[i - W] === m) { threadFall(i, x, y, m, false); return; }   // ② 줄기째
      swap(i, i + W, x, y, x, y + 1); vel[i + W] = 0; return;
    }
    // ③ 받쳐진 칸만 옆으로 퍼진다
    if (y + 1 >= H) return;
    const sup = supportedBelow(i, m), s0 = rnd() < 0.5 ? -1 : 1; let could = false;
    if (!sup && !(y > 0 && kindOf[mat[i - W]] === 0)) { wake(x, y); return; }   // 매달린 덩어리 속·천장 막은 그대로(겉면 칸만 처짐)
    // 대각선 아래로 처짐: 받쳐진 칸은 점성만큼, 매달린 덩어리 위의 칸은 더 천천히(바깥으로 볼록하게 처지며 흘러내림, 수직 유리벽이 안 생김)
    for (let q = 0; q < 2; q++) { const sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue;
      const d = i + W + sd; if (kindOf[mat[d]] === 0 && kindOf[mat[i + sd]] === 0) { could = true; if (rnd() < (sup ? S_DIAG : S_DIAG * 0.3)) { swap(i, d, x, y, nx, y + 1); return; } } }
    if (!sup) { wake(x, y); return; }   // 매달린 덩어리 위의 칸은 옆으로 퍼지지 않는다
    for (let q = 0; q < 2; q++) { const sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue;
      if (kindOf[mat[i + sd]] === 0) { could = true; if (rnd() < S_SIDE) { swap(i, i + sd, x, y, nx, y); return; } } }
    if (rnd() < S_LEVEL) {   // 웅덩이 수면 고르기: 같은 줄의 점액을 따라 가까운 빈칸으로(좁게, 천천히)
      const D = spreadOf[m] + 3;
      for (let q = 0; q < 2; q++) { const sd = q ? -s0 : s0; let nx = x + sd, k = 1;
        while (k <= D && nx >= 0 && nx < W && mat[y * W + nx] === m) { nx += sd; k++; }
        if (k > 1 && k <= D && nx >= 0 && nx < W && kindOf[mat[y * W + nx]] === 0) { could = true;
          const j = y * W + nx; if (y + 1 < H && kindOf[mat[j + W]] !== 0) { swap(i, j, x, y, nx, y); return; } } }
    }
    if (could) wake(x, y);
    else if (dir[i] < 4) { dir[i]++; wake(x, y); }
  }
  const LIQ_VMAX = 3;
  // ── 다른 액체 규칙(참고한 액체 갱신 함수를 그대로 따름). ALT_LIQ가 켜져 있으면 끈적하지 않은 액체는 이것만 쓴다 ──
  //  1) 아래가 들어갈 수 있으면 한 칸 내려가고 낙하 속도 += 중력×0.25. (속도-1)이 0보다 큰 동안 2씩 빼며 한 칸씩 더 내려감.
  //     더 내려갈 때마다 50%로 옆 방향을 다시 정함: 옆 속도 |h|<1이면 1/8 왼쪽·1/8 오른쪽·나머지 곧장, 아니면 h 쪽. 막히면 속도 0.
  //  2) 떨어지던 칸(낙하 속도 ≥ 중력×0.25)이 아직 갱신 안 된, 떨어지는 액체에 막히면 튀는 입자가 됨.
  //  3) 아래가 막혀 있고 그 아래가 액체가 아니거나 멈춰 있으면: 한쪽만 들어갈 수 있을 때 그쪽으로 옆 속도 += 흐름(0.9),
  //     1을 넘으면 한 칸 가고 ×감쇠(0.8).
  //  4) |옆 속도| ≥ 1이면 막힐 때까지 그쪽으로 한 칸씩 가며 매번 ×감쇠.
  //  5) 안 떨어졌고 옆으로도 안 갔으면 대각선 아래(무작위 쪽 먼저)로, 옆 속도 = ±1.
  //  6) 못 움직이면 몇 단계 더 깨어 있다가 잠듦. 수압(연통관) 계산은 이 규칙에 없다.
  let ALT_LIQ = false;   // 기본은 우리 방식(사용자: 우리 방식이 더 자연스러움). 실험장에서 비교용으로 켤 수 있음
  // ── 다른 기체·불꽃 규칙(다른 기체·불꽃 갱신 함수를 읽고 그대로 따름). ALT_GAS가 켜져 있으면 이것만 쓴다 ──
  //  기체: 단계마다 약 절반(51/101)만 움직인다. ① 위로 갈 수 있으면 위로 ② 아니면 가던 옆 방향, 막히면 반대쪽(방향을 뒤집음)
  //   ③ 그것도 막히면 90% 확률로 아래가 빈 칸일 때 아래로. 다른 기체와는 내가 더 가벼울 때 26% 확률로 자리를 바꿈. 같은 기체·액체·가루·벽은 못 지나감.
  //   100번 연속 못 움직이면 잠듦.
  //  불꽃: 35% 확률로 위가 비었으면 위로 올라감. 위가 막혔으면 65% 확률로 옆(무작위 쪽 먼저)의 빈 칸으로. 단계마다 1/16 확률로 꺼짐(평균 16단계).
  let ALT_GAS = false;
  let ALT_FIRE = true, RAY_EXPL = true, BOLTS = true;   // v39 방식: 불 세기·산소, 광선식 폭발 구멍, 가지 치는 전기·금
  let HALF_GAS = true, MERGE_GAS = true;   // 흐름 기체를 두 단계에 한 번 계산(최적화)
  function gFree(xx, yy) { return xx >= 0 && yy >= 0 && xx < W && yy < H && mat[yy * W + xx] === AIR; }
  function gasCan(m, j) { const d = mat[j]; if (d === AIR) return true; if (kindOf[d] !== 0 || d === m) return false; return rnd() < 0.26 && densOf[m] < densOf[d]; }
  function altGas(i, x, y, m) {
    if (rnd() * 101 >= 51) { wake(x, y); return; }
    if (y > 0 && gasCan(m, i - W)) { swap(i, i - W, x, y, x, y - 1); fallN[i - W] = 0; return; }
    let d = dir[i] === 1 ? 1 : dir[i] === 255 ? -1 : (rnd() < 0.5 ? 1 : -1);
    for (let t = 0; t < 2; t++, d = -d) { const nx = x + d; if (nx < 0 || nx >= W) continue; const j = i + d; if (gasCan(m, j)) { swap(i, j, x, y, nx, y); dir[j] = d > 0 ? 1 : 255; fallN[j] = 0; return; } }
    if (y + 1 < H && rnd() < 0.9 && mat[i + W] === AIR) { swap(i, i + W, x, y, x, y + 1); fallN[i + W] = 0; return; }
    if (fallN[i] < 100) { fallN[i]++; wake(x, y); }
  }
  function altFire(i, x, y, m) {
    let ci = i, cx = x, cy = y;
    if (rnd() < 0.35) {
      if (cy > 0 && mat[ci - W] === AIR) { swap(ci, ci - W, cx, cy, cx, cy - 1); ci -= W; cy--; }
      else if (rnd() >= 0.35) { const s0 = rnd() < 0.5 ? -1 : 1; for (const s of [s0, -s0]) { const nx = cx + s; if (nx >= 0 && nx < W && mat[ci + s] === AIR) { swap(ci, ci + s, cx, cy, nx, cy); ci += s; cx = nx; break; } } }
    }
    if (rnd() < 1 / 16) setCell(cx, cy, rnd() < ST.endRate * smokeK ? SOOT : AIR);
  }

  function altLiquid(i, x, y, m) {
    const g = 0.25 * gravOf[m], fl = flowSpdOf[m], dmp = dampOf[m];
    let ci = i, cx = x, cy = y, fell = false, moved = false, v = vel[i], h = hv[i];
    const fast = g <= v;
    if (cy + 1 < H && canFallInto(m, mat[ci + W])) {
      if (cy > 0) wake(cx, cy - 1);
      swap(ci, ci + W, cx, cy, cx, cy + 1); ci += W; cy++; fell = true;
      v += g; let dx = 0;
      const sideL = x > 0 && (kindOf[mat[i - 1]] === 2 || stamp[i - 1] === curStamp), sideR = x + 1 < W && (kindOf[mat[i + 1]] === 2 || stamp[i + 1] === curStamp);
      for (let f = v - 1; f > 0; f -= 2) {
        // 다른 규칙은 1/8씩 좌우로 흩어지지만, 그러면 물줄기가 알갱이처럼 흩어져 보여서(사용자 의견) 줄기 안쪽은 곧장, 가장자리만 1/64로 흩어지게 한다
        if (rnd() < 0.5) { if (h > -1 && h < 1) { const r = (rnd() * 64) | 0; dx = sideL && sideR ? 0 : r === 1 ? -1 : r === 2 ? 1 : 0; } else dx = h >= 0 ? 1 : -1; }
        const nx = cx + dx; if (cy + 1 >= H || nx < 0 || nx >= W) break;
        const j = (cy + 1) * W + nx;
        if (!canFallInto(m, mat[j])) { if (mat[j] !== AIR) { if (tryParticle(fast, j, ci, cx, cy, v, m)) return; v = 0; } break; }
        swap(ci, j, cx, cy, nx, cy + 1); ci = j; cx = nx; cy++;
      }
      if (fallN[ci] < 250) fallN[ci]++;
    } else if (cy + 1 < H) {
      // 우리만의 규칙(희석): 물에 녹는 액체끼리 떨어지며 부딪히면 떨어진 기세만큼 아래 액체 속으로 파고들어 섞인다
      if (fast && MIXG[m] && MIXG[mat[i + W]] && mat[i + W] !== m) {
        const D = Math.max(2, Math.min(12 * RES, Math.ceil(v * 4))), dd = 1 + ((rnd() * D) | 0); let j = i + W, ny = y + 1;
        for (let d = 1; d < dd && ny + 1 < H && MIXG[mat[j + W]]; d++) { j += W; ny++; }
        if (MIXG[mat[j]] && mat[j] !== m) { swap(i, j, x, y, x, ny); vel[j] = 0; hv[j] = 0; dir[j] = 0; wake(x, y); return; }
      }
      if (tryParticle(fast, i + W, ci, cx, cy, v, m)) return;
      v = 0; fallN[i] = 0;
    }
    if (cy + 1 < H && !canFallInto(m, mat[ci + W])) {
      const b = ci + W;
      if (kindOf[mat[b]] !== 2 || vel[b] <= 0) {
        const L = cx > 0 && canFallInto(m, mat[ci - 1]), Rr = cx + 1 < W && canFallInto(m, mat[ci + 1]);
        if (Rr && !L) { if (cx > 0) wake(cx - 1, cy); h += fl; if (h >= 1) { swap(ci, ci + 1, cx, cy, cx + 1, cy); ci++; cx++; moved = true; h *= dmp; } }
        else if (L && !Rr) { if (cx + 1 < W) wake(cx + 1, cy); h -= fl; if (h <= -1) { swap(ci, ci - 1, cx, cy, cx - 1, cy); ci--; cx--; moved = true; h *= dmp; } }
      }
    }
    if (h >= 1 || h <= -1) {
      const s = h > 0 ? 1 : -1;
      while ((h >= 1 || h <= -1) && cx + s >= 0 && cx + s < W && canFallInto(m, mat[ci + s])) { swap(ci, ci + s, cx, cy, cx + s, cy); ci += s; cx += s; moved = true; h *= dmp; }
    } else if (!fell && !moved && cy + 1 < H && !canFallInto(m, mat[ci + W])) {
      const s0 = rnd() < 0.5 ? -1 : 1;
      for (const s of [s0, -s0]) {
        const nx = cx + s; if (nx < 0 || nx >= W) continue;
        if (canFallInto(m, mat[ci + W + s])) { if (cy > 0) wake(cx - s, cy - 1); swap(ci, ci + W + s, cx, cy, nx, cy + 1); ci += W + s; cx = nx; cy++; h = s; fell = true; break; }
      }
    }
    // ── 여기부터 우리 규칙(수압): 다른 규칙으로 못 움직인 칸만 ──
    const wasFalling = fast;
    // 수면 고르기(압력 흉내): 못 움직인 칸은 같은 액체로 이어진 같은 줄을 따라 옆으로 훑어 가다 처음 만나는 빈 칸으로 옮겨 간다.
    //  물 더미 안쪽 칸이 옆 가장자리로 빠져나가고 생긴 빈자리를 위 칸이 채우므로, 더미가 모래처럼 남지 않고 바로 퍼져 수평을 찾는다.
    //  평평하게 고인 물은 줄 끝이 벽이라 빈 칸을 못 찾아 움직이지 않는다
    if (!fell && !moved && !wasFalling && cy + 1 < H && !canFallInto(m, mat[ci + W]) && (kindOf[mat[ci + W]] !== 2 || vel[ci + W] <= 0)) {   // 받쳐진(아래가 멈춘) 칸만: 공중에서 떨어지는 덩어리는 옆으로 퍼지지 않음
      const D = spreadOf[m], s0 = h > 0 ? 1 : h < 0 ? -1 : (rnd() < 0.5 ? -1 : 1);
      for (let si = 0; si < 2; si++) {
        const s = si === 0 ? s0 : -s0, mk = cy * 2 + (s > 0 ? 1 : 0);
        if (lvF[mk] === frame && lvV[mk] === rowVer[cy] && lvM[mk] === m && cx >= lvLo[mk] && cx <= lvHi[mk]) continue;   // 이미 막힘으로 확인된 구간
        let k = 1, nx = cx + s, blocked = false;
        for (; k <= D && nx >= 0 && nx < W; k++, nx += s) {
          const t = mat[cy * W + nx];
          if (t === m) { if (cy + 1 < H && kindOf[mat[(cy + 1) * W + nx]] === 0) { k = D + 1; break; } continue; }   // 허공에 뜬(아래가 빈) 같은 액체 너머로는 밀어내지 않음(허공에 가로줄이 뻗지 않게)
          if (kindOf[t] === 0 || kindOf[t] === 4) break;
          blocked = true; k = D + 1; break;
        }
        if (blocked || (k <= D && (nx < 0 || nx >= W))) {   // 벽·다른 물질·맵 끝에서 막힘: 그 사이 칸들도 같은 결과
          lvF[mk] = frame; lvV[mk] = rowVer[cy]; lvM[mk] = m;
          if (s > 0) { lvLo[mk] = cx; lvHi[mk] = nx - 1; } else { lvLo[mk] = nx + 1; lvHi[mk] = cx; }
          continue;
        }
        if (k <= D && nx >= 0 && nx < W && sideOK(m, nx, cy) && (k > 1 || cohOK(m, cy * W + nx, nx, cy, ci)) && (stickOf[m] > 0 || (cy > 0 && mat[ci - W] === m) || downhill(m, nx - s, cy, s))) {   // 겉면 칸(위에 누르는 물 없음)은 내리막일 때만   // 바로 옆 빈 칸으로 나갈 때만 응집력 검사(줄을 따라 밀려 나온 건 수압)
          // 수압: 떠나는 자리 위에 쌓인 같은 액체 높이만큼 밀려 나간다. 깊은 곳에서 밀려 나온 물일수록 가장자리에서 세게 튄다
          let depth = 0; for (let yy = cy - 1; yy >= 0 && depth < 60 * RES && mat[yy * W + cx] === m; yy--) depth++;
          const push = Math.min(5, depth / RES * 0.12) * Math.min(1, fl / 0.9);   // 끈적한 액체는 수압으로 덜 밀려남
          const j = cy * W + nx; swap(ci, j, cx, cy, nx, cy); ci = j; cx = nx; moved = true;
          h = s * Math.max(fl, push);
          // 밀려 나온 자리 아래가 비어 있고 수압이 세면 칸이 아니라 튀는 물방울이 되어 날아감
          if (push > 1.5 && cy + 1 < H && kindOf[mat[ci + W]] === 0 && particles.length < 6000 * RES * RES && rnd() < 0.5) {
            particles.push({ x: cx + 0.5, y: cy + 0.5, vx: s * push * (0.6 + rnd() * 0.5), vy: -push * rnd() * 0.4, m, burn: burn[ci], c: conc[ci] }); setCell(cx, cy, AIR); return;
          }
          break;
        }
      }
    }
    vel[ci] = fell ? v : 0; hv[ci] = h;
    if (fell || moved) { dir[ci] = 0; return; }
    // 압력 전달(연통관): 멈춘 겉면 칸은 이어진 같은 액체를 따라가 더 낮은 겉면(2칸 이상 아래)의 빈자리를 찾으면 그리로 옮겨 간다.
    //  아래 통로로 이어진 두 웅덩이가 높이를 맞춤. 한 단계에 몇 번만(비용 제한), 찾으면 계속 깨어 있음
    if (!stickOf[m] && cy > 0 && pTop(mat[ci - W], m) && cy + 1 < H && mat[ci + W] === m && pBudget > 0 && rnd() < 0.25) {
      if (pMark && pMark[ci] > pStep0) {} else { pBudget--; pLast = -1; if (pressLevel(ci, m)) { if (pLast >= 0 && pAgain.length < 8) pAgain.push([pLast, pDeep]); wake(cx, cy); return; } }
    }
    if (dir[ci] < 5) { dir[ci]++; wake(cx, cy); }
  }
  function liquidStep(i, x, y, m) {
    if (stickOf[m] > 0) { slimeStep(i, x, y, m); return; }
    if (ALT_LIQ) { altLiquid(i, x, y, m); return; }
    // 가루 틈에 갇힌 물(위·아래가 가루이고 옆에 같은 액체가 둘 다 있지는 않음): 가루를 따라 위로 훑어
    //  물(호수)이 먼저 나오면 물에 잠긴 더미 → 위 가루와 자리를 바꿔 떠오른다(모래는 바닥에 차곡차곡 가라앉고 물은 위로)
    //  빈 칸이 먼저 나오면 물 밖 마른 더미 → 아래 가루 틈으로 스며 내려간다(수면보다 높은 더미 속에 물이 남지 않게)
    if (y > 0 && y + 2 < H && (kindOf[mat[i - W]] === 1 || kindOf[mat[i + W]] === 1) && mat[i - W] !== m && mat[i + W] !== m && !((x > 0 && mat[i - 1] === m) && (x + 1 < W && mat[i + 1] === m)) && rnd() < 0.5) {
      let up = 0; for (let yy = y - 1, d = 0; yy >= 0 && d < 60 * RES; yy--, d++) { const t = mat[yy * W + x]; const kt = kindOf[t]; if (kt === 1) continue; up = kt === 2 ? 1 : (kt === 0 || kt === 4) ? -1 : 0; break; }
      up = underSurface(i) ? 1 : -1;   // 위로 훑은 결과 대신 '이 줄이 수면 아래인가'로 정한다: 수면 아래면 위 가루와 자리를 바꿔 떠오르고(가루는 가라앉음), 수면 위 더미 속이면 스며 내려감
      if (up > 0 && kindOf[mat[i - W]] === 1 && densOf[mat[i - W]] > densOf[m]) { swap(i, i - W, x, y, x, y - 1); return; }
      if (up < 0 && kindOf[mat[i + W]] === 1) {
        const s0 = rnd() < 0.5 ? -1 : 1;
        for (let q = 0; q < 3; q++) { const sd = q === 0 ? 0 : q === 1 ? s0 : -s0, nx = x + sd; if (nx < 0 || nx >= W) continue; const d = i + W + sd, p = mat[d];
          if (kindOf[p] !== 1 || densOf[p] <= densOf[m]) continue;
          swap(i, d, x, y, nx, y + 1); vel[d] = 0; hv[d] = 0; return; }
      }
      wake(x, y);
    }
    const g = 0.25 * gravOf[m], fl = flowSpdOf[m], dmp = dampOf[m];
    let ci = i, cx = x, cy = y, fell = false, moved = false, v = vel[i];
    // 접착력(마찰): 단단한 것이든 가루든 표면에 닿아 있으면 그 표면의 마찰만큼 들러붙어, 속도가 쌓이지 않고 확률로 한 칸씩만 미끄러진다.
    //  벽·천장·바닥·바위·모래·강체(통·상자) 모두 같은 규칙. 미끄러운 표면(얼음·유리·강철)은 덜 붙는다.
    // 응집력: 표면에 직접 닿지 않아도, 표면에 붙은 같은 액체와 이어져 있으면 붙잡힌다. life[i]에 '표면에서 몇 겹째인지'를 적어 둔다
    //  (1 = 표면에 닿음, 0 = 이어진 곳 없음). 겹이 멀수록 약하게 붙잡혀 두꺼운 막·늘어지는 방울이 된다. 표면과 끊긴 덩어리는 그냥 떨어짐
    if (creep[i] < 0) { recoil(i, x, y, m); return; }
    // 적심: 표면에 닿지 않은 점액 칸 옆(또는 아래 대각)에 표면에 닿는 빈칸이 있으면 그리로 붙어 간다.
    //  점액이 둥근 바위 아랫면이나 처마 밑으로 표면을 따라 감싸 들어가고, 표면에서 떨어진 채 수직으로 쌓인 벽이 생기지 않는다
    if (stickOf[m] > 0 && rnd() < 0.3 && !touchesSolid(i, x)) {
      const s0 = rnd() < 0.5 ? -1 : 1;
      for (let q = 0; q < 5; q++) {
        const sd = q === 0 ? 0 : (q & 1 ? s0 : -s0), dy = q < 3 ? 1 : 0, nx = x + sd, ny = y + dy;
        if (nx < 0 || nx >= W || ny >= H) continue; const c = ny * W + nx;
        if (canFallInto(m, mat[c]) && touchesSolid(c, nx)) { swap(i, c, x, y, nx, ny); vel[c] = 0; hv[c] = 0; return; }
      }
    }
    let stickHold = 0;
    if (stickOf[m] > 0 && y + 1 < H && canFallInto(m, mat[i + W])) {   // 아래가 비어 떨어질 수 있을 때만 붙잡힘을 따진다
      const r = cohesion(i, x, y, m);
      stickHold = r;
      creep[i] = stickHold > 0 ? Math.min(1.5, creep[i] + (1 - stickHold) * CREEP_K) : 0;
    }
    const wasFalling = v >= g;
    if (y + 1 < H && canFallInto(m, mat[i + W])) {
      if (stickHold > 0) {
        vel[i] = 0;
        // 표면을 따라 흐름: 표면에 붙은 칸이 곧장 내려가면 표면에서 떨어지게 될 때(공·바위 아랫면이 안쪽으로 휘어 들어감)
        //  표면 쪽 대각선 아래가 비어 있고 그 자리도 표면에 닿아 있으면 그리로 미끄러진다: 꿀이 둥근 바닥을 감싸고 돌아 맨 아래에서 떨어짐
        if (y + 2 < H && touchesSolid(i, x) && !touchesSolid(i + W, x)) {
          const sL = x > 0 && solidAt(i - 1), sR = x + 1 < W && solidAt(i + 1), s0 = sL && !sR ? -1 : sR && !sL ? 1 : (rnd() < 0.5 ? -1 : 1);
          for (let q = 0; q < 2; q++) { const sd = q ? -s0 : s0, nx = x + sd; if (nx < 0 || nx >= W) continue; const d = i + W + sd;
            if (canFallInto(m, mat[d]) && touchesSolid(d, nx)) {
              if (creep[i] < 1) { wake(x, y); return; } creep[i] -= 1;
              swap(i, d, x, y, nx, y + 1); vel[d] = 0; return; } }
        }
        if (y > 0 && mat[i - W] === m) { threadFall(i, x, y, m, true); return; }   // 위로 이어진 점액을 함께 끌고(늘어나거나 끊어짐) 내려간다
        if (creep[i] < 1) { wake(x, y); return; }
        creep[i] -= 1;
        // 한 칸만 내려가고 낙하 속도는 쌓지 않는다. 바로 위로 이어진 같은 점액 기둥도 함께 한 칸 끌어내려 막이 층층이 끊기지 않게 한다
        // 바깥 면(한쪽이 빈 칸)은 가끔 그쪽 대각선 아래로 처진다: 흘러내리는 막이 칼로 자른 듯한 수직면이 되지 않고 볼록하게 처짐
        const Lo = x > 0 && canFallInto(m, mat[i - 1]), Ro = x + 1 < W && canFallInto(m, mat[i + 1]);
        if (Lo !== Ro && rnd() < SAG) { const sd = Lo ? -1 : 1, d = i + W + sd; if (canFallInto(m, mat[d])) { swap(i, d, x, y, x + sd, y + 1); vel[d] = 0; return; } }
        swap(i, i + W, x, y, x, y + 1); vel[i + W] = 0;
        return;
      }
      if (stickOf[m] > 0 && y > 0 && mat[i - W] === m) { threadFall(i, x, y, m); return; }
      if (stickOf[m] > 0) {
        // 끈적한 액체의 줄기(꿀처럼): 위에 같은 액체가 이어져 있으면 줄기 전체가 같은 빠르기로 내려가도록 한 단계 한 칸까지만(끊어져 방울로 흩어지지 않음).
        //  한쪽에만 같은 액체가 붙어 있는 가장자리 칸은 그쪽 아래로 모여들어 줄기가 가늘게 모인다(표면장력)
        if (v > 1 - g) v = 1 - g;   // 끈적한 액체는 한 단계 한 칸까지만 떨어져, 줄기·방울·옆에 붙은 칸이 같은 빠르기로 함께 움직인다   // 위 칸보다 빨리 내려가 줄기가 끊기지 않게(위 칸이 같이 떨어지는 중이면 함께 빨라짐)
        const Ls = x > 0 && mat[i - 1] === m, Rs = x + 1 < W && mat[i + 1] === m;
        if (Ls !== Rs && rnd() < NECK) {
          const sd = Ls ? -1 : 1, t = i + W + sd;
          if (canFallInto(m, mat[t])) { if (y > 0) wake(x, y - 1); swap(i, t, x, y, x + sd, y + 1); vel[t] = Math.min(1 - g, v + g); hv[t] = 0; dir[t] = 0; return; }
        }
      }
      if (y > 0) wake(x, y - 1);
      // 떨어지는 외톨이 방울은 옆(3칸 안)의 같은 액체 쪽 대각선으로 떨어져 줄기에 합쳐진다(물줄기가 알알이 흩어지지 않게)
      if (!stickOf[m] && rnd() < cohOf[m] * 2 && !(x > 0 && mat[i - 1] === m) && !(x + 1 < W && mat[i + 1] === m) && y + 1 < H) {
        const s0 = rnd() < 0.5 ? -1 : 1; let pull = 0;
        for (let d = 1; d <= 3 && !pull; d++) for (let t = 0; t < 2; t++) { const sd = t ? -s0 : s0, xx = x + sd * d; if (xx < 0 || xx >= W) continue; if (mat[y * W + xx] === m || mat[(y + 1) * W + xx] === m) { pull = sd; break; } }
        if (pull && x + pull >= 0 && x + pull < W && canFallInto(m, mat[i + W + pull])) { swap(ci, ci + W + pull, cx, cy, cx + pull, cy + 1); ci += W + pull; cx += pull; cy++; fell = true; }
      }
      if (!fell) { swap(ci, ci + W, cx, cy, cx, cy + 1); ci += W; cy++; fell = true; }
      v += g; if (v > LIQ_VMAX) v = LIQ_VMAX; let dx = 0;   // 끝 속도: 줄기가 끝없이 빨라지며 가늘게 늘어나 알알이 끊기지 않게
      // 덩어리 안쪽인지: 처음 자리 양옆이 같은 액체였는가(이번 프레임에 먼저 내려간 이웃도 액체로 침)
      const sideL = x > 0 && (kindOf[mat[i - 1]] === 2 || stamp[i - 1] === curStamp), sideR = x + 1 < W && (kindOf[mat[i + 1]] === 2 || stamp[i + 1] === curStamp);
      for (let extra = v - 1; extra > 0; extra -= 2) {
        if (rnd() < 0.5) { const h = hv[ci];
          if (h > -1 && h < 1) {
            // 덩어리 안쪽(양옆이 같은 액체)은 흩어지지 않고 곧장, 가장자리만 가끔 옆으로 비켜 떨어져 나간다
            const inside = sideL && sideR || stickOf[m] > 0;   // 끈적한 액체는 흩어지지 않고 곧게 떨어짐
            const r = (rnd() * 64) | 0; dx = inside ? 0 : r === 1 ? -1 : r === 2 ? 1 : 0;   // 가장자리 칸이 옆으로 비켜 흩어지는 일을 절반으로(응집력)
          } else dx = h > 0 ? 1 : -1; }
        const nx = cx + dx; if (cy + 1 >= H || nx < 0 || nx >= W) break;
        const j = (cy + 1) * W + nx;
        if (!canFallInto(m, mat[j])) { if (mat[j] !== AIR) { if (tryParticle(wasFalling, j, ci, cx, cy, v, m)) return; v = 0; } break; }
        swap(ci, j, cx, cy, nx, cy + 1); ci = j; cx = nx; cy++;
      }
      { const a = viscOf[m]; if (a > 0) {   // 점도: 옆에서 함께 떨어지는 같은 액체와 낙하 속도를 나눔 → 줄기가 한 덩어리로 떨어짐
        let sv = 0, n = 0; if (cx > 0 && mat[ci - 1] === m) { sv += vel[ci - 1]; n++; } if (cx + 1 < W && mat[ci + 1] === m) { sv += vel[ci + 1]; n++; }
        if (n) v = v * (1 - a) + (sv / n) * a; } }
      vel[ci] = v; dir[ci] = 0; if (fallN[ci] < 250) fallN[ci]++;
    } else if (y + 1 < H) {
      // 휘저어 섞임: 물에 녹는 액체끼리(물·피·독·산과 그 묽은 것) 떨어지며 부딪히면, 떨어진 기세만큼 아래 액체 속으로 파고들어 자리를 바꾼다
      //  (맞닿은 경계 한 줄에서만 조금씩 섞이는 게 아니라, 부은 물이 산·피 속으로 섞여 들어가 묽어짐)
      if (wasFalling && MIXG[m] && MIXG[mat[i + W]] && mat[i + W] !== m) {
        const D = Math.max(2, Math.min(12 * RES, Math.ceil(v * 4))), dd = 1 + ((rnd() * D) | 0); let j = i + W, ny = y + 1;
        for (let d = 1; d < dd && ny + 1 < H && MIXG[mat[j + W]]; d++) { j += W; ny++; }
        const sx = x + (rnd() < 0.5 ? -1 : 1) * ((rnd() * 2) | 0); if (sx >= 0 && sx < W && MIXG[mat[ny * W + sx]]) { j = ny * W + sx; }
        if (MIXG[mat[j]] && mat[j] !== m) { swap(i, j, x, y, j % W, ny); vel[j] = 0; hv[j] = 0; dir[j] = 0; wake(x, y); return; }
      }
      if (tryParticle(wasFalling, i + W, ci, cx, cy, v, m)) return;
      // 떨어지던 기세로 액체 위에 내려앉으면 그 기세가 옆으로 번진다(기둥 위에 쌓이지 않고 바로 흘러내림)
      if (fallN[i] > 3 && kindOf[mat[i + W]] === 2 && hv[i] > -1 && hv[i] < 1) {
        const lo = x > 0 && canFallInto(m, mat[i - 1]), ro = x + 1 < W && canFallInto(m, mat[i + 1]);
        const sd = lo && !ro ? -1 : ro && !lo ? 1 : (rnd() < 0.5 ? -1 : 1);
        hv[i] = sd * Math.min(4, 1.5 + fallN[i] * 0.1) * Math.min(1, fl / 0.9);   // 끈적할수록 덜 번짐
      }
      fallN[i] = 0;
      v = 0; vel[i] = 0;
    }
    // 끈적한 액체가 벽에 매달려 흘러내리는 같은 액체 위에 얹혀 있으면(아래로 따라가 보니 결국 빈 공간) 받쳐진 게 아니다:
    //  옆으로 흐르거나 대각선으로 미끄러지지 않고 매달린 덩어리와 함께 있는다(벽에서 떨어져 나가지 않게)
    if (HANG && stickOf[m] > 0 && !fell && cy + 1 < H && mat[ci + W] === m) {
      let j = ci + W, k = 0; while (k < 64 && j < W * H && mat[j] === m) { j += W; k++; }
      if (j < W * H && k < 64 && canFallInto(m, mat[j])) {
        hv[ci] = 0; vel[ci] = vel[ci + W]; wake(cx, cy);
        // 바깥쪽 가장자리 칸은 중력에 처져 대각선 아래로 조금씩 흘러내린다(매달린 면이 유리벽에 막힌 듯 수직으로 서지 않고 둥글게 처짐)
        // 겉면 칸(위가 비어 있음)만: 모서리는 가끔, 홀로 솟은 끝(양옆도 빔)은 바로 옆 아래로 무너져 내린다(바늘처럼 서 있지 않음)
        const upOpen = cy > 0 && canFallInto(m, mat[ci - W]);
        const tip = upOpen && !(cx > 0 && mat[ci - 1] === m) && !(cx + 1 < W && mat[ci + 1] === m);
        if (upOpen && rnd() < (tip ? 0.7 : SAG)) { const s0 = rnd() < 0.5 ? -1 : 1;
          for (let t = 0; t < 2; t++) { const sd = t ? -s0 : s0, nx = cx + sd; if (nx < 0 || nx >= W || !canFallInto(m, mat[ci + sd]) || !tip && mat[ci - sd] !== m) continue;
            const d = ci + W + sd; if (canFallInto(m, mat[d])) { swap(ci, d, cx, cy, nx, cy + 1); return; } } }
        return;
      }   // 매달린 칸은 곧 떨어지므로 잠들지 않음(잠들면 아래가 빠져도 한 줄씩만 깨어나 공중에서 멈춘 듯 늘어짐)
    }
    // 옆
    let h = hv[ci];
    { const a = viscOf[m]; if (a > 0 && !stickOf[m]) {   // 점도: 옆·위아래 같은 액체와 옆 속도를 나눔 → 흐르는 물이 알갱이마다 따로 놀지 않고 한 흐름으로
      let sv = 0, n = 0; if (cx > 0 && mat[ci - 1] === m) { sv += hv[ci - 1]; n++; } if (cx + 1 < W && mat[ci + 1] === m) { sv += hv[ci + 1]; n++; }
      if (cy > 0 && mat[ci - W] === m) { sv += hv[ci - W]; n++; } if (cy + 1 < H && mat[ci + W] === m) { sv += hv[ci + W]; n++; }
      if (n) h = h * (1 - a) + (sv / n) * a; } }
    // 표면 위에 바로 놓인 얇은 막(위에 점액이 더 없음)은 마찰로 거의 미끄러지지 않는다: 바위·판 위에 얇은 막이 남음. 위에 점액이 쌓여 누르면 그 무게로 흐름
    if (stickOf[m] > 0 && !fell && !moved && cy + 1 < H && solidAt(ci + W) && !(cy > 0 && mat[ci - W] === m) && rnd() > 0.1) { hv[ci] = h * dmp; if (dir[ci] < 4 || sideOK(m, cx - 1, cy) || sideOK(m, cx + 1, cy)) { if (dir[ci] < 4) dir[ci]++; wake(cx, cy); } return; }   // 갈 곳이 있으면 잠들지 않고 천천히라도 계속 흐름
    if (cy + 1 < H && !canFallInto(m, mat[ci + W])) {
      const b = ci + W;
      if (kindOf[mat[b]] !== 2 || vel[b] <= 0) {
        // 위가 트인 겉면 칸은 누르는 물이 없으니, 같은 높이(받쳐진 자리)로는 옆걸음하지 않는다. 내리막(옆 아래가 빔)으로만 → 고인 수면의 빈틈을 오가며 떨지 않음
        const press = stickOf[m] > 0 || (cy > 0 && mat[ci - W] === m);
        const L = sideStep(m, cx - 1, cy, cx) && (press || downhill(m, cx, cy, -1)), Rr = sideStep(m, cx + 1, cy, cx) && (press || downhill(m, cx, cy, 1));
        if (Rr && !L) { h += fl; if (h >= 1 && cohOK(m, ci + 1, cx + 1, cy, ci)) { swap(ci, ci + 1, cx, cy, cx + 1, cy); ci++; cx++; moved = true; h *= dmp; } }
        else if (L && !Rr) { h -= fl; if (h <= -1 && cohOK(m, ci - 1, cx - 1, cy, ci)) { swap(ci, ci - 1, cx, cy, cx - 1, cy); ci--; cx--; moved = true; h *= dmp; } }
      }
    }
    if (h >= 1 || h <= -1) {
      const sdx = h > 0 ? 1 : -1;
      while ((h >= 1 || h <= -1) && sideOK(m, cx + sdx, cy) && cohOK(m, ci + sdx, cx + sdx, cy, ci)) { swap(ci, ci + sdx, cx, cy, cx + sdx, cy); ci += sdx; cx += sdx; moved = true; h *= dmp; if (cy + 1 < H && kindOf[mat[ci + W]] === 0) break; }   // 받침 없는 곳에 나서면 멈춤(허공으로 판처럼 뻗지 않게)
    } else if (!fell && !moved && cy + 1 < H && !canFallInto(m, mat[ci + W])) {
      const s0 = rnd() < 0.5 ? -1 : 1;
      for (const s of [s0, -s0]) {
        const nx = cx + s; if (nx < 0 || nx >= W) continue;
        if (canFallInto(m, mat[ci + W + s])) { if (cy > 0) wake(cx - s, cy - 1); swap(ci, ci + W + s, cx, cy, nx, cy + 1); ci += W + s; cx = nx; cy++; h = s * Math.min(1, fl / 0.9); fell = true; break; }   // 끈적한 액체는 대각선으로 미끄러져도 옆으로 달려 나가지 않음
      }
    }
    if (!fell && !moved && !wasFalling && cy + 1 < H && !canFallInto(m, mat[ci + W]) && cohPull(ci, cx, cy, m)) return;
    // 수면 고르기(압력 흉내): 못 움직인 칸은 같은 액체로 이어진 같은 줄을 따라 옆으로 훑어 가다 처음 만나는 빈 칸으로 옮겨 간다.
    //  물 더미 안쪽 칸이 옆 가장자리로 빠져나가고 생긴 빈자리를 위 칸이 채우므로, 더미가 모래처럼 남지 않고 바로 퍼져 수평을 찾는다.
    //  평평하게 고인 물은 줄 끝이 벽이라 빈 칸을 못 찾아 움직이지 않는다
    if (!fell && !moved && !wasFalling && cy + 1 < H && !canFallInto(m, mat[ci + W]) && (kindOf[mat[ci + W]] !== 2 || vel[ci + W] <= 0)) {   // 받쳐진(아래가 멈춘) 칸만: 공중에서 떨어지는 덩어리는 옆으로 퍼지지 않음
      const D = spreadOf[m], s0 = h > 0 ? 1 : h < 0 ? -1 : (rnd() < 0.5 ? -1 : 1);
      for (let si = 0; si < 2; si++) {
        const s = si === 0 ? s0 : -s0, mk = cy * 2 + (s > 0 ? 1 : 0);
        if (lvF[mk] === frame && lvV[mk] === rowVer[cy] && lvM[mk] === m && cx >= lvLo[mk] && cx <= lvHi[mk]) continue;   // 이미 막힘으로 확인된 구간
        let k = 1, nx = cx + s, blocked = false;
        for (; k <= D && nx >= 0 && nx < W; k++, nx += s) {
          const t = mat[cy * W + nx];
          if (t === m) { if (cy + 1 < H && kindOf[mat[(cy + 1) * W + nx]] === 0) { k = D + 1; break; } continue; }   // 허공에 뜬(아래가 빈) 같은 액체 너머로는 밀어내지 않음(허공에 가로줄이 뻗지 않게)
          if (kindOf[t] === 0 || kindOf[t] === 4) break;
          blocked = true; k = D + 1; break;
        }
        if (blocked || (k <= D && (nx < 0 || nx >= W))) {   // 벽·다른 물질·맵 끝에서 막힘: 그 사이 칸들도 같은 결과
          lvF[mk] = frame; lvV[mk] = rowVer[cy]; lvM[mk] = m;
          if (s > 0) { lvLo[mk] = cx; lvHi[mk] = nx - 1; } else { lvLo[mk] = nx + 1; lvHi[mk] = cx; }
          continue;
        }
        if (k <= D && nx >= 0 && nx < W && sideOK(m, nx, cy) && (k > 1 || cohOK(m, cy * W + nx, nx, cy, ci)) && (stickOf[m] > 0 || (cy > 0 && mat[ci - W] === m) || downhill(m, nx - s, cy, s))) {   // 겉면 칸(위에 누르는 물 없음)은 내리막일 때만   // 바로 옆 빈 칸으로 나갈 때만 응집력 검사(줄을 따라 밀려 나온 건 수압)
          // 수압: 떠나는 자리 위에 쌓인 같은 액체 높이만큼 밀려 나간다. 깊은 곳에서 밀려 나온 물일수록 가장자리에서 세게 튄다
          let depth = 0; for (let yy = cy - 1; yy >= 0 && depth < 60 * RES && mat[yy * W + cx] === m; yy--) depth++;
          const push = Math.min(5, depth / RES * 0.12) * Math.min(1, fl / 0.9);   // 끈적한 액체는 수압으로 덜 밀려남
          const j = cy * W + nx; swap(ci, j, cx, cy, nx, cy); ci = j; cx = nx; moved = true;
          h = s * Math.max(fl, push);
          // 밀려 나온 자리 아래가 비어 있고 수압이 세면 칸이 아니라 튀는 물방울이 되어 날아감
          if (push > 1.5 && cy + 1 < H && kindOf[mat[ci + W]] === 0 && particles.length < 6000 * RES * RES && rnd() < 0.5) {
            particles.push({ x: cx + 0.5, y: cy + 0.5, vx: s * push * (0.6 + rnd() * 0.5), vy: -push * rnd() * 0.4, m, burn: burn[ci], c: conc[ci] }); setCell(cx, cy, AIR); return;
          }
          break;
        }
      }
    }
    hv[ci] = h;
    if (fell || moved) { dir[ci] = 0; return; }
    // 끈적한 액체는 옆 속도가 천천히 쌓이므로(한 칸 가는 데 여러 단계), 쌓이는 중에는 잠들지 않는다(잠들면 막 벽이 유리벽처럼 그대로 섬)
    // 압력 전달(연통관): 멈춘 겉면 칸은 이어진 같은 액체를 따라가 더 낮은 겉면(2칸 이상 아래)의 빈자리를 찾으면 그리로 옮겨 간다.
    //  아래 통로로 이어진 두 웅덩이가 높이를 맞춤. 한 단계에 몇 번만(비용 제한), 찾으면 계속 깨어 있음
    if (!stickOf[m] && cy > 0 && pTop(mat[ci - W], m) && cy + 1 < H && mat[ci + W] === m && pBudget > 0 && rnd() < 0.25) {
      if (pMark && pMark[ci] > pStep0) {} else { pBudget--; pLast = -1; if (pressLevel(ci, m)) { if (pLast >= 0 && pAgain.length < 8) pAgain.push([pLast, pDeep]); wake(cx, cy); return; } }
    }
    if (dir[ci] < 4 || stickOf[m] > 0 && (h > 0.01 || h < -0.01)) { if (dir[ci] < 4) dir[ci]++; wake(cx, cy); }
  }

  // absorb: 폭발 반경 안쪽의 폭발성 물질을 이 폭발에 합쳐 더 큰 폭발 한 번으로 만든다(칸마다 따로 터지지 않게)
  function explode(cx, cy, r, p, by, absorb = true, fire = true) {
    ev('폭발' + (by ? ': ' + by : ''));
    velUsed = frame;
    { // 폭발 바람: 바깥으로 밀어내는 흐름과 한쪽으로 도는 소용돌이를 흐름에 남긴다(연기·불꽃이 휩쓸려 감)
      const gr = Math.max(2, Math.ceil(r * 2.5 / VS)), gcx = cx / VS, gcy = cy / VS, sp = rnd() < 0.5 ? -1 : 1, pw = Math.min(6, 1 + p * 0.6);
      for (let gy = Math.max(1, Math.floor(gcy - gr)); gy <= Math.min(VGH - 2, Math.ceil(gcy + gr)); gy++) for (let gx = Math.max(1, Math.floor(gcx - gr)); gx <= Math.min(VGW - 2, Math.ceil(gcx + gr)); gx++) {
        const dx = gx + 0.5 - gcx, dy = gy + 0.5 - gcy, d = Math.hypot(dx, dy); if (d > gr || d < 0.01) continue; const f = (1 - d / gr) * pw, k = gy * VGW + gx;
        DU[k] += (dx / d) * f + (-dy / d) * f * 0.7 * sp; DV[k] += (dy / d) * f + (dx / d) * f * 0.7 * sp - f * 0.3; } }
    if (hooks.explode) hooks.explode(cx, cy, r, p);
    const r2 = r * r;
    let bonus = 0;
    // 광선식 구멍(확률식): 사방으로 광선을 쏘고, 광선마다 가진 힘이 단단한 칸을 지날 때마다 그 단단함만큼 깎인다.
    //  그래서 무른 흙은 깊게, 단단한 바위 뒤는 얕게 파이고 구멍 가장자리가 들쭉날쭉해진다. 공기·액체·가루는 조금만 깎임
    let rayM = null; const RD = 2 * r + 1;
    if (RAY_EXPL && r >= 2) { rayM = new Uint8Array(RD * RD); const nR = Math.ceil(2 * Math.PI * r * 1.5);
      for (let q = 0; q < nR; q++) { const a = (q + rnd() * 0.6) / nR * 2 * Math.PI, ca = Math.cos(a), sa = Math.sin(a); let E = r * (0.85 + rnd() * 0.35) * 1.3;
        for (let t = 0; t <= r && E > 0; t += 0.5) { const x = Math.round(cx + ca * t), y = Math.round(cy + sa * t); if (x < 0 || y < 0 || x >= W || y >= H) break; const m = mat[y * W + x];
          if (kindOf[m] === 3) { if (durOf[m] > p) break; E -= 0.5 * (1 + 2.5 * durOf[m] / Math.max(1, p)); } else E -= 0.5; if (E < 0) break; rayM[(y - cy + r) * RD + x - cx + r] = 1; } } }
    for (let y = cy - r; y <= cy + r; y++) for (let x = cx - r; x <= cx + r; x++) {
      if (x < 0 || y < 0 || x >= W || y >= H) continue;
      const dd = (x - cx) * (x - cx) + (y - cy) * (y - cy);
      if (dd > r2) continue;
      const i = y * W + x, m = mat[i], k = kindOf[m], f = Math.sqrt(dd) / r;
      if (rayM && k === 3 && !rayM[(y - cy + r) * RD + x - cx + r]) continue;   // 광선이 닿지 못한 단단한 칸은 그대로
      if (absorb && explR[m] && f < 0.7) { bonus++; setCell(x, y, AIR); continue; }
      if (fire && igniteOf[m] > 0 && burn[i] === 0) { ignite(x, y); continue; }
      if (k === 3) {
        if (durOf[m] <= p) {
          if (f < 0.55 && rnd() < 0.8) setCell(x, y, AIR);
          else if (crackOf[m]) { setCell(x, y, AIR); if (looseOf[m] > 0 && rnd() < 0.12 && particles.length < 6000 * RES * RES) { const d = Math.hypot(x - cx, y - cy) || 1; particles.push({ x: x + 0.5, y: y + 0.5, vx: (x - cx) / d * p * 0.4, vy: (y - cy) / d * p * 0.4 - 0.5, m: looseOf[m], burn: 0 }); } }   // 유리·얼음: 가루 띠로 남지 않고 깨져 날아감(남은 판에는 금이 감)
          else setCell(x, y, looseOf[m] >= 0 ? looseOf[m] : AIR);
        }
      } else if (k === 1 || k === 2) {
        if (f < 0.6 && rnd() < 0.6 && particles.length < 6000 * RES * RES) {
          const ang = Math.atan2(y - cy + 0.01, x - cx + 0.01), sp = (1 - f) * (1.2 + p * 0.25) * (0.6 + rnd() * 0.8);
          particles.push({ x: x + 0.5, y: y + 0.5, vx: Math.cos(ang) * sp, vy: Math.sin(ang) * sp - 0.6, m, burn: burn[i], c: conc[i] });
          setCell(x, y, AIR);
        }
      } else if (fire && m === AIR && f < 0.75 && rnd() < 0.3) setCell(x, y, FIRE);
    }
    { // 폭풍: 반경의 3배 안의 기체(연기·증기·독 연기)를 바깥 둘레로 밀어낸다. 양은 둘레에 쌓여 보존되고, 가운데는 빈다
      const R2 = Math.round(r * 3), R2s = R2 * R2;
      for (let y = cy - R2; y <= cy + R2; y++) for (let x = cx - R2; x <= cx + R2; x++) {
        if (x < 0 || y < 0 || x >= W || y >= H) continue; const dd = (x - cx) * (x - cx) + (y - cy) * (y - cy); if (dd > R2s) continue;
        const i = y * W + x, m = mat[i]; if (m === AIR || kindOf[m] !== 0 || igniteOf[m] > 0) continue;
        const d = Math.sqrt(dd) || 1, ux = (x - cx) / d, uy = (y - cy) / d, c = conc[i], lf = life[i]; setCell(x, y, AIR);
        for (let t = 0; t < 6; t++) { const rr = R2 + 1 + t + ((rnd() * 3) | 0), tx = Math.round(cx + ux * rr), ty = Math.round(cy + uy * rr); if (tx < 0 || ty < 0 || tx >= W || ty >= H) break;
          const j = ty * W + tx; if (mat[j] === AIR) { setCell(tx, ty, m); conc[j] = c; life[j] = lf; break; } if (mat[j] === m && conc[j] + c <= 255) { conc[j] += c; break; } if (kindOf[mat[j]] === 3) break; } }
    }
    if (rayM) {   // 그을음 고리: 구멍 둘레의 남은 단단한 칸이 가장자리로 갈수록 옅게 검어짐(둘레 반경×0.3)
      const R2 = Math.round(r * 1.35);
      for (let y = cy - R2; y <= cy + R2; y++) for (let x = cx - R2; x <= cx + R2; x++) { if (x < 0 || y < 0 || x >= W || y >= H) continue;
        const d = Math.hypot(x - cx, y - cy); if (d > R2 || d < r * 0.5) continue; const i = y * W + x; if (kindOf[mat[i]] !== 3 || burn[i]) continue;
        const f = Math.min(1, Math.max(0, 1 - (d - r * 0.75) / (R2 - r * 0.75))), add = (90 + rnd() * 60) * f; if (add < 8) continue;
        stainA[i] = Math.min(220, (stainM[i] === FIRE ? stainA[i] : 0) + add); stainM[i] = FIRE; }
    }
    if (BOLTS && r >= 6 * RES) {   // 큰 폭발은 금을 낸다: 구멍 가장자리에서 바깥으로 가지 치며 달려가는 금(금 줄기)
      const nC = 2 + (r >= 12 * RES ? 2 : 0) + (rnd() < 0.5 ? 1 : 0);
      for (let q = 0; q < nC; q++) { const a = rnd() * Math.PI * 2; spawnBolt(cx + Math.cos(a) * r * 0.9, cy + Math.sin(a) * r * 0.9, a, r * (1 + p * 0.12), 1, 2, Math.max(3, p)); }
    }
    markRect(cx - 3 * r - 9, cy - 3 * r - 9, cx + 3 * r + 9, cy + 3 * r + 9);
    if (bonus > 0) explode(cx, cy, Math.min(16 * RES, Math.round(r + Math.sqrt(bonus))), p + 1, by ? by + '(합쳐짐)' : '합쳐진 폭발', false, fire);
  }

  function updateParticles() {
    for (let n = particles.length - 1; n >= 0; n--) {
      const pt = particles[n];
      pt.vy += 0.12 / RES;
      const steps = Math.ceil(Math.max(Math.abs(pt.vx), Math.abs(pt.vy)));
      let land = false, lx = pt.x | 0, ly = pt.y | 0;
      for (let s = 0; s < steps; s++) {
        const nx = pt.x + pt.vx / steps, ny = pt.y + pt.vy / steps;
        const ix = nx | 0, iy = ny | 0;
        if (ix < 0 || ix >= W || iy >= H) { land = true; break; }
        if (iy >= 0 && kindOf[mat[iy * W + ix]] !== 0 && mat[iy * W + ix] !== FIRE) { land = true; break; }
        pt.x = nx; pt.y = ny; lx = ix; ly = iy;
      }
      if (pt.y < 0) { pt.vy = Math.abs(pt.vy) * 0.3; pt.y = 0; }
      if (land) {
        particles.splice(n, 1);
        let x = Math.min(W - 1, Math.max(0, lx)), y = Math.min(H - 1, Math.max(0, ly));
        while (y > 0 && mat[y * W + x] !== AIR && kindOf[mat[y * W + x]] !== 0) y--;
        if (kindOf[mat[y * W + x]] === 0) { setCell(x, y, pt.m, pt.c); const j = y * W + x; if (pt.burn) burn[j] = pt.burn; if (kindOf[pt.m] === 2) hv[j] = Math.max(-3, Math.min(3, pt.vx * 1.5)); }   // 떨어진 액체 방울은 옆으로 날던 기세를 이어 흐른다
      }
    }
  }

  // 연기용 저해상도 속도장: 시간에 따라 천천히 변하는 잡음 퍼텐셜의 회전(curl)이라 소용돌이치고, 자리마다 흐름이 달라 늘어나고 갈라진다(발산 없음: 한곳에 뭉치거나 비지 않음)
  const VS = 4 * RES, VGW = Math.ceil(W / VS) + 2, VGH = Math.ceil(H / VS) + 2, VU = new Float32Array(VGW * VGH), VV = new Float32Array(VGW * VGH), VP = new Float32Array(VGW * VGH), DU = new Float32Array(VGW * VGH), DV = new Float32Array(VGW * VGH), DT = new Float32Array(VGW * VGH), VSOL = new Uint8Array(VGW * VGH);   // DU·DV: 열·폭발이 만든 흐름(서서히 퍼지고 잦아듦)
  const VNZ = new Float32Array(64 * 64); { let sd = 4242; for (let q = 0; q < VNZ.length; q++) { sd = (sd * 1103515245 + 12345) & 0x7fffffff; VNZ[q] = sd / 0x7fffffff; } }
  const vnz = (u, v) => { const x0 = Math.floor(u), y0 = Math.floor(v), fx = u - x0, fy = v - y0, sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
    const a = VNZ[(y0 & 63) * 64 + (x0 & 63)], b = VNZ[(y0 & 63) * 64 + ((x0 + 1) & 63)], c = VNZ[((y0 + 1) & 63) * 64 + (x0 & 63)], d = VNZ[((y0 + 1) & 63) * 64 + ((x0 + 1) & 63)];
    return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy; };
  let smokeCnt = 0, smokeK = 1;   // 연기 칸이 너무 많으면(큰 불) 새 연기를 덜 만든다: 화면이 연기로 꽉 차 느려지지 않게
  let velUsed = -1000, GDN = 0; const GD = new Float32Array(VGW * VGH), GDA = new Float32Array(VGW * VGH), PG = 5;
  function updateVel() {
    const t = frame * 0.004, T = frame * 0.0006;
    // 소용돌이 무늬 자체가 천천히 떠내려가며(제자리에서 맴돌지 않게) 모양이 바뀐다. 큰 흐름(느린 바람결)이 그 위에 겹친다
    const ox = Math.sin(T * 1.3) * 40 + T * 9, oy = Math.cos(T * 0.9) * 30 + T * 14;
    for (let gy = 0; gy < VGH; gy++) for (let gx = 0; gx < VGW; gx++) VP[gy * VGW + gx] = vnz(gx * 0.22 + t + ox * 0.22, gy * 0.22 - t * 1.7 + oy * 0.22) + 0.5 * vnz(gx * 0.55 - t * 2.3, gy * 0.55 + t * 1.1) + 2.2 * vnz(gx * 0.045 + T * 3, gy * 0.045 - T * 2);
    // 기압: 짙은 기체가 모인 곳에서 바깥으로 밀어낸다(덩어리가 사방으로 퍼져 흩어짐)
    for (let k = 0; k < GD.length; k++) { GD[k] = GDA[k] / (GDN || 1) / (VS * VS * 255); GDA[k] = 0; } GDN = 0;
    const A = ST.swirl;   // 흐름 세기(칸/단계 정도)
    // 장애물: 격자 칸 가운데가 단단하면 막힌 칸(흐름 없음)
    for (let gy = 0; gy < VGH; gy++) for (let gx = 0; gx < VGW; gx++) { const cx = Math.min(W - 1, gx * VS + (VS >> 1)), cy = Math.min(H - 1, gy * VS + (VS >> 1)); VSOL[gy * VGW + gx] = kindOf[mat[cy * W + cx]] === 3 ? 1 : 0; }
    // 열·폭발 흐름: 이웃과 섞여 퍼지고(부드럽게), 조금씩 잦아든다
    for (const F of [DU, DV]) { DT.set(F); const up = F === DV;   // 상승 기류는 아래에서 위로 실려 올라가 기둥이 된다
      for (let gy = 1; gy < VGH - 1; gy++) for (let gx = 1; gx < VGW - 1; gx++) { const k = gy * VGW + gx;
        const f = (up ? (DT[k] * 3 + DT[k - 1] + DT[k + 1] + DT[k - VGW] * 0.5 + DT[k + VGW] * 2.5) : (DT[k] * 4 + DT[k - 1] + DT[k + 1] + DT[k - VGW] + DT[k + VGW])) / 8 * 0.96;
        const L = up ? ST.upMax : 3; F[k] = f > L ? L : f < -L ? -L : f; } }   // 열 상승기류는 너무 세지 않게(연기가 천장에만 몰리지 않고 공간을 채우도록)
    for (let gy = 1; gy < VGH - 1; gy++) for (let gx = 1; gx < VGW - 1; gx++) { const k = gy * VGW + gx;
      if (VSOL[k]) { VU[k] = 0; VV[k] = 0; DU[k] = 0; DV[k] = 0; continue; }
      let u = (VP[k + VGW] - VP[k - VGW]) * A + DU[k] - (GD[k + 1] - GD[k - 1]) * ST.press, v = -(VP[k + 1] - VP[k - 1]) * A + DV[k] - (GD[k + VGW] - GD[k - VGW]) * ST.press;
      // 벽으로 향하는 성분은 막히고, 남은 성분이 벽을 따라 흐른다(위가 막히면 옆으로 퍼짐)
      if ((u > 0 && VSOL[k + 1]) || (u < 0 && VSOL[k - 1])) { const t = Math.abs(u) * 0.6; u = 0; v += v >= 0 ? t : -t; }
      if ((v > 0 && VSOL[k + VGW]) || (v < 0 && VSOL[k - VGW])) { const t = Math.abs(v) * 0.6; v = 0; u += u >= 0 ? t : -t; }
      VU[k] = u; VV[k] = v; }
  }
  function step() {
    frame++;
    smokeK = smokeCnt < ST.cap ? 1 : ST.cap / smokeCnt; smokeCnt = 0; pBudget = 2; pStep0 = pStamp;
    applyTunes();
    GDN++; if (((frame & 3) === 0 || frame < 3) && frame - velUsed < 120) updateVel();   // 연기·불이 없으면 흐름 계산을 쉰다(빈 동굴에서 비용 없음)
    curStamp = (curStamp % 255) + 1;
    // 다음 영역 → 이번 영역
    for (const key of ['x0', 'y0', 'x1', 'y1']) { cur[key].set(nxt[key]); }
    clearRects(nxt);
    let cells = 0, chunks = 0;
    for (let c = 0; c < NC; c++) if (cur.x1[c] >= 0) chunks++;
    const ltr = (frame & 1) === 0;
    // 아래 청크 줄부터, 각 줄은 아래 행부터 (전체가 아래→위 순서)
    for (let cy = CHN - 1; cy >= 0; cy--) {
      const yTop = cy * CS, yBot = Math.min(H - 1, yTop + CS - 1);
      for (let y = yBot; y >= yTop; y--) {
        const dir = rnd() < 0.5;                   // 행마다 좌우 방향을 무작위로
        for (let q = 0; q < CW; q++) {
          const cx = dir ? q : CW - 1 - q, c = cy * CW + cx;
          if (cur.x1[c] < 0 || y < cur.y0[c] || y > cur.y1[c]) continue;
          const x0 = cur.x0[c], x1 = cur.x1[c];
          if (dir) { for (let x = x0; x <= x1; x++) { const i = y * W + x; if (mat[i] !== AIR && stamp[i] !== curStamp) { stepCell(x, y); cells++; } } }
          else { for (let x = x1; x >= x0; x--) { const i = y * W + x; if (mat[i] !== AIR && stamp[i] !== curStamp) { stepCell(x, y); cells++; } } }
        }
      }
    }
    pressSweep();
    // 금 번짐: 깨진 유리 칸의 이웃 유리를 확률로 깨뜨린다(조각은 가루로 떨어짐). 한 단계에 한 겹씩 퍼져 금이 가는 것처럼 보임
    // 금: 깨진 칸에서 같은 물질을 따라 들쭉날쭉한 한 칸 너비 선이 뻗어 나가 틈이 된다.
    //  틈으로 떨어져 나간 조각은 무너짐 검사에서 단단한 덩어리(강체)가 되어 떨어진다. 선은 잠깐 하얗게 빛났다가 어두운 틈으로 남는다
    if (cracks.length) {
      let starts = 0;
      const used = [];   // 한 번 깨질 때 금은 몇 줄만: 이미 금이 시작된 곳 근처의 다른 깨진 칸은 건너뜀
      while (cracks.length && starts < 2) {
        const i0 = cracks.shift(), m0 = cracks.shift(), x0 = i0 % W, y0 = (i0 / W) | 0;
        if (used.some(([ux, uy]) => (ux - x0) ** 2 + (uy - y0) ** 2 < (14 * RES) ** 2)) continue;
        if (rnd() > crackOf[m0]) continue;
        starts++; used.push([x0, y0]);
        const a0 = rnd() * Math.PI * 2;
        for (const a1 of [a0, a0 + Math.PI]) {
          let fx = x0 + 0.5, fy = y0 + 0.5, ang = a1, len = 0; const maxLen = 400 * RES;   // 물질 밖으로 나갈 때까지 뻗음(조각이 실제로 갈라지게)
          while (len++ < maxLen) {
            ang += (rnd() - 0.5) * 0.9;                       // 방향이 조금씩 꺾임(들쭉날쭉)
            fx += Math.cos(ang); fy += Math.sin(ang);
            const xx = fx | 0, yy = fy | 0; if (xx < 0 || yy < 0 || xx >= W || yy >= H) break;
            const j = yy * W + xx; if (mat[j] !== m0) { if (kindOf[mat[j]] !== 3) continue; break; }   // 깨진 자리(빈 칸·조각)는 지나가고 다른 단단한 물질에서 멈춤
            crackCarve = true; setCell(xx, yy, AIR); crackCarve = false;
            if (crackFx.length < 30000) crackFx.push(j, 40);
          }
        }
        ev(MATDEF[m0].name + '에 금이 감');
      }
      cracks.length = 0;   // 남은 깨진 칸은 버림(한 프레임에 한 번만 금이 감)
    }
    // 폭발 묶기: 짙은 가스 구름은 한 번에 수천 칸이 터지려 한다. 예전엔 한 프레임 10개씩만 터뜨려서 밀린 폭발이
    //  수백 프레임 동안 빈 자리에서 계속 터지며 불꽃을 만들었다(새로 뿜은 가스에 다시 불이 붙는 원인). 가까운 것끼리 하나로 묶어 그 프레임에 다 터뜨린다
    if (explQueue.length > 1) {
      const G = 6 * RES, grp = new Map();
      for (const e of explQueue) { const key = ((e.x / G) | 0) * 65536 + ((e.y / G) | 0); let g = grp.get(key); if (!g) grp.set(key, g = { x: 0, y: 0, n: 0, r: 0, p: 0, by: e.by }); g.x += e.x; g.y += e.y; g.n++; if (e.r > g.r) g.r = e.r; if (e.p > g.p) g.p = e.p; }
      explQueue.length = 0;
      for (const g of grp.values()) explQueue.push({ x: Math.round(g.x / g.n), y: Math.round(g.y / g.n), r: g.n > 1 ? Math.min(g.r * 2, Math.round(g.r * Math.sqrt(g.n) * 0.35) || g.r) : g.r, p: g.n > 1 ? Math.min(g.p + 2, g.p + Math.log2(g.n) * 0.5) : g.p, by: g.by });
    }
    let ne = 0;
    if (bolts.length) stepBolts();
    while (explQueue.length && ne < 40) { const e = explQueue.shift(); explode(e.x, e.y, Math.max(e.r, 1), Math.round(e.p * 10) / 10, e.by); ne++; }
    updateParticles();
    lastActiveCells = cells; lastActiveChunks = chunks;
  }

  function paint(cx, cy, r, m, prob = 1) {
    for (let y = cy - r; y <= cy + r; y++) for (let x = cx - r; x <= cx + r; x++) {
      if (x < 0 || y < 0 || x >= W || y >= H) continue;
      if ((x - cx) ** 2 + (y - cy) ** 2 > r * r + r) continue;
      if (rnd() > prob) continue;
      if (m !== AIR && kindOf[m] !== 3 && mat[y * W + x] !== AIR) continue;  // 흐르는 물질은 빈칸에만
      setCell(x, y, m);
    }
  }
  function rect(x0, y0, x1, y1, m, prob = 1) {
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) if (x >= 0 && y >= 0 && x < W && y < H && rnd() <= prob) setCell(x, y, m);
  }
  function igniteArea(cx, cy, r) {
    for (let y = cy - r; y <= cy + r; y++) for (let x = cx - r; x <= cx + r; x++) {
      if (x < 0 || y < 0 || x >= W || y >= H || (x - cx) ** 2 + (y - cy) ** 2 > r * r) continue;
      const i = y * W + x;
      if (igniteOf[mat[i]] > 0) ignite(x, y);
      else if (mat[i] === AIR && rnd() < 0.4) setCell(x, y, FIRE);
      else if (heatToOf[mat[i]] >= 0 && quenchOf[mat[i]] === 0 && rnd() < 0.5) setCell(x, y, heatToOf[mat[i]]);
    }
  }
  // 전기: 맞은 자리에서 전기가 통하는 칸을 따라 퍼진다 (최대 칸 수 제한)
  // 달려가는 줄기(전기·금): 가던 방향을 조금씩 틀며 지나갈 수 있는 칸으로 나아가고, 힘이 다하면 멈춘다. 가끔 둘로 갈라진다
  //  k=0 전기: 전기가 통하는 물질만 지나가며 감전시킨다. k=1 금: 단단한 칸(단단함 ≤ dur)을 지나가며 갈라 놓는다(유리·얼음은 조각으로)
  const bolts = [];
  function spawnBolt(x, y, a, E, k, splits, dur) { if (bolts.length < 400) bolts.push({ x: Math.round(x), y: Math.round(y), a, E, k, sp: splits, dur, spd: k === 0 ? 8 * RES : 3 * RES }); }
  function stepBolts() {
    for (let n = bolts.length - 1; n >= 0; n--) { const b = bolts[n];
      for (let mv = 0; mv < b.spd && b.E > 0; mv++) {
        let ok = false;
        b.a += (rnd() - 0.5) * 0.45; const sg = rnd() < 0.5 ? 1 : -1;
        for (const da of [0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]) { const a = b.a + da * sg, nx = Math.round(b.x + Math.cos(a) * 1.2), ny = Math.round(b.y + Math.sin(a) * 1.2);
          if (nx < 0 || ny < 0 || nx >= W || ny >= H || (nx === b.x && ny === b.y)) continue; const j = ny * W + nx, m = mat[j];
          if (b.k === 0 ? !conductOf[m] : (kindOf[m] !== 3 || durOf[m] > b.dur)) continue;
          b.x = nx; b.y = ny; b.a = b.a * 0.5 + a * 0.5; ok = true;
          if (b.k === 0) { elec[j] = Math.max(elec[j], 24 * RES); wake(nx, ny); b.E -= 1; if (boltFx.length < 40000) boltFx.push(j, 10); }
          else { b.E -= 1 + durOf[m] * 0.4; setCell(nx, ny, crackOf[m] && looseOf[m] > 0 && rnd() < 0.4 ? looseOf[m] : AIR); if (crackFx.length < 30000) crackFx.push(j, 40); }
          break; }
        if (!ok) { b.E = 0; break; }
        if (b.sp > 0 && rnd() < (b.k === 0 ? 0.05 : 0.04)) { b.sp--; const e = b.E * 0.5; b.E -= e; bolts.push({ x: b.x, y: b.y, a: b.a + (rnd() < 0.5 ? -0.9 : 0.9), E: e, k: b.k, sp: b.sp, dur: b.dur, spd: b.spd }); }
      }
      if (b.E <= 0) bolts.splice(n, 1);
    }
  }
  function zap(cx, cy, maxCells = 5000 * RES * RES) {
    let start = -1;
    for (let r = 0; r <= 4 * RES && start < 0; r++)
      for (let y = cy - r; y <= cy + r && start < 0; y++) for (let x = cx - r; x <= cx + r; x++) {
        if (x < 0 || y < 0 || x >= W || y >= H) continue;
        if (conductOf[mat[y * W + x]]) { start = y * W + x; break; }
      }
    if (start < 0) {
      // 통하는 물질이 없으면 맞은 자리 표면에만 전기가 튄다(번쩍임). 불은 탈 것에만 붙는다
      const r = 3 * RES;
      for (let y = cy - r; y <= cy + r; y++) for (let x = cx - r; x <= cx + r; x++) {
        if (x < 0 || y < 0 || x >= W || y >= H || (x - cx) ** 2 + (y - cy) ** 2 > r * r) continue;
        const i = y * W + x;
        if (mat[i] !== AIR && rnd() < 0.6) { elec[i] = 10 * RES; wake(x, y); }
        if (igniteOf[mat[i]] > 0 && rnd() < 0.3) ignite(x, y);
      }
      ev('전기 불꽃 (통하는 물질 없음)'); return 0;
    }
    if (BOLTS) {   // 가지 치는 전기(확률식): 통하는 물질 속을 번개 줄기가 달려가며 갈라진다. 지나간 칸만 감전
      const sx = start % W, sy = (start / W) | 0, nB = 3 + (rnd() * 2 | 0), E = Math.min(maxCells, 1400 * RES) / nB;
      for (let q = 0; q < nB; q++) spawnBolt(sx, sy, rnd() * Math.PI * 2, E, 0, 4, 0);
      elec[start] = 30 * RES; wake(sx, sy); ev('전기 줄기', nB); return Math.round(E * nB);
    }
    const seen = new Uint8Array(W * H), queue = [start]; seen[start] = 1;
    let n = 0, qi = 0;
    while (qi < queue.length && n < maxCells) {
      const i = queue[qi++]; n++;
      elec[i] = 30 * RES; const x = i % W, y = (i / W) | 0; wake(x, y);
      const nb = [x > 0 ? i - 1 : -1, x < W - 1 ? i + 1 : -1, y > 0 ? i - W : -1, y < H - 1 ? i + W : -1];
      for (const j of nb) if (j >= 0 && !seen[j] && conductOf[mat[j]]) { seen[j] = 1; queue.push(j); }
    }
    ev('감전된 칸', n);
    return n;
  }

  function counts() {
    const c = new Array(N).fill(0);
    for (let i = 0; i < W * H; i++) c[mat[i]]++;
    let burning = 0, electrified = 0;
    for (let i = 0; i < W * H; i++) { if (burn[i]) burning++; if (elec[i]) electrified++; }
    return { perMat: c, burning, electrified };
  }

  function render(data) {
    for (let i = 0, p = 0; i < W * H; i++, p += 4) {
      const m = mat[i]; const col = MATDEF[m].color;
      let r = col[0], g = col[1], b = col[2];
      if (m === FIRE) { const t = rnd(); r = 255; g = 90 + t * 140; b = 20 + t * 40; }
      else if (m !== AIR) { const s = 0.86 + shade[i] / 255 * 0.28; r *= s; g *= s; b *= s; }
      if (burn[i]) { const t = rnd(); r = r * 0.3 + 255 * 0.7; g = g * 0.3 + (80 + t * 120) * 0.7; b = b * 0.3; }
      if (elec[i] && ((elec[i] + frame) & 3) < 2) { r = 230; g = 245; b = 255; }
      data[p] = r; data[p + 1] = g; data[p + 2] = b; data[p + 3] = 255;
    }
    for (const pt of particles) {
      const x = pt.x | 0, y = pt.y | 0; if (x < 0 || y < 0 || x >= W || y >= H) continue;
      const p = (y * W + x) * 4, col = MATDEF[pt.m].color;
      data[p] = Math.min(255, col[0] + 60); data[p + 1] = Math.min(255, col[1] + 60); data[p + 2] = Math.min(255, col[2] + 60);
    }
  }

  function clear() { broken.length = 0; tileDirty.fill(1); mat.fill(AIR); life.fill(0); burn.fill(0); elec.fill(0); fireT.fill(0); bolts.length = 0; particles.length = 0; explQueue.length = 0; markRect(0, 0, W - 1, H - 1); }

  // 금으로 떨어져 나온 작은 조각(유리·얼음)은 강체로 만들지 않고 그 자리에서 조각 가루로(강체가 잔뜩 생겨 무거워지는 것을 막음)
  function shatterSmall(comp) {
    if (comp.length >= 24 * RES * RES) return false;
    for (const i of comp) if (!crackOf[mat[i]]) return false;
    crackCarve = true;
    for (const i of comp) { const m0 = mat[i]; setCell(i % W, (i / W) | 0, looseOf[m0] >= 0 ? looseOf[m0] : AIR); }
    crackCarve = false;
    return true;
  }
  return {
    get altLiq() { return ALT_LIQ; }, get altFire() { return ALT_FIRE; }, set altFire(v) { ALT_FIRE = !!v; }, get rayExpl() { return RAY_EXPL; }, set rayExpl(v) { RAY_EXPL = !!v; }, get bolts2() { return BOLTS; }, set bolts2(v) { BOLTS = !!v; }, bolts, set altLiq(v) { ALT_LIQ = !!v; }, get altGas() { return ALT_GAS; }, get halfGas() { return HALF_GAS; }, get mergeGas() { return MERGE_GAS; }, set mergeGas(v) { MERGE_GAS = !!v; }, set halfGas(v) { HALF_GAS = !!v; }, set altGas(v) { ALT_GAS = !!v; },
    smokeTune: ST, smokeDef: SOOT_DEF, fgasTune: FGT, fgasDef: FG_DEF, toxTune: TXT, toxDef: TOX_DEF, reseed: s => { seed = s >>> 0 || 1; }, W, H, mat, burn, elec, life, conc, shade, vel, hv, stainM, stainA, crackFx, boltFx, shatterSmall, stamp, particles, events, broken, tileDirty, hooks, wake, markRect, step, paint, rect, setCell, igniteArea, explode, zap, counts, render, clear,
    get frame() { return frame; }, get activeCells() { return lastActiveCells; }, get activeChunks() { return lastActiveChunks; },
    rects: cur, wakeAll() { markRect(0, 0, W - 1, H - 1); },
  };
}

