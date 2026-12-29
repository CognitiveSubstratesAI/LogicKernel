# ORIGINAL: the mutant list of S13S1104A2 (the Prolog flags of swipl-devel 11.0.4) - no swipl-devel counterpart.
# NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13S1104A2.py
R = "test/core_lang/test_s13s1104a2_swipl.jl"
TP = "test/core_lang/test_prolog_flag_swipl.jl"
TS = "test/core_lang/test_set_flag_swipl.jl"
PU = "test/core_lang/test_push_flag_swipl.jl"
DF = "test/core_lang/test_s13divflag_swipl.jl"
FG = "test/core_lang/test_flaggap1_swipl.jl"
TARGETS = [R, TP, TS, PU, DF, FG]
P = "src/os/pl-prologflag.jl"


def m(id, old, new, targets):
    return dict(id=id, file=P, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13S1104A2-1 FLAG_CACHE_INVALIDATE does nothing (d05ef95f5; KILL t_cache_push_pop, the cache testset)",
      "    Threads.atomic_add!(gd.prolog_flag.generation, UInt32(1)) ", "    nothing ", TARGETS),
    m("S13S1104A2-2 lookupFlag: a hit does not look at the generation (d05ef95f5; KILL t_cache_push_pop)",
      "        if @inbounds(cache.name[ci]) == key && cache.generation == gen\n", "        if @inbounds(cache.name[ci]) == key\n", TARGETS),
    m("S13S1104A2-3 lookupFlag: nothing is cached (d05ef95f5; KILL the cache testset)",
      "        @inbounds cache.name[ci] = key\n", "", TARGETS),
    m("S13S1104A2-4 lookupFlag: the scopes do not matter for the cache (d05ef95f5; KILL the cache testset)",
      "        if own && ld !== nothing &&\n            (flags & (FF_LOCAL | FF_GLOBAL)) == (FF_LOCAL | FF_GLOBAL)\n",
      "        if own && ld !== nothing\n", TARGETS),
    m("S13S1104A2-5 run_flag_setter: a setter runs for a flag of another type (d05ef95f5; KILL the special testset)",
      "    if s !== nothing && s.set != 0 && s.type == (f.flags & FT_MASK)\n", "    if s !== nothing && s.set != 0\n", TARGETS),
    m("S13S1104A2-6 register_local_flag: the caches stay (d05ef95f5; KILL t_cache_localise)",
      "    FLAG_CACHE_INVALIDATE(_query_gd(ld))\n", "", TARGETS),
    m("S13S1104A2-7 '$current_prolog_flag'/2 succeeds for no flag (d05ef95f5; KILL t_semidet_none)",
      "    k === nothing && return FFALSE\n    f = lookupFlag(gd, _atom_word!(ld, k), ld)\n    f === nothing && return FFALSE\n",
      "    k === nothing && return FFALSE\n    f = lookupFlag(gd, _atom_word!(ld, k), ld)\n    f === nothing && return FTRUE\n", [R]),
    m("S13S1104A2-8 a new global flag has no special handling (d05ef95f5; KILL the special testset, TS)",
      "    f.special = find_special_flag(an)\n", "", TARGETS),
    m("S13S1104A2-9 a global flag is changed in place while other threads read it (8f911f8a6; KILL the copy testset)",
      "            if (flags & FF_GLOBAL) != 0\n                copied = true\n",
      "            if (flags & FF_GLOBAL) != 0\n                f = _prolog_flag_table_get(gd, w)::prolog_flag{T}\n", TARGETS),
    m("S13S1104A2-10 publish_global_flag does not retire the old flag (8f911f8a6; KILL the copy testset)",
      "    old !== nothing && old !== f && retire_flag(gd, old)\n", "", TARGETS),
    m("S13S1104A2-11 a refused value replaces the flag all the same (8f911f8a6; KILL the copy testset)",
      "    if copied\n        if ok\n", "    if copied\n        if true\n", TARGETS),
    m("S13S1104A2-12 setPrologFlag changes the published flag (8f911f8a6; KILL the copy testset)",
      "            ld === nothing || return (copy_prolog_flag(ld, f), false, true)\n", "", TARGETS),
    m("S13S1104A2-13 oneof_equal compares the lengths only (8f911f8a6; KILL the copy testset)",
      "        sym_key(a.values[i]) != sym_key(b.values[i]) && return false\n", "", TARGETS),
    m("S13S1104A2-14 the retired flags are not freed at the end (8f911f8a6; KILL the copy testset)",
      "    free_retired_flags(gd, ld)\n", "", [R]),
]
