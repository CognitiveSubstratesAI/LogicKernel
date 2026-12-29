# UPSTREAM: swipl-devel packages/clib/uid.c @ 451560f033f4
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2015, VU University Amsterdam
#
# S13CUID (packages/clib/uid.c): the foreign half of library(uid): getuid/1, geteuid/1, getgid/1, getegid/1,
# getgroups/1, user_info/2, group_info/2, setuid/1, setgid/1, seteuid/1, setegid/1, initgroups/2 and
# setgroups/1, registered by `install_uid` when `use_foreign_library(foreign(uid))` runs.
#
# DIVERGES (named once here, cited by the functions):
#   (1) Linux only (glibc): `HAVE_INITGROUPS` and `HAVE_SETGROUPS` hold, and the two structs are its layout;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) `PL_unify_term` of a record is `PL_unify_functor` and then its arguments, one by one.

# ORIGINAL (S13CUID): `errno.h`'s ERANGE (Linux).
"`ERANGE` of errno.h."
const CLIB_ERANGE = 34

# ORIGINAL (S13CUID): <pwd.h> `struct passwd`, glibc's layout.
"`struct passwd` of <pwd.h>."
struct clib_passwd
    pw_name::Ptr{UInt8}
    pw_passwd::Ptr{UInt8}
    pw_uid::Cuint
    pw_gid::Cuint
    pw_gecos::Ptr{UInt8}
    pw_dir::Ptr{UInt8}
    pw_shell::Ptr{UInt8}
end

# ORIGINAL (S13CUID): <grp.h> `struct group`, glibc's layout.
"`struct group` of <grp.h>."
struct clib_group
    gr_name::Ptr{UInt8}
    gr_passwd::Ptr{UInt8}
    gr_gid::Cuint
    gr_mem::Ptr{Ptr{UInt8}}
end

# PORT: uid.c error as uid_error
"Raise the error of the `errno` value `err` of the operation `op` on `culprit` of kind `type` (uid.c `error`); false."
function uid_error(
    ld::PL_local_data{T}, err::Int, op::String, type::String, culprit::term_t
)::Bool where {T}
    if err == EAGAIN
        return PL_resource_error(ld, "rlimit_nproc")
    elseif err == EMFILE
        return PL_resource_error(ld, "max_files")
    elseif err == ENOMEM
        return PL_resource_error(ld, "memory")
    elseif err == CLIB_ERANGE
        return PL_resource_error(ld, "buffer_space")
    else
        return PL_permission_error(ld, op, type, culprit)
    end
end

# ORIGINAL (S13CUID): `PL_get_integer_ex` of a C `int` (the kernel's reads 64 bits).
"The C `int` of `t`, or `nothing` with the error `PL_get_integer_ex` raises for it."
function _uid_get_int_ex(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Cint} where {T}
    i = PL_get_integer_ex(ld, t)
    i === nothing && return nothing
    if !(typemin(Cint) <= i <= typemax(Cint))
        int_range_error(ld, t, mk_sym(T, :int), false)    # SYNC: 10.1.21
        return nothing
    end
    return Cint(i)
end

# ORIGINAL (S13CUID): `PL_unify_integer(t, id)` of a `uid_t`/`gid_t`, converted to `int` as C converts it.
"Unify `t` with the id `id`."
_uid_unify_id(ld::PL_local_data{T}, t::term_t, id::Cuint) where {T} =
    PL_unify_integer(ld, t, Int(id % Cint))

# ORIGINAL (S13CUID): the bytes of a NUL-terminated string that libc owns, copied at once.
"A copy of the bytes of the C string at `p`."
_uid_bytes(p::Ptr{UInt8})::Vector{UInt8} = Vector{UInt8}(codeunits(unsafe_string(p)))

# ORIGINAL (S13CUID): one `PL_MBCHARS` argument of `PL_unify_term`, at argument `i` of `t`.
"Unify argument `i` of the compound `t` with the atom of the C string at `p`."
function _uid_unify_arg_chars(
    ld::PL_local_data{T}, i::Int, t::term_t, p::Ptr{UInt8}
)::Bool where {T}
    a = PL_new_term_ref(ld)
    PL_get_arg(ld, i, t, a) || return false
    return PL_unify_chars(ld, a, Int(PL_ATOM) | Int(REP_MB), -1, _uid_bytes(p))
end

