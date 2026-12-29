# UPSTREAM: swipl-devel src/pl-error.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-error.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# What the kernel takes from SWI-Prolog's error reporting (pl-error.c): building an ISO error term
# `error(Formal, context(Name/Arity, Msg))` for the running predicate and raising it — the
# occurs-check error, which unification raises under `occurs_check=error` (V4a), and since V5a2 the
# codes the first built-ins raise — instantiation, type and domain errors — since V5b the
# undefined procedure's existence error, since V6c arithmetic's: an expression that is not
# evaluable and the float checks' evaluation errors, and since V9c the clause compiler's and
# `assert_term`'s: a representation error, the `callable` type error and the static procedure's
# permission error. The other codes arrive with the code that raises them.
#
# DIVERGES (file-wide): upstream's `PL_error` is ONE variadic function that reads its arguments by
# the code (`va_arg`); here each code family is a METHOD with typed arguments — no `Vararg{Any}` —
# and the shared head and tail are `_PL_error_open` and `_PL_error_close!`. Upstream's leading
# `pred`, `arity`, `msg` are taken by the methods that need them (since V6c; the others pass none),
# `pred` and `msg` as Strings, EMPTY for upstream's NULL (a `Union` would dispatch at run time):
# the context is `pred/arity` when given, else the CALLER — the running frame's predicate — written by
# `unify_definition` from `user`: a built-in's reads `system:Name/Arity`, as swipl's does (since V5c,
# as decided since Q-A). The database is the running query's (`ld.GD`): a definition names its module
# by its index into the database's table.
# The formal and the context are laid out on the cells into fresh term references — upstream's
# `PL_unify_term(fresh, PL_FUNCTOR, F, …)` as puts and one `PL_cons_functor` (f3b-4: the same term).
# Raised with `PL_raise_exception`, never thrown (upstream's `do_throw` is set for one code only,
# `ERR_CLOSED_STREAM`, which nothing in upstream raises: it is no member here). Sets
# `LD->exception.processing`, which lets the local stack use its spare (since V5d).

# PORT: pl-error.h PL_error_code
# DIVERGES: the codes raised so far; upstream's enum has some forty.
"The kinds of error `PL_error` builds (pl-error.h); those raised so far."
@enum PL_error_code::UInt8 begin
    ERR_INSTANTIATION               # void
    ERR_TYPE                        # atom_t expected, term_t actual
    ERR_CHARS_TYPE                  # char *expected, term_t actual
    ERR_DOMAIN                      # atom_t domain, term_t value
    ERR_OCCURS_CHECK                # Word, Word
    ERR_UNDEFINED_PROC              # Definition def, Definition clr
    ERR_NOT_EVALUABLE               # functor_t func
    ERR_AR_UNDEF                    # void
    ERR_AR_OVERFLOW                 # void
    ERR_AR_UNDERFLOW                # void
    ERR_AR_RAT_OVERFLOW             # void
    ERR_AR_TYPE                     # atom_t expected, Number value
    ERR_REPRESENTATION              # atom_t what
    ERR_REPRESENTATION_CULPRIT      # atom_t what, term_t culprit (SYNC: 10.1.21)
    ERR_MODIFY_STATIC_PROC          # Procedure proc
    ERR_PERMISSION                  # atom_t, atom_t, term_t
    ERR_PERMISSION_PROC             # op, type, Definition
    ERR_EXISTENCE                   # atom_t type, term_t obj
    ERR_STREAM_OP                   # atom_t action, term_t obj
    ERR_TIMEOUT                     # atom_t op, term_t obj (the stream timeout: reportStreamError)
    ERR_DETERMINISM                 # Definition def, atom_t expected, atom_t found, atom_t decl
    ERR_DET_GOAL                    # term_t goal, atom_t expected, atom_t found
    ERR_DIV_BY_ZERO                 # void
    ERR_AR_DOMAIN                   # atom_t domain, Number value
    ERR_EVALUATION                  # atom_t what
    ERR_RESOURCE                    # atom_t what
    ERR_UNINSTANTIATION             # int argn, term_t term (AV2: put_attr/3, put_attrs/2)
    ERR_SYNTAX                      # const char *what
    ERR_FILE_OPERATION              # atom_t action, atom_t type, term_t file (errno: Y1)
    ERR_SYSCALL                     # const char *op (errno: Y1)
    ERR_PERMISSION_SSU_DEF          # Definition def (SSU1: add_ssu_clause)
    ERR_IMPORT_PROC                 # Procedure proc, atom_t dest, atom_t old (MOD5a: import/1)
    ERR_PERMISSION_VMI              # const char *vmi (CONT1: I_YIELD outside an engine)
    ERR_PERMISSION_YIELD            # (S13DIVWAM: a foreign yield in a query without PL_Q_ALLOW_YIELD)
    ERR_INCOMPARABLE                # Word, Word (CHEAPROWS4: the flag incomparable=error)
    ERR_AR_TRIPWIRE                 # atom_t tripwire, Number value (AR1-D: check_mpq, gmp_too_big)
    ERR_NOT_IMPLEMENTED_PROC        # const char *name, int arity (pl-util.c notImplemented)
    ERR_SIGNALLED                   # int sig, char *name (S13SIG2: dispatch_signal)
    ERR_MODIFY_THREAD_LOCAL_PROC    # Definition def (SYNC 11.0.4: 48e33cb0f)
    ERR_PERMISSION_DEF              # op, type, Definition (SYNC 11.0.4: 48e33cb0f)
end

# The head of upstream's `PL_error`: nothing if an exception is pending ("do not overrule older
# exception"), else the caller (the running frame's predicate, or `nothing`), the foreign frame
# and the three term references (`except`, `formal`, `swi`).
function _PL_error_open(
    ld::PL_local_data{T}
)::Union{Nothing, Tuple{Union{Nothing, Definition{T}}, Int, Int, Int, Int}} where {T}
    if ld.exception_term != 0               # do not overrule older exception
        return nothing
    end
    ld.exception_processing = true          # allow using spare stack
    caller = ld.environment_frame != 0 ? ld.frames[ld.environment_frame].predicate : nothing
    fid = PL_open_foreign_frame(ld)
    if fid == 0                                             # goto nomem
        fatalError(ld, "Cannot report error: no memory")
        return nothing
    end
    except = PL_new_term_ref(ld)
    formal = PL_new_term_ref(ld)
    swi = PL_new_term_ref(ld)
    return (caller, fid, except, formal, swi)
end

# The tail of upstream's `PL_error`: the SWI-Prolog context term — `pred/arity` when given, else
# the caller; `msg` as an atom, else a fresh variable — the error term, and raising it; returns
# false (`PL_raise_exception`'s result).
_PL_error_close!(
    ld::PL_local_data{T}, caller::Union{Nothing, Definition{T}}, fid::Int, except::Int,
    formal::Int, swi::Int
) where {T} = _PL_error_close!(ld, caller, fid, except, formal, swi, "", 0, "")

function _PL_error_close!(
    ld::PL_local_data{T}, caller::Union{Nothing, Definition{T}}, fid::Int, except::Int,
    formal::Int, swi::Int, pred::String, arity::Int, msg::String
)::Bool where {T}
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg, 0)
end

# `msgterm0` is the message term a code made itself (upstream's `msgterm`, ERR_IMPORT_PROC's `already_from(Old)`; 0: none).
function _PL_error_close!(
    ld::PL_local_data{T}, caller::Union{Nothing, Definition{T}}, fid::Int, except::Int,
    formal::Int, swi::Int, pred::String, arity::Int, msg::String, msgterm0::Int
)::Bool where {T}
    if !isempty(pred) || !isempty(msg) || msgterm0 != 0 || caller !== nothing   # build SWI-Prolog context term
        predterm = PL_new_term_ref(ld)
        msgterm = msgterm0 != 0 ? msgterm0 : PL_new_term_ref(ld)       # if ( !msgterm ) …
        if !isempty(pred)
            PL_cons_functor(                                        # PL_unify_term(predterm, …divide2,
                ld, predterm, _err_functor(ld, :/, 2),              #   PL_CHARS, pred, PL_INT, arity)
                _err_atom(ld, mk_sym(T, Symbol(pred))), _err_int(ld, arity)
            )
        elseif caller !== nothing
            gd = _query_gd(ld)
            unify_definition(gd, ld, MODULE_user(gd), predterm, caller, 0, GP_NAMEARITY)
        end
        isempty(msg) || PL_put_atom(ld, msgterm, mk_sym(T, _sym_of_text(msg)))   # PL_put_chars(msgterm, …)
        PL_cons_functor(ld, swi, _err_functor(ld, :context, 2), predterm, msgterm)
    end
    PL_cons_functor(ld, except, _err_functor(ld, :error, 2), formal, swi)
    rc = PL_raise_exception(ld, except)
    PL_close_foreign_frame(ld, fid)
    return rc
end

