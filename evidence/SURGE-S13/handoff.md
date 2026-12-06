# SURGE-S13 handoff (src/os/pl-os.c class A, 10 queue entries)

Branch wip/surge-s13 off origin/main 6ef672048. Edit-only: nothing was run. Piece 1 (code, manifest rows, architecture row) is 09eb011b5;
piece 2 is the test file test/core_lang/test_os_class_a_swipl.jl (header TERM TYPES PER CHUNK: ALL).

## Ported (src/os/pl-os.jl, new block at the end)
- `Getenv(name, len)` (returns the value or `nothing`; `len` is the buffer size upstream copies into).
- `matchName(e, name)` (returns the value text after `=`, "" at the end of e, `nothing` for NULL).
- `clock_jitter(ld, t)` (ported, NOT applied: `CpuTime`/`WallTime` take no local data; their DIVERGES comments say so).
- `ResetStdin(ld)` (Sinput = `Suser_input(ld)`; saves the function set in `gd.os_org_terminal` the first time).
- `ctty_state` (struct, no `tio`) and `close_ctty(state)`; `free_tmp_symbol(name, value)`; `dir_key(name, size)`;
  `lookupCanonicalDirFromId(gd, ::StatStruct)`.
- Database fields (STRUCT CHANGE, the warm daemon restarts): `os_dir_table::canonical_dir_table` (types `CanonicalDir`,
  `canonical_dir_table` in src/pl-global.jl) and `os_org_terminal::Union{Nothing,IOFUNCTIONS}`; constructor args in src/pl-setup.jl.
- test/test_type_discipline.jl: "os/pl-os.jl ccall" 4 -> 5 (`close` in close_ctty).

## Out of scope: Windows
isDriveRelativePath, isNetBIOSChar.

## Already exists
none of the ten (no marker on main or any ref: `git log --all -S"PORT: pl-os.c <name>"` empty for each). `Getenv` is related to
`getenv3` (src/os/pl-os.jl, the Y1 port), which stays.

## Blocked on / not wired
- `clock_jitter` is not called by `CpuTime`/`WallTime` (they have no `ld`; changing their signatures touches statistics/2 and get_time/1).
- `dir_key`/`lookupCanonicalDirFromId` are the lookup half of the O_CANONICALISE_DIRS table; `createCanonicalDir`, `canonicaliseDir`
  and the callers stay unwritten (not in this row list).
- `matchName` is upstream's non-HAVE_SETENV branch (Linux uses setenv); ported as a pure function only.

## First-run risks
- GD struct change (two fields) and the positional constructor in src/pl-setup.jl: `copy_global_data` is generated from the fields.
- manifest: constructor rows `(LK.ctty_state, Tuple{}, false)` and `(LK.canonical_dir_table, Tuple{}, false)` are a guess at how
  the gate wants default constructors; `CanonicalDir`'s 5-argument constructor has no row.
- test_type_discipline.jl counts `ccall` sites per file: expected 5 in os/pl-os.jl.
- the test: `fcntl` is declared non-variadic; swipl row runs only when `swipl` is on the PATH.
- docs/port_inventory.md rows are generated: `julia --project=. tools/port_check.jl --write-inventory` is the gate's.

## First-run command order
tools/warm.sh fmt; tools/warm.sh check; the test file on three term types; test/test_type_discipline.jl; the manifest;
port_check --write-inventory; tools/pkgtest_way.sh test/core_lang/test_os_class_a_swipl.jl.