# ORIGINAL (S13CUID): one `PL_INT` argument of `PL_unify_term`, at argument `i` of `t`.
"Unify argument `i` of the compound `t` with the id `id`."
function _uid_unify_arg_id(
    ld::PL_local_data{T}, i::Int, t::term_t, id::Cuint
)::Bool where {T}
    a = PL_new_term_ref(ld)
    PL_get_arg(ld, i, t, a) || return false
    return _uid_unify_id(ld, a, id)
end

# PORT: uid.c pl_getuid as pl_getuid1_va
# (PL_register_foreign("getuid", 1, pl_getuid, 0))
# DIVERGES: (2) varargs.
"`getuid(-UID)`: the real user id (uid.c)."
function pl_getuid1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    # getuid()
    id = ccall((:getuid, LIBC), Cuint, ())
    return _uid_unify_id(ld, PL__t0, id) ? FTRUE : FFALSE
end

# PORT: uid.c pl_geteuid as pl_geteuid1_va
# (PL_register_foreign("geteuid", 1, pl_geteuid, 0))
# DIVERGES: (2) varargs.
"`geteuid(-UID)`: the effective user id (uid.c)."
function pl_geteuid1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    # geteuid()
    id = ccall((:geteuid, LIBC), Cuint, ())
    return _uid_unify_id(ld, PL__t0, id) ? FTRUE : FFALSE
end

# PORT: uid.c pl_getgid as pl_getgid1_va
# (PL_register_foreign("getgid", 1, pl_getgid, 0))
# DIVERGES: (2) varargs.
"`getgid(-GID)`: the real group id (uid.c)."
function pl_getgid1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    # getgid()
    id = ccall((:getgid, LIBC), Cuint, ())
    return _uid_unify_id(ld, PL__t0, id) ? FTRUE : FFALSE
end

# PORT: uid.c pl_getegid as pl_getegid1_va
# (PL_register_foreign("getegid", 1, pl_getegid, 0))
# DIVERGES: (2) varargs.
"`getegid(-GID)`: the effective group id (uid.c)."
function pl_getegid1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    # getegid()
    id = ccall((:getegid, LIBC), Cuint, ())
    return _uid_unify_id(ld, PL__t0, id) ? FTRUE : FFALSE
end

# PORT: uid.c MAX_INFO_BUFSIZE
# SYNC: 10.1.21 (packages-clib 5ff56f1)
"The buffer of a get*_r() call is not made larger from this size on (uid.c)."
const MAX_INFO_BUFSIZE = 1024 * 1024

# PORT: uid.c retry_info
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# DIVERGES: `buf` knows its size and is made larger in place; the memory is the garbage collector's.
"""
    retry_info(ld, rc, buf, type, obj) -> Int

Deal with the result `rc` of a `get*_r()` call: 1 to call again, 0 on an error (raised), -1 if there is a result. On
`ERANGE` the buffer is enlarged (uid.c).
"""
function retry_info(
    ld::PL_local_data{T}, rc::Int, buf::Vector{UInt8}, type::String, obj::term_t
)::Int where {T}
    rc == 0 && return -1
    rc == CLIB_EINTR && return PL_handle_signals(ld) < 0 ? 0 : 1
    if rc == CLIB_ERANGE && length(buf) < MAX_INFO_BUFSIZE
        resize!(buf, length(buf) * 2)
        return 1
    end
    return Int(uid_error(ld, rc, "info", type, obj))
end

