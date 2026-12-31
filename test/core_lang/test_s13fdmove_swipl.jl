# ORIGINAL: `set_system_IO/3` with streams that hold a descriptor (os/pl-file.c `set_system_IO`), against swipl 11.1.0
# test/core_lang/test_s13fdmove_swipl.jl — a move changes the descriptors of the PROCESS, so every goal that moves one runs in a child Julia through
# `main`; the test process's own 0, 1 and 2 are never moved. The expected lines are what swipl 11.1.0 (af9e2e7e) wrote for the same program
# (test_s13fdmove_swipl.pl), its standard input a pipe, asked 2026-12-30.
# NOT RUN when written (edit-only, S13FDMOVE).

using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "child_run.jl"))

const _FM_PL = joinpath(@__DIR__, "test_s13fdmove_swipl.pl")

# the child: a new database of the reference term type, given to `main`, which ends the process
const _FM_CHILD = raw"""
using Test, LogicKernel
const LK = LogicKernel
include(ARGS[1])
const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
gd = LK.PL_global_data{T}()
ld = LK.PL_local_data{T}(gd)
exit(LK.main(gd, ld, vcat(["swipl", "-q", "-f", "none", "-F", "none"], ARGS[2:end])))
"""

"Run `goal(Dir)` of the program in a child process, standard input a pipe: its standard output and the directory."
function _fm_child(goal::String)
    dir = mktempdir()
    term = joinpath(@__DIR__, "..", "term_under_test.jl")
    project = dirname(Base.active_project())
    args = ["-g", "$goal('$dir'),halt", _FM_PL]
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$project -e $_FM_CHILD $term $args`,
        "LOGICKERNEL_TERM" => "reference"       # descriptors are the same for each term type
    )
    out = IOBuffer()
    p, _ = lk_run_child("S13FDMOVE $goal", cmd; stdin=IOBuffer("pipe_in\n"), stdout=out)
    @test p.exitcode == 0
    return String(take!(out)), dir
end

@testset "set_system_IO/3 with three file streams: descriptors 0, 1 and 2 follow" begin
    out, dir = _fm_child("moved")
    @test out == "before\n"                     # nothing after the move reaches the old standard output
    @test read(joinpath(dir, "out.txt"), String) ==
        "after_write\nfrom_shell\nread(hello(world))\nstd(0,1,2)\nfile_kept_its_number\nafter_close\n"
    @test read(joinpath(dir, "err.txt"), String) ==
        "after_err\nfrom_shell_err\nto_err_stream\n"
end

@testset "set_system_IO/3: a file read whole at open leaves descriptor 0 at its end" begin
    out, _ = _fm_child("moved_at_end")
    @test out == "read(end_of_file)\n"
end

@testset "set_system_IO/3: a pipe stream moves onto 0" begin
    out, _ = _fm_child("moved_pipe")
    @test out == "through_the_pipe\n"
end

@testset "set_system_IO/3: a stream without a descriptor, and the copy of the output, are refused" begin
    out, _ = _fm_child("refused")
    @test out == "domain_error\ndomain_error\n"
end

@testset "an atom a built-in makes at run time keeps no reference: \$atom_references/2 and \$atom_completions/2" begin
    out, _ = _fm_child("references")
    none = [
        "atom_codes", "atom_chars", "atom_string", "atom_concat", "sub_atom", "upcase_atom",
        "name", "term_to_atom", "atom_to_term",
        "atomic_list_concat", "format_atom", "with_output_to", "read_term",
        "string_to_atom", "normalize_space", "file_base_name", "gensym",
        "wide", "exception"
    ]
    # swipl 11.1.0; the retracted clause still holds its atom
    @test split(out) == vcat(["$t-0-hidden" for t in none], "assert_retract-1-offered")
end
