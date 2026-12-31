# ORIGINAL: S13DIVFLAG — a thread's own table of Prolog flags (pl-prologflag.c `LD->prolog_flag.table`: lookupFlag, register_local_flag,
# set_prolog_flag_unlocked, set_prolog_flag_ptr, ensure_local_flag, push_prolog_flag/2, pop_prolog_flag/1, pl_prolog_flag5; its copy in
# pl-thread.c copy_local_data, its end in pl-setup.c freePrologLocalData) and the module `current_prolog_flag/2` reads a flag in.
# One program, 20 rows in order on one database; every expected value is the answer of swipl 10.1.20 (kept below; asked live as well when
# `swipl` is on PATH). Rows 8, 16 and 20 read the copy a new thread gets of its creator's table (`copy_local_data!`, src/pl-thread.jl).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _DF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_dfs(x) = lk_sym(_DF, Symbol(x))

const _DF_PL = raw"""
s13df_row(N, R) :- catch(t(N, R0), E, R0 = raised(E)), !, term_to_atom(R0, R).
s13df_row(_, failed).
sce(F, L) :- findall(S-V, ('$current_prolog_flag'(K, V, S, _, _), K == F), L).
t(01, R) :- s13df_module(F0), load_files(F0, []), nb_getval(s13df_dq, A), nb_getval(s13df_bq, B), nb_getval(s13df_enum, C), current_prolog_flag(double_quotes, D), R = [A, B, C, D].
t(02, R) :- (  '$current_prolog_flag'(_, _, local, _, _) -> R = yes ; R = no ).
t(03, R) :- create_prolog_flag(zz_a, 1, []), set_prolog_flag(zz_a, 2), sce(zz_a, R).
t(04, R) :- push_prolog_flag(zz_a, 3), sce(zz_a, A), findall(V, '$current_prolog_flag'(zz_a, V, global, _, _), G), findall(V, ('$current_prolog_flag'(K, V, global, _, _), K == zz_a), G2), pop_prolog_flag(zz_a), sce(zz_a, B), R = [A, G, G2, B].
t(05, R) :- push_prolog_flag(zz_new, x), sce(zz_new, A), pop_prolog_flag(zz_new), sce(zz_new, B), R = [A, B].
t(06, R) :- create_prolog_flag(zz_l, 1, [local(true)]), sce(zz_l, R).
t(07, R) :- create_prolog_flag(zz_b, 1, []), create_prolog_flag(zz_w, 1, []), thread_self(M), thread_create((set_prolog_flag(zz_b, 5), sce(zz_b, X), thread_send_message(M, got(X))), I, []), thread_join(I), thread_get_message(got(X)), sce(zz_b, Y), R = [X, Y].
t(08, R) :- set_prolog_flag(zz_b, 7), sce(zz_b, A), thread_self(M), thread_create((sce(zz_b, X), set_prolog_flag(zz_b, 8), sce(zz_b, Z), thread_send_message(M, got(X, Z))), I, []), thread_join(I), thread_get_message(got(X, Z)), sce(zz_b, B), R = [A, X, Z, B].
t(09, R) :- create_prolog_flag(zz_b, 9, []), sce(zz_b, A), findall(V, ('$current_prolog_flag'(K, V, global, _, _), K == zz_b), G), R = [A, G].
t(10, R) :- thread_self(M), thread_create((create_prolog_flag(zz_t, 1, [local(true)]), sce(zz_t, X), thread_send_message(M, got(X))), I, []), thread_join(I), thread_get_message(got(X)), sce(zz_t, Y), R = [X, Y].
t(11, R) :- thread_self(M), thread_create((create_prolog_flag(zz_g, 1, []), sce(zz_g, X), thread_send_message(M, got(X))), I, []), thread_join(I), thread_get_message(got(X)), sce(zz_g, Y), R = [X, Y].
t(12, R) :- create_prolog_flag(zz_s, a, [shared(true)]), thread_create(set_prolog_flag(zz_s, b), I, []), thread_join(I), sce(zz_s, R).
t(13, R) :- thread_create(set_prolog_flag(zz_implicit, b), I, []), thread_join(I), sce(zz_implicit, R).
t(14, R) :- create_prolog_flag(zz_o, a, [type(oneof([a,b]))]), set_prolog_flag(zz_o, b), findall(S-V-T, ('$current_prolog_flag'(K, V, S, _, T), K == zz_o), A), catch(set_prolog_flag(zz_o, c), error(E, _), true), R = [A, E].
t(15, R) :- create_prolog_flag(zz_tm, f(1), [type(term)]), set_prolog_flag(zz_tm, g(2)), sce(zz_tm, A), findall(V, ('$current_prolog_flag'(K, V, global, _, _), K == zz_tm), G), R = [A, G].
t(16, R) :- thread_self(M), push_prolog_flag(zz_w, 2), thread_create((sce(zz_w, X), catch(pop_prolog_flag(zz_w), error(E, _), true), thread_send_message(M, got(X, E))), I, []), thread_join(I), thread_get_message(got(X, E)), pop_prolog_flag(zz_w), sce(zz_w, B), R = [X, E, B].
t(17, R) :- catch(('$current_prolog_flag'(zz_w, _, nowhere, _, _) -> R = yes ; R = no), error(R, _), true).
t(18, R) :- catch(('$current_prolog_flag'(_, _, nowhere, _, _) -> R = yes ; R = no), error(R, _), true).
t(19, R) :- set_prolog_flag(occurs_check, true), sce(occurs_check, A), set_prolog_flag(occurs_check, false), thread_create(set_prolog_flag(occurs_check, error), I, []), thread_join(I), sce(occurs_check, B), R = [A, B].
t(20, R) :- set_prolog_flag(optimise, true), thread_self(M), thread_create((sce(optimise, X), set_prolog_flag(optimise, false), sce(optimise, Y), thread_send_message(M, got(X, Y))), I, []), thread_join(I), thread_get_message(got(X, Y)), sce(optimise, Z), set_prolog_flag(optimise, false), R = [X, Y, Z].
"""