# PORT: uid.c pl_user_info as pl_user_info2_va
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# (PL_register_foreign("user_info", 2, pl_user_info, 0))
# DIVERGES: (2) varargs; (4) the record; the garbage collector owns `buf`.
"`user_info(+User, -Info)`: the passwd record of a user id or name (uid.c)."
function pl_user_info2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    user, info = PL__t0, PL__t0 + 1
    pwd = Ref{clib_passwd}()
    pwdp = Ref{Ptr{clib_passwd}}(C_NULL)
    buf = Vector{UInt8}(undef, 1024)
    uid = PL_get_integer(ld, user)
    by_id = uid !== nothing && typemin(Cint) <= uid <= typemax(Cint)
    name = by_id ? nothing : PL_get_chars(ld, user, UInt32(CVT_ATOMIC | REP_MB))
    if !by_id && name === nothing
        return PL_type_error(ld, "user", user) ? FTRUE : FFALSE
    end

    GC.@preserve buf pwd begin
        rc = 1
        while rc == 1
            err = if by_id
                # getpwuid_r(uid, &pwd, buf, sizeof(buf), &pwdp)
                ccall(
                    (:getpwuid_r, LIBC), Cint,
                    (Cuint, Ref{clib_passwd}, Ptr{UInt8}, Csize_t, Ref{Ptr{clib_passwd}}),
                    Cint(uid::Int) % Cuint, pwd, pointer(buf), length(buf), pwdp
                )
            else
                nul = push!(copy(name::Vector{UInt8}), 0x00)
                # getpwnam_r(name, &pwd, buf, sizeof(buf), &pwdp)
                ccall(
                    (:getpwnam_r, LIBC), Cint,
                    (
                        Ptr{UInt8},
                        Ref{clib_passwd},
                        Ptr{UInt8},
                        Csize_t,
                        Ref{Ptr{clib_passwd}}
                    ),
                    nul, pwd, pointer(buf), length(buf), pwdp
                )
            end
            rc = retry_info(ld, Int(err), buf, "user", user)
        end
        rc == -1 || return FFALSE

        if pwdp[] == C_NULL
            return PL_existence_error(ld, "user", user) ? FTRUE : FFALSE
        end

        r = pwd[]
        PL_unify_functor(ld, info, mk_sym(T, :user_info), 7) || return FFALSE
        ok =
            _uid_unify_arg_chars(ld, 1, info, r.pw_name) &&
            _uid_unify_arg_chars(ld, 2, info, r.pw_passwd) &&
            _uid_unify_arg_id(ld, 3, info, r.pw_uid) &&
            _uid_unify_arg_id(ld, 4, info, r.pw_gid) &&
            _uid_unify_arg_chars(ld, 5, info, r.pw_gecos) &&
            _uid_unify_arg_chars(ld, 6, info, r.pw_dir) &&
            _uid_unify_arg_chars(ld, 7, info, r.pw_shell)
        return ok ? FTRUE : FFALSE
    end
end

# PORT: uid.c pl_group_info as pl_group_info2_va
# SYNC: 10.1.21 (packages-clib 5ff56f1)
# (PL_register_foreign("group_info", 2, pl_group_info, 0))
# DIVERGES: (2) varargs; (4) the record; the garbage collector owns `buf`.
"`group_info(+Group, -Info)`: the group record of a group id or name (uid.c)."
function pl_group_info2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    group, info = PL__t0, PL__t0 + 1
    grp = Ref{clib_group}()
    pgrp = Ref{Ptr{clib_group}}(C_NULL)
    buf = Vector{UInt8}(undef, 1024)
    members = PL_new_term_ref(ld)
    tail = PL_copy_term_ref(ld, members)
    head = PL_new_term_ref(ld)
    gid = PL_get_integer(ld, group)
    by_id = gid !== nothing && typemin(Cint) <= gid <= typemax(Cint)
    name = by_id ? nothing : PL_get_chars(ld, group, UInt32(CVT_ATOMIC | REP_MB))
    if !by_id && name === nothing
        return PL_type_error(ld, "group", group) ? FTRUE : FFALSE
    end

    GC.@preserve buf grp begin
        rc = 1
        while rc == 1
            err = if by_id
                # getgrgid_r(gid, &grp, buf, sizeof(buf), &pgrp)
                ccall(
                    (:getgrgid_r, LIBC), Cint,
                    (Cuint, Ref{clib_group}, Ptr{UInt8}, Csize_t, Ref{Ptr{clib_group}}),
                    Cint(gid::Int) % Cuint, grp, pointer(buf), length(buf), pgrp
                )
            else
                nul = push!(copy(name::Vector{UInt8}), 0x00)
                # getgrnam_r(name, &grp, buf, sizeof(buf), &pgrp)
                ccall(
                    (:getgrnam_r, LIBC), Cint,
                    (
                        Ptr{UInt8},
                        Ref{clib_group},
                        Ptr{UInt8},
                        Csize_t,
                        Ref{Ptr{clib_group}}
                    ),
                    nul, grp, pointer(buf), length(buf), pgrp
                )
            end
            rc = retry_info(ld, Int(err), buf, "group", group)
        end
        rc == -1 || return FFALSE

        if pgrp[] == C_NULL
            return PL_existence_error(ld, "group", group) ? FTRUE : FFALSE
        end

        r = grp[]
        k = 1
        while true                                          # for(memp=pgrp->gr_mem; *memp; memp++)
            memp = unsafe_load(r.gr_mem, k)
            memp == C_NULL && break
            (
                PL_unify_list(ld, tail, head, tail) &&
                PL_unify_chars(
                    ld, head, Int(PL_ATOM) | Int(REP_MB), -1, _uid_bytes(memp)
                )
            ) || return FFALSE
            k += 1
        end
        PL_unify_nil(ld, tail) || return FFALSE

        PL_unify_functor(ld, info, mk_sym(T, :group_info), 4) || return FFALSE
        a = PL_new_term_ref(ld)
        ok =
            _uid_unify_arg_chars(ld, 1, info, r.gr_name) &&
            _uid_unify_arg_chars(ld, 2, info, r.gr_passwd) &&
            _uid_unify_arg_id(ld, 3, info, r.gr_gid) &&
            PL_get_arg(ld, 4, info, a) &&
            PL_unify(ld, a, members)
        return ok ? FTRUE : FFALSE
    end
