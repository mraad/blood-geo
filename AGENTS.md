# blood-geo

2D predicates in pure Blood, with exact arithmetic (`parity/exact.py`) as the judge. Start with [README.md](README.md), then [docs/guide.md](docs/guide.md) ("How it works") and
[docs/blood-notes.md](docs/blood-notes.md), which has the traps of the language.

## Rules

- **The exact answer, also where GEOS is wrong.** For a valid pair with finite coordinates, one wrong answer in `parity/exact.sh` is an error here.
  A difference from GEOS is correct if the judge agrees with `geo` ([docs/known.md](docs/known.md)).
- Never decide from a rounded crossing point. A crossing is a `Spot` (`geo/exact.blood`): its two segments, a near point and a bound for the error.
- **Never reorder or fuse a formula** in `geo/robust.blood` or the code that uses it: the bounds for the error hold for these steps only.
- A shortcut that changes the order of work is for finite, moderate coordinates only: with NaN and infinity there is no exact answer, and `geo` keeps the order of GEOS.
- `geo` never links GEOS and has `caps: [.Scheduler]`, for the threads of `par_join` and `Boxes.par_of`, and nothing more. Only `smoke/` and the judge programs link it.
- Port code only from zenc-geo (MIT, with JTS under EDL). The library of rattle-geo is LGPL: don't port from it. Its judge programs are only run.
- The sibling folders (`zenc-geo`, `rattle-geo`, `hare-geo`) and the `blood` checkout are read-only here.
- Blood stays at the version in `workspace.blood` until all comparisons pass on a new one.
- This repository is public: no email addresses, computer names or home paths in files, results or commits. Name a machine by its processor.
- Docs: short sentences in plain English. Every number comes from a file in `results/` or a run that you did.

## Commands

```sh
export PATH=$HOME/.local/blood:$PATH
blood check --all-errors && blood lint && blood test geo   # seconds; after every change
examples/run.sh                                            # after a change of the API
parity/run.sh && parity/relate.sh 200000 SEED              # before a commit that changes geo/; use a new SEED
parity/exact.sh 40000 SEED                                 # after relate.sh: the judge of predicates and validity
parity/repair.sh 90000 SEED                                # after relate.sh: repair
TIMES=0 ./smoke.sh                                         # after a change in robust.blood; it empties target/
./bench.sh 2 3                                             # on a quiet Mac
python3 docs/src/mk.py                                     # writes docs/index.html and docs/benchmarks.md; edit docs/src/, not the output
```

The tasks are in [tasks/todo.md](tasks/todo.md).