# PORT: pl-error.c PL_error as PL_existence_error3
# (the `ERR_EXISTENCE3` branch)
# DIVERGES: a function of its own, not a `PL_error` code (no `ERR_EXISTENCE3` in the enum: two callers, sort/4's key
# path, src/pl-list.jl, and `engine_fetch/1`, src/pl-thread.jl) — the branch's `PL_unify_term(formal, existence_error3(type, obj, in))`.
# `pred`, `arity` and `msg` are upstream's leading arguments of `PL_error` (empty: not given), as `engine_fetch/1` passes them.
"Raise `error(existence_error(Type, Obj, In), context(Pred/Arity, Msg))` (pl-error.c `ERR_EXISTENCE3`); `false`."
function PL_existence_error3(
    ld::PL_local_data{T}, type::T, obj::term_t, in::term_t, pred::String="",
    arity::Int=0, msg::String=""
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    PL_cons_functor(
        ld, formal, _err_functor(ld, :existence_error, 3), _err_atom(ld, type), obj, in
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)
end

# PORT: pl-error.c PL_error as PL_not_implemented_proc
# (the `ERR_NOT_IMPLEMENTED_PROC` branch, pl-error.c:405-416 at the pin 18168e62; raised by `notImplemented`, pl-util.c)
# DIVERGES: a function of its own, not a `PL_error` code (no `ERR_NOT_IMPLEMENTED_PROC` in the enum: the `(ld, id, String, Int)`
# method is `ERR_CHARS_TYPE`'s, and a second method of that signature cannot exist) — the branch's `PL_unify_term(formal,
# not_implemented(procedure, Name/Arity))`.
"Raise `error(not_implemented(procedure, Name/Arity), …)` (pl-error.c `ERR_NOT_IMPLEMENTED_PROC`); `false`."
function PL_not_implemented_proc(
    ld::PL_local_data{T}, name::String, arity::Int
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    pi = _message_term(                             # PL_FUNCTOR, FUNCTOR_divide2, PL_CHARS, name, PL_INT, arity
        ld, :/, _err_atom(ld, mk_sym(T, Symbol(name))), _err_int(ld, arity)
    )
    PL_cons_functor(                                # PL_FUNCTOR, FUNCTOR_not_implemented2, PL_ATOM, ATOM_procedure, …
        ld, formal, _err_functor(ld, :not_implemented, 2),
        _err_atom(ld, mk_sym(T, :procedure)), pi
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi, "", 0, "")
end

# PORT: pl-error.c PL_error as PL_not_implemented_feature
# (the `ERR_NOT_IMPLEMENTED` branch, pl-error.c:663-671 at the pin 18168e62; raised by `activateProfiler`, pl-prof.c)
# DIVERGES: a function of its own, not a `PL_error` code, as `PL_not_implemented_proc` above.
"Raise `error(not_implemented(feature, What), context(…, Msg))` (pl-error.c `ERR_NOT_IMPLEMENTED`); `false`."
function PL_not_implemented_feature(
    ld::PL_local_data{T}, msg::String, what::String
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    PL_cons_functor(                                # PL_FUNCTOR, FUNCTOR_not_implemented2, PL_ATOM, ATOM_feature, PL_CHARS, what
        ld, formal, _err_functor(ld, :not_implemented, 2),
        _err_atom(ld, mk_sym(T, :feature)), _err_atom(ld, mk_sym(T, Symbol(what)))
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi, "", 0, msg)
end

# PORT: pl-error.c PL_error as PL_shell_signalled_error
# (the `ERR_SHELL_SIGNALLED` branch, pl-error.c:723-733; raised by `System`, pl-os.c, for shell/2)
# DIVERGES: a function of its own, not a `PL_error` code (`ERR_SHELL_SIGNALLED` is not in the enum: one caller, `System`),
# `cmd` the text of the command (upstream: a term reference holding that atom), the context `shell/2` with no message.
# `ERR_SHELL_FAILED` (a failed wait) is unwritten: Julia's `run` raises no wait error, the failed spawn is `ERR_SYSCALL "fork"`.
"Raise `error(shell(signal(Sig), Cmd), context(shell/2, _))` (pl-error.c `ERR_SHELL_SIGNALLED`); `false`."
function PL_shell_signalled_error(
    ld::PL_local_data{T}, cmd::String, sig::Int
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    s = PL_new_term_ref(ld)
    PL_cons_functor(ld, s, _err_functor(ld, :signal, 1), _err_int(ld, sig))
    PL_cons_functor(
        ld, formal, _err_functor(ld, :shell, 2), s, _err_atom(ld, mk_sym(T, Symbol(cmd)))
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi, "shell", 2, "")
end

# A METHOD of `PL_error` (its port and marker are below): the `ERR_SIGNALLED` branch, pl-error.c:734-744 at the pin 18168e629eab.
"""
    PL_error(ld, pred, arity, msg, ERR_SIGNALLED, sig, signame) -> false

Raise `error(signal(SigName, Sig), context(Pred/Arity, Msg))`: signal `sig` arrived and its handler is `throw` (pl-error.c).
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code,
    sig::Int, signame::String
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_SIGNALLED
    PL_cons_functor(
        ld, formal, _err_functor(ld, :signal, 2),
        _err_atom(ld, mk_sym(T, Symbol(signame))), _err_int(ld, sig)
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)
end

# ORIGINAL (f3b-4): upstream's predefined `FUNCTOR_<name><arity>` — the functor word of `name/arity`.
# `@constprop :none`: an atom lookup can raise an error, whose term is made with this function again. Inference tries a call with
# constant arguments once more with their values; inside that cycle the attempt meets the lookup it started from and is given up ("failed to
# optimize due to recursion", JET). The values decide no branch and no type here, so there is nothing to win by the attempt.
"The functor word of `name/arity` (upstream's `FUNCTOR_…` constants)."
Base.@constprop :none @inline function _err_functor(
    ld::PL_local_data{T}, name::Symbol, arity::Int
)::word where {T}
    return lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, name)), arity)
end

# ORIGINAL (f3b-4): `PL_unify_term`'s `PL_ATOM, a` argument — a new term reference holding the atom.
"A new term reference holding the atom `a` (a `PL_unify_term` argument)."
function _err_atom(ld::PL_local_data{T}, a::T)::term_t where {T}
    r = PL_new_term_ref(ld)
    r == 0 && return 0
    PL_put_atom(ld, r, a)
    return r
end

# ORIGINAL (f3b-4): `PL_unify_term`'s `PL_INT, i` argument — a new term reference holding the integer.
"A new term reference holding the integer `i` (a `PL_unify_term` argument)."
function _err_int(ld::PL_local_data{T}, i::Int)::term_t where {T}
    r = PL_new_term_ref(ld)
    r == 0 && return 0
    PL_put_int64(ld, r, i)
    return r
end

# ORIGINAL (f3b-4): `PL_unify_term`'s `PL_FUNCTOR_CHARS, name, N, …` into a new term reference.
"A new term reference holding the compound `name(a…)` of the terms the references `a…` hold."
function _message_term(
    ld::PL_local_data{T}, name::Symbol, a::Vararg{term_t, N}
)::term_t where {T, N}
    t = PL_new_term_ref(ld)
    (t == 0 || any(iszero, a)) && return 0
    PL_cons_functor(ld, t, _err_functor(ld, name, N), a...)
    return t
end

# PORT: pl-error.c PL_error
"""
    PL_error(ld, ERR_OCCURS_CHECK, var, term) -> false

Raise `error(occurs_check(var, term), context(Name/Arity, _))` for the predicate the current frame
runs (pl-error.c). Returns false, as upstream; an exception already pending is not overruled.
"""
function PL_error(ld::PL_local_data{T}, id::PL_error_code, p1::T, p2::T)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_OCCURS_CHECK
    setSlotValue!(ld, formal + 1, mk_expr(T, T[mk_sym(T, :occurs_check), p1, p2]))
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

"""
    PL_error(ld, ERR_OCCURS_CHECK | ERR_INCOMPARABLE, p1::loc, p2::loc) -> false

As the form on terms, the two terms DEREFERENCED locations `(k, w, p)` (upstream's `Word`s), the
error built on the cells through `pushWordAsTermRef` (pl-error.c; f3b-4). A location holds the word itself, so a move
of the stacks after the call cannot make it stale: what 10.1.21 repaired with `ptrval` cannot happen here. `ERR_INCOMPARABLE` raises
`error(representation_error(standard_order(P1, P2)), context(Name/Arity, _))` (pl-error.c:530).
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, p1::Tuple{UInt8, word, Int},
    p2::Tuple{UInt8, word, Int}
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_OCCURS_CHECK || id == ERR_INCOMPARABLE
    if id == ERR_INCOMPARABLE                           # representation_error(standard_order(P1, P2))
        PL_cons_functor(
            ld, formal, _err_functor(ld, :standard_order, 2),
            pushWordAsTermRef(ld, p1), pushWordAsTermRef(ld, p2)
        )
        PL_cons_functor(ld, formal, _err_functor(ld, :representation_error, 1), formal)
    else
        PL_cons_functor(                                # PL_unify_term(formal, …occurs_check2,
            ld, formal, _err_functor(ld, :occurs_check, 2),
            pushWordAsTermRef(ld, p1), pushWordAsTermRef(ld, p2)
        )
    end
    popTermRef(ld)
    popTermRef(ld)
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

# PORT: pl-error.c evaluation_error
# DIVERGES: the formal is laid out with one `PL_cons_functor` (f3b-4: `PL_unify_term(formal, PL_FUNCTOR,
# FUNCTOR_evaluation_error1, PL_ATOM, which)` on a fresh reference cannot fail here), so it is always true.
"Put `evaluation_error(Which)` into the term reference `formal` (pl-error.c `evaluation_error`, static); true."
function evaluation_error(ld::PL_local_data{T}, formal::term_t, which::T)::Bool where {T}
    return PL_cons_functor(
        ld, formal, _err_functor(ld, :evaluation_error, 1), _err_atom(ld, which)
    )
end

"""
    PL_error(ld, ERR_INSTANTIATION | ERR_AR_UNDEF | ERR_AR_OVERFLOW | ERR_AR_UNDERFLOW |
             ERR_AR_RAT_OVERFLOW) -> false

Raise `error(instantiation_error, context(Name/Arity, _))`, or an arithmetic evaluation error —
`evaluation_error(undefined)`, `(float_overflow)`, `(float_underflow)`, `(rational_overflow)` —
(pl-error.c).
"""
function PL_error(ld::PL_local_data{T}, id::PL_error_code)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    if id == ERR_INSTANTIATION
        PL_put_atom(ld, formal, mk_sym(T, :instantiation_error))    # err_instantiation:
    else                                                            # evaluation_error(formal, …)
        what = if id == ERR_AR_UNDEF
            :undefined
        elseif id == ERR_AR_OVERFLOW
            :float_overflow
        elseif id == ERR_AR_UNDERFLOW
            :float_underflow
        else
            :rational_overflow
        end
        @assert id == ERR_AR_UNDEF || id == ERR_AR_OVERFLOW || id == ERR_AR_UNDERFLOW ||
            id == ERR_AR_RAT_OVERFLOW
        evaluation_error(ld, formal, mk_sym(T, what))   # evaluation_error(formal, which)
    end
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

"""
    PL_error(ld, pred, arity, msg, ERR_AR_TYPE | ERR_AR_DOMAIN | ERR_AR_TRIPWIRE, expected, num::number) -> false

Raise `error(type_error(Expected, Num), context(pred/arity, …))`, or for `ERR_AR_DOMAIN`
`error(domain_error(Domain, Num), …)`, for the number `num` an arithmetic function cannot take
(pl-error.c `ERR_AR_TYPE`, `ERR_AR_DOMAIN`); for `ERR_AR_TRIPWIRE` (`expected` is the tripwire atom)
`error(resource_error(tripwire(Tripwire, Num)), …)` (pl-error.c:248-262).
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code,
    expected::T, num::number
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_AR_TYPE || id == ERR_AR_DOMAIN || id == ERR_AR_TRIPWIRE
    actual = PL_new_term_ref(ld)
    _PL_put_number(ld, actual, num)                                 # _PL_put_number(actual, num)
    if id == ERR_AR_TRIPWIRE
        # pl-error.c PL_error, case ERR_AR_TRIPWIRE:
        # `PL_unify_term(formal, PL_FUNCTOR, FUNCTOR_resource_error1, PL_FUNCTOR, FUNCTOR_tripwire2, PL_ATOM, tripwire, PL_TERM, actual)`
        tw = PL_new_term_ref(ld)
        PL_cons_functor(
            ld, tw, _err_functor(ld, :tripwire, 2), _err_atom(ld, expected), actual
        )
        PL_cons_functor(ld, formal, _err_functor(ld, :resource_error, 1), tw)
    else
        PL_cons_functor(
            ld, formal,
            _err_functor(ld, id == ERR_AR_TYPE ? :type_error : :domain_error, 2),
            _err_atom(ld, expected), actual
        )
    end
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)
end

"""
    PL_error(ld, pred, arity, msg, ERR_DIV_BY_ZERO | ERR_PERMISSION_YIELD) -> false

Raise `error(evaluation_error(zero_divisor), context(pred/arity, …))` (pl-error.c). With `ERR_PERMISSION_YIELD` raise
`error(permission_error(yield, engine, Self), context(pred/arity, Msg))`, `Self` the calling thread or engine
(pl-error.c:393-404; I_FEXITNDET, pl-vmi.c:4743). With `ERR_INSTANTIATION` raise `error(instantiation_error, context(pred/arity, …))`.
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_DIV_BY_ZERO || id == ERR_PERMISSION_YIELD || id == ERR_INSTANTIATION
    if id == ERR_INSTANTIATION                          # do_char_type names char_type/2, also under code_type/2
        PL_put_atom(ld, formal, mk_sym(T, :instantiation_error))
    elseif id == ERR_PERMISSION_YIELD
        t = PL_new_term_ref(ld)
        if pl_thread_self(ld, t) == FTRUE
            PL_cons_functor(
                ld, formal, _err_functor(ld, :permission_error, 3),
                _err_atom(ld, mk_sym(T, :yield)), _err_atom(ld, mk_sym(T, :engine)), t
            )
        end
        PL_reset_term_refs(ld, t)
    else
        PL_cons_functor(                                # evaluation_error(formal, ATOM_zero_divisor)
            ld, formal, _err_functor(ld, :evaluation_error, 1),
            _err_atom(ld, mk_sym(T, :zero_divisor))
        )
    end
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)
end

"""
    PL_error(ld, ERR_NOT_EVALUABLE, (name, arity)) -> false

Raise `error(type_error(evaluable, Name/Arity), …)` for the function `name/arity` (pl-error.c).
"""
function PL_error(ld::PL_local_data{T}, id::PL_error_code, f::Tuple{T, Int})::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_NOT_EVALUABLE
    actual = PL_new_term_ref(ld)
    put_name_arity(ld, actual, f)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :type_error, 2), _err_atom(ld, mk_sym(T, :evaluable)),
        actual
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

# PORT: pl-error.c ERR_NOT_IMPLEMENTED_PROC as PL_error
# DIVERGES: `(name, arity)` is one tuple argument: the form `(pred, arity, msg, id, name::String, arity::Int)` is the
# `ERR_SYSCALL` method's signature.
"""
    PL_error(ld, ERR_NOT_IMPLEMENTED_PROC, (name, arity)) -> false

Raise `error(not_implemented(procedure, Name/Arity), context(Caller, _))` for the procedure `name/arity` (pl-error.c
`ERR_NOT_IMPLEMENTED_PROC`; the caller of `notImplemented`, pl-util.c).
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, f::Tuple{String, Int}
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_NOT_IMPLEMENTED_PROC
    na = PL_new_term_ref(ld)                       # PL_FUNCTOR, FUNCTOR_divide2, PL_CHARS, name, PL_INT, arity
    PL_cons_functor(
        ld, na, _err_functor(ld, :/, 2), _err_atom(ld, mk_sym(T, Symbol(f[1]))),
        _err_int(ld, f[2])
    )
    PL_cons_functor(                            # PL_FUNCTOR, FUNCTOR_not_implemented2, PL_ATOM, ATOM_procedure
        ld, formal, _err_functor(ld, :not_implemented, 2),
        _err_atom(ld, mk_sym(T, :procedure)), na
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

# PORT: pl-error.c put_name_arity
# DIVERGES: the functor `f` is its name and arity, `(name, arity)`, as the `ERR_NOT_EVALUABLE` code takes it.
"Make term reference `t` hold `Name/Arity` of the functor `f` (pl-error.c); false if the term references cannot be made."
function put_name_arity(ld::PL_local_data{T}, t::term_t, f::Tuple{T, Int})::Bool where {T}
    a = PL_new_term_refs(ld, 2)
    if a != 0
        PL_put_atom(ld, a, f[1])
        return PL_put_integer(ld, a + 1, f[2]) &&
               PL_cons_functor(ld, t, _err_functor(ld, :/, 2), a, a + 1)
    end
    return false
end

# PORT: pl-error.c rewrite_callable
# DIVERGES: returns the expected type, where upstream writes it through `expected`; `actual` is
# rewritten in place, as upstream's `PL_put_term(actual, a)`.
"""
    rewrite_callable(ld, expected, actual) -> expected

For a `callable` type error, strip the qualifiers `M:` off the culprit in term reference `actual`
while each `M` is an atom; at one that is not, the culprit becomes `M` and the expected type
`atom` (pl-error.c). Gives up after 100 levels on a cyclic culprit.
"""
function rewrite_callable(ld::PL_local_data{T}, expected::T, actual::term_t)::T where {T}
    a = 0
    loops = 0
    colon = mk_sym(T, :(:))
    while PL_is_functor(ld, actual, colon, 2)                       # PL_is_functor(actual, FUNCTOR_colon2)
        if a == 0
            a = PL_new_term_ref(ld)
        end
        _PL_get_arg(ld, 1, actual, a)
        if !PL_is_atom(ld, a)
            PL_put_term(ld, actual, a)
            return mk_sym(T, :atom)                                 # *expected = ATOM_atom
        else
            _PL_get_arg(ld, 2, actual, a)
            PL_put_term(ld, actual, a)
        end
        loops += 1
        if loops > 100 && !is_acyclic_cells(ld, -(actual + 1))    # on the cells (L1d step 3)
            break
        end
    end
    return expected
end

"""
    PL_error(ld, ERR_TYPE | ERR_DOMAIN | ERR_EXISTENCE | ERR_STREAM_OP | ERR_TIMEOUT | ERR_REPRESENTATION_CULPRIT, atom, actual::term_t) -> false

Raise `error(type_error(Atom, Actual), …)` or `error(domain_error(Atom, Actual), …)` — or
`instantiation_error` when `actual` holds a variable (for `ERR_TYPE`, unless the expected type is
`variable`) — or `error(existence_error(Atom, Actual), …)`, or `error(io_error(Atom, Actual), …)`
(pl-error.c). A `callable` culprit is rewritten first (`rewrite_callable`). `ERR_REPRESENTATION_CULPRIT` raises
`error(representation_error(Atom(Actual)), …)`.
"""
PL_error(ld::PL_local_data{T}, id::PL_error_code, a::T, actual::term_t) where {T} =
    PL_error(ld, "", 0, "", id, a, actual)

"""
    PL_error(ld, pred, arity, msg, ERR_TYPE | ERR_DOMAIN, atom, actual::term_t) -> false

As the form without them, with upstream's leading `pred`, `arity` and `msg` (empty: not given): the
context names `pred/arity` when `pred` is given, and holds `msg` as an atom (pl-error.c).
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code, a::T,
    actual::term_t
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    if id == ERR_TYPE && kind(a) === SYM && sym_key(a) == sym_key(mk_sym(T, :callable))
        a = rewrite_callable(ld, a, actual)
    end
    var = PL_is_variable(ld, actual)
    if id == ERR_TYPE
        if var && !(kind(a) === SYM && sym_key(a) == sym_key(mk_sym(T, :variable)))
            PL_put_atom(ld, formal, mk_sym(T, :instantiation_error))    # goto err_instantiation
        else
            PL_cons_functor(
                ld, formal, _err_functor(ld, :type_error, 2), _err_atom(ld, a), actual
            )
        end
    elseif id == ERR_EXISTENCE                      # (since R1e's write/1 family: streams)
        PL_cons_functor(
            ld, formal, _err_functor(ld, :existence_error, 2), _err_atom(ld, a), actual
        )
    elseif id == ERR_TIMEOUT                        # case ERR_TIMEOUT
        PL_cons_functor(
            ld, formal, _err_functor(ld, :timeout_error, 2), _err_atom(ld, a), actual
        )
    elseif id == ERR_STREAM_OP                      # (since R1e's write/1 family)
        PL_cons_functor(
            ld, formal, _err_functor(ld, :io_error, 2), _err_atom(ld, a), actual
        )
    elseif id == ERR_REPRESENTATION_CULPRIT         # representation_error(What(Culprit)) (SYNC: 10.1.21)
        what = new_term_ref(ld)
        PL_cons_functor(
            ld, what, lookupFunctorDef(ld.functors, _atom_word!(ld, a), 1), actual
        )
        PL_cons_functor(ld, formal, _err_functor(ld, :representation_error, 1), what)
    else
        @assert id == ERR_DOMAIN
        if var
            PL_put_atom(ld, formal, mk_sym(T, :instantiation_error))    # goto err_instantiation
        else
            PL_cons_functor(
                ld, formal, _err_functor(ld, :domain_error, 2), _err_atom(ld, a), actual
            )
        end
    end
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)
end

# (AV2) the `ERR_UNINSTANTIATION` branch of pl-error.c `PL_error`
"""
    PL_error(ld, pred, arity, msg, ERR_UNINSTANTIATION, argn, bound::term_t) -> false

Raise `error(uninstantiation_error(Bound), context(pred/arity, Msg))` — with no `msg` and `argn > 0`,
`Msg` is the argument's position, `'1-st argument'` (pl-error.c's `"%d-%s argument"`).
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code,
    argn::Int,
    bound::term_t
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_UNINSTANTIATION
    if isempty(msg) && argn > 0                         # if ( !msg && argn > 0 )
        msg = "$argn-" * (
                  if argn == 1
                      "st"
                  elseif argn == 2
                      "nd"
                  else
                      "th"
                  end
              ) * " argument"
    end
    PL_cons_functor(                                    # PL_FUNCTOR, FUNCTOR_uninstantiation_error1,
        ld, formal, _err_functor(ld, :uninstantiation_error, 1), bound  #   PL_TERM, bound
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)
end

"""
    PL_error(ld, ERR_CHARS_TYPE, expected::String, actual::term_t) -> false

Raise `error(type_error(Expected, Actual), …)`, `Expected` the atom of that text, or
`instantiation_error` when `actual` holds a variable and `expected` is not `"variable"` (pl-error.c).
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, expected::String, actual::term_t
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_CHARS_TYPE
    if PL_is_variable(ld, actual) && expected != "variable"
        PL_put_atom(ld, formal, mk_sym(T, :instantiation_error))        # goto err_instantiation
    else
        PL_cons_functor(                                # PL_FUNCTOR, FUNCTOR_type_error2,
            ld, formal, _err_functor(ld, :type_error, 2),   # PL_CHARS, expected, PL_TERM, actual
            _err_atom(ld, mk_sym(T, Symbol(expected))), actual
        )
    end
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

"""
    PL_error(ld, ERR_UNDEFINED_PROC, def, clr) -> false

Raise `error(existence_error(procedure, Name/Arity), context(Caller, _))` for the undefined predicate
`def`; `clr`, when given, replaces the running frame's predicate as the caller (pl-error.c).
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, def::Definition{T},
    clr::Union{Nothing, Definition{T}}
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_UNDEFINED_PROC
    pred = PL_new_term_ref(ld)
    if clr !== nothing
        caller = clr
    end
    gd = _query_gd(ld)
    unify_definition(gd, ld, MODULE_user(gd), pred, def, 0, GP_NAMEARITY)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :existence_error, 2),
        _err_atom(ld, mk_sym(T, :procedure)), pred
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

"""
    PL_error(ld, ERR_REPRESENTATION, what) -> false

Raise `error(representation_error(What), context(Name/Arity, _))` (pl-error.c).
"""
PL_error(ld::PL_local_data{T}, id::PL_error_code, what::T) where {T} =
    PL_error(ld, "", 0, "", id, what)

"""
    PL_error(ld, pred, arity, msg, ERR_REPRESENTATION | ERR_EVALUATION | ERR_RESOURCE, what) -> false

As the form without them, with upstream's leading `pred`, `arity` and `msg` (empty: not given): the
context holds `msg` as an atom (pl-error.c). `ERR_EVALUATION` raises `evaluation_error(What)`,
`ERR_RESOURCE` `resource_error(What)` (since group F, D-0123: `enterPortray`).
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code, what::T
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_REPRESENTATION || id == ERR_EVALUATION || id == ERR_RESOURCE
    name = if id == ERR_REPRESENTATION
        :representation_error
    elseif id == ERR_EVALUATION
        :evaluation_error
    else
        :resource_error
    end
    PL_cons_functor(ld, formal, _err_functor(ld, name, 1), _err_atom(ld, what))
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)
end

"""
    PL_error(ld, pred, arity, msg, ERR_SYNTAX | ERR_PERMISSION_VMI, what) -> false

Raise `error(syntax_error(What), context(pred/arity, …))`, `What` the atom of the text `what` (pl-error.c; since
T1, `x_chars`: `number_codes(X, "3x")`). With `ERR_PERMISSION_VMI` (since CONT1) raise
`error(permission_error(execute, vmi, What), context(pred/arity, Msg))`, `What` the name of the VM instruction
(pl-error.c:384-391; I_YIELD, pl-vmi.c:2415).
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code,
    what::String
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_SYNTAX || id == ERR_PERMISSION_VMI
    if id == ERR_PERMISSION_VMI                 # case ERR_PERMISSION_VMI
        PL_cons_functor(
            ld, formal, _err_functor(ld, :permission_error, 3),
            _err_atom(ld, mk_sym(T, :execute)), _err_atom(ld, mk_sym(T, :vmi)),
            _err_atom(ld, mk_sym(T, Symbol(what)))
        )
    else
        PL_cons_functor(
            ld, formal, _err_functor(ld, :syntax_error, 1),
            _err_atom(ld, mk_sym(T, Symbol(what)))
        )
    end
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)
end

"""
    PL_error(ld, ERR_MODIFY_STATIC_PROC, proc) -> false

Raise `error(permission_error(modify, static_procedure, Name/Arity), context(Caller, _))` for the
static procedure `proc` (pl-error.c).
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, proc::Procedure{T}
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_MODIFY_STATIC_PROC
    def = proc.definition                                           # goto modify_static
    pred = PL_new_term_ref(ld)
    gd = _query_gd(ld)
    unify_definition(gd, ld, MODULE_user(gd), pred, def, 0, GP_NAMEARITY | GP_HIDESYSTEM)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :permission_error, 3),
        _err_atom(ld, mk_sym(T, :modify)),
        _err_atom(ld, mk_sym(T, :static_procedure)), pred
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

