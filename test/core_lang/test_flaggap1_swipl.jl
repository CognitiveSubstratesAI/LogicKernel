# ORIGINAL: FLAGGAP1's gate (pl-prologflag.c: lock_shared_value, unlock_shared_value, unify_shared_prolog_flag, free_oneof, freePrologFlag,
# copySymbolPrologFlagTable, freeSymbolPrologFlagTable, register_local_flag, abi_version_dict, setABIVersionPrologFlag; the pin 18168e629eab)
# test/core_lang/test_flaggap1_swipl.jl — the shared-value lock of the Prolog flags and the elements of a thread's flag table. Seven row groups:
#   1. lock_shared_value / unlock_shared_value: a `FF_SHARED` flag (`theme`) takes `gd.prolog_flag.shared_mutex`, another flag (`iso`) does not.
#   2. unify_shared_prolog_flag, keep_flag and set_flag_value through PROLOG: the rows of test_flaggap1_swipl.pl, run in order in one database;
#      EVERY expected value is swipl 10.1.20's own answer (test_flaggap1_swipl.out, kept beside the program; with `swipl` on PATH the live
#      answers are compared with it too). After each row the mutex is free again.
#   3. the lock is TAKEN where upstream takes it: a second task holds the mutex, and the query of each row (a read of a shared flag, a set of
#      each flag type, the conversion of keep_flag) must not finish before the mutex is released; a read or a set of an unshared flag must.
#      Hand-written: no swipl predicate shows a lock (pl-prologflag.c :1137-1175 keep_flag, :1362/:1423/:1491-1513 set_flag_value, :2301-2302).
#   4. a flag that is not shared is answered from the mask, not from a copy (`unify_shared_prolog_flag`'s copy has no mask bit): hand-written.
#   5. free_oneof (a no-op: the values are the garbage collector's), freePrologFlag, freeSymbolPrologFlagTable, copySymbolPrologFlagTable:
#      hand-written white-box rows (no swipl predicate reaches the hooks of a thread's table).
#   6. register_local_flag against an explicit table: hand-written.
#   7. abi_version_dict / setABIVersionPrologFlag: the SHAPE is swipl's (`abi{built_in, foreign_interface, qlf, qlf_min_load, record, vmi}`, read
#      access, type term: evidence/FLAGGAP1/abi_probe.pl, abi_probe.out); the numbers are arbitrary (swipl's are its build's) and are pinned
#      here by hand, each key a different number.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

const _PL_FILE = joinpath(@__DIR__, "test_flaggap1_swipl.pl")
const _OUT_FILE = joinpath(@__DIR__, "test_flaggap1_swipl.out")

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

# every solution of `proc` called with `args`, the arguments read back; false as the second result when the query ended on an exception
function run_query(
    gd, ld, proc, args::Vector{_TL}; limit::Int=500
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

# the one answer line of a row `name` that has the answer `ans` for its `R`: `t_x t_x(R)`
rowline(name::String, ans::_TL) = name * " " * enc(mk_expr(_TL, _TL[_tls(name), ans]))

"The kernel's line for each row of `names` of the program `path` (after `post(gd, ld)` ran), whether the mutex of the shared values was free after it, and the live states."
function fg_run(
    path::String, names::Vector{String}; post=(gd, ld) -> nothing
)::Tuple{Vector{String}, Vector{Bool}, Vector{Int}}
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::_TL)]
    post(gd, ld)
    free = Bool[]
    lives = Int[]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
        else
            sols, ok = run_query(gd, ld, proc, _vars(1))
            parts = String[enc(mk_expr(_TL, _TL[_tls(name), s[1]])) for s in sols]
            ok || push!(parts, "exception")
            push!(out, join([name; parts], " "))
        end
        push!(free, !islocked(gd.prolog_flag.shared_mutex))
        push!(lives, LK.live_states(ld))
    end
    return out, free, lives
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
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""

"swipl's lines for the rows `names` of `path` (the file is consulted first)."
function swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

"The names of the rows of a program: its `<prefix>_<id>(` clause heads, in order of appearance."
function row_names(path::String, prefix::String="t")::Vector{String}
    rx = Regex("^(" * prefix * "_[a-z0-9_]+)\\(", "m")
    return unique(String[m.captures[1] for m in eachmatch(rx, read(path, String))])
end

