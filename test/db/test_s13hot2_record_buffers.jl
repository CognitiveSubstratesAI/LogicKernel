# ORIGINAL: upstream's `compile_info` and code buffer are on the C stack, one per call. The kernel keeps one of each in the local
# data (S13HOT2); this file reaches that path: a record is its own copy, a use inside a use makes its own, a large term is dropped.
using Test
using LogicKernel
const LK = LogicKernel

# started inside a test set: a fault of the kept buffers shows while the boot writes its records, and is a failed test then
const HOT2_START = Ref{Any}(nothing)
@testset "the engine starts (S13HOT2)" begin
    HOT2_START[] = LK.PL_initialise!(
        LK.DefaultTerm, ["swipl", "-f", "none", "--no-packs", "-q"]
    )
    @test HOT2_START[] !== nothing
end
const HOT2 = HOT2_START[]

"The record of the term `text` reads as."
function hot2_record(ld, text::String)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t)
    r = LK.compileTermToHeap(ld, t, UInt32(0))
    LK.PL_discard_foreign_frame(ld, fid)
    return r
end

"The record of a copy of the record `r` on the global stack."
function hot2_again(ld, r)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    @test LK.copyRecordToGlobal(ld, t, r)
    again = LK.compileTermToHeap(ld, t, UInt32(0))
    LK.PL_discard_foreign_frame(ld, fid)
    return again
end

hot2_same(a, b) =
    a.code == b.code && a.values == b.values && a.gsize == b.gsize && a.nvars == b.nvars

@testset "the record buffers the engine keeps (S13HOT2)" begin
    ld = HOT2[2]
    text = "f(X, Y, X, \"s\", 123456789012345678901234567890, [a, b, Y])"
    a = hot2_record(ld, text)
    code = copy(a.code)
    b = hot2_record(ld, "g(1, Z)")
    @test a.code == code                                    # its own copy, not the kept buffer
    @test isempty(b.values) && isempty(ld.no_values)
    @test hot2_same(hot2_record(ld, text), a)               # the kept buffers hold nothing of the last term
    @test hot2_same(hot2_again(ld, a), a)
    @test hot2_same(hot2_again(ld, a), a)                   # (the kept copy state, a second time)

    held = LK._take_rec_buffers!(ld)                        # a record is being written
    push!(held.code, 0x00)
    other = LK._take_rec_buffers!(ld)
    @test other !== held
    @test hot2_same(hot2_record(ld, text), a)               # a record inside it
    @test held.code == UInt8[0x00]
    empty!(held.code)
    LK._give_rec_buffers!(ld, held)
    @test ld.rec_buffers === held

    state = ld.rec_copy
    ld.rec_copy = nothing                                   # a copy is being made
    @test hot2_same(hot2_again(ld, a), a)
    @test ld.rec_copy !== state

    large = hot2_record(ld, "l(" * join(1:5000, ",") * ")")
    @test large.gsize > 4096
    @test ld.rec_buffers === nothing                        # given back to Julia, as `discardBuffer`
    @test hot2_same(hot2_record(ld, text), a)
    # large by the variables alone: the code of each cell is a byte or more, so a large size is a long code as well
    hot2_record(ld, "g(1, Z)")
    @test ld.rec_buffers !== nothing
    many = hot2_record(ld, "v(" * join(("V$i" for i in 1:600), ",") * ")")
    @test length(many.code) <= 4096 && many.nvars > 512
    @test ld.rec_buffers === nothing
end

@testset "a one-byte text of ASCII is copied once (S13HOT2)" begin
    latin(b) = LK.PL_chars_t(b, length(b), LK.ENC_ISO_LATIN_1, false)
    @test LK._text_string(latin(UInt8[0x61, 0x62])) == "ab"
    @test LK._text_string(latin(UInt8[0x61, 0xe9])) == "a\u00e9"     # above ASCII: encoded
    @test LK._text_string(latin(UInt8[])) == ""
    @test LK._ascii_text_string(latin(UInt8[0xe9])) === nothing
end

@testset "a reference's number in its blob, without an array on the way (S13HOT2)" begin
    for n in (0, 1, 258, 0x01020304050607)
        @test LK._serial_bytes(Int(n)) == collect(reinterpret(UInt8, Int64[n]))
        @test LK._blob_serial(LK._serial_bytes(Int(n))) == n
    end
end

@testset "the constants of the throw path are the words the tables give (S13HOT2)" begin
    ld = HOT2[2]
    atom(n) = LK._atom_word!(ld, LK.mk_sym(LK.DefaultTerm, Symbol(n)))
    for n in ("time_limit_exceeded", "abort")
        @test LK.builtin_atom(n) == atom(n)
    end
    for (n, a) in
        (("colon", 2), ("error", 2), ("resource_error", 1), ("time_limit_exceeded", 1),
        ("unwind", 1), ("halt", 1), ("thread_exit", 1))
        @test LK.builtin_functor(n, a) ==
            LK.lookupFunctorDef(ld.functors, atom(n == "colon" ? ":" : n), a)
    end
end