# PORT: pl-error.c PL_error
# (the `ERR_MODIFY_STATIC_PREDICATE` and `ERR_MODIFY_THREAD_LOCAL_PROC` cases)
# SYNC 11.0.4: 48e33cb0f
# DIVERGES: a method of its own: the definition and the context message (`PL_error(NULL, 0, msg, ERR_MODIFY_STATIC_PREDICATE, def)`),
# the culprit built as `ERR_MODIFY_STATIC_PROC` does (the same `modify_static` branch); since LB2 (thread_local).
"""
    PL_error(ld, ERR_MODIFY_STATIC_PROC, def, msg) -> false
    PL_error(ld, ERR_MODIFY_THREAD_LOCAL_PROC, def, msg) -> false

Raise `error(permission_error(modify, Type, Name/Arity), context(Caller, Msg))` for the definition `def`, Type being `static_procedure`
(pl-error.c `ERR_MODIFY_STATIC_PREDICATE`) or `thread_local_procedure`; `msg` empty: a fresh variable.
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, def::Definition{T}, msg::String
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_MODIFY_STATIC_PROC || id == ERR_MODIFY_THREAD_LOCAL_PROC
    type = if id == ERR_MODIFY_STATIC_PROC
        mk_sym(T, :static_procedure)
    else
        mk_sym(T, :thread_local_procedure)
    end
    pred = PL_new_term_ref(ld)
    gd = _query_gd(ld)
    unify_definition(gd, ld, MODULE_user(gd), pred, def, 0, GP_NAMEARITY | GP_HIDESYSTEM)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :permission_error, 3),
        _err_atom(ld, mk_sym(T, :modify)), _err_atom(ld, type), pred
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi, "", 0, msg)
end

# PORT: pl-error.c PL_error
# (the `ERR_PERMISSION_DEF` case)
# SYNC 11.0.4: 48e33cb0f
# DIVERGES: a method of its own: the definition and the context message (`PL_error(NULL, 0, msg, ERR_PERMISSION_DEF, op, type, def)`).
"""
    PL_error(ld, ERR_PERMISSION_DEF, op, type, def, msg) -> false

