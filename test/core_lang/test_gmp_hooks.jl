# ORIGINAL: no upstream test file names these functions; the memory hooks of pl-gmp.c (mp_alloc, mp_free, mp_realloc, mp_cleanup) are internal, and Julia's `BigInt`
# replaces them (declared equivalent, evidence/GMP1/handoff.md). The Prolog-level rows pin swipl 10.1.20's answers (evidence/GMP1/probe_gmp1.out); the white-box rows are LK-only.
# test/core_lang/test_gmp_hooks.jl - GMP1: the construct and one test per name of the four pl-gmp.c allocator hooks, on the code as it is (no function was written):
#   * pl-gmp.c mp_alloc (:169), mp_realloc (:268): the size gate `gmp_check_size` (:130-146) that opens both. On this line the gate is `int_bits_ok`/`check_int_bits` (src/pl-arith.jl:219-230) over
#     `maxBigIntSize` (src/pl-gmp.jl:343), checked before a result is made: t_bigshift, t_bigpowtoo (a result past the global stack's size is resource_error(stack), as swipl's), t_bigpow
#     (991 bytes, under gmp_check_size's 1000), t_bigbig (3963 bytes, over it, under the limit: made), t_biggrow (a number grown six times). The `max_integer_size` tripwire branch of `gmp_check_size` (`gmp_check_number` on a function's result, src/pl-gmp.jl) is tested in test_arith_limits_swipl.jl, not here;
#   * pl-gmp.c mp_free (:224), mp_cleanup (:337): nothing to free or clear (src/pl-gmp.jl:137 `clearNumber`, :734 `clearGMPNumber`, src/pl-gmp.jl:13-18): t_bigraise (a 3**5000 intermediate of an
#     evaluation that raised; the next evaluation of the same size is not affected) and t_bigmany (300 big intermediates, a `garbage_collect`, the sums of the answers).
# The program is consulted by the kernel's loader (evidence/GMP1/probe_gmp1_prog.pl), the cases `t_<name>(R)` asked for every answer (at most 50); swipl's driver (evidence/GMP1/probe_gmp1.pl)
# prints the same lines. With `swipl` on PATH the live answers are compared too.
# UNVERIFIED on the kernel (nothing was compiled or run when this file was written): every kernel answer and every white-box row; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - big numbers (src/pl-gmp.jl, src/pl-arith.jl), built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_ghs(x) = lk_sym(_GH, Symbol(x))

