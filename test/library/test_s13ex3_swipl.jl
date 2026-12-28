# ORIGINAL: S13EX3, upstream's demo, benchmark and test programs of packages/inclpr, chr, clib, tipc, odbc, paxos and table
# test/library/test_s13ex3_swipl.jl — (1) every file parses with our reader into the terms swipl 10.1.20 reads: ONE
# program (test_s13ex3_swipl.pl: t(File, Line)) on both sides, swipl's lines in test_s13ex3_swipl.out; (2) the two programs
# that need nothing external are run: inclpr's test_inclpr/0 and table's bug/1. The pin's swipl has neither library(inclpr)
# nor library(table) installed, so the expectations of (2) are upstream's own: test_inclpr writes a message for every
# failed check (and halts), so it must succeed and write nothing; bug/1 compares 'noot\u00e8one' with 'noot\u00e8two'
# under the order table aat_new (o before t: `<`, packages/table/order.c compare_strings). The other programs need
# processes, sockets, TIPC, an ODBC source or a CHR benchmark run and are only parsed.
# NOT RUN when written (edit-only, S13EX3): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _EX3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _EX3_PL = joinpath(@__DIR__, "test_s13ex3_swipl.pl")
const _EX3_OUT = joinpath(@__DIR__, "test_s13ex3_swipl.out")
const _EX3_ROOT = normpath(joinpath(@__DIR__, "..", ".."))
const _EX3_FILES = String[
    "packages/inclpr/benchmarks.pl",
    "packages/inclpr/test_inclpr.pl",
    "packages/chr/Benchmarks/benches.pl",
    "packages/chr/Benchmarks/bool.chr",
    "packages/chr/Benchmarks/fib.chr",
    "packages/chr/Benchmarks/fibonacci.chr",
    "packages/chr/Benchmarks/fulladder.chr",
    "packages/chr/Benchmarks/leq.chr",
    "packages/chr/Benchmarks/primes.chr",
    "packages/chr/Benchmarks/ta.chr",
    "packages/chr/Benchmarks/wfs.chr",
    "packages/chr/Benchmarks/zebra.chr",
    "packages/chr/Examples/bool.chr",
    "packages/chr/Examples/chrdif.chr",
    "packages/chr/Examples/chrfreeze.chr",
    "packages/chr/Examples/family.chr",
    "packages/chr/Examples/fib.chr",
    "packages/chr/Examples/fibonacci.chr",
    "packages/chr/Examples/gcd.chr",
    "packages/chr/Examples/leq.chr",
    "packages/chr/Examples/listdom.chr",
    "packages/chr/Examples/primes.chr",
    "packages/chr/Examples/deadcode.pl",
    "packages/clib/demo/cgidemo.pl",
    "packages/clib/demo/fork.pl",
    "packages/clib/demo/pipe.pl",
    "packages/clib/demo/win.pl",
    "packages/clib/stresssocket.pl",
    "packages/tipc/demo/tipc_examples.pl",
    "packages/tipc/demo/tipc_test.pl",
    "packages/odbc/demo/wordnet.pl",
    "packages/paxos/demo/multicast.pl",
    "packages/paxos/demo/udp_paxos.pl",
    "packages/table/test.pl"
]
const _EX3_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program: argv is the program, the root, the files
const _EX3_DRIVER = raw"""
main :- current_prolog_flag(argv, [P, Root|Files]), consult(P),
    forall(member(F, Files),
           ( atomic_list_concat([Root, '/', F], Path),
             forall(t(Path, L), format("~w ~w~n", [F, L])) )).
"""

"A database that records a halt instead of ending the process, with the program `file` loaded."
function _ex3_load(::Type{T}, file::String) where {T}
    gd = LK.PL_global_data{T}()
    gd.halt_exit = false
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, file)
    @test st === :ok && ball === nothing
    return (gd, ld)
end

