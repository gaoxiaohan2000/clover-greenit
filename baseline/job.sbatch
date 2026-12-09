#!/bin/bash -l
#SBATCH --job-name=clover-bm16
#SBATCH --partition=batch
#SBATCH --qos=normal
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=128
#SBATCH --cpus-per-task=1
#SBATCH --exclusive
#SBATCH --time=00:30:00
#SBATCH --output=%x-%j.out

# §5 One script, unchanged for all three runs. Submit from clover-bm16/, chained so they never overlap:
#   J1=$(sbatch --parsable job.sbatch)
#   J2=$(sbatch --parsable -d afterany:$J1 job.sbatch)
#   J3=$(sbatch --parsable -d afterany:$J2 job.sbatch)
#   echo $J1 $J2 $J3 > jobids.txt

BASE=$SLURM_SUBMIT_DIR
mkdir $BASE/run-$SLURM_JOB_ID && cd $BASE/run-$SLURM_JOB_ID
module purge
module load env/release/2023b toolchain/foss/2023b
cp $BASE/input/clover.in .

# Provenance, while the job's environment is still open
echo "start: $(date -Iseconds)  node: $SLURMD_NODENAME  commit: $(git -C $BASE/src rev-parse HEAD)" > provenance.txt
sha256sum $BASE/src/clover_leaf clover.in >> provenance.txt
module list 2> modules.txt
lscpu > lscpu.txt

# CPU package energy of both sockets (RAPL), every 10 s: Slurm's energy counter is empty on Aion,
# and each counter wraps at the value on rapl.txt's first line (65.5 kJ, ~4 min at full load)
R=/sys/class/powercap/intel-rapl
cat $R:0/max_energy_range_uj > rapl.txt
while true; do echo $(date +%s) $(cat $R:0/energy_uj $R:1/energy_uj); sleep 10; done >> rapl.txt &

srun --cpu-bind=cores $BASE/src/clover_leaf > stdout.txt

kill $!
echo $(date +%s) $(cat $R:0/energy_uj $R:1/energy_uj) >> rapl.txt
echo "end: $(date -Iseconds)" >> provenance.txt
