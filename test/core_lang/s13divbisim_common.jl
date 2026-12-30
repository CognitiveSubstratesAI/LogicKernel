# ORIGINAL: the harness of test_s13divbisim_*_swipl.jl (S13DIVBISIM2); no swipl-devel counterpart.
# One program, test_s13divbisim_<name>.pl, run by the kernel's `main` in this process as `swipl -q -f none -F none <file>`; its standard
# output is compared, line by line, with test_s13divbisim_<name>.out: swipl 11.1.0's on the same file, checked live where `swipl` is on PATH.
using Test, LogicKernel
const LK = LogicKernel
# The including test file has included term_under_test.jl.
const _DB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The standard output of the kernel's `main` on the program `path`."
function _db_kernel(path::String)::String
    gd = LK.PL_global_data{_DB}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_DB}(gd)
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer())
    out = IOBuffer()
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, out)
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())
    LK.main(gd, ld, String["swipl", "-q", "-f", "none", "-F", "none", path])
    LK.Sflush(uo)
    LK.Sflush(ue)
    return String(take!(out))
end

function _db_check(name::String)
    pl = joinpath(@__DIR__, "test_s13divbisim_$name.pl")
    expected = read(joinpath(@__DIR__, "test_s13divbisim_$name.out"), String)
    @testset "S13DIVBISIM $name: the kernel answers as swipl 11.1.0 ($(LK_TERM_IMPL))" begin
        el = split(expected, '\n')
        kl = split(_db_kernel(pl), '\n')
        @test length(el) > 1
        @test length(kl) == length(el)
        for i in 1:min(length(kl), length(el))
            @test (i, kl[i]) == (i, el[i])
        end
        swipl =
            get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
        if swipl === nothing
            @info "S13DIVBISIM $name NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked)."
        else
            live = read(
                pipeline(
                    addenv(`$swipl -q -f none -F none $pl`, "LC_ALL" => "C");
                    stdin=devnull, stderr=devnull
                ),
                String
            )
            @test live == expected                              # the .out is swipl's, still
        end
    end
end
