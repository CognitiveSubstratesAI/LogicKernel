# UPSTREAM: swipl-devel packages/clib/sched.c @ 1bf95202fc6b
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2018, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13CSCHD (packages/clib/sched.c): the foreign half of library(sched): setpriority/3 and getpriority/3,
# registered by `install_sched` when `use_foreign_library(foreign(sched))` runs through
# `'$activate_static_extension'/1` (src/pl-load.jl).
#
# DIVERGES (named once here, cited by the functions):
#   (1) Linux only: `HAVE_SETPRIORITY` holds, so both predicates are always registered;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) the library is reached by the static-extension route, not by a shared object;
#   (4) the constants of <sys/resource.h> are glibc's values for Linux.

# PORT: sched.c PRIO_PROCESS
# DIVERGES: (4) from <sys/resource.h>.
"`PRIO_PROCESS` of sys/resource.h."
const PRIO_PROCESS = Cint(0)

# PORT: sched.c PRIO_PGRP
# DIVERGES: (4) from <sys/resource.h>.
"`PRIO_PGRP` of sys/resource.h."
const PRIO_PGRP = Cint(1)

# PORT: sched.c PRIO_USER
# DIVERGES: (4) from <sys/resource.h>.
"`PRIO_USER` of sys/resource.h."
const PRIO_USER = Cint(2)

# PORT: sched.c get_which
# DIVERGES: `*whichp` and `*namep` are the answer's pair; `nothing` is upstream's FALSE (the error raised).
"The `which` value and name that `Which` (process, pgrp or user) asks for, or `nothing` with the error raised (sched.c)."
function get_which(
    ld::PL_local_data{T}, Which::term_t
)::Union{Nothing, Tuple{Cint, String}} where {T}
    awhich = PL_get_atom_ex(ld, Which)
    awhich === nothing && return nothing

    if awhich == mk_sym(T, :process)
        return (PRIO_PROCESS, "process")
    elseif awhich == mk_sym(T, :pgrp)
        return (PRIO_PGRP, "pgrp")
    elseif awhich == mk_sym(T, :user)
        return (PRIO_USER, "user")
    end
    PL_domain_error(ld, "priority_which", Which)
    return nothing
end

# PORT: sched.c pl_setpriority as pl_setpriority3_va
# (PL_register_foreign("setpriority", 3, pl_setpriority, 0))
# DIVERGES: (2) varargs.
"`setpriority(+Which, +Who, +Priority)`: set the nice value of a process, process group or user (sched.c)."
function pl_setpriority3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Which = PL__t0
    Who = PL__t0 + 1
    Prio = PL__t0 + 2

    w = get_which(ld, Which)
    w === nothing && return FFALSE
    which, which_str = w
    who = PL_get_integer_ex(ld, Who)
    who === nothing && return FFALSE
    prio = PL_get_integer_ex(ld, Prio)
    prio === nothing && return FFALSE

    # setpriority(which, who, prio)
    rc = ccall(
        (:setpriority, LIBC), Cint, (Cint, Cuint, Cint), which, who % Cuint, prio % Cint
    )
    rc == 0 && return FTRUE

    err = Int(Libc.errno())
    if err == CLIB_ESRCH
        return PL_existence_error(ld, which_str, Who) ? FTRUE : FFALSE
    elseif err == EACCES || err == EPERM
        return PL_permission_error(ld, "setpriority", which_str, Who) ? FTRUE : FFALSE
    end
    return PL_warning(ld.GD, ld, "setpriority/3: unknown error $err") ? FTRUE : FFALSE
end

# PORT: sched.c pl_getpriority as pl_getpriority3_va
# (PL_register_foreign("getpriority", 3, pl_getpriority, 0))
# DIVERGES: (2) varargs.
"`getpriority(+Which, +Who, -Priority)`: the nice value of a process, process group or user (sched.c)."
function pl_getpriority3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Which = PL__t0
    Who = PL__t0 + 1
    Prio = PL__t0 + 2

    w = get_which(ld, Which)
    w === nothing && return FFALSE
    which, which_str = w
    who = PL_get_integer_ex(ld, Who)
    who === nothing && return FFALSE

    Libc.errno(0)                                              # errno = 0
    # prio = getpriority(which, who)
    prio = ccall((:getpriority, LIBC), Cint, (Cint, Cuint), which, who % Cuint)
    err = Int(Libc.errno())

    if err == 0
        return PL_unify_integer(ld, Prio, Int(prio)) ? FTRUE : FFALSE
    elseif err == CLIB_ESRCH
        return PL_existence_error(ld, which_str, Who) ? FTRUE : FFALSE
    end
    return PL_warning(ld.GD, ld, "setpriority/3: unknown error $err") ? FTRUE : FFALSE
end

# PORT: sched.c install_sched
# (the registration table, in upstream's order)
# DIVERGES: (1) no `HAVE_SETPRIORITY`; (2) varargs; (3) a table of the static-extension route (see unix.jl (3)).
"sched.c's registration table (`install_sched`'s `PL_register_foreign` calls)."
const clib_sched_extension = (
    PL_extension("setpriority", 3, pl_setpriority3_va, PL_FA_VARARGS),
    PL_extension("getpriority", 3, pl_getpriority3_va, PL_FA_VARARGS)
)

# PORT: sched.c install_sched
# DIVERGES: (3) each predicate is bound into `m` by `bindForeign!` (src/pl-fli.jl), as `install_unix` does.
"Register the predicates of library(sched) in the module `m` (sched.c `install_sched`)."
function install_sched(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(clib_sched_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_SCHED_FIRST + k, e.flags)
    end
    return nothing
end