const _SWIPL = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
_SWIPL === nothing &&
    @info "FLAGGAP1 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here. The pinned answers still run; the live comparison runs in tools/run_tests.sh and CI."

# ── group 1: lock_shared_value / unlock_shared_value ──────────────────────────────────────────────────────────────────────────
@testset "lock_shared_value/unlock_shared_value: a FF_SHARED flag takes the mutex, another flag does not" begin
    gd = LK.PL_global_data{_TL}()
    m = gd.prolog_flag.shared_mutex
    @test m isa ReentrantLock && !islocked(m)
    theme = LK.current_prolog_flag(gd, "theme")
    iso = LK.current_prolog_flag(gd, "iso")
    @test theme !== nothing && (theme.flags & LK.FF_SHARED) != 0          # pl-prologflag.c :2244: the only shared flag of the build
    @test iso !== nothing && (iso.flags & LK.FF_SHARED) == 0

    # an unshared flag: neither call touches the mutex
    @test LK.lock_shared_value(gd, iso) === nothing
    @test !islocked(m)
    @test LK.unlock_shared_value(gd, iso) === nothing
    @test !islocked(m)

    # a shared flag: held between the calls, by this task and not by another
    @test LK.lock_shared_value(gd, theme) === nothing
    @test islocked(m)
    @test !fetch(@async trylock(m))
    # the mutex is recursive (the synchronisation fold of src/pl-thread.jl): a second lock by this task does not wait
    LK.lock_shared_value(gd, theme)
    LK.unlock_shared_value(gd, theme)
    @test islocked(m)
    @test LK.unlock_shared_value(gd, theme) === nothing
    @test !islocked(m)
    @test fetch(
        @async begin
            got = trylock(m)
            got && unlock(m)
            got
        end
    )
end

# ── group 2: the rows, run in Prolog, against swipl ──────────────────────────────────────────────────────────────────────────
@testset "shared flags, keep_flag, set_flag_value, oneof: the rows == swipl 10.1.20; the mutex is free after each row" begin
    names = row_names(_PL_FILE)
    @test length(names) == 34 && allunique(names)             # the rows of test_flaggap1_swipl.pl; `.out` has one line each
    pinned = String.(split(chomp(read(_OUT_FILE, String)), '\n'; keepempty=false))
    @test length(pinned) == length(names) + 1 && pinned[1] == "ok"
    @test all(startswith.(pinned[2:end], names .* " "))
    kl, free, lives = fg_run(_PL_FILE, names)
    @test length(kl) == length(pinned)
    for i in eachindex(pinned)
        @test (i, kl[i]) == (i, pinned[i])
    end
    @test all(free)                                           # no row leaves the mutex held, after a failure or an error either
    @test all(==(0), lives)
    # pinned by hand as well, so the comparison cannot pass with both sides wrong: the answers the rows are about
    byname = Dict(names[i] => kl[i + 1] for i in eachindex(names))
    @test byname["t_th1"] == rowline("t_th1", _tls("default"))
    @test byname["t_th4"] == rowline("t_th4", _tls("yes"))
    @test byname["t_th3"] == rowline("t_th3", _tls("no"))
    @test byname["t_cp1"] == rowline("t_cp1", _tls("distinct"))   # the copy of a term flag has fresh variables at each read
    @test byname["t_set5"] == rowline("t_set5", _tls("fresh"))
    @test occursin("[100,111,109,97,105,110,95,101,114,114,111,114]", byname["t_of3"])    # domain_error
    @test all(l -> !endswith(l, " undefined") && !occursin("exception", l), kl)
    if _SWIPL === nothing
        @test true
    else
        sw = swipl_lines(_PL_FILE, names)
        @test sw == pinned                                    # swipl's answers have not moved
    end
end

