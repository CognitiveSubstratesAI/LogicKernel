"""Mutants of S13PKLOCK4 (the order of the core's locks, and the locked lines compared with the C).

No row for a plain store in place of the compare-and-swap of `ensure_arg_info!`: only two threads that meet see it, so no run kills it for
certain (the loop of the first testset looks for it).
"""

T = "test/core_lang/test_s13pklock4_wb.jl"
MADE = [T]
GENS = [T, "test/core_lang/test_proc5_swipl.jl", "test/core_lang/test_s13divproc_wb.jl"]
ZIP = [T, "test/core_lang/test_zip1.jl", "test/core_lang/test_zip1_swipl.jl"]
FLAG = [T, "test/core_lang/test_prolog_flag_swipl.jl", "test/core_lang/test_s13divflag2_swipl.jl"]
TARGETS = sorted(set(MADE + GENS + ZIP + FLAG))

MUTANTS = [
    dict(id="S13PKLOCK4-A1 ensure_arg_info! does not store its array (KILL the made once row)", file="src/pl-index.jl", targets=MADE,
         old="        r = @atomicreplace clist.args nothing => ai     # COMPARE_AND_SWAP_PTR; the loser's array is the collector's\n",
         new="        r = (success=true, old=nothing)\n"),
    dict(id="S13PKLOCK4-T1 the flag waits for the shared-table mutex (KILL the shared_table_space row)", file="src/os/pl-prologflag.jl", targets=FLAG,
         old='    pool = @atomic gd.tabling_node_pool\n    if pool === nothing\n        pool = new_alloc_pool("shared_table_space", sz',
         new='    lock(gd.tabling_cvar)\n    unlock(gd.tabling_cvar)\n    pool = @atomic gd.tabling_node_pool\n    if pool === nothing\n        pool = new_alloc_pool("shared_table_space", sz'),
    dict(id="S13PKLOCK4-T2 the flag does not install its pool (KILL the shared_table_space row)", file="src/os/pl-prologflag.jl", targets=FLAG,
         old="        @atomicreplace gd.tabling_node_pool nothing => pool     # COMPARE_AND_SWAP_PTR; the loser's is the collector's\n", new=''),
    dict(id="S13PKLOCK4-G1 a generation is added without L_CGCGEN (KILL the L_CGCGEN row)", file="src/pl-proc.jl", targets=GENS,
         old="        PL_LOCK(gd, L_CGCGEN)                       # the collector and each thread that enters the predicate add\n        try\n            ddi_add_access_gen!(ddi, access)\n        finally\n            PL_UNLOCK(gd, L_CGCGEN)\n        end\n",
         new="        ddi_add_access_gen!(ddi, access)\n"),
    dict(id="S13PKLOCK4-G2 a thread that enters a dirty predicate adds without the lock (KILL the L_CGCGEN row)", file="src/pl-thread.jl", targets=GENS,
         old="        ddi_add_access_gen!(gd, ddi, gen)\n", new="        ddi_add_access_gen!(ddi, gen)\n"),
    dict(id="S13PKLOCK4-Z1 zown does not wait (KILL the zipper row)", file="src/pl-zip.jl", targets=ZIP,
         old="        sys_mutex_lock(z.lock)                      # simpleMutexLock(&z->lock)\n        z.owner = tid\n    end\n", new="        z.owner = tid\n    end\n"),
    dict(id="S13PKLOCK4-Z2 zlock does not wait (KILL the zipper row)", file="src/pl-zip.jl", targets=ZIP,
         old="        sys_mutex_lock(z.lock)                      # simpleMutexLock(&z->lock)\n        z.owner = tid\n        z.lock_count = 1\n",
         new="        z.owner = tid\n        z.lock_count = 1\n"),
    dict(id="S13PKLOCK4-Z3 zdisown keeps the lock (KILL the zipper row)", file="src/pl-zip.jl", targets=ZIP,
         old="        sys_mutex_unlock(z.lock)                    # simpleMutexUnlock(&z->lock)\n", new=""),
    dict(id="S13PKLOCK4-Z4 zunlock keeps the lock (KILL the zipper row)", file="src/pl-zip.jl", targets=ZIP,
         old="            sys_mutex_unlock(z.lock)                # simpleMutexUnlock(&z->lock)\n", new=""),
]
