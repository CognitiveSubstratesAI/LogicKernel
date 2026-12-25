# ORIGINAL: SURGE-S10's gate — the class-A functions of pl-read.c (src/pl-read.jl: save_var_name, varInfo, clear_term_stack, readValHandleConst, ensureSpaceForTermRefs, unify_ptr_location); upstream has no such test.
# test/core_text/test_read_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's
# interface and the shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# EXPECTED VALUES. None of these functions is reachable from a Prolog goal by itself (each is a helper of the reader's
# variable table, term stack or error location), so swipl cannot be asked about them; the values are hand-written from
# pl-read.c at the pin, each comment naming the function it follows. The callers' behaviour is covered by the existing
# swipl differentials (test_read_term_swipl.jl: variables by first occurrence, the syntax errors' locations; attributed
# variables read as `X{...}`): a wrong helper would change those answers.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-read.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"Fresh read data over a string stream holding `text` (a 0 byte ends it): `(db, rd)`; the buffer holds the text from index 1."
function _s10_rd(text::String)
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    bytes = vcat(Vector{UInt8}(text), UInt8[0])
    s = LK.Sopen_string(copy(bytes), -1, "r")
    rd = LK.init_read_data(db.gd, db.ld, s)
    rd._rb.base = bytes
    rd.base = 1
    return db, rd
end

"A term's shape as a String: names, values and children (variables by their key)."
function _s10_shape(t::_R)::String
    k = kind(t)
    k === SYM && return "a:" * String(lk_name(t))
    k === GND && return "g:" * string(lk_value(t))
    k === VAR && return "V"
    return "(" * join((_s10_shape(child(t, i)) for i in 1:nchildren(t)), " ") * ")"
end

@testset "save_var_name: the name's bytes, copied" begin
    db, rd = _s10_rd("abcXYZdef")
    n = LK.save_var_name(4, 3, rd)               # pl-read.c save_var_name: the `len` bytes at `name`
    @test n == UInt8['X', 'Y', 'Z']
    rd._rb.base[4] = UInt8('Q')                  # a copy: a later change of the buffer does not reach the name
    @test n == UInt8['X', 'Y', 'Z']
    @test LK.save_var_name(1, 0, rd) == UInt8[]  # an empty name: no bytes
end

@testset "varInfo and lookupVariable: the variable records" begin
    db, rd = _s10_rd("Foo Bar Foo _ _")
    index(name, len) = LK.valVarInfo(LK.lookupVariable(name, len, rd).signature)
    @test index(1, 3) == 0                       # Foo: the first record
    @test index(5, 3) == 1                       # Bar: the second
    @test index(9, 3) == 0                       # Foo again: the first, counted twice
    @test index(13, 1) == 2                      # `_` is always a new record
    @test index(15, 1) == 3                      # ... and again
    v0 = LK.varInfo(LK.consVarInfo(0), rd)
    @test v0 !== nothing && v0.name == UInt8['F', 'o', 'o'] && v0.namelen == 3 &&
        v0.times == 2
    v1 = LK.varInfo(LK.consVarInfo(1), rd)
    @test v1 !== nothing && v1.name == UInt8['B', 'a', 'r'] && v1.times == 1
    v2 = LK.varInfo(LK.consVarInfo(2), rd)
    @test v2 !== nothing && v2.name == UInt8['_'] && v2.times == 1
    # varInfo(w) is NULL for a word that is no variable: a plain value or an unbound cell
    @test LK.varInfo(LK.consInt(Int64(1)), rd) === nothing
    @test LK.varInfo(LK.word(0), rd) === nothing
end

@testset "clear_term_stack: no entry is left" begin
    db, rd = _s10_rd("x")
    t1 = LK.alloc_term(rd)
    t2 = LK.alloc_term(rd)
    @test t1 != 0 && t2 != 0 && t1 != t2
    @test rd.term_stack.terms == [t1, t2]
    @test rd.term_stack.top == 2 && rd.term_stack.allocated == 2
    LK.clear_term_stack(rd)                      # pl-read.c clear_term_stack: discardBuffer(&term_stack.terms)
    @test isempty(rd.term_stack.terms)
    @test rd.term_stack.top == 0 && rd.term_stack.allocated == 0
    t3 = LK.alloc_term(rd)                       # usable again: a new term reference
    @test !(t3 in (0, t1, t2)) && rd.term_stack.terms == [t3]
    rd.term_stack.top = 0
    LK._setHandle_w!(t3, LK.consInt(Int64(7)), rd)
    @test LK.alloc_term(rd) == t3                # below `allocated`: the same reference, a variable again
    @test db.ld.slots[t3 + 1] == LK.word(0)
end

@testset "readValHandleConst!: the constant, and the entry cleared" begin
    db, rd = _s10_rd("x")
    t = LK.alloc_term(rd)
    a = lk_sym(_R, :attr)
    LK._setHandle!(t, a, rd)
    w = LK.readValHandleConst!(t, rd)            # pl-read.c readValHandleConst: *argp = w; setVar(*valTermRef(term))
    @test w == LK._word_of!(db.ld, a)
    @test db.ld.slots[t + 1] == LK.word(0)
end

@testset "ensureSpaceForTermRefs: room for term references" begin
    db, rd = _s10_rd("x")
    @test LK.ensureSpaceForTermRefs(db.ld, 4)    # pl-read.c ensureSpaceForTermRefs: ensureLocalSpace(n*sizeof(word)) on a fresh engine
    @test db.ld.exception_term == 0
end

@testset "unify_ptr_location: the location of a buffer index" begin
    db, rd = _s10_rd("abc\nde")
    for here in (1, 3, 5, 6)
        want = LK.unify_location(LK.ptr_to_location(here, rd), rd)    # pl-read.c: ptr_to_location, then unify_location
        got = LK.unify_ptr_location(here, rd)
        @test _s10_shape(got) == _s10_shape(want)
    end
    # the position moves with the index: a later index never gives an earlier character number
    p1 = LK.ptr_to_location(1, rd).position
    p5 = LK.ptr_to_location(5, rd).position
    @test p5.charno > p1.charno
    # pl-read.c:1080 `while( (s = utf8_get_uchar(s, &c)) < here )` tests the position AFTER the character, so the
    # character just before `here` is not counted: the newline at index 4 counts from index 6 on, not at 5
    @test p5.charno == p1.charno + 3
    @test p5.lineno == p1.lineno
    p6 = LK.ptr_to_location(6, rd).position
    @test p6.charno == p1.charno + 4
    @test p6.lineno == p1.lineno + 1
    @test p6.linepos == 0                        # pl-read.c:1085 `ll = s+1`, one past the newline's end
    # and a syntax error built by makeErrorTerm carries that location (its last child)
    rd.token_start = 5
    err = LK.makeErrorTerm("illegal_number", nothing, nothing, rd)
    @test lk_name(child(err, 1)) == :error
    @test _s10_shape(child(err, 3)) == _s10_shape(LK.unify_ptr_location(5, rd))
end
