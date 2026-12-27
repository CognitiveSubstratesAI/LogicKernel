# ORIGINAL: a LIVE differential of the atom references of tries, tabling and continuations (src/pl-trie.jl, src/pl-tabling.jl,
# src/pl-cont.jl) against swipl; upstream has no test of its own for them.
# test/core_lang/test_s13agcr4_swipl.jl — S13AGCR4: one row per holder, the change of `'$atom_references'/2` while held and after the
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
const _AGCR4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _AGCR4_PROGRAM = raw"""
'agcr4_mk'(S, A) :- atom_concat(s13agcr4_, S, A).
'agcr4_rc'(A, N) :- '$atom_references'(A, N).
'agcr4_sub'([], _, []).
'agcr4_sub'([X|Xs], N0, [D|Ds]) :- D is X - N0, 'agcr4_sub'(Xs, N0, Ds).
'agcr4_d'(N0, Ns, R) :- 'agcr4_sub'(Ns, N0, Ds), R =.. [d|Ds].
:- table agcr4_q/2.
agcr4_q(X, X).
agcr4_w :- shift(1), agcr4_y.
agcr4_y.
agcr4_k(A) :- shift(1), agcr4_y(A).
agcr4_y(_).
agcr4_clref(Cl) :- reset(agcr4_w, _, K), K = call_continuation([C|_]), arg(2, C, Cl).
"""

# (id, the body of t_<id>(R), swipl's answer)
const _AGCR4_CASES = [
    # a trie key: acquire_key at the node, release_key when the node goes
    (
        "k1",
        raw"'agcr4_mk'(k1, A), 'agcr4_rc'(A, N0), trie_new(T), trie_insert(T, f(A)), 'agcr4_rc'(A, N1), trie_delete(T, f(A), _), 'agcr4_rc'(A, N2), 'agcr4_d'(N0, [N1, N2], R)",
        "d(1,0)"
    ),
    # two nodes hold the same atom
    (
        "k2",
        raw"'agcr4_mk'(k2, A), 'agcr4_rc'(A, N0), trie_new(T), trie_insert(T, g(A, A)), 'agcr4_rc'(A, N1), trie_delete(T, g(A, A), _), 'agcr4_rc'(A, N2), 'agcr4_d'(N0, [N1, N2], R)",
        "d(2,0)"
    ),
    # a value: trie_insert/3 takes it, trie_update/3 gives the old one back
    (
        "v1",
        raw"'agcr4_mk'(v1, A), 'agcr4_rc'(A, N0), trie_new(T), trie_insert(T, k, A), 'agcr4_rc'(A, N1), trie_update(T, k, b), 'agcr4_rc'(A, N2), 'agcr4_d'(N0, [N1, N2], R)",
        "d(1,0)"
    ),
    # a value over a node that had none before, then the node deleted
    (
        "v2",
        raw"'agcr4_mk'(v2, A), 'agcr4_rc'(A, N0), trie_new(T), trie_insert(T, k, b), trie_update(T, k, A), 'agcr4_rc'(A, N1), trie_delete(T, k, _), 'agcr4_rc'(A, N2), 'agcr4_d'(N0, [N1, N2], R)",
        "d(1,0)"
    ),
    # key and value, released by trie_destroy/1
    (
        "d1",
        raw"'agcr4_mk'(d1, A), 'agcr4_rc'(A, N0), trie_new(T), trie_insert(T, f(A), A), 'agcr4_rc'(A, N1), trie_destroy(T), 'agcr4_rc'(A, N2), 'agcr4_d'(N0, [N1, N2], R)",
        "d(2,0)"
    ),
    # the compiled clause holds its atoms (register_trie_clause_atom); the key's own reference goes with the node
    (
        "c1",
        raw"'agcr4_mk'(c1, A), 'agcr4_rc'(A, N0), trie_new(T), trie_insert(T, f(A)), 'agcr4_rc'(A, N1), '$trie_compile'(T, _), 'agcr4_rc'(A, N2), trie_delete(T, f(A), _), 'agcr4_rc'(A, N3), 'agcr4_d'(N0, [N1, N2, N3], R)",
        "d(1,2,1)"
    ),
    # trie_new/1 gives back the lookup's reference on the trie's own atom
    (
        "s1",
        raw"trie_new(T), 'agcr4_rc'(T, N), R = d(N)",
        "d(0)"
    ),
    # a variant table holds the atom in the variant trie and in the answer trie
    (
        "t1",
        raw"'agcr4_mk'(t1, A), 'agcr4_rc'(A, N0), ( agcr4_q(A, _) -> true ), 'agcr4_rc'(A, N1), abolish_all_tables, 'agcr4_rc'(A, N2), 'agcr4_d'(N0, [N1, N2], R)",
        "d(2,0)"
    ),
    # the same through the second argument
    (
        "t2",
        raw"'agcr4_mk'(t2, A), 'agcr4_rc'(A, N0), ( agcr4_q(_, A) -> true ), 'agcr4_rc'(A, N1), abolish_all_tables, 'agcr4_rc'(A, N2), 'agcr4_d'(N0, [N1, N2], R)",
        "d(2,0)"
    ),
    # the atom inside a compound argument
    (
        "t3",
        raw"'agcr4_mk'(t3, A), 'agcr4_rc'(A, N0), ( agcr4_q(f(A), _) -> true ), 'agcr4_rc'(A, N1), abolish_all_tables, 'agcr4_rc'(A, N2), 'agcr4_d'(N0, [N1, N2], R)",
        "d(2,0)"
    ),
    # a continuation: put_environment gives back the reference of lookup_clref
    (
        "n1",
        raw"agcr4_clref(C1), 'agcr4_rc'(C1, N1), agcr4_clref(C2), 'agcr4_rc'(C2, N2), 'agcr4_rc'(C1, N3), R = d(N1, N2, N3)",
        "d(0,0,0)"
    ),
    # an atom in the environment of a continuation is a stack cell: not counted
    (
        "n2",
        raw"'agcr4_mk'(n2, A), 'agcr4_rc'(A, N0), reset(agcr4_k(A), _, _), 'agcr4_rc'(A, N1), 'agcr4_d'(N0, [N1], R)",
        "d(0)"
    )
]

