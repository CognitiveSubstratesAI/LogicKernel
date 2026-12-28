# ORIGINAL: chooses which implementation of the term interface a term-generic test file runs on; Prolog has one term representation.
# test/term_under_test.jl — the term implementation under test, for a TERM-GENERIC test file.
#
# A test that reaches the kernel only through the term interface is TERM-GENERIC: it must pass on
# EVERY implementation, not only on the one it was written against — otherwise the interface is
# whatever that one implementation happens to do. Such a file starts with
#
#     include(joinpath(@__DIR__, "..", "term_under_test.jl"))
#     const _UT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
#
# THE PAYLOAD. Julia compiles the kernel once per process for each term type, and a process runs many files (a CI
# group), so every file takes the payload above: the values Prolog has. A file that needs another one says why, in
# `# payload: <reason>` on the line of the call or on the line above (test/test_type_discipline.jl checks it). The files
# that need a value of no Prolog type share one more payload, `LK_PAYLOAD_OTHER`.
#
# and builds and reads terms only with `lk_sym`/`lk_gnd`/`lk_var`/`lk_name`/`lk_value` and the
# interface itself. test/runtests.jl finds such files BY THAT INCLUDE and runs each once per
# implementation in `LK_TERM_IMPLS`, setting LOGICKERNEL_TERM. Run alone, a file reads the same
# variable, default `reference`:
#
#     LOGICKERNEL_TERM=alt tools/run_tests.sh test/core_lang/test_unify.jl
#
# The implementations: `reference` — `Term{G}` (src/default_term.jl), for the payload `G` the file
# asks for; `alt` — `AltTerm{false}` (test/core_lang/alt_term.jl), deliberately unlike it, which
# takes any payload; `alt_interned` — `AltTerm{true}`, which also SHARES ground compounds, as SWI's
# `copy_term/2` shares ground subterms (pl-copyterm.c). A file that is NOT term-generic (it tests one type's own behaviour, like
# test/core_lang/test_default_term.jl) does not include this.
using LogicKernel

const LK_TERM_IMPLS = ("reference", "alt", "alt_interned")
const LK_TERM_IMPL = get(ENV, "LOGICKERNEL_TERM", "reference")
LK_TERM_IMPL in LK_TERM_IMPLS || error(
    "LOGICKERNEL_TERM=$(repr(LK_TERM_IMPL)): expected one of $(join(LK_TERM_IMPLS, ", "))"
)

isdefined(Main, :LKAltTerm) ||
    Base.include(Main, joinpath(@__DIR__, "core_lang", "alt_term.jl"))
using Main.LKAltTerm: AltTerm, alt_sym, alt_gnd, alt_var, alt_name, alt_value

"The term type under test, for a file whose grounded payload is `G`."
lk_term_type(::Type{G}) where {G} =
    if LK_TERM_IMPL == "reference"
        Term{G}
    else
        AltTerm{LK_TERM_IMPL == "alt_interned"}
    end

"""
The payload of a file that needs a value of NO Prolog type (`NUM_OTHER`): the usual one, a `Bool`, and a
`Vector{Float64}`, a value without a grounded key. One payload for all of them, so a process compiles it once.
"""
const LK_PAYLOAD_OTHER = Union{
    Int64, Float64, String, BigInt, Rational{BigInt}, Bool, Vector{Float64}
}

"The symbol `name`."
lk_sym(::Type{Term{G}}, name::Symbol) where {G} = sym_term(Term{G}, name)
lk_sym(::Type{AltTerm{H}}, name::Symbol) where {H} = alt_sym(AltTerm{H}, name)

"The grounded value `v`."
lk_gnd(::Type{Term{G}}, v) where {G} = gnd_term(Term{G}, v)
lk_gnd(::Type{AltTerm{H}}, v) where {H} = alt_gnd(AltTerm{H}, v)

"A CALLER's variable — checked: keys at or above `KERNEL_VAR_BASE` are the kernel's."
lk_var(::Type{Term{G}}, key::UInt64) where {G} = var_term(Term{G}, key)
lk_var(::Type{AltTerm{H}}, key::UInt64) where {H} = alt_var(AltTerm{H}, key)

"The name of a symbol."
lk_name(t::Term) = sym_name(t)
lk_name(t::AltTerm) = alt_name(t)

"The host value of a grounded term."
lk_value(t::Term) = gnd_value(t)
lk_value(t::AltTerm) = alt_value(t)

