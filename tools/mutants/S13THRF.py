# ORIGINAL: S13THRF's mutant list — no swipl-devel counterpart.
# tools/mutants/S13THRF.py — the flags `shared_table_space` and `system_thread_id` (pl-prologflag.c `#ifdef O_PLMT`, swipl-devel
# 18168e62), src/os/pl-prologflag.jl; and statistics/2's thread counters, src/pl-prims.jl. Format: tools/mutate_drive.py's (`id`, `file`, `old` exactly once, `new`, `targets`).
# TARGETS (D-0238): the flag test; it is the only test that reads or sets either flag or these counters after a thread.
T = ["test/core_lang/test_prolog_flag_swipl.jl"]
TARGETS = T
F = "src/os/pl-prologflag.jl"
P = "src/pl-prims.jl"

MUTANTS = [
    dict(id="S13THRF-1 shared_table_space starts at 0", file=F, targets=T,
         old='setPrologFlag(gd, "shared_table_space", FT_INTEGER, gd.options.sharedTableSpace)',
         new='setPrologFlag(gd, "shared_table_space", FT_INTEGER, 0)'),
    dict(id="S13THRF-2 system_thread_id is writable", file=F, targets=T,
         old='setPrologFlag(gd, "system_thread_id", FT_INTEGER | FF_READONLY, 0)',
         new='setPrologFlag(gd, "system_thread_id", FT_INTEGER, 0)'),
    dict(id="S13THRF-3 system_thread_id answers the table's 0", file=F, targets=T,
         old='return PL_unify_integer(ld, val, system_thread_id(ld))',
         new='return PL_unify_integer(ld, val, 0)'),
    dict(id="S13THRF-4 a negative shared_table_space is accepted", file=F, targets=T,
         old='function fset_shared_table_space(\n    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,\n    value::term_t, v::flag_value{T}\n)::Int where {T}\n    sz = size_flag(ld, value, v)\n    sz === nothing && return 0\n',
         new='function fset_shared_table_space(\n    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,\n    value::term_t, v::flag_value{T}\n)::Int where {T}\n    sz = Int(v.i)\n    sz < -1 && (size_flag(ld, value, flag_value{T}(v.a, Int64(-1))); return 0)\n'),
    dict(id="S13THRF-5 threads_created is always 1", file=P, targets=T,
         old='v.i = gd.statistics_threads_created - (@atomic gd.thread.engines_created)\n',
         new='v.i = 1\n'),
    dict(id="S13THRF-6 threads forgets the finished threads", file=P, targets=T,
         old="            gd.statistics_threads_finished + (@atomic gd.thread.engines_finished)",
         new="              0 * gd.statistics_threads_finished + (@atomic gd.thread.engines_finished)"),
    dict(id="S13THRF-7 threads_peak answers 0", file=P, targets=T,
         old='v.i = _query_gd(ld).thread.peak_id',
         new='v.i = 0'),
]
