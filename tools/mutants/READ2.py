# ORIGINAL: READ2's mutant list - a test tool with no twin in swipl-devel.
# S12B: the six rows of truePrologFlagNoLD, varInfo, clear_term_stack and ensureSpaceForTermRefs are left out (those helpers are SURGE-S10 or pl-write.jl code whose text differs: no `old` matched).
# tools/mutants/READ2.py - the mutation battery of READ2 (pl-read.c: truePrologFlagNoLD, varInfo, unify_ptr_location, clear_term_stack,
# readValHandleConst, ensureSpaceForTermRefs, discard_pframe, read_blob_arg, initCharConversion, pl_char_conversion,
# pl_current_char_conversion; pl-ctype.c: mkctype and the thirteen f_is_* it defines), run ONCE, in CI (.github/workflows/mutation.yml;
# locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as REC2.py): `id`, `file`, `old` (must occur EXACTLY once), `new`,
# optional `equivalent` and `targets`. UNTESTED, nothing compiled: verdicts are the battery's.
# Every `old` was checked to occur exactly once in its file at the wip/read2 head (a text count, no Julia).
# Killed by the testsets of test/core_text/test_read_helpers.jl (named in each id's KILL as the testset's function names).
# TARGETS (audit D-0238): the files that exercise the mutated code. test_read_helpers.jl calls the helpers directly; the reader files reach
# varInfo, readValHandleConst, clear_term_stack, ensureSpaceForTermRefs, discard_pframe and unify_ptr_location through read_term and
# the syntax-error paths; the two ctype files reach the f_is_* tests through char_type/2 and code_type/2.
# UNREACHABLE / EQUIVALENT notes:
#  - discard_pframe (src/pl-read.jl) has no behaviour here (no atom locks): it has no mutant.
#  - read_blob_arg is reached by a read since BLOB-READ-1 (the dead blob `<t>(a, b)`): test_blob_dead_swipl.jl and the reader files kill its rows too;
#    test_read_helpers.jl calls it directly.
#  - PICK-S12 rows: READ2-FL* (truePrologFlagNoLD_read) and READ2-DOT* (SkipAtomIdCont's allow_dot_in_atom path) are killed by the `SkipAtomIdCont /
#    truePrologFlagNoLD` testset and the `allow_dot_in_atom == swipl` rows of test_read_term_swipl.jl.
#  - TEST GAP: the registration of char_conversion/2 and current_char_conversion/2 in `foreigns` (src/pl-ext.jl) is not run by any test
#    of this lane (no Prolog-level call): a mutant of its flags would die only in a test that calls them through the engine.
#  - pl_current_char_conversion's `ctx = PL_foreign_context(h)` has no mutant: a context of 0 on every redo loops for ever.
T_READ = [
    "test/core_text/test_read_helpers.jl",
    "test/core_text/test_read.jl",
    "test/core_text/test_reader_cells.jl",
    "test/core_text/test_read_term_swipl.jl",
    "test/core_text/test_read_stream_swipl.jl",
    "test/core_text/test_syntax.jl",
    "test/core_text/test_blob_dead_swipl.jl",
    "test/core_text/test_canonical_readatom_swipl.jl",
]
T_CC = [
    "test/core_text/test_read_helpers.jl",
    "test/core_text/test_blob_dead_swipl.jl",
]
T_CT = [
    "test/core_text/test_read_helpers.jl",
    "test/core_text/test_char_type_swipl.jl",
    "test/core_text/test_ctype_text_swipl.jl",
]
TARGETS = T_READ + T_CT[1:]                    # the baseline's (mutate_ci.py plan reads TARGETS)
R = "src/pl-read.jl"
C = "src/os/pl-ctype-pred.jl"
MUTANTS = [
    # --- the eight helpers ---
    dict(id="READ2-UL1 unify_ptr_location: the location is taken of the next index (KILL unify_ptr_location)", file=R, targets=T_READ,
         old="    pos = ptr_to_location(here, rd)\n    return unify_location(pos, rd)",
         new="    pos = ptr_to_location(here + 1, rd)\n    return unify_location(pos, rd)"),
    dict(id="READ2-RC1 readValHandleConst: the entry is not cleared (KILL readValHandleConst `== LK.word(0)`)", file=R, targets=T_READ,
         old="    ld.slots[term + 1] = word(0)                    # setVar(*valTermRef(term))\n    return w",
         new="    return w"),
    dict(id="READ2-RC2 readValHandleConst: the entry is cleared to a value, not an unbound cell (KILL readValHandleConst)", file=R, targets=T_READ,
         old="    ld.slots[term + 1] = word(0)                    # setVar(*valTermRef(term))\n    return w",
         new="    ld.slots[term + 1] = consInt(Int64(0))\n    return w"),
    dict(id="READ2-RB1 read_blob_arg: the argument stops at `,` only (KILL read_blob_arg `req.stop`)", file=R, targets=T_CC,
         old="    req.stop = \",)\"\n    req.maxpri = 999\n    req.positions = 0",
         new="    req.stop = \",\"\n    req.maxpri = 999\n    req.positions = 0"),
    dict(id="READ2-RB2 read_blob_arg: the priority is 1000 (KILL read_blob_arg `req.maxpri`)", file=R, targets=T_CC,
         old="    req.maxpri = 999\n    req.positions = 0\n    return CTR_SUB",
         new="    req.maxpri = 1000\n    req.positions = 0\n    return CTR_SUB"),
    dict(id="READ2-RB3 read_blob_arg: positions are asked for (KILL read_blob_arg `req.positions`)", file=R, targets=T_CC,
         old="    req.positions = 0\n    return CTR_SUB",
         new="    req.positions = 1\n    return CTR_SUB"),
    # --- char conversion ---
    dict(id="READ2-IC1 initCharConversion: a slot holds the next character (KILL initCharConversion `== collect(-1:255)`)", file=R, targets=T_CC,
         old="        table[i + 2] = i\n",
         new="        table[i + 2] = i + 1\n"),
    dict(id="READ2-IC2 initCharConversion: EOF's slot is not filled (KILL initCharConversion: the table started at -7)", file=R, targets=T_CC,
         old="    for i in -1:255\n        table[i + 2] = i",
         new="    for i in 0:255\n        table[i + 2] = i"),
    dict(id="READ2-IC3 initCharConversion: character 255's slot is not filled (KILL initCharConversion: the table started at -7)", file=R, targets=T_CC,
         old="    for i in -1:255\n        table[i + 2] = i",
         new="    for i in -1:254\n        table[i + 2] = i"),
    dict(id="READ2-CC1 pl_char_conversion: the slot written is the previous character's (KILL char_conversion/2 sets one slot)", file=R, targets=T_CC,
         old="char_conversion_table[cin + 2] = cout",
         new="char_conversion_table[cin + 1] = cout"),
    dict(id="READ2-CC2 pl_char_conversion: character 0 is ignored (KILL char_conversion/2 `0 -> 1`)", file=R, targets=T_CC,
         old="    if 0 <= cin <= 255\n        _query_gd(ld)",
         new="    if 0 < cin <= 255\n        _query_gd(ld)"),
    dict(id="READ2-CC3 pl_char_conversion: character 255 is ignored (KILL char_conversion/2 `255 -> 20013`)", file=R, targets=T_CC,
         old="    if 0 <= cin <= 255\n        _query_gd(ld)",
         new="    if 0 <= cin < 255\n        _query_gd(ld)"),
    dict(id="READ2-CC4 pl_char_conversion: a code above 255 writes (KILL char_conversion/2 `300` row: BoundsError)", file=R, targets=T_CC,
         old="    if 0 <= cin <= 255\n        _query_gd(ld)",
         new="    if 0 <= cin\n        _query_gd(ld)"),
    dict(id="READ2-CU1 pl_current_char_conversion: a bound In above 255 reads the table (KILL current_char_conversion/2 `300`: BoundsError)", file=R, targets=T_CC,
         old="            conv = 0 <= cin <= 255 ? table[cin + 2] : cin",
         new="            conv = table[cin + 2]"),
    dict(id="READ2-CU2 pl_current_char_conversion: a bound In answers itself (KILL current_char_conversion/2 reads it back: a -> b)", file=R, targets=T_CC,
         old="            conv = 0 <= cin <= 255 ? table[cin + 2] : cin",
         new="            conv = cin"),
    dict(id="READ2-CU3 pl_current_char_conversion: a cut call fails (KILL the FRG_CUTTED row)", file=R, targets=T_CC,
         old="    else                                                    # FRG_CUTTED\n        return FTRUE\n    end\n\n    fid = PL_open_foreign_frame(ld)",
         new="    else                                                    # FRG_CUTTED\n        return FFALSE\n    end\n\n    fid = PL_open_foreign_frame(ld)"),
    dict(id="READ2-CU4 pl_current_char_conversion: the enumeration stops at 254 (KILL the enumeration's 256 answers)", file=R, targets=T_CC,
         old="    while ctx < 256\n        if PL_unify_char(ld, t_in, ctx, :char)",
         new="    while ctx < 255\n        if PL_unify_char(ld, t_in, ctx, :char)"),
    dict(id="READ2-CU5 pl_current_char_conversion: the next context skips a character (KILL the enumeration's `first.(seen) == 0:255`)", file=R, targets=T_CC,
         old="return PL_retry(ctx + 1)                        # ForeignRedoInt(ctx+1)",
         new="return PL_retry(ctx + 2)                        # ForeignRedoInt(ctx+1)"),
    dict(id="READ2-CU6 pl_current_char_conversion: the enumerated Out is the previous slot (KILL the enumeration's `q -> Q`)", file=R, targets=T_CC,
         old="PL_unify_char(ld, t_out, table[ctx + 2], :char)",
         new="PL_unify_char(ld, t_out, table[ctx + 1], :char)"),
    dict(id="READ2-CU7 pl_current_char_conversion: Out is not unified in the enumeration (KILL the enumeration's `(q, Q)` pair)", file=R, targets=T_CC,
         old="        if PL_unify_char(ld, t_in, ctx, :char) &&\n            PL_unify_char(ld, t_out, table[ctx + 2], :char)",
         new="        if PL_unify_char(ld, t_in, ctx, :char)"),
]
# --- mkctype: each class takes the NEXT class's mask (every pair differs on an ASCII code the battery tests) ---
_CLASSES = ["alnum", "alpha", "blank", "cntrl", "digit", "eol", "graph", "lower", "print", "punct", "space", "sterm", "upper"]
for _i, _n in enumerate(_CLASSES):
    _m = _CLASSES[(_i + 1) % len(_CLASSES)].upper()
    _u = _n.upper()
    _mask = f"Int(PL_CTYPE_{_u})" if _n == "space" else f"PL_CTYPE_{_u}"
    MUTANTS.append(dict(
        id=f"READ2-MK-{_n} mkctype: f_is_{_n} tests the mask of {_CLASSES[(_i + 1) % len(_CLASSES)]} (KILL mkctype `(PL_ctype_flags & mask) != 0`)",
        file=C, targets=T_CT,
        old=f"f_is_{_n}(chr::Int)::Bool = (Int(PL_ctype_flags(chr)) & {_mask}) != 0\n",
        new=f"f_is_{_n}(chr::Int)::Bool = (Int(PL_ctype_flags(chr)) & Int(PL_CTYPE_{_m})) != 0\n"))
