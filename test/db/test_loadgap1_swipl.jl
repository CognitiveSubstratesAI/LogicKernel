# ORIGINAL: LOADGAP1 — a differential of the shared-object loader of pl-load.c (src/pl-load.jl: open_shared_object/2,3, close_shared_object/1,
# call_shared_object_function/2, PL_dlopen/PL_dlerror/PL_dlsym/PL_dlclose, blocked_unload_shared_objects, find_dl_entry) against swipl at the pin
# test/db/test_loadgap1_swipl.jl — ONE program of rows `t(Name, Answer)` run in order on the kernel (the rows share the handle table `gd.dl`, as
# swipl's rows share one process) and compared with test_loadgap1_swipl.out, the answers of swipl 10.1.20 (the pin) to evidence/LOADGAP1/probe_open.pl
# (a copy; its rows o01-o04, o07-o14, c01-c05, f01-f03, s01-s15). The `_NNN` variable of an error's context is normalised to `A` on both sides: the
# program prints each answer with numbervars.
#   * Rows o05 (`resolve(bad)`) and o06 (`visibility(bad)`) are HAND-WRITTEN (kernel only; see `atom_domain_error` in src/pl-load.jl):
#     `domain_error(resolve, bad)` and
#     `domain_error(visibility, bad)` are pinned for the kernel only, and swipl's live run (below) leaves them out.
#   * Row s09 is the handle consumed by a failed unification: `open_shared_object(libc, foo)` is false, yet the handle id 4 is taken (the entry is made
#     before the unify, pl-load.c): s10 gets id 5, and the later row s14 (`H == 5`) is therefore false.
#   * The last testsets are LK-ONLY: the constants and the four `PL_dl*` calls, the decision of `blocked_unload_shared_objects` (VALGRIND_OPTS), the entries
#     of `gd.dl` after the rows, and the flags `load(false)` and `delete(false)` seen through a library that the process has not loaded (the rows are
#     skipped when the machine has no such library).
# NOT RUN when written (edit-only, LOADGAP2): every expectation on the kernel is UNVERIFIED on the kernel: the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _LG_OUT = joinpath(@__DIR__, "test_loadgap1_swipl.out")
const _LG_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# the rows swipl answers (the .out); the order is the order of the probe: the handle ids depend on it
const _LG_NAMES = [
    "o01", "o02", "o03", "o04", "o07", "o08", "o09", "o10", "o11", "o12", "o13", "o14",
    "c01", "c02", "c03", "c04", "c05", "f01", "f02", "f03",
    "s01", "s02", "s03", "s04", "s05", "s06", "s07", "s08", "s09", "s10", "s11", "s12",
    "s13", "s14", "s15"
]

# `r(Goal, Line)`: the probe's catch, the answer printed with numbervars (so the unbound context is `A`)
const _LG_HEAD = raw"""
r(G, L) :- catch(( call(G) -> R = true ; R = false ), E, R = raised(E)),
    copy_term(R, R2), numbervars(R2, 0, _),
    format(atom(L), "~W", [R2, [quoted(true), numbervars(true)]]).
"""

