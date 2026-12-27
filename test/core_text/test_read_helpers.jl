# ORIGINAL: READ2 — the small helpers of pl-read.c that the reader's other functions call: no upstream test file names them (swipl-devel's tests reach them only through read_term/2), so there is no swipl differential; the values pinned are the C text's.
# test/core_text/test_read_helpers.jl — src/pl-read.jl: truePrologFlagNoLD, varInfo, unify_ptr_location,
# clear_term_stack, readValHandleConst, ensureSpaceForTermRefs, discard_pframe, read_blob_arg, initCharConversion,
# pl_char_conversion, pl_current_char_conversion; and src/os/pl-ctype-pred.jl: mkctype and the f_is_* it defines.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the reader's helpers over the read data: src/pl-read.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _RH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _RH_GD = LK.PL_global_data{_RH}()
const _RH_LD = LK.PL_local_data{_RH}(_RH_GD)

"Read data on a string stream holding `text`; the stream is closed by the caller."
function _rh_data(text::String)
    bytes = Vector{UInt8}(codeunits(text))
    s = LK.Sopen_string(bytes, length(bytes), "r")
    s.encoding = LK.ENC_UTF8
    return LK.init_read_data(_RH_GD, _RH_LD, s), s
end

"A frame of the given kind, as `complex_term` pushes it."
function _rh_frame(rd, kind::LK.pf_kind)
    return LK.pframe{_RH}(
        nothing, 0, 0, LK.cterm_state{_RH}(rd, 0, 0, 0, 0), LK.op_entry{_RH}(), 0, 0,
        kind, LK.AF_OPERAND, LK.REDUCE_LEFT,
        0, nothing, 0,                  # compound
        0, 0, nothing, 0,               # blob
        0, 0,                           # list
        nothing, 0, 0, "",              # bracket
        0, 0,                           # dict
        0, 0, 0                         # qq
    )
end

@testset "truePrologFlagNoLD answers as truePrologFlag does" begin
    ld = _RH_LD
    for flag in (LK.PLFLAG_CHARESCAPE, LK.PLFLAG_GC, LK.PLFLAG_TRACE_GC)
        @test LK.truePrologFlagNoLD(ld, flag) === LK.truePrologFlag(ld, flag)
    end
end

@testset "ptr_to_pos: a place before the last one asked for is counted from the start again" begin
    rd, s = _rh_data("a\u00e9bc.")
    @test LK.raw_read2(rd)
    @test LK.ptr_to_pos(5, rd) == 3                 # a, two bytes, b
    @test LK.ptr_to_pos(2, rd) == 1
    @test LK.ptr_to_pos(4, rd) == 2
    LK.Sclose(s)
end

@testset "the start of an unclosed comment keeps the stream's escape state" begin
    ld = LK.PL_local_data{_RH}(_RH_GD)              # the syntax error stays with this engine
    bytes = Vector{UInt8}(codeunits("'\e]x'/* a"))  # ESC ] in a quoted atom: a control string, not ended when the comment begins
    s = LK.Sopen_string(bytes, length(bytes), "r")
    s.encoding = LK.ENC_UTF8
    s.position = s.posbuf                           # Sopen_string leaves it NULL (memset): no position, no escape state
    rd = LK.init_read_data(_RH_GD, ld, s)
    @test !LK.raw_read2(rd)
    @test ld.read_source.position.esc_state != 0
    LK.Sclose(s)
end

@testset "varInfo: the record of a variable's word, nothing for a value or an unbound cell" begin
    rd, s = _rh_data("f(X).")
    v = LK.variable(UInt8[0x58], 1, 0, 1, 0, LK.consVarInfo(0), false)         # `X`, the first variable
    push!(rd.vt.var_buffer, v)
    @test LK.varInfo(v.signature, rd) === v
    @test LK.varInfo(LK.consVarInfo(0), rd) === LK.var_from_index(0, rd)
    @test LK.varInfo(LK.consInt(Int64(0)), rd) === nothing
    @test LK.varInfo(LK.word(0), rd) === nothing
    LK.Sclose(s)
