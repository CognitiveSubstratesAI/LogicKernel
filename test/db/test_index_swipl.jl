# ORIGINAL: live differential of the clause index against swipl, and the indexing contract; upstream has no counterpart (it tests SWI against itself).
# test/db/test_index_swipl.jl — the kernel's port of pl-index.c must behave as SWI-Prolog does.
#
# THREE JUDGES:
#   1. THE CONTRACT (always runs): for every call, the answers through the index equal the answers
#      of a scan of every clause — in order, duplicates kept. Indexing never changes answers.
#   2. SWI-Prolog/swipl-devel#1537 (always runs): an argument right after a run of void head
#      arguments is indexed — its reproducers get their indexes (upstream defect, fixed in 0728e8c;
#      the kernel had fixed it on 2026-10-02).
#   3. LIVE swipl: random fact programs (static and dynamic, unique / few / variable-heavy /
#      compound / deep arguments) and a random sequence of calls — on dynamic predicates
#      interleaved with retract/1 (first answer), retractall/1 and garbage_collect_clauses, swipl's
#      automatic clause GC switched off so both collect at the same points — run by swipl and by
#      the kernel, in one database. Equal for EVERY operation: the answers, in order, and the clause
#      each retract removed; each answer's determinism (`call_cleanup(G, Det=true)` — exactly
#      where the index left no clause choice), also through the VM; every index
#      `predicate_property(P, indexed(L))` reports (arguments, position, speedup to the float, list,
#      realised; the bucket count where it does not depend on hash values); the primary index.
#      EVERY predicate is compared in full since the 2026-10-11 sync: until upstream's 0728e8c
#      swipl did not index an argument after a run of voids, and the predicates whose head code
#      holds an H_VOID_N were compared on their answers alone.
#      A control proves the determinism channel can fail: a run without any index answers the same
#      but is judged different.
using Random
include(joinpath(@__DIR__, "index_testlib.jl"))

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _X = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_xs(n) = lk_sym(_X, Symbol(n))
_xg(v::Int) = lk_gnd(_X, v)
_xe(f, xs...) = mk_expr(_X, _X[_xs(f), xs...])
let n = UInt64(0)
    global _xv() = mk_var(_X, n += 1)
end

# ── the program ─────────────────────────────────────────────────────────────────────────────────
"""
A predicate of the generated program: its clauses and the operations on it, in order — `:call`,
and on a dynamic predicate also `:retract` (the first answer), `:retractall`, `:gc`
(`garbage_collect_clauses`) and `:clause` (`clause(G, true)`, every answer; `_xclause` only).
"""
struct _XPred
    name::Symbol
    arity::Int
    dynamic::Bool
    heads::Vector{_X}
    ops::Vector{Tuple{Symbol, _X}}
end

"Argument `i` (1-based) of clause `c` under `profile` — the shapes that drive SWI's decisions."
function _xarg(rng::AbstractRNG, profile::Symbol, c::Int, k::Int)::_X
    few() = _xs("a$(rand(rng, 0:k))")
    if profile === :unique_atom
        return _xs("u$c")
    elseif profile === :unique_int
        return _xg(1000 + c)
    elseif profile === :few_atom
        return few()
    elseif profile === :few_int
        return _xg(rand(rng, 0:k))
    elseif profile === :const
        return _xs(:a0)
    elseif profile === :void
        return _xv()
    elseif profile === :mixed_var
        return rand(rng) < 0.75 ? few() : _xv()
    elseif profile === :sparse_var
        return rand(rng) < 0.95 ? _xs("u$c") : _xv()
    elseif profile === :compound_few
        return _xe(:f, few())
    elseif profile === :compound_unique
        return _xe(:f, _xs("u$c"))
    elseif profile === :compound_mixed
        r = rand(rng)
        return if r < 0.4
            _xe(:f, few())
        elseif r < 0.8
            _xe(:g, _xs("u$c"), _xv())
        else
            few()
        end
    elseif profile === :deep                    # one functor, nested keys: list (deep) indexes
        return _xe(:f, _xe(:g, few(), _xs("u$c")), rand(rng) < 0.5 ? few() : _xv())
    end
    error("unknown profile $profile")
end

const _XPROFILES = (
    :unique_atom, :unique_int, :few_atom, :few_int, :const, :void, :mixed_var, :sparse_var,
    :compound_few, :compound_unique, :compound_mixed, :deep
)

"A call pattern from clause argument `t`: a variable, a generalisation of `t`, or a fresh value."
function _xgoal_arg(rng::AbstractRNG, t::_X)::_X
    r = rand(rng)
    r < 0.4 && return _xv()
    r < 0.5 && return rand(rng, (_xs(:zz), _xg(99999), _xe(:f, _xs(:zz))))
    return _xgeneralise(rng, t)
end
function _xgeneralise(rng::AbstractRNG, t::_X)::_X
    kind(t) === VAR && return _xv()
    kind(t) === EXPR || return t
    return mk_expr(
        _X,
        _X[
            if i == 1
                child(t, 1)
            else
                (rand(rng) < 0.25 ? _xv() : _xgeneralise(rng, child(t, i)))
            end
            for i in 1:nchildren(t)
        ]
    )
end

