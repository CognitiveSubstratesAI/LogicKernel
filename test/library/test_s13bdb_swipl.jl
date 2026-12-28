# ORIGINAL: a differential of the foreign library bdb4pl (packages/bdb/bdb4pl.c) against swipl 10.1.20 built with this
# C file (swipl-ld -shared, libdb 5.3).
# test/library/test_s13bdb_swipl.jl — one program (test_s13bdb_swipl.pl): the rows t(Name, Line) compared with
# test_s13bdb_swipl.out, written by that swipl (the swipl on PATH has no bdb package, so no live run), and the rows
# d(Name, Line), the `# DIVERGES` of packages/bdb/bdb4pl.jl, compared with our exact answers below. Database files and
# environment homes are made in a temporary working directory.
# NOT RUN when written (edit-only, S13BDB3): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BDB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _BDB_PL = joinpath(@__DIR__, "test_s13bdb_swipl.pl")
const _BDB_OUT = joinpath(@__DIR__, "test_s13bdb_swipl.out")
const _BDB_NROWS = 61

# 10.1.21 (packages-bdb c4b1cf0, 840fcff), values from the C and upstream's test_bdb.pl; the installed swipl is 10.1.20 and does
# not give these answers. No live run.
const _BDB_SYNC = [
    "s01 ex(syntax_error(bdb_illegal_data))",
    "s02 ex(syntax_error(bdb_illegal_data))",
    "s03 ex(syntax_error(bdb_illegal_data))",
    "s04 ex(syntax_error(bdb_illegal_data))",
    "s05 ex(syntax_error(bdb_illegal_data))",
    "s06 yes(4)",
    "s07 ex(syntax_error(bdb_illegal_data))",
    "s08 yes([f(x)])",
    "s09 yes(sleepycat)",
    raw"s10 ex(representation_error(nul_terminated_string('a\0\b')))",       # swipl-devel f22d8c51b
    raw"s11 ex(representation_error(nul_terminated_string('a\0\b')))"
]

# DIVERGES (pinned): the C of 10.1.20 unifies a recorded term in d01/d02 (10.1.21 answers as we do) and uses a cursor
# or database that is gone in d03-d07, so these are our exact answers, not the oracle's.
const _BDB_DIVERGES = [
    "d01 yes(['A b'])",
    "d02 yes([42])",
    "d03 yes(x)",
    "d04 ex(permission_error(access,closed_bdb,bdb))",
    "d05 ex(permission_error(access,closed_bdb,bdb))",
    "d06 ex(permission_error(access,closed_bdb,bdb))",
    "d07 yes(x)"
]

# The rows of S13BDB2's mutant list: no swipl here has the package, so the answers are read from bdb4pl.c and libdb 5.3.
const _BDB_ROWS_W = [
    "w01 yes([a-1])",
    "w02 ex(permission_error(start,transaction,bdb_env))",
    "w03 ex(type_error(bool,maybe))",
    "w04 yes(x)",
    "w05 yes('<bdb>(')",
    "w06 yes(x)",
    "w07 ex(type_error(db,foo))",
    "w08 yes([b-2])",
    "w09 no",
    "w10 yes([a,b]-[a,b])",
    "w11 yes([b])",
    "w12 yes(x)",
    "w13 no",
    "w14 yes('<bdb_env>(')",
    "w15 yes([233,8364])",
    "w16 yes([1-[a],2-[b],3-[c]])",
    "w17 yes(db-same)"
]

