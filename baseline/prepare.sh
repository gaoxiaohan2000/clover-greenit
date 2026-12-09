#!/bin/bash -l
# §1–§4: toolchain, frozen code, build, frozen input. Run from clover-bm16/ on a compute node:
#   srun -p interactive --qos debug -C batch -c 16 -t 00:30:00 bash -l prepare.sh
set -e
mkdir -p input provenance

# §1 Toolchain: the one version for build and run (job.sbatch loads the same)
module -t spider toolchain/foss 2> provenance/modules-avail.txt
module purge
module load env/release/2023b toolchain/foss/2023b

# §2 Freeze the code
[ -d src ] || git clone https://github.com/UK-MAC/CloverLeaf_MPI.git src
git -C src checkout a675f0d63ea72ef386c7c497b08d1e6ca4f89479
git -C src rev-parse HEAD     >  provenance/commit.txt
git -C src describe --tags    >> provenance/commit.txt
git -C src status --porcelain >  provenance/git-status.txt
date -Iseconds                >  provenance/freeze-when.txt

# §3 Build here: -march=native targets this node's CPU, the same EPYC 7H12 as the batch nodes
make -C src clean
make -C src COMPILER=GNU > provenance/build.log 2>&1
module list 2> provenance/modules-build.txt
mpif90 --version > provenance/compiler.txt
mpirun --version >> provenance/compiler.txt
lscpu > provenance/lscpu-build.txt
sha256sum src/clover_leaf > provenance/binary.sha256
echo "$(hostname) $(date -Iseconds)" > provenance/build-when.txt

# §4 Freeze the input: CloverLeaf reads clover.in from its working directory
cp src/InputDecks/clover_bm16.in input/clover.in
sha256sum input/clover.in > input/clover.in.sha256
stat -c %s input/clover.in > input/clover.in.size

cat provenance/commit.txt provenance/binary.sha256 input/clover.in.sha256 input/clover.in.size
