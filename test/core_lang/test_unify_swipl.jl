# ORIGINAL: a LIVE differential of the kernel's unification (`PL_unify` on the cells since L1f f3; the term-level pl_unify! before) against swipl's =/2 under all three occurs_check modes; upstream has no such test.
# test/core_lang/test_unify_swipl.jl — `=/2` against a LIVE swipl, on random pairs, in every mode.
#
# For every pair `A = B` and every `occurs_check` mode (false, true, error) swipl and the kernel
# must give the same OUTCOME: `fail`, `error` (an occurs-check error), `cyclic` (it unified into a
# rational tree — legal when the flag is false), or `ok(A, vs(V1,…,V6))`: the unified left-hand
# term AND the resolved value of every variable of the pair, printed together as `write_canonical/1`
# prints them (repeated variables `A, B, …` by first occurrence, singletons `_`). So the differential
# checks success, failure and errors, and the BINDINGS, up to renaming: what each variable became,
# and which variables became each other.
#
# The pairs are built to be HARD, from one small pool of variables shared by both sides: an
# instance of the first term (its variables bound to small terms, which may contain those variables
# — the source of cycles), a generalisation (subterms replaced by variables), an instance with one
# atomic value changed to a near twin (`1`/`1.0`, `0.0`/`-0.0`, atom `s`/string `"s"`, `a`/`b`, two
# big integers — and `big(1)`/`1`, which are identical and must still unify), CHAINS of variables
# bound to variables, DEEP terms (30–120 levels), a variable bound to a term around itself, and
# independent terms. The atomic values include NaN and big integers.
#
# swipl present ⇒ the differential runs. Absent: an ERROR when LOGICKERNEL_REQUIRE_SWIPL=1 (set by
# tools/run_tests.sh and CI's analysis job), otherwise a LOUD note plus an assertion that it was not
# required — never a silent pass.
using Test, LogicKernel, Random
using LogicKernel:
    PL_local_data, PL_global_data,
    PL_unify,
    PL_clear_exception,
    OCCURS_CHECK_FALSE,
    OCCURS_CHECK_TRUE,
    OCCURS_CHECK_ERROR

# TERM TYPES PER CHUNK: ALL — the term layer: src/pl-prims.jl, src/pl-termwalk.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ZT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _ZPOOL = 4                                            # variables V1…V4 shared by both sides
const _ZALL = 6                                             # V5, V6: fresh in some pairs
const _ZBIG = big(2)^70                                     # an integer past Int64
# What the comparison signatures must have met among the rational trees (V5a), about half of a
# measured run (2026-10-05; the testsets' @info lines): the pairs' pool — 9 identical, 3566 variant
# but not identical, 10 ordered; the ground rational trees — 39 identical, 2309 `<`, 2152 `>`.
const _ZCMP_EQ_MIN = 5
const _ZCMP_VAR_MIN = 1500
const _ZCMP_ORD_MIN = 5
const _ZRT_EQ_MIN = 20
const _ZRT_ORD_MIN = 1000
_zs(x::Symbol) = lk_sym(_ZT, x)
_zc(f::Symbol, xs::_ZT...) = mk_expr(_ZT, _ZT[_zs(f), xs...])
_zv(k::Int) = mk_var(_ZT, UInt64(k))
# The kernel side runs on the CELLS (L1f f3): the terms of a case are put into term references with
# ONE variable map, so a variable shared between them is one cell; term `i` of a put from `t` is at
# location `_zloc(t, i)`, and every case runs in a foreign frame, discarded after (its bindings undone).
"Each of `vs` put into a term reference of its own, ONE variable map; the first reference."
function _zput(ld, vs::_ZT...)::Int
    t = LogicKernel.PL_new_term_refs(ld, length(vs))
    pvm = LogicKernel.PutVarMap()
    for (i, v) in enumerate(vs)
        LogicKernel.putSlotValue!(ld, t + i, v, pvm)
    end
    return t
end
_zloc(t::Int, i::Int) = -(t + i)
_zctx() = LogicKernel.foreign_context{_ZT}(LogicKernel.FRG_FIRST_CALL, UInt(0), nothing)

