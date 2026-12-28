# ORIGINAL: S13THIN3 - logic that lacked under a marker in pl-h*.c to pl-r*.c and os/, against swipl 11.1.0 (af9e2e7e).
#   * OPTIONS: `-d topic` switches the debug topic; an unknown one is reported and ends the process with status 1 (pl-init.c
#     parseCommandLineOptions). Asked: `swipl -d WORD -q -f none -g "writeln(x)" -g halt`, its standard error and its status.
#   * RECORDS: `recorded_external` reports a record of another word length or version (pl-rec.c). Read off the C: fast_term_serialized/2 checks the
#     record first and fails without a word (swipl: `no` for the three byte strings below), so no program reaches the report.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# the database, the local data and the arguments left after the options `words`; a halt is noted, not done
function _t3_parse(words::Vector{String})
    gd = LK.PL_global_data{_T3}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_T3}(gd)
    left = LK.parseCommandLineOptions(gd, ld, gd.options, gd.cmdline, words)
    return gd, ld, left
end

_t3_messages(ld) = String[sym_text(m[2]) for m in ld.messages]

@testset "parseCommandLineOptions: -d topic" begin
    # (word, standard error, the status of the exit: `nothing` where swipl ran on and wrote x)
    rows = [
        ("0", String[], nothing),
        ("MSG_VMI", String[], nothing),
        ("foo", ["ERROR: Unknown debug topic: foo\n"], 1),
        ("MSG_VMI,foo", ["ERROR: Unknown debug topic: foo\n"], 1),
        ("foo,3", ["ERROR: Unknown debug topic: foo\n"], 1)
    ]
    for (word, err, status) in rows
        gd, ld, left = _t3_parse(["-d", word, "-q", "x"])
        @test left == ["x"] && gd.options.silent                    # the word is taken, the options go on
        @test _t3_messages(ld) == err
        @test (isempty(gd.halt_exited) ? nothing : first(gd.halt_exited)) == status
    end
    @test 10 in _t3_parse(["-d", "MSG_VMI"])[1].debug_topics        # MSG_VMI
    @test _t3_parse(["-d"])[3] === nothing                          # no word: the usage
end

@testset "recorded_external: a record of another word length or version is reported" begin
    rows = [
        (UInt8[97, 1, 1], "PL_recorded_external(): Incompatible word-length (32)\n"),
        (UInt8[130, 1, 1], "PL_recorded_external(): Incompatible version (4, current 3)\n")
    ]
    for (bytes, err) in rows
        gd = LK.PL_global_data{_T3}()
        ld = LK.PL_local_data{_T3}(gd)
        fid = LK.PL_open_foreign_frame(ld)
        t = LK.PL_new_term_ref(ld)
        @test !LK.recorded_external(ld, bytes, 0, t)
        @test _t3_messages(ld) == [err]
        @test !LK.recorded_external(ld, bytes, length(bytes), t)    # checked first: no report
        @test length(ld.messages) == 1
        LK.PL_close_foreign_frame(ld, fid)
    end
end