# the probe's rows, one for one (the file name and the options are the probe's)
const _LG_ROWS = raw"""
t(o01, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _), L).
t(o02, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, []), L).
t(o03, L) :- r(open_shared_object(_, _), L).
t(o04, L) :- r(open_shared_object(f(x), _), L).
t(o07, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, [load(false)]), L).
t(o08, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, [now(true), global(true), delete(false), deepbind(true)]), L).
t(o09, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, [resolve(now), visibility(local)]), L).
t(o10, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, [resolve(lazy), visibility(global)]), L).
t(o11, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, [resolve(1)]), L).
t(o12, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, foo), L).
t(o13, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, [now(maybe)]), L).
t(o14, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, [unknown_opt(1)]), L).
t(c01, L) :- r(close_shared_object(0), L).
t(c02, L) :- r(close_shared_object(999), L).
t(c03, L) :- r(close_shared_object(foo), L).
t(c04, L) :- r(close_shared_object(_), L).
t(c05, L) :- r(close_shared_object(1.0), L).
t(f01, L) :- r(call_shared_object_function(999, foo), L).
t(f02, L) :- r(call_shared_object_function(foo, foo), L).
t(f03, L) :- r(call_shared_object_function(_, foo), L).
% a loadable object: libc.so.6 (the handles count from 1 in a fresh database)
t(s01, L) :- r((open_shared_object('libc.so.6', H1), H1 == 1), L).
t(s02, L) :- r(call_shared_object_function(1, rand), L).
t(s03, L) :- r(call_shared_object_function(1, lk_no_such_symbol), L).
t(s04, L) :- r(call_shared_object_function(1, "rand"), L).
t(s05, L) :- r(call_shared_object_function(1, 42), L).
t(s06, L) :- r(call_shared_object_function(1, f(x)), L).
t(s07, L) :- r((open_shared_object('libc.so.6', H2, [resolve(now), visibility(local)]), H2 == 2), L).
t(s08, L) :- r(open_shared_object('libc.so.6', 3, []), L).
t(s09, L) :- r(open_shared_object('libc.so.6', foo), L).
t(s10, L) :- r(open_shared_object('libc.so.6', _, [load(false)]), L).
t(s11, L) :- r(close_shared_object(1), L).
t(s12, L) :- r(close_shared_object(1), L).
t(s13, L) :- r(call_shared_object_function(1, rand), L).
t(s14, L) :- r((open_shared_object('libc.so.6', H3), H3 == 5), L).
t(s15, L) :- r(close_shared_object(2), L).
"""

# the two rows swipl does not answer: written by hand, the intended error (see the header)
const _LG_BAD_ROWS = raw"""
t(o05, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, [resolve(bad)]), L).
t(o06, L) :- r(open_shared_object('/nonexistent/lk_nosuch.so', _, [visibility(bad)]), L).
"""
const _LG_BAD_WANT = [
    "o05" => "raised(error(domain_error(resolve,bad),context(system:open_shared_object/3,A)))",
    "o06" => "raised(error(domain_error(visibility,bad),context(system:open_shared_object/3,A)))"
]

"The goal `user:t(name, L)`, `L` a variable."
function _lg_goal(::Type{T}, name::String)::T where {T}
    g = LK.mk_expr(
        T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
    )
    return LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
end

"The kernel's answers (`NAME => answer`) of the rows `names` of `t/2` of the program `rows`, in order, and the database and engine they ran in."
function _lg_kernel(::Type{T}, rows::String, names::Vector{String}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    got = Pair{String, String}[]
    mktempdir() do d
        f = joinpath(d, "rows.pl")
        write(f, _LG_HEAD * rows)
        st, ball = LK.load_file!(gd, ld, f)
        @test st === :ok && ball === nothing
        for name in names
            n = 0
            for a in LK.query_answers(ld, _lg_goal(T, name))
                n += 1
                push!(got, name => LK.sym_text(LK.child(LK.child(a, 3), 3)))
            end
            n == 0 && push!(got, name => "NOROW")
        end
    end
    return got, gd, ld
end

"swipl's answers as the .out holds them: `NAME => answer`, the `_NNN` of a context variable written `A`."
function _lg_want(path::String)::Vector{Pair{String, String}}
    out = Pair{String, String}[]
    for line in readlines(path)
        m = match(r"^t\((\w+),(.*)\)$"s, line)
        m === nothing && error("a row of $path is not t(Name,Answer): $line")
        push!(out, String(m[1]) => replace(String(m[2]), r"(?<![A-Za-z0-9])_[0-9]+" => "A"))
    end
    return out
end

"Print the pairs that differ, whole, then require the two equal."
function _lg_same(got, want)
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "LOADGAP1: the shared-object predicates == swipl's answers (the .out), through a program" begin
    want = _lg_want(_LG_OUT)
    # non-vacuity: every row answered, the rows in the probe's order, errors and successes of the loader among them
    @test first.(want) == _LG_NAMES && length(want) == 35
    @test count(startswith("raised(error(shared_object(open,"), last.(want)) == 6
    @test count(startswith("raised("), last.(want)) == 20
    @test count(==("true"), last.(want)) == 8 && count(==("false"), last.(want)) == 7
    got, gd, ld = _lg_kernel(_LG, _LG_ROWS, _LG_NAMES)
    @test !any(==("NOROW"), last.(got))
    _lg_same(got, want)
end

@testset "LOADGAP1: resolve(bad) and visibility(bad) raise domain_error (hand-written)" begin
    # o05/o06: kernel-only rows, see `atom_domain_error` in src/pl-load.jl
    got, _, _ = _lg_kernel(_LG, _LG_BAD_ROWS, ["o05", "o06"])
    _lg_same(got, _LG_BAD_WANT)
end

@testset "LOADGAP1 oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_LG_OUT)) == 35
    if _LG_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_loadgap1_swipl.out)"
    else
        drv = raw"""
main :- current_prolog_flag(argv, Av), last(Av, P), consult(P),
    forall(t(N, L), format("~w ~w~n", [N, L])).
"""
        live = mktempdir() do d
            prog = joinpath(d, "rows.pl")
            # swipl's own rows only: the rows o05/o06 are not in this program
            write(prog, _LG_HEAD * _LG_ROWS)
            f = joinpath(d, "drv.pl")
            write(f, drv)
            cmd = `$(_LG_SWIPL) -f none -q -g main -t halt $f -- $prog`
            lines = split(
                chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n'
            )
            [
                String(split(l, ' '; limit=2)[1]) => String(split(l, ' '; limit=2)[2])
                for l in lines
            ]
        end
        _lg_same(live, _lg_want(_LG_OUT))
    end