"The generated program: `n` predicates, deterministic for a given seed."
function _xprogram(seed::Int, n::Int)::Vector{_XPred}
    rng = Xoshiro(seed)
    preds = _XPred[]
    for p in 1:n
        arity = rand(rng, 1:5)
        ncl = rand(rng, (1, 2, 3, 5, 8, 10, 11, 12, 16, 33, 64, 65, 120, 300))
        profiles = [rand(rng, _XPROFILES) for _ in 1:arity]
        ks = [rand(rng, 1:5) for _ in 1:arity]
        name = Symbol("p$p")
        heads = [
            _xe(name, (_xarg(rng, profiles[i], c, ks[i]) for i in 1:arity)...) for
            c in 1:ncl
        ]
        dynamic = rand(rng, Bool)
        ops = Tuple{Symbol, _X}[]
        for _ in 1:rand(rng, 4:10)
            h = rand(rng, heads)
            push!(
                ops,
                (:call, _xe(name, (_xgoal_arg(rng, child(h, i + 1)) for i in 1:arity)...))
            )
            dynamic || continue
            r = rand(rng)                               # retract, retractall and GC in between
            if r < 0.30
                h = rand(rng, heads)
                pat = _xe(
                    name,
                    (
                        rand(rng) < 0.5 ? _xv() : _xgeneralise(rng, child(h, i + 1))
                        for i in 1:arity
                    )...
                )
                push!(ops, (:retract, pat))
            elseif r < 0.38
                h = rand(rng, heads)
                pat = _xe(
                    name,
                    (
                        rand(rng) < 0.7 ? _xv() : _xgeneralise(rng, child(h, i + 1))
                        for i in 1:arity
                    )...
                )
                push!(ops, (:retractall, pat))
            elseif r < 0.50
                push!(ops, (:gc, _xs(:gc)))
            end
        end
        push!(preds, _XPred(name, arity, dynamic, heads, ops))
    end
    return preds
end

"The SWI-Prolog/swipl-devel#1537 reproducers, with the call orders of the issue."
function _xhvoid()::Vector{_XPred}
    hp = [_xe(:hv_p, _xv(), _xv(), _xs("a$i")) for i in 1:100]
    hq = [_xe(:hv_q, _xv(), _xs(:x), _xs("a$i")) for i in 1:100]
    hp4 = [_xe(:hv_p4, _xv(), _xv(), _xs("a$i"), _xs("b$i")) for i in 1:100]
    hq4 = [_xe(:hv_q4, _xv(), _xv(), _xs("a$i"), _xs("b$i")) for i in 1:100]
    return [
        _XPred(:hv_p, 3, true, hp, [(:call, _xe(:hv_p, _xv(), _xv(), _xs(:a50)))]),
        _XPred(:hv_q, 3, true, hq, [(:call, _xe(:hv_q, _xv(), _xv(), _xs(:a50)))]),
        _XPred(
            :hv_p4, 4, true, hp4, [(:call, _xe(:hv_p4, _xv(), _xv(), _xv(), _xs(:b50)))]
        ),
        _XPred(
            :hv_q4, 4, true, hq4,
            [
                (:call, _xe(:hv_q4, _xv(), _xv(), _xs(:a50), _xs(:b50))),
                (:call, _xe(:hv_q4, _xv(), _xv(), _xv(), _xs(:b50)))
            ]
        )
    ]
end

"""
SWI-7's `[]` and the text atom `'[]'` as clause keys of one predicate, dynamic and static: they key
APART — `[]` compiles to `H_NIL`, keyed `ATOM_nil`, `'[]'` to an `H_ATOM` — as upstream's two atom
handles do; were they one key, the first argument's assessment would differ from swipl's. Built by
hand rather than drawn: a new profile in the random program moved every later draw, and its
measured coverage (49 of 57 retracts removing a clause) fell to 29 of 35.

The same for FUNCTOR names: `[](K)` and `'[]'(K)` are compounds of two functors in swipl
(`[](a) \\== '[]'(a)`, probed), so their functor keys differ too.
"""
function _xnil()::Vector{_XPred}
    keys = (mk_nil(_X), _xs("[]"), _xs(:a0))
    heads(name) = [_xe(name, keys[1 + (i % 3)], _xg(i)) for i in 1:60]
    calls(name) = [
        (:call, _xe(name, mk_nil(_X), _xv())), (:call, _xe(name, _xs("[]"), _xv())),
        (:call, _xe(name, _xv(), _xg(7)))
    ]
    # [](K), '[]'(K), a0(K): the reserved symbol and the text atom as functor NAMES
    fkey(j, i) = mk_expr(_X, _X[keys[j], _xg(i % 5)])
    fheads(name) = [_xe(name, fkey(1 + (i % 3), i), _xg(i)) for i in 1:60]
    fcalls(name) = [
        (:call, _xe(name, mk_expr(_X, _X[mk_nil(_X), _xv()]), _xv())),
        (:call, _xe(name, mk_expr(_X, _X[_xs("[]"), _xv()]), _xv())),
        (:call, _xe(name, mk_expr(_X, _X[mk_nil(_X), _xg(2)]), _xg(59))),
        (:call, _xe(name, _xv(), _xg(7)))
    ]
    return [
        _XPred(
            :nq_d, 2, true, heads(:nq_d),
            [calls(:nq_d); (:retract, _xe(:nq_d, mk_nil(_X), _xv())); calls(:nq_d)]
        ),
        _XPred(:nq_s, 2, false, heads(:nq_s), calls(:nq_s)),
        _XPred(
            :nqf_d, 2, true, fheads(:nqf_d),
            [
                fcalls(:nqf_d);
                (:retract, _xe(:nqf_d, mk_expr(_X, _X[mk_nil(_X), _xv()]), _xv()));
                fcalls(:nqf_d)
            ]
        ),
        _XPred(:nqf_s, 2, false, fheads(:nqf_s), fcalls(:nqf_s))
    ]
