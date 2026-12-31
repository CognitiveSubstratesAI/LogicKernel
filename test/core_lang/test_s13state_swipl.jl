# ORIGINAL: saved states (qsave_program/2, then `-x state`): one program saved and run again, expected lines from swipl 11.1.0.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — command lines and output files; no term is built by the test
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13ST = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# The expected lines were written by swipl 11.1.0 (af9e2e7e) on this program, saved by qsave_program/2 and run as
# `swipl -x STATE -- OUT a b`. The second line is the number of `file_search_path/2` answers: as many in the state as in
# the session that saved it (a multifile predicate with clauses of the boot files and of the libraries: none twice, none lost).
# The session counts after the save: a library that qsave_program/2 loads adds one (swipl 11.1.0: 101 before, 102 after and in the state).
const _S13ST_PROGRAM = raw"""
:- dynamic counter/1.
counter(1).
counter(2).
:- multifile user:portray/1.
user:portray('$s13state') :- true.
resource(msg, data, 'res.txt').
report :-
    current_prolog_flag(argv, [Out|Rest]),
    open(Out, write, S),
    findall(X, counter(X), Xs),
    ( open_resource(msg, R) -> read_string(R, _, T), close(R) ; T = none ),
    ( current_prolog_flag(saved_program_class, C) -> true ; C = none ),
    ( current_prolog_flag(saved_program, SP) -> true ; SP = none ),
    findall(a, user:portray('$s13state'), Ps),
    length(Ps, NP),
    atom_length(abc, N),
    findall(m, member(m, [m]), Ms),
    writeq(S, r(Rest, Xs, T, C, SP, NP, N, Ms)), nl(S),
    paths(Paths), writeq(S, Paths), nl(S),
    close(S).
paths(N) :- findall(A-B, user:file_search_path(A, B), Fs), length(Fs, N).
count(File) :- paths(N), open(File, write, S), writeq(S, N), nl(S), close(S).
"""

"Start a database with the command line `argv` and give back the calling task's engine; the database and whether the start ran to its end."
function _s13st_start(::Type{T}, argv::Vector{String}) where {T}
    mine = LK.GLOBAL_LD()
    try
        gd = LK._new_database(T, argv)
        gd.halt_exit = false                        # `halt` records its status; the process goes on
        ok = LK.PL_initialise!(gd, LK.PL_local_data{T}(gd), argv)
        return gd, ok
    finally
        LK.TLD_set_LD(mine)
    end
end

@testset "saved state round trip" begin
    mktempdir() do dir
        program = joinpath(dir, "sv.pl")
        write(program, _S13ST_PROGRAM)
        write(joinpath(dir, "res.txt"), "data(hello).\n")
        for (class, expected) in (
            ("runtime", "r([a,b],[1,2],\"data(hello).\\n\",runtime,true,1,3,[m])\n"),
            (
                "development",
                "r([a,b],[1,2],\"data(hello).\\n\",development,true,1,3,[m])\n"
            )
        )
            state = joinpath(dir, "state_" * class)
            out = joinpath(dir, "out_" * class)
            count = joinpath(dir, "count_" * class)
            goal = "consult('$program'),qsave_program('$state',[toplevel(halt),goal(report),class($class)]),count('$count')"
            # in the program's folder: resource/3's file is looked up from the working directory of the save, as in swipl
            cd(dir) do
                _s13st_start(
                    _S13ST, ["swipl", "-f", "none", "-F", "none", "-g", goal, "-t", "halt"]
                )
            end
            @test isfile(state)
            marker = joinpath(dir, "marker_" * class)
            mark = "open('$marker',write,S),close(S)"      # a -g of this command line: kept beside the state's goal
            # there too: a state of class `development` reads the file itself, from the working directory, and swipl raises elsewhere
            gd, _ = cd(dir) do
                _s13st_start(
                    _S13ST, ["swipl", "-x", state, "-g", mark, "--", out, "a", "b"]
                )
            end
            @test isfile(out) && isfile(count) &&
                read(out, String) == expected * read(count, String)
            @test isfile(marker)
            @test gd.resources_DB !== nothing
        end
    end