end

@testset "LOADGAP1 LK-ONLY: the handle table after the rows" begin
    got, gd, ld = _lg_kernel(_LG, _LG_ROWS, _LG_NAMES)
    # s01, s07, s08, s09 (a failed unify), s10, s14 (a failed `H == 5`): six entries, ids 1..6 in the order opened
    @test gd.dl.plid == 6
    @test [e.id for e in gd.dl.entries] == collect(1:6)
    @test all(e -> LK.sym_text(e.file) == "libc.so.6", gd.dl.entries)
    # s11 closed 1 and s15 closed 2: their handles are NULL, the others are not
    @test gd.dl.entries[1].dlhandle == C_NULL && gd.dl.entries[2].dlhandle == C_NULL
    @test all(e -> e.dlhandle != C_NULL, gd.dl.entries[3:6])
    # the decision of blocked_unload_shared_objects is made at the first close and cached (VALGRIND_OPTS unset in CI)
    haskey(ENV, "VALGRIND_OPTS") || @test gd.dl.vg == 0
    LK.cleanupForeign(gd)
    @test gd.dl.plid == 0 && isempty(gd.dl.entries)
end

@testset "LOADGAP1 LK-ONLY: the constants and the PL_dl* calls (glibc, Linux)" begin
    @test LK.RTLD_LAZY == 0x1 && LK.RTLD_NOW == 0x2 && LK.RTLD_NOLOAD == 0x4 &&
        LK.RTLD_DEEPBIND == 0x8
    @test LK.RTLD_GLOBAL == 0x100 && LK.RTLD_NODELETE == 0x1000
    @test LK.PL_dlopen("/nonexistent/lk_nosuch.so", LK.RTLD_LAZY) == C_NULL
    msg = LK.PL_dlerror()
    @test occursin("cannot open shared object file", msg) &&
        startswith(msg, "/nonexistent/lk_nosuch.so")
    h = LK.PL_dlopen("libc.so.6", LK.RTLD_NOW)
    @test h != C_NULL
    @test LK.PL_dlsym(h, "rand") != C_NULL
    @test LK.PL_dlsym(h, "lk_no_such_symbol") == C_NULL
    @test LK.PL_dlclose(h) == 0
    @test LK.PL_dlsym(C_NULL, "malloc") != C_NULL               # RTLD_DEFAULT: the whole process
end

@testset "LOADGAP1 LK-ONLY: blocked_unload_shared_objects decides once, from VALGRIND_OPTS" begin
    gd1 = LK.PL_global_data{_LG}()
    withenv("VALGRIND_OPTS" => "--lk-test") do
        @test LK.blocked_unload_shared_objects(gd1) === true
        @test gd1.dl.vg == 1
    end
    @test LK.blocked_unload_shared_objects(gd1) === true       # cached: the variable is unset again
    gd2 = LK.PL_global_data{_LG}()
    withenv("VALGRIND_OPTS" => nothing) do
        @test LK.blocked_unload_shared_objects(gd2) === false
        @test gd2.dl.vg == 0
    end
    withenv("VALGRIND_OPTS" => "--lk-test") do
        @test LK.blocked_unload_shared_objects(gd2) === false  # cached: set after the decision
    end