Raise `error(permission_error(Op, Type, Name/Arity), context(Caller, Msg))` for the definition `def` (pl-error.c).
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, op::T, type::T, def::Definition{T}, msg::String
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_PERMISSION_DEF
    pi = PL_new_term_ref(ld)
    gd = _query_gd(ld)
    unify_definition(gd, ld, MODULE_user(gd), pi, def, 0, GP_NAMEARITY | GP_HIDESYSTEM)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :permission_error, 3), _err_atom(ld, op),
        _err_atom(ld, type), pi
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi, "", 0, msg)
end

"""
    PL_error(ld, ERR_PERMISSION_PROC, op, type, proc) -> false

Raise `error(permission_error(Op, Type, Name/Arity), context(Caller, _))` for the procedure `proc`
(pl-error.c), as `overruleImportedProcedure` raises it (since R1f).
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, op::T, type::T, proc::Procedure{T}
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_PERMISSION_PROC
    pi = PL_new_term_ref(ld)
    gd = _query_gd(ld)
    unify_definition(                           # PL_unify_predicate(pi, pred, …)
        gd, ld, MODULE_user(gd), pi, proc.definition, 0, GP_NAMEARITY | GP_HIDESYSTEM
    )
    PL_cons_functor(
        ld, formal, _err_functor(ld, :permission_error, 3), _err_atom(ld, op),
        _err_atom(ld, type), pi
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

"""
    PL_error(ld, ERR_PERMISSION_SSU_DEF, def) -> false

Raise `error(permission_error(assert, procedure, Name/Arity), context(Caller, _))` for the
predicate `def`, when a clause would mix SSU (`=>`, `?=>`) and normal clauses in it
(pl-error.c:370-381; raised by `add_ssu_clause`, since SSU1).
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, def::Definition{T}
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_PERMISSION_SSU_DEF
    pi = PL_new_term_ref(ld)
    gd = _query_gd(ld)
    unify_definition(gd, ld, MODULE_user(gd), pi, def, 0, GP_NAMEARITY | GP_HIDESYSTEM)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :permission_error, 3),
        _err_atom(ld, mk_sym(T, :assert)), _err_atom(ld, mk_sym(T, :procedure)), pi
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

"""
    PL_error(ld, pred, arity, msg, ERR_PERMISSION, action, type, obj::term_t) -> false

Raise `error(permission_error(Action, Type, Obj), context(…, Msg))` (pl-error.c).
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code,
    action::T, type::T, obj::term_t
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_PERMISSION
    PL_cons_functor(
        ld, formal, _err_functor(ld, :permission_error, 3), _err_atom(ld, action),
        _err_atom(ld, type), obj
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)
end

"""
    PL_error(ld, ERR_DETERMINISM, def, expected, found, decl) -> false

