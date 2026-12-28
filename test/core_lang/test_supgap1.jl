# ORIGINAL: no upstream test file names these functions; pl-supervisor.c `setSupervisor`, `sizeof_supervisor`, `copySuperVisorCode` and pl-bag.c `cleanup_bags` are internal. The Prolog-level rows pin swipl 10.1.20's answers for the supervisors they run (`S_TRUSTME`, `S_STATIC`, `S_LIST`, `S_DYNAMIC`) and for findall/3's bags (flat, nested); the white-box rows are LK-only (swipl cannot show a supervisor).
# test/core_lang/test_supgap1.jl — pl-supervisor.c `setSupervisor` (src/pl-supervisor.jl `setSupervisor!`), `sizeof_supervisor`,
# `copySuperVisorCode` (`copySuperVisorCode!`, called by `chainPredicateSupervisor`); pl-bag.c `cleanup_bags`; the code under test.
#   * A PROGRAM consulted by the kernel's loader (evidence/SUPGAP1/probe_supervisors_prog.pl), the cases `t_<name>(R)` asked for every answer
#     (at most 50); swipl's driver (evidence/SUPGAP1/probe_supervisors.pl) prints the same lines. The pins are swipl 10.1.20's
#     (evidence/SUPGAP1/probe_supervisors.out); with `swipl` on PATH the live answers are compared with the pins too.
#   * UNVERIFIED on the kernel (nothing was compiled when this file was written): every kernel answer and every white-box row; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — supervisors and findall bags (src/pl-supervisor.jl, src/pl-bag.jl), built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_sgs(x) = lk_sym(_SG, Symbol(x))