end

# PORT: uid.c pl_setuid as pl_setuid1_va
# (PL_register_foreign("setuid", 1, pl_setuid, 0))
# DIVERGES: (2) varargs.
"`setuid(+UID)` (uid.c)."
function pl_setuid1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    id = _uid_get_int_ex(ld, PL__t0)
    id === nothing && return FFALSE
    # setuid(id)
    ccall((:setuid, LIBC), Cint, (Cuint,), id % Cuint) == 0 && return FTRUE
    err = Int(Libc.errno())
    return uid_error(ld, err, "setuid", "uid", PL__t0) ? FTRUE : FFALSE
end

# PORT: uid.c pl_setgid as pl_setgid1_va
# (PL_register_foreign("setgid", 1, pl_setgid, 0))
# DIVERGES: (2) varargs.
"`setgid(+GID)` (uid.c)."
function pl_setgid1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    id = _uid_get_int_ex(ld, PL__t0)
    id === nothing && return FFALSE
    # setgid(id)
    ccall((:setgid, LIBC), Cint, (Cuint,), id % Cuint) == 0 && return FTRUE
    err = Int(Libc.errno())
    return uid_error(ld, err, "setgid", "gid", PL__t0) ? FTRUE : FFALSE
end

# PORT: uid.c pl_seteuid as pl_seteuid1_va
# (PL_register_foreign("seteuid", 1, pl_seteuid, 0))
# DIVERGES: (2) varargs.
"`seteuid(+UID)` (uid.c)."
function pl_seteuid1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    id = _uid_get_int_ex(ld, PL__t0)
    id === nothing && return FFALSE
    # seteuid(id)
    ccall((:seteuid, LIBC), Cint, (Cuint,), id % Cuint) == 0 && return FTRUE
    err = Int(Libc.errno())
    return uid_error(ld, err, "seteuid", "uid", PL__t0) ? FTRUE : FFALSE
end

# PORT: uid.c pl_setegid as pl_setegid1_va
# (PL_register_foreign("setegid", 1, pl_setegid, 0))
# DIVERGES: (2) varargs.
"`setegid(+GID)` (uid.c)."
function pl_setegid1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    id = _uid_get_int_ex(ld, PL__t0)
    id === nothing && return FFALSE
    # setegid(id)
    ccall((:setegid, LIBC), Cint, (Cuint,), id % Cuint) == 0 && return FTRUE
    err = Int(Libc.errno())
    return uid_error(ld, err, "setegid", "gid", PL__t0) ? FTRUE : FFALSE
end

# PORT: uid.c pl_initgroups as pl_initgroups2_va
# (PL_register_foreign("initgroups", 2, pl_initgroups, 0))
# DIVERGES: (1); (2) varargs.
"`initgroups(+User, +Group)` (uid.c)."
function pl_initgroups2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    user, group = PL__t0, PL__t0 + 1
    g = _uid_get_int_ex(ld, group)
    g === nothing && return FFALSE
    u = PL_get_chars(ld, user, UInt32(CVT_ATOMIC | REP_MB | CVT_EXCEPTION))
    u === nothing && return FFALSE
    nul = push!(copy(u), 0x00)
    # initgroups(u, g)
    ccall((:initgroups, LIBC), Cint, (Ptr{UInt8}, Cuint), nul, g % Cuint) == 0 &&
        return FTRUE
    err = Int(Libc.errno())
    return uid_error(ld, err, "initgroups", "user", user) ? FTRUE : FFALSE
end