MUTANTS.append(dict(
    id="READ2-FL1 truePrologFlagNoLD_read: no flag is ever set (KILL the SkipAtomIdCont testset: `a.b.c` with allow_dot_in_atom)", file=R, targets=T_READ,
    old="truePrologFlagNoLD_read(ld::PL_local_data, flag::Integer)::Bool = truePrologFlag(ld, flag)",
    new="truePrologFlagNoLD_read(ld::PL_local_data, flag::Integer)::Bool = false"))
MUTANTS.append(dict(
    id="READ2-FL2 truePrologFlagNoLD_read: every flag is set (KILL the SkipAtomIdCont testset: the flag clear rows)", file=R, targets=T_READ,
    old="truePrologFlagNoLD_read(ld::PL_local_data, flag::Integer)::Bool = truePrologFlag(ld, flag)",
    new="truePrologFlagNoLD_read(ld::PL_local_data, flag::Integer)::Bool = true"))
MUTANTS.append(dict(
    id="READ2-DOT1 SkipAtomIdCont: the flag is not consulted (KILL the SkipAtomIdCont testset: flag clear, `a.b.c` stops at 2)", file=R, targets=T_READ,
    old="if chr == Int('.') && truePrologFlagNoLD_read(ld, PLFLAG_DOT_IN_ATOM)",
    new="if chr == Int('.')"))
MUTANTS.append(dict(
    id="READ2-DOT2 SkipAtomIdCont: a `.` stays in whatever follows it (KILL the `a.` and `a. b` rows)", file=R, targets=T_READ,
    old="                if PlIdContW(chr)\n                    inp = s\n                    continue\n",
    new="                if true\n                    inp = s\n                    continue\n"))
MUTANTS.append(dict(
    id="READ2-DOT3 SkipAtomIdCont: the character kept is a `,` not a `.` (KILL the `a.b.c` rows)", file=R, targets=T_READ,
    old="if chr == Int('.') && truePrologFlagNoLD_read(ld, PLFLAG_DOT_IN_ATOM)",
    new="if chr == Int(',') && truePrologFlagNoLD_read(ld, PLFLAG_DOT_IN_ATOM)"))
