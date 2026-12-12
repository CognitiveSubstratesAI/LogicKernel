# ORIGINAL: direct calls of pl-zip.c's blob of the archive (`write_zipper`, `acquire_zipper`, `save_zipper`, `load_zipper`, `unify_zipper`,
# src/pl-zip.jl, step ZIPB). No swipl differential: no zipper can be made without a zip reader, so swipl has no predicate that reaches one of
# these (they run when a zipper blob is written, made, saved to or loaded from a saved state), and every expected value is written by hand from
# the C text of the pin (src/pl-zip.c @ 18168e629eab), the reason given at each row.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the term layer, through the local data `unify_zipper` and `load_zipper` work on: src/pl-zip.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ZT = lk_term_type(Union{Int64, Float64, String})

"A fresh engine without a boot: `(gd, ld)` with the foreign frame open."
function _zb_engine()
    gd = LK.setupProlog(_ZT)
    ld = LK.PL_local_data{_ZT}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

@testset "ZIPB: write_zipper writes <zipper>(Pointer)" begin
    dir = mktempdir()
    path = joinpath(dir, "w.txt")
    s, eno = LK.Sopen_file(path, "wb")
    @test s isa LK.IOSTREAM && eno == 0
    z = LK.zipper("/x/y.zip")
    z.serial = 255
    # pl-zip.c: `Sfprintf(s, "<zipper>(%p)", ref)` and `return true`; the flags are not read; %p is the registry number in hex here
    @test LK.write_zipper(s, z, 0)
    z2 = LK.zipper()
    z2.serial = 4096
    @test LK.write_zipper(s, z2, 12345)
    @test LK.Sclose(s) == 0
    @test read(path, String) == "<zipper>(0xff)<zipper>(0x1000)"
    rm(dir; recursive=true, force=true)
end

@testset "ZIPB: acquire_zipper remembers the atom" begin
    z = LK.zipper("/x/y.zip")
    # pl-zip.c: a zipper made by `unify_zipper` has no symbol; `ref->symbol = aref` sets it
    @test z.symbol == 0
    @test LK.acquire_zipper(z, UInt64(0x1234)) === nothing
    @test z.symbol == UInt64(0x1234)
    # a second call overwrites it, as the C assignment does
    LK.acquire_zipper(z, UInt64(7))
    @test z.symbol == UInt64(7)
    # the path is not touched
    @test LK.zipper_file(z) == "/x/y.zip"
end

@testset "ZIPB: load_zipper makes the atom <zipper>, save_zipper warns and fails" begin
    gd, ld = _zb_engine()
    dir = mktempdir()
    s, eno = LK.Sopen_file(joinpath(dir, "f.bin"), "wb")
    @test s isa LK.IOSTREAM && eno == 0
    # pl-zip.c: `(void)fd; return PL_new_atom("<zipper>")`; the stream is not read
    a = LK.load_zipper(ld, s)
    @test LK.sym_text(a) == "<zipper>"
    @test LK.load_zipper(ld, s) == a                  # the same atom
    @test s.magic == LK.SIO_MAGIC && s.bufp == s.buffer   # the stream is untouched
    # pl-zip.c: save_zipper answers `PL_warning(...)`, which is false; the text goes to user_error through `warning` (here the boot
    # session's way, the text on user_error as `ERROR: Text`: pl-init.c vwarning's `bootsession` branch)
    err = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    gd.bootsession = true
    z = LK.zipper("/x/y.zip")
    z.serial = 255
    @test LK.truePrologFlag(ld, LK.PLFLAG_REPORT_ERROR)
    @test !LK.save_zipper(gd, ld, z, s)
    LK.Sflush(LK.Suser_error(ld))
    @test String(take!(err)) == "ERROR: Cannot save reference to <zipper>(0xff)\n"
    gd.bootsession = false
    @test LK.Sclose(s) == 0
    rm(dir; recursive=true, force=true)
end

@testset "ZIPB: unify_zipper makes the zipper blob once and finds it again" begin
    gd, ld = _zb_engine()
    refs = LK.zipper[]
    z = LK.zipper("/x/y.zip")
    t = LK.PL_new_term_ref(ld)
    # pl-zip.c: a zipper with no symbol is unified with a new blob of type `zipper` (`PL_unify_blob`), whose `acquire` hook sets the symbol
    @test LK.unify_zipper(gd, ld, t, z, refs)
    @test z.serial == 1 && refs == [z] && refs[1] === z
    @test z.symbol != 0
    a = LK.PL_get_atom(ld, t)
    @test a !== nothing && LK.is_blob(a)
    @test LK.blob_handle(a) == z.symbol
    at = LK.atomValue(gd.atoms, z.symbol)
    @test at.type === LK.zipper_blob
    # the data of the blob is the zipper's number
    @test at.name[1:8] == LK._zipper_bytes(1)
    # pl-zip.c: with a symbol, `PL_unify_atom(t, zipper->symbol)`: the same atom, no new blob
    t2 = LK.PL_new_term_ref(ld)
    @test LK.unify_zipper(gd, ld, t2, z, refs)
    @test LK.blob_handle(LK.PL_get_atom(ld, t2)) == z.symbol
    @test length(refs) == 1 && z.serial == 1
    # a term bound to something else does not unify
    t3 = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t3, LK.mk_sym(_ZT, :foo))
    @test !LK.unify_zipper(gd, ld, t3, z, refs)
    # a second zipper is a second blob and the next number
    z2 = LK.zipper()
    t4 = LK.PL_new_term_ref(ld)
    @test LK.unify_zipper(gd, ld, t4, z2, refs)
    @test z2.serial == 2 && length(refs) == 2 && refs[2] === z2
    @test z2.symbol != 0 && z2.symbol != z.symbol
    @test LK.atomValue(gd.atoms, z2.symbol).name[1:8] == LK._zipper_bytes(2)
    # a bound term that holds the blob unifies with it
    @test LK.unify_zipper(gd, ld, t, z, refs)
    # ... and one that holds the other zipper's blob does not
    @test !LK.unify_zipper(gd, ld, t, z2, refs)
end