"The goal `M:G`."
_ex3_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `FILE TERM` of the files."
function _ex3_kernel(::Type{T}) where {T}
    (_, ld) = _ex3_load(T, _EX3_PL)
    lines = String[]
    for f in _EX3_FILES
        g = LK.mk_expr(
            T,
            T[
                lk_sym(T, :t),
                lk_sym(T, Symbol(joinpath(_EX3_ROOT, f))),
                lk_var(T, UInt64(1))
            ]
        )
        for a in LK.query_answers(ld, _ex3_qualified(T, :user, g))
            push!(lines, f * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
    end
    return lines
end

"Print the first lines that differ, whole, then require the two equal."
function _ex3_same(got::Vector{String}, want::Vector{String})
    shown = 0
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        if g != w && shown < 10
            println(stderr, "  kernel: ", g, "\n  want:   ", w)
            shown += 1
        end
    end
    @test got == want
end

@testset "S13EX3: the reader reads upstream's programs as swipl does" begin
    want = readlines(_EX3_OUT)
    # non-vacuity: every file is there, has terms and was read to its end without a syntax error
    @test all(f -> isfile(joinpath(_EX3_ROOT, f)), _EX3_FILES)
    @test all(f -> count(startswith(f * " "), want) > 1, _EX3_FILES)
    @test count(endswith(" end_of_file"), want) == length(_EX3_FILES)
    @test !any(contains(" syntax_error("), want)
    _ex3_same(_ex3_kernel(_EX3), want)
end

@testset "S13EX3 oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test !isempty(readlines(_EX3_OUT))
    if _EX3_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13ex3_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _EX3_DRIVER)
        cmd = `$(_EX3_SWIPL) -f none -F none -q -g main -t halt $drv -- $(_EX3_PL) $(_EX3_ROOT) $(_EX3_FILES)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _ex3_same(live, readlines(_EX3_OUT))
    end
end

"The answers of `M:G` in `ld`, each as the instance of the goal."
_ex3_answers(ld, ::Type{T}, m::Symbol, g::T) where {T} =
    collect(LK.query_answers(ld, _ex3_qualified(T, m, g)))

@testset "S13EX3: inclpr's test_inclpr/0 succeeds and reports nothing [$(nameof(_EX3))]" begin
    T = _EX3
    (gd, ld) = _ex3_load(T, joinpath(_EX3_ROOT, "packages", "inclpr", "test_inclpr.pl"))
    # with_output_to(atom(A), test_inclpr:test_inclpr)
    out = LK.mk_expr(T, T[lk_sym(T, :atom), lk_var(T, UInt64(1))])
    goal = _ex3_qualified(T, :test_inclpr, lk_sym(T, :test_inclpr))
    g = LK.mk_expr(T, T[lk_sym(T, :with_output_to), out, goal])
    answers = _ex3_answers(ld, T, :user, g)
    @test length(answers) == 1
    # the captured text is empty: no "... error" and no "Basic constraint failure"
    if length(answers) == 1
        captured = LK.child(LK.child(LK.child(answers[1], 3), 2), 2)
        @test LK.sym_text(captured) == ""
    end
    @test isempty(gd.halt_exited)
end

# The kernel opens the name of a static extension when dlopen finds no object of that name (audit D-1705 item 1); a name outside the
# table raises, as swipl 10.1.20 does: `catch(open_shared_object(no_such_ext_xyz, H), error(shared_object(Op, _), _), true)` answers Op = open.
@testset "S13EX3: open_shared_object/2 knows the static extensions' names and no other [$(nameof(_EX3))]" begin
    T = _EX3
    gd = LK.PL_global_data{T}()
    gd.halt_exit = false
    ld = LK.PL_local_data{T}(gd)
    f(name, args...) = LK.mk_expr(T, T[lk_sym(T, name), args...])
    open_so(name) = f(:open_shared_object, lk_sym(T, name), lk_var(T, UInt64(1)))
    table = [String(first(r)) for r in LK.static_extensions]
    @test "inclpr" in table && !("no_such_ext_xyz" in table)
    @test length(_ex3_answers(ld, T, :user, open_so(:inclpr))) == 1
    err = f(
        :error,
        f(:shared_object, lk_var(T, UInt64(2)), lk_var(T, UInt64(3))),
        lk_var(T, UInt64(4))
    )
    caught = f(:catch, open_so(:no_such_ext_xyz), err, lk_sym(T, Symbol("true")))
    answers = _ex3_answers(ld, T, :user, caught)
    @test length(answers) == 1
    if length(answers) == 1
        ball = LK.child(LK.child(answers[1], 3), 3)
        @test LK.sym_text(LK.child(LK.child(ball, 2), 2)) == "open"
    end
end

@testset "S13EX3: table's test program, bug/1 [$(nameof(_EX3))]" begin
    T = _EX3
    (gd, ld) = _ex3_load(T, joinpath(_EX3_ROOT, "packages", "table", "test.pl"))
    g = LK.mk_expr(T, T[lk_sym(T, :bug), lk_var(T, UInt64(1))])
    answers = _ex3_answers(ld, T, :term_table, g)
    @test length(answers) == 1
    if length(answers) == 1
        @test LK.sym_text(LK.child(LK.child(answers[1], 3), 2)) == "<"
    end
    @test isempty(gd.halt_exited)
end
