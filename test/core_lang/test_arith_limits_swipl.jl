# ORIGINAL: a differential of the arithmetic limit flags (max_integer_size, max_rational_size, max_rational_size_action:
# pl-arith.c get_arith_flag/set_arith_flag/check_mpq, pl-gmp.c gmp_check_size) against swipl at the pin; test_bisim_swipl.jl's harness
# test/core_lang/test_arith_limits_swipl.jl — through a PROGRAM: test_arith_limits_swipl.pl holds the rows, each a predicate `tN(R)`;
# the kernel consults it and enumerates every solution of every tN/1, and its lines are compared with test_arith_limits_swipl.out —
# swipl 10.1.20's own (the pin's), printed by the driver below. When `swipl` is on PATH the .out is checked against a live run as well.
# Rows t0-t5 are the flag (set, read, `infinite` removes it, the minimum 1000, type errors, a size past 2^63), t6-t16 what max_integer_size
# limits (a shift, a power, a product, a sum, mod of a big operand; the same sizes with a larger limit; the limit gone after the row),
# t17-t22 max_rational_size (the flag, an rdiv result past the limit), t23-t28 max_rational_size_action (float turns the result into a float,
# error raises the tripwire), t29-t37 the boundaries (a result's limbs plus one limb against the limit: 125 limbs raise under 1000 bytes,
# 126 limbs raise under 1015 and 1007 and pass under 1016), t38-t53 which results are one limb larger (+, -, <<, >>) than their limbs and the
# rational parts (numerator and denominator, their limbs), t54-t57 the limit is on the result, not on the estimate of the bits (a huge shift is
# the stack's resource error; 2**8000 passes under 1100), t66-t84 the block GMP asks for from the OPERANDS (+, -, *, <<, >>: a difference
# of 126 limbs minus 1 raises under 1016, a shift right by 64 asks for 126 limbs, a shift past the operand or of 0 asks for none), t85-t91 the larger operand on the RIGHT of + and -, and shifts by -64 that tell the two
# directions apart,
# t58-t65 the three refusals of gmp_too_big against a stack limit of 1 000 000 bytes
# (the limit of max_integer_size first, else the stack's resource error), and a testset that calls gmp_too_big and gmp_check_size itself
# (the memory case no arithmetic input reaches). AR1-PORT: on the fields of AR1-D (`ld.gmp_max_integer_size`, `ld.arith_max_rational_size`,
# `ld.arith_max_rational_size_action`); the limit is enforced on the block GMP asks for where the kernel can compute it (`_ar_gmp_alloc_limbs`:
# + - * << >> on integers, from the operands, AR1DIFF1), on the function's RESULT otherwise (`gmp_check_number`, called by `_ar_call1/2/3`), not
# in GMP's allocator, so the rows keep to inputs whose answer those sizes decide (the blocks inside another function, e.g. `2**8000` under 1024
# bytes, are not modelled and have no row). The .out holds swipl 10.1.20's answers, 93 lines (t66-t84 added by AR1DIFF1, t85-t91 by AR1N; the
# first 86 lines identical to the run before AR1N).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _AL_PL = joinpath(@__DIR__, "test_arith_limits_swipl.pl")
const _AL_OUT = joinpath(@__DIR__, "test_arith_limits_swipl.out")

# the rows' names, in the order of the program
_al_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_AL_PL, String))])

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function kernel_lines(
    ::Type{T}, path::String, names::Vector{String}
)::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::T)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_tls(T, name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        pvm = LK.PutVarMap()
        LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), pvm)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        notported = false
        while (n += 1) <= 100
            rc = try
                LK.PL_next_solution(gd, ld, qid)
            catch e
                e isa LK.NotPortedError || rethrow()
                notported = true
                break
            end
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        enc(mk_expr(T, T[_tls(T, name), lk_answers(ld, (a:a)...)...]))
                    catch e
                        "export-error " * first(sprint(showerror, e), 80)
                    end
                )
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
        if notported
            push!(out, "$name notported")    # the run's ld is thrown away: the query stays open
            return out
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