const _AGCR4_DRIVER = raw"""
row(N) :-
    G =.. [N, R],
    catch(( G -> true ; R = failed ), E, R = raised(E)),
    format("~w ~q~n", [N, R]).
run(File, Ns) :- consult(File), forall(member(N, Ns), row(N)).
"""

"The program and the cases as one file; the case predicates' names."
function _agcr4_file()::Tuple{String, Vector{String}}
    names = ["t_$(id)" for (id, _, _) in _AGCR4_CASES]
    text =
        _AGCR4_PROGRAM *
        join(["t_$(id)(R) :- $(body).\n" for (id, body, _) in _AGCR4_CASES])
    f = joinpath(mktempdir(), "@low@.pl")
    write(f, text)
    return f, names
end

"swipl's lines, or `nothing` when there is no swipl here."
function _agcr4_swipl(path::String, names::Vector{String})
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" && return nothing
    Sys.which("swipl") === nothing && return nothing
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _AGCR4_DRIVER * ":- initialization((run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q -f none -F none $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

"A `d(N,...)` answer as swipl writes it; anything else as the term shows."
function _agcr4_show(r::_AGCR4)::String
    (kind(r) === LK.VAR || kind(r) === LK.SYM || kind(r) === LK.GND) &&
        return sprint(show, r)
    name = sym_text(child(r, 1))
    name == "d" || return sprint(show, r)
    return "d(" * join([string(lk_value(child(r, i))) for i in 2:nchildren(r)], ",") * ")"
end

"The kernel's lines for `names` after consulting `path`."
function _agcr4_kernel(path::String, names::Vector{String})::Vector{String}
    gd = LK.PL_global_data{_AGCR4}()
    ld = LK.PL_local_data{_AGCR4}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    st === :ok || return ["load: " * sprint(show, ball)]
    out = String[]
    for name in names
        proc = LK.isCurrentProcedure(
            sym_key(lk_sym(_AGCR4, Symbol(name))), 1, LK.MODULE_user(gd)
        )
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, a + 1, mk_var(_AGCR4, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(out, "$name " * _agcr4_show(lk_answers(ld, (a:a)...)[1]))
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

@testset "S13AGCR4: the changes of the reference counts are swipl's" begin
    f, names = _agcr4_file()
    pins = ["t_$(id) $(pin)" for (id, _, pin) in _AGCR4_CASES]
    ours = _agcr4_kernel(f, names)
    @test length(ours) == length(pins) && !isempty(pins)
    for (k, p) in zip(ours, pins)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    live = _agcr4_swipl(f, names)
    if live === nothing
        @info "S13AGCR4 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        @test live == pins
    end
end
