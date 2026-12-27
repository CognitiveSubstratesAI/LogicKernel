# ORIGINAL: no swipl-devel counterpart. Runs one test file of upstream's own tests/ directory, unchanged, the way upstream's driver
# does (tests/test.pl run_test_script): the file is loaded and the predicate it exports under its own name is called. It is
# test/library/pk_tests_runner.jl over another directory. Included by the test_s13up_*.jl and test_s13thrup_*.jl files after term_under_test.jl.

include(joinpath(@__DIR__, "..", "library", "pk_tests_runner.jl"))

const _UP_PL = joinpath(@__DIR__, "up_tests_runner.pl")
const _UP_TESTS = normpath(
    joinpath(@__DIR__, "..", "..", "vendor", "swipl-devel", "tests")
)

"""
Run `tests/dir/file` of the vendored tree. `plunit=false`: a script without a plunit unit, which succeeds or fails as a whole.
`root` is the directory that holds `dir`, `also` names Prolog files loaded after up_tests_runner.pl. The directory is copied first: test_qlf.pl writes beside the files it compiles, and the
vendored tree must stay as it is.
`executable`, `passed`: as in `pk_run_test_file`.
"""
function up_run_test_file(
    ::Type{T}, dir::String, file::String; plunit::Bool=true, root::String=_UP_TESTS,
    also::Vector{String}=String[], executable::Bool=false,
    passed::Union{Nothing, Int}=nothing
) where {T}
    @testset "tests/$dir/$file" begin
        name = Symbol(first(splitext(file)))
        @test isfile(joinpath(root, dir, file))
        mktempdir() do copy
            mkpath(dirname(joinpath(copy, dir)))
            cp(joinpath(root, dir), joinpath(copy, dir))
            pk_run_test_file(
                T, dir, file, name; plunit, root=copy, prelude=[_UP_PL; also], executable,
                passed
            )
        end
    end
    return nothing
end
