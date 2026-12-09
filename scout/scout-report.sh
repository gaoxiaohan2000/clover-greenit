#!/bin/bash
# Section IV scout: walltime, RAPL energy and gCO2e per rank count, with the factors of III.C
# (memory 256 GB x 0.3725 W/GB, PUE 1.36, grid 123 g/kWh, node 1.2e6 g over 5 years).
# Run from clover-opt/ after the scout job has ended:  bash scout-report.sh scout-<JOBID>

cd $1
{
  echo "ranks wall_s RAPL_J gCO2e check"
  for N in 128 96 64; do
    check=$(grep -q "considered PASSED" n$N/clover.out && echo PASSED || echo FAILED)
    awk -v n=$N -v ck=$check '
      NR == 1 { max = $1; next }
      NR == 2 { t0 = $1 }
      NR > 2  { for (c = 2; c <= 3; c++) { d = $c - p[c]; if (d < 0) d += max; e += d } }
              { p[2] = $2; p[3] = $3; t = $1 }
      END {
        t -= t0; e /= 1e6
        it = e + 256 * 0.3725 * t
        g = it / 3.6e6 * 1.36 * 123 + 1.2e6 * t / 157788000
        printf "%s %d %.0f %.1f %s\n", n, t, e, g, ck }' n$N/rapl.txt
  done
} | column -t | tee report.txt
