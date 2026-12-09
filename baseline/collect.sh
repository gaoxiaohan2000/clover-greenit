#!/bin/bash
# §6–§7 After the three runs have ended: the scheduler's own accounting into each run-<JOBID>/,
# then the Table A numbers into table-a.txt. Run from clover-bm16/: bash collect.sh

for J in $(cat jobids.txt); do
  R=run-$J
  sacct -j $J -P --units=M -o JobID,JobName,Partition,NodeList,NNodes,NCPUS,AllocTRES%80,ReqMem,MaxRSS,AveRSS,Elapsed,ElapsedRaw,TotalCPU,MaxDiskRead,MaxDiskWrite,ConsumedEnergy,ConsumedEnergyRaw,State,ExitCode > $R/sacct.txt
  sacct -j $J -P -o JobID,TRESUsageInTot%300,TRESUsageOutTot%300 > $R/sacct-tres.txt
  seff $J > $R/seff.txt
  echo "collected: $(date -Iseconds)" >> $R/provenance.txt
done

# One row per run. Memory in MiB (sacct --units=M), bytes in MB = 10^6 B, energy in J.
# AllRSS = AveRSS × cores. sacct_J empty = Slurm's counter did not answer. RAPL_J = both CPU packages only.
{
  echo "JobID Node Wall_s Cores ReqMem_MiB MaxRSS_MiB AllRSS_MiB Read_MB Write_MB sacct_J RAPL_J Check State Exit"
  for J in $(cat jobids.txt); do
    R=run-$J
    read rd wr <<< "$(grep "^$J\.0|" $R/sacct-tres.txt | grep -o 'fs/disk=[0-9]*' | cut -d= -f2 | paste -sd' ')"
    rapl=$(awk 'NR == 1 { max = $1; next }
                NR > 2  { for (c = 2; c <= 3; c++) { d = $c - p[c]; if (d < 0) d += max; e += d } }
                        { p[2] = $2; p[3] = $3 }
                END     { printf "%.0f", e / 1e6 }' $R/rapl.txt)
    check=$(grep -q "considered PASSED" $R/clover.out && echo PASSED || echo FAILED)
    # JobIDs compared as strings: as numbers, awk finds 123.0 equal to 123
    awk -F'|' -v j=$J -v rd=$rd -v wr=$wr -v rapl=$rapl -v ck=$check '
      $1 "" == j ""   { n = $4; c = $6; m = $8 + 0; w = $12; e = ($17 == "" ? "empty" : $17); s = $18; x = $19 }
      $1 "" == j ".0" { mx = $9 + 0; av = $10 + 0 }
      END { printf "%s %s %s %s %d %.1f %.0f %.1f %.1f %s %s %s %s %s\n", j, n, w, c, m, mx, av * c, rd / 1e6, wr / 1e6, e, rapl, ck, s, x }' $R/sacct.txt
  done
} | column -t > table-a.txt

# §7 the three runs should lie within about 5 % of each other
awk 'function report(name, unit, a,   i, s, lo, hi) {
       lo = hi = a[1]; for (i = 1; i <= n; i++) { s += a[i]; if (a[i] < lo) lo = a[i]; if (a[i] > hi) hi = a[i] }
       printf "%-12s mean %.1f %s, range %s–%s, spread (max-min)/mean %.1f %%\n", name, s / n, unit, lo, hi, (hi - lo) / (s / n) * 100 }
     NR > 1 { n++; w[n] = $3; e[n] = $11 }
     END    { report("walltime", "s", w); report("RAPL energy", "J", e) }' table-a.txt >> table-a.txt

cat table-a.txt
