# ORIGINAL: the mutant list of S13TGTTHR (red files of the 11.1.0 line: threads, streams, stacks) - no swipl-devel counterpart.
# NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13TGTTHR.py
A3 = "test/core_lang/test_thr_a3_class_a_swipl.jl"
A5 = "test/core_lang/test_s13agcr5_swipl.jl"
A2 = "test/core_lang/test_s13agcr2_swipl.jl"
D = "test/core_lang/test_thra23_swipl.jl"
WC = "test/files/test_stream_wchar_swipl.jl"
SL = "test/core_lang/test_stack_limit.jl"
UR = "test/library/test_s13curi_swipl.jl"
CS = "test/library/test_s13cstack_swipl.jl"
TARGETS = [A3, A5, A2, D, WC, SL, UR, CS]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13TGTTHR-1 symbol_thread_handle: NULL_ATOM is looked up", "src/pl-thread.jl",
      "    w == 0 && return nothing                        # a && ...: NULL_ATOM\n", "", [A3]),
    m("S13TGTTHR-2 discard_thread: the handle of a record someone joins keeps it", "src/pl-thread.jl",
      "                h.info = nothing\n                info.discarded = nothing\n                unlock(handle_mutex)\n                return nothing\n",
      "                info.discarded = nothing\n                unlock(handle_mutex)\n                return nothing\n", [D]),
    m("S13TGTTHR-3 Sgetcode: a wide character that is no code point is given", "src/os/pl-stream.jl",
      '    if !VALID_CODE_POINT(c)\n        Sseterr(s, SIO_WARN, "Illegal UCS character")\n        return UTF8_MALFORMED_REPLACEMENT\n    end\n    return c\n',
      "    return c\n", [WC]),
    m("S13TGTTHR-4 trim_stack: the whole reserve without room", "src/pl-setup.jl",
      "        room = _globalMax(ld) - ld.gTop                     # roomStackP(s)\n        if room < reduce\n",
      "        room = _globalMax(ld) - ld.gTop                     # roomStackP(s)\n        if 0 < room < reduce\n", [SL]),
    m("S13TGTTHR-5 the loader: the clause's atoms are not counted", "src/pl-comp.jl",
      "        a -> islocal ? register_local_clause_atom(a, gd) : register_clause_atom(a, gd, ld),\n",
      "        a -> true,\n", [A2]),
    m("S13TGTTHR-6 create_thread_handle: a detached thread holds no reference", "src/pl-thread.jl",
      "                PL_register_atom(gd.atoms, w)       # see free_thread_info()\n",
      "                nothing\n", [A5]),
    m("S13TGTTHR-7 uri: a two-byte sequence is never overlong", "packages/clib/uri.jl",
      "get_encoded_utf8_cont(s, in, 1, c1 & 0x1f), Int(0x80)\n", "get_encoded_utf8_cont(s, in, 1, c1 & 0x1f), 0\n", [UR]),
    # S13TGTTHR2: the run loop's own limit
    m("S13TGTTHR-8 the call port: the sizes of the stacks decide", "src/pl-wam.jl",
      "!ld.exception_processing && _stacks_over_limit(ld)\n", "!ld.exception_processing\n", [SL, CS]),
    m("S13TGTTHR-9 the call port: the trail meets no limit", "src/pl-alloc.jl",
      "needStack(ld, :local) + needStack(ld, :global) + needStack(ld, :trail) >", "needStack(ld, :local) + needStack(ld, :global) >", [SL]),
]
