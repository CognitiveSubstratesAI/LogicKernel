# ORIGINAL: S13DIVFLI's mutant list - a test tool with no swipl-devel counterpart.
# tools/mutants/S13DIVFLI.py - the mutation battery of test/core_lang/test_s13divfli_wb.jl over src/pl-fli.jl: PL_skip_list's tail,
# PL_get_list_nchars's flags, PL_unify_float's comparison, input_on_stream's descriptor, the `valid_*` checks of the functions
# upstream has in one form only, and the last sixteen API stubs. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur
# EXACTLY once), `new`, `targets`. KILL names the testset EXPECTED to fail; nothing was run, the verdicts are the battery's.
W = "test/core_lang/test_s13divfli_wb.jl"
TARGETS = [
    W,
    "test/core_lang/test_fli2_swipl.jl",
    "test/core_lang/test_fli5_swipl.jl",
    "test/core_lang/test_fli_left8_wb.jl",
    "test/core_lang/test_fli_api1_cells.jl",
    "test/core_lang/test_fligap1_wb.jl",
]
T = TARGETS
F = "src/pl-fli.jl"


def m(i, old, new, file=F, targets=T):
    return dict(id="S13DIVFLI-" + i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("skip-no-unify (KILL PL_skip_list with a tail)", "        unify_ptrs_cells(ld, -(tail + 1), t)   ", "        nothing   "),
    m("skip-no-clear (KILL PL_skip_list with a tail)",
      "        ld.slots[tail + 1] = word(0)                                  # setVar(*t2)",
      "        nothing                                  # setVar(*t2)"),
    m("skip-local-partial (KILL PL_skip_list with a tail: the unbound local variable)",
      "        k == DU_CELL && !isVar(t > 0 ? ld.gstack[t] : ld.slots[-t]) &&", "        false &&"),
    m("skip-tail-unchecked (KILL PL_skip_list with a tail: the freed reference)",
      "        valid_user_term_t(ld, tail) ", "        nothing "),
    m("list-flags-dropped (KILL PL_get_list_nchars, PL_get_list_chars and their buffer)",
      "    b, _ = codes_or_chars_to_buffer(ld, l, Int(flags), false)", "    b, _ = codes_or_chars_to_buffer(ld, l, 0, false)"),
    m("list-malloc-keeps (KILL PL_get_list_nchars, PL_get_list_chars and their buffer)",
      "        sb === nothing || unfindBuffer(ld.fli, sb.buf, Int(flags))", "        nothing"),
    m("list-chars-flags (KILL PL_get_list_nchars, PL_get_list_chars and their buffer)",
      "    return PL_get_list_nchars(ld, l, flags) ", "    return PL_get_list_nchars(ld, l) "),
    m("float-identity (KILL PL_unify_float compares by value: the zeros)",
      "    return isFloat(v) && float_value(v) == f ", "    return isFloat(v) && float_value(v) === f "),
    m("float-any-number (KILL PL_unify_float compares by value: the integer)",
      "    (k == DU_VALUE && !isTaggedIntW(w)) || return false\n    v = _indirect_value(ld, w)\n    return isFloat(v)",
      "    k == DU_VALUE || return false\n    isTaggedIntW(w) && return valInt(w) == f\n    v = _indirect_value(ld, w)\n    return isFloat(v)"),
    m("input-no-fileno (KILL input_on_stream asks Sfileno first)",
      "    fd = Sfileno(in)                                    #", "    fd = -1                                    #"),
    m("clear-silent (KILL PL_clear_foreign_exception reports and drops the exception)",
      "    if serror !== nothing && def !== nothing\n        tid", "    if false\n        tid"),
    m("clear-keeps (KILL PL_clear_foreign_exception reports and drops the exception)",
      "            PL_write_term(gd, ld, serror, ex, 1200, PL_WRT_NEWLINE)\n            PL_close_foreign_frame(ld, fid)\n        end\n    end\n\n    PL_clear_exception(ld)",
      "            PL_write_term(gd, ld, serror, ex, 1200, PL_WRT_NEWLINE)\n            PL_close_foreign_frame(ld, fid)\n        end\n    end\n"),
    m("bind-saved-state (KILL bindForeign keeps the flags)",
      "    if (def.flags & P_FOREIGN) != 0 && def.impl_foreign_function == 0 ", "    if false "),
    m("cons-list-v-elem (KILL validate_api: the second handles)",
      "            valid_term_t(ld, elems + i) ", "            nothing "),
    m("wchars-tail (KILL validate_api: the second handles)",
      "    tail != 0 && valid_term_t(ld, tail) ", "    nothing "),
    m("free-blob-atom (KILL validate_api: the second handles)",
      "    valid_atom_t(ld, a)                                 # valid_atom_t(a)\n    atoms = ld.atoms",
      "    nothing                                 # valid_atom_t(a)\n    atoms = ld.atoms"),
    m("record-unchecked (KILL validate_api: a bad handle)",
      "    valid_term_t(ld, t)                                 # valid_term_t(t)\n    return compileTermToHeap(ld, t, R_DUPLICATE)",
      "    return compileTermToHeap(ld, t, R_DUPLICATE)"),
    m("put-nil-plain-check (KILL validate_api: an argument of a foreign predicate)",
      "    valid_user_term_t(ld, l)                            # valid_user_term_t(l)\n    return PL_put_atom(ld, l, mk_nil(T))",
      "    valid_term_t(ld, l)                            # valid_user_term_t(l)\n    return PL_put_atom(ld, l, mk_nil(T))"),
    m("get-uint64-unchecked (KILL validate_api: a bad handle)",
      "    valid_term_t(ld, t)                                 # valid_term_t(t)\n    return pl_get_uint64(ld, t, false)",
      "    return pl_get_uint64(ld, t, false)"),
    m("int64-ex (KILL the last sixteen stubs answer as their LD forms: no type error)",
      "    return unify_int64_ex(ld, t, i, false)\nend\n\n# PORT: pl-fli.c PL_unify_pointer as",
      "    return unify_int64_ex(ld, t, i, true)\nend\n\n# PORT: pl-fli.c PL_unify_pointer as"),
    m("strip-module-raw (KILL validate_api: the second handles)", "    valid_term_t(ld, raw)                               # valid_term_t(raw)\n    valid_term_t(ld, plain)",
      "    valid_term_t(ld, plain)"),
]
# S13DIVFLI4: the room checks, the string buffers, the closure branch, the `char` of PL_atom_wchars and PL_quote
_ROOM = "    ensureGlobalSpace(ld, %s) || return false"
for name, n, after in (
    ("cons-list", "3", "                # ensureGlobalSpace(3, ALLOW_GC); no collection here (docs/g1gc_safe_points.md)\n    a = _alloc"),
    ("cons-functorv", "1 + N", "                # ensureGlobalSpace(1+arity, ALLOW_GC)"),
    ("put-list", "3", "                # allocGlobal(): the room, or its error"),
    ("unify-xpce", "2", "                # ensureGlobalSpace(2, ALLOW_GC)"),
    ("put-xpce-i", "2", "                # allocGlobal(): the room, or its error\n    p = _alloc_compound!(ld, _functor_at_sign1(ld), 1)      # Word a = allocGlobal(2); *a++ = FUNCTOR_at_sign1\n    ld.gstack[p + 1] = w "),
    ("put-xpce-a", "2", "                # allocGlobal(): the room, or its error\n    p = _alloc_compound!(ld, _functor_at_sign1(ld), 1)      # Word a = allocGlobal(2); *a++ = FUNCTOR_at_sign1\n    ld.gstack[p + 1] = _atom_word!"),
    ("cons-list-v", "3 * count", ""), ("cons-functor-v", "1 + arity", "        # ensureGlobalSpace(1+arity, ALLOW_GC)"),
    ("put-functor", "1 + arity", "        # allocGlobal(): the room, or its error"),
    ("unify-functor", "1 + arity", "    # ensureGlobalSpace(needed, ALLOW_GC); the collection is the caller's (docs/g1gc_safe_points.md)\n            a = "),
    ("unify-compound", "1 + arity", "    # ensureGlobalSpace(needed, ALLOW_GC); the collection is the caller's (docs/g1gc_safe_points.md)\n        a = "),
    ("unify-list", "3", "            # ensureGlobalSpace(3, ALLOW_GC)"),
):
    old = _ROOM % n + after
    MUTANTS.append(m("room-%s (KILL the room of the global stack is asked for)" % name, old, old.replace(_ROOM % n, "    true || return false", 1)))
