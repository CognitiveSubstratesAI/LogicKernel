# ORIGINAL: PROC3's gate - pl-proc.c's activePredicate, importDefinitionModule, `$require`/1, `$default_predicate`/2,
# reconsultFinalizePredicate, `$local_definitions`/2, `$foreign_predicate_source`/2, `$addr2line`/2, checkDefinition,
# `$check_procedure`/1 and `$check_definition`/1, pl-cstack.c's addr2line (swipl-devel 18168e629eab; src/pl-proc.jl) against swipl 10.1.20.
#   * The Prolog-visible predicates (`$require`, `$default_predicate`, `$foreign_predicate_source`, `$addr2line`) are run as a PROGRAM
#     (the pattern of test/core_lang/test_pr1_swipl.jl): cases `t_<id>(R)` consulted by the kernel's loader, each wrapped in `p1_try/2`
#     (`yes`, `no` or `err(Formal)`); every answer line is swipl's, PINNED (swipl 10.1.20, this program and the driver below, two
#     byte-identical runs); with `swipl` on PATH the live answers are compared with the pins too.
#   * KNOWN DIFFERENCES (rows fs05, fs07): swipl answers `$foreign_predicate_source` for a C-defined predicate with the text of its address
#     (`pl_require() at :?`); a foreign predicate of the kernel is a Julia function with no C address, so `addr2line` answers `nothing` and
#     the kernel FAILS (src/pl-proc.jl pl_foreign_predicate_source2_va, src/os/pl-cstack.jl). The kernel's expected line is
#     `_P1_KERNEL_DIFF`'s, swipl's the pin's; a checklist item (docs/architecture.md): the day a foreign function has a name to print,
#     the two rows become equal and the table empties (the `@test` that it is not empty is deleted).
#   * `$local_definitions`/2 is registered since THR-T14 (O_ENGINES, pl-proc.c:4426-4428); the function is called directly (swipl
#     10.1.20: `[main-2]` for a thread-local predicate with two clauses, `[]` for none, no for a predicate that is not thread-local or unknown).
#   * White-box rows for the functions Prolog cannot reach: activePredicate, importDefinitionModule (the warning goes to the error stream:
#     its text is not captured, the answer and the shared counts are), reconsultFinalizePredicate (its caller is endReconsult, src/pl-srcfile.jl; the expected values are derived from the C at 18168e629eab, pl-proc.c reconsultFinalizePredicate), checkDefinition,
#     `$check_procedure`/1 and `$check_definition`/1 (not registered: O_MAINTENANCE/O_DEBUG).
#   * UNVERIFIED on the kernel: nothing was compiled when these rows were written (edit-only step): every kernel answer; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - these built-ins ride the term layer through the FLI (unify, get, strip module)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_p1s(x) = lk_sym(_P1, Symbol(x))

