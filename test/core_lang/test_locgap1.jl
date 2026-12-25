# ORIGINAL: LOCGAP1's rows — six constructs of swipl-devel 18168e629eab (the pin): pl-read.c `static_assert` (329-341), `need_unlock`
# and `unlock` (as `unlock_atom`, 996-1011), pl-os.c `growEnviron` and `setEntry` (2598-2638, 2658-2666: the branch of systems without
# setenv/putenv) and `Sread_terminal` (2170-2210). The expected values are the C at the pin, hand-written: these are file-local statics
# and callbacks of the process's own terminal, which swipl 10.1.20 cannot be asked about from Prolog, so each testset names the lines
# it follows (the same convention as test_top1b_wrap_swipl.jl, whose `Sread_user` rows drive the sibling reader).
# test/core_lang/test_locgap1.jl — on every term type:
#   * static_assert: the 13 `PL_CTYPE_*`/`UC_*` pairs the C compares, each pinned at the value of SWI-Prolog.h:716-729 too, and the
#     module-level `CTYPE_FLAGS_IN_SYNC` the kernel evaluates when it loads (a failing pair stops the load: the guard fails at load);
#   * need_unlock / unlock_atom: a read data starts with no lock; `need_unlock` records the atom (or none), `unlock_atom` releases only
#     the atom that is locked, and releasing drops the reference its owner took (`PL_unregister_atom`);
#   * growEnviron (white-box, the two C statics `filled` and `size` live in the caller-owned `EnvironGrowState`): the reset, the first
#     grow's ROUND(filled+10+amount, 32), the grow inside the size (the same array comes back: the base did not move), the grow past
#     it (`filled + 1 > size`: 32 more slots, a new array), a negative amount, an empty array; setEntry: the slot is `name=value`;
#   * Sread_terminal, driven directly on the standard streams `set_standard_stream!` makes: the prompt arm, the flush arm, the raw
#     tty, a stream that is no tty, a final newline, end of file (user_input and another standard input), a stream that is not
#     the standard input, and the copy of `LD->read_source`.
# NOT HERE: the `Sset_exception` arm (dispatch failure, unreachable: src/pl-fli.jl `PL_dispatch` is true for `PL_DISPATCH_WAIT`) and
# `ResetTty`, which installs the function (test_refsm_tty_swipl.jl).
# Mutation-tested by tools/mutants/LOCGAP1.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

@testset "static_assert (pl-read.c:329-341): the 13 PL_CTYPE_* class bits equal the UC_* bits of the Unicode map" begin
    # UNVERIFIED on the kernel: gate decides
    # (name, value of SWI-Prolog.h:716-729, the same bit as pl-umap.h)
    pairs = (
        (:PL_CTYPE_ALNUM, :UC_ALNUM, 0x0001), (:PL_CTYPE_ALPHA, :UC_ALPHA, 0x0002),
        (:PL_CTYPE_BLANK, :UC_BLANK, 0x0004), (:PL_CTYPE_CNTRL, :UC_CNTRL, 0x0008),
        (:PL_CTYPE_DIGIT, :UC_DIGIT, 0x0010), (:PL_CTYPE_EOL, :UC_EOL, 0x0020),
        (:PL_CTYPE_GRAPH, :UC_GRAPH, 0x0040), (:PL_CTYPE_LOWER, :UC_LOWER, 0x0080),
        (:PL_CTYPE_PRINT, :UC_PRINT, 0x0100), (:PL_CTYPE_PUNCT, :UC_PUNCT, 0x0200),
        (:PL_CTYPE_SPACE, :UC_SPACE, 0x0400), (:PL_CTYPE_STERM, :UC_STERM, 0x0800),
        (:PL_CTYPE_UPPER, :UC_UPPER, 0x1000)
    )
    @test length(pairs) == 13
    for (c, u, v) in pairs
        @test getfield(LK, c) == getfield(LK, u)
        @test getfield(LK, c) == v
        @test getfield(LK, u) == v
    end
    @test LK.CTYPE_FLAGS_IN_SYNC === true                          # the `@assert` of pl-read.jl ran when the module loaded
    # the bits are 13 distinct single bits: a class test through them cannot read another class
    @test length(unique(getfield(LK, c) for (c, _, _) in pairs)) == 13
