#!/bin/zsh
# Endurance run: the gateway storm round after round (EnduranceTests) for MINUTES minutes at
# low priority, sampling the test process every INTERVAL seconds from outside.
#
#   scripts/endurance.sh MINUTES [OUTPUT_DIR]
#
# Writes OUTPUT_DIR/samples.csv (elapsed s, RSS MB of the test process, RSS MB of its helper
# programs, CPU seconds used, CPU % over the interval, open files, 1-minute load average) and
# OUTPUT_DIR/test.log (one ENDURANCE line a round), then prints a verdict and the RSS slope after
# the first quarter of the run. others-start.txt and others-end.txt list the busiest processes
# on the Mac, so a run on a shared machine records what else was running.
# Verdicts: passed, failed (a recorded issue), stopped (an outside stop or quit signal, named in
# test.log), or interrupted (no result: SIGKILL, a crash or a lost process).
# Build products go to $SHADOWCODE_BUILD_ROOT/endurance, never inside the repository.
# SKIP_BUILD=1 reuses that build, so it can be made earlier under a shared lock.
# Run one endurance test at a time; it needs no model and no network.
set -euo pipefail
minutes=${1:?usage: endurance.sh MINUTES [OUTPUT_DIR]}
here=${0:A:h}
package=${here:h}
root=${SHADOWCODE_BUILD_ROOT:-/Volumes/NVME1TB/AI-Workspace/scratch/shadowcode-build}
scratch=$root/endurance
out=${2:-$root/endurance-$(date +%Y%m%d-%H%M%S)}
interval=${INTERVAL:-30}
mkdir -p "$out" "$scratch"
cd "$package"
[[ ${SKIP_BUILD:-0} == 1 ]] || swift build --build-tests --scratch-path "$scratch" >"$out/build.log" 2>&1
busiest() { ps -Ao pid,nice,%cpu,rss,etime,comm -r | head -16 || true; }
uptime >"$out/uptime-start.txt"
busiest >"$out/others-start.txt"
SHADOWCODE_ENDURANCE_MINUTES=$minutes nice -n 10 swift test --skip-build --scratch-path "$scratch" \
  --filter EnduranceTests >"$out/test.log" 2>&1 &
runner=$!

descendants() { local p; for p in $(pgrep -P "$1" 2>/dev/null); do echo "$p"; descendants "$p"; done }
cpu_seconds() { # ps TIME is [[dd-]hh:]mm:ss.cc
  ps -o time= -p "$1" 2>/dev/null | awk '{ n=split($1,a,":"); s=a[n]; if (n>=2) s+=a[n-1]*60
    if (n>=3) { if (split(a[n-2],d,"-")>1) s+=d[1]*86400+d[2]*3600; else s+=d[1]*3600 }; print s }'
}

echo "elapsed_s,test_rss_mb,helpers_rss_mb,cpu_s,cpu_pct,open_files,load1" >"$out/samples.csv"
start=$(date +%s)
pid="" last_cpu="" last_t=""
while kill -0 $runner 2>/dev/null; do
  if [[ -z $pid ]]; then
    pid=$(pgrep -P "$runner" -f "swiftpm-testing-helper.*$scratch.*swift-testing" | head -1 || true)
    [[ -z $pid ]] && { sleep 2; continue; }
  fi
  kill -0 "$pid" 2>/dev/null || break
  now=$(date +%s)
  rss=$(ps -o rss= -p "$pid" | awk '{printf "%.1f", $1/1024}')
  helpers=0
  for child in $(descendants "$pid"); do helpers=$(( helpers + $(ps -o rss= -p "$child" 2>/dev/null || echo 0) )); done
  cpu=$(cpu_seconds "$pid")
  pct=""
  [[ -n $last_cpu ]] && pct=$(awk -v a="$cpu" -v b="$last_cpu" -v t=$(( now - last_t )) 'BEGIN{ if (t>0) printf "%.1f", (a-b)*100/t }')
  files=$(lsof -p "$pid" 2>/dev/null | wc -l | tr -d ' ')
  load=$(sysctl -n vm.loadavg | awk '{print $2}')
  echo "$(( now - start )),$rss,$(awk -v k=$helpers 'BEGIN{printf "%.1f", k/1024}'),$cpu,$pct,$files,$load" >>"$out/samples.csv"
  last_cpu=$cpu last_t=$now
  sleep "$interval"
done
wait $runner && rc=0 || rc=$?
echo "swift test exited with status $rc" >>"$out/test.log"
uptime >"$out/uptime-end.txt"
busiest >"$out/others-end.txt"
grep -E "ENDURANCE done|ENDURANCE stopped|Test run with|recorded an issue" "$out/test.log" || true
if grep -q "recorded an issue" "$out/test.log"; then verdict="failed: the test recorded an issue"
elif grep -q "^ENDURANCE stopped by" "$out/test.log"; then verdict="stopped from outside: $(grep -m1 '^ENDURANCE stopped by' "$out/test.log" | cut -d' ' -f4)"
elif [[ $rc == 0 ]] && grep -q "Test run with .* passed" "$out/test.log"; then verdict="passed"
else verdict="interrupted without a result (SIGKILL, crash or lost process; see DiagnosticReports)"
fi
echo "verdict: $verdict" | tee -a "$out/test.log"
awk -F, 'NR>1 { t[NR]=$1; r[NR]=$2; n=NR } END {
  first=int((n-1)/4)+2; c=0; sx=0; sy=0; sxx=0; sxy=0
  for (i=first; i<=n; i++) { x=t[i]/3600; y=r[i]; c++; sx+=x; sy+=y; sxx+=x*x; sxy+=x*y }
  if (c>1 && (c*sxx-sx*sx)!=0) printf "test process RSS slope after warm-up: %.2f MB/hour over %d samples (first %.1f MB, last %.1f MB)\n", (c*sxy-sx*sy)/(c*sxx-sx*sx), c, r[2], r[n]
}' "$out/samples.csv"
echo "results in $out"
exit $rc
