# ORIGINAL: S13REST1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13REST1.py - the small functions of the packages' C files written by S13REST1. NOT RUN (edit-only).
W = "test/library/test_s13rest1_wb.jl"
F = "test/library/test_s13cppx_ffi.jl"
TARGETS = [W, F]
Q = "packages/sgml/quote.jl"
X = "packages/cpp/test_ffi.jl"


def m(id, file, old, new, targets=(W,)):
    return dict(id=id, file=file, targets=list(targets), old=old, new=new)


MUTANTS = [
    m("S13REST1-Q1 init_buf leaves what is in the buffer (KILL isempty(b))", Q,
      "init_buf(b::Vector{E}) where {E <: Union{UInt8, UInt32}} = empty!(b)", "init_buf(b::Vector{E}) where {E <: Union{UInt8, UInt32}} = b"),
    m("S13REST1-Q2 used_buf counts characters, not bytes (KILL used_buf(w) == 20)", Q,
      "used_buf(b::Vector{E}) where {E <: Union{UInt8, UInt32}} = sizeof(b)", "used_buf(b::Vector{E}) where {E <: Union{UInt8, UInt32}} = length(b)"),
    m("S13REST1-R1 empty_charbuf keeps the bytes (KILL isempty(cb))", "packages/redis/redis4pl.jl",
      "    empty!(cb)\n    return nothing\n", "    return nothing\n"),
    m("S13REST1-J1 get_wchar stays at its place (KILL (2, 65))", "packages/json/json.jl",
      "::Tuple{Int, Int} = (i + 1, Int(in_[i]))", "::Tuple{Int, Int} = (i, Int(in_[i]))"),
    m("S13REST1-N1 nt_initBuf keeps the text (KILL size(s) == 0)", "packages/semweb/ntriples.jl",
      "    empty!(b)\n    return nothing\n", "    return nothing\n"),
    m("S13REST1-T1 ttl_initBuf keeps the text (KILL size(s) == 0)", "packages/semweb/turtle.jl",
      "    empty!(b)\n    return nothing\n", "    return nothing\n"),
    m("S13REST1-P1 ensure_stack_resources closes its frame only (KILL t1 + 1: the references stay)", "packages/clib/process.jl",
      "    PL_discard_foreign_frame(ld, fid)\n    return true\n", "    return true\n"),
    m("S13REST1-S1 set_bit does nothing (KILL is_set(v, 3))", "packages/clib/time.jl",
      "    push!(v, bit)\n    return true\n", "    return true\n"),
    m("S13REST1-S2 uninstall_time leaves the schedule (KILL stop)", "packages/clib/time.jl",
      "    cleanup(gd, ld)\n    return nothing\nend\n", "    return nothing\nend\n"),
    m("S13REST1-F1 PL_S_YIELD is no status (KILL the row of 255)", X,
      "        elseif rc == PL_S_YIELD\n            (true, \"yield\")\n", "", (F,)),
    m("S13REST1-F2 the flag PL_Q_EXT_STATUS is not read (KILL the rows with flags 0)", X,
      "status_str = if (flags & Int(PL_Q_EXT_STATUS)) != 0\n", "status_str = if true\n", (F,)),
    m("S13REST1-F3 int_info_ffi swaps its second and third number (KILL int_info(n, 1, -2, 3))", X,
      "        !PL_put_int64(ld, i2_t, i2) ||\n", "        !PL_put_int64(ld, i2_t, i3) ||\n", (F,)),
]
