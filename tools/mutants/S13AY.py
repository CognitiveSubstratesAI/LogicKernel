# ORIGINAL: S13AY's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13AY.py - the mutation battery of the close hook of pl-file.c (audit D-1612 option A): `IOSTREAM.ld` (src/os/pl-stream.jl),
# `getStreamContext(ld, s)`, `freeStream`'s clear of `ld`, `_freeStream_hook` and its registration in `initIO` (src/os/pl-file.jl), the callers of
# getStreamContext that hold an engine (`unify_stream_ref`). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and
# `equivalent=` for a mutant no test can tell from the original. KILL names the rows EXPECTED to fail (S13AY: nothing was compiled or run; the verdicts are the
# battery's): kc7 and kc10 of test_zip1_swipl.jl (zip_close_/2 with close_parent(true): is_stream/1 on the parent), and the testset "the close hook (initIO) runs
# freeStream in a raw Sclose" of the same file. Every `old` was counted to occur exactly once in its file (python3 -I, S13AY).
# TARGETS (audit D-0238): every test file that closes a registered stream or reads the hook list: test_zip1_swipl.jl (kc rows and the hook testset), test_zip1.jl
# and test_zipb_blob.jl (zippers over streams), test_stream2d_functions.jl (it empties and restores `close_hooks`), test_open_close_swipl.jl and
# test_file_leftrows11.jl (open/close and the stream table).
T = ["test/core_lang/test_zip1_swipl.jl", "test/core_lang/test_zip1.jl",
     "test/core_lang/test_zipb_blob.jl", "test/files/test_stream2d_functions.jl",
     "test/files/test_open_close_swipl.jl", "test/core_lang/test_file_leftrows11.jl"]
M14 = ["test/core_lang/test_s13mut14.jl"]            # a row of its own (S13MUT14)
TARGETS = T + M14
F = "src/os/pl-file.jl"
MUTANTS = [
    dict(id="S13AY-1 initIO: the hook is not registered (KILL kc7, kc10: is_stream/1 raises existence_error(stream, _); the hook testset: count == 1)", file=F, targets=T,
         old="    any(h -> h === _freeStream_hook, close_hooks) || Sclosehook(_freeStream_hook)  # Sclosehook(freeStream)\n",
         new=""),
    dict(id="S13AY-2 initIO: the hook is registered at every initIO (KILL the hook testset: count == 1 after two engines)", file=F, targets=T,
         old="    any(h -> h === _freeStream_hook, close_hooks) || Sclosehook(_freeStream_hook)  # Sclosehook(freeStream)\n",
         new="    Sclosehook(_freeStream_hook)  # Sclosehook(freeStream)\n"),
    dict(id="S13AY-3 getStreamContext(ld, s): the engine is not recorded (KILL kc7, kc10: the hook has no target; the hook testset: s.ld === ld)", file=F, targets=T,
         old="    s.ld === nothing && (s.ld = ld)\n    if s.context == 0 && (s.magic != SIO_MAGIC || s.erased || s.context_closed)\n",
         new="    if s.context == 0 && (s.magic != SIO_MAGIC || s.erased || s.context_closed)\n"),
    dict(id="S13AY-4 getStreamContext(ld, s): the latest engine is recorded, not the first (KILL the hook testset: the first engine stays)", file=F, targets=T,
         old="    s.ld === nothing && (s.ld = ld)\n    if s.context == 0 && (s.magic != SIO_MAGIC || s.erased || s.context_closed)\n",
         new="    s.ld = ld\n    if s.context == 0 && (s.magic != SIO_MAGIC || s.erased || s.context_closed)\n"),
    dict(id="S13AY-5 freeStream: the engine is not cleared (KILL the hook testset: s.ld === nothing after Sclose)", file=F, targets=T,
         old="    s.ld = nothing                                  # (the registration is gone: the close hook has nothing to run for)\n",
         new=""),
    dict(id="S13AY-6 _freeStream_hook: freeStream is not called (KILL kc7, kc10, the hook testset: the entry is nil after Sclose)", file=F, targets=T,
         old="    ld === nothing || Base.invokelatest(freeStream, ld, s)\n",
         new="    ld === nothing || nothing\n"),
    dict(id="S13AY-7 unify_stream_ref: the stream is registered by the database alone (KILL test_s13mut14.jl: PL_unify_stream_or_alias reaches getStreamContext only here)", file=F, targets=M14,
         old="    ctx = getStreamContext(ld, s)\n    ref = (s.flags & SIO_INPUT) != 0 ? stream_ref(ctx, 0) : stream_ref(0, ctx)\n    a = _stream_blob_term(ld, ref)\n    rval = PL_unify_atom",
         new="    ctx = getStreamContext(_query_gd(ld), s)\n    ref = (s.flags & SIO_INPUT) != 0 ? stream_ref(ctx, 0) : stream_ref(0, ctx)\n    a = _stream_blob_term(ld, ref)\n    rval = PL_unify_atom"),
    dict(id="S13AY-8 register_stream: the stream is registered by the database alone", file=F, targets=T,
         old="                ctx = getStreamContext(ld, s)\n                Threads.atomic_fence()\n",
         new="                ctx = getStreamContext(gd, s)\n                Threads.atomic_fence()\n",
         equivalent="EQUIVALENT: src/os/pl-file.jl register_stream: its callers PL_unify_stream and current_io go on with unify_stream_ref, which calls getStreamContext(ld, s) on the same stream, which records the engine (S13AY-7 kills that one)"),
]