"A random atomic term: atoms, small and big integers, floats with NaN and the signed zeros, a string."
function _zatom(rng)::_ZT
    k = rand(rng, 1:7)
    k == 1 && return _zs(rand(rng, (:a, :b, :s)))
    k == 6 && return rand(rng, (mk_nil(_ZT), _zs(Symbol("[]"))))   # SWI-7's [] vs the atom '[]'
    k == 2 && return lk_gnd(_ZT, rand(rng, (0, 1)))
    k == 3 && return lk_gnd(_ZT, rand(rng, (big(1), _ZBIG)))
    k == 4 && return lk_gnd(_ZT, rand(rng, (0.0, -0.0, 1.0)))
    k == 5 && return lk_gnd(_ZT, NaN)
    return lk_gnd(_ZT, "s")
end

"A random term of depth ≤ `d` over variables `vars`."
function _zrand(rng, d::Int, vars)::_ZT
    r = rand(rng, 1:10)
    if d == 0 || r <= 4
        return rand(rng, 1:3) == 1 ? _zatom(rng) : _zv(rand(rng, vars))
    end
    f, n = rand(rng, ((:f, 1), (:f, 2), (:g, 2)))
    return mk_expr(_ZT, _ZT[_zs(f); [_zrand(rng, d - 1, vars) for _ in 1:n]])
end

"`t` with each variable `k` in `m` replaced by `m[k]`."
function _zsubst(t::_ZT, m::Dict{UInt64, _ZT})::_ZT
    kind(t) === VAR && return get(m, var_key(t), t)
    kind(t) === EXPR || return t
    return mk_expr(_ZT, _ZT[_zsubst(child(t, i), m) for i in 1:nchildren(t)])
end

"`t` with each subterm replaced, with probability `p`, by a variable of `vars`."
function _zgeneralise(rng, t::_ZT, p::Float64, vars)::_ZT
    rand(rng) < p && return _zv(rand(rng, vars))
    kind(t) === EXPR || return t
    return mk_expr(
        _ZT,
        _ZT[child(t, 1); [_zgeneralise(rng, child(t, i), p, vars) for i in 2:nchildren(t)]]
    )
end

"The near twin of atomic `t` — another kind or representation of a like value — or `nothing`."
function _ztwin(t::_ZT)::Union{Nothing, _ZT}
    if kind(t) === SYM
        is_nil(t) && return _zs(Symbol("[]"))             # [] vs the atom '[]': they never unify
        n = lk_name(t)
        n === Symbol("[]") && return mk_nil(_ZT)
        n === :s && return lk_gnd(_ZT, "s")               # atom s vs string "s"
        n in (:a, :b) && return _zs(n === :a ? :b : :a)
        return nothing
    end
    v = lk_value(t)
    w = if v isa String
        return _zs(:s)
    elseif v isa Int64
        rand((Float64(v), big(v)))                      # 1 vs 1.0 (apart), 1 vs big(1) (identical)
    elseif v isa BigInt
        v == 1 ? 1 : v + 1
    elseif v === 0.0
        -0.0
    elseif v === -0.0
        0.0
    elseif v === 1.0
        1
    else
        nothing
    end
    return w === nothing ? nothing : lk_gnd(_ZT, w)
end

"`t` with its first atomic value that has a near twin replaced by the twin; `done` if it did."
function _zperturb(t::_ZT, done::Base.RefValue{Bool})::_ZT
    done[] && return t
    if kind(t) === SYM || kind(t) === GND
        w = _ztwin(t)
        w === nothing && return t
        done[] = true
        return w
    end
    kind(t) === EXPR || return t
    return mk_expr(_ZT, _ZT[_zperturb(child(t, i), done) for i in 1:nchildren(t)])
end