# PORT: uid.c pl_getgroups as pl_getgroups1_va
# (PL_register_foreign("getgroups", 1, pl_getgroups, 0))
# DIVERGES: (2) varargs; the list is a `Vector` that the garbage collector frees (no `resource_error(memory)`
# of a failed `malloc`: Julia raises its own).
"`getgroups(-GIDs)`: the supplementary group ids (uid.c)."
function pl_getgroups1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Groups = PL__t0
    size = 32
    list = Vector{Cuint}(undef, size)
    rc = -1
    err = 0

    while true
        # getgroups(size, list)
        rc = Int(ccall((:getgroups, LIBC), Cint, (Cint, Ptr{Cuint}), size, list))
        err = Int(Libc.errno())
        if rc == -1 && err == EINVAL
            size *= 2
            resize!(list, size)
        else
            break
        end
    end

    if rc >= 0
        tail = PL_copy_term_ref(ld, Groups)
        head = PL_new_term_ref(ld)
        for i in 1:rc
            (PL_unify_list(ld, tail, head, tail) && _uid_unify_id(ld, head, list[i])) ||
                return FFALSE
        end
        return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
    end
    return uid_error(ld, err, "getgroups", "", Groups) ? FTRUE : FFALSE
end

# PORT: uid.c pl_setgroups as pl_setgroups1_va
# (PL_register_foreign("setgroups", 1, pl_setgroups, 0))
# DIVERGES: (1); (2) varargs; the list is a `Vector` that the garbage collector frees.
"`setgroups(+GIDs)` (uid.c)."
function pl_setgroups1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Groups = PL__t0
    kind, len = PL_skip_list(ld, Groups)

    if kind == PL_LIST
        list = Vector{Cuint}()
        sizehint!(list, len)
        tail = PL_copy_term_ref(ld, Groups)
        head = PL_new_term_ref(ld)

        while PL_get_list_ex(ld, tail, head, tail)
            gid = _uid_get_int_ex(ld, head)
            gid === nothing && return FFALSE
            push!(list, gid % Cuint)
        end
        PL_get_nil_ex(ld, tail) || return FFALSE

        # setgroups(i, list)
        if ccall((:setgroups, LIBC), Cint, (Csize_t, Ptr{Cuint}), length(list), list) < 0
            err = Int(Libc.errno())
            return uid_error(ld, err, "setgroups", "", Groups) ? FTRUE : FFALSE
        end
        return FTRUE
    end

    return PL_type_error(ld, "list", Groups) ? FTRUE : FFALSE
end

# PORT: uid.c install_uid as clib_uid_extension
# (the registration table, in upstream's order)
# DIVERGES: (2) varargs; (3) a table of the static-extension route (see `install_unix`).
"uid.c's registration table (`install_uid`'s `PL_register_foreign` calls)."
const clib_uid_extension = (
    PL_extension("getuid", 1, pl_getuid1_va, PL_FA_VARARGS),
    PL_extension("geteuid", 1, pl_geteuid1_va, PL_FA_VARARGS),
    PL_extension("getgid", 1, pl_getgid1_va, PL_FA_VARARGS),
    PL_extension("getegid", 1, pl_getegid1_va, PL_FA_VARARGS),
    PL_extension("getgroups", 1, pl_getgroups1_va, PL_FA_VARARGS),
    PL_extension("user_info", 2, pl_user_info2_va, PL_FA_VARARGS),
    PL_extension("group_info", 2, pl_group_info2_va, PL_FA_VARARGS),
    PL_extension("setuid", 1, pl_setuid1_va, PL_FA_VARARGS),
    PL_extension("setgid", 1, pl_setgid1_va, PL_FA_VARARGS),
    PL_extension("seteuid", 1, pl_seteuid1_va, PL_FA_VARARGS),
    PL_extension("setegid", 1, pl_setegid1_va, PL_FA_VARARGS),
    PL_extension("initgroups", 2, pl_initgroups2_va, PL_FA_VARARGS),
    PL_extension("setgroups", 1, pl_setgroups1_va, PL_FA_VARARGS)
)

# PORT: uid.c install_uid
# DIVERGES: (3) each predicate is bound into `m` with the dispatch index its entry has in `_FOREIGN_VA`
# (`_EXT_UID_FIRST + k`), by `bindForeign!` (src/pl-fli.jl), where upstream calls `PL_register_foreign`.
"Register the predicates of library(uid) in the module `m` (uid.c `install_uid`)."
function install_uid(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_uid_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_UID_FIRST + k, e.flags)
    end
    return nothing
end