# The two lists of characters ask with ALLOW_GC (S13DIVSTR8).
for name in ("ncodes", "nchars"):
    old = "        ensureGlobalSpace(ld, len * 3, ALLOW_GC, :PL_put_list_%s) || return false " % name
    MUTANTS.append(m("room-put-%s (KILL the room of the global stack is asked for)" % name, old, "        true || return false "))
MUTANTS += [
    m("wchars-no-buffer (KILL PL_atom_wchars and PL_quote take a string buffer)",
      "        findBuffer(ld, BUF_STACK)                           # Buffer b = findBuffer(BUF_STACK), left to the mark or the frame\n        return (x.length",
      "        return (x.length"),
    m("wchars-unsigned (KILL test_fli10_wb PL_atom_wchars: the row above 0x7f)", "UInt32[(c % Cchar) % UInt32 for c in", "UInt32[UInt32(c) for c in"),
    m("quote-no-buffer (KILL PL_atom_wchars and PL_quote take a string buffer)",
      "    findBuffer(ld, BUF_STACK)                               # Buffer b = findBuffer(BUF_STACK), left to the mark or the frame\n    ch = ", "    ch = "),
    m("quote-byte (KILL PL_atom_wchars and PL_quote take a string buffer: the byte 0xe9)", "(c % Cchar) == chr && push!(b, ch)", "c == ch && push!(b, ch)"),
    m("callable-closure-arity (KILL PL_is_callable: a compound named by a closure)",
      "return c !== nothing &&\n               c.def.arity == arityFunctor(", "return c !== nothing &&\n               0 < arityFunctor("),
    m("callable-no-closure (KILL PL_is_callable: a compound named by a closure)",
      "c = is_blob(h) ? closure_of_word(_query_gd(ld), name) : nothing", "c = false ? closure_of_word(_query_gd(ld), name) : nothing"),
]
# every other stub: its check dropped
for name, call in (
    ("atom", "PL_unify_atom(ld, t, a)"), ("functor", "PL_unify_functor(ld, t, name, arity)"), ("integer", "PL_unify_integer(ld, t, i)"),
    ("pointer", "PL_unify_pointer(ld, t, ptr)"), ("float", "PL_unify_float(ld, t, f)"), ("bool", "PL_unify_bool(ld, t, val)"),
    ("nil", "PL_unify_nil(ld, t)"), ("atomic", "PL_unify_atomic(ld, t, a)"), ("get-blob", "PL_get_blob(ld, t)"),
    ("termv", "PL_unify_termv(gd, ld, t, args)\nend\n\n# PORT: pl-fli.c PL_unify_term as"),
):
    MUTANTS.append(m("stub-%s-no-gate (KILL validate_api: a bad handle)" % name,
                     "    valid_term_t(ld, t)                                 # valid_term_t(t)\n    return " + call, "    return " + call))
