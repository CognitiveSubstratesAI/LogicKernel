# ORIGINAL: white-box row of packages/cpp/SWI-cpp2.jl `cpp_release!` (`std::unique_ptr::release`), for the mutant CPPT-S2: through test_cpp.pl
# a context that is still held after its release is freed twice, which ends the process and gives no verdict. Here its pointer is asked.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — no term is built
@testset "packages/cpp: a released context holds no pointer" begin
    ptr = Ptr{Int}(Libc.malloc(sizeof(Int)))
    ctxt = LK.cpp_unique_ptr{Int}(ptr)
    @test LK.cpp_release!(ctxt) == Int(UInt(ptr))
    @test ctxt.ptr == C_NULL
    Libc.free(ptr)
end