"`(pairs, kinds)`: `n` random pairs and how each was built."
function _zpairs(rng, n::Int)
    pairs = Tuple{_ZT, _ZT}[]
    kinds = Symbol[]
    pool = 1:_ZPOOL
    for _ in 1:n
        a = _zrand(rng, 3, pool)
        how = rand(
            rng,
            (
                :instance, :instance, :generalise, :perturbed, :chain, :deep, :self,
                :independent
            )
        )
        if how === :chain                           # f(X1,…,Xn) = f(X2,…,Xn,last): Xi = Xi+1 = …
            n = rand(rng, 3:5)
            xs = [_zv(rand(rng, 1:_ZALL)) for _ in 1:n]
            last = rand(rng, Bool) ? _zatom(rng) : _zv(rand(rng, 1:_ZALL))
            push!(
                pairs,
                (
                    mk_expr(_ZT, _ZT[_zs(:f); xs]),
                    mk_expr(_ZT, _ZT[_zs(:f); xs[2:end]; last])
                )
            )
            push!(kinds, how)
            continue
        elseif how === :deep                        # s^D(X) = s^D'(Y): deep, equal or off by one
            d = rand(rng, 30:120)
            d2 = d + rand(rng, (0, 0, 1, -1))
            l = foldl((t, _) -> _zc(:s, t), 1:d; init=_zv(rand(rng, pool)))
            r = foldl(
                (t, _) -> _zc(:s, t),
                1:d2;
                init=rand(rng, Bool) ? _zatom(rng) : _zv(rand(rng, 1:_ZALL))
            )
            push!(pairs, (l, r))
            push!(kinds, how)
            continue
        end
        b = if how === :instance || how === :perturbed
            m = Dict{UInt64, _ZT}(
                UInt64(k) => _zrand(rng, 1, pool) for k in pool if rand(rng) < 0.6
            )
            inst = _zsubst(a, m)
            how === :perturbed ? _zperturb(inst, Ref(false)) : inst
        elseif how === :generalise
            _zgeneralise(rng, a, 0.3, 1:_ZALL)
        elseif how === :self                        # V = f(…V…): a cycle unless checked
            k = rand(rng, pool)
            push!(pairs, (_zv(k), _zc(:f, _zrand(rng, 1, pool), _zv(k))))
            push!(kinds, how)
            continue
        else
            _zrand(rng, 3, 1:_ZALL)
        end
        push!(pairs, (a, b))
        push!(kinds, how)
    end
    return pairs, kinds
end

"Prolog source of `t`; variable `k` is `V<k>`."
function _zsrc(t::_ZT)::String
    k = kind(t)
    k === VAR && return "V$(var_key(t))"
    k === SYM && return lk_atom_text(t)                 # `[]` bare, the text atom '[]' quoted
    if k === GND
        v = lk_value(t)
        v isa String && return "\"$v\""
        v isa Float64 && isnan(v) && return "1.5NaN"        # SWI's quiet NaN (Julia's `NaN`)
        return string(v)
    end
    return _zsrc(child(t, 1)) * "(" *
           join((_zsrc(child(t, i)) for i in 2:nchildren(t)), ",") *
           ")"
end

"`write_canonical/1` of `t`: repeated variables `A, B, …` by first occurrence, singletons `_`."
function _zcanonical(t::_ZT)::String
    counts = Dict{UInt64, Int}()
    order = UInt64[]
    function count!(u)
        if kind(u) === VAR
            c = get(counts, var_key(u), 0)
            c == 0 && push!(order, var_key(u))
            counts[var_key(u)] = c + 1
        elseif kind(u) === EXPR
            foreach(i -> count!(child(u, i)), 1:nchildren(u))
        end
    end
    count!(t)
    names = Dict{UInt64, String}()
    for k in order
        counts[k] > 1 && (names[k] = string('A' + length(names)))
    end
    function wc(u)::String
        kind(u) === VAR && return get(names, var_key(u), "_")
        kind(u) === EXPR || return _zsrc(u)
        return wc(child(u, 1)) * "(" *
               join((wc(child(u, i)) for i in 2:nchildren(u)), ",") * ")"
    end
    return wc(t)
end

const _ZMODES = ((OCCURS_CHECK_FALSE, "false"), (OCCURS_CHECK_TRUE, "true"),
    (OCCURS_CHECK_ERROR, "error"))

"""
The comparison signature of the pool after a unification, under its bindings (V5a: the standard
order and `=@=` UNDER BINDINGS, rational trees included): for each pair `Vi`, `Vj` (i < j) three
characters — `==` (`e`/`n`), `=@=` (`v`/`n`), and `compare/3`'s order when both are ground, else
`?` (swipl orders variables by address). `Vi` is term `i` of the put from `v0`.
"""
function _zcmpsig(ld, v0::Int)::String
    io = IOBuffer()
    for i in 1:_ZALL, j in (i + 1):_ZALL
        x, y = _zloc(v0, i), _zloc(v0, j)
        print(io, LogicKernel.compareStandard_cells(ld, x, y, true) == 0 ? 'e' : 'n')
        print(io, LogicKernel.is_variant_ptr_cells(ld, x, y) ? 'v' : 'n')
        if LogicKernel.ground_cells(ld, x) == 0 && LogicKernel.ground_cells(ld, y) == 0
            print(
                io, ("<", "=", ">")[LogicKernel.compareStandard_cells(ld, x, y, false) + 2]
            )
        else
            print(io, '?')
        end
    end
    return "cmp(" * String(take!(io)) * ")"