# ── group 3: the lock is taken where upstream takes it ───────────────────────────────────────────────────────────────────────
const _BLOCK_PROGRAM = raw"""
:- create_prolog_flag(zz_ba, a, [type(atom), shared(true)]).
:- create_prolog_flag(zz_bi, 5, [type(integer), shared(true)]).
:- create_prolog_flag(zz_bf, 2.5, [type(float), shared(true)]).
:- create_prolog_flag(zz_bt, g(a, b), [type(term), shared(true)]).
:- create_prolog_flag(zz_bb, true, [type(boolean), shared(true)]).
:- create_prolog_flag(zz_bk, 1, [type(integer), shared(true)]).
:- create_prolog_flag(zz_bn, 1, [type(integer)]).
b_rd_theme(R) :- current_prolog_flag(theme, default), R = done.
b_rd_term(R) :- current_prolog_flag(zz_bt, g(a, b)), R = done.
b_rd_int(R) :- '$current_prolog_flag'(zz_bi, 5, global, _, _), R = done.
b_set_atom(R) :- set_prolog_flag(zz_ba, b), R = done.
b_set_int(R) :- set_prolog_flag(zz_bi, 9), R = done.
b_set_float(R) :- set_prolog_flag(zz_bf, 3.5), R = done.
b_set_term(R) :- set_prolog_flag(zz_bt, h(1)), R = done.
b_set_bool(R) :- set_prolog_flag(zz_bb, false), R = done.
b_keep(R) :- create_prolog_flag(zz_bk, 7, [keep(true), shared(true), type(float)]), R = done.
f_rd(R) :- current_prolog_flag(zz_bn, 1), R = done.
f_rd_iso(R) :- current_prolog_flag(iso, false), R = done.
f_set(R) :- set_prolog_flag(zz_bn, 2), R = done.
f_keep(R) :- create_prolog_flag(zz_bn, 7, [keep(true), type(float)]), R = done.
"""

"Run the one-argument row `proc` in a task while ANOTHER task holds the mutex of the shared values: whether the query had not finished while the other task still held it, and its answers once the mutex was released."
function held_run(gd, ld, proc)::Tuple{Bool, Vector{Vector{_TL}}, Bool}
    m = gd.prolog_flag.shared_mutex
    held = Base.Event()
    release = Base.Event()
    holder = @async begin
        lock(m)
        notify(held)
        wait(release)
        unlock(m)
    end
    wait(held)
    q = @async run_query(gd, ld, proc, _vars(1))
    for _ in 1:50                                             # a query that takes no lock ends within the first turns of the scheduler
        istaskdone(q) && break
        yield()
    end
    blocked = !istaskdone(q)
    notify(release)
    wait(holder)
    sols, ok = fetch(q)
    return blocked, sols, ok
end

@testset "the lock of the shared values is taken by a read, a set and the conversion of keep_flag of a shared flag, and only by those" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    path = joinpath(mktempdir(), "block.pl")
    write(path, _BLOCK_PROGRAM)
    st, _ = LK.load_file!(gd, ld, path)
    @test st === :ok
    @test !islocked(gd.prolog_flag.shared_mutex)
    # (row, blocked while another task holds the mutex)
    cases = [
        ("b_rd_theme", true),          # pl_prolog_flag5 -> unify_shared_prolog_flag (:2301-2302)
        ("b_rd_term", true),           # the same, a term flag: the record is copied under the lock
        ("b_rd_int", true),            # '$current_prolog_flag'/5, the access and type unified from the flag
        ("b_set_atom", true),          # set_flag_value FT_ATOM
        ("b_set_int", true),           # FT_INTEGER
        ("b_set_float", true),         # FT_FLOAT
        ("b_set_term", true),          # FT_TERM
        ("b_set_bool", true),          # FT_BOOL
        ("b_keep", true),              # keep_flag: the conversion of an integer flag to float
        ("f_rd", false),               # a flag that is not shared: no lock
        ("f_rd_iso", false),
        ("f_set", false),
        ("f_keep", false)
    ]
    @test Set(first.(cases)) == Set(vcat(row_names(path, "b"), row_names(path, "f")))
    for (name, expect_blocked) in cases
        proc = LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd))
        @test proc !== nothing && LK.isDefinedProcedure(gd, proc)
        blocked, sols, ok = held_run(gd, ld, proc)
        @test (name, blocked) == (name, expect_blocked)
        @test ok && length(sols) == 1 && enc(sols[1][1]) == enc(_tls("done"))
        @test (name, islocked(gd.prolog_flag.shared_mutex)) == (name, false)
    end
    # the values were stored: the rows are not read-only probes
    cur = LK.resolveProcedure(gd, _tls("current_prolog_flag"), 2, LK.MODULE_user(gd))
    sols, ok = run_query(gd, ld, cur, _TL[_tls("zz_bi"), _vars(1)[1]])
    @test ok && length(sols) == 1 && lk_value(sols[1][2]) == 9
    @test !islocked(gd.prolog_flag.shared_mutex)
