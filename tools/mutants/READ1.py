# ORIGINAL: READ1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/READ1.py - the mutation battery of free_read_data and discard_pframe (pl-read.c: src/pl-read.jl) with the calls
# that now run them (complex_term's failure path, read_term_from_stream's retry and exit, atom_to_term, read/2). Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant no
# test can tell from the original. KILL names the testsets of test/core_lang/test_read1_swipl.jl EXPECTED to fail: nothing was
# compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file.
# TARGETS (audit D-0238): the mutated code runs in every test that reads a term: the READ1 file, the reader's own files and the
# stream readers.
T = ["test/core_lang/test_read1_swipl.jl"]
READERS = T + [
    "test/core_lang/test_read_swipl.jl",
    "test/core_lang/test_read_dict_swipl.jl",
    "test/core_text/test_read_term_swipl.jl",
    "test/core_text/test_read_stream_swipl.jl",
    "test/core_text/test_syntax.jl",
]
TARGETS = READERS                              # the baseline's (mutate_ci.py plan reads TARGETS): the union
F = "src/pl-read.jl"


def m(i, old, new, targets=READERS, equivalent=None):
    d = dict(id=i, file=F, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


QQEND = "    _qq_unregister!(rd)                             # the read data is gone: so is its handle (`_QQ_LIVE`)\n"
BASE = "    rb.base = empty!(rd.nobase)                     # if( rdbase && rdbase != rb.fast ) PL_free(rdbase)\n"
VARBUF = "    empty!(vt.var_buffer)                           # discardBuffer(&var_name_buffer), discardBuffer(&var_buffer)\n"
HASH = "    vt.var_hash_size = 0                            # if( var_hash_size ) PL_free(var_buckets)\n"
OUTQ = "    empty!(rd.op.out_queue)                         # discardBuffer(&_PL_rd->op.out_queue)\n"
SIDEQ = "    empty!(rd.op.side_queue)                        # discardBuffer(&_PL_rd->op.side_queue)\n"
TSTACK = "    init_term_stack(rd)                             # clear_term_stack(_PL_rd)\n"
DISCARD_IF = "    if f.kind == PF_COMPOUND\n        f.compound_functor = nothing"
DISCARD_ASSIGN = "        f.compound_functor = nothing                # PL_unregister_atom(f->u.compound.functor)\n"

MUTANTS = [
    m("READ1-free-base-kept (KILL free_read_data: every buffer, never used)", BASE, "    nothing\n"),
    m("READ1-free-size-one (KILL free_read_data: every buffer, never used)",
      "    rb.size = 0\n    rb.here = 0\n", "    rb.size = 1\n    rb.here = 0\n"),
    m("READ1-free-here-one (KILL free_read_data: every buffer)",
      "    rb.here = 0\n    rb.end_ = 0\n", "    rb.here = 1\n    rb.end_ = 0\n"),
    m("READ1-free-end-one (KILL free_read_data: every buffer)",
      "    rb.end_ = 0\n    a = rd.locked\n", "    rb.end_ = 1\n    a = rd.locked\n"),
    m("READ1-free-vars-kept (KILL free_read_data: every buffer, never used, after a real read_term)",
      VARBUF, "    nothing\n"),
    m("READ1-free-hash-kept (KILL free_read_data: every buffer)", HASH, "    nothing\n"),
    m("READ1-free-hash-one (KILL free_read_data: every buffer)",
      HASH, HASH.replace("= 0 ", "= 1 ")),
    m("READ1-free-buckets-kept (KILL free_read_data: every buffer)",
      "    empty!(vt.var_buckets)\n", "    nothing\n"),
    m("READ1-free-out-kept (KILL free_read_data: every buffer)", OUTQ, "    nothing\n"),
    m("READ1-free-side-kept (KILL free_read_data: every buffer)", SIDEQ, "    nothing\n"),
    m("READ1-free-out-twice-side-kept (KILL free_read_data: every buffer)",
      SIDEQ, OUTQ),
    m("READ1-free-term-stack-kept (KILL free_read_data: every buffer, never used, after a real read_term)",
      TSTACK, "    nothing\n"),
    m("READ1-free-term-stack-top-only (KILL free_read_data: every buffer, freed twice)",
      TSTACK, "    rd.term_stack.top = 0\n"),
    m("READ1-free-returns-rd (KILL free_read_data: every buffer: `=== nothing`)",
      TSTACK + QQEND + "    return nothing\n", TSTACK + QQEND + "    return rd\n"),
    m("READ1-discard-not-compound (KILL discard_pframe: a compound frame, the other kinds)",
      DISCARD_IF, "    if f.kind != PF_COMPOUND\n        f.compound_functor = nothing"),
    m("READ1-discard-blob-kind (KILL discard_pframe: a compound frame, the other kinds)",
      DISCARD_IF, "    if f.kind == PF_BLOB\n        f.compound_functor = nothing"),
    m("READ1-discard-any-kind (KILL discard_pframe: the other kinds keep what they hold)",
      DISCARD_IF, "    if f.kind != PF_NONE\n        f.compound_functor = nothing"),
    m("READ1-discard-functor-kept (KILL discard_pframe: a compound frame)",
      DISCARD_ASSIGN, "        nothing\n"),
    m("READ1-discard-bracket-functor (KILL discard_pframe: a compound frame)",
      DISCARD_ASSIGN, DISCARD_ASSIGN.replace("compound_functor", "bracket_functor", 1)),
    m("READ1-discard-arity-reset (KILL discard_pframe: a compound frame, nothing else changes)",
      DISCARD_ASSIGN, DISCARD_ASSIGN + "        f.compound_arity = 0\n"),
    m("READ1-discard-returns-frame (KILL discard_pframe: `=== nothing`, and the ::Nothing return type)",
      DISCARD_ASSIGN + "    end\n    return nothing\n", DISCARD_ASSIGN + "    end\n    return f\n"),
    # the calls: rd is a local of each function, nothing reads it after the call
    m("READ1-retry-no-free",
      "            free_read_data(rd)\n            continue                                # goto retry\n",
      "            continue                                # goto retry\n",
      equivalent="src/pl-read.jl:read_term_from_stream (the retry): `rd` is the loop body's local and the next iteration makes a new one with init_read_data, so the freed buffers are garbage either way; no test can read them"),
    m("READ1-exit-no-free",
      "        PL_close_foreign_frame(ld, fid)\n        free_read_data(rd)\n        return rval\n",
      "        PL_close_foreign_frame(ld, fid)\n        return rval\n",
      equivalent="src/pl-read.jl:read_term_from_stream (the exit): `rd` goes out of scope with the return and holds nothing the answer uses; the freed buffers are garbage either way"),
    m("READ1-atom-to-term-no-free (KILL qk07: the handle outlives the read)",
      "    free_read_data(rd)\n    Sclose(stream, ld)\n    copy_source_location!(ld.read_source, oldsrc)    #",
      "    Sclose(stream, ld)\n    copy_source_location!(ld.read_source, oldsrc)    #",
      targets=["test/core_text/test_quasi_quotation_swipl.jl"]),
    m("READ1-read2-no-free",
      "    free_read_data(rd)\n\n    Sferror(s) != 0 && return streamStatus(ld, s) ? FTRUE : FFALSE\n",
      "\n    Sferror(s) != 0 && return streamStatus(ld, s) ? FTRUE : FFALSE\n",
      targets=["test/core_text/test_quasi_quotation_swipl.jl"]),   # killed by qk08: the handle outlives the read
    m("READ1-failed-frames-not-discarded",
      "        discard_pframe(rd.frames[rd.nframes])\n", "",
      equivalent="src/pl-read.jl:complex_term (failed_rc): a popped frame is cleared by `push_pframe!` before its next use; `discard_pframe` only drops the functor reference of a frame no one reads again"),
    m("READ1-failed-frames-one-only",
      "    while rd.nframes > 0                            # while( popSegStack(&stack, &frame, pframe) )\n",
      "    if rd.nframes > 0                               # while( popSegStack(&stack, &frame, pframe) )\n",
      equivalent="src/pl-read.jl:complex_term (failed_rc): `complex_term` and `free_read_data` set `nframes` to 0, and `push_pframe!` clears a frame before its next use; only the first frame's functor reference is dropped, and nothing reads it"),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/core_text/test_quasi_quotation_swipl.jl",
]