end

# As swipl 11.1.0 answers: the one entry of boot.prc is the system's program. Here that program is the booted template, and the entry is empty.
@testset "a plain start has a resource database" begin
    mktempdir() do dir
        out = joinpath(dir, "out")
        goal = "use_module(library(zip)),'\$rc_handle'(H),'\$rc_handle'(H2),(H==H2->true),zipper_members(H,L),catch(open_resource(nonx,_),error(E,_),true),open('$out',write,S),writeq(S,L-E),close(S)"
        _s13st_start(
            _S13ST, ["swipl", "-f", "none", "-F", "none", "-g", goal, "-t", "halt"]
        )
        @test read(out, String) ==
            "['\$prolog/state.qlf']-existence_error(resource,user:nonx)"
    end
end

# Statuses of swipl 11.1.0, which prints nothing for the first three: the error of qlfIsCompatible stays with the start that failed.
@testset "states that do not load" begin
    mktempdir() do dir
        header = [codeunits("SWI-Prolog state (www.swi-prolog.org)\n"); 0x00]
        states = (
            ("version", "\$prolog/state.qlf", [header; 0x94], 1),                      # version 10
            ("signature", "\$prolog/state.qlf", [header; 0x12; 0x81; 0x82], 1),        # version 73, VM signature 1
            ("magic", "\$prolog/state.qlf", Vector{UInt8}("ju"), 1),
            ("none", "x", Vector{UInt8}("j"), 134)                                     # no such entry: a fatal error
        )
        program = joinpath(dir, "mk.pl")
        write(
            program,
            """
            mk(File, Entry, Codes) :-
                open(File, write, S, [type(binary)]), zip_open_stream(S, Z, []),
                zipper_open_new_file_in_zip(Z, Entry, Fd, []), set_stream(Fd, type(binary)),
                forall('\$member'(C, Codes), put_byte(Fd, C)), close(Fd), zip_close_(Z, _), close(S).
            """
        )
        mk = join(
            ("mk('$(joinpath(dir, n))','$e',$(repr(Int.(c))))" for (n, e, c, _) in states),
            ','
        )
        _s13st_start(
            _S13ST,
            [
                "swipl",
                "-f",
                "none",
                "-F",
                "none",
                "-g",
                "consult('$program'),$mk",
                "-t",
                "halt"
            ]
        )
        for (name, _, _, status) in states
            argv = ["swipl", "-x", joinpath(dir, name)]
            mine = LK.GLOBAL_LD()
            try
                gd = LK._new_database(_S13ST, argv)
                gd.halt_exit = false
                @test LK.main(gd, LK.PL_local_data{_S13ST}(gd), argv; os_signals=false) ==
                    status
            finally
                LK.TLD_set_LD(mine)
            end
        end
    end
end

# ORIGINAL: upstream has one database per process, empty when the state comes; here one that was started from the template says so.
@testset "a state for a database that has a program" begin
    mktempdir() do dir
        state = joinpath(dir, "state")
        goal = "qsave_program('$state',[toplevel(halt),goal(true)])"
        _s13st_start(
            _S13ST, ["swipl", "-f", "none", "-F", "none", "-g", goal, "-t", "halt"]
        )
        mine = LK.GLOBAL_LD()
        try
            gd = LK.PL_global_data{_S13ST}()
            gd.halt_exit = false
            ld = LK.PL_local_data{_S13ST}(gd)
            @test_throws LK.NotPortedError LK.PL_initialise!(gd, ld, ["swipl", "-x", state])
        finally
            LK.TLD_set_LD(mine)
        end
    end
end

@testset "-x with no saved state" begin
    mktempdir() do dir
        junk = joinpath(dir, "junk")
        write(junk, "junk\n")
        for bad in (joinpath(dir, "nonexist"), junk)
            gd, ok = _s13st_start(_S13ST, ["swipl", "-x", bad])
            @test !ok
            @test gd.halt_exited == [134]           # swipl: a fatal error, abort()
        end
    end
end