end

"""
The kernel's outcome of `a = b` in `mode`: `fail`, `error`, `cyclic` or `ok(A, vs(…))` — the last
two followed by the pool's comparison signature (`_zcmpsig`); undone after. `cyclic` when the
left-hand term or a variable of the pool is a rational tree (no export can hold one).
"""
function _zkernel(ld, a::_ZT, b::_ZT, mode)::String
    ld.prolog_flag_occurs_check = mode
    fid = LogicKernel.PL_open_foreign_frame(ld)
    try
        t = _zput(ld, a, b, (_zv(k) for k in 1:_ZALL)...)    # a, b, V1…V6
        # `_zput` lays cells without asking for room, and failed_unify_with_occurs_check (pl-prims.c) builds its error with the
        # stacks blocked (`blockGC(0)`), so in C too the room must be there before
        @assert LogicKernel.ensureGlobalSpace(ld, 4096)
        if !PL_unify(ld, t, t + 1)
            ld.exception_term == 0 && return "fail"
            PL_clear_exception(ld)                  # PL_error never overrules a pending one
            return "error"
        end
        sig = _zcmpsig(ld, t + 2)
        all(i -> LogicKernel.is_acyclic_cells(ld, _zloc(t, i)), (1, (3:(_ZALL + 2))...)) ||
            return "cyclic " * sig
        ans = lk_answers(ld, t, ((t + 2):(t + _ZALL + 1))...)  # ONE export: shared stays shared
        vs = mk_expr(_ZT, _ZT[_zs(:vs); ans[2:end]])
        return _zcanonical(_zc(:ok, ans[1], vs)) * " " * sig
    finally
        LogicKernel.PL_discard_foreign_frame(ld, fid)
    end
end

"""
swipl's outcome of `A = B` for each pair, in each mode: a Dict `(i, mode) => outcome`. ONE swipl
process per mode. (Until upstream's fix ac807ba a process could end by a signal on this workload —
an occurs-check error raised with a full global stack, docs/upstream_reports.md #3 — and swipl ran
in chunks that were re-run pair by pair. A process that ends so is an ERROR now.)
"""
function _zswipl(pairs)
    res = Dict{Tuple{Int, String}, String}()
    for (_, mode) in _ZMODES
        _zswipl_run!(res, pairs, collect(eachindex(pairs)), mode)
    end
    length(res) == 3 * length(pairs) ||
        error("swipl answered $(length(res)) of $(3 * length(pairs)) pair×mode cases")
    return res
end

"swipl's outcome of `A = B` for the pairs `idx` with the `occurs_check` flag `mode`, into `res`."
function _zswipl_run!(
    res::Dict{Tuple{Int, String}, String}, pairs, idx::Vector{Int}, mode::String
)::Nothing
    prog = IOBuffer()
    println(prog, ":- style_check(-singleton).")
    println(prog, ":- set_prolog_flag(double_quotes, string).")
    vs = "vs(" * join(("V$k" for k in 1:_ZALL), ",") * ")"
    for i in idx
        a, b = pairs[i]
        println(prog, "p($i, $(_zsrc(a)), $(_zsrc(b)), $vs).")
    end
    # allow-docstring-interp: the string below is swipl program text, not a docstring; its `$mode` interpolates on purpose
    print(
        prog,
        """
        pc(X, Y, C) :-
            ( X == Y -> E = e ; E = n ), ( X =@= Y -> V = v ; V = n ),
            ( ground(X), ground(Y) -> compare(O, X, Y) ; O = '?' ),
            atomic_list_concat([E, V, O], C).
        cmpsig(Vs, S) :-
            Vs =.. [_|L],
            findall(C, ( nth1(I, L, X), nth1(J, L, Y), I < J, pc(X, Y, C) ), Cs),
            atomic_list_concat(Cs, S0), atomic_list_concat(['cmp(', S0, ')'], S).
        run(Mode) :-
            forall(p(I, A, B, Vs),
                   ( set_prolog_flag(occurs_check, Mode),
                     catch(( A = B -> cmpsig(Vs, S),
                                      ( cyclic_term(A) -> R = cyclic ; R = ok(A, Vs) ) ; R = fail ),
                           error(occurs_check(_, _), _), R = error),
                     set_prolog_flag(occurs_check, false),
                     format("~d ~w ", [I, Mode]), write_canonical(R),
                     ( R == fail -> true ; R == error -> true ; format(" ~w", [S]) ), nl )).
        :- initialization((run($mode), halt)).
        """
    )
    out = IOBuffer()
    proc = mktempdir() do d
        f = joinpath(d, "unify.pl")
        write(f, String(take!(prog)))
        run(pipeline(ignorestatus(`swipl -q $f`); stdout=out, stderr=devnull))
    end
    proc.termsignal != 0 &&
        error("swipl ended by signal $(proc.termsignal) in mode $mode (see `_zswipl`)")
    success(proc) || error("swipl failed (exit $(proc.exitcode)) on pairs $(first(idx))…")
    n = 0
    for l in eachline(IOBuffer(take!(out)))
        i, m, r = split(l, ' '; limit=3)
        res[(parse(Int, i), String(m))] = String(r)
        n += 1
    end
    n == length(idx) || error("swipl answered $n of $(length(idx)) in mode $mode")
    return nothing
