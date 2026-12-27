# S13FTYP: mutants of the concrete hook fields (src/pl-bf.jl) and of the C dispatch hook (src/pl-fli.jl). Written edit-only
# (no Julia ran); the kill each id names is the row DESIGNED to fail. FLIGAP1's DP and TAIL3's rows cover the same functions.
FG = "test/core_lang/test_fligap1_wb.jl"
T3 = "test/core_lang/test_tail3.jl"
BF = "src/pl-bf.jl"
FLI = "src/pl-fli.jl"
TARGETS = [T3, FG]

MUTANTS = [
    dict(id="S13FTYP-BF1 the realloc hook of the context is the free hook's wrapper call (KILL T3 initBF: the set realloc function answers)",
         file=BF, targets=[T3],
         old="    my_bf_realloc(h.w, opaque, ptr, size)\n",
         new="    Ptr{Cvoid}(C_NULL)\n"),
    dict(id="S13FTYP-BF2 the free hook of the context does nothing (KILL T3 initBF: frees holds the pair)",
         file=BF, targets=[T3],
         old="    my_bf_free(h.w, opaque, ptr, size)\n",
         new="    nothing\n"),
    dict(id="S13FTYP-BF3 initBF hands the context hooks over a new wrapper (KILL T3 initBF: the function set after initBF is read)",
         file=BF, targets=[T3],
         old="BfReallocHook{W}(w), BfFreeHook{W}(w)",
         new="BfReallocHook{W}(MpAllocWrapper(w.realloc_func, w.free_func)), BfFreeHook{W}(w)"),
    dict(id="S13FTYP-DH1 PL_dispatch_hook answers C_NULL (KILL FG: the old hook is returned)",
         file=FLI, targets=[FG],
         old="    gd.foreign_dispatch_events = hook                       # GD->foreign.dispatch_events = hook\n    return old",
         new="    gd.foreign_dispatch_events = hook                       # GD->foreign.dispatch_events = hook\n    return C_NULL"),
    dict(id="S13FTYP-DH2 PL_dispatch NOWAIT does not call the C hook (KILL FG: seen holds the stream)",
         file=FLI, targets=[FG],
         old="        else\n            ccall(hook, Cint, (Ref{IOSTREAM},), in)             # (*GD->foreign.dispatch_events)(in)",
         new="        else\n            nothing                                             # (*GD->foreign.dispatch_events)(in)"),
    dict(id="S13FTYP-DH3 PL_dispatch WAIT hands the hook another stream (KILL FG: the hook got another stream)",
         file=FLI, targets=[FG],
         old="                ccall(hook, Cint, (Ref{IOSTREAM},), in)         # (*GD->foreign.dispatch_events)(in)",
         new="                ccall(hook, Cint, (Ref{IOSTREAM},), Suser_output(ld)) # (*GD->foreign.dispatch_events)(in)"),
]
