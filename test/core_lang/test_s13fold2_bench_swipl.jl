# ORIGINAL: swipl-devel's bench programs (vendor/swipl-bench: those with a BSD licence or in the public domain) load and answer once (S13FOLD2).
# test/core_lang/test_s13fold2_bench_swipl.jl — the files are upstream's, byte for byte; one small call of each program and its own `top` give what
# swipl 11.1.0 gives (the .out; the command is in the .pl); upstream's run.pl runs all of them. Times are not looked at: tools/bench_upstream.sh.
# Needs the home tree (julia tools/build_home.jl).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _FB_ROOT = pkgdir(LogicKernel)
const _FB_DIR = joinpath(_FB_ROOT, "vendor", "swipl-bench")

"The kernel's `main` on `swipl <args>` with the standard streams in buffers and the exit seam off: status and stdout."
function _fb_run(args::Vector{String})
    gd = LK.PL_global_data{_FB}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_FB}(gd)
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer(""))
    out, err = IOBuffer(), IOBuffer()
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, out)
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    r = LK.main(gd, ld, String["swipl", "-q", "-f", "none", "-F", "none", args...])
    LK.Sflush(uo)
    LK.Sflush(ue)
    text = String(take!(err))
    isempty(text) || println(stderr, text)
    return r & 0xff, split(String(take!(out)), '\n'; keepempty=false)
end

# the programs run.pl knows: ours of vendor/swipl-bench/programs.pl
const _FB_PROGRAMS = [
    m[1] for m in
    eachmatch(r"^program\((\w+), \d+\)\."m, read(joinpath(_FB_DIR, "programs.pl"), String))
]

@testset "S13FOLD2 vendor/swipl-bench is upstream's, and programs.pl names its programs" begin
    rows = Dict{String, String}()
    for l in eachline(joinpath(_FB_ROOT, "tools", "swipl_bench_blobs.txt"))
        startswith(l, '#') && continue
        m = match(r"^100(?:644|755) blob ([0-9a-f]{40})\t(.+)$", l)
        rows[m[2]] = m[1]
    end
    @test length(rows) == 17
    for (p, id) in rows
        @test readchomp(`git hash-object --no-filters $(joinpath(_FB_DIR, p))`) == id
    end
    present = [
        relpath(joinpath(d, f), _FB_DIR) for (d, _, files) in walkdir(_FB_DIR) for
        f in files
    ]
    @test sort!(present) == sort!([collect(keys(rows)); "programs.pl"])
    @test length(_FB_PROGRAMS) == 15
    @test sort(["programs/$p.pl" for p in _FB_PROGRAMS]) ==
        sort!(filter(startswith("programs/"), collect(keys(rows))))
end

@testset "S13FOLD2 each bench program loads and answers as in swipl ($(LK_TERM_IMPL))" begin
    status, got = _fb_run([
        "-g",
        "go",
        "-t",
        "halt",
        joinpath(@__DIR__, "test_s13fold2_bench_swipl.pl"),
        "--",
        _FB_DIR
    ])
    want = readlines(joinpath(@__DIR__, "test_s13fold2_bench_swipl.out"))
    @test length(want) == length(_FB_PROGRAMS)
    @test status == 0
    @test got == want
end

@testset "S13FOLD2 upstream's run.pl runs every program once ($(LK_TERM_IMPL))" begin
    status, got = _fb_run([joinpath(_FB_DIR, "run.pl"), "--csv", "--speedup=1000000"])
    @test status == 0
    @test [first(split(l, ',')) for l in got] == ["program"; _FB_PROGRAMS]      # a program whose `top` fails has no row
end
