#!/bin/bash -l
#SBATCH --job-name=clover-scout
#SBATCH --partition=batch
#SBATCH --qos=normal
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=128
#SBATCH --cpus-per-task=1
#SBATCH --exclusive
#SBATCH --time=00:45:00
#SBATCH --output=%x-%j.out

# Section IV scout: the frozen binary and input of clover-bm16/, unchanged, once each
# at 128, 96 and 64 ranks on one exclusive node, with the same RAPL sampling as job.sbatch.
# Submit once from clover-opt/:  sbatch scout.sbatch

FROZEN=$HOME/greenit/clover-bm16
D=$SLURM_SUBMIT_DIR/scout-$SLURM_JOB_ID
mkdir $D
module purge
module load env/release/2023b toolchain/foss/2023b

echo "start: $(date -Iseconds)  node: $SLURMD_NODENAME" > $D/provenance.txt
sha256sum $FROZEN/src/clover_leaf $FROZEN/input/clover.in >> $D/provenance.txt
module list 2> $D/modules.txt

R=/sys/class/powercap/intel-rapl
for N in 128 96 64; do
  mkdir $D/n$N && cd $D/n$N
  cp $FROZEN/input/clover.in .
  cat $R:0/max_energy_range_uj > rapl.txt
  while true; do echo $(date +%s) $(cat $R:0/energy_uj $R:1/energy_uj); sleep 10; done >> rapl.txt &
  # block:cyclic spreads the ranks over both sockets when fewer than 128
  srun -n $N --cpu-bind=cores -m block:cyclic $FROZEN/src/clover_leaf > stdout.txt
  kill $!
  echo $(date +%s) $(cat $R:0/energy_uj $R:1/energy_uj) >> rapl.txt
done

echo "end: $(date -Iseconds)" >> $D/provenance.txt