Raise `error(determinism_error(Name/Arity, Expected, Found, Decl), context(Caller, _))` for the
predicate `def` (pl-error.c): `decl` is `guard`, `guard_in_caller` or `property`.
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, def::Definition{T}, expected::T, found::T,
    decl::T
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_DETERMINISM
    gd = _query_gd(ld)
    pi = PL_new_term_ref(ld)
    unify_definition(gd, ld, MODULE_user(gd), pi, def, 0, GP_NAMEARITY | GP_HIDESYSTEM)
    PL_cons_functor(
        ld, formal, _err_functor(ld, :determinism_error, 4), pi, _err_atom(ld, expected),
        _err_atom(ld, found), _err_atom(ld, decl)
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

"""
    PL_error(ld, ERR_DET_GOAL, goal::term_t, expected, found) -> false

Raise `error(determinism_error(Goal, Expected, Found, goal), context(Caller, _))` for the goal of a
`\$/1` (pl-error.c).
"""
function PL_error(
    ld::PL_local_data{T}, id::PL_error_code, goal::term_t, expected::T, found::T
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_DET_GOAL
    PL_cons_functor(
        ld, formal, _err_functor(ld, :determinism_error, 4), goal, _err_atom(ld, expected),
        _err_atom(ld, found), _err_atom(ld, mk_sym(T, :goal))
    )
    return _PL_error_close!(ld, caller, fid, except, formal, swi)
end

# PORT: pl-error.c PL_get_stdbool_ex
# DIVERGES: returns the Boolean, or `nothing` with the error raised (see `PL_get_stdbool`).
# Upstream's `API_STUB` wrapper (pl-error.c:1300) of the same name is the C API's no-LD entry, not a separate function here.
"The Boolean term reference `t` holds, or `nothing` after raising `type_error(bool, T)` (pl-error.c)."
function PL_get_stdbool_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Bool} where {T}
    b = PL_get_stdbool(ld, t)
    b === nothing || return b
    PL_error(ld, ERR_TYPE, mk_sym(T, :bool), t)
    return nothing
end

# PORT: pl-error.c PL_get_bool_ex
# DIVERGES: as `PL_get_stdbool_ex` (upstream writes an `int`).
"The Boolean term reference `t` holds, or `nothing` after raising `type_error(bool, T)` (pl-error.c)."
PL_get_bool_ex(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_stdbool_ex(ld, t)

# PORT: pl-error.c PL_get_char_ex
# DIVERGES: returns the code, or `nothing` with the error raised (see `PL_get_char`). The Julia `PL_get_char`
# (src/pl-string.jl, pl-privitf.c) already raises `type_error(character, C)` where it fails, as upstream's does,
# so the `PL_error` here is the second raise: `_PL_error_open` does not overrule the pending exception.
"The character code term reference `t` holds (`eof`: also -1), or `nothing` after raising `type_error(character, T)` (pl-error.c)."
function PL_get_char_ex(
    ld::PL_local_data{T}, t::term_t, eof::Bool
)::Union{Nothing, Int} where {T}
    c = PL_get_char(ld, t, eof)
    c === nothing || return c
    PL_error(ld, ERR_TYPE, mk_sym(T, :character), t)
    return nothing
end

# PORT: pl-error.c PL_unify_bool_ex
"""
Unify term reference `t` with the Boolean `val`: a variable gets `true` or `false`; a Boolean must
agree; anything else raises `type_error(bool, T)` (pl-error.c).
"""
function PL_unify_bool_ex(ld::PL_local_data{T}, t::term_t, val::Bool)::Bool where {T}
    if PL_is_variable(ld, t)
        return PL_unify_atom(ld, t, mk_sym(T, val ? Symbol("true") : Symbol("false")))
    end
    v = PL_get_bool(ld, t)
    v === nothing || return v == val
    return PL_error(ld, ERR_TYPE, mk_sym(T, :bool), t)
end

# PORT: pl-error.c PL_get_atom_ex
# DIVERGES: returns the atom, or `nothing` with the error raised (see `PL_get_atom`).
# Upstream's `API_STUB` wrapper (pl-error.c:1079) of the same name is the C API's no-LD entry, not a separate function here.
"The atom term reference `t` holds, or `nothing` after raising `type_error(atom, T)` (pl-error.c)."
function PL_get_atom_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, T} where {T}
    a = PL_get_atom(ld, t)
    a === nothing || return a
    PL_error(ld, ERR_TYPE, mk_sym(T, :atom), t)
    return nothing
end

# PORT: pl-error.c is_negative_integer
# SYNC: 10.1.21
"True if term reference `t` holds an integer below 0 (pl-error.c)."
function is_negative_integer(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    neg = false
    n = _number_alloc!(ld)                                  # number n
    if PL_get_number(ld, t, n)
        if n.type === V_INTEGER
            neg = n.i < 0
        elseif n.type === V_MPZ
            neg = n.mpz < 0                                 # mpz_sgn(n.value.mpz) < 0
        end
    end
    _number_free!(ld, 1)                                    # clearNumber(&n)
    return neg
end

# PORT: pl-error.c int_range_error
# SYNC: 10.1.21
"""
Raise the error for the integer `t` that the C integer type `type` cannot hold: `representation_error(Type(T))`, or
`domain_error(not_less_than_zero, T)` for a negative integer and an unsigned type; false (pl-error.c).
"""
function int_range_error(
    ld::PL_local_data{T}, t::term_t, type::T, is_unsigned::Bool
)::Bool where {T}
    if is_unsigned && is_negative_integer(ld, t)
        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
    end
    return PL_error(ld, ERR_REPRESENTATION_CULPRIT, type, t)
end

# PORT: pl-error.c PL_get_integer_ex
# DIVERGES: returns the value, or `nothing` with the error raised (see `PL_get_integer`).
"""
The C `int` term reference `t` holds, or `nothing` after raising `representation_error(int(T))` (an
integer out of range) or `type_error(integer, T)` (pl-error.c).
"""
function PL_get_integer_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    i = PL_get_integer(ld, t)
    i === nothing || return i
    if PL_is_integer(ld, t)
        int_range_error(ld, t, mk_sym(T, :int), false)      # SYNC: 10.1.21
        return nothing
    end
    PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)
    return nothing
end

# PORT: pl-error.c PL_get_long_ex
# DIVERGES: returns the value, or `nothing` with the error raised (see `PL_get_long`).
# Upstream's `API_STUB` wrapper (pl-error.c:1111) of the same name is the C API's no-LD entry, not a separate function here.
"""
The C `long` term reference `t` holds, or `nothing` after raising `representation_error(long(T))` (an
integer out of range) or `type_error(integer, T)` (pl-error.c).
"""
function PL_get_long_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    i = PL_get_long(ld, t)
    i === nothing || return i
    if PL_is_integer(ld, t)
        int_range_error(ld, t, mk_sym(T, :long), false)     # SYNC: 10.1.21
        return nothing
    end
    PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)
    return nothing
end

# PORT: pl-error.c PL_get_intptr_ex
# DIVERGES: the branch of a 64-bit platform whose `long` is a pointer's size (`SIZEOF_LONG ==
# SIZEOF_VOIDP`: Linux, macOS): `PL_get_long_ex`, so its error is `representation_error(long(T))`, as
# swipl 10.1.18 on x86_64-linux raises it.
# Upstream's `API_STUB` wrapper (pl-error.c:1144) of the same name is the C API's no-LD entry, not a separate function here.
"The C `intptr_t` term reference `t` holds, or `nothing` with the error raised (pl-error.c)."
PL_get_intptr_ex(ld::PL_local_data{T}, t::term_t) where {T} = PL_get_long_ex(ld, t)

# PORT: pl-error.c PL_get_pointer_ex
# DIVERGES: returns the integer, or `nothing` with the error raised; the kernel's "pointers" are integers (an answer
# reference, a worklist or component handle), so the C cast `intToPointer` is the identity. Every term that is no pointer
# integer, a plain integer too, raises `type_error(address, T)` (pl-error.c:1335-1341), NOT `type_error(integer, T)` of
# `PL_get_int64_ex`. Upstream's `API_STUB` wrapper of the same name is not a separate function here.
"The pointer (an int64) of the pointer integer term reference `t` holds, or `nothing` after raising `type_error(address, T)` (pl-error.c `PL_get_pointer_ex`)."
function PL_get_pointer_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    p = PL_get_pointer(ld, t)
    p === nothing || return p
    PL_error(ld, ERR_TYPE, mk_sym(T, :address), t)
    return nothing
end

# PORT: pl-error.c PL_get_size_ex
# DIVERGES: returns the value, or `nothing` with the error raised (or none: upstream's plain
# `false`); the out parameter's C type is the third argument. On the WORDS (f3b-5a): a
# value word's entry read as its value (`_value_term`, upstream's `PL_get_number`), an unbound cell,
# an atom or a compound word `type_error(integer, T)` (PL_error makes an unbound culprit
# `instantiation_error`).
# Upstream's `API_STUB` wrapper (pl-error.c:1294) of the same name is the C API's no-LD entry, not a separate function here.
"""
The `size_t` term reference `t` holds — an integer from 0 to 2^64-1 — or `nothing` after raising
`domain_error(not_less_than_zero, T)`, `representation_error(size_t(T))` or `type_error(integer, T)`
(pl-error.c).
"""
function PL_get_size_ex(
    ld::PL_local_data{T}, t::term_t, ::Type{UInt64}
)::Union{Nothing, UInt64} where {T}
    k, x, _ = _deref_loc(ld, -(t + 1))                      # Word p = valTermRef(t); deRef(p)
    if k == DU_VALUE && isTaggedIntW(x)                     # if ( isTaggedInt(*p) )
        valInt(x) >= 0 && return UInt64(valInt(x))          # *i = (size_t)v
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
        return nothing
    end
    if k != DU_VALUE                                        # a variable, an atom, a compound
        PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)
        return nothing
    end
    p = _value_term(ld, x)                                  # PL_get_number(t, &n): no export
    if isInteger(p)
        if integer_is_int64(p)
            v = int64_value(p)
            v >= 0 && return UInt64(v)
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
            return nothing
        end
        bv = bigint_value(p)                                # switch(mpz_to_uint64(n.value.mpz, &v))
        if bv < 0                                           # case -1
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
        elseif bv <= typemax(UInt64)                        # case 0: *i = v
            return UInt64(bv)
        else                                                # case 1
            int_range_error(ld, t, mk_sym(T, :size_t), true)    # SYNC: 10.1.21
        end
        return nothing
    end

    PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)
    return nothing
end

# ORIGINAL: `PL_get_size_ex` for a caller that compares the size with an `Int`: an index, a count or a length of the kernel, which never
# reaches `typemax(Int)`. A `size_t` past it is therefore `typemax(Int)`: as far beyond every length as the number itself, and no error, as
# upstream (S13THIN17). A caller that stores the size and answers it later uses `_get_size_bits`.
"The size term reference `t` holds as an `Int`, `typemax(Int)` for a larger one, or `nothing` after the error of `PL_get_size_ex`."
function PL_get_size_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    v = PL_get_size_ex(ld, t, UInt64)
    v === nothing && return nothing
    return v > typemax(Int) ? typemax(Int) : Int(v)
end