end

"""
Literal and list keys (V1, L1) in the first argument of one predicate, dynamic and static:
* numbers by kind and storage — a tagged integer (`H_SMALLINT`), an Int64 above the tagged range
  and a big integer (`H_MPZ`), a float (`H_FLOAT`), a rational (`H_MPQ`);
* list cells — `[aN|_]` (`H_LIST`) and `[X|Y]` whose variables recur in the second argument
  (`H_LIST_FF`) — and `'[|]'(a)`, which is no list cell (`H_FUNCTOR`).
`argKey` reads each clause's key from the new instructions, and `indexOfWord` keys each call: both
must come to swipl's determinism and first-argument assessment. Every answer is ground or has
singleton variables only, so it prints as swipl prints it.
"""
function _xlit()::Vector{_XPred}
    L(h, t) = _xe("[|]", h, t)
    function lhead(name, i)::_X
        j = i % 9
        j == 8 && return _xe(name, lk_gnd(_X, "s$(i % 4)"), _xg(i))                  # H_STRING
        j == 0 && return _xe(name, _xg(i), _xg(i))
        j == 1 && return _xe(name, lk_gnd(_X, 2^56 + i), _xg(i))
        j == 2 && return _xe(name, lk_gnd(_X, big(2)^70 + i), _xg(i))
        j == 3 && return _xe(name, lk_gnd(_X, i + 0.5), _xg(i))
        j == 4 && return _xe(name, lk_gnd(_X, Rational{BigInt}(2i + 1, 2)), _xg(i))
        j == 5 && return _xe(name, L(_xs("a$(i % 3)"), _xv()), _xg(i))
        j == 6 && return (X=_xv(); Y=_xv(); _xe(name, L(X, Y), _xe(:g, X, Y)))
        return _xe(name, _xe("[|]", _xs(:a)), _xg(i))
    end
    heads(name) = [lhead(name, i) for i in 1:64]
    calls(name) = [
        (:call, _xe(name, _xg(16), _xv())),
        (:call, _xe(name, lk_gnd(_X, 2^56 + 9), _xv())),
        (:call, _xe(name, lk_gnd(_X, big(2)^70 + 10), _xv())),
        (:call, _xe(name, lk_gnd(_X, 11.5), _xv())),
        (:call, _xe(name, lk_gnd(_X, Rational{BigInt}(25, 2)), _xv())),
        (:call, _xe(name, L(_xs(:a1), _xs(:b)), _xv())),
        (:call, _xe(name, L(_xs(:a2), mk_nil(_X)), _xv())),
        (:call, _xe(name, _xe("[|]", _xs(:a)), _xv())),
        (:call, _xe(name, _xv(), _xg(13))),
        (:call, _xe(name, lk_gnd(_X, "s1"), _xv()))
    ]
    # every first argument a list cell, two `H_LIST_FF` clauses among 80: the index goes DEEP into
    # the cell (its head, `1:1` — swipl 10.1.16 builds it here, probed; with 4 of 40 it does not),
    # where an `H_LIST_FF` clause reads upstream's two-void dummy (pl-index.c `skipToTerm`) — a
    # wildcard, so `[a7|t]` still finds it
    function dhead(name, i)::_X
        i in (25, 65) && return (X=_xv(); Y=_xv(); _xe(name, L(X, Y), _xe(:g, X, Y)))
        return _xe(name, L(_xs("a$i"), _xs(:t)), _xg(i))
    end
    dheads(name) = [dhead(name, i) for i in 1:80]
    dcalls(name) = [(:call, _xe(name, L(_xs("a$i"), _xs(:t)), _xv())) for i in (7, 15, 33)]
    return [
        _XPred(
            :lt_d, 2, true, heads(:lt_d),
            [
                calls(:lt_d);
                (:retract, _xe(:lt_d, L(_xs(:a0), _xs(:b)), _xv()));
                calls(:lt_d)
            ]
        ),
        _XPred(:lt_s, 2, false, heads(:lt_s), calls(:lt_s)),
        _XPred(:dl_d, 2, true, dheads(:dl_d), dcalls(:dl_d)),
        _XPred(:dl_s, 2, false, dheads(:dl_s), dcalls(:dl_s))
    ]
end

