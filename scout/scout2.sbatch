#!/bin/bash -l
#SBATCH --job-name=clover-scout2
#SBATCH --partition=batch
#SBATCH --qos=normal
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=128
#SBATCH --cpus-per-task=1
#SBATCH --exclusive
#SBATCH --time=02:30:00
#SBATCH --output=%x-%j.out

# v2 scout (R1-12, R1-13, R1-14, R2 C9, C10): the frozen binary and input of clover-bm16/ (BIN, IN below), unchanged,
# five times in each of four settings on one exclusive batch node. The settings take turns, so any
# drift during the job hits all of them alike. Same RAPL sampling as job.sbatch, plus core 0's clock.
# Submit once from clover-opt/:  sbatch scout2.sbatch

# The job under test: its binary and its input, copied into every run directory
BIN=$HOME/greenit/clover-bm16/src/clover_leaf
IN=$HOME/greenit/clover-bm16/input/clover.in
D=$SLURM_SUBMIT_DIR/scout2-$SLURM_JOB_ID
mkdir $D
module purge
module load env/release/2023b toolchain/foss/2023b

echo "start: $(date -Iseconds)  node: $SLURMD_NODENAME" > $D/provenance.txt
sha256sum $BIN $IN >> $D/provenance.txt
module list 2> $D/modules.txt
lscpu > $D/lscpu.txt

# One launch line per setting, written to srun-lines.txt; --cpu-bind=verbose puts each rank's core mask in bind.txt.
# Aion nodes are NPS4: 8 NUMA domains of 16 cores. The only clock steps are 2.6, 2.0 and 1.5 GHz.
declare -A S
S[n128]="srun -n 128 --cpu-bind=verbose,cores"                                        # baseline: rank i on core i
S[n64s]="srun -n 64 -c 2 --cpu-bind=verbose,cores"                                    # half node, rank i on cores 2i, 2i+1: all 8 NUMA domains
S[f20]="srun -n 128 --cpu-bind=verbose,cores --cpu-freq=1500000-2000000:Performance"  # clock capped at 2.0 GHz
S[f15]="srun -n 128 --cpu-bind=verbose,cores --cpu-freq=1400000-1500000:Performance"  # clock at 1.5 GHz, the lowest step
for k in n128 n64s f20 f15; do echo "$k: ${S[$k]} $BIN"; done > $D/srun-lines.txt

R=/sys/class/powercap/intel-rapl
F=/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq
for i in 1 2 3 4 5; do
  for k in n128 n64s f20 f15; do
    mkdir $D/$k-$i && cd $D/$k-$i
    cp $IN .
    cat $R:0/max_energy_range_uj > rapl.txt
    while true; do echo $(date +%s) $(cat $R:0/energy_uj $R:1/energy_uj $F); sleep 10; done >> rapl.txt &
    ${S[$k]} $BIN > stdout.txt 2> bind.txt
    kill $!
    echo $(date +%s) $(cat $R:0/energy_uj $R:1/energy_uj $F) >> rapl.txt
  done
done

echo "end: $(date -Iseconds)" >> $D/provenance.txt
