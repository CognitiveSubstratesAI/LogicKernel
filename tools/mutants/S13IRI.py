# ORIGINAL: S13IRI's mutant list — the IRI_OPEN answer of the IRI hook (pl-file.c call_iri_hook, openStream; pl-stream.c Sopen_iri_or_file;
# pl-qlf.c open_qlf_file).
# tools/mutants/S13IRI.py — format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# Verdicts: written by the battery, not yet run (UNTESTED, nothing compiled).
# KILL: test/files/test_iri_open_swipl.jl (rows t1-t21 of test_iri_open_swipl.pl, pinned from swipl 10.1.20, and the white-box rows).
# The generation and `alerted` atomics have their rows with that change (tools/mutants/LS1.py on wip/thr-ls1c).
OPEN = "test/files/test_iri_open_swipl.jl"
HOOK = "test/files/test_iri_hook_swipl.jl"
S2D = "test/files/test_stream2d_functions.jl"
TARGETS = [OPEN, HOOK, S2D]
PF = "src/os/pl-files.jl"
F = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"
Q = "src/pl-qlf.jl"
MUTANTS = [
    dict(id="S13IRI-1 IRI_OPEN drops the options (KILL: t15, t17 the alias and type the handler saw)",
         file=PF, targets=[OPEN],
         old="PL_put_term(ld, args + 1, options) &&",
         new="PL_put_nil(ld, args + 1) &&"),
    dict(id="S13IRI-2 IRI_OPEN names the action close/2 (KILL: t1)",
         file=PF, targets=[OPEN],
         old="_err_functor(ld, :open, 2), args, args + 1)",
         new="_err_functor(ld, :close, 2), args, args + 1)"),
    dict(id="S13IRI-3 IRI_OPEN takes the stream from the action argument (KILL: t1)",
         file=PF, targets=[OPEN],
         old="return PL_get_stream(ld, argv + 3, SIO_INPUT | SIO_OUTPUT)",
         new="return PL_get_stream(ld, argv + 2, SIO_INPUT | SIO_OUTPUT)"),
    dict(id="S13IRI-4 IRI_OPEN asks for an input stream only (KILL: t3, t4 the hook's output stream)",
         file=PF, targets=[OPEN],
         old="return PL_get_stream(ld, argv + 3, SIO_INPUT | SIO_OUTPUT)",
         new="return PL_get_stream(ld, argv + 3, SIO_INPUT)"),
    dict(id="S13IRI-5 openStream opens an IRI as a file (KILL: t1)",
         file=F, targets=[OPEN],
         old="        if file_name_is_iri(path) != 0\n            s = iri_hook(",
         new="        if false\n            s = iri_hook("),
    dict(id="S13IRI-6 openStream hands the hook the mode `read` whatever was asked (KILL: t16, t17)",
         file=F, targets=[OPEN],
         old="s = iri_hook(ld, path, IRI_OPEN, 0, mname, options)",
         new="s = iri_hook(ld, path, IRI_OPEN, 0, mk_sym(T, :read), options)"),
    dict(id="S13IRI-7 openStream passes no options to the hook (KILL: t15, t17)",
         file=F, targets=[OPEN],
         old="s = iri_hook(ld, path, IRI_OPEN, 0, mname, options)",
         new="s = iri_hook(ld, path, IRI_OPEN, 0, mname, term_t(0))"),
    dict(id="S13IRI-8 openStream raises over the hook's own error (EQUIVALENT)",
         file=F, targets=[OPEN],
         equivalent="The branch (src/os/pl-file.jl:2065) holds one call, the nine-argument PL_error of src/pl-error.jl:1292; it starts with _PL_error_open (:1296), which "
                    "answers nothing while ld.exception_term is not 0 (:80-82; pl-error.c PL_error: do not overrule older exception), and that is what PL_exception(ld, 0) reads. "
                    "The arguments made before the call (strerror, two interned symbols) change no state a program sees; openStream returns nothing after it either way. "
                    "RE-OPEN (audit D-1745 item 1): when work is put before _PL_error_open in that overload, or a second statement into that branch",
         old="if PL_exception(ld, 0) == 0                         # error:",
         new="if true                                             # error:"),
    dict(id="S13IRI-9 open_qlf_file keeps the hook stream's encoding (KILL: the white-box row)",
         file=Q, targets=[OPEN],
         old="        s.encoding = ENC_OCTET\n        s.flags &= ~SIO_TEXT\n        return s",
         new="        s.flags &= ~SIO_TEXT\n        return s"),
    dict(id="S13IRI-10 open_qlf_file keeps the text flag (KILL: the white-box row)",
         file=Q, targets=[OPEN],
         old="        s.encoding = ENC_OCTET\n        s.flags &= ~SIO_TEXT\n        return s",
         new="        s.encoding = ENC_OCTET\n        return s"),
    dict(id="S13IRI-11 open_qlf_file asks the hook to write (KILL: the white-box row: a file stream, the hook's tmp file)",
         file=Q, targets=[OPEN],
         old="s = iri_hook(ld, file, IRI_OPEN, 0, mk_sym(T, :read))",
         new="s = iri_hook(ld, file, IRI_OPEN, 0, mk_sym(T, :write))"),
    dict(id="S13IRI-12 Sopen_iri_or_file with an engine opens nothing for an IRI (KILL: the white-box row)",
         file=PF, targets=[OPEN],
         old="            iri_hook(ld, p, IRI_OPEN, 0, mk_sym(T, mname))::Union{Nothing, IOSTREAM}",
         new="            nothing"),
]
