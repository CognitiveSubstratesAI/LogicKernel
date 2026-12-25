# ORIGINAL: upstream's own tests of packages/protobufs, the files byte for byte the pin's, run by test/library/pk_tests_runner.jl.
# NOT RUN when written (edit-only, S13PLT): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKPROTOBUFS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/protobufs/test_protobufs.pl [$(nameof(_PKPROTOBUFS))]" begin
    pk_run_test_file(_PKPROTOBUFS, "protobufs", "test_protobufs.pl", :test_protobufs)
end

# Upstream's `bootstrap` test (test_bootstrap.sh: `make -C bootstrap test`) asks `protoc` for the descriptor set of
# google/protobuf/descriptor.proto and runs the first test predicate of tests.pl on it. The `interop` test
# (test_interop.sh) also has `protoc` generate the _pb.pl modules through the plugin bootstrap/protoc-gen-swipl, which is a
# swipl script, and needs a C++ compiler and Python's protobuf: it has no row that runs, only its name below.
#
# not run in CI: packages/protobufs/bootstrap/tests.pl: missing tool: protoc (the runner image has none; with it the row runs)
# not run in CI: packages/protobufs/interop/test_interop.pl: missing tool: protoc and Python's protobuf package

"The descriptor set of google/protobuf/descriptor.proto, from `protoc` and the include directory next to it, in `dir`."
function _pkpb_descriptor_wire(protoc::String, dir::String)::String
    include_dir = joinpath(dirname(dirname(realpath(protoc))), "include")
    wire = joinpath(dir, "descriptor.proto.wire")
    proto = "google/protobuf/descriptor.proto"
    run(`$protoc -I$include_dir --include_imports --descriptor_set_out=$wire $proto`)
    return wire
end

"Load the bootstrap tests, whose modules are vendored beside them, into a fresh database: `(ld, loaded)`."
function _pkpb_bootstrap()
    path = joinpath(_PK_PACKAGES, "protobufs", "bootstrap", "tests.pl")
    @test isfile(path)
    gd = LK.PL_global_data{_PKPROTOBUFS}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_PKPROTOBUFS}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    return ld
end

@testset "packages/protobufs/bootstrap/tests.pl and interop [$(nameof(_PKPROTOBUFS))]" begin
    T = _PKPROTOBUFS
    protoc = Sys.which("protoc")
    # the file loads with or without protoc
    ld = _pkpb_bootstrap()
    if protoc === nothing
        @info "SKIP packages/protobufs:bootstrap (bootstrap/tests.pl): protoc is not on PATH"
        @test_skip "NOT RUN: packages/protobufs/bootstrap/tests.pl, missing protoc"
    else
        mktempdir() do tmp
            wire = _pkpb_descriptor_wire(protoc, tmp)
            goal = LK.mk_expr(
                T, T[lk_sym(T, :test_segment_messages), lk_sym(T, Symbol(wire))]
            )
            @test _pk_holds(ld, T, goal)
        end
    end
    @info "SKIP packages/protobufs:interop (interop/test_interop.pl): the protoc plugin protoc-gen-swipl is not run by this runner"
    @test_skip "NOT RUN: packages/protobufs/interop/test_interop.pl, missing protoc or its plugin"
end
