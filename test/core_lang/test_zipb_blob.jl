# ORIGINAL: direct calls of pl-zip.c's blob of the archive (`write_zipper`, `acquire_zipper`, `save_zipper`, `load_zipper`, `unify_zipper`,
# src/pl-zip.jl, step ZIPB). No swipl differential: no zipper can be made without a zip reader, so swipl has no predicate that reaches one of
# these (they run when a zipper blob is written, made, saved to or loaded from a saved state), and every expected value is written by hand from
# the C text of the pin (src/pl-zip.c @ 18168e629eab), the reason given at each row.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the term layer, through the local data `unify_zipper` and `load_zipper` work on: src/pl-zip.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ZT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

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

# swipl: print/1 and write_canonical/1 of a zipper write `<zipper>(0x...)`, the address there, the blob's atom word here (blob(resolve) reads it back)
@testset "the write slot of zipper_blob (pl-zip.c:452, :551): the atom's word, as every blob" begin
    gd, ld = _zb_engine()
    @test LK.zipper_blob.write === LK.write_zipper
    t = LK.PL_new_term_ref(ld)
    z = LK.zipper{typeof(ld)}("/x/y.zip", UInt64(0), 0)      # as the predicates make one (zipper_of_word asks for it)
    @test LK.unify_zipper(ld, t, z)
    @test z.serial >= 1 && z.symbol != 0
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    @test LK.write_zipper(ld, s, z.symbol, 0)
    LK.Sclose(s)
    @test String(bufp[][1:sizep[]]) == "<zipper>(0x" * string(z.symbol; base=16) * ")"
    @test LK.zipper_of_word(gd, z.symbol) === z
    gd.zippers[z.serial] = nothing                  # a zipper that is gone: the text is the same
    s = LK.Sopenmem(bufp, sizep, "w")
    @test LK.write_zipper(ld, s, z.symbol, 0)
    LK.Sclose(s)
    @test String(bufp[][1:sizep[]]) == "<zipper>(0x" * string(z.symbol; base=16) * ")"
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
    # pl-atom.c: the record's name carries the NUL padding of a text atom after its `length` bytes
    v = LK.atomValue(gd.atoms, a)
    @test v.length == 8 && String(v.name[1:(v.length)]) == "<zipper>"
    @test LK.load_zipper(ld, s) == a   # the same atom
    @test s.magic == LK.SIO_MAGIC && s.bufp == s.buffer   # the stream is untouched
    # pl-zip.c: save_zipper answers `PL_warning(...)`, which is false; the text goes to user_error through `warning` (here the boot
    # session's way, the text on user_error as `ERROR: Text`: pl-init.c vwarning's `bootsession` branch)
    err = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    gd.bootsession = true
    z = LK.zipper("/x/y.zip")
    z.serial = 255
    @test LK.truePrologFlag(ld, LK.PLFLAG_REPORT_ERROR)
    text = "ERROR: Cannot save reference to <zipper>(0xff)\n"
    # vwarning ends with `pl_trace()` when debug_on_error is on (pl-init.c:2412-2414): without it the text is the warning alone
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    @test !LK.save_zipper(gd, ld, z, s)
    LK.Sflush(LK.Suser_error(ld))
    @test String(take!(err)) == text && !ld.debugstatus_debugging
    LK.setPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    @test !LK.save_zipper(gd, ld, z, s)
    LK.Sflush(LK.Suser_error(ld))
    @test startswith(String(take!(err)), text) && ld.debugstatus_debugging
    @test LK.debugmode(ld, false, nothing, UInt32(0)) && !ld.debugstatus_debugging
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
    # pl-fli.c PL_get_functor: a non-text blob is neither callable nor reserved, so it has no functor
    @test LK.PL_get_functor(ld, t) === nothing
    # pl-proc.jl `_userpred` DIVERGES: a blob name is a user predicate (C reads the first byte of the blob's data)
    @test LK._userpred(a)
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
    # the payload bytes, written out (the rows above compare `_zipper_bytes` with itself): 8 bytes, little-endian
    @test at.name[1:8] == UInt8[1, 0, 0, 0, 0, 0, 0, 0]
    @test LK.atomValue(gd.atoms, z2.symbol).name[1:8] == UInt8[2, 0, 0, 0, 0, 0, 0, 0]
    # pl-zip.c: `PL_unify_blob` answers the unification of the new blob: a fresh zipper against a term bound to something else is made
    # (the blob and the number exist) and the answer is false
    z3 = LK.zipper()
    t5 = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t5, LK.mk_sym(_ZT, :foo))
    @test !LK.unify_zipper(gd, ld, t5, z3, refs)
    @test z3.serial == 3 && refs[3] === z3 && z3.symbol != 0
    # a zipper that has a number but no symbol (a registry the caller filled): the number is used as it is, nothing is pushed
    z4 = LK.zipper("/x/z.zip")
    z4.serial = 7
    t6 = LK.PL_new_term_ref(ld)
    @test LK.unify_zipper(gd, ld, t6, z4, refs)
    @test length(refs) == 3 && z4.serial == 7
    @test z4.symbol != 0
    at4 = LK.atomValue(gd.atoms, z4.symbol)
    @test at4.type === LK.zipper_blob
    @test at4.name[1:8] == UInt8[7, 0, 0, 0, 0, 0, 0, 0]
end

@testset "ZIPB: the payload bytes and the pointer text" begin
    # ORIGINAL helpers (the stand-ins for the blob's address): little-endian Int64 and `0x` plus hexadecimal, written out
    @test LK._zipper_bytes(1) == UInt8[1, 0, 0, 0, 0, 0, 0, 0]
    @test LK._zipper_bytes(256) == UInt8[0, 1, 0, 0, 0, 0, 0, 0]
    @test length(LK._zipper_bytes(3)) == 8
    z = LK.zipper()
    z.serial = 255
    @test LK._zipper_pointer(z) == "0xff"
    z.serial = 4096
    @test LK._zipper_pointer(z) == "0x1000"
    # a new zipper has no symbol and no number
    @test LK.zipper("/a.zip").symbol == 0 && LK.zipper("/a.zip").serial == 0
    @test LK.zipper().symbol == 0 && LK.zipper().serial == 0
end
