# CLAATOM state (class-A rows of pl-atom.c, D-1304 (2)c / D-1305). Branch wip/cla-atom, worktree ~/code/lk-cla-atom.
Pin 18168e62. Edit-only: NOTHING RUN.

## Row decisions (queue class A, 10 rows)
- `$atom_references`: port (pl-fli.jl, FRG-less PRED_IMPL in PL_predicates_from_atom) -- piece 3.
- `AGC_wanted`: BLOCKED on `GD->atoms.non_garbage`, `type->gc_margin`/`unregistered`/`non_garbage` (PL_blob_t is an immutable Julia value without them; atoms_t has no `non_garbage`, see pl-atom.jl atoms_t comment).
- `PL_agc_hook`: BLOCKED on `GD->atoms.gc_hook` field and `PL_agc_hook_t` type.
- `atom_space`: port (pl-atom.jl) -- piece 1; wiring into swi_statistics = piece 5 (separate commit).
- `compareMatch`: BLOCKED on `struct match`/`Match` (atom-completion's, with `$atom_completions`, B) and on a strcmp over atom names.
- `is_identifier_text`: port (src/os/pl-text.jl: needs PL_chars_t, loaded after pl-atom.jl) -- piece 4.
- `is_volatile_atom`: port (pl-atom.jl) -- piece 1.
- `pl_atom_hashstat`: port (pl-fli.jl + `$atom_hashstat/2` in `foreigns`, pl-ext.c:167) -- piece 2.
- `releaseReservedAtoms`: BLOCKED on `LD->atoms.reserved` (per-thread batch slot reservation, ATOM_RESERVE_BATCH, owner ATOM1: reserveAtom here reserves one slot at a time).
- `tracking`: NEEDS A RULING: compiled only under O_DEBUG_ATOMGC (cmake Debug builds: BuildType.cmake:135; the release reference swipl has none), and needs `t_tracking`, `atomLogFd` and `track_atom/2` (B) which do not exist.