end

# ── GROUND RATIONAL TREES (V5a): `==`, `=@=` and `compare/3` under bindings, where the order of
# cyclic terms needs upstream's `compare_descend` ────────────────────────────────────────────────
# Each case binds V1, V2, V3, in turn, to a random COMPOUND over those three variables and a few
# atoms — so every variable ends up ground, most of them cyclic — and compares the three pairs.

"A random compound of depth ≤ `d` over V1…V`nv` and a few atoms (every leaf position may be a variable)."
function _zrt(rng, d::Int, nv::Int=3)::_ZT
    f = rand(rng, ((:f, 1), (:f, 2), (:g, 2), (:h, 3)))
    kids = _ZT[]
    for _ in 1:f[2]
        r = rand(rng)
        push!(
            kids,
            if d > 1 && r < 0.35
                _zrt(rng, d - 1, nv)
            elseif r < 0.75
                _zv(rand(rng, 1:nv))
            else
                rand(rng, (_zs(:a), _zs(:b), lk_gnd(_ZT, 1)))
            end
        )
    end
    return _zc(f[1], kids...)
end

"The kernel's signatures for the cases: the three pairs of V1…V3 after binding them, undone after."
function _zrt_kernel(ld, cases)::Vector{String}
    out = String[]
    for c in cases
        fid = LogicKernel.PL_open_foreign_frame(ld)
        t = _zput(ld, _zv(1), _zv(2), _zv(3), c[1], c[2], c[3])
        for k in 1:3
            PL_unify(ld, t + k - 1, t + k + 2) || error("_zrt_kernel: V$k = … failed")
        end
        io = IOBuffer()
        for (i, j) in ((1, 2), (1, 3), (2, 3))
            x, y = _zloc(t, i), _zloc(t, j)
            print(io, LogicKernel.compareStandard_cells(ld, x, y, true) == 0 ? 'e' : 'n')
            print(io, LogicKernel.is_variant_ptr_cells(ld, x, y) ? 'v' : 'n')
            print(
                io, ("<", "=", ">")[LogicKernel.compareStandard_cells(ld, x, y, false) + 2]
            )
        end
        push!(out, String(take!(io)))
        LogicKernel.PL_discard_foreign_frame(ld, fid)
    end
    return out
end

"swipl's signatures for the cases (the same three pairs, `occurs_check=false`)."
function _zrt_swipl(cases)::Vector{String}
    prog = IOBuffer()
    println(prog, ":- style_check(-singleton).")
    for (i, c) in enumerate(cases)
        println(prog, "r($i, V1, V2, V3, $(_zsrc(c[1])), $(_zsrc(c[2])), $(_zsrc(c[3]))).")
    end
    print(
        prog,
        """
        pc(X, Y, C) :-
            ( X == Y -> E = e ; E = n ), ( X =@= Y -> V = v ; V = n ), compare(O, X, Y),
            atomic_list_concat([E, V, O], C).
        run :-
            forall(r(I, V1, V2, V3, T1, T2, T3),
                   ( V1 = T1, V2 = T2, V3 = T3,
                     pc(V1, V2, A), pc(V1, V3, B), pc(V2, V3, C),
                     format("~d ~w~w~w~n", [I, A, B, C]) )).
        :- initialization((run, halt)).
        """
    )
    text = mktempdir() do d
        f = joinpath(d, "rt.pl")
        write(f, String(take!(prog)))
        read(`swipl -q $f`, String)
    end
    res = fill("", length(cases))
    for l in eachline(IOBuffer(text))
        i, sig = split(l, ' '; limit=2)
        res[parse(Int, i)] = sig
    end
    any(isempty, res) &&
        error("swipl answered $(count(!isempty, res)) of $(length(cases)) cases")
    return res
