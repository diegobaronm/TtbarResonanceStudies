# Generation Instructions

- Prerequisites: HTCondor (`condor_submit`) available on PATH.
- Work from this folder so `Submit.sub` is found.
- Conda env `mc_gen` must be active, done by running: 
```bash
conda activate mc_gen
```

## Single Job
Submit one job by specifying tag, process, coupling, mass and detector bool:

```bash
condor_submit -append "ARGS=Signal_c1p5_m600_d0 SIGNAL 1.5 600 0" Submit.sub
```

- Tag format: `<Signal|Interference>_c<coupling-with-p>_m<mass>_d<detector>` (e.g., `Signal_c0p7_m900_d1`).
- Coupling: non-negative (e.g., `0.1, 0.3, 0.5, 0.7, 0.8, 1.0, 1.5`).
- Mass: one of `600, 700, 800, 900, 1000`.
- Detector: 0 for parton-level, 1 for detector-level

## Batch
Recommended: use the central submit script:

```bash
# Edit lists in ./submit_condor_jobs.sh if needed, then run:
./submit_condor_jobs.sh
```
