# ORIGINAL: LK-ONLY — where the locked regions and the atomic lines of the core begin and end (S13PKLOCK5), swipl-devel af9e2e7e.
# No swipl-devel test counterpart: no Prolog goal shows which lock a thread holds, so the expected values are hand-written from the C.
# allow-new-artifact: S13PKLOCK5, the white-box rows asked for by the step's brief
# test/core_lang/test_s13pklock5_wb.jl
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-zip.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "held_lock.jl"))
const _P5 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The lock of the L_* mutex `id` of `gd`."
_p5_mutex(gd, id) = gd.mutexes[id + 1].mutex

"An empty zip archive: four other bytes (minizip takes an end record at 0 for none) and the end record."
_p5_emptyzip()::Vector{UInt8} =
    vcat(zeros(UInt8, 4), UInt8[0x50, 0x4b, 5, 6], zeros(UInt8, 18))

# pl-zip.c 972-1043: `assert(0)` ends the process of the C for a minizip result that is neither UNZ_OK nor the end of the list; ours goes on
@testset "a zipper is given back when zipper_goto/2 ends in an error" begin
    gd = LK.PL_global_data{_P5}()
    ld = LK.PL_local_data{_P5}(gd)
    ctx = LK.foreign_context{_P5}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    bytes = _p5_emptyzip()
    z = LK.zipper{LK.PL_local_data{_P5}}("mem", UInt64(0), 0)
    z.reader = LK.unzOpen2_64(LK.ZMemStream(bytes), LK.ZMemSource())
    @test z.reader !== nothing
    z.input_type = LK.ZIP_MEMORY
    a = LK.PL_new_term_refs(ld, 2)
    @test LK.unify_zipper(ld, a, z)
    name = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, name, lk_sym(_P5, Symbol("n"^300)))      # 256 bytes or more: UNZ_PARAMERROR
    fd = LK.PL_new_functor(ld, lk_sym(_P5, :file), 1)
    @test LK.PL_cons_functor(ld, a + 1, fd, name)
    @test_throws ErrorException redirect_stderr(devnull) do
        LK.pl_zipper_goto2_va(ld, a, 2, ctx)
    end
    @test z.state == LK.ZIP_IDLE
    @test z.owner == 0 && !z.lock.locked            # another thread can use it
    # as in the C the zipper stays with its thread after an error of the arguments
    LK.PL_put_atom(ld, a + 1, lk_sym(_P5, :nowhere))
    @test LK.pl_zipper_goto2_va(ld, a, 2, ctx) == LK.FFALSE
    LK.PL_clear_exception(ld)
    @test z.state == LK.ZIP_SCAN
    @test z.owner == LK.PL_thread_self(ld) && z.lock.locked
end
