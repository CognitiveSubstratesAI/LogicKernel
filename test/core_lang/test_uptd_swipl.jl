# ORIGINAL: a differential of the `pipe` flag and open(pipe(Command), Mode, S) against swipl at the pin
# UPTD: the `pipe` flag (pl-prologflag.c `#ifdef HAVE_POPEN`) and what it promises, `open(pipe(Command), Mode, S)`
# (tests/files/test_pipe.pl at the pin). A program is consulted by the kernel and by swipl; each `t_<id>/1` answers an atom.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones

using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _UD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _UD_SWIPL = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
_UD_SWIPL === nothing &&
    @info "PIPE DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."

const _UD_PROGRAM = raw"""
t_flag(R) :- current_prolog_flag(pipe, R).
t_set(R) :- set_prolog_flag(pipe, false), current_prolog_flag(pipe, R), set_prolog_flag(pipe, true).
codes_line(S, Cs) :- get_code(S, C), codes_line(C, S, Cs).
codes_line(-1, _, []) :- !.
codes_line(10, _, []) :- !.
codes_line(C, S, [C|T]) :- codes_line(S, T).
t_pwd(R) :- open(pipe(pwd), read, S), codes_line(S, Cs), close(S), ( Cs = [0'/|_] -> R = path ; R = other ).
t_cat(R) :-
    tmp_file(uptd, F), atom_concat('cat > ', F, Cmd),
    setup_call_cleanup(open(pipe(Cmd), write, W), format(W, 'hello~n', []), close(W)),
    setup_call_cleanup(open(F, read, S), codes_line(S, Cs), close(S)),
    delete_file(F), atom_codes(R, Cs).
t_broken(R) :-
    catch(( setup_call_cleanup(open(pipe(true), write, P),
                               ( between(1, 120000, _), format(P, '0123456789~n', []), fail ; true ),
                               close(P, [force(true)])),
            R = written ),
          error(io_error(Op, _), _), R = Op).
"""
# swipl 10.1.20
const _UD_EXPECTED = [
    "t_flag true", "t_set false", "t_pwd path", "t_cat hello", "t_broken write"
]
const _UD_NAMES = String[String(first(split(e, ' '))) for e in _UD_EXPECTED]

function _ud_kernel(path::String)::Vector{String}
    gd = LK.PL_global_data{_UD}()
    ld = LK.PL_local_data{_UD}(gd)
    st, _ = LK.load_file!(gd, ld, path)
    st === :ok || return ["consult failed"]
    out = String[]
    for name in _UD_NAMES
        proc = LK.isCurrentProcedure(
            sym_key(lk_sym(_UD, Symbol(name))), 1, LK.MODULE_user(gd)
        )
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, a + 1, mk_var(_UD, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(out, "$name " * String(sym_text(only(lk_answers(ld, (a:a)...)))))
        else
            push!(out, rc == LK.PL_S_EXCEPTION ? "$name exception" : "$name failed")
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return out
end

function _ud_swipl(path::String)::Vector{String}
    goal =
        "consult('$path'), forall(member(P, [" * join(_UD_NAMES, ",") *
        "]), (call(P, R) -> format('~w ~w~n', [P, R]) ; format('~w failed~n', [P]))), halt"
    cmd = `swipl -q -f none -F none -g $goal`
    out = read(pipeline(cmd; stdin=devnull, stderr=devnull), String)
    return String.(split(chomp(out), '\n'; keepempty=false))
end

@testset "the pipe flag and the pipe streams it promises, as swipl's" begin
    mktempdir() do d
        f = joinpath(d, "uptd.pl")
        write(f, _UD_PROGRAM)
        @test _ud_kernel(f) == _UD_EXPECTED
        if _UD_SWIPL !== nothing
            @test _ud_swipl(f) == _UD_EXPECTED
        end
    end
end