end

# a read data over a string stream, on the booted database of `_RDB()`: `(db, rd)`
function _lg_rd(text::String)
    db = _RDB()
    bytes = Vector{UInt8}(codeunits(text))
    s = LK.Sopen_string(bytes, length(bytes), "r")
    s.encoding = LK.ENC_UTF8
    return db, LK.init_read_data(db.gd, db.ld, s)
end

@testset "need_unlock and unlock (as unlock_atom) (pl-read.c:996-1011): the lock field, release only of the locked atom" begin
    # UNVERIFIED on the kernel: gate decides
    db, rd = _lg_rd("a.")
    a, b = _rs("foo"), _rs("bar")
    @test rd.locked === nothing                                    # init_read_data: `_PL_rd->locked = 0`
    @test LK.unlock_atom(a, rd) === nothing                        # nothing is locked: `locked == a` is false, no refusal
    @test rd.locked === nothing
    @test LK.need_unlock(a, rd) === nothing                        # `_PL_rd->locked = a`
    @test rd.locked === a
    @test LK.need_unlock(b, rd) === nothing                        # a second lock replaces the first
    @test rd.locked === b
    @test LK.need_unlock(nothing, rd) === nothing                  # `need_unlock(0, _PL_rd)` of read_term / read_clause: no lock
    @test rd.locked === nothing
    LK.need_unlock(a, rd)
    @test LK.unlock_atom(b, rd) === nothing                        # another atom: the lock stays, nothing is unregistered
    @test rd.locked === a
    # the locked atom: the field is cleared and the reference its owner took is dropped (S13AGC1)
    rec = LK.atomValue(rd.ld.atoms, LK._atom_word!(rd.ld, a))
    LK.PL_register_atom(rd.ld, a)
    refs = @atomic rec.references
    @test LK.unlock_atom(a, rd) === nothing
    @test rd.locked === nothing
    @test (@atomic rec.references) == refs - UInt32(1)
    @test LK.unlock_atom(a, rd) === nothing                        # released: a second unlock drops nothing
    @test (@atomic rec.references) == refs - UInt32(1)
end

# an environment array of `xs` (strings up to the first `nothing`)
_lg_env(xs...) = LK.EnvironArray(Union{Nothing, String}[xs...])

