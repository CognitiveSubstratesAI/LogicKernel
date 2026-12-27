# ORIGINAL: S13CUID's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CUID.py — the mutation battery of S13CUID (library(uid): packages/clib/uid.c and its static-extension
# entry). Format: tools/mutate_drive.py's.
# NOT LISTED: the failure paths of the system calls and of the reentrant lookups (uid_error's arms, the EINTR loops),
# the getgroups retry, and every successful change of an id (no test process may be changed).
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cuid_swipl.jl"]
TARGETS = T
U = "packages/clib/uid.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="UID-L1 library(uid) is no static extension", file=L, targets=T,
         old='("uid", install_uid)', new='("no_uid", install_uid)'),
    dict(id="UID-G1 getuid unifies another id", file=U, targets=T,
         old='    id = ccall((:getuid, LIBC), Cuint, ())\n', new='    id = Cuint(0x7fffffff)\n'),
    dict(id="UID-G2 geteuid unifies another id", file=U, targets=T,
         old='    id = ccall((:geteuid, LIBC), Cuint, ())\n', new='    id = Cuint(0x7fffffff)\n'),
    dict(id="UID-U1 a user that is no atomic names another type", file=U, targets=T,
         old='PL_type_error(ld, "user", user)', new='PL_type_error(ld, "atom", user)'),
    dict(id="UID-U2 a missing user names another type", file=U, targets=T,
         old='PL_existence_error(ld, "user", user)', new='PL_existence_error(ld, "account", user)'),
    dict(id="UID-U3 the uid and gid fields of user_info are one field", file=U, targets=T,
         old='_uid_unify_arg_id(ld, 3, info, r.pw_uid)', new='_uid_unify_arg_id(ld, 3, info, Cuint(7))'),
    dict(id="UID-U4 the name field of user_info is the password", file=U, targets=T,
         old='_uid_unify_arg_chars(ld, 1, info, r.pw_name)', new='_uid_unify_arg_chars(ld, 1, info, r.pw_passwd)'),
    dict(id="UID-R1 a missing group names another type", file=U, targets=T,
         old='PL_existence_error(ld, "group", group)', new='PL_existence_error(ld, "user", group)'),
    dict(id="UID-R2 a group that is no atomic names another type", file=U, targets=T,
         old='PL_type_error(ld, "group", group)', new='PL_type_error(ld, "atom", group)'),
    dict(id="UID-R3 the members list is not closed", file=U, targets=T,
         old='        PL_unify_nil(ld, tail) || return FFALSE\n\n        PL_unify_functor(ld, info',
         new='\n        PL_unify_functor(ld, info'),
    dict(id="UID-I1 an id out of the range of int is truncated", file=U, targets=T,
         old='    if !(typemin(Cint) <= i <= typemax(Cint))\n', new='    if false\n'),
    dict(id="UID-S1 setuid fails at the present value", file=U, targets=T,
         old='(:setuid, LIBC), Cint, (Cuint,), id % Cuint) == 0 && return FTRUE',
         new='(:setuid, LIBC), Cint, (Cuint,), id % Cuint) == 0 && return FFALSE'),
    dict(id="UID-S2 a list that is partial is no list error", file=U, targets=T,
         old='PL_type_error(ld, "list", Groups)', new='PL_type_error(ld, "proper_list", Groups)'),
]
