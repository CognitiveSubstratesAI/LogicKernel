# ORIGINAL: S13PKGNB's mutant list — no swipl-devel counterpart.
# tools/mutants/S13PKGNB.py — the mutation battery of S13PKGNB (the package C names of pkgnames_B: sockcommon.c's
# `tcp_seek_null`, unix.c's `seek_error`, nonblockio.c's `nbio_fd`). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13csock2_swipl.jl"]
U = ["test/library/test_s13cunix_swipl.jl"]
TARGETS = T + U
S = "packages/clib/socket.jl"
X = "packages/clib/unix.jl"
N = "packages/clib/nonblockio.jl"

MUTANTS = [
    dict(id='PKGNB-S1 a socket stream has no seek function', file=S, targets=T,
         old='})::Int = SSLOT_SEEK\n',
         new='})::Int = 0\n'),
    dict(id='PKGNB-U1 a detached stream has no seek function', file=X, targets=U,
         old='(::unix_dummy)::Int = SSLOT_SEEK',
         new='(::unix_dummy)::Int = 0'),
    dict(id='PKGNB-N1 nbio_fd of an open socket answers -1', file=N, targets=T,
         old='    return s.socket\nend\n\n# PORT: nonblockio.c is_nbio_socket',
         new='    return Cint(-1)\nend\n\n# PORT: nonblockio.c is_nbio_socket'),
]