@testset "growEnviron (pl-os.c:2598-2638): reset, first grow, grow inside the size, grow past it, negative amount, empty array" begin
    # UNVERIFIED on the kernel: gate decides
    st = LK.EnvironGrowState()
    @test st.filled == 0 && st.size == -1                          # `static int size = -1`
    e = _lg_env("A=1", "B=2", nothing)
    # amount 0: `size = -1; return e`
    st.size = 7
    st.filled = 9
    @test LK.growEnviron(st, e, 0) === e
    @test st.size == -1
    @test st.filled == 9                                           # the reset leaves `filled`
    # first grow, amount 1: filled = 2 entries, size = ROUND(2+10+1, 32) = 32, filled += 1; a NEW array of `size` slots
    r1 = LK.growEnviron(st, e, 1)
    @test r1 !== e
    @test st.filled == 3 && st.size == 32
    @test length(r1) == 32
    @test r1[1] == "A=1" && r1[2] == "B=2"
    @test all(isnothing, r1[3:end])                                # `*e2 = NULL` and the slots after it are free
    @test e == _lg_env("A=1", "B=2", nothing)                      # the old array is not touched
    # a grow inside the size: `filled += amount`, the SAME array (the base did not move)
    @test LK.growEnviron(st, r1, 1) === r1
    @test st.filled == 4 && st.size == 32
    # the border of `filled + 1 > size`: filled 31 + 1 = 32, 32 + 1 > 32 is false; one more is true
    st.filled = 30
    @test LK.growEnviron(st, r1, 1) === r1
    @test st.filled == 31 && st.size == 32
    r2 = LK.growEnviron(st, r1, 1)                                 # filled 32: 33 > 32: `size += 32`, a new array
    @test r2 !== r1
    @test st.filled == 32 && st.size == 64
    @test length(r2) == 64
    @test r2[1] == "A=1" && r2[2] == "B=2" && all(isnothing, r2[3:end])
    # again past the size: filled 63 + 1 = 64 fits (65 > 64), one more does not; 64 -> 96
    st.filled = 63
    r3 = LK.growEnviron(st, r2, 1)
    @test r3 !== r2 && st.filled == 64 && st.size == 96 && length(r3) == 96
    @test r3[1] == "A=1" && r3[2] == "B=2"
    # a negative amount (Unsetenv's call) inside the size: the same array, `filled` one less
    st.filled = 10
    @test LK.growEnviron(st, r3, -1) === r3
    @test st.filled == 9 && st.size == 96
    # a grow of several at once (first grow after a reset)
    LK.growEnviron(st, r3, 0)
    @test st.size == -1
    r4 = LK.growEnviron(st, e, 5)                                  # ROUND(2+10+5, 32) = 32, filled 2 + 5
    @test st.size == 32 && st.filled == 7 && length(r4) == 32
    # ROUND(p, 32): 21 entries + 10 + 1 = 32 stays 32; 22 entries make 33: 64
    LK.growEnviron(st, e, 0)
    e21 = _lg_env((string("V", i, "=", i) for i in 1:21)..., nothing)
    r5 = LK.growEnviron(st, e21, 1)
    @test st.filled == 22 && st.size == 32 && length(r5) == 32
    @test r5[1:21] == e21[1:21] && isnothing(r5[22])
    LK.growEnviron(st, e21, 0)
    LK.growEnviron(st, e21, 2)                                     # the amount counts: 21 + 10 + 2 = 33 -> 64
    @test st.filled == 23 && st.size == 64
    LK.growEnviron(st, e21, 0)
    e22 = _lg_env((string("V", i, "=", i) for i in 1:22)..., nothing)
    r6 = LK.growEnviron(st, e22, 1)
    @test st.filled == 23 && st.size == 64 && length(r6) == 64
    @test r6[1:22] == e22[1:22] && isnothing(r6[23])
    # a negative amount on the first grow: size = ROUND(2+10-1, 32), filled 2 - 1
    LK.growEnviron(st, e, 0)
    r7 = LK.growEnviron(st, e, -1)
    @test st.size == 32 && st.filled == 1 && r7 !== e && r7[1:2] == ["A=1", "B=2"]
    # an empty array (the first slot is the end): filled 0, size = ROUND(0+10+1, 32)
    LK.growEnviron(st, e, 0)
    r8 = LK.growEnviron(st, _lg_env(nothing), 1)
    @test st.filled == 1 && st.size == 32 && all(isnothing, r8)
    # an array with no `nothing` ends at its last slot (the C relies on the NULL: the vector's end is the same stop)
    LK.growEnviron(st, e, 0)
    r9 = LK.growEnviron(st, _lg_env("A=1", "B=2"), 1)
    @test st.filled == 3 && r9[1:2] == ["A=1", "B=2"] && isnothing(r9[3])
end

@testset "setEntry (pl-os.c:2658-2666): slot i becomes name=value" begin
    # UNVERIFIED on the kernel: gate decides
    e = _lg_env("A=1", "B=2", nothing, nothing)
    @test LK.setEntry(e, 3, "C", "3") === nothing
    @test e == _lg_env("A=1", "B=2", "C=3", nothing)               # the neighbours are as they were
    LK.setEntry(e, 1, "A", "9")                                    # an existing entry is replaced (Setenv's `setEntry(e, ...)`)
    @test e == _lg_env("A=9", "B=2", "C=3", nothing)
    LK.setEntry(e, 4, "Z", "")                                     # strcpy of an empty value: `Z=`
    @test e[4] == "Z="
    LK.setEntry(e, 2, "", "v")                                     # an empty name: `=v`, as the C writes it
    @test e[2] == "=v"
    @test e[1] == "A=9" && e[3] == "C=3"
end

