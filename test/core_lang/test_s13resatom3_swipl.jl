# ORIGINAL: LK-ONLY — what a new thread takes from its creator, its debug mode and its OS name (S13RESATOM3)
# (pl-thread.c `start_thread`:2200-2205, `copy_local_data`:2262-2341, `get_cpuset`:2344-2381, `GCmain`:7203; swipl-devel 18168e629eab).
# test/core_lang/test_s13resatom3_swipl.jl
# The answers `want/2` of the program were taken from swipl 10.1.20 (the live check at the end runs the same file with swipl when it is on
# PATH). The settings no goal can read, and the names of pooled OS threads, are read off the records and /proc.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _NT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_nts(x) = lk_sym(_NT, Symbol(x))

const _NT_PROGRAM = raw"""
run(G, Opts, S) :- thread_create(G, Id, Opts), thread_join(Id, S).
vals([], []).
vals([F|T], [V|R]) :- current_prolog_flag(F, V), vals(T, R).
fl(Fs) :- vals(Fs, Vs), thread_exit(Vs).
res(exception(error(E, _)), F) :- !, functor(E, F, _).
res(X, X).
inc :- X = f(X, _), Y = f(Y, _), msort([X, Y], _).
c(1, S-S1) :- set_prolog_flag(incomparable, error), run(inc, [], S0), res(S0, S), set_prolog_flag(incomparable, arbitrary),
    run(inc, [], S1).
c(2, R) :- set_prolog_flag(max_answers_for_subgoal, 77), set_prolog_flag(max_table_subgoal_size, 55),
    set_prolog_flag(max_table_answer_size, 66), set_prolog_flag(max_table_subgoal_size_action, abstract),
    run(fl([max_answers_for_subgoal, max_table_subgoal_size, max_table_answer_size, max_table_subgoal_size_action,
            max_table_answer_size_action]), [], exited(R)).
c(3, A-B) :- run((set_prolog_flag(max_incomplete_subgoals, 5), fl([max_incomplete_subgoals])), [], exited(A)),
    ( current_prolog_flag(max_incomplete_subgoals, B) -> true ; B = none ).
c(4, R) :- set_prolog_flag(table_space, 12345678), run(fl([table_space]), [], exited(R)).
c(5, R) :- set_prolog_flag(debug, true), run(fl([debug]), [], exited(R)), set_prolog_flag(debug, false).
c(6, [A, B, C]) :- '$debug_thread_class'(foo, true, _, _), run(fl([debug]), [class(foo)], exited(A)),
    run(fl([debug]), [class(foo), debug(false)], exited(B)), run(fl([debug]), [], exited(C)),
    '$debug_thread_class'(foo, false, _, _).
aff(A, R) :- catch(run(true, [affinity(A)], R), error(R, _), true).
c(7, [A, B, C, D, E, F, G]) :- aff([0], A), aff([], B), aff([-1], C), aff([100000], D), aff([a], E), aff(foo, F), aff([0|a], G).
c(8, A-B) :- aff(_, A), aff([0|_], B).
c(9, E-S) :- catch(thread_create(true, _, [alias(rz), affinity([])]), error(E, _), true), run(true, [alias(rz)], S).
want(1, representation_error-true).
want(2, [77, 55, 66, abstract, error]).
want(3, [5]-none).
want(4, [12345678]).
want(5, [false]).
want(6, [[true], [true], [false]]).
want(7, [true, domain_error(cpu_affinity, []), domain_error(not_less_than_zero, -1), existence_error(cpu, 100000),
    type_error(integer, a), type_error(list, foo), type_error(list, a)]).
want(8, instantiation_error-instantiation_error).
want(9, domain_error(cpu_affinity, [])-true).
chk(N, Out) :- ( catch(c(N, R), error(E, _), R = raised(E)) -> true ; R = false ),
    want(N, W), ( R == W -> Out = ok ; Out = got(R) ).
"""
const _NT_N = 9

