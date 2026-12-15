#!/usr/bin/env bash
# Roda uma partida com N bots (1 a 4), cada um num processo (rede de verdade).
# Uso: tests/run_bots.sh N [modo] [skip-to] [max-segundos] [escala-de-tempo]
#   modo: normal | passive | bad    skip-to: andar (índice) para pular com F9 antes de jogar
# Saída: logs em ${OUT:-/tmp/bots}/N<modo>_<id>.log
GODOT=${GODOT:-godot}
N=${1:-1}; MODE=${2:-normal}; SKIP=${3:--1}; MAX=${4:-1500}; SCALE=${5:-1}
OUT=${OUT:-/tmp/bots}
mkdir -p "$OUT"; rm -f "$OUT"/n${N}_${MODE}_*.log
cd "$(dirname "$0")/.."
ARGS="--n=$N --mode=$MODE --skip-to=$SKIP --max=$MAX --scale=$SCALE"
$GODOT --headless --path . -s res://tests/bot_run.gd -- --role=host $ARGS > "$OUT/n${N}_${MODE}_host.log" 2>&1 &
HP=$!
sleep 4
PIDS=""
for i in $(seq 2 $N); do
  $GODOT --headless --path . -s res://tests/bot_run.gd -- --role=client $ARGS > "$OUT/n${N}_${MODE}_c$i.log" 2>&1 &
  PIDS="$PIDS $!"
done
wait $HP
sleep 3
kill $PIDS 2>/dev/null
grep -h "RESULTADO\|FIM da partida" "$OUT"/n${N}_${MODE}_*.log