# row 1's module: its flags are read while it is loaded, so from the module that is being loaded, not from `user`
const _DF_MOD = raw"""
:- module(s13df_m, []).
:- set_prolog_flag(double_quotes, atom).
:- set_prolog_flag(back_quotes, string).
:- (current_prolog_flag(double_quotes, X) -> true ; X = none), nb_setval(s13df_dq, X).
:- (current_prolog_flag(back_quotes, X) -> true ; X = none), nb_setval(s13df_bq, X).
:- findall(V, (current_prolog_flag(F, V), F == double_quotes), L), nb_setval(s13df_enum, L).
"""

const _DF_EXPECTED = String[
    "[atom,string,[atom],string]",
    "no",
    "[global-2]",
    "[[local-3],[3],[2],[local-2]]",
    "[[local-x],[]]",
    "[local-1]",
    "[[local-5],[global-1]]",
    "[[local-7],[local-7],[local-8],[local-7]]",
    "[[local-9],[9]]",
    "[[local-1],[]]",
    "[[global-1],[global-1]]",
    "[global-b]",
    "[global-b]",
    "[[local-b-oneof([a,b])],domain_error(oneof([a,b]),c)]",
    "[[local-g(2)],[f(1)]]",
    "[[local-2],existence_error(pushed_flag,zz_w),[local-1]]",
    "yes",
    "domain_error(scope,nowhere)",
    "[[local-true],[local-false]]",
    "[[local-true],[local-false],[local-true]]"
]

const _DF_SWIPL = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

function df_files(dir::String)::String
    mod = joinpath(dir, "s13df_m.pl")
    write(mod, _DF_MOD)
    path = joinpath(dir, "s13df.pl")
    write(path, "s13df_module('$mod').\n" * _DF_PL)
    return path
end

function df_swipl(path::String)::Vector{String}
    goal = "consult('$path'), forall(between(1, 20, N), (s13df_row(N, R), write(R), nl)), halt"
    out = read(
        pipeline(`$_DF_SWIPL -q -f none -F none -g $goal -t halt`; stdin=devnull), String
    )
    return String.(split(chomp(out), '\n'))
end

