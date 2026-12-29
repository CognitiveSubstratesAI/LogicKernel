# ORIGINAL: S13DIVSTR12's mutant list: no swipl-devel counterpart.
# Mutation battery of set_system_IO/3's release, the warning of getStreamContext
# (os/pl-file.c) and free_tmp_name (os/pl-os.c).
# Format: tools/mutate_drive.py's. NOT RUN: every KILL is an EXPECTATION read off the tests named, none observed.
# Without a row: getIOStreams' CMP_ERROR (no row makes the comparison raise) and the names of a locale that is not UTF-8.
TARGETS = [
    "test/files/test_s13divstr12_swipl.jl",
    "test/files/test_s13divstr10_swipl.jl",
    "test/files/test_open_close_swipl.jl",
]
F = "src/os/pl-file.jl"
O = "src/os/pl-os.jl"


def m(id, old, new, file=F):
    return dict(id="DIVSTR12-" + id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("L1 the error stream that is the output stays locked (KILL the lock set)",
      "        releaseStream(error)                                # (also when it is `out` under another name: locked twice)\n",
      "        error === out || releaseStream(error)\n"),
    m("W1 no warning for an erased stream (KILL the warning set)",
      "    if s.context == 0 && (s.magic != SIO_MAGIC || s.erased || s.context_closed)\n", "    if false\n"),
    m("W2 the warning for every new stream (KILL the warning set)",
      "    if s.context == 0 && (s.magic != SIO_MAGIC || s.erased || s.context_closed)\n", "    if s.context == 0\n"),
    m("T1 the temporary file stays (KILL tmp_deleted and the name set)",
      "free_tmp_name(name::String, kind::Int)::Bool = remove_tmp_entry(name, kind)",
      "free_tmp_name(name::String, kind::Int)::Bool = true", O),
    m("N1 the name of an opened file is not decoded to an atom (KILL the name set)",
      "    isascii(path) && return mk_sym(T, Symbol(path))\n", "    isascii(path) && return mk_sym(T, Symbol(\"\"))\n"),
    m("P1 a stream blob prints its number in decimal (KILL the blob set)",
      '_stream_ref_hex(n::Int)::String = "0x" * string(n; base=16)', '_stream_ref_hex(n::Int)::String = "0x" * string(n; base=10)'),
    m("C1 an unset current stream just fails (KILL the current_input set)",
      "        cur === nothing && return no_stream(ld, 0, name)\n", "        cur === nothing && return false\n"),
]
