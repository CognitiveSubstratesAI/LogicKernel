# Mutants of S13ROWS11: the waits inside the open(2) of a FIFO and a large write(2), and three rows of the predicate tables that only the
# boot's own list (test_boot_image_swipl_rows.out, swipl 11.1.0's) holds. NOT RUN.
R = "test/files/test_s13rows11_swipl.jl"
G = "test/files/test_s13divstr_signal_swipl.jl"
B = "test/db/test_boot_image_swipl.jl"
E = "test/files/test_s13divstr5_swipl.jl"
L = "test/library/test_s13edit3_wb.jl"
TARGETS = [R, G, B, E, L]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


S = "src/os/pl-stream.jl"
MUTANTS = [
    m("S13ROWS11-1 a FIFO is opened by the call that waits (KILL the wait for a FIFO's other end)", S,
      "        return isfifo(path)\n", "        return false\n", [R]),
    m("S13ROWS11-2 a reader does not wait for a writer (KILL the wait for a FIFO's other end)", S,
      "    return n != 0\n", "    return true\n", [R]),
    m("S13ROWS11-3 a writer that is silent is not seen (KILL row silent_writer)", S,
      "    return n != 0\n", "    return n > 0\n", [R]),
    m("S13ROWS11-4 the descriptor stays non-blocking (KILL the wait for a FIFO's other end)", S,
      "    _c_fcntl(fd, F_SETFL, _c_fcntl(fd, F_GETFL, 0) & ~nonblock)\n", "", [R]),
    m("S13ROWS11-5 a large write is one call (KILL more bytes than a pipe takes)", S,
      "    return S_PIPE_ROOM\n", "    return size\n", [R, G, E]),
    m("S13ROWS11-6 the steps of a large write start at its first byte (KILL more bytes than a pipe takes)", S,
      "pointer(buf, from + done)::Ptr{Cvoid}", "pointer(buf, from)::Ptr{Cvoid}", [R, G, E]),
    m("S13ROWS11-9 a signal does not end libedit's plain read (KILL the read without the line editor)", "packages/libedit/libedit4pl.jl",
      "                Libc.errno(EL_EINTR)\n                return -1\n", "                nothing\n", [L]),
    m("S13ROWS11-7 no tmp_directory/2 (KILL the boot image's predicates == swipl's boot)", "src/os/pl-files.jl",
      '    PL_extension("tmp_directory", 2, pl_tmp_directory2_va, PL_FA_VARARGS),\n', "", [B]),
    m("S13ROWS11-8 is_address/1 is called ISO (KILL the boot image's predicates == swipl's boot)", "src/pl-prims.jl",
      'PL_extension("is_address", 1, pl_is_address1_va, PL_FA_VARARGS)',
      'PL_extension("is_address", 1, pl_is_address1_va, PL_FA_ISO | PL_FA_VARARGS)', [B]),
]