# the answer of s13df_row(N, R) as text
function df_row(gd, ld, n::Int)::String
    proc = LK.isCurrentProcedure(sym_key(_dfs(:s13df_row)), 2, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_int64(ld, a, n)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        String(sym_text(lk_answers(ld, a + 1)[1]))
    else
        "no answer"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

@testset "S13DIVFLAG: thread-local flags == swipl 10.1.20" begin
    mktempdir() do dir
        path = df_files(dir)
        if _DF_SWIPL !== nothing
            @test df_swipl(path) == _DF_EXPECTED
        end
        gd = LK.PL_global_data{_DF}()
        ld = LK.PL_local_data{_DF}(gd)
        st, _ = LK.load_file!(gd, ld, path)
        @test st === :ok
        for n in 1:20
            @test (n, df_row(gd, ld, n)) == (n, _DF_EXPECTED[n])
        end
        @test length(_DF_EXPECTED) == 20
    end
end

# WHITE BOX (no swipl predicate shows it): which table holds what, the counts of the names, and the end of a table.
@testset "S13DIVFLAG: the table of a thread, its copy and its end" begin
    gd = LK.PL_global_data{_DF}()
    ld = LK.PL_local_data{_DF}(gd)
    @test ld.prolog_flag_table === nothing                     # NULL until a flag is localised
    k = _dfs("zz_df_atom")
    w = LK._atom_word!(ld, k)

    key = LK.PL_new_term_ref(ld)
    val = LK.PL_new_term_ref(ld)
    put!(a, v) = (LK.PL_put_atom(ld, a, v))
    put!(key, k)
    put!(val, _dfs("one"))
    @test LK.set_prolog_flag(gd, ld, key, val, LK.FF_GLOBAL | LK.FT_FROM_VALUE)
    g = LK._prolog_flag_table_get(gd, w)
    @test g !== nothing && ld.prolog_flag_table === nothing
    @test LK.lookupFlag(gd, w, ld, LK.FF_LOCAL) === nothing     # the thread has none of its own

    # ensure_local_flag: a copy, also with one thread; a local flag is answered as it is
    f = LK.ensure_local_flag(ld, k, g)
    @test f !== g && (f.flags & LK.FF_ISLOCAL) != 0 && (g.flags & LK.FF_ISLOCAL) == 0
    @test LK.ensure_local_flag(ld, k, f) === f
    @test LK.lookupFlag(gd, w, ld) === f
    @test LK.lookupFlag(gd, w, ld, LK.FF_GLOBAL) === g
    @test LK.lookupFlag(gd, w, ld, LK.FF_LOCAL) === f
    @test LK.lookupFlag(gd, w, nothing) === g                  # a task without an engine reads the global table

    # FF_GLOBAL writes both (set_prolog_flag_ptr), no flag bit only the local one
    put!(val, _dfs("two"))
    @test LK.set_prolog_flag(gd, ld, key, val, LK.FF_GLOBAL | LK.FT_FROM_VALUE)
    @test sym_text(f.a) == "two" && sym_text(g.a) == "two"
    put!(val, _dfs("three"))
    @test LK.set_prolog_flag(gd, ld, key, val, LK.FT_FROM_VALUE)
    @test sym_text(f.a) == "three" && sym_text(g.a) == "two"
    @test sym_text(LK.current_prolog_flag_atom(gd, k, ld)) == "three"
    @test sym_text(LK.PL_current_prolog_flag(gd, k, :atom, ld)) == "three"

    # accessed_prolog_flag: the local flag marks the global one
    f.flags |= LK.FF_WARN_NOT_ACCESSED
    f.flags &= ~LK.FF_ACCESSED
    g.flags &= ~LK.FF_ACCESSED
    @test LK.lookupFlag(gd, w, ld) === f
    @test (f.flags & LK.FF_ACCESSED) != 0 && (g.flags & LK.FF_ACCESSED) != 0

    # the copy a new thread gets: equal values in flags of its own; a deleted flag is not in it
    zz = _dfs("zz_df_gone")
    LK.register_local_flag(ld, zz, LK.prolog_flag{_DF}(LK.FT_BOOL, _dfs("true")))
    @test LK.deletePrologFlag!(ld.prolog_flag_table, LK._atom_word!(ld, zz))
    new = LK.copyPrologFlagTable(gd, ld)
    @test new !== nothing && new !== ld.prolog_flag_table
    @test length(new.entries) == 1 && length(new.names) == 1
    c = LK._prolog_flag_table_get(new, w)
    @test c !== nothing && c !== f && sym_text(c.a) == "three"
    @test (c.flags & LK.FF_ISLOCAL) != 0

    # the engine that is copied may run in another thread: its cache of atom words is neither read nor written, the caller's is (S13POOLLINT)
    maker = LK.PL_local_data{_DF}(gd)
    empty!(ld.atom_words)
    empty!(maker.atom_words)
    @test length(LK.copyPrologFlagTable(gd, ld, maker).entries) == 1
    @test isempty(ld.atom_words) && !isempty(maker.atom_words)
    ld.prompt_first = k
    empty!(maker.atom_words)
    LK.copy_local_data!(LK.alloc_thread(gd).thread_data, ld, LK.PL_thread_attr(), maker)
    @test isempty(ld.atom_words) && length(maker.atom_words) >= 2     # the flag's name and value, the prompts
    ld.prompt_first = nothing

    # the end of a thread takes its table (freePrologLocalData, pl-setup.c:1790-1794); the creator's stays
    other = LK.PL_local_data{_DF}(gd)
    other.prolog_flag_table = LK.copyPrologFlagTable(gd, ld)
    d = LK._prolog_flag_table_get(other.prolog_flag_table, w)
    LK.freePrologLocalData!(other)
    @test other.prolog_flag_table === nothing && (d.flags & LK.FT_MASK) == LK.FT_INTEGER
    @test (f.flags & LK.FT_MASK) == LK.FT_ATOM && sym_text(f.a) == "three"

    # the end of a table: the flags are emptied, the global one stays
    LK.destroyPrologFlagTable!(gd, ld)
    @test ld.prolog_flag_table === nothing
    @test (f.flags & LK.FT_MASK) == LK.FT_INTEGER && sym_text(c.a) == "three"
    @test LK.lookupFlag(gd, w, ld) === g && sym_text(g.a) == "two"
    @test LK.copyPrologFlagTable(gd, ld) === nothing
    @test LK.destroyPrologFlagTable!(gd, ld) === nothing       # NULL: nothing to do
end

# WHITE BOX: PL_set_prolog_flag (pl-fli.c:5806-5880), each type, through a term and, while the I/O is not up, outright
@testset "S13DIVFLAG: PL_set_prolog_flag sets an atom, an integer and a Boolean flag, with its FF_* bits" begin
    gd = LK.PL_global_data{_DF}()
    ld = LK.PL_local_data{_DF}(gd)
    for up in (true, false)
        ld.IO_initialised = up
        s = up ? "up" : "down"
        @test LK.PL_set_prolog_flag(gd, ld, "zz_a_" * s, "text", LK.FF_READONLY)
        @test LK.PL_set_prolog_flag(gd, ld, "zz_i_" * s, 42)
        @test LK.PL_set_prolog_flag(gd, ld, "zz_b_" * s, true)
        fa = LK.current_prolog_flag(gd, "zz_a_" * s, ld)
        @test fa !== nothing && sym_text(fa.a) == "text"
        @test (fa.flags & LK.FT_MASK) == LK.FT_ATOM && (fa.flags & LK.FF_READONLY) != 0
        fi = LK.current_prolog_flag(gd, "zz_i_" * s, ld)
        @test fi !== nothing && fi.i == 42 && (fi.flags & LK.FT_MASK) == LK.FT_INTEGER
        @test (fi.flags & LK.FF_READONLY) == 0
        fb = LK.current_prolog_flag(gd, "zz_b_" * s, ld)
        @test fb !== nothing && sym_text(fb.a) == "true" &&
            (fb.flags & LK.FT_MASK) == LK.FT_BOOL
    end
    # the I/O is down: tty_control owns its mask bit
    @test LK.PL_set_prolog_flag(gd, ld, "tty_control", false)
    @test !LK.truePrologFlag(ld, LK.PLFLAG_TTY_CONTROL)
    @test LK.PL_set_prolog_flag(gd, ld, "tty_control", true)
    @test LK.truePrologFlag(ld, LK.PLFLAG_TTY_CONTROL)
end
