#!/bin/sh
# 원본 JS 시뮬과 C++ 엔진을 같은 시나리오로 돌려 칸 상태 해시를 비교한다.
# 필요: node, g++ (또는 clang++). 원본 JS 시뮬 경로를 첫 인자로 준다(SIM-BEGIN~SIM-END 부분만 잘라낸 파일).
set -e
cd "$(dirname "$0")"
SIM_JS="${1:-original_sim_v39.js}"
${CXX:-g++} -std=c++17 -O2 -ffp-contract=off -o /tmp/sandsim_runner scenario_runner.cpp ../src/core/sandsim.cpp ../src/core/sandsim_load.cpp ../src/core/weapons.cpp ../src/core/bounce.cpp
fail=0
for f in scenarios/*.json; do
  node ref_runner.js "$SIM_JS" "$f" > /tmp/ss_js.txt 2>/tmp/ss_js.err
  /tmp/sandsim_runner ../project/sandsim/data "$f" > /tmp/ss_cc.txt 2>/tmp/ss_cc.err
  if cmp -s /tmp/ss_js.txt /tmp/ss_cc.txt; then echo "같음  $f   (JS $(cut -d, -f2 /tmp/ss_js.err) / C++ $(cut -d, -f2 /tmp/ss_cc.err))"; else echo "다름  $f"; diff /tmp/ss_js.txt /tmp/ss_cc.txt | head -4; fail=1; fi
done
exit $fail