"""
clause/2 and retract/1 through the clause index (f3b-2b, decompiler design obligation 3): their clause
search reads the ARGUMENT CELLS of the head in its term reference (`_head_argv`, `argv_cells`), where a
call reads the goal's arguments. 40 keys in the first argument (a hash index) and 40 compounds that
differ in a deep argument (a deep index), each built by a call first; then clause/2 and retract/1 with
a bound first argument and with a bound deep argument — the second argument bound too, so an index
read off the wrong cells finds nothing — and a clause/2 that the index cannot narrow.
"""
function _xclause()::Vector{_XPred}
    D(b) = _xe(:f, _xs(:x), _xs(b))
    kheads = [_xe(:ck_d, _xs("k$i"), _xg(i)) for i in 1:40]
    dheads = [_xe(:cd_d, D("b$i"), _xg(i)) for i in 1:40]
    return [
        _XPred(
            :ck_d, 2, true, kheads,
            [
                (:call, _xe(:ck_d, _xs(:k3), _xv())),
                (:clause, _xe(:ck_d, _xs(:k7), _xg(7))),
                (:clause, _xe(:ck_d, _xs(:k7), _xv())),
                (:retract, _xe(:ck_d, _xs(:k9), _xg(9))),
                (:clause, _xe(:ck_d, _xs(:k9), _xv())),
                (:clause, _xe(:ck_d, _xv(), _xg(12))),
                (:call, _xe(:ck_d, _xs(:k9), _xv()))
            ]
        ),
        _XPred(
            :cd_d, 2, true, dheads,
            [
                (:call, _xe(:cd_d, D("b3"), _xv())),
                (:clause, _xe(:cd_d, D("b33"), _xg(33))),
                (:clause, _xe(:cd_d, D("b33"), _xv())),
                (:retract, _xe(:cd_d, D("b5"), _xg(5))),
                (:clause, _xe(:cd_d, D("b5"), _xv())),
                (:clause, _xe(:cd_d, _xe(:f, _xv(), _xs(:b20)), _xv())),
                (:call, _xe(:cd_d, D("b5"), _xv()))
            ]
        )
    ]
end

# ── running it in the kernel ────────────────────────────────────────────────────────────────────
"One `idx` report line's fields."
const _XIdx = Tuple{String, Vector{Int}, Vector{Int}, Float32, Bool, Bool, Int}

"True when a clause of `p` has an H_VOID_N in its head code — where the kernel's fix (SWI-Prolog/swipl-devel#1537) applies."
function _xvoid_run(p::IxPred)::Bool
    cref = p.def.impl_clauses.first_clause
    while cref !== nothing
        cl = cref.clause::LK.Clause{_X}
        codes = cl.codes
        pc = LK.Code(cl, 1)
        while pc.pc <= length(codes)
            LK.decode(pc) == LK.H_VOID_N && return true
            pc = LK.stepPC(pc)
        end
        cref = cref.next
    end
    return false
end

"""
Run the program; answers as text lines, index reports, primary indexes, the predicates the
kernel's fix (SWI-Prolog/swipl-devel#1537) can touch, and the predicate of each call.
`unindexed`: the oracle. `vm`: every call through the virtual machine (`vm_call`, V4a) — determinism is `PL_S_LAST`.
"""
function _xrun(preds::Vector{_XPred}; unindexed::Bool=false, vm::Bool=false)
    lines = String[]
    idx = _XIdx[]
    pidx = String[]
    goalpred = String[]
    db = IxDB{_X}()                                     # one database, as in swipl
    built = [ix_pred(_X, p.name, p.arity; dynamic=p.dynamic, db=db) for p in preds]
    for (p, b) in zip(preds, built), h in p.heads
        ix_assertz!(b, h)
    end
    affected = Set("$(p.name)/$(p.arity)" for (p, b) in zip(preds, built) if _xvoid_run(b))
    k = 0
    for (p, b) in zip(preds, built), (op, g) in p.ops
        k += 1
        push!(goalpred, "$(p.name)/$(p.arity)")
        if op === :call
            ans = if vm
                vm_call(b, g)
            elseif unindexed
                ix_call_unindexed(b, g)
            else
                ix_call(b, g)
            end
            for (a, det) in ans
                push!(lines, "$k $(ix_text(a)) $(det ? "det" : "nondet")")
            end
            push!(lines, "$k end")
        elseif op === :clause                           # clause(G, true): every answer
            for a in ix_clause(b, g)
                push!(lines, "$k clause $(ix_text(a))")
            end
            push!(lines, "$k end")
        elseif op === :retract                          # (retract(G) -> … ; …): first answer
            r = ix_retract!(b, g; after=_ -> false)
            push!(lines, "$k retract $(isempty(r) ? "none" : ix_text(r[1]))")
        elseif op === :retractall
            ix_retractall!(b, g)
            push!(lines, "$k retractall")
        else
            ix_gc!(db)
            push!(lines, "$k gc")
        end
    end
    for (p, b) in zip(preds, built)
        r = LK.unify_index_pattern(b.def)
        pa = "$(p.name)/$(p.arity)"
        if r !== nothing
            for d in r
                push!(
                    idx,
                    (pa, d.arguments, d.position, d.speedup, d.list, d.realised, d.buckets)
                )
            end
        end
        pi = ix_primary_index(b)
        push!(pidx, "$pa $(pi === nothing ? "none" : pi)")
    end
    return (; lines, idx, pidx, affected, goalpred)
end

"Without the determinism word: what the indexing contract compares."
_xstrip_det(ls::Vector{String})::Vector{String} =
    [replace(l, r" (det|nondet)$" => "") for l in ls]