end

# ── group 4: a flag that is not shared is answered from the mask ───────────────────────────────────────────────────────────
@testset "an unshared flag is answered from the mask, not from a copy (the copy of unify_shared_prolog_flag has no mask bit)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    proc = LK.resolveProcedure(gd, _tls("current_prolog_flag"), 2, LK.MODULE_user(gd))
    sols, ok = run_query(gd, ld, proc, _TL[_tls("iso"), _vars(1)[1]])
    @test ok && length(sols) == 1 && sym_text(sols[1][2]) == "false"
    ld.prolog_flag_mask |= LK.prologFlagMask(LK.PLFLAG_ISO)     # the bit moves, the atom of the flag stays `false`
    sols, ok = run_query(gd, ld, proc, _TL[_tls("iso"), _vars(1)[1]])
    @test ok && length(sols) == 1 && sym_text(sols[1][2]) == "true"
    @test sym_text(LK.current_prolog_flag(gd, "iso").a) == "false"
    # a shared flag answers from its value
    sols, ok = run_query(gd, ld, proc, _TL[_tls("theme"), _vars(1)[1]])
    @test ok && length(sols) == 1 && sym_text(sols[1][2]) == "default"
end

# ── group 5: free_oneof, freePrologFlag, copySymbolPrologFlagTable, freeSymbolPrologFlagTable ──────────────────────────────────
@testset "free_oneof drops a reference on each value; the values stay in the record" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    of = LK.oneof_t{_TL}(_TL[_tls("a"), _tls("b")], 0)
    function refs(x)
        w = LK._atom_word!(ld, x)
        rec = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
        return LK.ATOM_REF_COUNT(@atomic rec.references)
    end
    before = map(refs, of.values)
    foreach(x -> LK.PL_register_atom(ld, x), of.values)         # the references free_oneof gives back
    @test LK.free_oneof(ld, of) === nothing
    @test map(refs, of.values) == before
    @test length(of.values) == 2 && of.references == 0

    # clean_prolog_flag: the last reference goes, the flag lets go of the oneof, the values stay
    LK.setPrologFlag(gd, "zz_fo", LK.FT_ATOM, "a")
    f = LK.current_prolog_flag(gd, "zz_fo")
    of1 = LK.oneof_t{_TL}(_TL[_tls("a"), _tls("b")], 1)
    f.oneof = of1
    foreach(x -> LK.PL_register_atom(ld, x), of1.values)
    LK.clean_prolog_flag(ld, f)
    @test f.oneof === nothing && of1.references == 0 && length(of1.values) == 2
    # another flag still holds a reference: the oneof stays with this flag
    of2 = LK.oneof_t{_TL}(_TL[_tls("a"), _tls("b")], 2)
    f.oneof = of2
    LK.clean_prolog_flag(ld, f)
    @test f.oneof === of2 && of2.references == 1 && length(of2.values) == 2

    # set_oneof, through create_prolog_flag/3 with other atoms: the first oneof loses its last reference, keeps its values; the flag holds the second
    d = mktempdir()
    write(
        joinpath(d, "one.pl"), ":- create_prolog_flag(zz_o3, a, [type(oneof([a, b]))]).\n"
    )
    write(
        joinpath(d, "two.pl"), ":- create_prolog_flag(zz_o3, b, [type(oneof([a, b]))]).\n"
    )
    write(
        joinpath(d, "three.pl"),
        ":- create_prolog_flag(zz_o3, b, [type(oneof([a, b, c]))]).\n"
    )
    @test LK.load_file!(gd, ld, joinpath(d, "one.pl"))[1] === :ok
    old = LK.current_prolog_flag(gd, "zz_o3").oneof
    @test old !== nothing && old.references == 1 && length(old.values) == 2
    # the same atoms: the flag keeps its oneof (`oneof_equal`, swipl-devel 8f911f8a6, 11.0.4: the flag may be a published one)
    @test LK.load_file!(gd, ld, joinpath(d, "two.pl"))[1] === :ok
    @test LK.current_prolog_flag(gd, "zz_o3").oneof === old && old.references == 1
    @test LK.load_file!(gd, ld, joinpath(d, "three.pl"))[1] === :ok
    now = LK.current_prolog_flag(gd, "zz_o3").oneof
    @test now !== nothing && now !== old
    @test old.references == 0 && length(old.values) == 2
    @test length(now.values) == 3
