# ORIGINAL: a LIVE differential of current_prolog_flag/2 and '$current_prolog_flag'/5 (pl-prologflag.c; R2 F1a, audit D-0149, design evidence/r2/design/flags_rest.md D1-D6, §5, §6)
# test/core_lang/test_prolog_flag_swipl.jl — the read side of the Prolog flags against swipl at the pin, through a PROGRAM (the pattern
# of test/db/test_retract_swipl.jl): test_prolog_flag_swipl.pl holds the rows, each a predicate `t_<id>(R)`; the kernel consults it and
# enumerates every solution of every row, swipl does the same through a driver, and the answers are compared as lines.
# test_prolog_flag_swipl.out is swipl's output for those rows, kept beside the program (the test fails when swipl's answers move, and
# says how to write it again). EVERY expected value is swipl's own answer: the rows are questions. What is hand-written, each with its
# reason:
#   * the pinned list of the flags swipl has and the kernel has not, each naming its unported family (the key set itself is read
#     from both systems), and `threads` and `gc_thread`, whose answers are swipl's (asked live next to them);
#   * the white-box rows of the table (a flag created during an enumeration, a deleted flag, a mask bit), which no swipl predicate
#     reaches, and the C interface (`PL_record`/`PL_recorded`, `PL_get_prolog_flag`, `PL_current_prolog_flag`);
#   * the scope argument: an explicit `local` scope fails (upstream's fix 1412ce49, pl-prologflag.c: no thread-local table, no
#     enumerator) and `global` walks the global table. swipl 10.1.19 (the oracle, without the fix) gives no answer to the first;
#     the kernel's answers are pinned without swipl's.
# After EVERY row the pool of current_prolog_flag/2's states is empty again (`live_states`, D-0136 Q8): a missing FRG_CUTTED (a cut, an
# exception, a query closed with a state live) shows as a count, named by its row.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

const _PL_FILE = joinpath(@__DIR__, "test_prolog_flag_swipl.pl")
const _OUT_FILE = joinpath(@__DIR__, "test_prolog_flag_swipl.out")

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function enc(t::_TL, seen::Vector{UInt64}=UInt64[])::String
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

# every solution of `proc` called with `args`, the arguments read back; `each(i)` runs after the i-th answer is read (a hook for the
# white-box rows); false as the second result when the query ended on an exception
function run_query(
    gd, ld, proc, args::Vector{_TL}; limit::Int=500, each=(i -> nothing)
)::Tuple{Vector{Vector{_TL}}, Bool}
    n = length(args)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, n)
    pvm = LK.PutVarMap()
    for (i, t) in enumerate(args)
        LK.putSlotValue!(ld, a + i, t, pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    sols = Vector{_TL}[]
    ok = true
    while length(sols) < limit
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(sols, lk_answers(ld, (a:(a + n - 1))...))
            each(length(sols))
            rc == LK.PL_S_LAST && break
        elseif rc == LK.PL_S_EXCEPTION
            ok = false
            break
        else
            break
        end
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return sols, ok
end

_vars(n) = _TL[mk_var(_TL, LK.fresh_var_keys!(1)) for _ in 1:n]

"The kernel's lines for the rows `names` (and the live states after each), after `post(gd, ld)` ran: as swipl's driver prints them."
function kernel_run(
    path::String, names::Vector{String}; post=(gd, ld) -> nothing, limit::Int=400
)::Tuple{Vector{String}, Vector{Int}}
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::_TL)]
    post(gd, ld)
    lives = Int[]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols, ok = run_query(gd, ld, proc, _vars(1); limit=limit)
        parts = String[
            try
                enc(mk_expr(_TL, _TL[_tls(name), s[1]]))
            catch e
                "export-error " * first(sprint(showerror, e), 80)
            end for s in sols
        ]
        ok || push!(parts, "exception")
        push!(out, join([name; parts], " "))
        push!(lives, LK.live_states(ld))
    end
    return out, lives
