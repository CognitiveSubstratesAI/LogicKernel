# ORIGINAL: white-box rows of the class-A functions step ONES ported (pl-hash.c swap_bytes, pl-rsort.c sort_r_arg_swap, os/pl-fmt.c
# revert_string, pl-undo.c acquire_undo_blob and the later pieces named at the testsets below) — no swipl-devel counterpart: swipl
# cannot be asked for a static C helper, so every value is written from the C text at the pin 18168e62 (a comment per row says how).
# test/core_lang/test_ones_rows.jl
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/ONES.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the C-library helpers these rows call do not touch a term; the file runs on every type for the gate's sake: src/pl-hash.jl, src/pl-rsort.jl, src/os/pl-fmt.jl, src/pl-undo.jl, src/defatom.jl, src/pl-idgset.jl, src/pl-term.jl,
# src/pl-version.jl, src/os/pl-files.jl (name_too_long), src/pl-op.jl (newOperatorTable): the last five rows build an engine on the term type under test
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ON = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "ONES pl-hash.c swap_bytes" begin
    little = Base.ENDIAN_BOM == 0x04030201
    # pl-hash.c:177-187: `u.c[0] | u.c[1]<<8 | u.c[2]<<16 | u.c[3]<<24` over the bytes of `v` in memory order: `v` itself on a
    # little-endian host (c[0] is its low byte), its bytes reversed on a big-endian one (c[0] is its high byte).
    @testset "the host's order" begin
        for v in (0x01020304, 0xaabbccdd, 0x00000000, 0xffffffff, 0x80000000, 0x000000ff)
            want = little ? reinterpret(Int32, v) : reinterpret(Int32, bswap(v))
            @test LK.swap_bytes(v) === want
        end
    end
    @testset "values (little-endian host)" begin
        little && @test LK.swap_bytes(0x01020304) === Int32(16909060)    # 0x01020304 = 1*2^24 + 2*2^16 + 3*2^8 + 4
        little && @test LK.swap_bytes(0xffffffff) === Int32(-1)         # c[3]<<24 is int: all bits set is -1
        little && @test LK.swap_bytes(0x80000000) === typemin(Int32)    # only c[3]=0x80 set: the int sign bit
        @test LK.swap_bytes(0x00000000) === Int32(0)
    end
    @testset "the result is a C int" begin
        @test LK.swap_bytes(0x12345678) isa Int32
    end
end

@testset "ONES pl-rsort.c sort_r_arg_swap" begin
    # pl-rsort.c:`(ss->compar)(aa, bb, ss->arg)`: the comparison gets the two elements first and the context LAST.
    @testset "argument order" begin
        s = LK.sort_r_data(7, (a, b, arg) -> 100a + 10b + arg)
        @test LK.sort_r_arg_swap(s, 1, 2) == 127        # a=1, b=2, arg=7
        @test LK.sort_r_arg_swap(s, 2, 1) == 217
    end
    @testset "the context reaches the comparison" begin
        s = LK.sort_r_data(10, (a, b, arg) -> arg * (a - b))
        @test LK.sort_r_arg_swap(s, 3, 5) == -20
        @test LK.sort_r_arg_swap(s, 5, 3) == 20
        @test LK.sort_r_arg_swap(s, 4, 4) == 0
    end
    @testset "a sort through the shim" begin
        s = LK.sort_r_data(-1, (a, b, arg) -> arg * (a - b))    # arg = -1: descending
        xs = [3, 1, 4, 1, 5, 9, 2, 6]
        sort!(xs; lt=(x, y) -> LK.sort_r_arg_swap(s, x, y) < 0)
        @test xs == [9, 6, 5, 4, 3, 2, 1, 1]
    end
    @testset "the result is an Int" begin
        @test LK.sort_r_arg_swap(LK.sort_r_data(1, (a, b, arg) -> a + b + arg), 1, 1) isa
            Int
    end
end

@testset "ONES os/pl-fmt.c revert_string" begin
    rs(str, len=length(str)) =
        (b=Vector{UInt8}(codeunits(str)); LK.revert_string!(b, len); String(b))
    @testset "whole buffer" begin                       # os/pl-fmt.c:1133-1142: swap the ends, move towards each other
        @test rs("abcd") == "dcba"                      # even length: all swapped
        @test rs("abc") == "cba"                        # odd length: the middle stays
        @test rs("a") == "a"                            # e == s: no swap
        @test rs("ab") == "ba"
    end
    @testset "a prefix only" begin
        @test rs("abcdef", 3) == "cbadef"               # the bytes beyond `len` are not touched
        @test rs("abcdef", 1) == "abcdef"
    end
    @testset "empty" begin
        b = UInt8[]
        @test LK.revert_string!(b, 0) === nothing
        @test isempty(b)
    end
    @testset "formatInteger reverses its digits" begin  # os/pl-fmt.c:1210, 1271: the digits are produced low first
        n = LK.number()
        n.type = LK.V_INTEGER
        n.i = 1234
        out = UInt8[]
        @test LK.formatInteger(nothing, 0, 10, true, n, out)
        @test String(out) == "1234"
        n.i = -907
        out = UInt8[]
        @test LK.formatInteger(nothing, 0, 10, true, n, out)
        @test String(out) == "-907"
        n.i = 255
        out = UInt8[]
        @test LK.formatInteger(nothing, 0, 16, true, n, out)
        @test String(out) == "ff"
    end