# S13DIVFLI5: the warnings and the frame of copy_exception, PL_raise_exception, PL_put_dict's checks, PL_blob_data's, PL_unify_output's room,
# PL_open_resource, PL_action, PL_query, PL_print_message. No row for setVar(*valTermRef(exception_bin)): copy_exception! writes the slot on every path.
SL = ["test/core_lang/test_stack_limit.jl"]
A1 = ["test/core_lang/test_fli_api1_cells.jl"]
MUTANTS += [
    m("warn-context (KILL f1b: copy_exception!'s fallbacks: the first warning)",
      "                _Serror_warning(\n                    ld, \"WARNING: Removed", "                false && _Serror_warning(\n                    ld, \"WARNING: Removed", targets=SL),
    m("warn-global (KILL f1b: copy_exception!'s fallbacks: the second warning)",
      "            _Serror_warning(\n                ld, \"WARNING: cannot", "            false && _Serror_warning(\n                ld, \"WARNING: cannot", targets=SL),
    m("warn-mapped (KILL f1b: copy_exception!'s fallbacks: the third warning)",
      "    _Serror_warning(ld, \"WARNING: mapped", "    false && _Serror_warning(ld, \"WARNING: mapped", targets=SL),
    m("warn-no-stream (KILL f1b: copy_exception!'s fallbacks: the engine without user_error)",
      "    s === nothing || Sdprintf(s, text)", "    Sdprintf(s, text)", targets=SL),
    m("raise-same-ref (KILL PL_raise_exception: the pending ball again)",
      "    if !PL_same_term(ld, exception, ld.exception_bin) ", "    if exception != ld.exception_bin "),
    m("raise-variable (KILL PL_raise_exception: a variable is a fatal error)",
      "    if PL_is_variable(ld, exception)                        # internal error", "    if false                        # internal error"),
    m("raise-variable-silent (KILL PL_raise_exception: a variable is a fatal error)",
      "        Base.invokelatest(fatalError, _query_gd(ld), ld, \"Cannot throw", "        false && Base.invokelatest(fatalError, _query_gd(ld), ld, \"Cannot throw"),
    m("dict-t-unchecked (KILL validate_api: a bad handle; an argument of a foreign predicate)",
      "    valid_user_term_t(ld, t)                                # valid_user_term_t(t)\n    tag", "    tag", file="src/pl-dict.jl"),
    m("dict-value-unchecked (KILL validate_api: the second handles)",
      "        valid_term_t(ld, values + i) ", "        nothing ", file="src/pl-dict.jl"),
    m("dict-not-global (KILL PL_put_dict makes a variable of a reference global first)",
      "        globalizeTermRef(ld, values + i, 0) || return false", "        true || return false", file="src/pl-dict.jl"),
    m("dict-global-ignored (KILL PL_put_dict: a variable that finds no room)",
      "        globalizeTermRef(ld, values + i, 0) || return false", "        globalizeTermRef(ld, values + i, 0)", file="src/pl-dict.jl"),
    m("blob-data-unchecked (KILL validate_api: the second handles)",
      "    valid_atom_t(ld, a)                                     # valid_atom_t(a)\n    return PL_blob_data(ld.atoms, a)", "    return PL_blob_data(ld.atoms, a)"),
    m("output-no-room (KILL PL_unify_output asks for the room of the global stack)",
      "        hasStackSpace(ld, 0)                                # hasGlobalSpace(0)", "        true                                # hasGlobalSpace(0)"),
    m("resource-errno (KILL LK-ONLY: PL_open_resource sets errno)",
      "    s === nothing && Libc.errno(ENOENT) ", "    nothing ", targets=A1),
    m("resource-pair (KILL LK-ONLY: PL_open_resource: the stream itself)",
      "        s = PL_get_stream_handle(ld, t0 + 2) ", "        s = nothing ", targets=A1),
    m("guiapp-dropped (KILL LK-ONLY: PL_action GUIAPP)", "        gd.os_gui_app = Int(args[1]) ", "        nothing ", targets=A1),
    m("getc-no-poptty (KILL LK-ONLY: PL_query: GETC restores the terminal mode)",
      "        PopTty(gd, ld, s, gd.os_tty.tab, false) ", "        nothing ", targets=A1),
    m("getc-poptty-free (KILL LK-ONLY: PL_query: GETC keeps the saved state)",
      "        PopTty(gd, ld, s, gd.os_tty.tab, false) ", "        PopTty(gd, ld, s, gd.os_tty.tab, true) ", targets=A1),
    m("print-args-dropped (KILL PL_print_message builds the message from its arguments)",
      " : PL_unify_termv(gd, ld, av + 1, msg)\n", " : true\n", file="src/pl-error.jl"),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/core_lang/test_stack_limit.jl",
]
