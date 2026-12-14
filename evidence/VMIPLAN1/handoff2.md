# VMIPLAN2 handoff (piece H, comment-only; base d8f5a86cd, wip/compplan1)

No Julia process, no push, no daemon. Code commit: 57b0caa0c (src/pl-wam.jl, src/pl-vmi.jl: comments only, 19 insertions, 10 deletions).

## Done
* The `vmi_builtin` comments now say the flag is an ordinary Prolog flag (`set_prolog_flag/2` sets it, `debug/0` clears it):
  `_slow_unify` (pl-wam.jl ~1916), `TYPE_TEST` DIVERGES, `B_EQ_VV`, `C_FASTCOND`, `I_FAIL`, `A_ADD_FC`.
  (`B_EQ_VC`, `I_TRUE`, `I_VAR` comments name no clearer: unchanged.)
* `B_UNIFY_VV`: the stale `no code yet: CHECK_WAKEUP` line is a plain comment pointing at the `ALERT_WAKEUP -> check_wakeup` test below it.
* pl-vmi.jl (after the NOT EMITTED block): a prose note for `I_NOP` (declared, stepped over by `stepPC`, no emit, no `VMI_RUN` entry),
  `B_THROW` (undeclared, throw/1 compiles as a call), `bvar_globalise` (no label, cells), and the six `*W` instructions.

## Why no `# PORT:` marker and no no-op function (DESIGN QUESTION 1)
plan.md section 3 piece H says the markers "clear the entries the marker-scanning tools count without a code change". tools/port_check.jl
does not allow that: a `# PORT:` line must be followed, before the next marker, by a definition (or a `@label`) of exactly that name
(lines 1322-1334: MARKER-ORPHAN / DEF-MISMATCH), a `# DIVERGES:` line with no PORT above it is DIVERGES-ORPHAN (line 524), and every
marker of pl-vmi.c must also appear as `declared` in docs/port_inventory.md's generated VM inventory (VM-INVENTORY-DRIFT, line 631).
So a bare marker would turn `check` red. The brief allows a definition only where the plan says port_check needs one; the plan says
the opposite, so I wrote prose and stopped. Options:
 (a) leave it (what is committed): the 9 names stay uncounted by the marker scan; zero risk.
 (b) the `clear_unused_stack` precedent for 8 names (`H_SMALLINTW`, `B_SMALLINTW`, `L_SMALLINTW`, `A_INTEGERW`, `T_TRY_SMALLINTW`,
     `T_SMALLINTW`, `B_THROW`, `bvar_globalise`; `I_NOP` already has its marker and `const`): a `# PORT:` + `# DIVERGES:` + no-op function
     each in pl-vmi.jl, one manifest row each in test/static_analysis_manifest.jl (like line 5482), the VM inventory cell
     (docs/port_inventory.md rows 550, 575, 633, 688, 724, 847, 848) turned to `declared` by `port_check.jl --write-inventory`, and a
     small test file test/core_lang/test_vmiplan2_swipl.jl (a function of each name exists and returns nothing). This needs a Julia run
     (inventory regeneration, fmt, check, three term types), so it is a Julia-lane step. A `*W` function of the same name as an opcode
     constant is no clash (the constants are not declared for them). Cost row guess: 2 s.
 Recommendation: (b), as one Sonnet step with a daemon, after the Opus-gated pieces A-C do not conflict (they edit other labels).
 The `bvar_globalise` marker would sit after `bvar_cont` as a function, not as a label: a label there is run-loop code.

## Left
Pieces A-G need the Opus word (plan.md section 3): the first is A (ten labels, three GD fields, bench). Nothing else of H.

## Gates not run (edit-only)
fmt, check, per-file runs, pubscan: pubscan of d8f5a86cd..HEAD is in the report. Comment-only change: a changed comment is read by
`tools/port_check.jl`'s step-wait scan only where it starts with DIVERGES or no code yet; the ones edited keep their start, the
B_UNIFY_VV line no longer starts a marker (its sibling `# DIVERGES:` line stays).

## Daemons
No daemon used. The lane clone ~/code/lk-lane-compplan1 is idle.
