# ORIGINAL: S13MAN (audit D-1757) — one manual from its sources: tools/build_doc.jl's three programs, then library(help) over the result.
# test_s13man_section.pl (rows t(Name, Line)) is run on the kernel and compared with test_s13man_section.out, written by swipl 11.1.0
# (af9e2e7e, built with INSTALL_DOCUMENTATION=ON: only then has it library(help)) from the same program and the same sources.
# The second testset holds the plan of tools/build_doc.jl to upstream's sources: it runs nothing.
# No source of a manual is in this repository: both testsets take them from a checkout of swipl-devel that has the commit of the pin
# (LOGICKERNEL_UPSTREAM_SWIPL_DEVEL, else ~/dev-zone/swipl-devel). CI's test jobs check one out, so there a missing checkout FAILS;
# a local run without one skips both testsets and says so.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "..", "tools", "build_doc.jl"))
const _S13MAN = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S13MAN_PL = joinpath(@__DIR__, "test_s13man_section.pl")
const _S13MAN_OUT = joinpath(@__DIR__, "test_s13man_section.out")
const _S13MAN_NROWS = 7
const _S13MAN_UP = get(
    ENV,
    "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL",
    joinpath(homedir(), "dev-zone", "swipl-devel")
)
const _S13MAN_HAVE = ispath(joinpath(_S13MAN_UP, ".git"))

"The kernel's lines `NAME ANSWER` of the rows, run in a temporary directory."
function _s13man_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    lines = String[]
    cd(mktempdir()) do
        doc_upstream(_S13MAN_UP, ["ltx2htm", "paxos"], joinpath(pwd(), "upstream"))
        st, ball = LK.load_file!(gd, ld, _S13MAN_PL)
        @test st === :ok && ball === nothing
        for i in 1:_S13MAN_NROWS
            name = "t" * lpad(i, 2, '0')
            g = LK.mk_expr(
                T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
            )
            q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
            n = 0
            for a in LK.query_answers(ld, q)
                n += 1
                push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
            end
            n == 0 && push!(lines, name * " NOROW")
        end
    end
    return lines
end

# the message of doc_upstream names the git commands that fetch what a checkout has not: it needs no checkout
@testset "S13MAN: without upstream's sources tools/build_doc.jl says how to get them" begin
    message(f) =
        try
            f()
            "(no error)"
        catch e
            sprint(showerror, e)
        end
    dir = mktempdir()
    for source in ("", dir)
        m = message(() -> doc_upstream(source, ["paxos"], joinpath(dir, "out")))
        @test occursin("git clone https://github.com/SWI-Prolog/swipl-devel", m)
        @test occursin("checkout $(doc_pin())", m)
    end
    run(`git -C $dir init -q`)
    m = message(() -> doc_upstream(dir, ["paxos"], joinpath(dir, "out")))
    @test occursin("git -C $dir fetch origin $(doc_pin())", m)
    @test !ispath(joinpath(dir, "out"))
end

if _S13MAN_HAVE || get(ENV, "CI", "") == "true"
    @test _S13MAN_HAVE
    @testset "S13MAN: the manual of packages/paxos, built and read by help/1" begin
        got = _s13man_kernel(_S13MAN)
        want = readlines(_S13MAN_OUT)
        for i in 1:max(length(got), length(want))
            g = get(got, i, "(none)")
            w = get(want, i, "(none)")
            g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
        end
        @test length(want) == _S13MAN_NROWS
        @test got == want
    end

    @testset "S13MAN: the steps of tools/build_doc.jl and upstream's sources" begin
        up = mktempdir()
        doc_upstream(_S13MAN_UP, ["ltx2htm"; [p.dir for p in _BD_PACKAGES]], up)
        man = joinpath(up, "man")
        packages = joinpath(up, "packages")
        parts = doc_parts(DocTree(man, packages, "work", "out"))
        @test length(parts) == 33 && allunique(p.name for p in parts)
        steps = [s for p in parts for s in p.steps]
        # every source is there, every program too, and no file is made twice
        sources = [a for s in steps for a in s.args if isabspath(a)]
        @test length(sources) > 100
        @test filter(!ispath, sources) == String[]
        @test all(
            p -> isfile(doc_program(DocTree(man, packages, "", ""), p)),
            (:doc2tex, :pldoc2tex, :select, :latex2html)
        )
        @test allunique((s.dir, s.out) for s in steps)
        # man/lib/library.plx reads each lib/*.tex with \input{x} or \InputIfFileExists{x}{}{}: each is made by a step
        made = Set(basename(s.out) for s in first(parts).steps)
        inputs = [
            m[1] * ".tex" for m in eachmatch(
                r"^\\(?:input|InputIfFileExists)\{([^}]+)\}"m,
                read(joinpath(man, "lib", "library.plx"), String)
            )
        ]
        @test length(inputs) > 50
        # 11.0.4's library.plx:68-69 reads two chapters that the release has no source and no build rule for
        @test filter(!in(made), inputs) == ["prologautotable.tex", "prologcallcycles.tex"]
        # every .plx of man/ is read by a step, but the guides of other systems and the two chapters upstream does not read either
        read_ = Set(basename(a) for a in sources)
        @test sort!([f for f in readdir(man) if endswith(f, ".plx") && !(f in read_)]) ==
            ["heaps.plx", "windows.plx"]
    end
else
    @info "test_s13man_section: SKIPPED, no swipl-devel checkout at $_S13MAN_UP: the manual's sources are not in this repository"
    @testset "S13MAN: the manual needs a swipl-devel checkout" begin
        @test_skip _S13MAN_HAVE
    end
end