# ORIGINAL (S13THIN17): `PL_get_size_ex` for a limit the kernel keeps in an `Int` field: the 64 bits of the `size_t`. `(size_t)-1` is -1, 0 is
# 0, the number `PL_unify_int64` answers is upstream's; the field is compared through `% UInt`.
"The size term reference `t` holds as the `Int` of the same 64 bits, or `nothing` after the error of `PL_get_size_ex`."
function _get_size_bits(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    v = PL_get_size_ex(ld, t, UInt64)
    return v === nothing ? nothing : v % Int
end

# PORT: pl-error.c pl_get_uint64
# DIVERGES: returns the value, or `nothing` (upstream writes `*i` and returns false); `ex` as upstream: with it false no
# error is raised. Structured as `PL_get_size_ex`, on the WORDS: a value word's entry read as its value (`_value_term`,
# upstream's `PL_get_number`); `mpz_to_uint64`'s three answers are the three comparisons of the bigint.
"""
The `uint64_t` term reference `t` holds, or `nothing`: with `ex`, after raising `domain_error(not_less_than_zero, T)`,
`representation_error(uint64_t(T))` or `type_error(integer, T)` (pl-error.c).
"""
function pl_get_uint64(
    ld::PL_local_data{T}, t::term_t, ex::Bool
)::Union{Nothing, UInt64} where {T}
    k, x, _ = _deref_loc(ld, -(t + 1))                      # Word p = valTermRef(t); deRef(p)
    if k == DU_VALUE && isTaggedIntW(x)                     # if ( isTaggedInt(*p) )
        valInt(x) >= 0 && return UInt64(valInt(x))          # *i = v
        ex && PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
        return nothing
    end
    if k == DU_VALUE
        p = _value_term(ld, x)                              # PL_get_number(t, &n): no export
        if isInteger(p)
            if integer_is_int64(p)                          # case V_INTEGER
                v = int64_value(p)
                v >= 0 && return UInt64(v)
                ex && PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
                return nothing
            end
            bv = bigint_value(p)                            # case V_MPZ: mpz_to_uint64(n.value.mpz, &v)
            if bv < 0                                       # case -1
                ex && PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
            elseif bv <= typemax(UInt64)                    # case 0
                return UInt64(bv)
            else                                            # case 1 (SYNC: 10.1.21)
                ex && int_range_error(ld, t, mk_sym(T, :uint64_t), true)
            end
            return nothing
        end
    end
    ex && PL_error(ld, ERR_TYPE, mk_sym(T, :integer), t)
    return nothing
end

# PORT: pl-error.c PL_get_uint64_ex
# DIVERGES: returns the value, or `nothing` with the error raised, where upstream writes `*i`.
"The `uint64_t` term reference `t` holds, or `nothing` after raising the error (pl-error.c; see `pl_get_uint64`)."
PL_get_uint64_ex(ld::PL_local_data{T}, t::term_t) where {T} = pl_get_uint64(ld, t, true)

# PORT: pl-error.c PL_get_list_ex
"As `PL_get_list`; on neither a list cell nor `[]`, false after raising `type_error(list, L)` (pl-error.c)."
function PL_get_list_ex(
    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t
)::Bool where {T}
    PL_get_list(ld, l, h, t) && return true
    PL_get_nil(ld, l) && return false
    return PL_error(ld, ERR_TYPE, mk_sym(T, :list), l)
end

# PORT: pl-error.c PL_unify_list_ex
"Unify `l` with a list cell, its head and tail into `h` and `t`; `[]` fails, anything else is `type_error(list, l)` (pl-error.c)."
function PL_unify_list_ex(
    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t
)::Bool where {T}
    PL_unify_list(ld, l, h, t) && return true
    PL_get_nil(ld, l) && return false
    return PL_error(ld, ERR_TYPE, mk_sym(T, :list), l)
end

# PORT: pl-error.c PL_unify_nil_ex
"Unify `l` with `[]`; a list cell fails, anything else is `type_error(list, l)` (pl-error.c)."
function PL_unify_nil_ex(ld::PL_local_data{T}, l::term_t)::Bool where {T}
    PL_unify_nil(ld, l) && return true
    PL_is_list(ld, l) && return false
    return PL_error(ld, ERR_TYPE, mk_sym(T, :list), l)
end

# PORT: pl-error.c PL_get_nil_ex
"Whether term reference `l` holds `[]`; on a non-list, false after raising `type_error(list, L)` (pl-error.c)."
function PL_get_nil_ex(ld::PL_local_data{T}, l::term_t)::Bool where {T}
    ld.exception_term != 0 && return false                  # PL_exception(0)
    PL_get_nil(ld, l) && return true
    PL_is_list(ld, l) && return false
    return PL_error(ld, ERR_TYPE, mk_sym(T, :list), l)
end

# PORT: pl-error.c PL_get_arg_ex
# DIVERGES: `n` is an `Int` (upstream's `size_t`); the error's culprit is built with `PL_put_integer`, where upstream
# uses `PL_put_uint64`: the same integer for every `n` an `Int` holds. The check made here around `_PL_get_arg`
# (`term` a compound and `0 < n <= arity`) is the one `PL_get_arg_sz` of src/pl-fli.jl makes.
"""
Put argument `n` (from 1) of the compound term reference `term` into `arg`; otherwise false after raising
`domain_error(natural, N)` (pl-error.c; also for a `term` that is no compound).
"""
function PL_get_arg_ex(
    ld::PL_local_data{T}, n::Int, term::term_t, arg::term_t
)::Bool where {T}
    na = PL_get_name_arity(ld, term)                        # PL_get_arg(n, term, arg): a compound ...
    if na !== nothing && PL_is_compound(ld, term) && n > 0 && n <= na[2]    # ... and 0 < n <= arity
        return _PL_get_arg(ld, n, term, arg)
    end
    a = PL_new_term_ref(ld)
    PL_put_integer(ld, a, n)                                # PL_put_uint64(a, n)
    return PL_error(ld, ERR_DOMAIN, mk_sym(T, :natural), a)
end

# PORT: pl-error.c PL_get_module_ex
# DIVERGES: returns the module, or `nothing` with the error raised, where upstream writes `*m`. `PL_get_module`
# (pl-fli.c: `PL_get_atom` then `lookupModule`) is the two steps here.
"The module the atom term reference `name` holds names (created if none), or `nothing` after raising `type_error(atom, Name)` (pl-error.c)."
function PL_get_module_ex(ld::PL_local_data{T}, name::term_t) where {T}
    a = PL_get_atom(ld, name)
    a === nothing || return lookupModule(_query_gd(ld), a)
    PL_error(ld, ERR_TYPE, mk_sym(T, :atom), name)
    return nothing
end

# PORT: pl-error.c PL_type_error
"Raise `type_error(Expected, Actual)` (pl-error.c `PL_type_error`); false."
PL_type_error(ld::PL_local_data{T}, expected::String, actual::term_t) where {T} =
    PL_error(ld, ERR_CHARS_TYPE, expected, actual)

# PORT: pl-error.c PL_domain_error
"Raise `domain_error(Expected, Actual)` (pl-error.c `PL_domain_error`); false."
PL_domain_error(ld::PL_local_data{T}, expected::String, actual::term_t) where {T} =
    PL_error(ld, ERR_DOMAIN, mk_sym(T, Symbol(expected)), actual)

# PORT: pl-error.c PL_resource_error
# DIVERGES: the resource's atom is a value of the term type, made from its text: no reference is taken on it.
"Raise `resource_error(Resource)` (pl-error.c `PL_resource_error`); false."
PL_resource_error(ld::PL_local_data{T}, resource::String) where {T} =
    PL_error(ld, "", 0, "", ERR_RESOURCE, mk_sym(T, Symbol(resource)))

# PORT: pl-error.c PL_no_memory
"Raise `resource_error(memory)` (pl-error.c `PL_no_memory`); false."
PL_no_memory(ld::PL_local_data{T}) where {T} =
    PL_error(ld, "", 0, "", ERR_RESOURCE, mk_sym(T, :memory))

# PORT: pl-error.c PL_representation_error
# DIVERGES: the atom is a value of the term type, made from its text: no reference is taken on it.
"Raise `representation_error(Representation)` (pl-error.c `PL_representation_error`); false."
PL_representation_error(ld::PL_local_data{T}, representation::String) where {T} =
    PL_error(ld, ERR_REPRESENTATION, mk_sym(T, Symbol(representation)))

# PORT: pl-error.c PL_representation_error_culprit
# SYNC: 10.1.21
# DIVERGES: the atom is a value of the term type, made from its text: no reference is taken on it.
"Raise `representation_error(Representation(Culprit))` (pl-error.c `PL_representation_error_culprit`); false."
PL_representation_error_culprit(
    ld::PL_local_data{T}, representation::String, culprit::term_t
) where {T} =
    PL_error(ld, ERR_REPRESENTATION_CULPRIT, mk_sym(T, Symbol(representation)), culprit)

# PORT: pl-error.c PL_existence_error
# DIVERGES: the atom is a value of the term type, made from its text: no reference is taken on it.
"Raise `existence_error(Type, Actual)` (pl-error.c `PL_existence_error`); false."
PL_existence_error(ld::PL_local_data{T}, type::String, actual::term_t) where {T} =
    PL_error(ld, ERR_EXISTENCE, mk_sym(T, Symbol(type)), actual)

# PORT: pl-error.c PL_permission_error
# DIVERGES: the atoms are values of the term type, made from their text: no reference is taken on them.
"Raise `permission_error(Op, Type, Obj)` (pl-error.c `PL_permission_error`); false."
PL_permission_error(ld::PL_local_data{T}, op::String, type::String, obj::term_t) where {T} =
    PL_error(
        ld, "", 0, "", ERR_PERMISSION, mk_sym(T, Symbol(op)), mk_sym(T, Symbol(type)), obj
    )

# PORT: pl-error.c PL_instantiation_error
# DIVERGES: `actual` is read by nothing, as upstream (`(void)actual`); `valid_term_t` is a debug check of the C API.
"Raise `instantiation_error` (pl-error.c `PL_instantiation_error`); false."
PL_instantiation_error(ld::PL_local_data{T}, actual::term_t) where {T} =
    PL_error(ld, ERR_INSTANTIATION)

# PORT: pl-error.c PL_uninstantiation_error
"Raise `uninstantiation_error(Actual)` (pl-error.c `PL_uninstantiation_error`); false."
PL_uninstantiation_error(ld::PL_local_data{T}, actual::term_t) where {T} =
    PL_error(ld, "", 0, "", ERR_UNINSTANTIATION, 0, actual)

# ---- pl-error.c: the API stubs `<name>_api` (the scheme of src/pl-fli.jl, "the API stubs") ----
# Since 11.1.0 these functions have an LD form (`DECL_LD`) the kernel calls, which does not check its term references (one may be an
# argument of a frame), and an `API_STUB` that does.

# PORT: pl-error.c PL_uninstantiation_error as PL_uninstantiation_error_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:889 at the target, `API_STUB(bool)(PL_uninstantiation_error)(term_t actual)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl).
"`PL_uninstantiation_error` as a foreign caller reaches it: `actual` is checked when `validate_api` is set (pl-error.c)."
function PL_uninstantiation_error_api(
    ld::PL_local_data{T}, actual::term_t
)::Bool where {T}
    valid_term_t(ld, actual)                            # valid_term_t(actual)
    return PL_uninstantiation_error(ld, actual)
end

# PORT: pl-error.c PL_type_error as PL_type_error_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:920 at the target, `API_STUB(bool)(PL_type_error)(const char *expected, term_t actual)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl).
"`PL_type_error` as a foreign caller reaches it: `actual` is checked when `validate_api` is set (pl-error.c)."
function PL_type_error_api(
    ld::PL_local_data{T}, expected::String, actual::term_t
)::Bool where {T}
    valid_term_t(ld, actual)                            # valid_term_t(actual)
    return PL_type_error(ld, expected, actual)
end

# PORT: pl-error.c PL_domain_error as PL_domain_error_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:936 at the target, `API_STUB(bool)(PL_domain_error)(const char *expected, term_t actual)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl).
"`PL_domain_error` as a foreign caller reaches it: `actual` is checked when `validate_api` is set (pl-error.c)."
function PL_domain_error_api(
    ld::PL_local_data{T}, expected::String, actual::term_t
)::Bool where {T}
    valid_term_t(ld, actual)                            # valid_term_t(actual)
    return PL_domain_error(ld, expected, actual)
end

# PORT: pl-error.c PL_existence_error as PL_existence_error_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:952 at the target, `API_STUB(bool)(PL_existence_error)(const char *type, term_t actual)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl).
"`PL_existence_error` as a foreign caller reaches it: `actual` is checked when `validate_api` is set (pl-error.c)."
function PL_existence_error_api(
    ld::PL_local_data{T}, type::String, actual::term_t
)::Bool where {T}
    valid_term_t(ld, actual)                            # valid_term_t(actual)
    return PL_existence_error(ld, type, actual)
end

# PORT: pl-error.c PL_permission_error as PL_permission_error_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:971 at the target, `API_STUB(bool)(PL_permission_error)(const char *op, const char *type, term_t obj)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl).
"`PL_permission_error` as a foreign caller reaches it: `obj` is checked when `validate_api` is set (pl-error.c)."
function PL_permission_error_api(
    ld::PL_local_data{T}, op::String, type::String, obj::term_t
)::Bool where {T}
    valid_term_t(ld, obj)                               # valid_term_t(obj)
    return PL_permission_error(ld, op, type, obj)
end

# PORT: pl-error.c PL_get_integer_ex as PL_get_integer_ex_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:1211 at the target, `API_STUB(bool)(PL_get_integer_ex)(term_t t, int *i)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl); the integer is the result, or `nothing`.
"`PL_get_integer_ex` as a foreign caller reaches it: `t` is checked when `validate_api` is set (pl-error.c)."
function PL_get_integer_ex_api(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Int} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_integer_ex(ld, t)
end

# PORT: pl-error.c PL_get_bool_ex as PL_get_bool_ex_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:1444 at the target, `API_STUB(bool)(PL_get_bool_ex)(term_t t, int *i)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl); the Boolean is the result, or `nothing`.
"`PL_get_bool_ex` as a foreign caller reaches it: `t` is checked when `validate_api` is set (pl-error.c)."
function PL_get_bool_ex_api(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Bool} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_bool_ex(ld, t)
end

# PORT: pl-error.c PL_get_char_ex as PL_get_char_ex_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:1460 at the target, `API_STUB(bool)(PL_get_char_ex)(term_t t, int *p, int eof)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl); the code is the result, or `nothing`.
"`PL_get_char_ex` as a foreign caller reaches it: `t` is checked when `validate_api` is set (pl-error.c)."
function PL_get_char_ex_api(
    ld::PL_local_data{T}, t::term_t, eof::Bool
)::Union{Nothing, Int} where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_char_ex(ld, t, eof)
end

# PORT: pl-error.c PL_unify_list_ex as PL_unify_list_ex_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:1494 at the target, `API_STUB(bool)(PL_unify_list_ex)(term_t l, term_t h, term_t t)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl).
"`PL_unify_list_ex` as a foreign caller reaches it: `l`, `h` and `t` are checked when `validate_api` is set (pl-error.c)."
function PL_unify_list_ex_api(
    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t
)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    valid_term_t(ld, h)                                 # valid_term_t(h)
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_list_ex(ld, l, h, t)
end

# PORT: pl-error.c PL_unify_nil_ex as PL_unify_nil_ex_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:1515 at the target, `API_STUB(bool)(PL_unify_nil_ex)(term_t l)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl).
"`PL_unify_nil_ex` as a foreign caller reaches it: `l` is checked when `validate_api` is set (pl-error.c)."
function PL_unify_nil_ex_api(
    ld::PL_local_data{T}, l::term_t
)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    return PL_unify_nil_ex(ld, l)
end

# PORT: pl-error.c PL_get_list_ex as PL_get_list_ex_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:1534 at the target, `API_STUB(bool)(PL_get_list_ex)(term_t l, term_t h, term_t t)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl).
"`PL_get_list_ex` as a foreign caller reaches it: `l`, `h` and `t` are checked when `validate_api` is set (pl-error.c)."
function PL_get_list_ex_api(
    ld::PL_local_data{T}, l::term_t, h::term_t, t::term_t
)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    valid_term_t(ld, h)                                 # valid_term_t(h)
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_get_list_ex(ld, l, h, t)
end

# PORT: pl-error.c PL_get_nil_ex as PL_get_nil_ex_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:1557 at the target, `API_STUB(bool)(PL_get_nil_ex)(term_t l)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl).
"`PL_get_nil_ex` as a foreign caller reaches it: `l` is checked when `validate_api` is set (pl-error.c)."
function PL_get_nil_ex_api(
    ld::PL_local_data{T}, l::term_t
)::Bool where {T}
    valid_term_t(ld, l)                                 # valid_term_t(l)
    return PL_get_nil_ex(ld, l)
end

# PORT: pl-error.c PL_unify_bool_ex as PL_unify_bool_ex_api
# SYNC: 11.1.0 f9f5f6231
# (pl-error.c:1579 at the target, `API_STUB(bool)(PL_unify_bool_ex)(term_t t, int val)`.)
# DIVERGES: as `PL_reset_term_refs_api` (src/pl-fli.jl).
"`PL_unify_bool_ex` as a foreign caller reaches it: `t` is checked when `validate_api` is set (pl-error.c)."
function PL_unify_bool_ex_api(
    ld::PL_local_data{T}, t::term_t, val::Bool
)::Bool where {T}
    valid_term_t(ld, t)                                 # valid_term_t(t)
    return PL_unify_bool_ex(ld, t, val)
end

# PORT: pl-error.c fits_size
# DIVERGES: the 64-bit arm only (`#define fits_size(v) true`, pointers of 8 bytes); upstream's 32-bit function raises
# `representation_error(size_t)` for a value past `UINTPTR_MAX`.
"Whether the 64-bit value `val` fits a `size_t` (pl-error.c): always, where `size_t` has 64 bits."
fits_size(val::Int64)::Bool = true

# ── the errno-driven codes (Y1) ─────────────────────────────────────────────────────────────────
# ORIGINAL (Y1): the `errno` values that `ERR_FILE_OPERATION` and `ERR_SYSCALL` test, kept under errno.h's names; a number that
# differs on macOS is `os_number`'s (src/os/pl-osnum.jl), the others are the same on both systems.
# (`EPERM` is src/os/pl-stream.jl's, which `Scontrol_memfile` needs and which is included first.)
const EAGAIN = os_number_ex(:EAGAIN)
const ENOMEM = 12
const EACCES = 13
const ENFILE = 23
const EMFILE = 24
const EROFS = 30
const EPIPE = 32
const ENAMETOOLONG = os_number_ex(:ENAMETOOLONG)
const ENOTEMPTY = os_number_ex(:ENOTEMPTY)
const ELOOP = os_number_ex(:ELOOP)

# ORIGINAL (Y1): `MSG_ERRNO` (pl-error.h) is a sentinel pointer upstream; here a sentinel text that `PL_error`
# replaces by `strerror(errno)` (pl-error.c: `msg = OsError()`).
"The `msg` that asks `PL_error` for the text of `errno` (pl-error.h `MSG_ERRNO`)."
const MSG_ERRNO = "\x01MSG_ERRNO"

# The `msg` of a context: `MSG_ERRNO` is `strerror(errno)` (pl-error.c `msg = OsError()`).
_errno_msg(msg::String, errno::Int)::String =
    msg == MSG_ERRNO ? Base.Libc.strerror(errno) : msg

# PORT: pl-error.c PL_error
# DIVERGES: upstream reads the global `errno`; here `errno` is an argument.
"""
    PL_error(ld, pred, arity, msg, ERR_FILE_OPERATION, action, type, file::term_t, errno) -> false

Raise the error a failed operation on a file reports, by `errno` (pl-error.c `ERR_FILE_OPERATION`):
`permission_error(Action, Type, File)` for `EACCES`, `EPERM`, `EROFS` and `ENOTEMPTY` (`lock` for
`EAGAIN`), `resource_error(max_files)`, `representation_error(max_path_length |
max_symbolic_links)`, else `existence_error(Type, File)`. `msg` is the context's second argument:
`MSG_ERRNO` is `strerror(errno)`. With the Prolog flag `fileerrors` off nothing is raised: the caller just fails.
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code,
    action::T, type::T, file::term_t, errno::Int
)::Bool where {T}
    truePrologFlag(ld, PLFLAG_FILEERRORS) || return false       # pl-error.c:128
    msg == MSG_ERRNO && errno == EPLEXCEPTION && return false   # pl-error.c:133
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_FILE_OPERATION
    if errno == EAGAIN || errno == EACCES || errno == EPERM || errno == EROFS ||
        errno == ENOTEMPTY
        errno == EAGAIN && (action = mk_sym(T, :lock))         # Hack for file-locking
        PL_cons_functor(
            ld, formal, _err_functor(ld, :permission_error, 3), _err_atom(ld, action),
            _err_atom(ld, type), file
        )
    elseif errno == EMFILE || errno == ENFILE
        PL_cons_functor(
            ld, formal, _err_functor(ld, :resource_error, 1),
            _err_atom(ld, mk_sym(T, :max_files))
        )
    elseif errno == ELOOP || errno == ENAMETOOLONG
        repr = errno == ELOOP ? :max_symbolic_links : :max_path_length
        PL_cons_functor(
            ld, formal, _err_functor(ld, :representation_error, 1),
            _err_atom(ld, mk_sym(T, repr))
        )
    else                                                       # what about the other cases?
        errno == EPIPE && isempty(msg) && (msg = "Broken pipe")
        PL_cons_functor(
            ld, formal, _err_functor(ld, :existence_error, 2), _err_atom(ld, type), file
        )
    end
    return _PL_error_close!(
        ld, caller, fid, except, formal, swi, pred, arity, _errno_msg(msg, errno)
    )
end

# PORT: pl-error.c PL_error
# DIVERGES: upstream reads the global `errno`; here it is an argument.
"""
    PL_error(ld, pred, arity, msg, ERR_SYSCALL, op, errno) -> false

Raise `error(system_error, context(…, Msg))` for a system call `op` that failed with `errno`, or
`resource_error(no_memory)` for `ENOMEM` (pl-error.c `ERR_SYSCALL`). `msg` is the context's second
argument: `MSG_ERRNO` is `strerror(errno)`, and an empty one is `op`.
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code,
    op::String, errno::Int
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_SYSCALL
    msg = _errno_msg(msg, errno)
    isempty(msg) && (msg = op)                                  # if ( !msg ) msg = op;
    if errno == ENOMEM
        PL_cons_functor(
            ld, formal, _err_functor(ld, :resource_error, 1),
            _err_atom(ld, mk_sym(T, :no_memory))
        )
    else
        PL_put_atom(ld, formal, mk_sym(T, :system_error))
    end
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg)
end