end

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
    catch(findnsols(400, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns, Post) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    call(Post),
    forall(member(N, Ns), fz_pred(N)).
"""

"swipl's lines for the rows `names` of `path`, after the goal `post` ran (the file is consulted first)."
function swipl_lines(
    path::String, names::Vector{String}; post::String="true"
)::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "], ($post)), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

"The names of the rows of a program: its `t_<id>(` clause heads, in order of appearance."
function row_names(path::String)::Vector{String}
    return unique(
        String[m.captures[1] for m in eachmatch(r"^(t_[a-z0-9_]+)\("m, read(path, String))]
    )
end

# the line a row prints with the one answer `ans` (an `R`): `t_x t_x(R)`
rowline(name::String, ans::_TL) = name * " " * enc(mk_expr(_TL, _TL[_tls(name), ans]))
_r(parts...) = mk_expr(_TL, vcat(_tls("r"), _TL[p isa String ? _tls(p) : p for p in parts]))

const _SWIPL = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
_SWIPL === nothing &&
    @info "FLAG DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."

# the keys of the flags `swipl -q` has, as `current_prolog_flag/2` enumerates them
function swipl_keys()::Vector{String}
    f = joinpath(mktempdir(), "keys.pl")
    write(
        f, ":- initialization((forall(current_prolog_flag(K, _), (write(K), nl)), halt)).\n"
    )
    return sort(
        String.(
            split(
                read(pipeline(`swipl -q $f`; stderr=devnull), String), '\n'; keepempty=false
            )
        )
    )
end

# the keys the kernel enumerates (query_answers: every answer of current_prolog_flag(K, V))
function kernel_keys(ld)::Vector{String}
    goal = mk_expr(
        _TL,
        _TL[_tls("current_prolog_flag"), lk_var(_TL, UInt64(1)), lk_var(_TL, UInt64(2))]
    )
    return sort(String[String(sym_text(child(a, 2))) for a in LK.query_answers(ld, goal)])
end

# THE PINNED DIFFERENCE (design §6 F1): every flag swipl 10.1.19 has that the kernel has not, with the family it belongs to — and
# the entry that goes when the family is ported (a re-check trigger, not a list to extend). A build-feature flag is absent
# because the kernel answers as upstream's build WITHOUT the feature (audit D-0151 item 6; the `#ifdef`s, pl-prologflag.c
# :2589-2625, are cited in src/os/pl-prologflag.jl). `shared_object_extension`, `libswipl` and `version_git` are defined since R2 F1c (the boot reads them). `home` is defined (the kernel's own value, a machine flag of the program).
const _BOOT_PL = "boot/toplevel.pl creates it inside '\$initialise' (set_toplevel :547, init_debug_flags :549), which the booted template does not run (src/pl-qlf.jl boot_global_data); a PL_initialise!d database has it (test_s13flg2_swipl.jl)"
const _SCRIPT_PL = "boot/toplevel.pl sets it only while a script file starts the toplevel (win_associated_files, :472)"
const _REPL_PL = "boot/toplevel.pl sets it only in a thread's start and in the query loop (:282, :1222-1225)"
const _TOOLCHAIN = "pl-prologflag.c:2594: boot/syspred.pl and library(shlib) take their branch for static extensions, the kernel's packages, from its absence"
const _RCDB = "pl-init.c:1611, the path of the resource database: the kernel opens none (openResourceDB is written and called by nothing)"
# Since LB4 b2 the kernel is the booted copy, and twelve of the flags the boot files create left this list: compile_meta_arguments,
# debug_term_position, debugger_goal_links, emulated_dialect, file_search_cache_time, message_context, message_language, qcompile,
# query_debug_settings, toplevel_mode, warn_autoload, xref.
const PINNED_ONLY_SWIPL = Dict{String, String}(
    "answer_write_options" => _BOOT_PL,
    "associated_file" => _SCRIPT_PL,
    "debugger_write_options" => _BOOT_PL,
    "open_shared_object" => _TOOLCHAIN,
    "print_write_options" => _BOOT_PL,
    "prompt_alternatives_on" => _BOOT_PL,
    "resource_database" => _RCDB,
    "toplevel_extra_white_line" => _BOOT_PL,
    "toplevel_goal" => _BOOT_PL,
    "toplevel_list_wfs_residual_program" => _BOOT_PL,
    "toplevel_print_factorized" => _BOOT_PL,
    "toplevel_residue_vars" => _BOOT_PL,
    "toplevel_thread" => _REPL_PL
)

# KNOWN DIFFERENCE (step S13G1B removes it): the default of `agc_margin` is 10000 in swipl and 0 here, no atom collection starts by itself.
# The key and the start of its answer as the program writes them; the .out beside the program stays swipl's.
const _PF_AGC_MARGIN = "a[97,103,99,95,109,97,114,103,105,110],c[114]/3("
# KNOWN DIFFERENCE (the sync to af9e2e7e removes it): a word has 8 mask bits here, as at af9e2e7e (pl-data.h:167 LMASK_BITS), and 7 in the swipl
# of the pin 18168e629eab (pl-data.h:152), so a tagged integer has one bit less.
const _PF_TAGGED = (
    "(i72057594037927935," => "(i36028797018963967,",      # max_tagged_integer
    "(i-72057594037927936," => "(i-36028797018963968,"     # min_tagged_integer
)
"The kernel's line for swipl's line `l`: the same, but for the default of `agc_margin` and the range of the tagged integers."
_pf_kernel_line(l::AbstractString)::String =
    replace(l, _PF_AGC_MARGIN * "i10000," => _PF_AGC_MARGIN * "i0,", _PF_TAGGED...)

@testset "current_prolog_flag/2, '\$current_prolog_flag'/5 == live swipl, through a program; no state leaked" begin
    if _SWIPL === nothing
        @test true
    else
        names = row_names(_PL_FILE)
        sw = swipl_lines(_PL_FILE, names)
        kl, lives = kernel_run(_PL_FILE, names)
        @test length(sw) == length(names) + 1 && sw[1] == "ok"
        @test length(kl) == length(sw) && kl[1] == "ok"
        for i in eachindex(names)
            @test (names[i], kl[i + 1]) == (names[i], _pf_kernel_line(sw[i + 1]))
        end
        @test count(l -> _pf_kernel_line(l) != l, sw) == 1              # in t_defaults only
        # not a vacuous agreement: swipl's own lines hold the kinds of answer the rows ask for (one extractor, on swipl's lines)
        @test count(l -> startswith(l, "t_defaults "), sw) == 1
        @test length(first(filter(l -> startswith(l, "t_defaults "), sw))) > 5000               # one answer per portable flag
        @test count(l -> occursin("114,114,111,114", l), sw) >= 4       # an `…rror` atom: type_error(atom, …), domain_error(scope, …)
        @test any(l -> startswith(l, "t_count ") && endswith(l, "(i113)"), sw)
        @test any(l -> startswith(l, "t_e04 ") && endswith(l, "(a[110,111])"), sw)               # a flag that is not there: `no`
        @test length(lives) == length(names)
        for (i, n) in enumerate(lives)
            @test (names[i], n) == (names[i], 0)
        end
        # the .out beside the program is swipl's output for it: write it again with LOGICKERNEL_WRITE_OUT=1 after a sync
        if get(ENV, "LOGICKERNEL_WRITE_OUT", "") == "1"
            write(_OUT_FILE, join(sw, '\n') * "\n")
        end
        @test sw == String.(split(chomp(read(_OUT_FILE, String)), '\n'; keepempty=false))
    end
end

@testset "the key set: swipl's less the pinned families == the kernel's; no flag the kernel alone has" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    ours = kernel_keys(ld)
    @test !isempty(ours) && issorted(ours) && allunique(ours)
    @test all(v -> !isempty(v), values(PINNED_ONLY_SWIPL))
    if _SWIPL === nothing
        @test true
    else
        theirs = swipl_keys()
        @test !isempty(theirs) && allunique(theirs)
        # the pinned list is exactly the difference, both ways (a flag ported, or a flag swipl added, fails here)
        @test sort(collect(setdiff(Set(theirs), Set(ours)))) ==
            sort(collect(keys(PINNED_ONLY_SWIPL)))
        @test isempty(setdiff(Set(ours), Set(theirs)))
        # `threads` and `gc_thread` are in both sets (their values: the testset "threads and gc_thread")
        @test "threads" in ours && "gc_thread" in ours
        # the flags that exist and answer nothing: swipl's table holds them too, so neither enumerates them
        for k in (
            "break_level", "max_rational_size", "max_integer_size",
            "max_table_subgoal_size",
            "max_table_answer_size", "max_answers_for_subgoal",
            "max_incomplete_subgoals", "max_scc_subgoals"
        )
            @test !(k in ours) && !(k in theirs)
            @test LK.current_prolog_flag(gd, k) !== nothing        # …but they are defined
        end
        # PIN1-I5 (DEFKILL3): the generic reader never reads `f.i` of a restraint flag (pl-prologflag.jl:471 answers from the restraint
        # record first, as pl-prologflag.c:2127), so the start value is read off the flag: setPrologFlag(.., -1), pl-tabling.c:12705-12712
        # (kernel src/os/pl-prologflag.jl:1938-1945).
        for k in (
            "max_table_subgoal_size", "max_table_answer_size", "max_answers_for_subgoal",
            "max_incomplete_subgoals", "max_scc_subgoals"
        )
            @test LK.current_prolog_flag(gd, k).i == -1
        end
    end
end

# `threads` (= !nothreads, writable) and `gc_thread` (pl-prologflag.c:2616-2623): the kernel's lines are swipl's. Turning
# `threads` off calls enableThreads: thread_create/3 is refused while it is off, and it cannot be turned off while a second
# thread is alive. The off case of the flag is reached by set_prolog_flag/2.
@testset "threads and gc_thread == live swipl" begin
    prog = joinpath(mktempdir(), "th.pl")
    write(
        prog,
        """
t_th1(r(V, A, T)) :- '\$current_prolog_flag'(threads, V, _, A, T).
t_th2(r(V, A, T)) :- '\$current_prolog_flag'(gc_thread, V, _, A, T).
t_th3(R) :- ( current_prolog_flag(threads, true) -> R = yes ; R = no ).
t_th4(R) :- ( current_prolog_flag(threads, false) -> R = yes ; R = no ).
t_th5(R) :- set_prolog_flag(threads, false), ( current_prolog_flag(threads, false) -> A = yes ; A = no ), catch(thread_create(true, _, []), error(permission_error(X, Y, _), _), true), set_prolog_flag(threads, true), ( A == yes, X == create, Y == thread -> R = yes ; R = no ).
t_th6(R) :- message_queue_create(Q), thread_create(thread_get_message(Q, done), I, []), catch(set_prolog_flag(threads, false), error(permission_error(X, Y, Z), _), true), thread_send_message(Q, done), thread_join(I), ( X-Y-Z == modify-flag-threads, current_prolog_flag(threads, true) -> R = yes ; R = no ).
t_th7(R) :- set_prolog_flag(gc_thread, false), ( current_prolog_flag(gc_thread, false) -> A = yes ; A = no ), set_prolog_flag(gc_thread, true), ( A == yes, current_prolog_flag(gc_thread, true) -> R = yes ; R = no ).
t_th8(R) :- catch(set_prolog_flag(threads, foo), error(type_error(T, _), _), true), ( T == bool -> R = yes ; R = no ).
"""
    )
    names = ["t_th$i" for i in 1:8]
    kl, lives = kernel_run(prog, names)
    ours_expected = [
        "ok",
        rowline("t_th1", _r("true", "write", "boolean")),
        rowline("t_th2", _r("true", "write", "boolean")),
        rowline("t_th3", _tls("yes")),
        rowline("t_th4", _tls("no")),
        rowline("t_th5", _tls("yes")),
        rowline("t_th6", _tls("yes")),
        rowline("t_th7", _tls("yes")),
        rowline("t_th8", _tls("yes"))
    ]
    @test kl == ours_expected
    @test all(==(0), lives)
    if _SWIPL !== nothing
        @test swipl_lines(prog, names) == ours_expected
    end
end

# `shared_table_space` and `system_thread_id` (pl-prologflag.c `#ifdef O_PLMT`): defined, read and set as swipl's. The thread
# id is a machine value, so the rows ask its access, its type and that it is the calling thread's own.
@testset "shared_table_space and system_thread_id == live swipl" begin
    prog = joinpath(mktempdir(), "o.pl")
    write(
        prog,
        """
t_o1(r(A,T)) :- '\$current_prolog_flag'(system_thread_id, V, _, A, T), integer(V).
t_o2(R) :- ( current_prolog_flag(system_thread_id, V), thread_self(M), thread_property(M, system_thread_id(S)), V == S -> R = yes ; R = no ).
t_o3(R) :- catch((set_prolog_flag(system_thread_id, 1), R = yes), error(E, _), R = E).
t_o4(r(V,A,T)) :- '\$current_prolog_flag'(shared_table_space, V, _, A, T).
t_o5(V-W) :- current_prolog_flag(shared_table_space, O), set_prolog_flag(shared_table_space, 1000000), current_prolog_flag(shared_table_space, V), set_prolog_flag(shared_table_space, O), current_prolog_flag(shared_table_space, W).
t_o6(R) :- catch((set_prolog_flag(shared_table_space, -1), R = yes), error(E, _), R = E).
"""
    )
    names = ["t_o1", "t_o2", "t_o3", "t_o4", "t_o5", "t_o6"]
    kl, lives = kernel_run(prog, names)
    @test length(kl) == length(names) + 1 && kl[1] == "ok"
    @test kl[3] == rowline("t_o2", _tls("yes"))
    @test all(==(0), lives)
    if _SWIPL !== nothing
        sw = swipl_lines(prog, names)
        @test length(sw) == length(names) + 1
        @test kl == sw
    end
end

# statistics/2 `threads`, `threads_created`, `threads_peak` (pl-prims.c:6241-6258): upstream's counters, before and after one
# thread is created and joined (the peak is 0 until a second thread is made: the main thread does not set it).
@testset "statistics/2 of the thread counters == live swipl" begin
    prog = joinpath(mktempdir(), "c.pl")
    write(
        prog,
        """
t_c1(A-B-C) :- statistics(threads, A), statistics(threads_created, B), statistics(threads_peak, C).
t_c2(R) :- statistics(threads, A0), statistics(threads_created, B0), thread_create(true, I, []), thread_join(I), statistics(threads, A), statistics(threads_created, B), statistics(threads_peak, P), DA is A-A0, DB is B-B0, R = r(DA, DB, P).
"""
    )
    names = ["t_c1", "t_c2"]
    kl, lives = kernel_run(prog, names)
    @test length(kl) == length(names) + 1 && kl[1] == "ok"
    @test all(==(0), lives)
    if _SWIPL !== nothing
        sw = swipl_lines(prog, names)
        @test length(sw) == length(names) + 1
        @test kl == sw
    end
end

# the flags library(qsave) reads on the `swipl -c` path (qsave.pl:267 system_specific_join/2 reads `executable_format`; make_header reads
# `executable` and `posix_shell`): `executable_format` is read-only `elf` (pl-prologflag.c:2557-2559, EXEC_FORMAT of a Linux build), `posix_shell`
# is writable '/bin/sh' (POSIX_SHELL), `executable` is read-only. KNOWN DIFFERENCE, `executable`: swipl's value is its own binary
# (pl-prologflag.c:2560 GD->paths.executable), the kernel's is the Julia binary (joinpath(Sys.BINDIR, Base.julia_exename())), so the row asks
# the KIND of the value (an atom, not empty): both sides answer `atom-read-atom`, the path itself is a machine value and is not compared.
# The two set_prolog_flag rows: a read-only flag raises permission_error(modify, flag, Key) in both (swipl 10.1.20).
@testset "executable_format, posix_shell and executable == live swipl (the qsave flags)" begin
    prog = joinpath(mktempdir(), "qf.pl")
    write(
        prog,
        """
t_ef1(r(V, A, T)) :- '\$current_prolog_flag'(executable_format, V, _, A, T).
t_ef2(R) :- ( current_prolog_flag(executable_format, elf) -> R = yes ; R = no ).
t_ef3(r(A, B, C)) :- catch(set_prolog_flag(executable_format, mach), error(permission_error(A, B, C), _), true).
t_ps1(r(V, A, T)) :- '\$current_prolog_flag'(posix_shell, V, _, A, T).
t_ex1(r(K, A, T)) :- '\$current_prolog_flag'(executable, V, _, A, T), ( atom(V), V \\== '' -> K = atom ; K = other ).
t_ex2(r(A, B, C)) :- catch(set_prolog_flag(executable, foo), error(permission_error(A, B, C), _), true).
"""
    )
    names = ["t_ef1", "t_ef2", "t_ef3", "t_ps1", "t_ex1", "t_ex2"]
    expected = [
        "ok",
        rowline("t_ef1", _r("elf", "read", "atom")),
        rowline("t_ef2", _tls("yes")),
        rowline("t_ef3", _r("modify", "flag", "executable_format")),
        rowline("t_ps1", _r("/bin/sh", "write", "atom")),
        rowline("t_ex1", _r("atom", "read", "atom")),
        rowline("t_ex2", _r("modify", "flag", "executable"))
    ]
    kl, lives = kernel_run(prog, names)
    @test kl == expected
    @test all(==(0), lives)
    if _SWIPL !== nothing
        @test swipl_lines(prog, names) == expected
    end
end

# flags the program creates in swipl (create_prolog_flag/3) and the kernel defines white-box (setPrologFlag): the types, accesses and
# values no default flag has — a `oneof` type, a Boolean without a mask bit, a float, a term, a read-only integer
const _MINI = """
mem(X, [X|_]).
mem(X, [_|T]) :- mem(X, T).
cat(G, R) :- catch(( call(G) -> R = yes(G) ; R = no ), E, R = ex(E)).
t_x1(r(V, A, T)) :- '\$current_prolog_flag'(zz_one, V, _, A, T).
t_x2(r(V, A, T)) :- '\$current_prolog_flag'(zz_b, V, _, A, T).
t_x3(R) :- cat(current_prolog_flag(zz_b, foo), R).
t_x4(R) :- cat(current_prolog_flag(zz_b, true), R).
t_x5(r(V, A, T)) :- '\$current_prolog_flag'(zz_i, V, _, A, T).
t_x6(R) :- cat(current_prolog_flag(zz_i, x), R).
t_x7(R) :- cat(current_prolog_flag(zz_i, 5), R).
t_x8(r(V, A, T)) :- '\$current_prolog_flag'(zz_f, V0, _, A, T), ( V0 =:= 2.5 -> V = eq ; V = ne ).
t_x9(r(V, A, T)) :- '\$current_prolog_flag'(zz_t, V, _, A, T).
t_x10(R) :- cat(current_prolog_flag(zz_t, f(_, b)), R).
t_x11(R) :- cat(current_prolog_flag(zz_t, g(_)), R).
t_x12(r(V, A, T)) :- '\$current_prolog_flag'(zz_ro, V, _, A, T).
t_x13(L) :- findall(K, ( current_prolog_flag(K, _), mem(K, [zz_one, zz_b, zz_i, zz_f, zz_t, zz_ro]) ), L0), msort(L0, L).
t_x14(R) :- cat(current_prolog_flag(zz_one, b), R).
t_x15(R) :- cat(current_prolog_flag(zz_one, z), R).
"""
const _MINI_SWIPL = """
:- create_prolog_flag(zz_one, a, [type(oneof([a, b, c]))]).
:- create_prolog_flag(zz_b, true, [type(boolean)]).
:- create_prolog_flag(zz_i, 5, [type(integer)]).
:- create_prolog_flag(zz_f, 2.5, [type(float)]).
:- create_prolog_flag(zz_t, f(a, b), [type(term)]).
:- create_prolog_flag(zz_ro, 7, [type(integer), access(read_only)]).
"""

@testset "flags of every type the table holds == live swipl (white-box definitions)" begin
    if _SWIPL === nothing
        @test true
    else
        d = mktempdir()
        pk = joinpath(d, "kernel.pl")
        ps = joinpath(d, "swipl.pl")
        write(pk, _MINI)
        write(ps, _MINI_SWIPL * _MINI)
        names = row_names(pk)
        sw = swipl_lines(ps, names)
        function define(gd, ld)
            T = _TL
            LK.setPrologFlag(gd, "zz_one", LK.FT_ATOM, "a")
            LK.current_prolog_flag(gd, "zz_one").oneof = LK.oneof_t{T}(
                T[_tls("a"), _tls("b"), _tls("c")], 1
            )
            LK.setPrologFlag(gd, "zz_b", LK.FT_BOOL, true, 0)
            LK.setPrologFlag(gd, "zz_i", LK.FT_INTEGER, 5)
            LK.setPrologFlag(gd, "zz_f", LK.FT_FLOAT, 2.5)
            LK.setPrologFlag(gd, "zz_ro", LK.FT_INTEGER | LK.FF_READONLY, 7)
            fid = LK.PL_open_foreign_frame(ld)
            t = LK.PL_new_term_ref(ld)
            LK.putSlotValue!(ld, t + 1, mk_expr(T, T[_tls("f"), _tls("a"), _tls("b")]))
            LK.setPrologFlag(gd, ld, "zz_t", LK.FT_TERM, t)
            LK.PL_close_foreign_frame(ld, fid)
        end
        kl, lives = kernel_run(pk, names; post=define)
        @test length(sw) == length(names) + 1 && sw[1] == "ok"
        for i in eachindex(names)
            @test (names[i], kl[i + 1]) == (names[i], sw[i + 1])
        end
        @test all(==(0), lives)
        @test any(l -> startswith(l, "t_x1 ") && occursin("111,110,101,111,102", l), sw)     # `oneof`: the type is the term oneof([a,b,c])
    end
end

# `iso`, `prefer_rationals`, `quasi_quotations` and `protect_static_code` are bits of the mask (D3): the arithmetic, the reader and the
# compiler read them, so the same rows run with the bit moved must answer as swipl does after set_prolog_flag/2 (R2 F1b ports it;
# until then the bit is moved in the local data — the mask a flag's value is read from too, so current_prolog_flag/2 follows)
@testset "the mask bits move the arithmetic, the reader, the compiler and the flag's value, as swipl's set_prolog_flag/2" begin
    if _SWIPL === nothing
        @test true
    else
        arith = ["t_h3a", "t_h3b", "t_h3c", "t_h3d", "t_h3e", "t_h3f", "t_h3g", "t_h3h"]
        flagrows = [
            "t_e05", "t_e06", "t_e07", "t_e08", "t_enum_true", "t_enum_false", "t_enum_one"
        ]
        # (flag, bit, the value it is set to, the rows that must change with it)
        cases = [
            (
                "iso",
                LK.PLFLAG_ISO,
                true,
                vcat(arith, ["t_h4a", "t_h4b", "t_h4c", "t_psc"], flagrows)
            ),
            ("prefer_rationals", LK.PLFLAG_RATIONAL, true, vcat(arith, flagrows)),
            (
                "quasi_quotations",
                LK.PLFLAG_QUASI_QUOTES,
                false,
                vcat(["v_qq1", "v_qq2"], flagrows)
            ),
            (
                "protect_static_code",
                LK.PLFLAG_PROTECT_STATIC_CODE,
                true,
                vcat(["t_psc"], flagrows)
            )
        ]
        for (flag, bit, value, names) in cases
            move =
                (gd, ld) -> (
                    ld.prolog_flag_mask =
                        if value
                            (ld.prolog_flag_mask | LK.prologFlagMask(bit))
                        else
                            (ld.prolog_flag_mask & ~LK.prologFlagMask(bit))
                        end
                )
            kl, lives = kernel_run(_PL_FILE, names; post=move)
            sw = swipl_lines(_PL_FILE, names; post="set_prolog_flag($flag, $value)")
            @test length(sw) == length(names) + 1 && length(kl) == length(sw)
            for i in eachindex(names)
                @test (flag, names[i], kl[i + 1]) == (flag, names[i], sw[i + 1])
            end
            @test all(==(0), lives)
            # the bit moved the answers: the rows differ from the default run's (not a vacuous agreement)
            keep = [i for (i, n) in enumerate(names) if !startswith(n, "v_")]
            base, _ = kernel_run(_PL_FILE, names[keep])
            @test base[2:end] != kl[2:end][keep]
        end
    end
end

# the compiler reads `generate_debug_info` when it defines a predicate from a file: a clear bit hides the children
# (HIDE_CHILDS). No Prolog row reaches it before predicate_property/2 (R2), so the flag is checked on the definition.
@testset "generate_debug_info: the bit decides HIDE_CHILDS of a predicate a file defines" begin
    f = joinpath(mktempdir(), "dbg.pl")
    write(f, "h6(a).\n")
    for (on, want) in ((true, 0), (false, 1))
        gd = LK.PL_global_data{_TL}()
        ld = LK.PL_local_data{_TL}(gd)
        on || (ld.prolog_flag_mask &= ~LK.prologFlagMask(LK.PLFLAG_DEBUGINFO))
        st, _ = LK.load_file!(gd, ld, f)
        @test st === :ok
        proc = LK.isCurrentProcedure(sym_key(_tls("h6")), 1, LK.MODULE_user(gd))
        @test proc !== nothing
        @test (proc.definition.flags & LK.HIDE_CHILDS != 0) == (want == 1)
    end
end

# the float state of the local data (`arith_f_flags`) is what the four float flags and `float_rounding` read
@testset "float_overflow, float_zero_div, float_undefined, float_underflow: the local data's state is the value, as swipl's" begin
    if _SWIPL === nothing
        @test true
    else
        set =
            (gd, ld) -> (
                ld.arith_f_flags =
                    (
                        ld.arith_f_flags | LK.FLT_OVERFLOW | LK.FLT_ZERO_DIV |
                        LK.FLT_UNDEFINED
                    ) &
                    ~LK.FLT_UNDERFLOW
            )
        kl, _ = kernel_run(_PL_FILE, ["t_arith"]; post=set)
        sw = swipl_lines(
            _PL_FILE, ["t_arith"];
            post="set_prolog_flag(float_overflow, infinity), set_prolog_flag(float_zero_div, infinity), set_prolog_flag(float_undefined, nan), set_prolog_flag(float_underflow, error)"
        )
        @test kl == sw
        base, _ = kernel_run(_PL_FILE, ["t_arith"])
        @test base != kl
    end
end

@testset "the mask (D3): 36 bits, the table's Booleans, a new local data copies the database's" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    bits = [
        LK.PLFLAG_CHARESCAPE, LK.PLFLAG_CHARESCAPE_UNICODE, LK.PLFLAG_GC,
        LK.PLFLAG_TRACE_GC,
        LK.PLFLAG_GCTHREAD, LK.PLFLAG_TTY_CONTROL, LK.PLFLAG_DEBUG_ON_ERROR,
        LK.PLFLAG_REPORT_ERROR, LK.PLFLAG_FILE_CASE, LK.PLFLAG_FILE_CASE_PRESERVING,
        LK.PLFLAG_ERROR_AMBIGUOUS_STREAM_PAIR, LK.ALLOW_VARNAME_FUNCTOR, LK.PLFLAG_ISO,
        LK.PLFLAG_OPTIMISE, LK.PLFLAG_FILEVARS, LK.PLFLAG_AUTOLOAD,
        LK.PLFLAG_CHARCONVERSION,
        LK.PLFLAG_LASTCALL, LK.PLFLAG_VMI_BUILTIN, LK.PLFLAG_PORTABLE_VMI,
        LK.PLFLAG_SIGNALS,
        LK.PLFLAG_DEBUGINFO, LK.PLFLAG_FILEERRORS, LK.PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT,
        LK.PLFLAG_QUASI_QUOTES, LK.PLFLAG_DOT_IN_ATOM, LK.PLFLAG_PROTECT_STATIC_CODE,
        LK.PLFLAG_MITIGATE_SPECTRE, LK.PLFLAG_TABLE_INCREMENTAL, LK.PLFLAG_TABLE_SHARED,
        LK.PLFLAG_RATIONAL, LK.PLFLAG_DEBUG_ON_INTERRUPT, LK.PLFLAG_OPTIMISE_UNIFY,
        LK.PLFLAG_SHIFT_CHECK, LK.PLFLAG_AGC_CLOSE_STREAMS, LK.PLFLAG_EPILOG,
        LK.PLFLAG_VALIDATE_API
    ]
    @test sort(bits) == collect(1:37)                            # pl-incl.h enum plflag: the bit number plus one
    @test LK.prologFlagMask(1) == UInt64(1) && LK.prologFlagMask(37) == UInt64(1) << 36

    # the mask holds the value of every Boolean flag that owns a bit (the compiler and the VM read these bits since R2 F1b)
    owned = Int[]
    for f in gd.prolog_flag.entries
        (f === nothing || (f.flags & LK.FT_MASK) != LK.FT_BOOL || f.index == 0) && continue
        push!(owned, Int(f.index))
        want = sym_key(f.a) == sym_key(_tls("true"))
        @test (LK.truePrologFlag(ld, f.index), f.index) == (want, f.index)
    end
    @test length(owned) == length(unique(owned))                 # no two flags share a bit
    # …and every bit has its flag, but the three that atom flags own (`file_name_case_handling`, `autoload`)
    @test sort(owned) == sort(
        setdiff(
            bits, [LK.PLFLAG_FILE_CASE, LK.PLFLAG_FILE_CASE_PRESERVING, LK.PLFLAG_AUTOLOAD]
        )
    )
    # the five bits the compiler, the VM and write read: upstream's defaults
    @test LK.truePrologFlag(ld, LK.PLFLAG_LASTCALL) &&
        LK.truePrologFlag(ld, LK.PLFLAG_PORTABLE_VMI) &&
        !LK.truePrologFlag(ld, LK.PLFLAG_OPTIMISE)
    @test LK.truePrologFlag(ld, LK.PLFLAG_OPTIMISE_UNIFY) &&
        LK.truePrologFlag(ld, LK.PLFLAG_CHARESCAPE_UNICODE)
    # `autoload` is an atom flag whose bit is set by hand (pl-prologflag.c)
    @test LK.truePrologFlag(ld, LK.PLFLAG_AUTOLOAD)
    # defaults the compiler and the reader depend on
    @test LK.truePrologFlag(ld, LK.PLFLAG_DEBUGINFO) &&
        LK.truePrologFlag(ld, LK.PLFLAG_QUASI_QUOTES)
    @test !LK.truePrologFlag(ld, LK.PLFLAG_ISO) &&
        !LK.truePrologFlag(ld, LK.PLFLAG_RATIONAL)
    @test !LK.truePrologFlag(ld, LK.PLFLAG_PROTECT_STATIC_CODE)
    @test LK.truePrologFlag(ld, LK.PLFLAG_FILE_CASE) &&
        LK.truePrologFlag(ld, LK.PLFLAG_FILE_CASE_PRESERVING)
    @test LK.truePrologFlag(ld, LK.PLFLAG_GCTHREAD)              # `gc_thread`: pl-init.c:1002, pl-prologflag.c:2621-2623

    # H5: a new local data starts with the DATABASE's mask (pl-thread.c copies the creating thread's)
    @test ld.prolog_flag_mask == gd.prolog_flag.mask
    ld2 = LK.PL_local_data{_TL}(gd)
    @test ld2.prolog_flag_mask == gd.prolog_flag.mask
    gd.prolog_flag.mask |= LK.prologFlagMask(LK.PLFLAG_ISO)
    ld3 = LK.PL_local_data{_TL}(gd)
    @test LK.truePrologFlag(ld3, LK.PLFLAG_ISO) && !LK.truePrologFlag(ld2, LK.PLFLAG_ISO)
end

@testset "setPrologFlag: a flag is defined once; FF_KEEP keeps; a bit is owned by the type definition; a deleted flag leaves a hole" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    tab = gd.prolog_flag
    n0 = length(tab.entries)
    @test length(tab.names) == n0 && length(tab.slot) == n0 &&
        all(f -> f !== nothing, tab.entries)

    f = LK.current_prolog_flag(gd, "iso")
    @test f !== nothing && f.index == LK.PLFLAG_ISO && (f.flags & LK.FT_MASK) == LK.FT_BOOL
    @test (f.flags & LK.FF_READONLY) == 0
    @test LK.current_prolog_flag(gd, "nosuchflag") === nothing
    @test (LK.current_prolog_flag(gd, "bounded").flags & LK.FF_READONLY) != 0

    # defining again changes the value, not the table
    LK.setPrologFlag(gd, "iso", LK.FT_BOOL, true, LK.PLFLAG_ISO)
    @test length(tab.entries) == n0 && LK.current_prolog_flag(gd, "iso") === f
    @test sym_key(f.a) == sym_key(_tls("true"))
    @test (tab.mask & LK.prologFlagMask(LK.PLFLAG_ISO)) != 0
    LK.setPrologFlag(gd, "iso", LK.FT_BOOL, false, LK.PLFLAG_ISO)
    @test (tab.mask & LK.prologFlagMask(LK.PLFLAG_ISO)) == 0
    # FF_KEEP: an existing flag keeps its value
    LK.setPrologFlag(gd, "verbose", LK.FT_ATOM | LK.FF_KEEP, "silent")
    @test sym_text(LK.current_prolog_flag(gd, "verbose").a) == "normal"
    LK.setPrologFlag(gd, "zz_keep", LK.FT_ATOM | LK.FF_KEEP, "first")
    LK.setPrologFlag(gd, "zz_keep", LK.FT_ATOM | LK.FF_KEEP, "second")
    @test sym_text(LK.current_prolog_flag(gd, "zz_keep").a) == "first"
    # a type definition: a flag made without a bit that is given one later takes the bit and keeps its value
    LK.setPrologFlag(gd, "zz_td", LK.FT_BOOL, true, 0)
    @test LK.current_prolog_flag(gd, "zz_td").index == 0
    LK.setPrologFlag(gd, "zz_td", LK.FT_BOOL, false, LK.PLFLAG_SHIFT_CHECK)
    td = LK.current_prolog_flag(gd, "zz_td")
    @test td.index == LK.PLFLAG_SHIFT_CHECK && sym_key(td.a) == sym_key(_tls("true"))
    @test (tab.mask & LK.prologFlagMask(LK.PLFLAG_SHIFT_CHECK)) != 0      # the flag's value set the bit
    # a flag with a mask bit: `FF_WARN_NOT_ACCESSED` is marked by a lookup
    LK.setPrologFlag(gd, "zz_wn", LK.FT_INTEGER | LK.FF_WARN_NOT_ACCESSED, 1)
    wn = LK.current_prolog_flag(gd, "zz_wn")
    @test (wn.flags & LK.FF_ACCESSED) != 0                       # `current_prolog_flag` is a lookup
    LK.setPrologFlag(gd, "zz_wn2", LK.FT_INTEGER | LK.FF_WARN_NOT_ACCESSED, 1)
    key2 = LK._atom_word!(gd.atoms, gd.atom_symbols, _tls("zz_wn2"))
    @test (tab.entries[tab.slot[key2]].flags & LK.FF_ACCESSED) == 0
    @test LK.lookupFlag(gd, key2) !== nothing
    @test (tab.entries[tab.slot[key2]].flags & LK.FF_ACCESSED) != 0
    # each type
    LK.setPrologFlag(gd, "zz_int64", LK.FT_INT64 | LK.FF_READONLY, typemax(Int64))
    z = LK.current_prolog_flag(gd, "zz_int64")
    @test (z.flags & LK.FT_MASK) == LK.FT_INTEGER && z.i == typemax(Int64)       # FT_INT64 is stored as FT_INTEGER
    @test_throws ErrorException LK.setPrologFlag(gd, "zz_bad", LK.FT_BOOL, 5)
    @test_throws ErrorException LK.setPrologFlag(gd, "zz_bad2", LK.FT_ATOM, true, 0)

    # deleting leaves a hole the enumeration skips, and the flag can be defined again (a new slot)
    nlive = length(tab.slot)
    key = LK._atom_word!(gd.atoms, gd.atom_symbols, _tls("zz_keep"))
    @test LK.deletePrologFlag!(gd, key)
    @test !LK.deletePrologFlag!(gd, key)
    @test LK.current_prolog_flag(gd, "zz_keep") === nothing
    @test length(tab.slot) == nlive - 1 && count(f -> f === nothing, tab.entries) == 1
    keys1 = kernel_keys(ld)
    @test !("zz_keep" in keys1) && length(keys1) == length(tab.slot) - 8    # eight defined flags do not answer (six before V10.1.20; max_incomplete_subgoals and max_scc_subgoals are two more unlimited sizes)
    LK.setPrologFlag(gd, "zz_keep", LK.FT_ATOM, "again")
    @test sym_text(LK.current_prolog_flag(gd, "zz_keep").a) == "again"
    @test "zz_keep" in kernel_keys(ld) && count(f -> f === nothing, tab.entries) == 1
end

@testset "a flag created or deleted during an enumeration (H2): no state lost, none seen twice" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    proc = LK.resolveProcedure(gd, _tls("current_prolog_flag"), 2, LK.MODULE_user(gd))
    tab = gd.prolog_flag
    base = length(kernel_keys(ld))

    # created after the third answer: it lands at the end, so the walk meets it
    created = Ref(false)
    hook = i -> begin
        if i == 3 && !created[]
            created[] = true
            LK.setPrologFlag(gd, "zz_new", LK.FT_BOOL, true, 0)
        end
    end
    sols, ok = run_query(gd, ld, proc, _vars(2); each=hook)
    keys = String[String(sym_text(s[1])) for s in sols]
    @test ok && created[] && allunique(keys)
    @test length(keys) == base + 1 && "zz_new" in keys
    @test LK.live_states(ld) == 0

    # deleted ahead of the walk: skipped, and the answers before it are untouched
    victim = "zz_new"
    killed = Ref(false)
    hook2 =
        i -> begin
            if i == 2 && !killed[]
                killed[] = true
                LK.deletePrologFlag!(
                    gd, LK._atom_word!(gd.atoms, gd.atom_symbols, _tls(victim))
                )
            end
        end
    sols2, ok2 = run_query(gd, ld, proc, _vars(2); each=hook2)
    keys2 = String[String(sym_text(s[1])) for s in sols2]
    @test ok2 && killed[] && allunique(keys2) && !(victim in keys2)
    @test length(keys2) == base
    @test LK.live_states(ld) == 0

    # the query closed with a state live (FRG_CUTTED frees it)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
    LK.putSlotValue!(ld, a + 2, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_TRUE
    @test LK.live_states(ld) == 1
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    @test LK.live_states(ld) == 0

    # the same, the query cut (PL_cut_query keeps the bindings) after two answers
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
    LK.putSlotValue!(ld, a + 2, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_TRUE
    @test LK.PL_next_solution(gd, ld, qid) == LK.PL_S_TRUE
    @test LK.live_states(ld) == 1
    LK.PL_cut_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    @test LK.live_states(ld) == 0
end

@testset "the scope argument: `local` fails, `global` is the table (upstream fix 1412ce49; swipl 10.1.19 gives no answer)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    proc = LK.resolveProcedure(gd, _tls("\$current_prolog_flag"), 5, LK.MODULE_user(gd))
    # pl-prologflag.c pl_prolog_flag5, upstream 1412ce49 ("'$current_prolog_flag'/5 ... enumerating `local` scope without local
    # flags"): with the scope `local` and no thread-local flag table the predicate fails before it makes an enumerator (no
    # flag is local here; the answers with a local table: test_s13divflag_swipl.jl). The fix has no upstream unit ("a test can only reproduce this from `swipl -f none -g`"). With the
    # scope unbound, swipl answers: the global table, scope `global`. Hand-written: swipl 10.1.19 gives no answer to the first.
    nkeys = length(kernel_keys(ld))
    sols, ok = run_query(gd, ld, proc, vcat(_vars(2), _tls("local"), _vars(2)))
    @test ok && isempty(sols)
    @test LK.live_states(ld) == 0
    sols2, ok2 = run_query(gd, ld, proc, vcat(_vars(2), _tls("global"), _vars(2)))
    @test ok2 && length(sols2) == nkeys && nkeys > 100
    @test all(s -> sym_text(s[3]) == "global", sols2)
    @test LK.live_states(ld) == 0
    sols3, ok3 = run_query(gd, ld, proc, _vars(5))
    @test ok3 && length(sols3) == nkeys
    @test all(s -> sym_text(s[3]) == "global", sols3)
    @test LK.live_states(ld) == 0
end

@testset "the flags that live outside the table: stack_limit follows the local stack, float_rounding the rounding bits, the module the syntax" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    proc = LK.resolveProcedure(gd, _tls("current_prolog_flag"), 2, LK.MODULE_user(gd))
    val(name) = begin
        sols, ok = run_query(gd, ld, proc, _TL[_tls(name), mk_var(_TL, LK.fresh_var_keys!(1))])
        ok && length(sols) == 1 ? sols[1][2] : nothing
    end
    @test lk_value(val("stack_limit")) == 1073741824                  # 1 GiB: STACK_LIMIT_DEFAULT words of 8 bytes (swipl's default)
    ld.stacks_limit = LK.STACK_LIMIT_DEFAULT ÷ 2
    @test lk_value(val("stack_limit")) == (LK.STACK_LIMIT_DEFAULT ÷ 2) * 8   # hand-written: the limit is counted in words here, bytes there
    ld.stacks_limit = LK.STACK_LIMIT_DEFAULT
    # float_rounding names the mode of arith_f_flags (the kernel only rounds to nearest; the other three are named for completeness)
    for (mode, name) in (
        (LK.FLT_ROUND_NEAREST, "to_nearest"), (LK.FLT_ROUND_TO_POS, "to_positive"),
        (LK.FLT_ROUND_TO_NEG, "to_negative"), (LK.FLT_ROUND_TO_ZERO, "to_zero")
    )
        ld.arith_f_flags = (ld.arith_f_flags & ~LK.FLT_ROUND_MASK) | mode
        @test sym_text(val("float_rounding")) == name
    end
    ld.arith_f_flags = (ld.arith_f_flags & ~LK.FLT_ROUND_MASK) | UInt32(9)
    @test val("float_rounding") === nothing                             # no such mode: the flag has no value
    ld.arith_f_flags = (ld.arith_f_flags & ~LK.FLT_ROUND_MASK) | LK.FLT_ROUND_NEAREST
    # the module's syntax flags are the module record's
    user = LK.MODULE_user(gd)
    @test (user.flags & LK.DBLQ_STRING) != 0 && sym_text(val("double_quotes")) == "string"
    # var_prefix is the module's character (0: none): swipl 10.1.19 answers `false`, `'_'` for `true`, the character itself otherwise
    # (set_prolog_flag(var_prefix, true / false / '?' / '$'), then current_prolog_flag(var_prefix, X), under `timeout 10 swipl`)
    @test user.var_prefix == 0 && sym_text(val("var_prefix")) == "false"
    for (c, name) in ((Int('_'), "_"), (Int('?'), "?"), (Int('\$'), "\$"))
        user.var_prefix = c
        @test sym_text(val("var_prefix")) == name
    end
    user.var_prefix = 0
    @test sym_text(val("var_prefix")) == "false"
end

@testset "the C interface: PL_get_prolog_flag, PL_current_prolog_flag" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    v = LK.PL_new_term_ref(ld)
    # PL_get_prolog_flag unifies the value of the flag (the same lookup as current_prolog_flag/2)
    @test LK.PL_get_prolog_flag(gd, ld, _tls("iso"), v)
    @test sym_text(lk_answers(ld, v)[1]) == "false"
    v2 = LK.PL_new_term_ref(ld)
    @test !LK.PL_get_prolog_flag(gd, ld, _tls("nosuchflag"), v2)
    @test !LK.PL_get_prolog_flag(gd, ld, _tls("max_rational_size"), v2)         # defined, answers nothing
    v3 = LK.PL_new_term_ref(ld)
    @test LK.PL_get_prolog_flag(gd, ld, _tls("version"), v3)
    @test lk_value(lk_answers(ld, v3)[1]) == LK.PLVERSION
    LK.PL_close_foreign_frame(ld, fid)

    # PL_current_prolog_flag: the typed C reads (nothing for the wrong type or no flag)
    @test LK.PL_current_prolog_flag(gd, _tls("iso"), :bool) === false
    @test LK.PL_current_prolog_flag(gd, _tls("gc"), :bool) === true
    @test LK.PL_current_prolog_flag(gd, _tls("iso"), :atom) === nothing
    @test LK.PL_current_prolog_flag(gd, _tls("agc_margin"), :integer) == 0    # 10000 in swipl (S13G1B)
    @test LK.PL_current_prolog_flag(gd, _tls("agc_margin"), :float) === nothing
    @test LK.PL_current_prolog_flag(gd, _tls("halt_grace_time"), :float) == 1.0
    @test sym_text(LK.PL_current_prolog_flag(gd, _tls("unknown_option"), :atom)) == "ignore"
    @test LK.PL_current_prolog_flag(gd, _tls("nosuchflag"), :bool) === nothing
    # current_prolog_flag_atom: the typed `:atom` form (D-0282: no Symbol-selected return type for the kernel's callers)
    @test sym_text(LK.current_prolog_flag_atom(gd, _tls("unknown_option"))) == "ignore"
    @test LK.current_prolog_flag_atom(gd, _tls("iso")) === nothing           # a bool flag
    @test LK.current_prolog_flag_atom(gd, _tls("nosuchflag")) === nothing
    # a term flag: the record put back (`version_data`)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_current_prolog_flag(gd, ld, _tls("version_data"), t)
    vd = lk_answers(ld, t)[1]
    @test sym_text(child(vd, 1)) == "swi" && nchildren(vd) == 5
    @test [lk_value(child(vd, i)) for i in 2:4] == [10, 1, 20] && is_nil(child(vd, 5))
    @test !LK.PL_current_prolog_flag(gd, ld, _tls("iso"), t)                  # not a term flag
    @test !LK.PL_current_prolog_flag(gd, ld, _tls("nosuchflag"), t)
    LK.PL_close_foreign_frame(ld, fid)
end

# `home` (pl-prologflag.c:2548-2549, R2 LB4 chunk a, design D5 + loader_boot.md LD6): the kernel's home is the TREE of links
# tools/build_home.jl builds, `home` in the package directory — the machine flag of the program, so swipl's own value (its install)
# is no expectation. Hand-written, each with its reason: the value is the kernel's own path; the files init.pl finds through the home
# (boot/init.pl, library/lists.pl, library/ext/plunit/plunit.pl) are the point of the flag and exist in the tree the builder makes.
include(joinpath(@__DIR__, "..", "..", "tools", "build_home.jl"))
@testset "home: the flag names the home tree of links, where boot/, library/ and library/ext/plunit are" begin
    gd = LK.PL_global_data{_TL}()
    h = sym_text(LK.PL_current_prolog_flag(gd, _tls("home"), :atom))
    @test h == home_dir()                                       # the builder's default place
    @test h == normpath(joinpath(@__DIR__, "..", "..", "home"))
    @test h != normpath(joinpath(@__DIR__, "..", ".."))        # no longer the package directory
    @test basename(h) == "home"
    # the tree itself is built into a scratch directory (test_home_tree.jl proves it): the package directory may be read-only
    # and parallel term-type runs in one tree must not race on it
    mktempdir() do t
        b = build_home(joinpath(t, "home"))
        @test isfile(joinpath(b, "boot", "init.pl"))
        @test isfile(joinpath(b, "boot", "load.pl"))
        @test isfile(joinpath(b, "library", "lists.pl"))
        @test isfile(joinpath(b, "library", "INDEX.pl"))
        @test isfile(joinpath(b, "library", "ext", "plunit", "plunit.pl"))
    end
    # the flag is read-only: set_prolog_flag/2 cannot move it (F1b); here the table's own bit
    @test (LK.current_prolog_flag(gd, "home").flags & LK.FF_READONLY) != 0
end

# PL_record/PL_recorded/PL_erase/PL_duplicate_record (pl-fli.c): hand-written expectations — they are a C interface no Prolog
# predicate reaches (recorda/3 and erase/1 are R2 D2)
@testset "PL_record, PL_recorded, PL_erase, PL_duplicate_record" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    X, Y = mk_var(_TL, LK.fresh_var_keys!(1)), mk_var(_TL, LK.fresh_var_keys!(1))
    term = mk_expr(
        _TL,
        _TL[
            _tls("f"), X, Y, X, mk_gnd(_TL, "str"), mk_gnd(_TL, 1.5), mk_gnd(_TL, 7),
            mk_expr(_TL, _TL[mk_sym(_TL, LK.LIST_CONS_NAME), _tls("a"), mk_nil(_TL)])
        ]
    )
    want = enc(term)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, term)
    r = LK.PL_record(ld, t)
    @test r isa LK.record
    LK.PL_close_foreign_frame(ld, fid)

    # the record outlives the frame it was made in, and puts the term back with fresh variables, sharing kept
    fid = LK.PL_open_foreign_frame(ld)
    t2 = LK.PL_new_term_ref(ld)
    @test LK.PL_recorded(ld, r, t2)
    @test enc(lk_answers(ld, t2)[1]) == want
    t3 = LK.PL_new_term_ref(ld)
    @test LK.PL_recorded(ld, r, t3)
    a2, a3 = lk_answers(ld, t2)[1], lk_answers(ld, t3)[1]
    @test var_key(child(a2, 2)) != var_key(child(a3, 2))                     # each copy has its own variables
    @test var_key(child(a2, 2)) == var_key(child(a2, 4))                      # …shared inside a copy
    LK.PL_close_foreign_frame(ld, fid)

    @test LK.PL_duplicate_record(ld, r) === r
    @test LK.PL_erase(ld, r) === nothing
    @test LK.live_states(ld) == 0
end

@testset "the read side after a failed enumeration: bindings undone, the state freed (a value no flag has)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    proc = LK.resolveProcedure(gd, _tls("current_prolog_flag"), 2, LK.MODULE_user(gd))
    # a value no flag holds: the walk binds each key, fails to unify the value, rewinds — and ends with no answer and no state
    sols, ok = run_query(
        gd,
        ld,
        proc,
        _TL[mk_var(_TL, LK.fresh_var_keys!(1)), _tls("no_flag_has_this_value")]
    )
    @test ok && isempty(sols) && LK.live_states(ld) == 0
    # a bound key is deterministic: one answer, no state
    sols, ok = run_query(gd, ld, proc, _TL[_tls("iso"), mk_var(_TL, LK.fresh_var_keys!(1))])
    @test ok && length(sols) == 1 && LK.live_states(ld) == 0
    # a key that is no atom raises
    sols, ok = run_query(
        gd, ld, proc, _TL[mk_gnd(_TL, 1), mk_var(_TL, LK.fresh_var_keys!(1))]
    )
    @test !ok && isempty(sols) && LK.live_states(ld) == 0
end

# PIN1-I1, PIN1-I2 (DEFKILL4): the START value of the five `*_action` restraint flags, read off the flag of a fresh global data. The
# generic reader answers a restraint flag from the thread's restraint record (`tbl_get_restraint_flag`, pl-prologflag.c:2127; kernel
# src/os/pl-prologflag.jl:471), which `initTabling!` (src/pl-tabling.jl:153-164) starts at `error`; so t_defaults and t_enum_error (rows of the
# program above, which read through that reader) never see the value `setPrologFlag(gd, "…_action", FT_ATOM, …)` stores in `f.a`
# (pl-tabling.c:12696-12711). The expected values are swipl's: one row per flag asks it, the kernel's `f.a` goes through `rowline`, the
# extractor of the rows above (`enc`), so both sides are one encoding and both are non-empty.
@testset "the start value of the *_action restraint flags, off the flag, == swipl (PIN1-I1, PIN1-I2)" begin
    ks = [
        "max_table_subgoal_size_action", "max_table_answer_size_action",
        "max_answers_for_subgoal_action", "max_incomplete_subgoals_action",
        "max_scc_subgoals_action"
    ]
    names = ["t_act$i" for i in eachindex(ks)]
    gd = LK.PL_global_data{_TL}()          # fresh: nothing has set a flag
    kl = String[]
    for (i, k) in enumerate(ks)
        f = LK.current_prolog_flag(gd, k)
        @test f !== nothing && (f.flags & LK.FT_MASK) == LK.FT_ATOM
        push!(kl, f === nothing ? "undefined" : rowline(names[i], f.a))
    end
    if _SWIPL === nothing
        @test true
    else
        prog = joinpath(mktempdir(), "act.pl")
        rows = ["$n(V) :- current_prolog_flag($k, V).\n" for (n, k) in zip(names, ks)]
        write(prog, join(rows))
        sw = swipl_lines(prog, names)
        @test length(sw) == length(ks) + 1 && sw[1] == "ok"
        # not vacuous: swipl answers every row (`name name(a[…])`), and the answer is the atom `error`
        @test all(l -> occursin(r"^t_act\d+ c\[[0-9,]+\]/1\(a\[[0-9,]+\]\)$", l), sw[2:end])
        @test all(l -> endswith(l, "(a[101,114,114,111,114])"), sw[2:end])
        @test kl == sw[2:end]
    end
end