"""
A symbol's Prolog text as `writeq` writes it: the reserved `[]` bare; a text atom bare when it is a
plain lowercase identifier, otherwise quoted — so the TEXT atom `'[]'` is written quoted, and swipl
reads the two apart. Every swipl differential writes symbols through this.
"""
function lk_atom_text(t)::String
    n = String(sym_text(t))
    if is_reserved_symbol(t)
        is_nil(t) || error("lk_atom_text: no Prolog text for the reserved symbol $n")
        return "[]"
    end
    occursin(r"^[a-z][A-Za-z0-9_]*$", n) && return n
    return "'" * replace(n, "\\" => "\\\\", "'" => "\\'") * "'"
end

"""
`==/2`: two terms are identical in the standard order (`compareStandard(a, b, true) == 0`), and two
vectors of terms elementwise. A term-generic test compares terms with this, never with Base `==`,
which is the reference type's own convenience — `AltTerm`'s throws.
"""
lk_eq(a, b)::Bool = compareStandard(a, b, true) == 0

# A global cell that is not a variable's binding: a value table's box (`_is_box`) and, since TX1e, the undo list's cell
# (`ld.undo_list`, the first global cell: `[]` on a fresh engine, as swipl's `init_undo_list`, pl-undo.c:42-52). Disclosed
# change of this helper: swipl keeps that cell non-zero too, so the count of a fresh engine would be 1 without it.
_lk_not_a_binding(ld, p)::Bool =
    LogicKernel._is_box(ld, p) || (ld.undo_list != 0 && p == ld.undo_list)

# The variables bound in an engine: every global cell up to `gTop` that is not 0 (since L1b stage C2 a
# cell is a word, 0 when unbound) — a variable's binding, and the cells of every compound laid out — but
# a value table's box, which is not a variable (`_is_box`). Until f3-3 also the keyed variables' entries
# in the binding store, and a cell was told by its key (`gkey`); every position up to `gTop` that is not a
# box is a cell (`allocGlobalCells!`), so the count is the same.
#
# NOT counted (TAB1 TB4, D-0083): EXACTLY the two non-zero cells of the engine's PERMANENT delay list `-([])` (`emptyStacks!` makes
# it as upstream's `init_delay_list`, pl-setup.c:1558 / pl-tabling.c:1580; a fresh engine pays +2 slots, +4 global cells of which
# these 2 are non-zero: audit D-0621 item 1; the helper returns the compound's p:p+1 and nothing else): a compound's functor and its `[]`, non-zero from the
# first instruction and below every mark. They are the engine's own structure, as the permanent unbound cells of its term
# references, not a binding a test made. Before TB4 a new engine counted 0, and every test that pins a count (the flatness
# mark of test_rules_swipl.jl, `lk_no_bindings` after a case) reads it unchanged.
function lk_base_cells(ld)::UnitRange{Int}
    t = ld.tabling.delay_list
    t == 0 && return 1:0
    w = ld.slots[t + 1]
    LogicKernel._is_gcompound(w) || return 1:0
    p = LogicKernel.valPtr(w)
    return p:(p + 1)
end
function lk_bound_count(ld)::Int
    base = lk_base_cells(ld)
    return count(
        p -> ld.gstack[p] != 0 && !(p in base) && !_lk_not_a_binding(ld, p), 1:(ld.gTop)
    )
end
lk_no_bindings(ld)::Bool = lk_bound_count(ld) == 0
# The same, OUTSIDE the frozen region (L1e e5a; audit D-0036): a ball raised outside any query keeps its
# cells below `frozen_bar` until the outermost query's close (upstream: until GC — pl-gvar.c resets the bar
# only at the thread's end). Those cells are the ball, not a leak; a binding above the bar is.
function lk_bound_count_unfrozen(ld)::Int
    base = lk_base_cells(ld)
    return count(
        p -> ld.gstack[p] != 0 && !(p in base) && !_lk_not_a_binding(ld, p),
        (ld.frozen_bar + 1):(ld.gTop)
    )
end
lk_no_bindings_unfrozen(ld)::Bool = lk_bound_count_unfrozen(ld) == 0

# THE ANSWER, as a test reads it (f3-2, audit D-0111 Q5): the value a term reference holds, read off the
# cells once (`export_cells`, f3a's reader) — the one way a test reads an answer, since `slotValue` and
# `resolve_term` go with the keyed variables in f3. An unbound cell comes back as a variable of the
# export: sharing WITHIN one read is kept, and `lk_answers` reads several references with ONE export, so
# a variable shared between them comes back shared. (A caller's own variable is not handed back: the
# answer's variables are the export's — SWI's interface, where the caller holds term references.)
"The value term reference `t` holds, read off the cells (one export)."
lk_answer(ld::LogicKernel.PL_local_data{T}, t::Int) where {T} =
    LogicKernel.export_cells(ld, LogicKernel.cell_export{T}(), -(t + 1))
