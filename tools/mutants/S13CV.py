# ORIGINAL: S13CV's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CV.py: the mutation battery of S13CV (the stream timeout of pl-stream.c S__wait and its callers).
# Run ONCE, in CI. Format: tools/mutate_drive.py's (as S13BD.py): `id`, `file`, `old` (must occur EXACTLY once), `new`,
# `targets`. Verdicts: written by the battery, not yet run (NOT RUN). Every `old` was counted by a text count (python3 -I).
T_TIMEOUT = [
    "test/core_lang/test_s13cv_timeout_swipl.jl",
    "test/core_lang/test_s2a_swipl.jl",
    "test/files/test_stream2_functions.jl",
    "test/files/test_stream_class_a_swipl.jl",
]
S = "src/os/pl-stream.jl"
F = "src/os/pl-file.jl"
MUTANTS = [
    dict(id="S13CV-1 S__fillbuf does not wait (KILL k_04..k_09: the read blocks and answers, no timeout_error)",
         file=S, targets=T_TIMEOUT,
         old="    if s.timeout >= 0 && s.downstream === nothing\n",
         new="    if s.timeout >= 0 && s.downstream !== nothing\n"),
    dict(id="S13CV-2 S__flushbuf does not wait (KILL k_13: the write blocks until the child ends)",
         file=S, targets=T_TIMEOUT,
         old="        s.timeout >= 0 && S__wait(s) < 0 && break               # goto partial\n",
         new=""),
    dict(id="S13CV-3 S__wait: an expired poll counts as data (KILL k_04..k_09, k_13)",
         file=S, targets=T_TIMEOUT,
         old="    if rc == 0\n        Sseterr(s, SIO_TIMEOUT | SIO_FERR, nothing)\n",
         new="    if rc < 0\n        Sseterr(s, SIO_TIMEOUT | SIO_FERR, nothing)\n"),
    dict(id="S13CV-4 reportStreamError: a read timeout is reported as a stream error (KILL k_04..k_09: io_error, not timeout_error)",
         file=F, targets=T_TIMEOUT,
         old='                elseif (s.flags & SIO_TIMEOUT) != 0\n                    PL_error(ld, "", 0, "", ERR_TIMEOUT, mk_sym(T, :read), stream)',
         new='                elseif (s.flags & SIO_TIMEOUT) == 0\n                    PL_error(ld, "", 0, "", ERR_TIMEOUT, mk_sym(T, :read), stream)'),
    dict(id="S13CV-5 set_stream: a negative timeout is kept (KILL k_02: -3 is reported as -3.0 or infinite)",
         file=F, targets=T_TIMEOUT,
         old="            tmo < 0 && (tmo = 0)\n", new=""),
    dict(id="S13CV-6 stream_property: the milliseconds are reported as seconds (KILL k_02, k_12, k_13)",
         file=F, targets=T_TIMEOUT,
         old="Float64(s.timeout) / 1000.0", new="Float64(s.timeout)"),
    dict(id="S13CV-7 Sread_julia_io reads a pipe until the buffer is full or the end (KILL k_09: no timeout after the first line)",
         file=S, targets=T_TIMEOUT,
         old="        n = min(max(bytesavailable(io), 1), size)\n",
         new="        n = size\n"),
    dict(id="S13CV-8 S__wait: a stream with no descriptor is polled anyway (KILL k_12 and the not-a-socket row)",
         file=S, targets=T_TIMEOUT,
         old="    if fdnum < 0                                # INVALID_SOCKET\n",
         new="    if fdnum < -1                               # INVALID_SOCKET\n"),
    dict(id="S13CV-9 Sset_filter: the filter keeps its own timeout (KILL the Sset_filter row)",
         file=S, targets=T_TIMEOUT,
         old="        filter.timeout = parent.timeout\n", new=""),
]
# the baseline runs every file a mutant names (the target rule of tools/mutate_ci.py)
TARGETS = list(dict.fromkeys([_f for _m in MUTANTS for _f in _m.get("targets", [])]))