end

@testset "ONES pl-undo.c acquire_undo_blob" begin
    # pl-undo.c:72-75: an empty body.
    @test LK.acquire_undo_blob(UInt64(1)) === nothing
    @test LK.acquire_undo_blob(UInt64(0xdeadbeef)) === nothing
end

"A fresh engine without a boot: `(gd, ld)` with the foreign frame open."
function _on_engine()
    gd = LK.setupProlog(_ON)
    ld = LK.PL_local_data{_ON}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

@testset "ONES pl-term.c tputc" begin
    gd, ld = _on_engine()
    slot = LK.SNO_USER_OUTPUT + 1
    saved = ld.IO_streams[slot]
    # tputc(chr) = Sputc(chr, Suser_output) (pl-term.c:274-277): the byte lands on user_output and is the answer;
    # Sputc keeps the low byte (`c &= 0xff`, pl-stream.c).
    function written(f)
        bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
        sizep = Ref(0)
        w = LK.Sopenmem(bufp, sizep, "w")
        ld.IO_streams[slot] = w
        r = try
            f()
        finally
            ld.IO_streams[slot] = saved
        end
        LK.Sclose(w)
        return r, (sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
    end
    @testset "one byte" begin
        r, bytes = written(() -> LK.tputc(ld, 65))
        @test r == 65
        @test bytes == UInt8[0x41]
    end
    @testset "bytes in order, on user_output" begin
        r, bytes = written(() -> (LK.tputc(ld, 104); LK.tputc(ld, 105)))
        @test r == 105
        @test String(bytes) == "hi"
    end
    @testset "only the low byte" begin
        r, bytes = written(() -> LK.tputc(ld, 321))
        @test r == 65
        @test bytes == UInt8[0x41]
    end
    @test ld.IO_streams[slot] === saved
end

@testset "ONES pl-version.c setGITVersion" begin
    gd, ld = _on_engine()
    name = mk_sym(_ON, :version_git)
    # the boot set the flag already; overwrite it so that the call must put GIT_VERSION back (pl-version.c:41-44)
    LK.setPrologFlag(gd, "version_git", LK.FT_ATOM | LK.FF_READONLY, "other")
    @test String(sym_text(LK.PL_current_prolog_flag(gd, name, :atom))) == "other"
    @test LK.setGITVersion(gd) === nothing
    @test String(sym_text(LK.PL_current_prolog_flag(gd, name, :atom))) == LK.GIT_VERSION
    f = LK.lookupFlag(gd, LK._atom_word!(gd.atoms, gd.atom_symbols, name))
    @test f !== nothing
    @test (f.flags & LK.FF_READONLY) != 0               # PL_ATOM|FF_READONLY
    @test (f.flags & LK.FT_MASK) == LK.FT_ATOM
end

@testset "ONES os/pl-files.c name_too_long" begin
    gd, ld = _on_engine()
    # os/pl-files.c:1048-1050: `PL_error(NULL, 0, NULL, ERR_REPRESENTATION, ATOM_max_path_length)`: false, the exception pending.
    @test LK.PL_exception(ld, 0) == 0
    @test LK.name_too_long(ld) === false
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 2)
    @test LK._PL_get_arg(ld, 1, ex, f)                  # error(Formal, _)
    na = LK.PL_get_name_arity(ld, f)
    @test na !== nothing
    @test String(sym_text(na[1])) == "representation_error"
    @test na[2] == 1
    @test LK._PL_get_arg(ld, 1, f, f + 1)
    a = LK.PL_get_atom(ld, f + 1)
    @test a !== nothing
    @test String(sym_text(a)) == "max_path_length"
    LK.PL_clear_exception(ld)
    @test LK.PL_exception(ld, 0) == 0
    @testset "file_name_extension/3 on a name over PATH_MAX raises it" begin
        ctx = LK.foreign_context{_ON}(LK.FRG_FIRST_CALL, UInt(0), nothing)
        t = LK.PL_new_term_refs(ld, 3)
        @test LK.PL_put_atom(ld, t, mk_sym(_ON, Symbol("a"^(LK.PATH_MAX + 1))))
        @test LK.PL_put_atom(ld, t + 1, mk_sym(_ON, :pl))
        @test LK.PL_put_variable(ld, t + 2)
        @test LK.pl_file_name_extension3_va(ld, t, 3, ctx) == LK.FFALSE
        @test LK.PL_exception(ld, 0) != 0
        LK.PL_clear_exception(ld)
    end
end