# PORT: pl-error.c PL_error
# (the `ERR_IMPORT_PROC` branch, pl-error.c:447-470; raised by import/1, MOD5a)
"""
    PL_error(ld, pred, arity, msg, ERR_IMPORT_PROC, proc, dest, old) -> false

Raise `error(permission_error(import_into(Dest), procedure, Name/Arity), context(Pred/Arity, Msg))` for `proc`;
with `old` (a module name; `nothing`: none) the message is `already_from(Old)`, else the atom `msg` (pl-error.c).
"""
function PL_error(
    ld::PL_local_data{T}, pred::String, arity::Int, msg::String, id::PL_error_code,
    proc::Procedure{T}, dest::T, old::Union{Nothing, T}
)::Bool where {T}
    h = _PL_error_open(ld)
    h === nothing && return false
    caller, fid, except, formal, swi = h
    @assert id == ERR_IMPORT_PROC
    pi = PL_new_term_ref(ld)
    gd = _query_gd(ld)
    unify_definition(gd, ld, MODULE_user(gd), pi, proc.definition, 0, GP_NAMEARITY)   # PL_unify_predicate(pi, pred, GP_NAMEARITY)
    into = _message_term(ld, :import_into, _err_atom(ld, dest))
    PL_cons_functor(
        ld, formal, _err_functor(ld, :permission_error, 3), into,
        _err_atom(ld, mk_sym(T, :procedure)), pi
    )
    msgterm = old === nothing ? 0 : _message_term(ld, :already_from, _err_atom(ld, old))
    return _PL_error_close!(ld, caller, fid, except, formal, swi, pred, arity, msg, msgterm)