# ── running it in swipl ─────────────────────────────────────────────────────────────────────────
const _XDRIVER = raw"""
:- initialization(main, main).
ans(K, G) :-
    forall(( call_cleanup(G, Det=true), ( Det == true -> D = det ; D = nondet ) ),
           ( copy_term(G, C), numbervars(C, 0, _, [singletons(true)]),
             format("~w ", [K]),
             write_term(C, [quoted(true), ignore_ops(true), numbervars(true)]),
             format(" ~w~n", [D]) )),
    format("~w end~n", [K]).
ret(K, G) :-
    (   retract(G)
    ->  copy_term(G, C), numbervars(C, 0, _, [singletons(true)]),
        format("~w retract ", [K]),
        write_term(C, [quoted(true), ignore_ops(true), numbervars(true)]), nl
    ;   format("~w retract none~n", [K])
    ).
cls(K, G) :-
    forall(clause(G, true),
           ( copy_term(G, C), numbervars(C, 0, _, [singletons(true)]),
             format("~w clause ", [K]),
             write_term(C, [quoted(true), ignore_ops(true), numbervars(true)]), nl )),
    format("~w end~n", [K]).
rall(K, G) :- retractall(G), format("~w retractall~n", [K]).
gcx(K) :- garbage_collect_clauses, format("~w gc~n", [K]).
report(P/N) :-
    functor(H, P, N),
    (   predicate_property(H, indexed(L))
    ->  forall(member(Dict, L),
               ( get_dict(arguments, Dict, A), get_dict(position, Dict, Pos),
                 get_dict(speedup, Dict, S), get_dict(list, Dict, Li),
                 get_dict(realised, Dict, R), get_dict(buckets, Dict, B),
                 format("idx ~w/~w ~w ~w ~w ~w ~w ~w~n", [P, N, A, Pos, S, Li, R, B]) ))
    ;   true
    ),
    (   '$get_predicate_attribute'(H, primary_index, I) -> true ; I = none ),
    format("pindex ~w/~w ~w~n", [P, N, I]).
"""

"Run the program in swipl: the same three outputs, parsed."
function _xswipl(preds::Vector{_XPred})
    mktempdir() do d
        io = IOBuffer()
        for p in preds
            p.dynamic && println(io, ":- dynamic $(p.name)/$(p.arity).")
        end
        for p in preds, h in p.heads
            p.dynamic || println(io, ix_text(h, ix_var_counts(h)), ".")
        end
        print(io, _XDRIVER)
        println(io, "main :-")
        # clause GC only where the program says, as in the kernel: no automatic collection
        println(io, "    '\$cgc_params'(_, _, _, 0, 1.0e30, 1.0e30),")
        for p in preds, h in p.heads
            p.dynamic && println(io, "    assertz(", ix_text(h, ix_var_counts(h)), "),")
        end
        k = 0
        for p in preds, (op, g) in p.ops
            k += 1
            if op === :call
                println(io, "    ans($k, ", ix_text(g), "),")
            elseif op === :clause
                println(io, "    cls($k, ", ix_text(g), "),")
            elseif op === :retract
                println(io, "    ret($k, ", ix_text(g), "),")
            elseif op === :retractall
                println(io, "    rall($k, ", ix_text(g), "),")
            else
                println(io, "    gcx($k),")
            end
        end
        println(
            io,
            "    forall(member(PI, [",
            join(("$(p.name)/$(p.arity)" for p in preds), ","),
            "]), report(PI))."
        )
        f = joinpath(d, "prog.pl")
        write(f, take!(io))
        out = split(read(`swipl -q $f`, String), '\n'; keepempty=false)
        lines = String[
            l for l in out if !startswith(l, "idx ") && !startswith(l, "pindex ")
        ]
        pidx = String[l[8:end] for l in out if startswith(l, "pindex ")]
        idx = _XIdx[]
        for l in out
            startswith(l, "idx ") || continue
            m = match(
                r"^idx (\S+) \[([\d,]*)\] \[([\d,]*)\] (\S+) (true|false) (true|false) (\d+)$",
                l
            )
            m === nothing && error("unparsed swipl line: $l")
            ints(s) = isempty(s) ? Int[] : parse.(Int, split(s, ','))
            push!(
                idx,
                (m[1], ints(m[2]), ints(m[3]), Float32(parse(Float64, m[4])),
                    m[5] == "true", m[6] == "true", parse(Int, m[7]))
            )
        end
        return (; lines, idx, pidx)
    end
end

"Index reports in a canonical order: by predicate, position, arguments, speedup."
_xorder(v::Vector{_XIdx})::Vector{_XIdx} = sort(v; by=i -> (i[1], i[3], i[2], i[4]))

