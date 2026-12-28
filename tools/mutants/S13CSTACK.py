# ORIGINAL: the mutant list of S13CSTACK, resource_error(c_stack) and thread_create/3's c_stack option - no swipl-devel counterpart.
# NOTHING was run when this list was written. The guard's own functions are mutated in THR-A18.py (M88 to M100).
#   tools/mutate.sh run tools/mutants/S13CSTACK.py
CS = "test/library/test_s13cstack_swipl.jl"
A18 = "test/core_lang/test_thr_a18_swipl.jl"
DEEP = "test/library/test_s13cstack_deep_swipl.jl"
GUARD = [CS, A18]
TARGETS = GUARD + [DEEP]
TH = "src/pl-thread.jl"
KILL = " (KILL S13CSTACK: the rows == swipl 11.1.0, through a program: "

MUTANTS = [
    dict(id="S13CSTACK-1 callProlog does not ask for C stack" + KILL + "cs_deep, cs_again, cs_thread)",
         file="src/pl-pro.jl", targets=[CS], old="    require_c_stack(ld, C_STACK_MIN) || return _callProlog_error(ld, ex)\n", new=""),
    dict(id="S13CSTACK-2 callProlog: the error is not handed to `ex` (KILL r12: ex[] == ld.exception_term)",
         file="src/pl-pro.jl", targets=GUARD,
         old="    ex !== nothing && (ex[] = ld.exception_term)\n    return false\n", new="    return false\n"),
    dict(id="S13CSTACK-3 stack_avail: no reserve (KILL r12: room(4 << 20))",
         file=TH, targets=GUARD, old="const C_STACK_RESERVE = UInt(1024 * 1024)\n", new="const C_STACK_RESERVE = UInt(0)\n"),
    dict(id="S13CSTACK-4 thread_create/3: the c_stack option is not applied" + KILL + "cs_large, cs_size, cs_size_min, cs_size_page, cs_no_room)",
         file=TH, targets=[CS], old="    c_stack == typemax(UInt) && return Threads.@spawn start_thread(gd, info)\n",
         new="    c_stack >= UInt(0) && return Threads.@spawn start_thread(gd, info)\n"),
    dict(id="S13CSTACK-5 thread_create/3: no least C stack" + KILL + "cs_size_min)",
         file=TH, targets=[CS], old="        c_stack = _cstack_round_pages(max(c_stack, UInt(NEW_C_STACK_MIN)))\n",
         new="        c_stack = _cstack_round_pages(c_stack)\n"),
    dict(id="S13CSTACK-6 thread_create/3: the C stack is not whole pages" + KILL + "cs_size, cs_size_page)",
         file=TH, targets=[CS], old="        c_stack = _cstack_round_pages(max(c_stack, UInt(NEW_C_STACK_MIN)))\n",
         new="        c_stack = max(c_stack, UInt(NEW_C_STACK_MIN))\n"),
    dict(id="S13CSTACK-7 thread_create/3: a stack past 2^63-1 is asked of the runtime" + KILL + "cs_no_room_max)",
         file=TH, targets=[CS], old="    c_stack > UInt(typemax(Int)) - C_STACK_RESERVE && return nothing\n", new=""),
    dict(id="S13CSTACK-8 thread_create/3: another text for a stack there is no room for" + KILL + "cs_no_room_text)",
         file=TH, targets=[CS], old="            ld, \"\", 0, Libc.strerror(EAGAIN), ERR_SYSCALL, \"pthread_create\", ENOMEM\n",
         new="            ld, \"\", 0, MSG_ERRNO, ERR_SYSCALL, \"pthread_create\", ENOMEM\n"),
    dict(id="S13CSTACK-9 skippedVar!: the last argument is not visited" + KILL.replace("rows", "deep rows") + "dp_skipped_code)",
         file="src/pl-comp.jl", targets=[DEEP], old="        arg = _comp_arg(arg, off, ar - 1)\n    end\nend\n",
         new="        return nothing\n    end\nend\n"),
    dict(id="S13CSTACK-10 hash of a DefaultTerm: a compound inside is not entered (KILL S13CSTACK deep terms: hash(nested(3)) != hash(nested(2)))",
         file="src/default_term.jl", targets=[DEEP], old="            append!(agenda, Iterators.reverse(u.children))  # the first child is the next one\n",
         new="            u === t && append!(agenda, Iterators.reverse(u.children))\n"),
    dict(id="S13CSTACK-11 show of a DefaultTerm: a compound's end is not written (KILL S13CSTACK deep terms: (f (f a b) b))",
         file="src/default_term.jl", targets=[DEEP], old="            print(io, \")\")\n            continue\n", new="            continue\n"),
]
