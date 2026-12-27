# ORIGINAL: S13ENC2's mutant list: no swipl-devel counterpart.
# Mutation battery of the callers that take or make a text as REP_FN / REP_MB, and of the other rows of S13ENC2. Format:
# tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off the tests, none observed.
F = "src/os/pl-files.jl"
FN = ["test/core_lang/test_fli_api1_cells.jl", "test/files/test_lb2b_swipl.jl", "test/files/test_iri_hook_swipl.jl"]
BS = ["test/core_lang/test_s2a_swipl.jl"]
TM = ["test/files/test_tmp_files_swipl.jl"]
TARGETS = FN + BS + TM
MUTANTS = [
    dict(id="S13ENC2-F1 get_file_name takes no REP_FN (KILL: C-locale row, ISO Latin-1 names the file)", file=F, targets=FN,
         old="    (flags & (REP_UTF8 | REP_MB)) == 0 && (chflags |= REP_FN)\n", new=""),
    dict(id="S13ENC2-F2 get_file_name adds REP_FN whatever the flags (KILL: the REP_UTF8 Latin-1 byte row)", file=F, targets=FN,
         old="(flags & (REP_UTF8 | REP_MB)) == 0 && (chflags |= REP_FN)", new="(chflags |= REP_FN)"),
    dict(id="S13ENC2-F3 _unify_atom_chars reads the name as ISO Latin-1 (KILL: the unify row)", file=F, targets=FN,
         old="PL_unify_chars(ld, t, PL_ATOM | Int(REP_FN), -1, codeunits(s))",
         new="PL_unify_chars(ld, t, PL_ATOM, -1, codeunits(s))"),
    dict(id="S13ENC2-G1 utf8_exists_file takes the name as it is (KILL: C-locale row, the file is found)", file="src/os/pl-glob.jl", targets=FN,
         old="return fn !== nothing && AccessFile(fn, ACCESS_EXIST)",
         new="return AccessFile(name, ACCESS_EXIST)"),
    dict(id="S13ENC2-G2 utf8_opendir takes the name as it is (KILL: C-locale row, the directory is read)", file="src/os/pl-glob.jl", targets=FN,
         old="(PL_canonicalise_text(txt) == 1 && PL_mb_text(txt, UInt32(REP_FN))) || return nothing",
         new="PL_canonicalise_text(txt) == 1 || return nothing"),
    dict(id="S13ENC2-S1 pl-sys.c takes no REP_FN (KILL: C-locale _sys_chars row)", file="src/pl-sys.jl", targets=FN,
         old="CVT_ALL | REP_FN | CVT_EXCEPTION", new="CVT_ALL | CVT_EXCEPTION"),
    dict(id="S13ENC2-O1 $cmd_option_val reads the value as ISO Latin-1 (KILL: non-ASCII option row)", file="src/pl-prims.jl", targets=FN,
         old="PL_unify_chars(\n                    ld, val, PL_ATOM | Int(REP_FN), -1, codeunits(v::String)\n                )",
         new="PL_unify_chars(\n                    ld, val, PL_ATOM, -1, codeunits(v::String)\n                )"),
    dict(id="S13ENC2-B1 S__setbuf drops what does not fit without seeking back (KILL: buffer_size(4) row)", file="src/os/pl-stream.jl", targets=BS,
         old="newpos, errnum = S_seek64(s, Int64(size - buffered), SIO_SEEK_CUR)",
         new="newpos, errnum = (Int64(0), 0)"),
    dict(id="S13ENC2-Q1 compileFile reads its path as ISO Latin-1 (KILL: C-locale compileFile row)", file="src/pl-qlf.jl", targets=FN,
         old="PL_ATOM | Int(REP_MB), -1, codeunits(path)", new="PL_ATOM, -1, codeunits(path)"),
    dict(id="S13ENC2-Q2 qlfError reads its file as ISO Latin-1 (KILL: C-locale qlfError row)", file="src/pl-qlf.jl", targets=FN,
         old="PL_ATOM | Int(REP_FN), -1, codeunits(file)", new="PL_ATOM, -1, codeunits(file)"),
    dict(id="S13ENC2-T1 tmp_file takes a wide base (KILL: t3 row)", file=F, targets=TM,
         old="""    n = PL_get_chars(ld, base, UInt32(CVT_ALL | CVT_EXCEPTION))
    n === nothing && return FFALSE
    r = TemporaryFile(ld, String(map(Char, n)), "", false)""",
         new="""    n = PL_get_chars(ld, base, UInt32(CVT_ALL | REP_UTF8 | CVT_EXCEPTION))
    n === nothing && return FFALSE
    r = TemporaryFile(ld, String(n), "", false)"""),
    dict(id="S13ENC2-T2 $tmp_file_stream takes a wide extension (KILL: t4 row)", file=F, targets=TM,
         old="""    bytes = PL_get_chars(ld, A1, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION))     # PL_get_chars(A1, &ext, ..)
    bytes === nothing && return FFALSE
    ext = String(map(Char, bytes))""",
         new="""    bytes = PL_get_chars(ld, A1, UInt32(CVT_ATOM | CVT_STRING | REP_UTF8 | CVT_EXCEPTION))     # PL_get_chars(A1, &ext, ..)
    bytes === nothing && return FFALSE
    ext = String(bytes)"""),
    dict(id="S13ENC2-W1 wildcard_match reads ISO Latin-1 (KILL: wide text row)", file="src/os/pl-glob.jl", targets=FN,
         old="""    s = PL_get_chars(ld, string, UInt32(CVT_ALL | REP_UTF8 | CVT_EXCEPTION))""",
         new="""    s = PL_get_chars(ld, string, UInt32(CVT_ALL | CVT_EXCEPTION))"""),
]