"The values of the term references `ts`, read off the cells with ONE export (shared variables stay shared)."
function lk_answers(ld::LogicKernel.PL_local_data{T}, ts::Int...)::Vector{T} where {T}
    ex = LogicKernel.cell_export{T}()
    return T[LogicKernel.export_cells(ld, ex, -(t + 1)) for t in ts]
end

# A slot's side value (`SLOT_VALUE`; f3-1, Q1 (b)): since f3 only a grounded value, read as its side word.
# (Until f3-3 the tests of the boundary also stored a KEYED variable here, and `lk_boundary_word!` laid a
# keyed variable's value-table word in a cell; both went with the keyed variables.)
"Store `v` in slot `s` as the slot's own side value (`SLOT_VALUE`): a grounded value since f3."
function lk_side_value!(ld, s::Int, v)
    ld.slot_values[s] = v
    ld.slots[s] = LogicKernel.SLOT_VALUE
    return nothing
end
lk_eq(a::AbstractVector, b::AbstractVector)::Bool =
    length(a) == length(b) && all(((x, y),) -> lk_eq(x, y), zip(a, b))

# THE LOAD'S MESSAGES, as a test reads them (LB4 b2, D-0286 LQ7): `load_file!` returns `(status, ball)` and the
# messages are print_message/2's, so a test collects them with a `user:message_hook/3` clause, loaded from a
# file of its own before the file under test: every `error` and `warning` message is recorded (the hook
# succeeds, so it is not printed) as `user:'$lk_message'(Kind, Term)`, then read back in order and retracted.
# The other kinds (`silent`, `informational`, …) go to print_message/2's own printing, as in swipl.
const LK_MESSAGE_COLLECTOR = """
:- dynamic('\$lk_message'/2).
message_hook(Term, Kind, _Lines) :-
    ( Kind == error ; Kind == warning ),
    assertz('\$lk_message'(Kind, Term)).
"""
# The same collector, failing after the record (as the swipl drivers' hooks that end in `fail`), so
# print_message/2 still prints the message to user_error, as in swipl.
const LK_MESSAGE_COLLECTOR_PRINTING = replace(
    LK_MESSAGE_COLLECTOR, "(Kind, Term))." => "(Kind, Term)),\n    fail."
)
"""
Install the `user:message_hook/3` collector of [`LK_MESSAGE_COLLECTOR`](@ref) on the database of `ld`, once
(loaded with `load_file!` from a file of its own); `printing=true` installs
[`LK_MESSAGE_COLLECTOR_PRINTING`](@ref) instead (the message is recorded AND printed). `kinds` names the message kinds recorded (default `error` and
`warning`; `(:silent,)` for the `debug_mode(_)` messages, `(:informational,)` for `unwind(abort)`).
"""
function lk_install_message_collector!(
    gd::LogicKernel.PL_global_data{T}, ld::LogicKernel.PL_local_data{T};
    printing::Bool=false,
    kinds::Tuple{Vararg{Symbol}}=(:error, :warning)
)::Nothing where {T}
    m = LogicKernel.mk_sym(T, Symbol("\$lk_message"))
    if LogicKernel.isCurrentProcedure(
        LogicKernel.sym_key(m), 2, LogicKernel.MODULE_user(gd)
    ) === nothing
        hook = tempname() * "_lk_message_collector.pl"     # once per database
        text = printing ? LK_MESSAGE_COLLECTOR_PRINTING : LK_MESSAGE_COLLECTOR
        kinds == (:error, :warning) ||
            (
                text = replace(
                    text,
                    "( Kind == error ; Kind == warning )" =>
                        "( " * join(("Kind == $k" for k in kinds), " ; ") * " )"
                )
            )
        write(hook, text)
        hst, hball = LogicKernel.load_file!(gd, ld, hook)
        rm(hook; force=true)
        hst === :ok ||
            error("lk_install_message_collector!: the collector did not load: $hst $hball")
    end
    return nothing
end