end

@testset "freePrologFlag, freeSymbolPrologFlagTable and copySymbolPrologFlagTable act on the flag and its pushed values" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    LK.setPrologFlag(gd, "zz_fp", LK.FT_ATOM, "a")
    f = LK.current_prolog_flag(gd, "zz_fp")
    of = LK.oneof_t{_TL}(_TL[_tls("a"), _tls("b")], 1)
    f.oneof = of
    foreach(x -> LK.PL_register_atom(ld, x), of.values)
    f.pushed = LK.copy_prolog_flag(ld, f)                          # a pushed value: the second reference
    @test of.references == 2

    # copySymbolPrologFlagTable: an equal flag, no pushed stack, one more reference to the oneof
    cp = LK.copySymbolPrologFlagTable(ld, _tls("zz_fp"), f)
    @test cp !== f && cp.pushed === nothing
    @test cp.flags == f.flags && sym_text(cp.a) == "a" && cp.oneof === of
    @test of.references == 3

    # freeSymbolPrologFlagTable: the copy is emptied (an integer flag without value), its reference gone
    @test LK.freeSymbolPrologFlagTable(ld, _tls("zz_fp"), cp) === nothing
    @test (cp.flags & LK.FT_MASK) == LK.FT_INTEGER && cp.i == 0 && cp.f == 0.0
    @test sym_text(cp.a) == "false" && cp.pushed === nothing
    @test of.references == 2

    # freePrologFlag: the flag and the pushed value it holds are emptied
    @test LK.freePrologFlag(ld, f) === nothing
    @test (f.flags & LK.FT_MASK) == LK.FT_INTEGER && f.i == 0 && sym_text(f.a) == "false"
    @test f.pushed === nothing && of.references == 0 && length(of.values) == 2

    # a term flag: the copy has its own record
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, mk_expr(_TL, _TL[_tls("f"), _tls("a"), _tls("b")]))
    LK.setPrologFlag(gd, ld, "zz_ft", LK.FT_TERM, t)
    LK.PL_close_foreign_frame(ld, fid)
    ft = LK.current_prolog_flag(gd, "zz_ft")
    @test ft.t !== nothing
    cpt = LK.copySymbolPrologFlagTable(ld, _tls("zz_ft"), ft)
    @test cpt !== ft && cpt.t !== nothing && (cpt.flags & LK.FT_MASK) == LK.FT_TERM
    LK.freeSymbolPrologFlagTable(ld, _tls("zz_ft"), cpt)
    @test (cpt.flags & LK.FT_MASK) == LK.FT_INTEGER && cpt.t === nothing
    @test ft.t !== nothing
end

# ── group 6: register_local_flag ──────────────────────────────────────────────────────────────────────────────────────────────
@testset "register_local_flag marks the flag local and adds it to the table given, once" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    tab = LK.prolog_flag_table{_TL}()
    @test isempty(tab.entries) && isempty(tab.table) && !islocked(tab.shared_mutex)
    k = _tls("zz_loc")
    f = LK.prolog_flag{_TL}(UInt32(LK.FT_INTEGER), _tls("false"))
    @test (f.flags & LK.FF_ISLOCAL) == 0
    @test LK.register_local_flag(ld, tab, k, f) === nothing
    @test (f.flags & LK.FF_ISLOCAL) != 0 && (f.flags & LK.FT_MASK) == LK.FT_INTEGER
    @test length(tab.entries) == 1 && tab.entries[1] === f
    @test length(tab.names) == 1 && sym_text(tab.names[1]) == "zz_loc"
    w = LK._atom_word!(ld, k)
    @test tab.table[w] === f && length(tab.table) == 1
    # a second flag lands in the second slot
    g = LK.prolog_flag{_TL}(UInt32(LK.FT_INTEGER), _tls("false"))
    LK.register_local_flag(ld, tab, _tls("zz_loc2"), g)
    @test tab.entries[2] === g && tab.table[LK._atom_word!(ld, _tls("zz_loc2"))] === g
    @test length(tab.names) == 2 && sym_text(tab.names[2]) == "zz_loc2"
    # the key is added once: pl-prologflag.c asserts it is new
    h = LK.prolog_flag{_TL}(UInt32(LK.FT_INTEGER), _tls("false"))
    @test_throws AssertionError LK.register_local_flag(ld, tab, k, h)
    @test length(tab.entries) == 2
    # the database's own table is not touched
    @test LK.current_prolog_flag(gd, "zz_loc") === nothing