_p1_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _p1_enc(t::_P1, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _p1_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _p1_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _p1_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_p1_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# the swipl side: test_pr1_swipl.jl's driver (consult, then every answer of each t_<id>/1, `enc`oded)
const _P1_DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
enc(T, S, S) :- rational(T, N, D), !, format("q~wr~w", [N, D]).
enc(T, S, S) :- float(T), !, format("f~w", [T]).
enc(T, S0, S) :- compound_name_arity(T, N, A),
    ( N == [] -> write('c[]') ; atom_codes(N, Cs), format("c~w", [Cs]) ),
    format("/~w(", [A]), encargs(1, A, T, S0, S), write(')').
encargs(I, A, _, S, S) :- I > A, !.
encargs(I, A, T, S0, S) :- arg(I, T, X), enc(X, S0, S1), ( I < A -> write(',') ; true ),
    I1 is I+1, encargs(I1, A, T, S1, S).
vidx([X|_], V, I, I) :- X == V, !.
vidx([_|Xs], V, I0, I) :- I1 is I0+1, vidx(Xs, V, I1, I).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function _p1_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _P1_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# the program: p1_dd/1 and p1_dd2/1 are dynamic, p1_s/1 is static with a clause; every other predicate is made by its own row
const _P1_PROGRAM = raw"""
:- dynamic p1_dd/1, p1_dd2/1.
p1_s(1).
p1_try(G, R) :- catch(( G -> R = yes ; R = no ), error(E, _), R = err(E)).
"""

# $require/1 (pl-proc.c pl_require): rq01-rq09; $default_predicate/2: dp01-dp09; $foreign_predicate_source/2: fs01-fs07;
# $addr2line/2: ad01-ad06
const _P1_CASES = [
    ("rq01", raw"p1_try('$require'(user:p1_rq01(a)), R)"),
    # rq02: UNVERIFIED on the kernel, may need to become a pinned difference (swipl answers yes: the
    # procedure `$require` made is `defined` for `$get_predicate_attribute`; the kernel's answer is the gate's)
    (
        "rq02",
        raw"'$require'(user:p1_rq02(a)), " *
        raw"p1_try('$get_predicate_attribute'(user:p1_rq02(_), defined, _), R)"
    ),
    ("rq03", raw"'$require'(user:p1_rq03(a)), p1_try('$require'(user:p1_rq03(a)), R)"),
    ("rq04", raw"p1_try('$require'(user:p1_s(a)), R)"),
    ("rq05", raw"p1_try('$require'(user:'$require'(x)), R)"),
    ("rq06", raw"p1_try('$require'(_), R)"),
    ("rq07", raw"p1_try('$require'(3), R)"),
    ("rq08", raw"p1_try('$require'(user:_), R)"),
    ("rq09", raw"'$require'(user:p1_rq09(a)), p1_try(p1_rq09(a), R)"),
    ("dp01", raw"p1_try('$default_predicate'(user:p1_dd(_), user:p1_dd(_)), R)"),
    ("dp02", raw"p1_try('$default_predicate'(user:p1_dd(_), user:p1_dd2(_)), R)"),
    ("dp03", raw"p1_try('$default_predicate'(user:p1_dd(_), user:'$require'(_)), R)"),
    ("dp04", raw"p1_try('$default_predicate'(user:'$require'(_), user:'$require'(_)), R)"),
    (
        "dp05",
        raw"p1_try('$default_predicate'(system:'$require'(_), user:'$require'(_)), R)"
    ),
    ("dp06", raw"p1_try('$default_predicate'(user:p1_none(_), user:p1_none2(_)), R)"),
    ("dp07", raw"p1_try('$default_predicate'(user:'$require'(_), user:p1_none2(_)), R)"),
    ("dp08", raw"p1_try('$default_predicate'(user:p1_s(_), user:p1_s(_)), R)"),
    ("dp09", raw"p1_try('$default_predicate'(user:p1_s(_), user:p1_dd(_)), R)"),
    ("fs01", raw"p1_try('$foreign_predicate_source'(user:p1_dd(_), _), R)"),
    ("fs02", raw"p1_try('$foreign_predicate_source'(user:p1_none(_), _), R)"),
    ("fs03", raw"p1_try('$foreign_predicate_source'(3, _), R)"),
    ("fs04", raw"p1_try('$foreign_predicate_source'(_, _), R)"),
    ("fs05", raw"p1_try('$foreign_predicate_source'(user:'$require'(_), _), R)"),
    ("fs06", raw"p1_try('$foreign_predicate_source'(user:p1_s(_), _), R)"),
    ("fs07", raw"p1_try('$foreign_predicate_source'(user:atom_length(_, _), _), R)"),
    ("ad01", raw"p1_try('$addr2line'(foo, _), R)"),
    ("ad02", raw"p1_try('$addr2line'(-1, _), R)"),
    ("ad03", raw"p1_try('$addr2line'(_, _), R)"),
    ("ad04", raw"p1_try('$addr2line'(0, _), R)"),
    ("ad05", raw"p1_try('$addr2line'(4096, _), R)"),
    ("ad06", raw"p1_try('$addr2line'(1.5, _), R)")
]

# swipl 10.1.20's answers, as the driver writes them (the rows with a KNOWN DIFFERENCE carry swipl's `yes`)
const _P1_PINNED = [
    "ok",
    "t_rq01 c[116,95,114,113,48,49]/1(a[121,101,115])",
    "t_rq02 c[116,95,114,113,48,50]/1(a[121,101,115])",
    "t_rq03 c[116,95,114,113,48,51]/1(a[121,101,115])",
    "t_rq04 c[116,95,114,113,48,52]/1(a[121,101,115])",
    "t_rq05 c[116,95,114,113,48,53]/1(a[121,101,115])",
    "t_rq06 c[116,95,114,113,48,54]/1(c[101,114,114]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]))",
    "t_rq07 c[116,95,114,113,48,55]/1(c[101,114,114]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[99,97,108,108,97,98,108,101],i3)))",
    "t_rq08 c[116,95,114,113,48,56]/1(c[101,114,114]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]))",
    "t_rq09 c[116,95,114,113,48,57]/1(c[101,114,114]/1(c[101,120,105,115,116,101,110,99,101,95,101,114,114,111,114]/2(a[112,114,111,99,101,100,117,114,101],c[47]/2(a[112,49,95,114,113,48,57],i1))))",
    "t_dp01 c[116,95,100,112,48,49]/1(a[121,101,115])",
    "t_dp02 c[116,95,100,112,48,50]/1(a[110,111])",
    "t_dp03 c[116,95,100,112,48,51]/1(a[110,111])",
    "t_dp04 c[116,95,100,112,48,52]/1(a[121,101,115])",
    "t_dp05 c[116,95,100,112,48,53]/1(a[121,101,115])",
    "t_dp06 c[116,95,100,112,48,54]/1(a[110,111])",
    "t_dp07 c[116,95,100,112,48,55]/1(a[110,111])",
    "t_dp08 c[116,95,100,112,48,56]/1(a[121,101,115])",
    "t_dp09 c[116,95,100,112,48,57]/1(a[110,111])",
    "t_fs01 c[116,95,102,115,48,49]/1(a[110,111])",
    "t_fs02 c[116,95,102,115,48,50]/1(a[110,111])",
    "t_fs03 c[116,95,102,115,48,51]/1(a[110,111])",
    "t_fs04 c[116,95,102,115,48,52]/1(a[110,111])",
    "t_fs05 c[116,95,102,115,48,53]/1(a[121,101,115])",
    "t_fs06 c[116,95,102,115,48,54]/1(a[110,111])",
    "t_fs07 c[116,95,102,115,48,55]/1(a[121,101,115])",
    "t_ad01 c[116,95,97,100,48,49]/1(c[101,114,114]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[105,110,116,101,103,101,114],a[102,111,111])))",
    "t_ad02 c[116,95,97,100,48,50]/1(c[101,114,114]/1(c[100,111,109,97,105,110,95,101,114,114,111,114]/2(a[110,111,116,95,108,101,115,115,95,116,104,97,110,95,122,101,114,111],i-1)))",
    "t_ad03 c[116,95,97,100,48,51]/1(c[101,114,114]/1(a[105,110,115,116,97,110,116,105,97,116,105,111,110,95,101,114,114,111,114]))",
    "t_ad04 c[116,95,97,100,48,52]/1(a[110,111])",
    "t_ad05 c[116,95,97,100,48,53]/1(a[110,111])",
    "t_ad06 c[116,95,97,100,48,54]/1(c[101,114,114]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[105,110,116,101,103,101,114],f1.5)))"
]

# the two rows whose kernel answer differs from swipl's, and the kernel's line (from `_p1_line`)
_p1_line(id::String, answer::String) =
    "t_$id c" * _p1_codes("t_$id") * "/1(a" * _p1_codes(answer) * ")"
const _P1_KERNEL_DIFF = Dict(
    "fs05" => _p1_line("fs05", "no"), "fs07" => _p1_line("fs07", "no")
)

function _p1_file()::Tuple{String, Vector{String}}
    names = ["t_$(id)" for (id, _) in _P1_CASES]
    text =
        _P1_PROGRAM * join([
            "t_$(id)(R) :- catch(($g), error(E, _), R = raised(E)).\n" for
            (id, g) in _P1_CASES
        ])
    f = joinpath(mktempdir(), "proc1.pl")
    write(f, text)
    return f, names
end

"The kernel's lines for `names` after consulting `path`, as the driver writes swipl's; the database, for the white-box tests."
function _p1_kernel(path::String, names::Vector{String})
    gd = LK.PL_global_data{_P1}()
    ld = LK.PL_local_data{_P1}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _p1_enc(ball::_P1)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_p1s(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, a + 1, mk_var(_P1, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        while (n += 1) <= 50
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    _p1_enc(mk_expr(_P1, _P1[_p1s(name), lk_answers(ld, (a:a)...)...]))
                )
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out, gd, ld
end

# the kernel's run, once: the lines for the program, and the database every white-box row below works in (each on names of its own)
const _P1_RUN = let (f, names) = _p1_file()
    _p1_kernel(f, names)
end
const _P1_KL, _P1_GD, _P1_LD = _P1_RUN

"The line the kernel is expected to answer for the pinned line `p`."
function _p1_expected(p::String)::String
    for (id, line) in _P1_KERNEL_DIFF
        startswith(p, "t_$id ") && return line
    end
    return p
end

@testset "\$require, \$default_predicate, \$foreign_predicate_source, \$addr2line" begin
    @test length(_P1_KL) == length(_P1_PINNED)
    @test LK.live_states(_P1_LD) == 0
    for (k, p) in zip(_P1_KL, _P1_PINNED)
        e = _p1_expected(p)
        k == e || println(stderr, "  ours  ", k, "\n  swipl ", e)
        @test k == e
    end
end

@testset "the PROC rows are not vacuous" begin
    # the program loaded; both sides of each guard are non-empty: yes, no and raised answers in each family
    @test _P1_PINNED[1] == "ok"
    ans(id) = only(filter(l -> startswith(l, "t_$id "), _P1_PINNED))
    yes(id) = endswith(ans(id), "a" * _p1_codes("yes") * ")")
    no(id) = endswith(ans(id), "a" * _p1_codes("no") * ")")
    err(id) = occursin("c" * _p1_codes("err") * "/1(", ans(id))
    for id in
        ("rq01", "rq03", "rq04", "rq05", "dp01", "dp04", "dp05", "dp08", "fs05", "fs07")
        @test yes(id)
    end
    for id in ("dp02", "dp03", "dp06", "dp07", "dp09", "fs01", "fs02", "fs06", "ad04")
        @test no(id)
    end
    for id in ("rq06", "rq07", "rq08", "ad01", "ad02", "ad03", "ad06")
        @test err(id)
    end
    # the known differences are rows swipl answers yes and the kernel answers no
    @test sort(collect(keys(_P1_KERNEL_DIFF))) == ["fs05", "fs07"]
    for (id, line) in _P1_KERNEL_DIFF
        @test yes(id) && ans(id) != line && endswith(line, "a" * _p1_codes("no") * ")")
    end
    @test length(_P1_PINNED) == length(_P1_CASES) + 1
end

# ---- white-box rows: helpers take the term type or the local data
"A term reference for `term`."
function _p1_ref(ld::LK.PL_local_data{T}, term::T)::Int where {T}
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, term, LK.PutVarMap())
    return t
end
_p1_e(::Type{T}, f::Symbol, xs::T...) where {T} = mk_expr(T, T[lk_sym(T, f), xs...])
_p1_q(::Type{T}, m::Symbol, g::T) where {T} = _p1_e(T, :(:), lk_sym(T, m), g)
"`m:name/arity` as a predicate indicator term."
_p1_pi(::Type{T}, m::Symbol, name::Symbol, arity::Integer) where {T} =
    _p1_q(T, m, _p1_e(T, :(/), lk_sym(T, name), lk_gnd(T, Int64(arity))))
"The definition of the user procedure `name/arity`, created when absent."
_p1_def(gd::LK.PL_global_data{T}, name::Symbol, arity::Int=1) where {T} =
    LK.lookupProcedure(lk_sym(T, name), arity, LK.MODULE_user(gd)).definition
"The clause `head :- body` (a fact for `body === nothing`) added at the end of `def`."
function _p1_add!(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, def::LK.Definition{T}, head::T,
    body::Union{Nothing, T}=nothing
) where {T}
    proc = LK.lookupProcedure(def.name, def.arity, LK.MODULE_user(gd))
    proc.definition === def || error("the head names another predicate")
    cl = LK.compileClause(gd, ld, head, body, proc, LK.MODULE_user(gd))
    cl === nothing && error("compileClause refused the clause")
    # the calling thread's instance of a thread-local predicate (pl-comp.c assert_term: `def = getProcDefinition(proc)`)
    LK.assertDefinition!(gd, ld, LK.getProcDefinition(gd, ld, proc), cl, LK.CL_END)
    return cl
end
"The text of the messages collected on `ld` since `n` of them."
_p1_texts(ld::LK.PL_local_data, n::Int) =
    String[String(sym_text(m[2])) for m in ld.messages[(n + 1):end]]

@testset "activePredicate: identity in the vector (pl-proc.c)" begin
    gd = _P1_GD
    d1, d2, d3 = _p1_def(gd, :p1_pa1), _p1_def(gd, :p1_pa2), _p1_def(gd, :p1_pa3)
    defs = LK.Definition{_P1}[d1, d2]
    @test LK.activePredicate(defs, d1)
    @test LK.activePredicate(defs, d2)
    @test !LK.activePredicate(defs, d3)
    @test !LK.activePredicate(LK.Definition{_P1}[], d1)
    @test !LK.activePredicate(nothing, d1)
    @test LK.activePredicate(LK.Definition{_P1}[d3, d1, d2], d2)     # not the first only
end

@testset "importDefinitionModule: new, same, undefined, defined, weak (pl-proc.c)" begin
    gd, ld = _P1_GD, _P1_LD
    mm = LK.lookupModule(gd, _p1s(:p1_mm))
    d1 = _p1_def(gd, :p1_imp1)
    @test d1.shared == 1
    # a new procedure: the definition is shared, the flags are kept, the source file is 0
    @test LK.importDefinitionModule(gd, ld, mm, d1, Int(LK.PROC_WEAK))
    p1 = LK.isCurrentProcedure(sym_key(d1.name), d1.arity, mm)
    @test p1 !== nothing && p1.definition === d1
    @test (@atomic p1.flags) == LK.PROC_WEAK | LK.PROC_PINNED && p1.source_no == 0
    @test d1.shared == 2
    # the same definition again: nothing changes (the flags stay those of the first import)
    @test LK.importDefinitionModule(gd, ld, mm, d1, 0)
    @test d1.shared == 2 && (@atomic p1.flags) == LK.PROC_WEAK | LK.PROC_PINNED &&
        p1.definition === d1
    # an UNDEFINED procedure of the module takes the definition over; the one it held is unshared
    d2 = _p1_def(gd, :p1_imp2)
    mp2 = LK.lookupProcedure(_p1s(:p1_imp2), 1, mm)
    odef = mp2.definition
    @test odef !== d2 && odef.shared == 1 && !LK.isDefinedProcedure(gd, mp2)
    @test LK.importDefinitionModule(gd, ld, mm, d2, 0)
    @test mp2.definition === d2 && d2.shared == 2 && odef.shared == 0
    # nothing shares the replaced definition any more: it is the head of the module's lingering list (lingerDefinition)
    @test mm.lingering !== nothing && mm.lingering.value === odef
    # a DEFINED procedure is kept: weak import answers true silently, a normal one warns and answers false
    d3 = _p1_def(gd, :p1_imp3)
    mp3 = LK.lookupProcedure(_p1s(:p1_imp3), 1, mm)
    mp3.definition.flags |= LK.P_DYNAMIC
    odef3 = mp3.definition
    @test LK.isDefinedProcedure(gd, mp3) && odef3 !== d3
    @test LK.importDefinitionModule(gd, ld, mm, d3, Int(LK.PROC_WEAK))
    @test mp3.definition === odef3 && d3.shared == 1
    @test !LK.importDefinitionModule(gd, ld, mm, d3, 0)
    @test mp3.definition === odef3 && d3.shared == 1 && odef3.shared == 1
end

@testset "\$require/1: what it leaves in the database (pl-proc.c pl_require)" begin
    gd = _P1_GD
    key(n) = sym_key(_p1s(n))
    # rq01-rq03 ran the program: an undefined procedure exists in user, made once
    p = LK.isCurrentProcedure(key(:p1_rq01), 1, LK.MODULE_user(gd))
    @test p !== nothing && !LK.isDefinedProcedure(gd, p)
    @test LK.isCurrentProcedure(key(:p1_rq03), 1, LK.MODULE_user(gd)) !== nothing
    # a procedure visible from user (system's `$require`/1) is not DEFINED again in user: the compiler makes the procedure
    # of a body goal that is not ISO (pl-comp.c lookupBodyProcedure; swipl: '$c_current_predicate'(_, user:'$require'(_))
    # fails before a clause of user calls it and succeeds after), and the call links the system's definition into it
    # (pl-proc.c autoImport)
    p = LK.isCurrentProcedure(key("\$require"), 1, LK.MODULE_user(gd))
    sys = LK.isCurrentProcedure(key("\$require"), 1, LK.MODULE_system(gd))
    @test p !== nothing && sys !== nothing && p.definition === sys.definition
    # a defined user predicate is left alone: its definition is the same object
    s = LK.isCurrentProcedure(key(:p1_s), 1, LK.MODULE_user(gd))
    @test s !== nothing && LK.isDefinedProcedure(gd, s)
end

@testset "reconsultFinalizePredicate (pl-proc.c; expected values from the C)" begin
    T = _P1
    gd, ld = _P1_GD, _P1_LD
    G = LK.GEN_RELOAD(ld)
    rl = LK.sf_reload{T}(
        IdDict{LK.Procedure{T}, LK.p_reload{T}}(), G, 0,
        IdDict{LK.module_t{T}, LK.m_reload{T}}(), UInt32(0)
    )
    a(x) = lk_sym(T, x)
    def = _p1_def(gd, :p1_rf)
    c1 = _p1_add!(gd, ld, def, _p1_e(T, :p1_rf, a(:a)))
    c2 = _p1_add!(gd, ld, def, _p1_e(T, :p1_rf, a(:b)), a(:p1_rbody))
    c3 = _p1_add!(gd, ld, def, _p1_e(T, :p1_rf, a(:c)))
    c4 = _p1_add!(gd, ld, def, _p1_e(T, :p1_rf, a(:d)))
    c5 = _p1_add!(gd, ld, def, _p1_e(T, :p1_rf, a(:e)))
    cl = def.impl_clauses
    # the state the comparison starts from: five live clauses, one rule; c1 and c2 left erased at the reload generation by the
    # reload, c3 created at it, c5 erased already (the elseif is not reached for it)
    @test cl.number_of_clauses == 5 && cl.number_of_rules == 1 && cl.erased_clauses == 0
    c1.generation_erased = G
    c2.generation_erased = G
    c3.generation_created = G
    c5.flags |= LK.CL_ERASED
    c5.generation_erased = G
    cl.number_of_clauses -= 0x00000001
    cl.erased_clauses += 1
    live_created, live_erased = c4.generation_created, c4.generation_erased
    def.flags |= LK.P_MODIFIED
    r = LK.p_reload{T}(def, G, nothing, nothing, LK.P_MODIFIED, UInt32(0))
    gen0 = LK.global_generation(gd)
    mod_before = gd.modules[def.module_].last_modified
    @test !haskey(gd.procedures_dirty, def) && (def.flags & LK.P_DIRTYREG) == 0
    @test LK.reconsultFinalizePredicate(gd, ld, rl, def, r) === nothing
    update = gen0 + 1
    for c in (c1, c2)                       # erased at the NEW generation, counted
        @test (c.flags & LK.CL_ERASED) != 0 && c.generation_erased == update
    end
    @test cl.number_of_clauses == 2 && cl.erased_clauses == 3 && cl.number_of_rules == 0
    @test (c3.flags & LK.CL_ERASED) == 0 && c3.generation_created == update
    @test c4.generation_created == live_created && c4.generation_erased == live_erased
    # an erased clause is not touched
    @test c5.generation_erased == G && (c5.flags & LK.CL_ERASED) != 0
    @test LK.global_generation(gd) == update
    @test gd.modules[def.module_].last_modified == update && mod_before < update
    @test (def.flags & LK.P_MODIFIED) == 0
    @test (def.flags & LK.P_DIRTYREG) != 0 && haskey(gd.procedures_dirty, def)
    # only a creation: the generation moves; since 11.1.0 the predicate is registered as dirty too (pl-proc.c:3023)
    defB = _p1_def(gd, :p1_rg)
    cB = _p1_add!(gd, ld, defB, _p1_e(T, :p1_rg, a(:b)))
    cB.generation_created = G
    defB.flags |= LK.P_MODIFIED
    rB = LK.p_reload{T}(defB, G, nothing, nothing, LK.P_MODIFIED, UInt32(0))
    gen1 = LK.global_generation(gd)
    LK.reconsultFinalizePredicate(gd, ld, rl, defB, rB)
    @test cB.generation_created == gen1 + 1 && LK.global_generation(gd) == gen1 + 1
    @test (defB.flags & LK.P_DIRTYREG) != 0 && haskey(gd.procedures_dirty, defB)
    @test (defB.flags & LK.P_MODIFIED) == 0
    # a reload record without P_MODIFIED: only the mark goes (swipl-devel 62bb4a49b)
    defB.flags |= LK.P_MODIFIED
    r0 = LK.p_reload{T}(defB, G, nothing, nothing, UInt64(0), UInt32(0))
    gen2 = LK.global_generation(gd)
    LK.reconsultFinalizePredicate(gd, ld, rl, defB, r0)
    @test LK.global_generation(gd) == gen2 && (defB.flags & LK.P_MODIFIED) == 0
end

@testset "\$local_definitions/2 (swipl: [main-2], [], no)" begin
    T = _P1
    gd, ld = _P1_GD, _P1_LD
    ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    a(x) = lk_sym(T, Symbol(x))
    @test LK.isCurrentProcedure(                        # registered since THR-T14 (pl-proc.c:4427)
        sym_key(a("\$local_definitions")), 2, LK.MODULE_system(gd)
    ) !== nothing
    def = _p1_def(gd, :p1_tl)
    @test LK.setThreadLocalDefinition!(ld, def, true)
    _p1_add!(gd, ld, def, _p1_e(T, :p1_tl, a(:a)))
    _p1_add!(gd, ld, def, _p1_e(T, :p1_tl, a(:b)))
    def0 = _p1_def(gd, :p1_tl0)
    @test LK.setThreadLocalDefinition!(ld, def0, true)
    _p1_def(gd, :p1_tdyn).flags |= LK.P_DYNAMIC
    function call(name::Symbol)
        fid = LK.PL_open_foreign_frame(ld)
        t = LK.PL_new_term_refs(ld, 2)
        goal = _p1_q(T, :user, _p1_e(T, name, a(:x)))
        LK.putSlotValue!(ld, t + 1, goal, LK.PutVarMap())
        LK.PL_put_variable(ld, t + 1)
        rc = LK.pl_local_definitions2_va(ld, t, 2, ctx)
        ans = rc == LK.FTRUE ? _p1_enc(lk_answers(ld, t + 1)[1]) : nothing
        LK.PL_close_foreign_frame(ld, fid)
        return (rc, ans)
    end
    @test call(:p1_tl) == (LK.FTRUE, "c[91,124,93]/2(c[45]/2(a[109,97,105,110],i2),nil)")
    @test call(:p1_tl0) == (LK.FTRUE, "nil")
    @test call(:p1_tdyn)[1] == LK.FFALSE                # dynamic, not thread-local
    @test call(:p1_tnone)[1] == LK.FFALSE               # unknown
end

@testset "checkDefinition, \$check_procedure, \$check_definition (counts vs the list)" begin
    T = _P1
    gd, ld = _P1_GD, _P1_LD
    a(x) = lk_sym(T, x)
    def = _p1_def(gd, :p1_ck)
    cs = [_p1_add!(gd, ld, def, _p1_e(T, :p1_ck, a(x))) for x in (:a, :b, :c)]
    cl = def.impl_clauses
    spec(name) = _p1_ref(ld, _p1_pi(T, :user, name, 1))
    head(name) = _p1_ref(ld, _p1_q(T, :user, _p1_e(T, name, a(:x))))
    n0 = length(ld.messages)
    @test LK.checkDefinition(ld, def) === nothing
    # one clause erased, the counts kept as `retract` keeps them: consistent
    cs[1].flags |= LK.CL_ERASED
    cl.number_of_clauses -= 0x00000001
    cl.erased_clauses += 1
    @test LK.checkDefinition(ld, def) === nothing
    @test LK.pl_check_procedure(ld, spec(:p1_ck)) == LK.FTRUE
    @test LK.pl_check_definition(ld, head(:p1_ck)) == LK.FTRUE
    @test length(ld.messages) == n0                     # a consistent definition: silent
    # an inconsistent live count: checkDefinition asserts, `$check_definition` says so
    cl.number_of_clauses = 0x00000005
    @test_throws AssertionError LK.checkDefinition(ld, def)
    @test_throws AssertionError LK.pl_check_procedure(ld, spec(:p1_ck))
    @test LK.pl_check_definition(ld, head(:p1_ck)) == LK.FTRUE
    msgs = _p1_texts(ld, n0)
    @test length(msgs) == 1 &&
        occursin("has inconsistent number_of_clauses (5, should be 2)", msgs[1])
    # an inconsistent erased count
    cl.number_of_clauses = 0x00000002
    cl.erased_clauses = UInt(9)
    n1 = length(ld.messages)
    @test_throws AssertionError LK.checkDefinition(ld, def)
    @test LK.pl_check_definition(ld, head(:p1_ck)) == LK.FTRUE
    msgs = _p1_texts(ld, n1)
    @test length(msgs) == 1 && occursin("has 1 erased clauses, claims 9", msgs[1])
    cl.erased_clauses = UInt(1)
    @test LK.checkDefinition(ld, def) === nothing
    # an unknown predicate: `$check_procedure` fails, `$check_definition` says it cannot find the definition and answers true
    n2 = length(ld.messages)
    @test LK.pl_check_procedure(ld, spec(:p1_ckno)) == LK.FFALSE
    @test LK.pl_check_definition(ld, head(:p1_ckno)) == LK.FTRUE
    msgs = _p1_texts(ld, n2)
    @test length(msgs) == 1 && occursin("can't find definition", msgs[1])
    # a foreign predicate (system's `$require`/1): `$check_procedure` fails, `$check_definition` is silent
    n3 = length(ld.messages)
    @test LK.pl_check_procedure(
        ld, _p1_ref(ld, _p1_pi(T, :system, Symbol("\$require"), 1))
    ) == LK.FFALSE
    @test LK.pl_check_definition(
        ld, _p1_ref(ld, _p1_q(T, :system, _p1_e(T, Symbol("\$require"), a(:x))))
    ) == LK.FTRUE
    @test length(ld.messages) == n3
end

@testset "addr2line: no C address to describe (pl-cstack.c; DIVERGES)" begin
    @test LK.addr2line(UInt64(0)) === nothing
    @test LK.addr2line(0x1234) === nothing
    @test LK.addr2line(4096) === nothing
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "PROC LIVE CHECK NOT RUN: `swipl` is not on PATH (tools/run_tests.sh and CI run it)"
        # without swipl the pins are all there is: the load line `ok`, then one line per case, in order
        @test _P1_PINNED[1] == "ok"
        @test [first(split(l, " ")) for l in _P1_PINNED[2:end]] ==
            ["t_$id" for (id, _) in _P1_CASES]
    else
        f, names = _p1_file()
        @test _p1_swipl_lines(f, names) == _P1_PINNED
    end
end
