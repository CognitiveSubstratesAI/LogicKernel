# ORIGINAL: the mutant list of S13THIN17, DIVERGES notes that nothing forced - no swipl-devel counterpart. NOTHING was run when this list
# was written. Every id is killed by the one testset of TH.
#   tools/mutate.sh run tools/mutants/S13THIN17.py
TH = "test/library/test_s13thin17_swipl.jl"
QUEUE = [TH, "test/core_lang/test_thr_t6_class_a_swipl.jl"]
TABLE = [TH, "test/core_lang/test_tabling_sdg_swipl.jl", "test/core_lang/test_tabling_state_swipl.jl"]
TARGETS = [TH, "test/core_lang/test_thr_t6_class_a_swipl.jl", "test/core_lang/test_tabling_sdg_swipl.jl",
           "test/core_lang/test_tabling_state_swipl.jl"]
KILL = " (KILL S13THIN17: the rows == swipl 11.1.0, through a program: "

MUTANTS = [
    dict(id="S13THIN17-1 setval_duplicate: the old value is not shared" + KILL + "gv_link_list, gv_link_args, gv_link_self)",
         file="src/pl-gvar.jl", targets=[TH], old="            nshared = 1\n", new="            nshared = 0\n"),
    dict(id="S13THIN17-2 setval_duplicate: an old value behind a reference is shared too" + KILL + "gv_copied, gv_b)",
         file="src/pl-gvar.jl", targets=[TH],
         old="            ld.slots[shared + 1] = old              # *valTermRef(shared) = old\n",
         new="            ld.slots[shared + 1] = _deref_loc(ld, -(from + 1))[2]\n"),
    dict(id="S13THIN17-3 PL_get_size_ex for an index: a size past 2^63-1 is 0" + KILL + "sz_read, sz_peek)",
         file="src/pl-error.jl", targets=[TH], old="    return v > typemax(Int) ? typemax(Int) : Int(v)\n",
         new="    return v > typemax(Int) ? 0 : Int(v)\n"),
    dict(id="S13THIN17-4 _get_size_bits: clamped, not the 64 bits" + KILL + "sz_queue, sz_queue_max, sz_module, sz_flag, sz_table)",
         file="src/pl-error.jl", targets=TARGETS, old="    return v === nothing ? nothing : v % Int\n",
         new="    return v === nothing ? nothing : Int(min(v, typemax(Int) % UInt))\n"),
    dict(id="S13THIN17-5 the max_size property: a capacity past 2^63-1 is none" + KILL + "sz_queue, sz_queue_max, sz_queue_set)",
         file="src/pl-thread.jl", targets=QUEUE,
         old="    if ms != 0                                          # queue->max_size > 0 (size_t)\n", new="    if ms > 0\n"),
    dict(id="S13THIN17-6 thread_create/3: stack_limit past 2^63-1 is a negative limit" + KILL + "sz_thread)",
         file="src/pl-thread.jl", targets=[TH],
         old="        info.stack_limit = stack < 0 ? typemax(Int) : stack     # (a size_t past 2^63-1)\n",
         new="        info.stack_limit = stack\n"),
    dict(id="S13THIN17-7 $set_prolog_stack/4: the words keep their three highest bits" + KILL + "sz_minfree, sz_spare)",
         file="src/pl-setup.jl", targets=[TH], old="    return v === nothing ? nothing : Int((v << 3) >> 3)\n",
         new="    return v === nothing ? nothing : v % Int\n"),
    dict(id="S13THIN17-8 unify_restraint: a limit past 2^63-1 is a negative number" + KILL + "sz_flag)",
         file="src/pl-tabling.jl", targets=TABLE, old="    return PL_unify_uint64(ld, t, val % UInt64)\n",
         new="    return unify_int64_ex(ld, t, val, true)\n"),
]
