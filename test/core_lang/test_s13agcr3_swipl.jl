# ORIGINAL: a LIVE differential of the atom references of streams, input contexts, prompts, flags, global variables and operators (src/os/pl-file.jl,
# src/pl-flag.jl, src/pl-gvar.jl, src/pl-op.jl) against swipl; upstream has no test of its own for them.
# test/core_lang/test_s13agcr3_swipl.jl — S13AGCR3: one row per holder, the change of `'$atom_references'/2` while held and after the
# release.
#   * A row counts from a baseline taken after the atom exists, so the numbers are changes: the absolute count differs (the kernel's
#     clauses and source records are not swipl's).
#   * The program is consulted by the kernel's loader and by swipl; `t_<id>(d(N...))` answers the counts.
#   * Every pinned line is swipl 10.1.20's (the pin 18168e62); with `swipl` on PATH the live answers are compared with the pins too.
#   * UNVERIFIED on the kernel (nothing was compiled when these rows were written): every kernel answer; the gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AGCR3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _AGCR3_PROGRAM = raw"""
'agcr3_mk'(S, A) :- atom_concat(s13agcr3_, S, A).
'agcr3_rc'(A, N) :- '$atom_references'(A, N).
'agcr3_sub'([], _, []).
'agcr3_sub'([X|Xs], N0, [D|Ds]) :- D is X - N0, 'agcr3_sub'(Xs, N0, Ds).
'agcr3_d'(N0, Ns, R) :- 'agcr3_sub'(Ns, N0, Ds), R =.. [d|Ds].
"""

# (id, the body of t_<id>(R), swipl's answer)
const _AGCR3_CASES = [
    # aliasStream registers the alias; closing the stream gives it back
    (
        "a1",
        raw"'agcr3_mk'(a1, A), 'agcr3_rc'(A, N0), open_null_stream(S), set_stream(S, alias(A)), 'agcr3_rc'(A, N1), close(S), 'agcr3_rc'(A, N2), 'agcr3_d'(N0, [N1, N2], R)",
        "d(1,0)"
    ),
    # the file name: setting the same name again keeps one reference
    (
        "f1",
        raw"'agcr3_mk'(f1, A), 'agcr3_rc'(A, N0), open_null_stream(S), set_stream(S, file_name(A)), 'agcr3_rc'(A, N1), set_stream(S, file_name(A)), 'agcr3_rc'(A, N2), close(S), 'agcr3_rc'(A, N3), 'agcr3_d'(N0, [N1, N2, N3], R)",
        "d(1,1,0)"
    ),
    # the file name replaced: the old one is given back
    (
        "f2",
        raw"'agcr3_mk'(f2, A), 'agcr3_rc'(A, N0), 'agcr3_mk'(f2b, B), 'agcr3_rc'(B, M0), open_null_stream(S), set_stream(S, file_name(A)), set_stream(S, file_name(B)), 'agcr3_rc'(A, N1), 'agcr3_rc'(B, M1), close(S), 'agcr3_rc'(B, M2), D is N1 - N0, E1 is M1 - M0, E2 is M2 - M0, R = d(D, E1, E2)",
        "d(0,1,0)"
    ),
    # prompt/2: the new prompt is held until it is replaced
    (
        "p1",
        raw"'agcr3_mk'(p1, A), 'agcr3_rc'(A, N0), prompt(Old, A), 'agcr3_rc'(A, N1), prompt(_, Old), 'agcr3_rc'(A, N2), 'agcr3_d'(N0, [N1, N2], R)",
        "d(1,0)"
    ),
    # an input context holds its type until it is popped
    (
        "i1",
        raw"'agcr3_mk'(i1, A), 'agcr3_rc'(A, N0), '$push_input_context'(A), 'agcr3_rc'(A, N1), '$pop_input_context', 'agcr3_rc'(A, N2), 'agcr3_d'(N0, [N1, N2], R)",
        "d(1,0)"
    ),
    # a flag key is registered once
    (
        "g1",
        raw"'agcr3_mk'(g1, A), 'agcr3_rc'(A, N0), flag(A, _, x), 'agcr3_rc'(A, N1), flag(A, _, y), 'agcr3_rc'(A, N2), 'agcr3_d'(N0, [N1, N2], R)",
        "d(1,1)"
    ),
    # a flag value is given back when the flag takes a number
    (
        "g2",
        raw"'agcr3_mk'(g2, A), 'agcr3_rc'(A, N0), flag(agcr3_flag, _, A), 'agcr3_rc'(A, N1), flag(agcr3_flag, _, 0), 'agcr3_rc'(A, N2), 'agcr3_d'(N0, [N1, N2], R)",
        "d(1,0)"
    ),
    # a flag value replaced by another atom
    (
        "g3",
        raw"'agcr3_mk'(g3, A), 'agcr3_rc'(A, N0), 'agcr3_mk'(g3b, B), 'agcr3_rc'(B, M0), flag(agcr3_flag2, _, A), flag(agcr3_flag2, _, B), 'agcr3_rc'(A, N1), 'agcr3_rc'(B, M1), flag(agcr3_flag2, O, O), 'agcr3_rc'(B, M2), D is N1 - N0, E1 is M1 - M0, E2 is M2 - M0, R = d(D, E1, E2)",
        "d(0,1,1)"
    ),
    # nb_setval/2: the key stays after nb_delete/1, which releases the value
    (
        "v1",
        raw"'agcr3_mk'(v1, A), 'agcr3_rc'(A, N0), 'agcr3_mk'(v1k, K), 'agcr3_rc'(K, M0), nb_setval(K, A), 'agcr3_rc'(A, N1), 'agcr3_rc'(K, M1), nb_delete(K), 'agcr3_rc'(A, N2), 'agcr3_rc'(K, M2), D1 is N1 - N0, D2 is N2 - N0, E1 is M1 - M0, E2 is M2 - M0, R = d(D1, D2, E1, E2)",
        "d(1,0,1,1)"
    ),
    # an atom value overwritten by a number is given back; inside a compound it is not counted
    (
        "v2",
        raw"'agcr3_mk'(v2, A), 'agcr3_rc'(A, N0), nb_setval(agcr3_gv, A), 'agcr3_rc'(A, N1), nb_setval(agcr3_gv, f(A)), 'agcr3_rc'(A, N2), nb_setval(agcr3_gv, A), 'agcr3_rc'(A, N3), nb_setval(agcr3_gv, 0), 'agcr3_rc'(A, N4), 'agcr3_d'(N0, [N1, N2, N3, N4], R)",
        "d(1,0,1,0)"
    ),
    # b_setval/2 registers the key, not the value
    (
        "v3",
        raw"'agcr3_mk'(v3, A), 'agcr3_rc'(A, N0), 'agcr3_mk'(v3k, K), 'agcr3_rc'(K, M0), b_setval(K, A), 'agcr3_rc'(A, N1), 'agcr3_rc'(K, M1), D is N1 - N0, E is M1 - M0, R = d(D, E)",
        "d(0,1)"
    ),
    # op/3: a new operator record registers its name once and the record stays after removal
    (
        "o1",
        raw"'agcr3_mk'(o1, A), 'agcr3_rc'(A, N0), op(200, xfx, A), 'agcr3_rc'(A, N1), op(200, fy, A), 'agcr3_rc'(A, N2), op(0, xfx, A), op(0, fy, A), 'agcr3_rc'(A, N3), 'agcr3_d'(N0, [N1, N2, N3], R)",
        "d(1,1,1)"
    )
]

const _AGCR3_DRIVER = raw"""
row(N) :-
    G =.. [N, R],
    catch(( G -> true ; R = failed ), E, R = raised(E)),
    format("~w ~q~n", [N, R]).