"A term as the driver's `enc/1` writes it: `_` for a variable, atoms and numbers as `write/1`, a compound as `name(args)`."
function _sg_enc(t::_SG)::String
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
           join([_sg_enc(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

const _SG_PROGRAM = raw"""
:- dynamic sg_dyn/1.
sg_one(1).
sg_three(1). sg_three(2). sg_three(3).
sg_list([], nil).
sg_list([_|_], cons).
sg_dyn(7).
:- det(sg_det/1).
sg_det(1).
sg_det(2).
t_one(R) :- sg_one(R).
t_three(R) :- sg_three(R).
t_list(R) :- sg_list([a], A), sg_list([], B), R = r(A, B).
t_dyn(R) :- sg_dyn(R).
t_dyn2(R) :- assertz(sg_dyn(8)), sg_dyn(R).
t_count(R) :- findall(X, sg_three(X), L), length(L, R).
t_pairs(R) :- findall(X-Y, (sg_three(X), sg_three(Y), X < Y), L), length(L, R).
t_nest(R) :- findall(N, (sg_three(X), findall(Y, (sg_three(Y), Y > X), M), length(M, N)), L), L = [A, B, C], R = r(A, B, C).
"""

const _SG_NAMES = [
    "t_one", "t_three", "t_list", "t_dyn", "t_dyn2", "t_count", "t_pairs", "t_nest"
]

# swipl 10.1.20 (evidence/SUPGAP1/probe_supervisors.out)
const _SG_PINNED = String[
    "ok",
    "t_one t_one(1)",
    "t_three t_three(1) t_three(2) t_three(3)",
    "t_list t_list(r(cons,nil))",
    "t_dyn t_dyn(7)",
    "t_dyn2 t_dyn2(7) t_dyn2(8)",
    "t_count t_count(3)",
    "t_pairs t_pairs(3)",
    "t_nest t_nest(r(2,1,0))"
]

const _SG_DRIVER = raw"""
% SUPGAP1: swipl 10.1.20's answers for the program of test/core_lang/test_supgap1.jl (same driver as test_det_ssu_swipl.jl).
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
:- initialization((here(D), atom_concat(D, '/probe_supervisors_prog.pl', F),
                   fz_run(F, [t_one, t_three, t_list, t_dyn, t_dyn2, t_count, t_pairs, t_nest]), halt)).
"""

function _sg_file()::String
    f = joinpath(mktempdir(), "supgap1.pl")
    write(f, _SG_PROGRAM)
    return f
end

function _sg_load(path::String)
    gd = LK.PL_global_data{_SG}()
    ld = LK.PL_local_data{_SG}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    return gd, ld, (st === :ok ? "ok" : "exc " * _sg_enc(ball::_SG))
end

function _sg_def(gd, name::String, arity::Int=1)
    proc = LK.isCurrentProcedure(sym_key(_sgs(name)), arity, LK.MODULE_user(gd))
    @assert proc !== nothing
    return proc.definition
end

"The driver's line for `pred/1` (every answer, at most 50)."
function _sg_ask(gd, ld, pred::String)::String
    proc = LK.isCurrentProcedure(sym_key(_sgs(pred)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$pred undefined"
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_SG, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 50
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(
                sols, _sg_enc(mk_expr(_SG, _SG[_sgs(pred), lk_answers(ld, (a:a)...)...]))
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

"The kernel's lines (`ok` first) after consulting the program, and the database."
function _sg_kernel()
    gd, ld, st = _sg_load(_sg_file())
    out = [st]
    for name in _SG_NAMES
        push!(out, _sg_ask(gd, ld, name))
    end
    return out, gd, ld
end

"The answer part of a line (`t_id t_id(...)`): the same extractor for the kernel's lines and for the pins."
_sg_ans(line::String)::String = String(split(line, " "; limit=2)[2])

@testset "the supervisors and the bags answer as swipl's (t_* rows)" begin
    kl, gd, ld = _sg_kernel()
    @test length(kl) == length(_SG_PINNED) == length(_SG_NAMES) + 1
    for (k, p) in zip(kl, _SG_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    # the comparison can fail: one pinned line altered must not equal the kernel's lines (altered-text row)
    bad = copy(_SG_PINNED)
    bad[3] *= "x"
    @test kl != bad
    # both sides non-empty, through ONE extractor: the rows that have more than one answer
    ours_multi = [l for l in kl[2:end] if length(split(_sg_ans(l), " ")) > 1]
    pins_multi = [l for l in _SG_PINNED[2:end] if length(split(_sg_ans(l), " ")) > 1]
    @test length(ours_multi) == length(pins_multi) == 2          # t_three, t_dyn2
    # every findall/3 above closed its bag again (`$destroy_findall_bag`), the nested one included
    @test isempty(ld.bags)
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "SUPGAP1 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        # without swipl the pins are all there is: the load line `ok`, then one line per case, in order
        @test _SG_PINNED[1] == "ok"
        @test [first(split(l, " ")) for l in _SG_PINNED[2:end]] == _SG_NAMES
    else
        out = mktempdir() do d
            prog = joinpath(d, "probe_supervisors_prog.pl")
            write(prog, _SG_PROGRAM)
            f = joinpath(d, "probe_supervisors.pl")
            write(f, _SG_DRIVER)
            read(
                pipeline(
                    addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull
                ),
                String
            )
        end
        @test String.(split(chomp(out), '\n'; keepempty=false)) == _SG_PINNED
    end
end

@testset "supervisors installed by setDefaultSupervisor (pl-supervisor.c createSupervisor, LK-only)" begin
    gd, ld, st = _sg_load(_sg_file())
    @test st == "ok"
    one = _sg_def(gd, "sg_one")
    three = _sg_def(gd, "sg_three")
    lst = _sg_def(gd, "sg_list", 2)
    dyn = _sg_def(gd, "sg_dyn")
    det = _sg_def(gd, "sg_det")
    for d in (one, three, lst, dyn, det)
        @test LK.setDefaultSupervisor(gd, d)
    end
    @test one.codes == LK.code[LK.S_TRUSTME, LK.code(1)]
    @test length(one.codes_crefs) == 1
    @test three.codes === three.code_data.staticp
    @test lst.codes == LK.code[LK.S_LIST, LK.code(0), LK.code(1), LK.code(2)]   # arg 0, [] clause 1, [_|_] clause 2
    @test dyn.codes === dyn.code_data.dynamic
    # copySuperVisorCode!: the det/1 prefix and then the whole static block, `[S_DET, S_STATIC, I_EXIT]`
    @test det.codes == vcat(LK.code[LK.S_DET], det.code_data.staticp)
    @test det.codes == LK.code[LK.S_DET, LK.S_STATIC, LK.I_EXIT]
end

@testset "copySuperVisorCode!: appends the whole supervisor (pl-supervisor.c copySuperVisorCode)" begin
    gd, ld, st = _sg_load(_sg_file())
    cd = _sg_def(gd, "sg_three").code_data
    buf = LK.code[LK.S_DET]
    @test LK.copySuperVisorCode!(buf, cd.staticp) === nothing
    @test buf == LK.code[LK.S_DET, LK.S_STATIC, LK.I_EXIT]
    @test cd.staticp == LK.code[LK.S_STATIC, LK.I_EXIT]                  # the shared block is not changed
    LK.copySuperVisorCode!(buf, LK.code[LK.S_TRUSTME, LK.code(1)])
    @test buf == LK.code[LK.S_DET, LK.S_STATIC, LK.I_EXIT, LK.S_TRUSTME, LK.code(1)]
    emp = LK.code[]
    LK.copySuperVisorCode!(emp, cd.virgin)
    @test emp == LK.code[LK.S_VIRGIN, LK.I_EXIT]
    @test !(emp === cd.virgin)                                         # a copy, not the shared block
end

@testset "a thread that runs a replaced supervisor finds its clause references (S13PIN10)" begin
    # upstream's supervisor holds the references itself and lingers; here `supervisor_crefs` finds the table of the code
    gd, ld, st = _sg_load(_sg_file())
    one = _sg_def(gd, "sg_one")
    stop = Threads.Atomic{Bool}(false)
    readers = [
        Threads.@spawn begin
            bad = 0
            while !stop[]
                codes = one.codes
                if codes[1] == LK.S_TRUSTME
                    yield()                         # the time a thread is stopped between the call and the operand
                    refs = LK.supervisor_crefs(gd, one, codes)
                    bad += refs.codes !== codes || length(refs) != 1
                end
                yield()
            end
            bad
        end for _ in 1:3
    ]
    for _ in 1:500
        LK.setDefaultSupervisor(gd, one)
        yield()
        LK.freeCodesDefinition!(gd, one, true)
        yield()
    end
    stop[] = true
    @test fetch.(readers) == [0, 0, 0]
    # by hand: replaced twice, and each of the two is still found
    @test LK.setDefaultSupervisor(gd, one)
    c1, t1 = one.codes, one.codes_crefs
    LK.freeCodesDefinition!(gd, one, true)
    @test LK.supervisor_crefs(gd, one, c1) === t1
    @test LK.setDefaultSupervisor(gd, one)
    c2, t2 = one.codes, one.codes_crefs
    @test c2 !== c1 && t2 !== t1
    @test LK.setSupervisor!(gd, one, copy(c2), LK.ClauseRef{_SG}[t2[1], t2[1]]) === nothing
    @test LK.supervisor_crefs(gd, one, c1) === t1 && LK.supervisor_crefs(gd, one, c2) === t2
    LK.free_lingering!(one, LK.GEN_MAX, gd)         # no thread runs them any more: gone
    @test_throws ErrorException LK.supervisor_crefs(gd, one, c1)
end

@testset "setSupervisor!: keep the old code when equal, else install and re-decide (pl-supervisor.c setSupervisor)" begin
    gd, ld, st = _sg_load(_sg_file())
    one = _sg_def(gd, "sg_one")
    three = _sg_def(gd, "sg_three")
    @test LK.setDefaultSupervisor(gd, one)
    @test LK.setDefaultSupervisor(gd, three)
    # equal code and equal references: the installed supervisor stays, the new one is dropped
    old = one.codes
    oldrefs = one.codes_crefs
    codes2 = copy(old)
    refs2 = copy(oldrefs)
    one.impl_clauses.jiti_tried = 3                                     # the indexes are NOT re-decided when the code is equal
    @test LK.setSupervisor!(gd, one, codes2, refs2) === nothing
    @test one.impl_clauses.jiti_tried == 3
    @test one.codes === old && one.codes !== codes2
    @test one.codes_crefs === oldrefs && one.codes_crefs !== refs2
    # the same code over another clause reference is not equal
    cref3 = three.impl_clauses.first_clause
    @test cref3 !== nothing
    other = LK.ClauseRef{_SG}[cref3]
    @test !(oldrefs[1] === cref3)
    @test LK.setSupervisor!(gd, one, copy(old), other) === nothing
    @test one.codes_crefs.crefs === other && one.codes_crefs.codes === one.codes
    @test one.codes == old && one.codes !== old
    @test one.impl_clauses.jiti_tried == 0                              # re-decided: reconsiderIndexes!
    # a shared block equals only itself (pl-supervisor.c equalSupervisors): its copy replaces it, equal in value
    shared = three.codes
    @test shared === three.code_data.staticp
    three.impl_clauses.jiti_tried = 5
    three.impl_clauses.fixed_indexes = true
    @test LK.setSupervisor!(gd, three, copy(shared), copy(three.codes_crefs)) === nothing
    @test three.impl_clauses.jiti_tried == 0 && !three.impl_clauses.fixed_indexes
    @test three.codes == shared && three.codes !== shared
    # and the shared block itself over itself is kept
    @test LK.setSupervisor!(gd, three, three.codes, three.codes_crefs) === nothing
    codes = LK.code[LK.S_TRUSTME, LK.code(1)]
    refs = LK.ClauseRef{_SG}[cref3]
    @test LK.setSupervisor!(gd, three, codes, refs) === nothing
    @test three.codes === codes && three.codes_crefs.crefs === refs
    # and back to what the predicate needs
    @test LK.setDefaultSupervisor(gd, three)
    @test three.codes === three.code_data.staticp
end

@testset "sizeof_supervisor: 0 for a shared block, the code words times 8 otherwise (pl-supervisor.c)" begin
    gd, ld, st = _sg_load(_sg_file())
    cd = _sg_def(gd, "sg_three").code_data
    for f in (
        :exit, :virgin, :undef, :dynamic, :incr_dynamic, :thread_local, :multifile,
        :staticp, :wrapper, :trie_gen
    )
        @test LK.sizeof_supervisor(cd, getfield(cd, f)) == 0
    end
    @test LK.sizeof_supervisor(cd, LK.code[LK.S_TRUSTME, LK.code(1)]) == 16
    @test LK.sizeof_supervisor(
        cd, LK.code[LK.S_LIST, LK.code(0), LK.code(1), LK.code(2)]
    ) == 32
    @test LK.sizeof_supervisor(cd, LK.code[LK.S_DET, LK.S_STATIC, LK.I_EXIT]) ==
        3 * sizeof(LK.code)
    # a shared block's copy is not shared: it is counted
    @test LK.sizeof_supervisor(cd, copy(cd.staticp)) == 16
    one = _sg_def(gd, "sg_one")
    @test LK.setDefaultSupervisor(gd, one)
    @test LK.sizeof_supervisor(cd, one.codes) == 8 * length(one.codes)
end

@testset "supervisorLength: the vector's length for an own block, the walk to I_EXIT for a shared one (pl-supervisor.c)" begin
    gd, ld, st = _sg_load(_sg_file())
    cd = _sg_def(gd, "sg_three").code_data
    @test LK.supervisorLength(gd, cd, cd.exit) == 1  # [I_EXIT, I_EXIT]: the first I_EXIT is word 1
    @test LK.supervisorLength(gd, cd, cd.staticp) == 2               # [S_STATIC, I_EXIT]
    @test LK.supervisorLength(gd, cd, copy(cd.staticp)) == 2  # a copy is not shared: its vector's length
    @test LK.supervisorLength(gd, cd, LK.code[LK.S_TRUSTME, LK.code(1)]) == 2
    @test LK.supervisorLength(
        gd, cd, LK.code[LK.S_LIST, LK.code(0), LK.code(1), LK.code(2)]
    ) == 4
end

@testset "cleanup_bags: drops the thread's findall bags (pl-bag.c)" begin
    gd = LK.PL_global_data{_SG}()
    ld = LK.PL_local_data{_SG}(gd)
    @test isempty(ld.bags)
    @test LK.cleanup_bags(ld) === nothing                                 # nothing to drop: not an error
    push!(ld.bags, LK.findall_bag{_SG}(LK.FINDALL_MAGIC, false, 0, 0, 0, LK.record{_SG}[]))
    push!(ld.bags, LK.findall_bag{_SG}(LK.FINDALL_MAGIC, true, 3, 3, 9, LK.record{_SG}[]))
    @test length(ld.bags) == 2
    @test LK.current_bag(ld) === ld.bags[1]                               # the top one is suspended
    @test LK.cleanup_bags(ld) === nothing
    @test isempty(ld.bags)
    @test LK.current_bag(ld) === nothing
    # a bag opened afterwards works as the first one: the state is fresh
    fresh = LK.findall_bag{_SG}(LK.FINDALL_MAGIC, false, 0, 0, 0, LK.record{_SG}[])
    push!(ld.bags, fresh)
    @test LK.current_bag(ld) === fresh
end

"The clause part of `sizeof_predicate` (pl-proc.c sizeof_predicate, the kernel's count: 8 bytes a word), summed here from the clause list."
function _sg_clause_bytes(d)::Int
    n = 0
    c = d.impl_clauses.first_clause
    while c !== nothing
        n += 8 * (LK.sizeofClause(length(c.clause.codes)) + LK.SIZEOF_CREF_CLAUSE)
        c = c.next
    end
    return n
end

@testset "WIRE1: sizeof_predicate counts the supervisor through sizeof_supervisor (pl-proc.c sizeof_predicate, LK-only)" begin
    gd, ld, st = _sg_load(_sg_file())
    @test st == "ok"
    one = _sg_def(gd, "sg_one")
    three = _sg_def(gd, "sg_three")
    dyn = _sg_def(gd, "sg_dyn")
    lst = _sg_def(gd, "sg_list", 2)
    for d in (one, three, dyn, lst)
        @test LK.setDefaultSupervisor(gd, d)
    end
    # a shared block (static, dynamic) is 0 bytes: the predicate is its definition (152 bytes in 11.1.0, 128 in 10.1.20) and its clauses
    # (swipl, predicate_property(P, size(S)) of three facts and of one: 488 and 280 in 11.1.0, 464 and 256 in 10.1.20)
    @test three.codes === three.code_data.staticp
    @test LK.sizeof_predicate(three) == 152 + _sg_clause_bytes(three) > 152
    @test dyn.codes === dyn.code_data.dynamic
    @test LK.sizeof_predicate(dyn) == 152 + _sg_clause_bytes(dyn) > 152
    # a block of its own is its words times 8: [S_TRUSTME, 1] is 16, [S_LIST, 0, 1, 2] is 32
    @test LK.sizeof_predicate(one) == 152 + 16 + _sg_clause_bytes(one)
    @test LK.sizeof_predicate(lst) == 152 + 32 + _sg_clause_bytes(lst)
    # a copy of the static block is not shared: counted
    @test LK.sizeof_supervisor(three.code_data, copy(three.codes)) == 16
end

const _SG_WRAP_PROGRAM = raw"""
sg_w(1).
sg_w(2).
sg_w(3).
sg_wrap(ok) :- wrap_predicate(sg_w(_), n1, W, W).
"""

@testset "WIRE1: '\$c_wrap_predicate' installs the wrapper through setSupervisor! (pl-wrap.c:390, LK-only)" begin
    f = joinpath(mktempdir(), "supgap1w.pl")
    write(f, _SG_WRAP_PROGRAM)
    gd, ld, st = _sg_load(f)
    @test st == "ok"
    d = _sg_def(gd, "sg_w")
    @test LK.setDefaultSupervisor(gd, d)
    plain = d.codes
    @test plain === d.code_data.staticp
    d.impl_clauses.jiti_tried = 4                                       # decisions cached on the predicate
    d.impl_clauses.fixed_indexes = true
    @test _sg_ask(gd, ld, "sg_wrap") == "sg_wrap sg_wrap(ok)"
    # setSupervisor! ran: the virgin block never equals the wrapper, so reconsiderIndexes! cleared the decisions (pl-supervisor.c setSupervisor)
    @test d.impl_clauses.jiti_tried == 0 && !d.impl_clauses.fixed_indexes
    @test d.codes !== d.code_data.virgin && d.codes !== plain
    i = LK.skipWrapperPrefix(nothing, d.codes)
    @test LK.isCallWrapper(d.codes[i])
    @test length(d.codes) == 4 && length(d.codes_crefs) == 1              # allocCodes(4), the wrapper clause
    # the wrapper supervisor is a block of its own: 4 words, 32 bytes, counted by sizeof_predicate
    @test LK.sizeof_supervisor(d.code_data, d.codes) == 32
    @test LK.sizeof_predicate(d) == 152 + 32 + _sg_clause_bytes(d)
    # the closure holds what the predicate had: the shared static block and its (empty) table
    c = LK.closure_of_word(gd, d.codes[i + 2])
    @test c.supervisor === plain
    # the wrapped predicate still answers
    @test _sg_ask(gd, ld, "sg_w") == "sg_w sg_w(1) sg_w(2) sg_w(3)"
end

const _SG_REMOVED_PROGRAM = raw"""
sg_x(1).
sg_xwrap(ok) :- wrap_predicate(sg_x(_), n1, W, W).
sg_xunwrap(ok) :- unwrap_predicate(sg_x/1, n1).
"""

@testset "a thread in a wrapped supervisor finds its clause references after the wrapper was removed (S13RULE1E)" begin
    # upstream's operand is the reference itself, so the thread runs on; here the table is found through the removed wrapper's
    # supervisor, which lingers on the predicate and holds the closure
    f = joinpath(mktempdir(), "supgap1x.pl")
    write(f, _SG_REMOVED_PROGRAM)
    gd, ld, st = _sg_load(f)
    @test st == "ok"
    d = _sg_def(gd, "sg_x")
    @test _sg_ask(gd, ld, "sg_xwrap") == "sg_xwrap sg_xwrap(ok)"
    @test _sg_ask(gd, ld, "sg_x") == "sg_x sg_x(1)"                       # S_WRAP made the supervisor
    c = LK.closure_of_word(gd, d.codes[LK.skipWrapperPrefix(gd, d.codes) + 2])
    codes, table = LK.installed_supervisor(c)
    @test codes === c.supervisor && codes[1] == LK.S_TRUSTME && length(table) == 1
    LK.freeCodesDefinition!(gd, d, true)                                  # a change of the wrapped predicate
    @test c.supervisor === d.code_data.virgin
    @test LK.supervisor_crefs(gd, d, codes) === table                     # it lingers on the closure's copy
    @test _sg_ask(gd, ld, "sg_xunwrap") == "sg_xunwrap sg_xunwrap(ok)"
    @test !LK.isCallWrapper(d.codes[LK.skipWrapperPrefix(gd, d.codes)])
    @test LK.supervisor_crefs(gd, d, codes) === table                     # no wrapper of the chain names the closure any more
    LK.free_lingering!(d, LK.GEN_MAX, gd, ld)                             # no thread runs it any more: gone
    @test_throws ErrorException LK.supervisor_crefs(gd, d, codes)
end

@testset "installed_supervisor: code and side table are of one supervisor (S13RULE1E)" begin
    gd, ld, st = _sg_load(_sg_file())
    one = _sg_def(gd, "sg_one")
    @test LK.setDefaultSupervisor(gd, one)
    @test LK.installed_supervisor(one) === (one.codes, one.codes_crefs)
    # the lock is the database's
    @test one.code_data.supervisor_lock !==
        LK.PL_global_data{typeof(gd).parameters[1]}().code_data.supervisor_lock
    lock(one.code_data.supervisor_lock)                                   # a writer between its two stores
    reader = try
        one.codes_crefs = LK.supervisor_table(copy(one.codes), one.codes_crefs.crefs)
        t = Threads.@spawn LK.installed_supervisor(one)
        @test timedwait(() -> istaskdone(t), 0.3) === :timed_out          # it does not answer the old code with the new table
        one.codes = one.codes_crefs.codes
        t
    finally
        unlock(one.code_data.supervisor_lock)
    end
    @test fetch(reader) === (one.codes, one.codes_crefs)
    # a shared block reads no table: no wait
    LK.freeCodesDefinition!(gd, one, true)
    @test LK.installed_supervisor(one)[1] === one.code_data.virgin
end