# the driver swipl runs to print its lines (the .out is its output)
const DRIVER = raw"""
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
    catch(findnsols(100, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end


# ONE extractor for both sides: how many times a line holds an atom (as `enc` writes it)
_al_count(lines, word) = sum(l -> length(findall(_codes(word), l)), lines; init=0)

@testset "ARITH LIMITS: max_integer_size and max_rational_size == swipl's answers (the .out), through a program" begin
    names = _al_names()
    expected = String.(readlines(_AL_OUT))
    # not a vacuous agreement: the .out has a line per row, and the rows' own evidence is in it
    @test length(names) == 92 && names == ["t$i" for i in 0:91]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    body = expected[2:end]
    words = (
        "tripwire",
        "max_integer_size",
        "max_rational_size",
        "resource_error",
        "type_error",
        "domain_error",
        "failed",
        "true"
    )
    for w in words
        @test _al_count(body, w) >= 1
    end
    @test _al_count(body, "tripwire") == 41 && _al_count(body, "resource_error") == 45
    kl = kernel_lines(_TL, _AL_PL, names)
    @test length(kl) == length(expected)
    for w in words
        @test _al_count(kl[2:min(end, length(expected))], w) == _al_count(body, w)
    end
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "ARITH LIMITS DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = swipl_lines(_AL_PL, names)
        @test sw == expected                                       # the .out is swipl's, still
    end
end

# the formal of a row's answer in the .out: a line `tN c[tN]/1(c[err]/1(FORMAL))`, as `enc` writes it ("none" with the line otherwise)
function _al_formal(line::AbstractString)::String
    m = match(r"^t\d+ c\[[\d,]+\]/1\(c\[101,114,114\]/1\((.*)\)\)$", line)
    return m === nothing ? "none: " * String(line) : String(m[1])
end

# gmp_too_big and gmp_check_size (pl-gmp.c) called by themselves, a local data with max_integer_size set through the flag's own setter
# (set_arith_flag) and the stack limit of the rows t58-t65. The expected balls are swipl's own, read from the .out rows that raise them:
# t61/t62 the tripwire (limits 1000 and 1000000), t59 the global stack's resource error. The memory case has no row (no input of an
# arithmetic function makes malloc fail), so its formal is written here: pl-error.c `PL_no_memory` is `PL_error(NULL, 0, NULL,
# ERR_RESOURCE, ATOM_memory)`, the formal `resource_error(memory)`.
@testset "gmp_too_big: restraint, global stack and memory, by the call and through gmp_check_size (the choice between them)" begin
    T = _TL
    expected = String.(readlines(_AL_OUT))
    row(i) = _al_formal(expected[i + 2])                       # line 1 is `ok`, row t0 is line 2
    tripwire(limit) = replace(row(61), ",i1000))" => ",i$limit))")   # swipl's ball of t61 (limit 1000), the limit written in
    stack = row(59)
    memory = "c" * _codes("resource_error") * "/1(a" * _codes("memory") * ")"
    # not a vacuous comparison: each expected formal is the one swipl raised, and they differ
    @test startswith(
        tripwire(1000), "c" * _codes("resource_error") * "/1(c" * _codes("tripwire") * "/2("
    )
    @test endswith(tripwire(1000), ",i1000))") && endswith(tripwire(1000000), ",i1000000))")
    @test row(62) == tripwire(1000000)                         # t62, swipl's own ball under a limit of 1000000, is the written one
    @test stack == "c" * _codes("resource_error") * "/1(a" * _codes("stack") * ")"
    @test length(unique([tripwire(1000), tripwire(1000000), stack, memory])) == 4

    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    # set max_integer_size through set_arith_flag (the flag's setter)
    function setlimit!(v::Integer)
        t = LK.PL_new_term_ref(ld)
        @test LK.PL_put_int64(ld, t, v)
        @test LK.set_arith_flag(ld, t, _tls(T, "max_integer_size"))
        @test ld.gmp_max_integer_size == UInt64(v)
    end
    # the result of `f()` and the formal of the pending ball, which is cleared ("no ball" when none)
    function refused(f)
        rc = f()
        ex = LK.PL_exception(ld, 0)
        s = ex == 0 ? "no ball" : enc(child(lk_answer(ld, ex), 2))
        ex == 0 || LK.PL_clear_exception(ld)
        return rc, s
    end
    ld.stacks_limit = 1_000_000 ÷ 8                            # words: the 1 000 000 bytes of the rows t58-t65

    # the three cases by the call
    setlimit!(1000)
    @test refused(() -> LK.gmp_too_big(ld, LK.GMP_TB_RESTRAINT)) == (false, tripwire(1000))
    setlimit!(1_000_000)
    @test refused(() -> LK.gmp_too_big(ld, LK.GMP_TB_RESTRAINT)) ==
        (false, tripwire(1000000))
    @test refused(() -> LK.gmp_too_big(ld, LK.GMP_TB_STACK)) == (false, stack)
    @test refused(() -> LK.gmp_too_big(ld, LK.GMP_TB_MALLOC)) == (false, memory)
    @test refused(() -> LK.gmp_too_big(ld, LK.GMO_TB_OK)) == (false, memory)   # upstream's `default:` arm

    # gmp_check_size: a block of at most 1000 bytes always passes; then the limit max_integer_size, then the stack limit
    setlimit!(5000)
    @test refused(() -> LK.gmp_check_size(ld, UInt64(1000))) == (true, "no ball")
    @test refused(() -> LK.gmp_check_size(ld, UInt64(1001))) == (true, "no ball")
    @test refused(() -> LK.gmp_check_size(ld, UInt64(5000))) == (true, "no ball")
    rc, s = refused(() -> LK.gmp_check_size(ld, UInt64(5001)))
    @test rc == false && s == tripwire(5000)
    setlimit!(2_000_000)                                       # past the stack limit, not past the limit
    @test refused(() -> LK.gmp_check_size(ld, UInt64(1_000_000))) == (true, "no ball")
    @test refused(() -> LK.gmp_check_size(ld, UInt64(1_000_001))) == (false, stack)
    @test refused(() -> LK.gmp_check_size(ld, UInt64(2_000_000))) == (false, stack)
    @test refused(() -> LK.gmp_check_size(ld, UInt64(2_000_001))) ==
        (false, tripwire(2000000))
    setlimit!(1_000_000)                                       # past both: the limit max_integer_size first
    @test refused(() -> LK.gmp_check_size(ld, UInt64(1_000_001))) ==
        (false, tripwire(1000000))
    ld.gmp_max_integer_size = typemax(UInt64)                  # the boot state: unlimited; the stack limit still answers
    @test refused(() -> LK.gmp_check_size(ld, UInt64(1_000_000))) == (true, "no ball")
    @test refused(() -> LK.gmp_check_size(ld, UInt64(1_000_001))) == (false, stack)
end