end

"""
Families V1…Vn (n in 2:4) bound to random compounds over themselves, and a pair `(i, j)` in each
where the FAST walk's order is wrong: it followed a cyclic link and the sound descent decides the
other way (`compare_std` must then take `compare_descend`'s answer, as swipl does). Rare — about one
family in 1300 — so they are searched for: `want` of them, from at most `cap` families.
"""
function _zdescend_cases(rng, want::Int, cap::Int)
    ld = PL_local_data{_ZT}(PL_global_data{_ZT}())
    cases = Tuple{Vector{_ZT}, Int, Int}[]
    tries = 0
    while length(cases) < want && tries < cap
        tries += 1
        nv = rand(rng, 2:4)
        ts = [_zrt(rng, 3, nv) for _ in 1:nv]
        fid = LogicKernel.PL_open_foreign_frame(ld)
        t = _zput(ld, (_zv(k) for k in 1:nv)..., ts...)
        for k in 1:nv
            PL_unify(ld, t + k - 1, t + nv + k - 1)
        end
        for i in 1:nv, j in (i + 1):nv
            rc, linked = LogicKernel.compare_fast_cells(
                ld, _zloc(t, i), _zloc(t, j), LogicKernel.CMP_MODE_ORDER
            )
            (linked && rc != 0) || continue
            rc2, _, _ = LogicKernel.compare_descend_cells(
                ld, _zloc(t, i), _zloc(t, j), LogicKernel.CMP_MODE_ORDER
            )
            if rc2 != LogicKernel.CMP_INCOMPARABLE && rc2 != rc
                push!(cases, (ts, i, j))
                break
            end
        end
        LogicKernel.PL_discard_foreign_frame(ld, fid)
    end
    return cases, tries
end

"The kernel's `compare/3` order (`<`, `=`, `>`) of each case's pair, through `compareStandard_cells`."
function _zdescend_kernel(cases)::Vector{Char}
    ld = PL_local_data{_ZT}(PL_global_data{_ZT}())
    out = Char[]
    for (ts, i, j) in cases
        fid = LogicKernel.PL_open_foreign_frame(ld)
        nv = length(ts)
        t = _zput(ld, (_zv(k) for k in 1:nv)..., ts...)
        for k in 1:nv
            PL_unify(ld, t + k - 1, t + nv + k - 1)
        end
        push!(
            out,
            "<=>"[LogicKernel.compareStandard_cells(ld, _zloc(t, i), _zloc(t, j), false) + 2]
        )
        LogicKernel.PL_discard_foreign_frame(ld, fid)
    end
    return out
end

"swipl's `compare/3` order of each case's pair."
function _zdescend_swipl(cases)::Vector{Char}
    prog = IOBuffer()
    println(prog, ":- style_check(-singleton).")
    for (n, (ts, i, j)) in enumerate(cases)
        eqs = join(("V$k = $(_zsrc(t))" for (k, t) in enumerate(ts)), ", ")
        println(prog, "d($n) :- $eqs, compare(O, V$i, V$j), format(\"~d ~w~n\", [$n, O]).")
    end
    println(
        prog, ":- initialization((forall(between(1, $(length(cases)), N), d(N)), halt))."
    )
    text = mktempdir() do d
        f = joinpath(d, "descend.pl")
        write(f, String(take!(prog)))
        read(`swipl -q $f`, String)
    end
    res = fill(' ', length(cases))
    for l in eachline(IOBuffer(text))
        n, o = split(l, ' ')
        res[parse(Int, n)] = o[1]
    end
    any(==(' '), res) &&
        error("swipl answered $(count(!=(' '), res)) of $(length(cases)) cases")
    return res
end

