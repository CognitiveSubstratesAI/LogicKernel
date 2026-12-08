# ORIGINAL: CLAB2's mutant list — no swipl-devel counterpart.
# tools/mutants/CLAB2.py — the mutation battery of CLAB2 (the pl-init.c and pl-atom.c class-B rows written on wip/lane-claB2):
# src/pl-init.jl `version`, `arch`, `opt_append`, `cleanupOptListP` (and their callers in `initDefaultOptions!` and `parseCommandLineOptions`),
# src/os/pl-prologflag.jl `PLARCH`, src/pl-atom.jl `sub_size`, `del_type_units`, `PL_blob_gc_released`, `considerAGCType`.
# Not covered: the pl-fli.c rows of the same lane (cons_functorv, PL_get_string; commit b11b2cdc4): a later list.
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as tools/mutants/DICT.py, LEFTROWS6.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`,
# optional `equivalent`.
# NOT RUN YET (written edit-only, 2026-12-08, NOTHING compiled or run): the KILLs are read off the rows of test/core_lang/test_lb7_swipl.jl (LB7:
# "version and arch", "opt_append and cleanupOptListP") and test/core_lang/test_atom_api_swipl.jl (AA: "per-type counters").
# Every `old` was counted EXACTLY once in its file at the wip/lane-claB2 tip by a python3 -I script (a text count, no Julia).
# RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# TARGETS (audit D-0238), grepped 2026-12-08: `sub_size`, `del_type_units`, `PL_blob_gc_released`, `considerAGCType` have no caller in src/ (the
# definitions only): only AA runs them. `version`/`arch` have no caller either: only LB7. `opt_append`/`cleanupOptListP` run in
# `initDefaultOptions!` (called by PL_initialise!, which test_lb7_swipl.jl and test_firstboot_swipl.jl run, and by the PL_global_data constructor,
# src/pl-setup.jl:688, i.e. by every test: but only an `o.goals`/`o.scriptFiles` reader can see a change, and those are LB7 and FB) and in
# `parseCommandLineOptions` (LB7, FB). `PLARCH` is also the `arch` flag's value (test_prolog_flag_swipl.jl). test/test_type_discipline.jl
# (the three term types) is in every list as DICT.py's.
# OPEN (verdict not decidable by reading): the dropped `Sflush(s)` of `version` and `arch` (CB2-V8, CB2-A3) is killed only if `Sopenmem` buffers
# the write until a flush (the LB7 helper no longer flushes the stream itself): a gate step must show it, else EQUIVALENT with the Sopenmem line.
LB7 = "test/core_lang/test_lb7_swipl.jl"
FB = "test/core_lang/test_firstboot_swipl.jl"
PF = "test/core_lang/test_prolog_flag_swipl.jl"
AA = "test/core_lang/test_atom_api_swipl.jl"
TT = "test/test_type_discipline.jl"
INIT = [LB7, FB, TT]
TARGETS = [LB7, FB, PF, AA]
PI = "src/pl-init.jl"
PA = "src/pl-atom.jl"
PFL = "src/os/pl-prologflag.jl"
MUTANTS = [
    # ── pl-init.c opt_append, cleanupOptListP ──
    dict(id="CB2-O1 opt_append puts the copy at the FRONT (KILL LB7 opt_append: `l == [\"a\", \"b\", \"c\"]`; the -g g1 -g g2 command line)", file=PI, targets=INIT,
         old="    push!(l, String(s))\n    return true\n",
         new="    pushfirst!(l, String(s))\n    return true\n"),
    dict(id="CB2-O2 opt_append answers false (KILL LB7 opt_append: `@test LK.opt_append(l, \"a\")`)", file=PI, targets=INIT,
         old="    push!(l, String(s))\n    return true\n",
         new="    push!(l, String(s))\n    return false\n"),
    dict(id="CB2-O3 opt_append pushes the string uncopied", file=PI, targets=INIT,
         old="    push!(l, String(s))\n    return true\n",
         new="    push!(l, s)\n    return true\n",
         equivalent="a `Vector{String}` converts on `push!` (`convert(String, ::SubString)` copies, a String is immutable in Julia): the row `src[1] = \"changed\"` replaces the element and cannot show an alias; src/pl-init.jl: opt_append"),
    dict(id="CB2-O4 cleanupOptListP leaves the list as it is (KILL LB7 opt_append and cleanupOptListP: `isempty(l)`; initDefaultOptions! rows)", file=PI, targets=INIT,
         old="    empty!(l)\n    return nothing\n",
         new="    nothing\n    return nothing\n"),
    dict(id="CB2-O5 cleanupOptListP drops one cell only (KILL LB7: the list held 4 cells, `isempty(l)`)", file=PI, targets=INIT,
         old="    empty!(l)\n    return nothing\n",
         new="    isempty(l) || pop!(l)\n    return nothing\n"),
    dict(id="CB2-D1 initDefaultOptions! keeps the script files (KILL LB7: `isempty(o.scriptFiles)` after the defaults)", file=PI, targets=INIT,
         old="    cleanupOptListP(o.scriptFiles)\n",
         new="    nothing\n"),
    dict(id="CB2-D2 initDefaultOptions! keeps the goals (KILL LB7: `o.goals == [\"g0\"]`, the stale goal stays first)", file=PI, targets=INIT,
         old="    cleanupOptListP(o.goals)\n",
         new="    nothing\n"),
    dict(id="CB2-D3 initDefaultOptions! appends the default goal only when there is none (KILL LB7: `o.goals == [\"g0\"]`, then `isempty(o.goals)`)", file=PI, targets=INIT,
         old="    goal === nothing || opt_append(o.goals, goal)      # opt_append(&GD->options.goals, systemDefaults.goal)\n",
         new="    goal !== nothing || opt_append(o.goals, goal)      # opt_append(&GD->options.goals, systemDefaults.goal)\n"),
    dict(id="CB2-D4 the -p option appends to the script files (KILL LB7 command-line row: `o2.search_paths == [\"a=b\"]`)", file=PI, targets=INIT,
         old="opt_append(o.search_paths, argv0[k])",
         new="opt_append(o.scriptFiles, argv0[k])"),
    dict(id="CB2-D5 the -l/-s option appends to the goals (KILL LB7 command-line row: `o2.scriptFiles == [\"s1.pl\", \"s2.pl\"]`)", file=PI, targets=INIT,
         old="opt_append(o.scriptFiles, argv0[k])",
         new="opt_append(o.goals, argv0[k])"),
    dict(id="CB2-D6 the -g option appends to the script files (KILL LB7 command-line row: `o2.goals == [\"g1\", \"g2\"]`)", file=PI, targets=INIT,
         old="opt_append(o.goals, argv0[k])",
         new="opt_append(o.scriptFiles, argv0[k])"),
    dict(id="CB2-D7 the -D option appends to the search paths (KILL LB7 command-line row: `o2.defines == [\"x=1\", \"y=2\"]`)", file=PI, targets=INIT,
         old="opt_append(o.defines, def)",
         new="opt_append(o.search_paths, def)"),
    # ── pl-init.c version, arch ──
    dict(id="CB2-V1 version prints the major as PLVERSION ÷ 1000 (KILL LB7 version: the whole line == \"SWI-Prolog version 10.1.20 for ...\")", file=PI, targets=[LB7, TT],
         old="            PLVERSION ÷ 10000, \".\", (PLVERSION ÷ 100) % 100, \".\", PLVERSION % 100,\n",
         new="            PLVERSION ÷ 1000, \".\", (PLVERSION ÷ 100) % 100, \".\", PLVERSION % 100,\n"),
    dict(id="CB2-V2 version prints the minor without the major's digits cut (`(PLVERSION ÷ 100) % 100` -> `PLVERSION % 100`) (KILL LB7 version: 10.20.20)", file=PI, targets=[LB7, TT],
         old="            PLVERSION ÷ 10000, \".\", (PLVERSION ÷ 100) % 100, \".\", PLVERSION % 100,\n",
         new="            PLVERSION ÷ 10000, \".\", PLVERSION % 100, \".\", PLVERSION % 100,\n"),
    dict(id="CB2-V3 version prints the minor as the patch's twin (`PLVERSION % 100` -> `(PLVERSION ÷ 100) % 100`) (KILL LB7 version: 10.1.1)", file=PI, targets=[LB7, TT],
         old="            PLVERSION ÷ 10000, \".\", (PLVERSION ÷ 100) % 100, \".\", PLVERSION % 100,\n",
         new="            PLVERSION ÷ 10000, \".\", (PLVERSION ÷ 100) % 100, \".\", (PLVERSION ÷ 100) % 100,\n"),
    dict(id="CB2-V4 version writes the `-` of the tag when there is none (KILL LB7 version: \"... 10.1.20 for \" has no hyphen)", file=PI, targets=[LB7, TT],
         old="            isempty(tag) ? \"\" : \"-\", tag,\n",
         new="            isempty(tag) ? \"-\" : \"\", tag,\n"),
    dict(id="CB2-V5 version says `on` for `for` (KILL LB7 version: the exact line; the live swipl row)", file=PI, targets=[LB7, TT],
         old="            \" for \", PLARCH, \"\\n\"\n",
         new="            \" on \", PLARCH, \"\\n\"\n"),
    dict(id="CB2-V6 version omits the newline (KILL LB7 version: `count(==('\\n'), ver_text) == 1` and the exact line)", file=PI, targets=[LB7, TT],
         old="            \" for \", PLARCH, \"\\n\"\n",
         new="            \" for \", PLARCH, \"\"\n"),
    dict(id="CB2-V7 version answers false (KILL LB7 version: `@test f(ld)` of the helper)", file=PI, targets=[LB7, TT],
         old="    Sflush(s)\n    return true\nend\n\n# PORT: pl-init.c arch",
         new="    Sflush(s)\n    return false\nend\n\n# PORT: pl-init.c arch"),
    dict(id="CB2-V8 version does not flush (KILL LB7 version: the helper reads the memory buffer without a flush of its own; UNVERIFIED, see OPEN in the header)", file=PI, targets=[LB7, TT],
         old="        s\n    )\n    Sflush(s)\n    return true\nend\n\n# PORT: pl-init.c arch",
         new="        s\n    )\n    return true\nend\n\n# PORT: pl-init.c arch"),
    dict(id="CB2-A1 arch omits the newline (KILL LB7 version and arch: `arch_text == PLARCH * \"\\n\"`)", file=PI, targets=[LB7, TT],
         old="    PutString(string(PLARCH, \"\\n\"), s)\n",
         new="    PutString(string(PLARCH), s)\n"),
    dict(id="CB2-A2 arch answers false (KILL LB7: `@test f(ld)` of the helper)", file=PI, targets=[LB7, TT],
         old="    PutString(string(PLARCH, \"\\n\"), s)\n    Sflush(s)\n    return true\n",
         new="    PutString(string(PLARCH, \"\\n\"), s)\n    Sflush(s)\n    return false\n"),
    dict(id="CB2-A3 arch does not flush (KILL LB7: as CB2-V8; UNVERIFIED, see OPEN in the header)", file=PI, targets=[LB7, TT],
         old="    PutString(string(PLARCH, \"\\n\"), s)\n    Sflush(s)\n    return true\n",
         new="    PutString(string(PLARCH, \"\\n\"), s)\n    return true\n"),
    dict(id="CB2-A4 PLARCH keeps the kernel name's case (`Linux`) (KILL LB7: `arch_text == string(Sys.ARCH, \"-\", lowercase(string(Sys.KERNEL)), \"\\n\")`, the live swipl --arch row; test_prolog_flag_swipl.jl `arch` flag)", file=PFL, targets=[LB7, PF, TT],
         old="const PLARCH = string(Sys.ARCH, \"-\", lowercase(string(Sys.KERNEL)))\n",
         new="const PLARCH = string(Sys.ARCH, \"-\", string(Sys.KERNEL))\n"),
    # ── pl-atom.c sub_size, del_type_units, PL_blob_gc_released, considerAGCType ──
    dict(id="CB2-B1 sub_size wraps below 0 (KILL AA sub_size: (3, 10) = 0, (0, 4) = 0, (15, 16) = 0)", file=PA, targets=[AA, TT],
         old="sub_size(cnt::Int, units::Int)::Int = cnt > units ? cnt - units : 0\n",
         new="sub_size(cnt::Int, units::Int)::Int = cnt - units\n"),
    dict(id="CB2-B2 sub_size tests the inverse order (KILL AA sub_size: (10, 3) = 7, (16, 15) = 1)", file=PA, targets=[AA, TT],
         old="sub_size(cnt::Int, units::Int)::Int = cnt > units ? cnt - units : 0\n",
         new="sub_size(cnt::Int, units::Int)::Int = cnt < units ? cnt - units : 0\n"),
    dict(id="CB2-B3 sub_size answers 1 where it clamps (KILL AA sub_size: (3, 10) = 0, (5, 5) = 0)", file=PA, targets=[AA, TT],
         old="sub_size(cnt::Int, units::Int)::Int = cnt > units ? cnt - units : 0\n",
         new="sub_size(cnt::Int, units::Int)::Int = cnt > units ? cnt - units : 1\n"),
    dict(id="CB2-B4 sub_size adds (KILL AA sub_size: (10, 3) = 7)", file=PA, targets=[AA, TT],
         old="sub_size(cnt::Int, units::Int)::Int = cnt > units ? cnt - units : 0\n",
         new="sub_size(cnt::Int, units::Int)::Int = cnt > units ? cnt + units : 0\n"),
    dict(id="CB2-B5 sub_size clamps at equality too (`>` -> `>=`)", file=PA, targets=[AA, TT],
         old="sub_size(cnt::Int, units::Int)::Int = cnt > units ? cnt - units : 0\n",
         new="sub_size(cnt::Int, units::Int)::Int = cnt >= units ? cnt - units : 0\n",
         equivalent="for cnt == units the true arm is cnt - units = 0, the same value as the false arm 0: src/pl-atom.jl:2385"),
    dict(id="CB2-B6 del_type_units counts a type WITHOUT a gc_margin (`!= 0` -> `== 0`) (KILL AA del_type_units: `plain.unregistered == 20`, `margin.unregistered == 5`)", file=PA, targets=[AA, TT],
         old="    reg.gc_margin != 0 && (reg.unregistered = sub_size(reg.unregistered, a.length))\n",
         new="    reg.gc_margin == 0 && (reg.unregistered = sub_size(reg.unregistered, a.length))\n"),
    dict(id="CB2-B7 del_type_units takes the units off without clamping (KILL AA del_type_units: `margin.unregistered == 0` after 5 - 15)", file=PA, targets=[AA, TT],
         old="    reg.gc_margin != 0 && (reg.unregistered = sub_size(reg.unregistered, a.length))\n",
         new="    reg.gc_margin != 0 && (reg.unregistered = reg.unregistered - a.length)\n"),
    dict(id="CB2-B8 del_type_units takes one unit too many (KILL AA del_type_units: 20 - 15 = 5)", file=PA, targets=[AA, TT],
         old="    reg.gc_margin != 0 && (reg.unregistered = sub_size(reg.unregistered, a.length))\n",
         new="    reg.gc_margin != 0 && (reg.unregistered = sub_size(reg.unregistered, a.length + 1))\n"),
    dict(id="CB2-B9 PL_blob_gc_released takes the units off a still referenced atom (`== 0` -> `!= 0`) (KILL AA PL_blob_gc_released: the reference-count-0 row gives 5, the referenced row keeps 5)", file=PA, targets=[AA, TT],
         old="    ATOM_REF_COUNT(a.references) == 0 && del_type_units(reg, a)\n",
         new="    ATOM_REF_COUNT(a.references) != 0 && del_type_units(reg, a)\n"),
    dict(id="CB2-B10 PL_blob_gc_released never takes the units off (KILL AA PL_blob_gc_released: `r.unregistered == 5` after the unreferenced atom)", file=PA, targets=[AA, TT],
         old="    ATOM_REF_COUNT(a.references) == 0 && del_type_units(reg, a)\n",
         new="    ATOM_REF_COUNT(a.references) == 0 && nothing\n"),
    dict(id="CB2-B11 PL_blob_gc_released keeps the space (KILL AA PL_blob_gc_released: `r.space == 25`)", file=PA, targets=[AA, TT],
         old="    reg.space = sub_size(reg.space, a.length)\n",
         new="    reg.space = reg.space\n"),
    dict(id="CB2-B12 PL_blob_gc_released takes the space off without clamping (KILL AA PL_blob_gc_released: `r.space == 0` after 10 - 15)", file=PA, targets=[AA, TT],
         old="    reg.space = sub_size(reg.space, a.length)\n",
         new="    reg.space = reg.space - a.length\n"),
    dict(id="CB2-B13 considerAGCType ignores the table's margin (drops `atoms.margin != 0 &&`) (KILL AA considerAGCType: `atoms.margin = 0` row is false)", file=PA, targets=[AA, TT],
         old="    atoms.margin != 0 && reg.gc_margin != 0 && reg.unregistered >= reg.non_garbage + reg.gc_margin\n",
         new="    reg.gc_margin != 0 && reg.unregistered >= reg.non_garbage + reg.gc_margin\n"),
    dict(id="CB2-B14 considerAGCType ignores the type's gc_margin (drops `reg.gc_margin != 0 &&`) (KILL AA considerAGCType: the type with no gc_margin and 100 units is false)", file=PA, targets=[AA, TT],
         old="    atoms.margin != 0 && reg.gc_margin != 0 && reg.unregistered >= reg.non_garbage + reg.gc_margin\n",
         new="    atoms.margin != 0 && reg.unregistered >= reg.non_garbage + reg.gc_margin\n"),
    dict(id="CB2-B15 considerAGCType wants the units strictly above the threshold (`>=` -> `>`) (KILL AA considerAGCType: 7 >= 2 + 5 is true)", file=PA, targets=[AA, TT],
         old="    atoms.margin != 0 && reg.gc_margin != 0 && reg.unregistered >= reg.non_garbage + reg.gc_margin\n",
         new="    atoms.margin != 0 && reg.gc_margin != 0 && reg.unregistered > reg.non_garbage + reg.gc_margin\n"),
    dict(id="CB2-B16 considerAGCType subtracts the margin (KILL AA considerAGCType: 6 < 2 + 5 is false)", file=PA, targets=[AA, TT],
         old="    atoms.margin != 0 && reg.gc_margin != 0 && reg.unregistered >= reg.non_garbage + reg.gc_margin\n",
         new="    atoms.margin != 0 && reg.gc_margin != 0 && reg.unregistered >= reg.non_garbage - reg.gc_margin\n"),
    dict(id="CB2-B17 considerAGCType ignores the type's non_garbage (KILL AA considerAGCType: 6 >= 5 would be true, the row expects false)", file=PA, targets=[AA, TT],
         old="    atoms.margin != 0 && reg.gc_margin != 0 && reg.unregistered >= reg.non_garbage + reg.gc_margin\n",
         new="    atoms.margin != 0 && reg.gc_margin != 0 && reg.unregistered >= reg.gc_margin\n"),
]