end

@testset "readValHandleConst: the entry's word, and the entry is cleared" begin
    rd, s = _rh_data("f(X).")
    t = LK.alloc_term(rd)
    w = LK._atom_word!(_RH_LD, lk_sym(_RH, :abc))
    LK._setHandle_w!(t, w, rd)
    @test rd.ld.slots[t + 1] == w
    @test LK.readValHandleConst!(t, rd) == w
    @test rd.ld.slots[t + 1] == LK.word(0)
    LK.Sclose(s)
end

@testset "clear_term_stack frees the entries" begin
    rd, s = _rh_data("f(X).")
    LK.alloc_term(rd)
    LK.alloc_term(rd)
    @test length(rd.term_stack.terms) == 2
    @test LK.clear_term_stack(rd) === nothing
    @test isempty(rd.term_stack.terms)
    LK.Sclose(s)
end

@testset "ensureSpaceForTermRefs: room for term references on the local stack" begin
    @test LK.ensureSpaceForTermRefs(_RH_LD, 1) === true
    @test LK.ensureSpaceForTermRefs(_RH_LD, 100) === true
end

@testset "discard_pframe: a frame still on the stack when the read fails is released" begin
    rd, s = _rh_data("f(X).")
    for k in
        (LK.PF_NONE, LK.PF_COMPOUND, LK.PF_BLOB, LK.PF_LIST_ELEM, LK.PF_DICT, LK.PF_BRACKET)
        @test LK.discard_pframe(_rh_frame(rd, k)) === nothing
    end
    LK.Sclose(s)
end

@testset "read_blob_arg: the next argument stops at `,` or `)`, priority 999, no positions" begin
    rd, s = _rh_data("f(X).")
    f = _rh_frame(rd, LK.PF_BLOB)
    req = LK.ct_request(nothing, 1200, 7)
    @test LK.read_blob_arg(f, req) == LK.CTR_SUB
    @test req.stop == ",)"
    @test req.maxpri == 999
    @test req.positions == 0
    LK.Sclose(s)
end

@testset "unify_ptr_location: the location term of a buffer index" begin
    rd, s = _rh_data("foo(bar). ")
    ok, _ = LK.raw_read(rd)
    @test ok
    loc = LK.unify_ptr_location(rd.token_start, rd)
    @test LK.compareStandard(
        loc, LK.unify_location(LK.ptr_to_location(rd.token_start, rd), rd)
    ) == LK.CMP_EQUAL
    @test nchildren(loc) == 3                                   # string(Text, CharNo): a string stream
    @test string(lk_name(child(loc, 1))) == "string"
    LK.Sclose(s)
end

# ── char conversion (pl-read.c: initCharConversion, char_conversion/2, current_char_conversion/2) ──
# The table is `GD->char_conversion_table`: 257 slots, the conversion of character c (-1 ..= 255) in slot c + 2.

"A database and an engine that runs 'in a query': `ld.GD` is the database, as `PL_open_query` sets it."
function _cc_db_ld()
    gd = LK.PL_global_data{_RH}()
    ld = LK.PL_local_data{_RH}(gd)
    ld.GD = gd
    return gd, ld
end

"A term reference holding the integer `i`, or a fresh variable for `nothing`."
function _cc_ref(ld, i::Union{Nothing, Int})::Int
    t = LK.PL_new_term_ref(ld)
    i === nothing ? LK.PL_put_variable(ld, t) : LK.PL_put_integer(ld, t, i)
    return t
end

"A control argument: `FRG_FIRST_CALL`, or `FRG_REDO` with the integer a `PL_retry(n)` gave."
_cc_ctl(ctl::Int, n::Int=0) = LK.foreign_context{_RH}(ctl, UInt(n), nothing)