"Load the program into a fresh database: its engine."
function _bdb_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    gd.initialised = true                         # PL_initialise's tail has run: PL_license calls license/2 at once
    st, ball = LK.load_file!(gd, ld, _BDB_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_bdb_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows `pred(NAME, Line)`, `n` of them, on a fresh engine."
function _bdb_kernel(::Type{T}, pred::Symbol, n::Int) where {T}
    ld = _bdb_load(T)
    lines = String[]
    for i in 1:n
        name = string(pred) * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, pred), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        found = false
        for a in LK.query_answers(ld, _bdb_qualified(T, :user, g))
            found = true
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        found || push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _bdb_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13BDB: library(bdb) == swipl's answers (the .out), through a program" begin
    want = readlines(_BDB_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _BDB_NROWS
    @test count(contains(" yes("), want) >= 35
    @test count(contains(" ex("), want) >= 21
    @test count(endswith(" no"), want) >= 5
    cd(mktempdir()) do
        _bdb_same(_bdb_kernel(_BDB, :t, _BDB_NROWS), want)
    end
end

@testset "S13SYNCP: data of another type, the license (10.1.21)" begin
    cd(mktempdir()) do
        _bdb_same(_bdb_kernel(_BDB, :s, length(_BDB_SYNC)), _BDB_SYNC)
    end
end

@testset "S13BDB: the forced differences of packages/bdb/bdb4pl.jl" begin
    cd(mktempdir()) do
        _bdb_same(_bdb_kernel(_BDB, :d, length(_BDB_DIVERGES)), _BDB_DIVERGES)
    end
end

@testset "S13BDB2: transactions, blobs, cursors and bdb_del/2 of packages/bdb/bdb4pl.jl" begin
    cd(mktempdir()) do
        _bdb_same(_bdb_kernel(_BDB, :w, length(_BDB_ROWS_W)), _BDB_ROWS_W)
    end
end

# A wait inside libdb (difference 7 of packages/bdb/bdb4pl.jl): the other thread waits for a page while this one holds it and
# a Julia task asks for collections. The answers are those of swipl 11.1.0 with this C file, built with swipl-ld's flags. A
# libdb call that is not `gc_safe` never returns here: the collection waits for it, and the holder waits for the collection.
# Nothing in that process can end the wait, so it runs in a process of its own with a time limit.
@testset "S13THIN14: a collection while another thread waits for a lock of libdb" begin
    code = """
    using LogicKernel
    const LK = LogicKernel
    include($(repr(joinpath(@__DIR__, "..", "term_under_test.jl"))))
    const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
    ended = Threads.Atomic{Bool}(false)
    n = Threads.Atomic{Int}(0)
    collector = Threads.@spawn while !ended[]
        GC.gc(false)
        Threads.atomic_add!(n, 1)
        sleep(0.05)
    end
    cd(mktempdir()) do                  # the engine takes its working directory from the process when it is made
        gd = LK.PL_global_data{T}()
        ld = LK.PL_local_data{T}(gd)
        gd.initialised = true
        first(LK.load_file!(gd, ld, $(repr(_BDB_PL)))) === :ok || error("load failed")
        for name in ("g01", "g02")
            g = LK.mk_expr(T, T[lk_sym(T, :g), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))])
            q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
            for a in LK.query_answers(ld, q)
                println(name, " ", LK.sym_text(LK.child(LK.child(a, 3), 3)))
            end
        end
    end
    ended[] = true
    wait(collector)
    println(n[] > 0 ? "collected" : "not collected")
    """
    cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=4,1 --project=$(pkgdir(LogicKernel)) -e $code`
    out = joinpath(mktempdir(), "out")
    # on the reference term type whatever type this file runs on: the wait is libdb's, and a child of another type compiles the kernel anew
    cmd = addenv(cmd, "LOGICKERNEL_TERM" => "reference")
    p = run(pipeline(ignorestatus(cmd); stdout=out); wait=false)
    finished = timedwait(() -> process_exited(p), 600.0; pollint=1.0) === :ok
    finished || kill(p, Base.SIGKILL)
    wait(p)
    @test finished
    _bdb_same(
        String.(split(read(out, String), '\n'; keepempty=false)),
        ["g01 yes(true-3)", "g02 yes(true-3)", "collected"]
    )
end

# bdb4pl.c lookup_flag: `if ( !PL_get_bool_ex(arg, &v) ) return F_ERROR;`. In a call the pending error hides the answer.
@testset "S13BDB2: a flag that is no Boolean is an error, not a false flag (BDB2-30)" begin
    ld = LK.PL_local_data{_BDB}(LK.PL_global_data{_BDB}())
    flag(v) = begin
        t = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t, lk_sym(_BDB, v))
        LK.bdb_lookup_flag(ld, LK.dbenv_flags, lk_sym(_BDB, :create), t)
    end
    @test flag(Symbol("true")) == LK.DB_CREATE
    @test flag(Symbol("false")) == 0
    @test ld.exception_term == 0
    @test flag(:maybe) == LK.BDB_F_ERROR
    @test ld.exception_term != 0
end