"""
Differences between two index reports. Three allowances, each a consequence of the kernel's KEY
VALUES differing from SWI's atom and functor numbers (`indexOfWord`, DIVERGES) — never of logic:
  * BUCKETS: `perfect_size` searches for a collision-free table of at most 32 buckets using the
    keys' hash values, and returns 64 when there is none; below 64 the count is hash-dependent.
  * SPEEDUP to a few ulps: `assess_remove_duplicates` runs Welford's mean/variance over the
    per-key counts in SORTED-KEY order; other key values sum the same counts in another order.
    Uniform counts (standard deviation 0) still compare exactly — most indexes here.
  * ORDER of the deep indexes of one predicate: `add_deep_indexes` walks a list index's buckets.
Everything else — arguments, position, list, realised — must be equal.
"""
function _xidx_diff(ours::Vector{_XIdx}, theirs::Vector{_XIdx})::Vector{String}
    out = String[]
    length(ours) == length(theirs) ||
        push!(out, "index count: ours $(length(ours)), swipl $(length(theirs))")
    for (o, t) in zip(_xorder(ours), _xorder(theirs))
        same =
            o[1:3] == t[1:3] && o[5:6] == t[5:6] &&
            (o[4] == t[4] || isapprox(o[4], t[4]; rtol=4 * eps(Float32))) &&
            (t[7] > 64 ? o[7] == t[7] : o[7] <= 64)
        same || push!(out, "ours $o  swipl $t")
    end
    return out
end

"""
The same index in the sense of `_xidx_diff`'s rules, for the pinned residual: arguments, position, list and flags equal,
the speedup equal to a few ulps, the buckets equal where one side has more than 64 (`perfect_size` found no collision-free
table), otherwise both just at most 64. The pins hold values measured on one machine; a Float32 speedup is not bit-stable
across CPUs (FMA, libm), so a pin compared with `==` would fail on another runner. The bucket count below 64 follows the
keys' hash values, i.e. the atom numbers of the process (`indexOfWord`, DIVERGES): runtests.jl runs every file in ONE
process, so the atoms made by the files before this one move it (CI run 48710684385: p14/5 argument 2 had 8 buckets where
a single-file run measured 4). A pin of an exact small bucket count would fail on the order of the files, not on a defect.
"""
_xsame_idx(a::_XIdx, b::_XIdx)::Bool =
    a[1:3] == b[1:3] && a[5:6] == b[5:6] &&
    (a[7] > 64 || b[7] > 64 ? a[7] == b[7] : true) &&
    (a[4] == b[4] || isapprox(a[4], b[4]; rtol=4 * eps(Float32)))
_xsame_idxs(a::Vector{_XIdx}, b::Vector{_XIdx})::Bool =
    length(a) == length(b) && all(((x, y),) -> _xsame_idx(x, y), zip(a, b))
_xin_idxs(i::_XIdx, known::Vector{_XIdx})::Bool = any(k -> _xsame_idx(i, k), known)

"""
`_xidx_diff` with the KNOWN difference taken out: the indexes of `ours` and `theirs` that have no equal partner, as
`(only_ours, only_swipl)`. An index is matched to the first unmatched one of the other side that is the same in the sense
of `_xidx_diff` (arguments, position, list, realised, speedup to a few ulps, buckets as allowed there); the order of
both sides is `_xorder`. Used where the kernel ports a later swipl-devel than the oracle (see `_XKNOWN_*` below).
"""
function _xidx_residual(ours::Vector{_XIdx}, theirs::Vector{_XIdx})
    free = _xorder(theirs)
    only_ours = _XIdx[]
    for o in _xorder(ours)
        k = findfirst(t -> isempty(_xidx_diff([o], [t])), free)
        k === nothing ? push!(only_ours, o) : deleteat!(free, k)
    end
    return (only_ours, free)
end

"The first lines where two outputs differ."
function _xline_diff(a::Vector{String}, b::Vector{String})::Vector{String}
    out = String[]
    for i in 1:max(length(a), length(b))
        x = i <= length(a) ? a[i] : "<none>"
        y = i <= length(b) ? b[i] : "<none>"
        x == y || push!(out, "line $i: ours `$x`  swipl `$y`")
        length(out) >= 8 && break
    end
    return out
end

