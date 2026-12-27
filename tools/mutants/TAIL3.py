# ORIGINAL: TAIL3's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/TAIL3.py - the mutation battery of the eight names TAIL3 wrote: pl-ext.c `dupStr`, `dupExtensions`,
# `rememberExtensions`, `cleanupExtensions` (src/pl-ext.jl) and pl-bf.c `my_bf_realloc`, `my_bf_free`, `initBF`,
# `bf_not_implemented` (src/pl-bf.jl, with the `MpAllocWrapper` and `bf_context_t` records and `bf_context_init!`).
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. KILL names the testsets of test/core_lang/test_tail3.jl EXPECTED to fail: nothing was
# compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (python3 -I).
# TARGETS (audit D-0238): the eight functions have no caller in the kernel (the extensions chain is for
# `PL_register_extensions` before `PL_initialise`, the LibBF hooks for a libbf build), so the only test that reaches them is the
# TAIL3 file. The loops of `dupExtensions` and `cleanupExtensions` are not mutated (their bounds and advance).
T = ["test/core_lang/test_tail3.jl"]
TARGETS = T
E = "src/pl-ext.jl"
B = "src/pl-bf.jl"


def m(i, file, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=file, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


def e(i, old, new, equivalent=None):
    return m(i, E, old, new, T, equivalent)


def b(i, old, new, equivalent=None):
    return m(i, B, old, new, T, equivalent)


MUTANTS = [
    # dupStr
    e("TAIL3-dupstr-null-test-flipped (KILL dupStr: a copy, NULL stays NULL)",
      "    if str !== nothing\n        len = ncodeunits(str)", "    if str === nothing\n        len = ncodeunits(str)"),
    e("TAIL3-dupstr-drops-last-byte (KILL dupStr: an equal copy)",
      "copyto!(m, 1, codeunits(str), 1, len)", "copyto!(m, 1, codeunits(str), 1, len - 1)"),
    e("TAIL3-dupstr-returns-the-argument (KILL dupStr: another address)",
      "        return String(m)\n", "        return str\n"),
    e("TAIL3-dupstr-null-gives-empty (KILL dupStr: NULL stays NULL)",
      "    end\n    return nothing\nend\n\n# PORT: pl-ext.c dupExtensions", "    end\n    return \"\"\nend\n\n# PORT: pl-ext.c dupExtensions"),
    # dupExtensions
    e("TAIL3-dupext-shares-the-name (KILL dupExtensions: the name is a fresh copy)",
      "dupStr(x.predicate_name)::String", "x.predicate_name"),
    e("TAIL3-dupext-arity-plus-one (KILL dupExtensions: arity as it is)",
      "x.arity, x.function_::Function, x.flags\n        )", "x.arity + 1, x.function_, x.flags\n        )"),
    e("TAIL3-dupext-drops-function (KILL dupExtensions: function as it is)",
      "x.arity, x.function_::Function, x.flags\n        )", "x.arity, identity, x.flags\n        )"),
    e("TAIL3-dupext-drops-flags (KILL dupExtensions: flags as they are)",
      "x.arity, x.function_::Function, x.flags\n        )", "x.arity, x.function_, 0x00)"),
    e("TAIL3-dupext-one-too-few (KILL dupExtensions: every entry)",
      "dup = Vector{PL_extension}(undef, length(e))", "dup = Vector{PL_extension}(undef, length(e) - 1)"),
    # rememberExtensions
    e("TAIL3-remember-module-not-copied (KILL rememberExtensions: the module name is a copy)",
      "ExtensionCell(dupExtensions(e), dupStr(module_), nothing)", "ExtensionCell(dupExtensions(e), module_, nothing)"),
    e("TAIL3-remember-module-dropped (KILL rememberExtensions: the module name is kept)",
      "ExtensionCell(dupExtensions(e), dupStr(module_), nothing)", "ExtensionCell(dupExtensions(e), nothing, nothing)"),
    e("TAIL3-remember-table-not-copied (KILL rememberExtensions: the table is a copy)",
      "ExtensionCell(dupExtensions(e), dupStr(module_), nothing)",
      "ExtensionCell(e isa Vector{PL_extension} ? e : dupExtensions(e), dupStr(module_), nothing)"),
    e("TAIL3-remember-empty-test-flipped (KILL rememberExtensions: first cell is head and tail)",
      "    tail = chain.tail\n    if tail !== nothing\n", "    tail = chain.tail\n    if tail === nothing\n"),
    e("TAIL3-remember-no-link (KILL rememberExtensions: tail->next)",
      "        tail.next = cell\n        chain.tail = cell\n", "        chain.tail = cell\n"),
    e("TAIL3-remember-tail-not-moved (KILL rememberExtensions: ext_tail = cell)",
      "        tail.next = cell\n        chain.tail = cell\n", "        tail.next = cell\n"),
    e("TAIL3-remember-first-sets-head-only (KILL rememberExtensions: ext_head = ext_tail = cell)",
      "        chain.head = chain.tail = cell\n", "        chain.head = cell\n"),
    e("TAIL3-remember-first-sets-tail-only (KILL rememberExtensions: ext_head = ext_tail = cell)",
      "        chain.head = chain.tail = cell\n", "        chain.tail = cell\n"),
    # cleanupExtensions
    e("TAIL3-cleanup-keeps-tail (KILL cleanupExtensions: ext_head = ext_tail = NULL)",
      "    chain.head = chain.tail = nothing\n    return nothing\nend\n\n", "    chain.head = nothing\n    return nothing\nend\n\n"),
    e("TAIL3-cleanup-keeps-head (KILL cleanupExtensions: ext_head = ext_tail = NULL)",
      "    chain.head = chain.tail = nothing\n    return nothing\nend\n\n", "    chain.tail = nothing\n    return nothing\nend\n\n"),
    e("TAIL3-cleanup-keeps-module (KILL cleanupExtensions: PL_free(c->module))",
      "            c.module_ = nothing             # PL_free(c->module)\n", "            c.module_ = c.module_           # PL_free(c->module)\n"),
    e("TAIL3-cleanup-keeps-table (KILL cleanupExtensions: PL_free of the names and the table)",
      "            c.extensions = nothing          # PL_free of each name, then of the table\n",
      "            c.extensions = c.extensions     # PL_free of each name, then of the table\n"),
    e("TAIL3-cleanup-only-first-cell (KILL cleanupExtensions: every cell)",
      "        next = c.next\n        if c.module_ !== nothing", "        next = nothing\n        if c.module_ !== nothing"),
    e("TAIL3-cleanup-clears-loaded (KILL cleanupExtensions: extensions_loaded is not touched)",
      "    chain.head = chain.tail = nothing\n    return nothing\nend\n\n", "    chain.head = chain.tail = nothing\n    chain.loaded = false\n    return nothing\nend\n\n"),
    e("TAIL3-cleanup-advance-reads-c-next (equivalent: the loop body never alters c.next)",
      "        c = next                            # PL_free(c)\n", "        c = c.next                          # PL_free(c)\n",
      equivalent="src/pl-ext.jl cleanupExtensions: `next = c.next` is read first and the body only sets `c.module_` and `c.extensions`, so `c.next` still equals `next`"),
    # MpAllocWrapper
    b("TAIL3-wrapper-no-default-realloc (KILL my_bf_realloc: the wrapper starts with default_realloc)",
      "MpAllocWrapper() = MpAllocWrapper(default_realloc, default_free)", "MpAllocWrapper() = MpAllocWrapper(nothing, default_free)"),
    b("TAIL3-wrapper-no-default-free (KILL my_bf_realloc: the wrapper starts with default_free)",
      "MpAllocWrapper() = MpAllocWrapper(default_realloc, default_free)", "MpAllocWrapper() = MpAllocWrapper(default_realloc, nothing)"),
    # my_bf_realloc
    b("TAIL3-realloc-old-size-is-size (KILL my_bf_realloc: the old size passed is 0)",
      "return f(ptr, 0, size)::Ptr{Cvoid}", "return f(ptr, size, size)::Ptr{Cvoid}"),
    b("TAIL3-realloc-new-size-is-0 (KILL my_bf_realloc: the new size is size)",
      "return f(ptr, 0, size)::Ptr{Cvoid}", "return f(ptr, 0, 0)::Ptr{Cvoid}"),
    b("TAIL3-realloc-test-flipped (KILL my_bf_realloc: the set function is called)",
      "    f = w.realloc_func\n    if f !== nothing\n", "    f = w.realloc_func\n    if f === nothing\n"),
    b("TAIL3-realloc-fallback-null (KILL my_bf_realloc: realloc(ptr, size) without a function)",
      "        return Libc.realloc(ptr, size)\n", "        return Ptr{Cvoid}(C_NULL)\n"),
    b("TAIL3-realloc-fallback-ignores-ptr (KILL my_bf_realloc: realloc of the given pointer keeps its contents)",
      "        return Libc.realloc(ptr, size)\n", "        return Libc.realloc(Ptr{Cvoid}(C_NULL), size)\n"),
    # my_bf_free
    b("TAIL3-free-test-flipped (KILL my_bf_free: the set function is called)",
      "    f = w.free_func\n    if f !== nothing\n", "    f = w.free_func\n    if f === nothing\n"),
    b("TAIL3-free-size-is-0 (KILL my_bf_free: the size is passed on)",
      "        f(ptr, size)\n    else\n", "        f(ptr, 0)\n    else\n"),
    b("TAIL3-free-does-not-call (KILL my_bf_free: free_func is called)",
      "        f(ptr, size)\n    else\n", "        nothing\n    else\n"),
    b("TAIL3-free-fallback-leaks (equivalent: the fallback free only releases memory)",
      "        Libc.free(ptr)\n    end\n    return nothing\nend\n\n# PORT: pl-bf.c initBF", "        nothing\n    end\n    return nothing\nend\n\n# PORT: pl-bf.c initBF",
      equivalent="src/pl-bf.jl my_bf_free: `Libc.free(ptr)` has no result and no state a test can read; a block left allocated is not observable from Julia"),
    # bf_context_init! and initBF
    b("TAIL3-ctx-init-realloc-slot-takes-free (KILL initBF: the three fields)",
      "    s.realloc_func = realloc_func\n", "    s.realloc_func = free_func\n"),
    b("TAIL3-ctx-init-free-slot-takes-realloc (KILL initBF: the three fields)",
      "    s.free_func = free_func\n", "    s.free_func = realloc_func\n"),
    b("TAIL3-ctx-init-memset-dropped (equivalent: the three stores below overwrite the three fields)",
      "    s.realloc_func = nothing\n    s.free_func = nothing\n    s.realloc_func = realloc_func\n", "    s.realloc_func = realloc_func\n",
      equivalent="src/pl-bf.jl bf_context_init!: the stores of realloc_func and free_func that follow overwrite both fields, so the reset before them has no effect"),
    b("TAIL3-ctx-init-opaque-kept (KILL initBF: the opaque pointer is set)",
      "    s.realloc_opaque = realloc_opaque\n", "    s.realloc_opaque = Ptr{Cvoid}(UInt(1))\n"),
    b("TAIL3-initbf-realloc-size-plus-one (KILL initBF: the hook passes the size)",
      "    my_bf_realloc(h.w, opaque, ptr, size)\n", "    my_bf_realloc(h.w, opaque, ptr, size + 1)\n"),
    b("TAIL3-initbf-free-size-0 (KILL initBF: the hook passes the size)",
      "    my_bf_free(h.w, opaque, ptr, size)\n", "    my_bf_free(h.w, opaque, ptr, 0)\n"),
    b("TAIL3-initbf-opaque-not-null (KILL initBF: NULL is the opaque pointer)",
      "BfFreeHook{W}(w), Ptr{Cvoid}(C_NULL)", "BfFreeHook{W}(w), Ptr{Cvoid}(UInt(7))"),
    # bf_not_implemented
    b("TAIL3-notimpl-text-lowercase (KILL bf_not_implemented: the message)",
      'print(io, "LibBF: Not implemented: ", msg, "\\n")', 'print(io, "LibBF: not implemented: ", msg, "\\n")'),
    b("TAIL3-notimpl-no-newline (KILL bf_not_implemented: the newline)",
      'print(io, "LibBF: Not implemented: ", msg, "\\n")', 'print(io, "LibBF: Not implemented: ", msg)'),
    b("TAIL3-notimpl-drops-msg (KILL bf_not_implemented: the argument)",
      'print(io, "LibBF: Not implemented: ", msg, "\\n")', 'print(io, "LibBF: Not implemented: ", "\\n")'),
    b("TAIL3-notimpl-stdout (KILL bf_not_implemented: the one-argument method writes to stderr)",
      "bf_not_implemented(_std_io(Base.stderr, 2), msg)", "bf_not_implemented(_std_io(Base.stdout, 1), msg)"),
]