const _ZSWIPL = (get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl"))
const _ZSWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"

if _ZSWIPL !== nothing
    @testset "=/2 == live swipl =/2 in every occurs_check mode" begin
        pairs, kinds = _zpairs(Xoshiro(20261003), 2000)
        theirs = _zswipl(pairs)
        ld = PL_local_data{_ZT}(PL_global_data{_ZT}())
        bad = String[]
        tally = Dict{Tuple{String, String}, Int}()
        cmpt = Dict(:cyclic_eq => 0, :cyclic_variant_not_eq => 0, :cyclic_ordered => 0)
        for (i, (a, b)) in enumerate(pairs), (mode, name) in _ZMODES
            ours = _zkernel(ld, a, b, mode)
            sw = theirs[(i, name)]
            head = first(split(ours, ' '))
            key = (
                name, head == "fail" || head == "error" || head == "cyclic" ? head : "ok"
            )
            tally[key] = get(tally, key, 0) + 1
            m = match(r"cmp\(([^)]*)\)$", ours)
            if m !== nothing && head == "cyclic"
                sig = m[1]
                for k in 1:3:length(sig)
                    sig[k] == 'e' && (cmpt[:cyclic_eq] += 1)
                    sig[k] == 'n' && sig[k + 1] == 'v' &&
                        (cmpt[:cyclic_variant_not_eq] += 1)
                    sig[k + 2] in "<>" && (cmpt[:cyclic_ordered] += 1)
                end
            end
            ours == sw ||
                push!(bad, "[$name] $(_zsrc(a)) = $(_zsrc(b)): swipl $sw, kernel $ours")
        end
        foreach(b -> println(stderr, "  DIVERGES: ", b), first(bad, 20))
        @test isempty(bad)
        # every attempt undone; the error mode's balls stay frozen below the bar (no query closes here:
        # L1e e5a, upstream until GC) — anything else bound would be a leak (audit D-0036)
        @test isempty(ld.trail) && lk_no_bindings_unfrozen(ld)
        # the data exercised every outcome the modes can give
        @test get(tally, ("false", "ok"), 0) >= 300 &&
            get(tally, ("false", "fail"), 0) >= 150
        @test get(tally, ("false", "cyclic"), 0) >= 100     # rational trees, made and kept
        @test get(tally, ("true", "cyclic"), 0) == 0        # the occurs check prevents them
        @test get(tally, ("error", "error"), 0) >= 100
        # the comparisons UNDER BINDINGS met rational trees: equal, variant but not equal, ordered
        @test cmpt[:cyclic_eq] >= _ZCMP_EQ_MIN &&
            cmpt[:cyclic_variant_not_eq] >= _ZCMP_VAR_MIN &&
            cmpt[:cyclic_ordered] >= _ZCMP_ORD_MIN
        for k in (:perturbed, :chain, :deep, :generalise, :self)
            @test count(==(k), kinds) >= 150
        end
        src = [_zsrc(a) * " = " * _zsrc(b) for (a, b) in pairs]
        @test count(s -> occursin("1.5NaN", s), src) >= 100           # NaN
        @test count(s -> occursin(string(_ZBIG), s), src) >= 100      # big integers
        @test count(s -> occursin("\"s\"", s) && occursin(r"\bs\b(?!\")", s), src) >= 20   # s and "s"
        @test count(s -> occursin("-0.0", s), src) >= 50
        @info "=/2 agrees with $(strip(read(`swipl --version`, String))) on $(length(pairs)) pairs × 3 modes: $(sort(collect(tally))); comparisons on rational trees: $(cmpt)"
    end
    @testset "ground rational trees: ==, =@= and compare/3 under bindings == live swipl" begin
        rng = Xoshiro(20261005)
        cases = [(_zrt(rng, 3), _zrt(rng, 3), _zrt(rng, 3)) for _ in 1:1500]
        ld = PL_local_data{_ZT}(PL_global_data{_ZT}())
        ours = _zrt_kernel(ld, cases)
        theirs = _zrt_swipl(cases)
        bad = [
            "V1 = $(_zsrc(c[1])), V2 = $(_zsrc(c[2])), V3 = $(_zsrc(c[3])): swipl $t, kernel $o"
            for (c, o, t) in zip(cases, ours, theirs) if o != t
        ]
        foreach(b -> println(stderr, "  DIVERGES: ", b), first(bad, 20))
        @test isempty(bad)
        @test isempty(ld.trail) && lk_no_bindings(ld)
        # the data reached each answer: identical, and both orders (ground: `=@=` is `==`)
        sigs = join(ours)
        n_eq = count(k -> sigs[k] == 'e', 1:3:length(sigs))
        n_lt = count(==('<'), sigs)
        n_gt = count(==('>'), sigs)
        @info "ground rational trees: $(length(cases)) cases; == $n_eq, < $n_lt, > $n_gt"
        @test n_eq >= _ZRT_EQ_MIN && n_lt >= _ZRT_ORD_MIN && n_gt >= _ZRT_ORD_MIN
    end
    @testset "compare/3 where the fast walk's order is wrong: compare_descend's == live swipl" begin
        cases, tries = _zdescend_cases(Xoshiro(20261006), 25, 100_000)
        @info "compare_descend cases: $(length(cases)) found in $tries families"
        @test length(cases) == 25                   # the data reaches the descent, 25 times
        ours = _zdescend_kernel(cases)
        theirs = _zdescend_swipl(cases)
        for (c, o, t) in zip(cases, ours, theirs)
            o == t || println(
                stderr, "  DIVERGES: ",
                join(("V$k = $(_zsrc(x))" for (k, x) in enumerate(c[1])), ", "),
                ", compare(O, V$(c[2]), V$(c[3])): swipl $t, kernel $o"
            )
        end
        @test ours == theirs
    end
elseif _ZSWIPL_REQUIRED
    error(
        "LOGICKERNEL_REQUIRE_SWIPL=1 but `swipl` is not on PATH — the =/2 differential would be skipped"
    )
else
    @info "=/2 DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI's analysis job."
    @testset "=/2 differential skipped only where it is not required" begin
        @test !_ZSWIPL_REQUIRED
    end
end

# S10 (the divergence audit; user, 2026-10-06): the occurs-check error is RAISED where the unifier
# meets it, as upstream's `failed_unify_with_occurs_check`: `false`, the error pending. `\=` and
# `?=` (on the cells since L1f f3; the term-level `pl_not_unify`/`pl_can_compare` before) then fail,
# rather than read the failed unification as "cannot unify"; swipl 10.1.16 raises from both (probed:
# `X \= f(X)` gives `error(occurs_check(X, f(X)), _)`).
@testset "S10: \\= and ?= under occurs_check=error fail with the error pending" begin
    for f in (LogicKernel.pl_not_unify2_va, LogicKernel.pl_can_compare2_va)
        ld = PL_local_data{_ZT}(PL_global_data{_ZT}())
        ld.prolog_flag_occurs_check = OCCURS_CHECK_ERROR
        X = _zv(1)
        @test f(ld, _zput(ld, X, _zc(:f, X)), 2, _zctx()) == LogicKernel.FFALSE
        @test ld.exception_term != 0
        # the ball on the cells (L1e e5a): read through its reference
        ball = lk_answer(ld, ld.exception_term)
        @test lk_name(child(ball, 1)) == :error
        @test lk_name(child(child(ball, 2), 1)) == :occurs_check
        @test ld.frozen_bar > 0                          # (the guard: the ball's cells are frozen)
        @test isempty(ld.trail) && lk_no_bindings_unfrozen(ld)   # nothing bound but the ball (D-0036)
        PL_clear_exception(ld)
        @test ld.exception_term == 0
    end
end

# can_unify with a term reference (pl-prims.c): the error MOVED into it and cleared. A pin, on a ball made on
# the cells (L1e e5a): `PL_put_term` stores the dereferenced compound word in `ex`, so can_unify's read of
# `ex` sees the ball (probed 2026-10-19: a suspected e5a defect there was not one).
@testset "can_unify(…, ex): the error moved into ex and cleared" begin
    ld = PL_local_data{_ZT}(PL_global_data{_ZT}())
    ld.prolog_flag_occurs_check = OCCURS_CHECK_ERROR
    LogicKernel.PL_open_foreign_frame(ld)
    a = LogicKernel.PL_new_term_refs(ld, 2)              # X and f(X) on the CELLS (one PutVarMap: one X),
    pvm = LogicKernel.PutVarMap()                         # so the ball is copied on the cells and `ex`
    X = _zv(1)                                            # holds a reference to it (a keyed X would take
    LogicKernel.putSlotValue!(ld, a + 1, X, pvm)          # the boundary's value copy, where the old read
    LogicKernel.putSlotValue!(ld, a + 2, _zc(:f, X), pvm) # happened to work)
    ex = LogicKernel.PL_new_term_ref(ld)
    @test !LogicKernel.can_unify_cells(ld, -(a + 1), -(a + 2), ex)   # (the term-level can_unify until L1f f3)
    @test !LogicKernel.PL_is_variable(ld, ex)           # the ball is in ex
    @test ld.exception_term == 0                         # and no longer pending
    r = lk_answer(ld, ex)
    @test lk_name(child(r, 1)) == :error && lk_name(child(child(r, 2), 1)) == :occurs_check
end
