# ORIGINAL: S13FSEEK's mutant list — no swipl-devel counterpart.
# tools/mutants/S13FSEEK.py — the mutation battery of S13FSEEK (the seek slots of filter streams, src/os/pl-stream.jl;
# prolog_stream.c's stream_seek64; memfile.c's two seek entries). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
PS = "test/library/test_s13cpstr_swipl.jl"
MF = "test/library/test_s13cmemf_swipl.jl"
TARGETS = [PS, MF]
S = "src/os/pl-stream.jl"
F = "src/os/pl-file.jl"
P = "packages/clib/prolog_stream.jl"
M = "packages/clib/memfile.jl"

MUTANTS = [
    dict(id="FSK-S1 a set with seek64 alone cannot seek", file=S, targets=TARGETS,
         old="return Sseek_slots_filter(s) != 0",
         new="return (Sseek_slots_filter(s) & SSLOT_SEEK) != 0"),
    dict(id="FSK-S2 seek64 alone counts as seek", file=S, targets=TARGETS,
         old="return (Sseek_slots_filter(s) & SSLOT_SEEK) != 0",
         new="return Sseek_slots_filter(s) != 0"),
    dict(id="FSK-S3 the filter's seek is not called", file=S, targets=TARGETS,
         old="s.functions == Sfilterfunctions && return Sseek_filter(s, pos, whence)",
         new="s.functions == Sfilterfunctions && return (Int64(-1), ESPIPE)"),
    dict(id="FSK-F1 set_stream_position takes a set with seek64 alone", file=F, targets=TARGETS,
         old="if s.position === nothing || !S_has_seek_member(s)",
         new="if s.position === nothing || !S_has_seek(s)"),
    dict(id="FSK-P1 the prolog stream has no seek slot", file=P, targets=TARGETS,
         old="Sfilter_seek_slots(::stream_context)::Int = SSLOT_SEEK64",
         new="Sfilter_seek_slots(::stream_context)::Int = 0"),
    dict(id="FSK-P2 the prolog stream's seek leaves ESPIPE", file=P, targets=TARGETS,
         old="    return (Int64(-1), EINVAL)\n", new="    return (Int64(-1), ESPIPE)\n"),
    dict(id="FSK-P3 the prolog stream's seek succeeds", file=P, targets=TARGETS,
         old="    return (Int64(-1), EINVAL)\n", new="    return (Int64(0), 0)\n"),
    dict(id="FSK-M1 the memory file has no seek member", file=M, targets=TARGETS,
         old="Sfilter_seek_slots(::clib_memfile)::Int = SSLOT_SEEK | SSLOT_SEEK64",
         new="Sfilter_seek_slots(::clib_memfile)::Int = SSLOT_SEEK64"),
    dict(id="FSK-M2 a failed seek of a memory file leaves ESPIPE", file=M, targets=TARGETS,
         old="return (r, r < 0 ? EINVAL : 0)", new="return (r, r < 0 ? ESPIPE : 0)"),
]