# a booted database whose user streams are `text` (input) and a buffer (output), both marked as a terminal: `(gd, ld, ui, uo, outb)`
function _lg_streams(text::String)
    db = _RDB()
    ld = db.ld
    ld.GD = db.gd
    outb = IOBuffer()
    ui = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer(text))
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, outb)
    # a stream over an IOBuffer is no tty (pl-stream.c:4556-4559 clears SIO_ISATTY when `!isatty(i)`): the cases of
    # this testset are those of a terminal, so say so (STDIO's flags, pl-stream.c:4516, hold SIO_ISATTY)
    ui.flags |= LK.SIO_ISATTY
    uo.flags |= LK.SIO_ISATTY
    return db.gd, ld, ui, uo, outb
end

@testset "Sread_terminal (pl-os.c:2170-2210): the prompt arm, the flush arm, raw, no tty, newline, end of file" begin
    # UNVERIFIED on the kernel: gate decides
    mem = zeros(UInt8, 8)
    # the premises: `_lg_streams` gives a tty (SIO_ISATTY), not raw, and a standard input
    gd, ld, ui, uo, outb = _lg_streams("ab\n")
    @test (ui.flags & LK.SIO_ISATTY) != 0 && (ui.flags & LK.SIO_RAW) == 0 && LK.isSinput(ui)
    @test (uo.flags & LK.SIO_ISATTY) != 0
    # prompt arm: `prompt.next` and not raw and a tty: PL_write_prompt(true) (the prompt, then it clears `prompt.next`), the read,
    # the line ends in a newline: `prompt.next` again
    ld.prompt_next = true
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 8) == 3
    @test mem[1:3] == UInt8[0x61, 0x62, 0x0a]
    @test String(take!(outb)) == "|: "
    @test ld.prompt_next
    # the read starts at `from`
    gd, ld, ui, uo, outb = _lg_streams("ab\n")
    ld.prompt_next = false
    mem = zeros(UInt8, 8)
    @test LK.Sread_terminal(gd, ld, ui, mem, 4, 5) == 3
    @test mem == UInt8[0, 0, 0, 0x61, 0x62, 0x0a, 0, 0]
    # a read that does not end in a newline does not arm `prompt.next`; the flag was consumed by the prompt
    gd, ld, ui, uo, outb = _lg_streams("ab")
    ld.prompt_next = true
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 8) == 2
    @test String(take!(outb)) == "|: "
    @test !ld.prompt_next
    # a read of at most `size` bytes: the count of the read function, the newline test is on the LAST byte read (`buf[rc-1]`)
    gd, ld, ui, uo, outb = _lg_streams("a\nb")
    ld.prompt_next = false
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 2) == 2
    @test mem[1:2] == UInt8[0x61, 0x0a]
    @test ld.prompt_next
    ld.prompt_next = false
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 8) == 1
    @test mem[1] == 0x62
    @test !ld.prompt_next                                          # `b` is the last byte of this read: no newline
    # flush arm: no prompt due, the output is a tty: Sflush(Suser_output), nothing is prompted
    gd, ld, ui, uo, outb = _lg_streams("ab")
    ld.prompt_next = false
    LK.Sputcode(Int('x'), uo)                                      # line buffered: no newline, still pending
    @test outb.size == 0
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 8) == 2
    @test String(take!(outb)) == "x"
    @test !ld.prompt_next
    # raw tty: no prompt although `prompt.next`, the flag stays, the pending output is flushed
    gd, ld, ui, uo, outb = _lg_streams("ab")
    ui.flags |= LK.SIO_RAW
    ld.prompt_next = true
    LK.Sputcode(Int('y'), uo)
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 8) == 2
    @test String(take!(outb)) == "y"
    @test ld.prompt_next
    # the input is no tty: no prompt either, and the flush arm is taken (the output is a tty)
    gd, ld, ui, uo, outb = _lg_streams("ab")
    ui.flags &= ~LK.SIO_ISATTY
    ld.prompt_next = true
    LK.Sputcode(Int('z'), uo)
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 8) == 2
    @test String(take!(outb)) == "z"
    @test ld.prompt_next
    # neither stream is a tty: nothing is prompted and nothing is flushed
    gd, ld, ui, uo, outb = _lg_streams("ab")
    ui.flags &= ~LK.SIO_ISATTY
    uo.flags &= ~LK.SIO_ISATTY
    ld.prompt_next = true
    LK.Sputcode(Int('w'), uo)
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 8) == 2
    @test outb.size == 0
    @test ld.prompt_next