end

# libraries of glibc's own that nothing in the Julia process has to have loaded: `RTLD_NOLOAD` then answers NULL
const _LG_CANDIDATES = [
    "libanl.so.1", "libBrokenLocale.so.1", "libutil.so.1", "libnss_dns.so.2",
    "libresolv.so.2", "libthread_db.so.1", "libnss_files.so.2"
]
"The libraries of `_LG_CANDIDATES` that are not loaded in this process, can be loaded, and are unloaded again by `dlclose`."
function _lg_unloaded_candidates()::Vector{String}
    out = String[]
    for c in _LG_CANDIDATES
        LK.PL_dlopen(c, LK.RTLD_LAZY | LK.RTLD_NOLOAD) == C_NULL || continue
        h = LK.PL_dlopen(c, LK.RTLD_LAZY)
        h == C_NULL && continue
        LK.PL_dlclose(h)
        LK.PL_dlopen(c, LK.RTLD_LAZY | LK.RTLD_NOLOAD) == C_NULL && push!(out, c)
    end
    return out
end
"Whether `c` is loaded in this process now (a NOLOAD open, closed again at once)."
function _lg_loaded(c::String)::Bool
    h = LK.PL_dlopen(c, LK.RTLD_LAZY | LK.RTLD_NOLOAD)
    h == C_NULL && return false
    LK.PL_dlclose(h)
    return true
end

# the rows with the library filled in at the placeholder CAND / OTHERLIB (the program is plain text: no interpolation)
const _LG_NL_ROWS = raw"""
t(n1, L) :- r(open_shared_object('CAND', _, [load(false)]), L).
t(n2, L) :- r((open_shared_object('CAND', H), H == 1), L).
t(n3, L) :- r(open_shared_object('CAND', _, [load(false)]), L).
t(n4, L) :- r(close_shared_object(1), L).
"""
const _LG_DEL_ROWS = raw"""
t(d1, L) :- r((open_shared_object('CAND', H), H == 1), L).
t(d2, L) :- r(close_shared_object(1), L).
t(d3, L) :- r((open_shared_object('OTHERLIB', H, [delete(false)]), H == 2), L).
t(d4, L) :- r(close_shared_object(2), L).
"""

@testset "LOADGAP1 LK-ONLY: load(false), close and delete(false) seen through a library the process has not loaded" begin
    cands = _lg_unloaded_candidates()
    if isempty(cands)
        @test_skip "no glibc library of the list is unloaded and loadable here"
    else
        c = first(cands)
        got, gd, _ = _lg_kernel(
            _LG, replace(_LG_NL_ROWS, "CAND" => c), ["n1", "n2", "n3", "n4"]
        )
        # n1: nothing is loaded, load(false) answers false and takes no handle; n2 loads it (id 1); n3 finds it loaded (id 2); n4 closes id 1
        _lg_same(got, ["n1" => "false", "n2" => "true", "n3" => "true", "n4" => "true"])
        @test gd.dl.plid == 2 && length(gd.dl.entries) == 2
        # id 1 is closed, id 2 still holds the library
        @test _lg_loaded(c)
        LK.cleanupForeign(gd)
        @test !_lg_loaded(c)             # every handle closed (the cleanup loop): the library is unloaded again
        # a second library: the plain open and close unload it, delete(false) keeps it
        if length(cands) >= 2
            c2 = cands[2]
            rows2 = replace(_LG_DEL_ROWS, "OTHERLIB" => c2, "CAND" => c)
            got2, _, _ = _lg_kernel(_LG, rows2, ["d1", "d2", "d3", "d4"])
            _lg_same(got2, ["d1" => "true", "d2" => "true", "d3" => "true", "d4" => "true"])
            @test !_lg_loaded(c)         # the default close unloads (dlclose)
            @test _lg_loaded(c2)         # delete(false): RTLD_NODELETE keeps it mapped after the close
        else
            @test_skip "only one unloaded library: the delete(false) row is skipped"
        end
    end
end
