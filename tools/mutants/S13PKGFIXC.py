"""Mutants of S13PKGFIXC (upstream's repairs in the C of the packages, after 11.1.0)."""

UU = "test/library/test_s13cuuid_swipl.jl"
CG = "test/library/test_s13ccgi_swipl.jl"
UR = "test/library/test_s13curi_swipl.jl"
PN = "test/core_lang/test_s13pknames_wb.jl"
JN = "test/library/test_s13janus11_wb.jl"
E3 = "test/library/test_s13edit3_wb.jl"
R1 = "test/library/test_s13rest1_wb.jl"
SSL = "test/library/test_s13ssl11_wb.jl"
TTL = "test/library/test_s13ttl_swipl.jl"
TARGETS = [UU, CG, UR, PN, JN, E3, R1, SSL, TTL]

MUTANTS = [
    dict(id="S13PKGFIXC-M1 ossp_uuid/2 takes an atom only as a name (KILL: the dns(\"abc\") rows; needs libossp-uuid)",
         file="packages/clib/uuid.jl", targets=[UU],
         old="UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | REP_UTF8 | CVT_EXCEPTION)",
         new="UInt32(CVT_ATOM | CVT_EXCEPTION)"),
    dict(id="S13PKGFIXC-M2 a parameter without = ends the query's reading (KILL: cgi t48, t49)",
         file="packages/clib/form.jl", targets=[CG],
         old="            nlen = e - p\n            val = e\n",
         new="            break\n"),
    dict(id="S13PKGFIXC-M3 an empty parameter of a URI query is a pair (KILL: uri t74, t76)",
         file="packages/clib/uri.jl", targets=[UR],
         old="        value.stop == name.start && continue                    # empty segment\n",
         new=""),
    dict(id="S13PKGFIXC-M4 a refused breaking away from the job is not tried again (KILL: win_create_process)",
         file="packages/clib/process-win.jl", targets=[PN],
         old="            flags &= ~CREATE_BREAKAWAY_FROM_JOB\n            continue\n",
         new="            return nothing\n"),
    dict(id="S13PKGFIXC-M6 an element of a Python tuple keeps one reference too many (KILL: janus tuple_element)",
         file="packages/swipy/janus_from_prolog.jl", targets=[JN],
         old="                    # PyTuple_SetItem takes the reference over (SYNC: 11.1.3 d554b7d)\n",
         new="                    ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), py_arg[])\n"),
    dict(id="S13PKGFIXC-M7 el_wrap without alert_signo keeps the alert signal of the wrap before (KILL: alert_signo)",
         file="packages/libedit/libedit4pl.jl", targets=[E3],
         old="    el_signals[1] = alert                                   # 0: no alert signal (SYNC: 11.1.3 9207684)\n",
         new="    alert == 0 || (el_signals[1] = alert)\n"),
    dict(id="S13PKGFIXC-M8 a stream in error state raises a protocol error (KILL: redis protocol_error)",
         file="packages/redis/redis4pl.jl", targets=[R1],
         old="    Sferror(in) != 0 && return false                        # SYNC: 11.1.3 7d9f58d\n",
         new=""),
    dict(id="S13PKGFIXC-M9 a copied context forgets always_check_subject (KILL: ssl always_check_subject)",
         file="packages/ssl/ssl4pl_preds.jl", targets=[SSL],
         old="    new.always_check_subject = old.always_check_subject     # SYNC: 11.1.3 3d73eb0\n",
         new=""),
    dict(id="S13PKGFIXC-M5 the empty prefix is not among the prefixes (KILL: turtle empty_prefix)",
         file="packages/semweb/turtle.jl", targets=[TTL],
         old="    if empty !== nothing\n        PL_unify_list(ld, tail, head, tail) &&\n",
         new="    if false\n        PL_unify_list(ld, tail, head, tail) &&\n"),
]
