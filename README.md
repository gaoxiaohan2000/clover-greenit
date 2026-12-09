# CloverLeaf Test 5 on Aion: carbon footprint per run and launch-time levers

Scripts, agent file and job records for the short paper *Life Cycle Assessment of CloverLeaf Test 5 on Aion: Carbon Payback of an AI-Assisted Optimisation* (Green IT 2026, MICS2-63, University of Luxembourg).

The job is CloverLeaf_MPI at commit [`a675f0d`](https://github.com/UK-MAC/CloverLeaf_MPI/tree/a675f0d63ea72ef386c7c497b08d1e6ca4f89479) (tag v1.3), input `InputDecks/clover_bm16.in`, on one exclusive node of the Aion `batch` partition (2 x AMD EPYC 7H12, 128 cores, 256 GB). The CloverLeaf source and input are not included; `prepare.sh` fetches them at that commit.

## Layout

| Path | What it is |
| --- | --- |
| `baseline/prepare.sh` | Freezes the code at the commit, builds it with `toolchain/foss/2023b` on a compute node, freezes the input |
| `baseline/job.sbatch` | One measured run: 128 ranks, RAPL package energy of both sockets every 10 s |
| `baseline/collect.sh` | After the runs: `sacct` and `seff` per run, then `table-a.txt` |
| `scout/scout.sbatch`, `scout-report.sh` | Scout 1: 128, 96 and 64 ranks with `-m block:cyclic` |
| `scout/scout2.sbatch`, `scout2-report.sh` | Scout 2, the tool: four launch settings, five runs each, in one job |
| `agent/optimiser.md` | The Claude Code optimiser agent (input, objective, constraints, output) |
| `baseline/records/`, `scout/records/` | Stored job records: RAPL samples, provenance with sha256, `sacct`, `seff`, the end of CloverLeaf's output |

## Running it on Aion

```bash
# once, on a compute node: freeze and build
srun -p interactive --qos debug -C batch -c 16 -t 00:30:00 bash -l prepare.sh

# baseline: three runs in a chain, so they never overlap
J1=$(sbatch --parsable job.sbatch)
J2=$(sbatch --parsable -d afterany:$J1 job.sbatch)
J3=$(sbatch --parsable -d afterany:$J2 job.sbatch)
echo $J1 $J2 $J3 > jobids.txt
bash collect.sh                      # once the three jobs have left squeue

# scout 2 (about 90 min on one node)
sbatch scout2.sbatch
bash scout2-report.sh scout2-<JOBID>
```

The scripts expect `clover-bm16/` (baseline) and `clover-opt/` (scouts) side by side under `~/greenit/`, as in the paper's runs.

## The tool: `scout2.sbatch` on another MPI job

1. Set `BIN` and `IN` at the top of `scout2.sbatch` to your binary and its input, and the module line to your toolchain.
2. Set `OUT`, `DONE` and `PASS` at the top of `scout2-report.sh`: the file your program writes, a line every finished run prints, and the line that means the run passed its own check.
3. Set the factors on line 7 of `scout2-report.sh` (memory, PUE, grid factor, embodied carbon, service life) to your site's.

The job runs, in turn, five times each:

| Setting | Launch line |
| --- | --- |
| `n128` | `srun -n 128 --cpu-bind=cores` (one rank per core) |
| `n64s` | `srun -n 64 -c 2 --cpu-bind=cores` (half the ranks, spread over all 8 NUMA domains) |
| `f20` | `n128` with `--cpu-freq=1500000-2000000:Performance` (2.0 GHz cap) |
| `f15` | `n128` with `--cpu-freq=1400000-1500000:Performance` (1.5 GHz) |

`scout2-report.sh` prints one line per run (walltime, RAPL J, mean clock of core 0, gCO2e, check) and one line per setting (median, spread, change against `n128`), and writes `runs.txt`, `settings.txt` and `report.txt`. `srun-lines.txt` holds the launch lines and each run's `bind.txt` the core mask of every rank.

**Where it does not apply.** It needs an exclusive node with readable RAPL counters (`/sys/class/powercap/intel-rapl:*`), and a node with 128 cores in 8 NUMA domains; on another layout, change `-n` and `-c`. On a shared node the memory and embodied charges follow the reserved share, so the comparison changes.

## Factors

Grid 123 gCO2e/kWh (Ember 2025, Luxembourg, generation-based), PUE 1.36 (EU weighted average), memory 0.3725 W/GB (Green Algorithms), node embodied 1 200 kgCO2e over 5 years (proxy). Sources and dates are in the paper, Table III.

## Licence

MIT, see `LICENSE`. Scripts written with AI assistance (Claude Opus 5.5, through Claude Code); see the paper's AI usage journal.