run(File, Ns) :- consult(File), forall(member(N, Ns), row(N)).
"""

"The program and the cases as one file; the case predicates' names."
function _agcr3_file()::Tuple{String, Vector{String}}
    names = ["t_$(id)" for (id, _, _) in _AGCR3_CASES]
    text =
        _AGCR3_PROGRAM *
        join(["t_$(id)(R) :- $(body).\n" for (id, body, _) in _AGCR3_CASES])
    f = joinpath(mktempdir(), "@low@.pl")
    write(f, text)
    return f, names
end

"swipl's lines, or `nothing` when there is no swipl here."
function _agcr3_swipl(path::String, names::Vector{String})
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" && return nothing
    Sys.which("swipl") === nothing && return nothing
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _AGCR3_DRIVER * ":- initialization((run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q -f none -F none $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

"A `d(N,...)` answer as swipl writes it; anything else as the term shows."
function _agcr3_show(r::_AGCR3)::String
    (kind(r) === LK.VAR || kind(r) === LK.SYM || kind(r) === LK.GND) &&
        return sprint(show, r)
    name = sym_text(child(r, 1))
    name == "d" || return sprint(show, r)
    return "d(" * join([string(lk_value(child(r, i))) for i in 2:nchildren(r)], ",") * ")"
end

"The kernel's lines for `names` after consulting `path`."
function _agcr3_kernel(path::String, names::Vector{String})::Vector{String}
    gd = LK.PL_global_data{_AGCR3}()
    ld = LK.PL_local_data{_AGCR3}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    st === :ok || return ["load: " * sprint(show, ball)]
    out = String[]
    for name in names
        proc = LK.isCurrentProcedure(
            sym_key(lk_sym(_AGCR3, Symbol(name))), 1, LK.MODULE_user(gd)
        )
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, a + 1, mk_var(_AGCR3, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(out, "$name " * _agcr3_show(lk_answers(ld, (a:a)...)[1]))
        elseif rc == LK.PL_S_EXCEPTION
            push!(out, "$name exception")
        else
            push!(out, "$name failed")
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return out
end

@testset "S13AGCR3: the changes of the reference counts are swipl's" begin
    f, names = _agcr3_file()
    pins = ["t_$(id) $(pin)" for (id, _, pin) in _AGCR3_CASES]
    ours = _agcr3_kernel(f, names)
    @test length(ours) == length(pins) && !isempty(pins)
    for (k, p) in zip(ours, pins)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    live = _agcr3_swipl(f, names)
    if live === nothing
        @info "S13AGCR3 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        @test live == pins
    end
end