end

# ── printing messages (pl-error.c), since R1f ───────────────────────────────────────────────────

# PORT: pl-error.c OK_RECURSIVE
# (swipl-devel cbf4e189, src/pl-error.c:990)
"How deep `printMessage` may nest before it stops calling print_message/2 (pl-error.c `OK_RECURSIVE`)."
const OK_RECURSIVE = 10

# PORT: pl-error.c printMessagev
# (swipl-devel cbf4e189, src/pl-error.c:992-1063; printMessage :992-1002 is the varargs wrapper of printMessagev,
# `printMessage` below)
# DIVERGES: the message is upstream's `va_list` as the tuple `PL_unify_termv` takes, or a term reference holding it, laid out on
# the cells by the caller (f3b-4; upstream's `PL_TERM, msg`): `av+1` is unified with it. The
# severity is the atom of the Symbol. `Sdprintf` to `Serror` and `PL_write_term(Serror, …)` in the fallback branches are
# COLLECTED on the local data's `messages` (`_qlf_Sdprintf!`, `_qlf_pl_write!`, src/pl-qlf.jl: the text,
# then the message term), as the boot loop's diagnostics are; `PL_backtrace(5, 1)` is `_qlf_backtrace!`, which writes the frames
# to `user_error` as upstream does and collects their text the same way (nothing when `Sopenmem` fails).
"""
Print the message `msg` (a term reference that holds it, or the tagged arguments of `PL_unify_termv`), of severity `severity` (`:warning`, `:error`, …), by calling
print_message/2 with the pending exception and wakeup list set aside (pl-error.c). False when that raised
(the exception is kept); true when it printed or merely failed.
"""
function printMessagev(
    ld::PL_local_data{T}, severity::Symbol, msg::M
)::Bool where {T, M <: Union{term_t, Tuple}}
    gd = _query_gd(ld)
    pred = gd.procedures_print_message2         # PROCEDURE_print_message2

    ld.in_print_message += 1
    if ld.in_print_message >= OK_RECURSIVE * 3
        fatalError(ld, "printMessage(): recursive call\n")
        return false
    end
    wstate = saveWakeup(ld, true)
    if wstate === nothing
        ld.in_print_message -= 1
        return false
    end

    av = PL_new_term_refs(ld, 2)
    PL_put_atom(ld, av, mk_sym(T, severity))
    # PL_unify_termv(av+1, args); `PL_TERM` of a reference is `PL_unify`
    rc = msg isa term_t ? PL_unify(ld, av + 1, msg) : PL_unify_termv(gd, ld, av + 1, msg)

    if rc
        # Suser_error is never NULL: the standard streams are open from the engine's creation (`initIO`)
        if Sferror(Suser_error(ld)::IOSTREAM) == 0
            if isDefinedProcedure(gd, pred) && ld.in_print_message <= OK_RECURSIVE
                rc = PL_call_predicate(
                    gd, ld, nothing, PL_Q_NODEBUG | PL_Q_PASS_EXCEPTION, pred, av
                )
            else
                if ld.in_print_message <= OK_RECURSIVE * 2
                    _qlf_Sdprintf!(ld, "print_message/2: recursive call: ")
                    if ReadingSource(ld)                # source_file_name:source_line_no
                        line = ld.read_source.position.lineno
                        _qlf_Sdprintf!(ld, "$(_qlf_source_file_text(ld)):$(line) ")
                    end
                    rc = _qlf_pl_write!(ld, av + 1)          # PL_write_term(Serror, av+1, 1200, 0)
                    _qlf_Sdprintf!(ld, "\n")
                    _qlf_backtrace!(ld, 5, PL_BT_SAFE)               # PL_backtrace(5, 1)
                else                                # in_print_message == 2
                    _qlf_Sdprintf!(ld, "printMessage(): recursive call\n")
                end
            end
        else
            if Sferror(Serror(ld)::IOSTREAM) == 0 &&
                truePrologFlag(ld, PLFLAG_DEBUG_ON_ERROR)
                _qlf_Sdprintf!(
                    ld,
                    string(
                        "[",
                        PL_thread_self(ld),
                        "] printMessage(): Cannot write to user_error:\n"
                    )
                )
                rc = _qlf_pl_write!(ld, av + 1)              # PL_write_term(Serror, av+1, 1200, 0)
                _qlf_Sdprintf!(ld, "\n")
            else
                rc = false
            end
        end
    end

    if !rc && PL_exception(ld, 0) != 0
        wstate = wakeup_state(                  # set(&wstate, WAKEUP_KEEP_URGENT_EXCEPTION)
            wstate.fid, wstate.outofstack, wstate.flags | WAKEUP_KEEP_URGENT_EXCEPTION
        )
    else
        rc = true
    end

    restoreWakeup(ld, wstate)
    ld.in_print_message -= 1

    return rc
end

# PORT: pl-error.c printMessage
# DIVERGES: upstream's `printMessage(severity, ...)` is the variadic wrapper of `printMessagev` (`va_start`, call,
# `va_end`); the message is a term reference here (see `printMessagev`), so the wrapper passes it on.
"Print the message term reference `msg` holds, of severity `severity` (pl-error.c; see `printMessagev`)."
function printMessage(ld::PL_local_data{T}, severity::Symbol, msg::term_t)::Bool where {T}
    # (inference barrier, docs/architecture.md "The recursive group")
    return Base.invokelatest(printMessagev, ld, severity, msg)::Bool
end

# PORT: pl-error.c $inc_message_count as pl_inc_message_count1_va
# (PRED_IMPL("$inc_message_count", 1, inc_message_count, 0), pl-error.c:1457-1474 at the pin)
# DIVERGES: `GD->statistics.errors|warnings` are the database's fields `statistics_errors` and `statistics_warnings`
# (`GD->statistics` has no struct here, src/pl-global.jl).
"""
    '\$inc_message_count'(+Level)

Count a printed message of severity `Level` (`error` or `warning`; other levels are ignored) (pl-error.c). The
argument must be an atom (`type_error(atom, Level)`); boot/messages.pl's print_message/2 calls it.
"""
function pl_inc_message_count1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0
    a = PL_get_atom_ex(ld, A1)

    if a !== nothing
        level = sym_key(a)                              # an atom's identity (a blob has no text)
        if level == sym_key(mk_sym(T, :error))          # a == ATOM_error
            @atomic _query_gd(ld).statistics_errors += 1        # ATOMIC_INC(&GD->statistics.errors)
            ld.statistics.errors += 1
        elseif level == sym_key(mk_sym(T, :warning))    # a == ATOM_warning
            @atomic _query_gd(ld).statistics_warnings += 1      # ATOMIC_INC(&GD->statistics.warnings)
            ld.statistics.warnings += 1
        end                                             # other levels are ignored

        return FTRUE
    end

    return FFALSE
end

# PORT: pl-error.c BeginPredDefs as PL_predicates_from_error
"pl-error.c's registration table (`BeginPredDefs(error)`)."
const PL_predicates_from_error = (
    PL_extension("\$inc_message_count", 1, pl_inc_message_count1_va, PL_FA_VARARGS),
)
