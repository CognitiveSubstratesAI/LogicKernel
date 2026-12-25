# ORIGINAL: S13READ4's mutant list — the repairs of src/pl-read.jl found by reading it against pl-read.c; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the check expected to kill it.
S = "test/core_lang/test_s13read_swipl.jl"
G = "test/core_lang/test_g1gc_safe_points.jl"
Q = "test/core_text/test_quasi_quotation_swipl.jl"
P = "test/core_text/test_read_positions_swipl.jl"
A = "test/core_lang/test_thr_a11_swipl.jl"
TARGETS = [S, G, Q, P, A]
R = "src/pl-read.jl"
MUTANTS = [
    dict(id="S13READ4-B1 bad_operator: the length is the UTF-8 one (KILL clash_place)", file=R, targets=[S],
         old="    elseif op.kind == OP_PREFIX\n        rd.token_start += _strlen_stringAtom(opname)\n",
         new="    elseif op.kind == OP_PREFIX\n        rd.token_start += ncodeunits(opname)\n"),
    dict(id="S13READ4-B2 a wide text has the length of its name (KILL clash_place)", file=R, targets=[S],
         old="    if all(<=('\\uff'), name)\n", new="    if true\n"),
    dict(id="S13READ4-P1 _unify_position! does not collect (KILL g52)", file=R, targets=[G, P],
         old="N + M + 1, ALLOW_GC, :unify_position)", new="N + M + 1)"),
    dict(id="S13READ4-P2 _position_list does not collect (KILL g52)", file=R, targets=[G, P],
         old="3 * N, ALLOW_GC, :position_list)", new="3 * N)"),
    dict(id="S13READ4-P3 read_dict_key does not collect (KILL g53)", file=R, targets=[G, P],
         old="8 + 3, ALLOW_GC, :read_dict_key)", new="8 + 3)"),
    dict(id="S13READ4-Q1 a forged length leaves the buffer (KILL qk05)", file=R, targets=[Q],
         old="                len = min(len, e - s_start)\n", new=""),
    dict(id="S13READ4-Q2 a forged start leaves the buffer (KILL qk06)", file=R, targets=[Q],
         old="s_start = start < e - rd.base ? rd.base + start : e ", new="s_start = rd.base + start "),
    dict(id="S13READ4-Q3 $qq_open/2 closes the stream it could not unify (KILL qh26)", file=R, targets=[Q],
         old="                    return PL_unify_stream(ld, A2, s) ? FTRUE : FFALSE ",
         new="                    PL_unify_stream(ld, A2, s) && return FTRUE; Sclose(s, ld); return FFALSE "),
    dict(id="S13READ4-Q4 free_read_data leaves the handle (KILL qk02, qk03)", file=R, targets=[Q],
         old="    _qq_unregister!(rd)                             # the read data is gone", new="    # the read data is gone"),
    dict(id="S13READ4-Q5 read_term ends the handle (KILL qh27)", file=R, targets=[Q],
         old="        @label out\n        PL_close_foreign_frame(ld, fid)\n", new="        @label out\n        _qq_unregister!(rd)\n        PL_close_foreign_frame(ld, fid)\n"),
    dict(id="S13READ4-C1 read_clause forgets its position on a retry (KILL clause_again)", file=R, targets=[S],
         old="        rd = init_read_data(gd, ld, s)\n\n        if options != 0\n", new="        rd = init_read_data(gd, ld, s)\n        tpos = 0\n\n        if options != 0\n"),
]