@testset "ONES pl-idgset.c block_index" begin
    mk() = LK.idg_set_block{Int}(
        0, 4, 0, 3, nothing, Vector{Int}(undef, 4), fill(false, 4), zeros(UInt32, 8)
    )
    b = mk()
    # pl-idgset.c:49-52: the index of the block, `1 << index_bits` slots, empty (0) after the allocation (:133)
    @test LK.block_index(b) === b.index
    @test length(LK.block_index(b)) == 1 << b.index_bits
    @test all(==(0), LK.block_index(b))
    @test LK.block_index(mk()) !== LK.block_index(b)
    # index_insert writes pos+1 through it; find_pos reads it back (:181-189, :205-216)
    b.entries[1] = 42
    b.count = 1
    LK.index_insert(b, 42, 0)
    @test count(!=(0), LK.block_index(b)) == 1
    @test 1 in LK.block_index(b)
    @test LK.find_pos(b, 42) == 0
    @test LK.find_pos(b, 43) == -1
    b.entries[2] = 43
    b.count = 2
    LK.index_insert(b, 43, 1)
    @test count(!=(0), LK.block_index(b)) == 2
    @test LK.find_pos(b, 43) == 1
    @test LK.find_pos(b, 42) == 0
end

@testset "ONES pl-op.c newOperatorTable" begin
    t = LK.newOperatorTable(_ON, 128)
    # pl-op.c:113-120: an empty table; two calls make two tables
    @test t isa LK.name_table{UInt64, Tuple{_ON, NTuple{3, UInt8}, NTuple{3, Int16}}}
    @test isempty(t)
    u = LK.newOperatorTable(_ON, 128)
    @test t !== u
    t[UInt64(1)] = (mk_sym(_ON, :foo), (0x01, 0x00, 0x00), (Int16(200), Int16(0), Int16(0)))
    @test length(t) == 1
    @test isempty(u)
    @test isempty(LK.newOperatorTable(_ON, 0))
end

@testset "ONES defatom.c cmp_file" begin
    mktempdir() do dir
        w(name, bytes) = (p=joinpath(dir, name); write(p, bytes); p)
        a = w("a", "one\ntwo\n")
        # defatom.c:64-89: 0 when every line of `from` is the line of `to` and `to` has no more, else -1
        @testset "equal" begin
            @test LK.cmp_file(a, w("b", "one\ntwo\n")) == 0
            @test LK.cmp_file(a, a) == 0
            @test LK.cmp_file(w("e1", ""), w("e2", "")) == 0     # no line: both end at once
            @test LK.cmp_file(w("n1", "x"), w("n2", "x")) == 0   # no final newline
        end
        @testset "different" begin
            @test LK.cmp_file(a, w("c", "one\ntwX\n")) == -1
            @test LK.cmp_file(a, w("d", "one\ntwo\nthree\n")) == -1   # `to` has a line more: the final fgets succeeds
            @test LK.cmp_file(w("f", "one\ntwo\nthree\n"), a) == -1   # `from` has a line more: fgets(l2) fails
            @test LK.cmp_file(a, w("g", "")) == -1
            @test LK.cmp_file(w("h", ""), a) == -1                    # empty `from`, but `to` has a line
            @test LK.cmp_file(w("i1", "x"), w("i2", "x\n")) == -1     # the newline is part of the line
        end
        @testset "a file that cannot be opened" begin
            @test LK.cmp_file(a, joinpath(dir, "missing")) == -1
            @test LK.cmp_file(joinpath(dir, "missing"), a) == -1
            @test LK.cmp_file(joinpath(dir, "m1"), joinpath(dir, "m2")) == -1
        end
        @testset "lines over the 1023 bytes of the buffer" begin
            long = "x"^2500 * "\n"                 # read as 1023 + 1023 + 454 bytes
            @test LK.cmp_file(w("l1", long), w("l2", long)) == 0
            @test LK.cmp_file(w("l3", long), w("l4", "x"^2499 * "y\n")) == -1
            @test LK.cmp_file(w("l5", "x"^2000), w("l6", "x"^2000 * "z")) == -1
            # a 1023-byte line fills the buffer: its newline is the next fgets' line, on both sides alike
            @test LK.cmp_file(w("l7", "x"^1023 * "\n"), w("l8", "x"^1023 * "\n")) == 0
            @test LK.cmp_file(w("l9", "x"^1023 * "\n"), w("l10", "x"^1023)) == -1
        end
        @testset "strcmp stops at a NUL" begin
            @test LK.cmp_file(w("z1", "a\0b\n"), w("z2", "a\0c\n")) == 0
            @test LK.cmp_file(w("z3", "a\0b\n"), w("z4", "b\0b\n")) == -1
            # a NUL hides the rest of ITS line only: the next line is compared (the newline ends an fgets line)
            @test LK.cmp_file(w("z5", "a\0b\nQ\n"), w("z6", "a\0b\nR\n")) == -1
            # the buffer is 1023 bytes: the byte at offset 1023 is in the second fgets line, after a NUL hid the first
            @test LK.cmp_file(
                w("z7", "\0" * "x"^1022 * "A"), w("z8", "\0" * "x"^1022 * "B")
            ) == -1
            @test LK.cmp_file(
                w("z9", "\0" * "x"^1021 * "A"), w("z10", "\0" * "x"^1021 * "B")
            ) == 0
        end
    end
end