function _nt_file(extra::String)::String
    f = joinpath(mktempdir(), "s13resatom3.pl")
    write(f, _NT_PROGRAM * join(("t$n(R) :- chk($n, R).\n" for n in 1:_NT_N)) * extra)
    return f
end

function _nt_engine()
    gd = LK.PL_global_data{_NT}()
    ld = LK.PL_local_data{_NT}(gd)
    ld.GD = gd
    LK.TLD_set_LD(ld)
    return gd, ld
end

# the first answer of `name/1`: the answer is the atom `ok`
function _nt_ok(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(_nts(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return false
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_NT, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ok = false
    if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        ans = lk_answers(ld, (a:a)...)[1]
        ok = kind(ans) === SYM && sym_text(ans) == "ok"
        ok || println(stderr, "  ", name, " answered ", ans)
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return ok
end

@testset "R1 settings, debug mode and affinity option of a new thread, as swipl" begin
    gd, ld = _nt_engine()
    st, _ = LK.load_file!(gd, ld, _nt_file(""))
    @test st === :ok
    for n in 1:_NT_N
        @testset "case $n" begin
            @test _nt_ok(gd, ld, "t$n")
        end
    end
end

"A thread record as `thread_create/3` leaves it before its task runs: goal `true`, class `user`, the alias if one is given."
function _nt_created(gd, ld, alias::Union{Nothing, String})
    info = LK.alloc_thread(gd)
    e = info.thread_data::LK.PL_local_data{_NT}
    e.GD = gd
    if alias !== nothing
        @test LK.aliasThread!(ld, info.pl_tid, _nts("thread"), _nts(alias))
    end
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _nts("true"))
    info.goal = LK.PL_record(ld, t)
    info.module_ = LK.MODULE_user(gd).index
    LK.copy_local_data!(e, ld, LK.PL_thread_attr(), ld)
    info.class = LK.mk_sym(_NT, :user)
    LK._register_class!(gd, LK.mk_sym(_NT, :user))
    info.status = LK.PL_THREAD_CREATED
    return info, e
end

# copy_local_data (pl-thread.c:2289-2318): what no goal reads, and that the pool and the restraints are the thread's own
@testset "R2 copy_local_data!: tripwire, table space pool, restraints, table flags" begin
    gd, ld = _nt_engine()
    LK.PL_open_foreign_frame(ld)
    _, e0 = _nt_created(gd, ld, nothing)
    @test e0.tabling.node_pool === nothing                  # no pool: none is made
    ld.fli.string_buffers.tripwire = 33
    ld.table_flags_compile_threshold = 9
    ld.table_flags_drop_intermediate = 5
    ld.prolog_flag_incomparable_error = true
    pool = LK.new_alloc_pool("private_table_space", 4096)
    pool.size = 100
    ld.tabling.node_pool = pool
    fields = fieldnames(LK.tbl_restraint)
    r = ld.tabling.restraint
    for (i, f) in enumerate(fields)                         # ten different values: action, size, action, size, ...
        setfield!(r, f, isodd(i) ? _nts("act$i") : 100 + i)
    end
    info, e = _nt_created(gd, ld, nothing)
    @test e.fli.string_buffers.tripwire == 33
    @test e.table_flags_compile_threshold == 9 && e.table_flags_drop_intermediate == 5
    @test e.prolog_flag_incomparable_error
    p = e.tabling.node_pool
    @test p !== nothing && p !== pool
    @test p.name == "private_table_space" && p.limit == 4096 && p.size == 0
    q = e.tabling.restraint
    @test q !== r
    for (i, f) in enumerate(fields)
        v = getfield(q, f)
        @test isodd(i) ? sym_text(v) == "act$i" : v == 100 + i
    end
    q.max_scc_subgoals = 1
    @test r.max_scc_subgoals == 110                         # the thread's own record
end

_nt_comm(tid::Int)::String = chomp(read("/proc/self/task/$tid/comm", String))

"Run `f()` in a task that stays on the Julia thread `n`; the OS thread it ran on."
function _nt_on(f, n::Int)::Int
    os = Ref(0)
    task = Task() do
        os[] = Int(LK.gettid())
        f()
    end
    task.sticky = true
    ccall(:jl_set_task_tid, Cint, (Any, Cint), task, n - 1) == 1 ||
        error("the task was not placed")
    schedule(task)
    wait(task)
    return os[]
end
const _NT_THREADS = 1:(Threads.nthreads(:interactive) + Threads.nthreads(:default))

# The alias names the OS thread, cut to 15 bytes; swipl 10.1.20 answers "a_very_long_ali" for thread_create(G, _, [alias(a_very_long_alias_name)])
# where G reads /proc/self/task/<system_thread_id>/comm. DIVERGES: an OS thread of Julia's pool keeps the name after the thread ended, one without
# an alias leaves the name there was (swipl: the creator's, "swipl"), and the first thread of the process, whose name is the process's, is not renamed.
@testset "R3 start_thread names the OS thread after the alias" begin
    if !Sys.islinux()
        @info "S13RESATOM3 R3, R4 NOT RUN: /proc is Linux's"
    else
        gd, ld = _nt_engine()
        LK.PL_open_foreign_frame(ld)
        for n in _NT_THREADS
            old = Ref("")
            info, _ = _nt_created(gd, ld, "a$(n)_very_long_alias_name")
            os = _nt_on(n) do
                old[] = _nt_comm(Int(LK.gettid()))
                LK.start_thread(gd, info)
            end
            @test info.status == LK.PL_THREAD_SUCCEEDED && info.thread_data === nothing
            want = os == getpid() ? old[] : "a$(n)_very_long_alias_name"[1:15]
            @test _nt_comm(os) == want
            # without an alias: the name stays
            info, _ = _nt_created(gd, ld, nothing)
            os2 = _nt_on(() -> LK.start_thread(gd, info), n)
            @test os2 == os && info.status == LK.PL_THREAD_SUCCEEDED
            @test _nt_comm(os) == want
            _nt_on(() -> LK.set_os_thread_name_from_charp(old[]), n)
            @test _nt_comm(os) == old[]
        end
        @test LK._on_process_thread() == (Int(LK.gettid()) == getpid())
    end
end

# GCmain (pl-thread.c:7203): the name is set before the engine is attached; with no engine in the record of thread 1 the attach fails and
# the function ends there.
@testset "R4 GCmain names its OS thread gc" begin
    if Sys.islinux()
        gd = LK.PL_global_data{_NT}()
        main = gd.thread.infos[1]
        main === nothing || (main.thread_data = nothing)
        for n in _NT_THREADS
            old = Ref("")
            os = _nt_on(n) do
                old[] = _nt_comm(Int(LK.gettid()))
                LK.GCmain(gd)
            end
            @test _nt_comm(os) == (os == getpid() ? old[] : "gc")
            _nt_on(() -> LK.set_os_thread_name_from_charp(old[]), n)
        end
        @test gd.thread.gc_id == 0 && !gd.thread.gc_starting
    end
end

@testset "R5 the program's answers are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "S13RESATOM3 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        # without swipl the pins are all there is: the program holds the cases 1 to N, one clause `c(N, _)` or more each
        @test unique(parse(Int, m[1]) for m in eachmatch(r"^c\((\d+),"m, _NT_PROGRAM)) ==
            1:_NT_N
    else
        driver = ":- initialization((forall(between(1, $_NT_N, N), (chk(N, O), write(N-O), nl)), halt)).\n"
        out = read(
            pipeline(`$swipl -q -f none -F none $(_nt_file(driver))`; stderr=devnull),
            String
        )
        @test split(strip(out), '\n') == ["$n-ok" for n in 1:_NT_N]
    end
end