end

# ── group 7: abi_version_dict, setABIVersionPrologFlag ──────────────────────────────────────────────────────────────────────
# the program: the dict the flag holds, as the keys and numbers `nums` give them (in the order of PL_version_info's arguments)
function _abi_program(nums::NTuple{6, Int})::String
    fi, rec, qlf, qload, vmi, built = nums
    pairs = "[built_in-$built, foreign_interface-$fi, qlf-$qlf, qlf_min_load-$qload, record-$rec, vmi-$vmi]"
    return join(
        [
            "t_abi1(R) :- current_prolog_flag(abi_version, D), is_dict(D, Tag), findall(K-V, get_dict(K, D, V), Ps), msort(Ps, S),",
            "    ( Tag == abi, S == $pairs -> R = ok ; R = got(Tag, S) ).",
            "t_abi2(R) :- '\$current_prolog_flag'(abi_version, V, global, A, T), ( is_dict(V), A == read, T == term -> R = ok ; R = got(A, T) ).",
            "t_abi3(R) :- catch(( set_prolog_flag(abi_version, x), E = none ), error(E, _), true),",
            "    ( E == permission_error(modify, flag, abi_version) -> R = ok ; R = got(E) ).",
            ""
        ],
        "\n"
    )
end

@testset "abi_version_dict and setABIVersionPrologFlag define the read-only flag abi_version with the dict abi{…}" begin
    names = ["t_abi1", "t_abi2", "t_abi3"]
    ok_lines = String[rowline(n, _tls("ok")) for n in names]
    first_nums = (3, 4, 68, 67, 11, 22)       # foreign_interface, record, qlf, qlf_min_load, vmi, built_in: one number each
    second_nums = (30, 40, 680, 670, 110, 220)
    d = mktempdir()

    # the constructor of the database defines it (pl-setup.c:178), with the numbers `PL_version_info` answers
    nums0 = Tuple(
        Int(LK.PL_version_info(w)) for w in (
            LK.PL_VERSION_FLI, LK.PL_VERSION_REC, LK.PL_VERSION_QLF, LK.PL_VERSION_QLF_LOAD,
            LK.PL_VERSION_VM, LK.PL_VERSION_BUILT_IN
        )
    )
    p0 = joinpath(d, "abi0.pl")
    write(p0, _abi_program(nums0))
    kl0, free0, _ = fg_run(p0, names; post=(gd, ld) -> nothing)
    @test kl0 == vcat(["ok"], ok_lines)
    @test all(free0)
    # swipl 11.1.0 has 2, 3, 73 and 68 for the first four (its `vmi` and `built_in` sign its own tables)
    @test nums0[1:4] == (2, 3, 73, 68)

    p1 = joinpath(d, "abi1.pl")
    write(p1, _abi_program(first_nums))
    kl, free, lives = fg_run(
        p1, names; post=(gd, ld) -> LK.setABIVersionPrologFlag(gd, ld, first_nums)
    )
    @test kl == vcat(["ok"], ok_lines)
    @test all(free) && all(==(0), lives)

    # a second call (the flag exists, no FF_KEEP): the same flag, the value replaced; still read-only
    p2 = joinpath(d, "abi2.pl")
    write(p2, _abi_program(second_nums))
    sizes = Ref((0, 0))
    function twice(gd, ld)
        LK.setABIVersionPrologFlag(gd, ld, first_nums)
        sizes[] = (length(gd.prolog_flag.table), length(gd.prolog_flag.entries))
        LK.setABIVersionPrologFlag(gd, ld, second_nums)
        @test sizes[] == (length(gd.prolog_flag.table), length(gd.prolog_flag.entries))
        f = LK.current_prolog_flag(gd, "abi_version")
        @test f !== nothing && (f.flags & LK.FF_READONLY) != 0
        @test (f.flags & LK.FT_MASK) == LK.FT_TERM && f.t !== nothing
    end
    kl2, free2, _ = fg_run(p2, names; post=twice)
    @test kl2 == vcat(["ok"], ok_lines)
    @test all(free2)

    # abi_version_dict alone: the dict is put into the term reference
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @test LK.abi_version_dict(ld, t, first_nums) === true
    LK.PL_close_foreign_frame(ld, fid)
end
