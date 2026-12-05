# SURGE-S3 handoff (src/pl-init.c class A, 10 queue rows)

Branch wip/surge-s3 off origin/main 6ef672048. Edit-only: nothing was run. Pin: swipl-devel 18168e629eab.

## Ported (src/pl-init.jl, markers `# PORT: pl-init.c <name>`)
- `find_longopt(opt, argv)` (argc/argv one vector; answer: text after `--` or `nothing`), `is_boot_session(argv)`,
  `remove_trailing_whitespace(s)` (returns the cut string; `char` is signed on the pin's x86-64: bytes >= 0x80 are cut, as in C),
  `match_abi_version(required, match)` + the four `BAD_HOME_*` constants, `is_hash_bang_file(s)` (PrologPath, Sopen_file, Sgetc),
  `replace_extension(path, ext)` (returns the new name), `getVarFromStream(s)` (answer `(name, value)` or `nothing`).
- `PL_is_initialised(gd)` -> `(initialised, argc, argv)`. `GD->initialised` is the new field `gd.cmdline.initialised`
  (pl_cmdline_t, src/pl-global.jl, @kwdef default false), set by `PL_initialise_tail!` where pl-init.c:1667 sets it;
  the old DIVERGES (2) of `PL_initialise_tail!` ("not stored") is updated.

## Already exists
None of the ten rows (CODEMAP has no pl-init row; capability_search does not cover LogicKernel; git log -S"PORT: pl-init.c <name>"
over all refs and a name search of src found nothing). Other pl-init.c functions already in src/pl-init.jl were left as they were.

## Blocked
- `abi_version`: the string `swipl-abi-%d-%d-%08x-%08x` needs `PL_FLI_VERSION` (2), `PL_QLF_LOADVERSION` (68; the kernel has
  neither constant), `GD->foreign.signature` (the `signonly` pass of `initBuildIns`, pl-ext.c:328, `predicate_signature`: the kernel's
  `initBuildIns!` has no such pass and its predicate set is its own) and `VM_SIGNATURE` (hash of the VM synopsis made by mkvmi.c: the
  kernel has none). Inventing the numbers would make the key meaningless. The `abi_version` Prolog flag (pl-prologflag.jl:49) is
  blocked on dicts as before. `check_home`, `print_abi_version` (not in this queue) need this row.
- `PL_set_resource_db_mem`: needs `zip_open_archive_mem` and `GD->resources.DB`; the kernel has no zip reader (src/pl-zip.jl: `zipper` is
  an empty struct, no archive can be opened) and no `resources` record.

## Manifest / docs
test/static_analysis_manifest.jl: `PL_is_initialised` in `_manifest_lb7(T)` (`Tuple{GD}`), the seven string/stream helpers in
`_MANIFEST_LB7_FREE`, all `must_not_allocate=false`. docs/architecture.md: the `src/pl-init.jl` row names the new functions.

## Test file
test/core_lang/test_pl_init_class_a_swipl.jl (header `# TERM TYPES PER CHUNK: ALL — src/pl-init.jl`; model: test_lb7_swipl.jl). Every
expected value is hand-written from the C (the functions are static; swipl cannot be asked), each row names its C lines. Two rows pin
as-is oddities: `find_longopt("home", ["--homex"]) == "homex"` (optcmp only asks that `opt` is used up) and the signed-`char` cut in
`remove_trailing_whitespace("é") == ""`.

## First-run risks
- `pl_cmdline_t` changed (one field): the warm daemon restarts by itself; `gd_template` digests/copies of the database should cover
  the new Bool field generically (not checked); `Core.kwcall` manifest row of `pl_cmdline_t` is unchanged.
- `Sopen_string` on an empty text (size 0) in the getVarFromStream rows; `Sclose` of that string stream.
- `reinterpret(Int8, ::UInt8)` in `remove_trailing_whitespace` (JET/Aqua should accept it; the manifest row is `false`).
- `LK.PATH_MAX` referenced by the long-name row of the test (the constant `PrologPath` uses).
- docs/port_inventory.md generated rows (pl-init.c markers) need `julia --project=. tools/port_check.jl --write-inventory`; not hand-edited.
- the test file is new: a `test/pkgtest_costs.tsv` row is not added (the gate runs it by tools/pkgtest_way.sh).

## Gate order left
tools/warm.sh fmt; tools/warm.sh check; the test file on three term types; test/test_type_discipline.jl; port_check --write-inventory;
tools/pkgtest_way.sh test/core_lang/test_pl_init_class_a_swipl.jl.