const _XSWIPL = (get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl"))
const _XSWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"
const _XSEED = 20261002

# KNOWN DIFFERENCE TO THE ORACLE (GATE-SL6, D-1335 Q1): the kernel ports pl-index.c at the TARGET (swipl-devel af9e2e7e), whose
# `set_candidate_indexes()` ends with `sort_indexes(cip, max)` (stable insertion sort by decreasing speedup; added by upstream's
# "FIXED: JIT indexing could use a poor index if a much better one exists"); the oracle here, swipl 10.1.20 (V10.1.20), has no such
# sort: its candidate indexes keep the order of `candidate_indexes()` and `existing_hash()` takes the first that applies. So a
# predicate with several static candidate indexes uses another index first, which changes (a) the determinism of 5 calls, (b)
# which indexes get realised and (c) 8 indexes more in the oracle's report (174 against 166): none of them changes an answer.
# MEASURED (2026-12-09, program seed 20261002): with `sort_indexes!` made a no-op, ALL of this test passes unchanged against 10.1.20
# (6373 lines, 174 indexes, 173 bit-identical speedups); with it, exactly the values below. They are pinned EXACT, so a different
# difference fails. When the oracle moves to a swipl-devel that sorts, delete the pins and the residual and compare plainly again.
# The bucket counts below 64 in the pins are the single-file run's; the kernel's depend on the atom numbers of the process
# (see `_xsame_idx`), so a pin compares them only above 64 (p19/5 argument 4, 512).
const _XKNOWN_DET = [
    "line 1105: ours `113 p14(1056,a2,f(a1),1,1056) det`  swipl `113 p14(1056,a2,f(a1),1,1056) nondet`",
    "line 4170: ours `274 p33(f(g(a3,u20),_),f(g(a0,u20),a0),u20,_) nondet`  swipl `274 p33(f(g(a3,u20),_),f(g(a0,u20),a0),u20,_) det`",
    "line 4191: ours `276 p34(g(u3,_),a3,a0) nondet`  swipl `276 p34(g(u3,_),a3,a0) det`",
    "line 4228: ours `284 p34(g(u7,_),a2,a0) nondet`  swipl `284 p34(g(u7,_),a2,a0) det`",
    "line 5764: ours `510 p57(u6,a1,f(g(a2,u6),a2),a0) nondet`  swipl `510 p57(u6,a1,f(g(a2,u6),a2),a0) det`"
]
# the indexes with no equal partner: ours (9, all with another `realised` flag than the oracle's) ...
const _XKNOWN_IDX_OURS = _XIdx[
    ("p14/5", [2], Int[], 2.5404944f0, false, true, 4),
    ("p14/5", [3], Int[], 1.0f0, true, false, 2),
    ("p19/5", [1, 5], Int[], 3.4874516f0, false, true, 8),
    ("p19/5", [1], Int[], 1.9354839f0, false, true, 4),
    ("p19/5", [2], Int[], 1.0f0, true, false, 2),
    ("p19/5", [4], Int[], 16.666666f0, false, true, 512),
    ("p34/3", [2], Int[], 2.840408f0, false, true, 8),
    ("p39/5", [4], Int[], 2.6138153f0, false, true, 8),
    ("p57/4", [3], Int[], 1.0f0, true, false, 2)
]
# ... and the oracle's: those nine with the oracle's flags, and the 8 it reports that the kernel does not
const _XKNOWN_IDX_SWIPL = _XIdx[
    ("p14/5", [2], Int[], 2.5404944f0, false, false, 4),
    ("p14/5", [3], Int[], 1.0f0, true, true, 2),
    ("p19/5", [1, 5], Int[], 3.4874513f0, false, false, 8),
    ("p19/5", [1], Int[], 1.9354839f0, false, false, 4),
    ("p19/5", [2], Int[], 1.0f0, true, true, 2),
    ("p19/5", [4], Int[], 16.666666f0, false, false, 512),
    ("p34/3", [2], Int[], 2.840408f0, false, false, 32),
    ("p39/5", [4], Int[], 2.6138153f0, false, false, 8),
    ("p57/4", [3], Int[], 1.0f0, true, true, 2),
    ("p1/4", [1], [4], 2.539266f0, false, true, 4),
    ("p19/5", [1], [2], 2.7970157f0, false, true, 4),
    ("p33/4", [1], [1, 1], 5.5916443f0, false, true, 32),
    ("p33/4", [1], [1], 1.0f0, true, true, 2),
    ("p33/4", [2], [1, 1], 300.0f0, false, true, 512),
    ("p34/3", [1], [1], 2.2163882f0, false, true, 4),
    ("p57/4", [1], [3], 1.0f0, true, true, 2),
    ("p57/4", [2], [3, 1], 12.0f0, false, true, 64)
]

@testset "clause index vs swipl" begin
    program = vcat(_xprogram(_XSEED, 60), _xhvoid(), _xnil(), _xlit(), _xclause())
    ours = _xrun(program)
    oracle = _xrun(program; unindexed=true)
    vmrun = _xrun(program; vm=true)

    @testset "the VM answers every call as the index path does, determinism included (V4a)" begin
        d = _xline_diff(vmrun.lines, ours.lines)
        isempty(d) || foreach(x -> println(stderr, "  vm: ", x), d[1:min(end, 8)])
        @test isempty(d)
        @test vmrun.idx == ours.idx && vmrun.pidx == ours.pidx  # the same indexes, decided by S_VIRGIN
        @test count(l -> endswith(l, " det"), vmrun.lines) > 300      # PL_S_LAST is exercised
        @test count(l -> endswith(l, " nondet"), vmrun.lines) > 300
    end

    @testset "the contract: indexing never changes answers" begin
        @test _xstrip_det(ours.lines) == _xstrip_det(oracle.lines)
        @test count(l -> !endswith(l, " end"), ours.lines) > 500       # the data exercises it
        # the program builds hash, multi-argument and deep indexes, realised and virtual
        @test any(i -> length(i[2]) > 1, ours.idx)
        @test any(i -> !isempty(i[3]), ours.idx)
        @test any(i -> i[5], ours.idx) && any(i -> !i[6], ours.idx)
        # and retract, retractall and clause GC run between the calls (measured: 57 retracts, 49
        # of them removing a clause; 16 retractalls; 23 collections)
        ret = filter(l -> occursin(" retract ", l), ours.lines)
        @test count(l -> !endswith(l, " none"), ret) >= 30
        @test count(l -> endswith(l, " retractall"), ours.lines) >= 8
        @test count(l -> endswith(l, " gc"), ours.lines) >= 10
        # clause/2 on bound arguments answers (`_xclause`: 6 answers; k9's and b5's clause retracted)
        @test count(l -> occursin(" clause ", l), ours.lines) == 6
        @test count(l -> occursin(r" retract c[kd]_d\(", l), ours.lines) == 2
        @info "index differential mutations: $(count(l -> !endswith(l, " none"), ret)) of $(length(ret)) retracts removed a clause; $(count(l -> endswith(l, " retractall"), ours.lines)) retractalls; $(count(l -> endswith(l, " gc"), ours.lines)) collections"
    end

    @testset "an argument right after a run of voids is indexed (swipl-devel#1537)" begin
        hv(pa) = [i[2:4] for i in ours.idx if i[1] == pa]
        @test hv("hv_p/3") == [([3], Int[], 100.0f0)]  # p(_,_,a50): indexed
        @test hv("hv_q/3") == [([3], Int[], 100.0f0)]
        @test hv("hv_p4/4") == [([4], Int[], 100.0f0)]
        @test sort(hv("hv_q4/4")) ==                   # q4(_,_,a50,b50) first, then q4(_,_,_,b50):
            [([3], Int[], 100.0f0), ([4], Int[], 100.0f0)]
        # the fix only narrows: p(_,_,a50) is now deterministic, with the same single answer
        k = findfirst(==("hv_p/3"), ours.goalpred)
        @test [l for l in ours.lines if startswith(l, "$k ")] ==
            ["$k hv_p(_,_,a50) det", "$k end"]
        @test "hv_p/3" in ours.affected && "hv_q4/4" in ours.affected
        @test !("hv_q/3" in ours.affected)            # q(_,x,a): one void, no H_VOID_N
    end

    if _XSWIPL !== nothing
        @testset "identical to swipl" begin
            theirs = _xswipl(program)
            # every call: the same answers, in order
            d = _xline_diff(_xstrip_det(ours.lines), _xstrip_det(theirs.lines))
            isempty(d) || foreach(x -> println(stderr, "  answers: ", x), d)
            @test isempty(d)
            # every call: the same determinism too, but for the 5 calls the target's sort_indexes changes (_XKNOWN_DET)
            d = _xline_diff(ours.lines, theirs.lines)
            d == _XKNOWN_DET ||
                foreach(x -> println(stderr, "  determinism: ", x), d[1:min(end, 8)])
            @test d == _XKNOWN_DET
            # and through the VM: PL_S_LAST where swipl's call is deterministic (V4a)
            dv = _xline_diff(vmrun.lines, theirs.lines)
            dv == _XKNOWN_DET ||
                foreach(x -> println(stderr, "  vm determinism: ", x), dv[1:min(end, 8)])
            @test dv == _XKNOWN_DET
            # the indexes: all equal but the pinned residual (_XKNOWN_IDX_*)
            only_ours, only_swipl = _xidx_residual(ours.idx, theirs.idx)
            _xsame_idxs(only_ours, _xorder(_XKNOWN_IDX_OURS)) || foreach(
                x -> println(stderr, "  indexed, only ours: ", x),
                only_ours[1:min(end, 12)]
            )
            _xsame_idxs(only_swipl, _xorder(_XKNOWN_IDX_SWIPL)) || foreach(
                x -> println(stderr, "  indexed, only swipl: ", x),
                only_swipl[1:min(end, 20)]
            )
            @test _xsame_idxs(only_ours, _xorder(_XKNOWN_IDX_OURS))
            @test _xsame_idxs(only_swipl, _xorder(_XKNOWN_IDX_SWIPL))
            @test length(ours.idx) + length(_XKNOWN_IDX_SWIPL) - length(_XKNOWN_IDX_OURS) ==
                length(theirs.idx)
            @test ours.pidx == theirs.pidx
            # non-vacuity: many calls and indexes, the speedups bit-identical almost everywhere
            @test count(l -> !endswith(l, " end"), ours.lines) > 1500
            matched_ours = filter(i -> !_xin_idxs(i, _XKNOWN_IDX_OURS), _xorder(ours.idx))
            matched_swipl = filter(
                i -> !_xin_idxs(i, _XKNOWN_IDX_SWIPL), _xorder(theirs.idx)
            )
            pairs = collect(zip(matched_ours, matched_swipl))
            exact = count(((o, t),) -> o[4] == t[4], pairs)
            @test length(matched_ours) == length(matched_swipl)
            @test length(pairs) == length(matched_swipl) > 80
            @test exact >= 0.9 * length(pairs)
            # the predicates with an argument after a run of voids are among them, indexed in
            # swipl too (upstream defect, fixed in 0728e8c)
            @test any(i -> i[1] == "hv_p/3", theirs.idx) &&
                any(i -> i[1] == "hv_q4/4", theirs.idx)
            @test length(ours.affected) >= 4
            # control: with no index at all the answers are the same, the determinism is not
            @test !isempty(_xline_diff(oracle.lines, theirs.lines))
            @info "clause index: $(length(theirs.lines)) answer lines, the determinism of every call and $(length(pairs)) indexes ($exact bit-identical speedups) of $(length(program)) predicates identical — $(length(ours.affected)) of them with an argument after a run of voids — vs $(strip(read(`swipl --version`, String)))"
        end
    elseif _XSWIPL_REQUIRED
        error(
            "LOGICKERNEL_REQUIRE_SWIPL=1 but `swipl` is not on PATH — the index differential would be skipped"
        )
    else
        @info "INDEX vs swipl NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI's analysis job."
        @testset "swipl comparison skipped only where it is not required" begin
            @test !_XSWIPL_REQUIRED
        end
    end
end
