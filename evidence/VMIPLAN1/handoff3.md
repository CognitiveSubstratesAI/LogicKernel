# VMIPLAN3 handoff (piece H, option (b): markers + no-op functions; base 0a3fc63ef, wip/compplan1)

Edit-only: no Julia process, no push, no daemon. Commits: 58b43a6d4 UPSTREAM (src/pl-vmi.jl, manifest, inventory docs), 5d1fb8cdf TEST.

## Done
* src/pl-vmi.jl (before the `codeTable` marker): `H_SMALLINTW B_SMALLINTW L_SMALLINTW A_INTEGERW T_TRY_SMALLINTW T_SMALLINTW`
  (`f(word::Int)::Nothing`), `B_THROW()::Nothing`, `bvar_globalise(voffset::Int)::Nothing`; each has `# PORT: pl-vmi.c <name>` directly
  above it, a `# DIVERGES:` with the code reason, a docstring and a `return nothing` body (the `clear_unused_stack` form). `bvar_globalise`
  is a function in pl-vmi.jl, no run-loop code touched (the `bvar_cont` label is in pl-wam.jl inside the run loop, where a function cannot sit).
  `I_NOP` unchanged. port_check form checked by reading: lines 1322-1334 (definition of exactly the marker's name follows before the next
  marker), 524 (DIVERGES after a PORT), 631 (VM-INVENTORY-DRIFT: only names that are VM inventory rows count, `intersect(ported, vm.names)`,
  so `bvar_globalise`, a VMH helper, is no row).
* test/static_analysis_manifest.jl: `_manifest_vmiplan3()` (8 rows, `Tuple{Int}` / `Tuple{}`), splatted after `_manifest_g1gc6c(_M2)`.
* test/core_lang/test_vmiplan2_swipl.jl + cost rows 2.0 (pkgtest_costs.tsv, unit_costs.tsv), a GUESS.
* Mutants: none. The bodies are empty; the test pins existence, arity, return value and the unchanged `I_NOP` row.

## Hand-edited GENERATED blocks (must be confirmed at the gate)
`julia --project=. tools/port_check.jl --write-inventory` must run first in the Julia step and its diff to my hand edits must be empty or
accepted. What I edited, because `check` compares each block with its generator:
1. docs/port_inventory.md VM inventory, 7 rows (550, 575, 633, 688, 724, 847, 848) to `declared`.
2. docs/port_inventory.md coverage: `pl-vmi.jl` per-file row 224/0 -> 232/8 (8 new markers, 8 DIVERGES); `pl-vmi.c` row 224/235/111 -> 231/235/118
   (the 7 VMI() names credit; `bvar_globalise` is a `VMH(` name, not in `upstream_names`); total 3437/2027 -> 3444/2034.
3. docs/architecture.md R2 status: VM instructions 224/0/9 -> 231/0/2, total 682/59 -> 689/52, mermaid bar 9 -> 2, owner row REFUSED 15/7/8 -> 8/0/8.
   THE `which (first 8)` CELL of that REFUSED row is NOT right: I dropped the seven names and left `refusal the size ... , ... +7`; the generator
   will list all eight refusal rows. Regenerate, do not trust it.
4. docs/r2_owners.tsv: the 7 `vmi:` REFUSED rows removed (R2-OWNER-STALE would fire for a key that names no missing/refused row).
   `vmi:D_BREAK` and `vmi:S_THREAD_LOCAL` stay (still missing).

## Still to read at the gate
* Comments `no code yet: ... bvar_globalise` (src/pl-wam.jl:3836) and `no code yet: A_INTEGERW` (:6359) are left as written; a step-wait scan
  reads comments starting with no code yet, check that it does not now flag them.
* Hand-written statement in docs/architecture.md:8215 (`refused rows like H_SMALLINTW`) is prose, now slightly stale (no longer refused rows).
* Gates not run: fmt, check, per-file runs on the three term types (the test builds no term, but loads term_under_test.jl), pubscan result in the report.
* Absence-claim hook: it did not block.

## Daemons
None used. Lane clone ~/code/lk-lane-compplan1 idle after this step.