# `current_char_conversion/2` answers one-character atoms (pl-read.c: `PL_unify_char(.., PL_CHAR)`; swipl
# 10.1.20 answers `current_char_conversion(a, X)` with `X = a`): the character code of such an atom.
_cc_char(ld, t) = LK.PL_is_atom(ld, t) ? LK.PL_get_char(ld, t, false) : nothing
function _cc_atom(ld, c::Int)::Int
    t = _cc_ref(ld, nothing)
    LK.PL_unify_char(ld, t, c, :char) || error("no atom for $c")
    return t
end

@testset "initCharConversion: the identity on -1 .. 255 (slot c + 2), the table of a new database" begin
    tbl = LK.initCharConversion(fill(-7, 257))
    @test length(tbl) == 257
    @test tbl == collect(-1:255)
    @test tbl[1] == -1                                          # EOF
    @test tbl[Int('a') + 2] == Int('a')
    gd, _ = _cc_db_ld()
    @test gd.char_conversion_table == collect(-1:255)
    gd2, _ = _cc_db_ld()
    @test gd.char_conversion_table !== gd2.char_conversion_table    # one table per database
end

@testset "char_conversion/2 sets one slot; current_char_conversion/2 reads it back" begin
    gd, ld = _cc_db_ld()
    tbl = gd.char_conversion_table
    @test LK.pl_char_conversion(ld, _cc_ref(ld, Int('a')), _cc_ref(ld, Int('b'))) ==
        LK.FTRUE
    @test tbl[Int('a') + 2] == Int('b')
    @test tbl[Int('b') + 2] == Int('b')                         # no other slot moved
    @test tbl[Int('c') + 2] == Int('c')

    out = _cc_ref(ld, nothing)
    r = LK.pl_current_char_conversion(
        ld, _cc_ref(ld, Int('a')), out, _cc_ctl(LK.FRG_FIRST_CALL)
    )
    @test r == LK.FTRUE                                         # a bound In: deterministic
    @test _cc_char(ld, out) == Int('b')
    out = _cc_ref(ld, nothing)
    @test LK.pl_current_char_conversion(
        ld, _cc_ref(ld, Int('z')), out, _cc_ctl(LK.FRG_FIRST_CALL)
    ) == LK.FTRUE
    @test _cc_char(ld, out) == Int('z')                # untouched: the identity
    @test LK.pl_current_char_conversion(                        # a bound Out that differs fails
        ld, _cc_ref(ld, Int('a')), _cc_atom(ld, Int('a')), _cc_ctl(LK.FRG_FIRST_CALL)
    ) == LK.FFALSE
    @test LK.pl_current_char_conversion(                        # and one that agrees succeeds
        ld, _cc_ref(ld, Int('a')), _cc_atom(ld, Int('b')), _cc_ctl(LK.FRG_FIRST_CALL)
    ) == LK.FTRUE
end

@testset "char_conversion/2: a code above 255 is ignored; a conversion may map to any code" begin
    gd, ld = _cc_db_ld()
    before = copy(gd.char_conversion_table)
    @test LK.pl_char_conversion(ld, _cc_ref(ld, 300), _cc_ref(ld, Int('a'))) == LK.FTRUE
    @test gd.char_conversion_table == before
    @test LK.pl_char_conversion(ld, _cc_ref(ld, 255), _cc_ref(ld, 20013)) == LK.FTRUE
    @test gd.char_conversion_table[255 + 2] == 20013
    @test LK.pl_char_conversion(ld, _cc_ref(ld, 0), _cc_ref(ld, 1)) == LK.FTRUE     # the first slot of the 0 .. 255 range
    @test gd.char_conversion_table[0 + 2] == 1
    @test gd.char_conversion_table[1] == -1                     # EOF's slot is never written by a character
    out = _cc_ref(ld, nothing)
    @test LK.pl_current_char_conversion(
        ld, _cc_ref(ld, 300), out, _cc_ctl(LK.FRG_FIRST_CALL)
    ) == LK.FTRUE                                               # beyond the table: itself
    @test _cc_char(ld, out) == 300
end