"A term as the driver's `enc/1` writes it: `_` for a variable, atoms and numbers as `write/1`, a compound as `name(args)`."
function _gh_enc(t::_GH)::String
    k = kind(t)
    if k === VAR
        return "_"
    elseif k === SYM
        return is_nil(t) ? "[]" : sym_text(t)
    elseif k === GND
        return string(lk_value(t))
    end
    h = child(t, 1)
    return (is_nil(h) ? "[]" : sym_text(h)) * "(" *
           join([_gh_enc(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

const _GH_PROGRAM = raw"""
% GMP1: the program of test/core_lang/test_gmp_hooks.jl. Each t_*(R) is asked for every answer (at most 50).
% pl-gmp.c mp_alloc/mp_realloc: a result the allocator may not give (gmp_check_size, pl-gmp.c:130-146) is a resource error, the same for a shift and a power.
t_bigshift(R) :- catch(( _ is 1<<(1<<40) ), error(resource_error(S), _), true), R = S.
t_bigpowtoo(R) :- catch(( _ is 7**(1<<40) ), error(resource_error(S), _), true), R = S.
% pl-gmp.c mp_alloc: a result of 7925 bits (991 bytes, under the 1000-byte bound of gmp_check_size) and one of 31700 bits (3963 bytes, over it, under the stack limit) are made and are exact.
t_bigpow(R) :- X is 3**5000, R is X mod 1000000007.
t_bigbig(R) :- X is 3**20000, R is X mod 1000000007.
% pl-gmp.c mp_realloc: a number grown six times (the limbs of the result grow, 2**1000 ... 2**6000).
t_biggrow(R) :- findall(N, (between(1, 6, I), E is I*1000, N is (2**E) mod 1000007), R).
% pl-gmp.c mp_cleanup, mp_free: a big intermediate of an evaluation that raised is dropped; the next evaluation is not affected.
t_bigraise(R) :-
    catch(( _ is 3**5000 + a ), error(type_error(T, V), _), true),
    X is 3**5000, M is X mod 1000000007,
    R = r(T, V, M).
t_bigmany(R) :-
    findall(M, ( between(1, 300, I), E is 200+I, X is 5**E, M is X mod 1009 ), Ms),
    garbage_collect,
    sum_list(Ms, S),
    length(Ms, N),
    Y is 5**250, W is Y mod 1009,
    R = r(N, S, W).
"""

const _GH_NAMES = [
    "t_bigshift",
    "t_bigpowtoo",
    "t_bigpow",
    "t_bigbig",
    "t_biggrow",
    "t_bigraise",
    "t_bigmany"
]

# swipl 10.1.20 (evidence/GMP1/probe_gmp1.out)
const _GH_PINNED = String[
    "ok",
    "t_bigshift t_bigshift(stack)",
    "t_bigpowtoo t_bigpowtoo(stack)",
    "t_bigpow t_bigpow(22443616)",
    "t_bigbig t_bigbig(883496652)",
    "t_biggrow t_biggrow([|](783922,[|](400381,[|](277227,[|](823040,[|](646522,[|](271551,[])))))))",
    "t_bigraise t_bigraise(r(evaluable,/(a,0),22443616))",
    "t_bigmany t_bigmany(r(300,149485,565))"
]

const _GH_DRIVER = raw"""
% GMP1: swipl 10.1.20's answers for the program of test/core_lang/test_gmp_hooks.jl (same driver as test_misc4.jl).
enc(T) :- var(T), !, write('_').
enc(T) :- atomic(T), !, write(T).
enc(T) :- compound_name_arguments(T, N, As), write(N), write('('), encs(As), write(')').
encs([]) :- !.
encs([A]) :- !, enc(A).
encs([A|As]) :- enc(A), write(','), encs(As).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
:- dynamic here/1.
:- prolog_load_context(directory, D), assertz(here(D)).
:- initialization((here(D), atom_concat(D, '/probe_gmp1_prog.pl', F),
                   fz_run(F, [t_bigshift, t_bigpowtoo, t_bigpow, t_bigbig, t_biggrow, t_bigraise, t_bigmany]), halt)).
"""

function _gh_file()::String
    f = joinpath(mktempdir(), "gmp1.pl")
    write(f, _GH_PROGRAM)
    return f
end

function _gh_load(path::String)
    gd = LK.PL_global_data{_GH}()
    ld = LK.PL_local_data{_GH}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    return gd, ld, (st === :ok ? "ok" : "exc " * _gh_enc(ball::_GH))
end

"The driver's line for `pred/1` (every answer, at most 50)."
function _gh_ask(gd, ld, pred::String)::String
    proc = LK.isCurrentProcedure(sym_key(_ghs(pred)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$pred undefined"
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_GH, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 50
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(
                sols, _gh_enc(mk_expr(_GH, _GH[_ghs(pred), lk_answers(ld, (a:a)...)...]))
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
    return pred * join(" " .* sols)
end

"The kernel's lines (`ok` first) after consulting the program."
function _gh_kernel()
    gd, ld, st = _gh_load(_gh_file())
    out = [st]
    for name in _GH_NAMES
        push!(out, _gh_ask(gd, ld, name))
    end
    return out, gd, ld
end

"The answer part of a line (`t_id t_id(...)`): the same extractor for the kernel's lines and for the pins."
_gh_ans(line::String)::String = String(split(line, " "; limit=2)[2])

@testset "pl-gmp.c mp_alloc, mp_realloc, mp_free, mp_cleanup: the big-number rows answer as swipl's (t_* rows)" begin
    kl, gd, ld = _gh_kernel()
    @test length(kl) == length(_GH_PINNED) == length(_GH_NAMES) + 1
    for (k, p) in zip(kl, _GH_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    # the comparison can fail: one pinned line altered must not equal the kernel's lines
    bad = copy(_GH_PINNED)
    bad[4] *= "x"
    @test kl != bad
    # both sides non-empty, through ONE extractor: every case has exactly one answer line here
    ours_ans = [_gh_ans(l) for l in kl[2:end]]
    pins_ans = [_gh_ans(l) for l in _GH_PINNED[2:end]]
    @test length(ours_ans) == length(pins_ans) == length(_GH_NAMES)
    @test all(!isempty, ours_ans) && all(!isempty, pins_ans)
    @test !any(==("exception"), ours_ans)
end

@testset "pl-gmp.c gmp_check_size's stack branch on this line: int_bits_ok / maxBigIntSize (white-box)" begin
    gd = LK.PL_global_data{_GH}()
    ld = LK.PL_local_data{_GH}(gd)
    mx = LK.maxBigIntSize(ld)
    @test mx > UInt64(1000)                                 # a nonempty bound, so the two sides below are not vacuous
    @test LK.int_bits_ok(ld, UInt64(10000))                 # upstream's `bytes <= 1000` always passes (here: 10000 bits)
    @test LK.int_bits_ok(ld, mx * UInt64(8))                # the largest result the bound allows
    @test !LK.int_bits_ok(ld, mx * UInt64(8) + UInt64(8))   # one byte more is refused
end

@testset "pl-gmp.c mp_free, mp_cleanup: clearNumber and clearGMPNumber release nothing and leave the value (white-box)" begin
    gd = LK.PL_global_data{_GH}()
    ld = LK.PL_local_data{_GH}(gd)
    n = LK.number()
    n.type = LK.V_MPZ
    n.mpz = big(3)^5000
    want = big(3)^5000
    @test LK.clearNumber(n) === nothing
    @test LK.clearGMPNumber(n) === nothing
    @test n.mpz == want                                     # Julia's GC owns the integer: nothing was freed or zeroed
    @test n.mpz % 1000000007 == 22443616
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    # the pinned table starts with the driver's "ok" line (the inert-testset guard: an assertion either way)
    @test first(_GH_PINNED) == "ok"
    if swipl === nothing
        @info "GMP1 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        out = mktempdir() do d
            prog = joinpath(d, "probe_gmp1_prog.pl")
            write(prog, _GH_PROGRAM)
            f = joinpath(d, "probe_gmp1.pl")
            write(f, _GH_DRIVER)
            read(
                pipeline(
                    addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull
                ),
                String
            )
        end
        @test String.(split(chomp(out), '\n'; keepempty=false)) == _GH_PINNED
    end
end
