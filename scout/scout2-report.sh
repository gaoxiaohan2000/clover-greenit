#!/bin/bash
# v2 scout: walltime, RAPL energy, core 0's clock and gCO2e for every run, then per setting the median
# of five, the spread and the change against n128 from the same job. The factors of III.C are set here,
# so a v2 change of PUE or memory is one edit; the raw seconds and joules in runs.txt do not depend on them.
# Run from clover-opt/ after the job has ended:  bash scout2-report.sh scout2-<JOBID>

MEM_GB=256 PUE=1.36 CI=123 NODE_G=1.2e6 LIFE_S=157788000
# The job's own check: the file it writes, a line every finished run prints, and the line that means it passed
OUT=clover.out DONE="considered" PASS="considered PASSED"

cd $1
{
  echo "run wall_s RAPL_J MHz gCO2e check"
  for k in n128 n64s f20 f15; do for i in 1 2 3 4 5; do
    grep -q "$DONE" $k-$i/$OUT 2>/dev/null || continue  # not run yet, or still running
    check=$(grep -q "$PASS" $k-$i/$OUT && echo PASSED || echo FAILED)
    # MHz: mean of the samples taken while the run was on (the last line is read after srun has ended)
    awk -v r=$k-$i -v ck=$check -v m=$MEM_GB -v pue=$PUE -v ci=$CI -v ng=$NODE_G -v l=$LIFE_S '
      NR == 1 { max = $1; next }
      NR == 2 { t0 = $1 }
      NR > 2  { for (c = 2; c <= 3; c++) { d = $c - p[c]; if (d < 0) d += max; e += d } }
              { p[2] = $2; p[3] = $3; t = $1; f += $4; nf++; last = $4 }
      END {
        t -= t0; e /= 1e6; mhz = (f - last) / (nf - 1) / 1000
        g = (e + m * 0.3725 * t) / 3.6e6 * pue * ci + ng * t / l
        printf "%s %d %.0f %.0f %.2f %s\n", r, t, e, mhz, g, ck }' $k-$i/rapl.txt
  done; done
} | column -t > runs.txt

awk 'function med(a, k,   i, v) { for (i = 1; i <= n[k]; i++) v[i] = a[k, i]; asort(v)
                                  return n[k] % 2 ? v[(n[k] + 1) / 2] : (v[n[k] / 2] + v[n[k] / 2 + 1]) / 2 }
     function spread(a, k,   i, lo, hi) { lo = hi = a[k, 1]
                                  for (i = 2; i <= n[k]; i++) { if (a[k, i] < lo) lo = a[k, i]; if (a[k, i] > hi) hi = a[k, i] }
                                  return (hi - lo) / med(a, k) * 100 }
     NR > 1 { split($1, s, "-"); k = s[1]; n[k]++; w[k, n[k]] = $2; e[k, n[k]] = $3; z[k, n[k]] = $4; g[k, n[k]] = $5; p[k] += ($6 == "PASSED") }
     END {
       split("n128 n64s f20 f15", K, " "); b = med(g, "n128")
       print "setting runs passed wall_s wall_spread_% RAPL_J MHz gCO2e g_spread_% vs_n128_%"
       for (j = 1; j <= 4; j++) { k = K[j]; if (!n[k]) continue
         printf "%s %d %d %d %.1f %.0f %.0f %.2f %.1f %+.1f\n", k, n[k], p[k], med(w, k), spread(w, k), med(e, k), med(z, k), med(g, k), spread(g, k), (med(g, k) / b - 1) * 100 } }' runs.txt | column -t > settings.txt

{ echo "factors: memory $MEM_GB GB x 0.3725 W/GB, PUE $PUE, grid $CI g/kWh, node $NODE_G g over $LIFE_S s"
  cat srun-lines.txt; echo; cat runs.txt; echo; cat settings.txt; } | tee report.txt