end

@testset "Sread_terminal (pl-os.c:2170-2210): end of file, another standard input, a stream that is not the standard input" begin
    # UNVERIFIED on the kernel: gate decides
    mem = zeros(UInt8, 8)
    # end of file on user_input: 0, `Sclearerr(Suser_input)` (eof and error flags), `prompt.next` set again
    gd, ld, ui, uo, outb = _lg_streams("")
    ui.flags |= LK.SIO_FEOF | LK.SIO_FERR
    ld.prompt_next = false
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 8) == 0
    @test (ui.flags & (LK.SIO_FEOF | LK.SIO_FERR)) == 0
    @test ld.prompt_next
    # a standard input that is not user_input (user_input was replaced): the end of file leaves everything alone
    gd, ld, s1, uo, outb = _lg_streams("")
    s2 = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer("zz"))
    @test s2 !== s1 && LK.isSinput(s1) && LK.Suser_input(ld) === s2
    s1.flags |= LK.SIO_FEOF | LK.SIO_FERR
    s2.flags |= LK.SIO_FERR
    ld.prompt_next = false
    @test LK.Sread_terminal(gd, ld, s1, mem, 1, 8) == 0
    @test (s1.flags & (LK.SIO_FEOF | LK.SIO_FERR)) == (LK.SIO_FEOF | LK.SIO_FERR)
    @test (s2.flags & LK.SIO_FERR) != 0                            # `Sclearerr(Suser_input)` was not done
    @test !ld.prompt_next
    # a stream that is not the standard input: the plain read, no prompt, no flush, `prompt.next` and `read_source` untouched
    gd, ld, ui, uo, outb = _lg_streams("ab\n")
    s3 = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer("cd\n"))
    s3.flags &= ~LK.SIO_STATIC                                     # `isSinput` is the static input
    @test !LK.isSinput(s3)
    ld.prompt_next = false
    LK.Sputcode(Int('q'), uo)
    rs0 = LK.source_location{_R}(_rs("f.pl"), LK.IOPOS(11, 12, 13, 14, 15))
    ld.read_source = rs0
    @test LK.Sread_terminal(gd, ld, s3, mem, 1, 8) == 3
    @test mem[1:3] == UInt8[0x63, 0x64, 0x0a]
    @test !ld.prompt_next                                          # the newline of a plain read arms nothing
    @test outb.size == 0                                           # nothing prompted, nothing flushed
    @test ld.read_source === rs0                                   # the else arm does not touch it
    ld.prompt_next = false
    s3b = LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer(""))
    s3b.flags &= ~LK.SIO_STATIC
    s3b.flags |= LK.SIO_FERR
    @test LK.Sread_terminal(gd, ld, s3b, mem, 1, 8) == 0           # end of file of a plain read: no Sclearerr, no re-arm
    @test !ld.prompt_next
    @test (s3b.flags & LK.SIO_FERR) != 0
    # `LD->read_source` is saved and restored: a copy with every field, the file atom, byte, char, line, line position, escape state
    gd, ld, ui, uo, outb = _lg_streams("ab\n")
    rs1 = LK.source_location{_R}(_rs("g.pl"), LK.IOPOS(21, 22, 23, 24, 25))
    ld.read_source = rs1
    ld.prompt_next = false
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 8) == 3
    rs2 = ld.read_source
    @test rs2 !== rs1                                              # `LD->read_source = oldsrc`: a restored copy
    @test rs2.position !== rs1.position
    @test rs2.file === rs1.file
    p1, p2 = rs1.position, rs2.position
    @test (p2.byteno, p2.charno, p2.lineno, p2.linepos, p2.esc_state) ==
        (21, 22, 23, 24, 25)
    p1.byteno = 99                                                 # the restored one does not alias the saved one
    @test p2.byteno == 21
    # the same on the end-of-file path
    gd, ld, ui, uo, outb = _lg_streams("")
    ld.read_source = rs1
    @test LK.Sread_terminal(gd, ld, ui, mem, 1, 8) == 0
    @test ld.read_source !== rs1 && ld.read_source.position.lineno == 23
end