"""
The `(kind, term)` pairs the collector recorded since the last call, in the order they were printed;
they are retracted. The collector must be installed ([`lk_install_message_collector!`](@ref)).
"""
function lk_take_messages!(
    ld::LogicKernel.PL_local_data{T}
)::Vector{Tuple{Symbol, T}} where {T}
    m = LogicKernel.mk_sym(T, Symbol("\$lk_message"))
    q = LogicKernel.mk_expr(T, T[m, lk_var(T, UInt64(1)), lk_var(T, UInt64(2))])
    qual(g) = LogicKernel.mk_expr(
        T, T[LogicKernel.mk_sym(T, :(:)), LogicKernel.mk_sym(T, :user), g]
    )
    msgs = Tuple{Symbol, T}[
        (lk_name(LogicKernel.child(a, 2)), LogicKernel.child(a, 3)) for a in
        (LogicKernel.child(r, 3) for r in LogicKernel.query_answers(ld, qual(q)))
    ]
    retract = LogicKernel.mk_expr(T, T[LogicKernel.mk_sym(T, :retractall), q])
    LogicKernel.query_answers(ld, qual(retract); limit=1)
    return msgs
end

"""
Load `path` with `load_file!` and collect its `error` and `warning` messages through a `user:message_hook/3`
collector: `(status, ball, msgs)`, `msgs` the `(kind, term)` pairs in the order they were printed.
"""
function lk_load_file_messages!(
    gd::LogicKernel.PL_global_data{T}, ld::LogicKernel.PL_local_data{T},
    path::AbstractString
) where {T}
    lk_install_message_collector!(gd, ld)
    lk_take_messages!(ld)                                   # earlier messages are not this load's
    st, ball = LogicKernel.load_file!(gd, ld, path)
    return (st, ball, lk_take_messages!(ld))
end

# WHICH swipl THE LIVE DIFFERENTIALS ASK. Every test file runs `swipl` of the process's PATH, so the PATH is the one place. During a sync
# (tools/SYNC_TARGET is there) the kernel answers as the target, while the swipl on PATH is still the oracle of the pin (tools/SWIPL_VERSION).
# Where a build of the target is installed it is put before that one, for this process and its children: in `LOGICKERNEL_TARGET_SWIPL` (its
# `bin` directory; empty: ask the pin's), by default `~/.local/swipl-pin2-<the commit's first 8 digits>/bin`. Without such a build (CI)
# nothing changes. The answer cache (tools/oracle_cache/swipl) stays first: it runs the next `swipl` of the PATH and keys by that binary.
# The pin move removes tools/SYNC_TARGET, and this block then does nothing.
"The commit of the sync that runs (`<root>/tools/SYNC_TARGET`), or `nothing`."
function lk_sync_target(root::AbstractString)::Union{Nothing, String}
    file = joinpath(root, "tools", "SYNC_TARGET")
    isfile(file) || return nothing
    m = match(r"^commit:\s*([0-9a-f]{40})\s*$"m, read(file, String))
    return m === nothing ? nothing : String(m[1])
end

"The search path `path` with `bin` before every directory but those of the answer cache (`oracle_cache`); `bin` is in it once."
function lk_path_with_target(path::AbstractString, bin::AbstractString)::String
    dirs = filter(!=(bin), String.(split(path, ':')))
    n = something(
        findfirst(d -> basename(rstrip(d, '/')) != "oracle_cache", dirs), length(dirs) + 1
    )
    return join(insert!(dirs, n, String(bin)), ':')
end

"The commit of the target's swipl when the live differentials of this process ask it, else `nothing`: they ask the pin's."
const LK_TARGET_SWIPL = let target = lk_sync_target(joinpath(@__DIR__, ".."))
    bin = if target === nothing
        ""
    else
        get(ENV, "LOGICKERNEL_TARGET_SWIPL",
            joinpath(homedir(), ".local", "swipl-pin2-" * target[1:8], "bin"))
    end
    if !isempty(bin) && isfile(joinpath(bin, "swipl"))
        ENV["PATH"] = lk_path_with_target(get(ENV, "PATH", ""), bin)
        target
    end
end

"`Name(Integer)` as text for the term reference `t` of the engine `ld` when it holds such a term, else the empty text."
function lk_culprit_text(ld, t)::String
    K = LogicKernel
    na = K.PL_get_name_arity(ld, t)
    (na === nothing || na[2] != 1) && return ""
    a = K.PL_new_term_ref(ld)
    K._PL_get_arg(ld, 1, t, a)
    n = K.number()
    K.PL_get_number(ld, a, n) || return ""
    v = n.type === K.V_INTEGER ? BigInt(n.i) : n.mpz
    return string(lk_name(na[1]), "(", v, ")")
end

"""
Whether the `L_*` mutex `id` of `gd` is free, now or within 10 seconds: what a test asks after a call that must have released it.
Another thread of the database (one that waits, ends or collects) may hold it for a moment; a lock that a call left held stays held.
"""
lk_lock_free(gd, id::Int)::Bool =
    !LogicKernel.holdsLock(gd, id) ||
    timedwait(() -> !LogicKernel.holdsLock(gd, id), 10.0; pollint=0.001) === :ok