@testset "current_char_conversion/2 enumerates 0 .. 255 with the next character as its context" begin
    gd, ld = _cc_db_ld()
    gd.char_conversion_table[Int('q') + 2] = Int('Q')
    seen = Tuple{Int, Int}[]
    ctl = _cc_ctl(LK.FRG_FIRST_CALL)
    while true
        tin, tout = _cc_ref(ld, nothing), _cc_ref(ld, nothing)
        r = LK.pl_current_char_conversion(ld, tin, tout, ctl)
        r == LK.FFALSE && break
        @test (r & LK.FRG_REDO_MASK) == LK.REDO_INT             # PL_retry(ctx + 1)
        push!(seen, (_cc_char(ld, tin), _cc_char(ld, tout)))
        ctl = _cc_ctl(LK.FRG_REDO, Int(r >> LK.FRG_REDO_BITS))
    end
    @test length(seen) == 256
    @test first.(seen) == collect(0:255)
    @test seen[Int('q') + 1] == (Int('q'), Int('Q'))
    @test all(p -> p[1] == p[2], filter(p -> p[1] != Int('q'), seen))
    @test LK.pl_current_char_conversion(
        ld, _cc_ref(ld, nothing), _cc_ref(ld, nothing), _cc_ctl(LK.FRG_CUTTED)
    ) ==
        LK.FTRUE
end

# ── pl-ctype.c mkctype: the thirteen f_is_* class tests it defines ──

@testset "mkctype: each f_is_NAME is (PL_ctype_flags(chr) & mask) != 0, for every ASCII code and a few beyond" begin
    classes = (
        (LK.f_is_alnum, LK.PL_CTYPE_ALNUM), (LK.f_is_alpha, LK.PL_CTYPE_ALPHA),
        (LK.f_is_blank, LK.PL_CTYPE_BLANK), (LK.f_is_cntrl, LK.PL_CTYPE_CNTRL),
        (LK.f_is_digit, LK.PL_CTYPE_DIGIT), (LK.f_is_eol, LK.PL_CTYPE_EOL),
        (LK.f_is_graph, LK.PL_CTYPE_GRAPH), (LK.f_is_lower, LK.PL_CTYPE_LOWER),
        (LK.f_is_print, LK.PL_CTYPE_PRINT), (LK.f_is_punct, LK.PL_CTYPE_PUNCT),
        (LK.f_is_space, LK.PL_CTYPE_SPACE), (LK.f_is_sterm, LK.PL_CTYPE_STERM),
        (LK.f_is_upper, LK.PL_CTYPE_UPPER)
    )
    @test length(classes) == 13
    for (f, mask) in classes, c in vcat(0:127, [233, 945, 8232, 12288, 66560])
        @test f(c) === ((Int(LK.PL_ctype_flags(c)) & Int(mask)) != 0)
    end
    # the values themselves, not only the formula
    @test LK.f_is_alpha(Int('a')) && LK.f_is_alnum(Int('a')) && LK.f_is_lower(Int('a')) &&
        !LK.f_is_upper(Int('a'))
    @test LK.f_is_upper(Int('A')) && !LK.f_is_lower(Int('A'))
    @test LK.f_is_digit(Int('7')) && LK.f_is_alnum(Int('7')) && !LK.f_is_alpha(Int('7'))
    @test LK.f_is_space(Int(' ')) && LK.f_is_blank(Int(' ')) && LK.f_is_print(Int(' ')) &&
        !LK.f_is_graph(Int(' '))
    @test LK.f_is_eol(Int('\n')) && LK.f_is_cntrl(Int('\n'))
    @test LK.f_is_punct(Int('!')) && LK.f_is_graph(Int('!')) && !LK.f_is_alnum(Int('!'))
    @test !LK.f_is_sterm(Int('a'))
end

@testset "mkctype: a class test carries its docstring" begin
    # the module's own doc table: `Base.Docs.doc` answers from it only when the REPL is loaded
    docs = Base.Docs.meta(LK)[Base.Docs.Binding(LK, :f_is_alpha)]
    @test any(d -> occursin("Unicode alphabetic", join(d.text)), values(docs.docs))
end
