"""S13UPFIX8C: planted faults of upstream's abf0a5006 (pl-qlf.c: a short or invalid .qlf read is an error term)."""
Q = "src/pl-qlf.jl"
W = "test/core_lang/test_qlfb.jl"
L = "test/core_lang/test_qlfb9_load.jl"
C = "test/core_lang/test_qlf2_classa.jl"
TARGETS = [W, L, C]

MUTANTS = [
    dict(id="S13UPFIX8C-1 a short read leaves no error on the stream", file=Q, targets=[W],
         old='    Sferror(s) == 0 && Sseterr(s, SIO_FERR, "Invalid or truncated QLF data")\n',
         new=''),
    dict(id="S13UPFIX8C-2 qlfGetInt64 does not check the first byte", file=Q, targets=[W],
         old='    c == EOF && return Int64(qlfReadError(s))\n',
         new='    c == EOF && return Int64(0)\n'),
    dict(id="S13UPFIX8C-3 qlfGetInt32 does not check its range", file=Q, targets=[W],
         old='    (val < typemin(Int32) || val > typemax(UInt32)) && return Int32(qlfReadError(s))\n',
         new=''),
    dict(id="S13UPFIX8C-4 getAtom takes a short atom", file=Q, targets=[W],
         old='        qlfError(ld, state, "Truncated QLF atom")\n        return UInt64(0)\n',
         new=''),
    dict(id="S13UPFIX8C-5 a bad instruction leaves the clause installed", file=Q, targets=[W],
         old='                done === nothing && return _qlf_bad_clause(ld, state, b)\n',
         new='                done === nothing && break\n'),
    dict(id="S13UPFIX8C-6 read_error is forgotten", file=Q, targets=[W],
         old='    state.read_error = true\n',
         new=''),
    dict(id="S13UPFIX8C-7 an undeclared symbol raises nothing", file=Q, targets=[C],
         old='        qlfError(ld, state, "Undeclared QLF symbol $id")\n',
         new=''),
    dict(id="S13UPFIX8C-8 $qlf_load/2 keeps the stream locked after an error", file=Q, targets=[L],
         old='        PL_release_stream_noerror(ld, fd)\n        return FFALSE\n',
         new='        return FFALSE\n'),
]
