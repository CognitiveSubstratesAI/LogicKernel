# ORIGINAL: READ1's rows — pl-read.c `free_read_data` and `discard_pframe` (swipl-devel 18168e629eab). The two are C memory devices
# whose observable part is the state they leave, so the rows are WHITE-BOX on that state; the end-to-end rows (atom_to_term/3, the
# call that now ends in `free_read_data`) take their answers from swipl 10.1.20 (`swipl -g ... -t halt`, 2026-12-11):
#   atom_to_term('foo(X, Y, X)', T, B)   T = foo(A,B,A), B = ['X'=A,'Y'=B]
#   atom_to_term('g(Z, _W, _, Z)', T, B) T = g(A,B,C,A), B = ['Z'=A,'_W'=B]
#   atom_to_term('foo(a, b', _, _)       error(syntax_error(operator_expected), _)
#   atom_to_term('f(a b)', _, _)         error(syntax_error(operator_expected), _)
# test/core_lang/test_read1_swipl.jl — on every term type:
#   * free_read_data: the read buffer back to size 0, the variable table (records, hash size, buckets), both operator queues and
#     the term stack empty; a read data freed twice, or never used, is fine; a freed one is used again (clearBuffer);
#   * the same after a real read (`read_term`): two variable records before, none after, the term read is intact;
#   * discard_pframe: a compound frame drops its functor, every other kind keeps what it holds, no field else changes;
#   * atom_to_term/3 (read, free) keeps its answers: bindings, anonymous variables, the two syntax errors.
# NOT TESTED HERE (left for a later piece): `need_unlock` (no locked-atom field), pl-trie.c's `print_key`, `print_keys`,
# `move_buffer`, `grow_codes` (a debugging help under `#if 0`, a temporary buffer and a sizing pass the kernel does not have).
# Mutation-tested by tools/mutants/READ1.py.
# # UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_r1s(x) = lk_sym(_R1, Symbol(x))

"A read data on a string stream over `text`: `(gd, ld, stream, rd)`."
function _r1_rd(text::String)
    gd = LK.PL_global_data{_R1}()
    ld = LK.PL_local_data{_R1}(gd)
    bytes = Vector{UInt8}(codeunits(text))
    s = LK.Sopen_string(bytes, length(bytes), "r")
    s.encoding = LK.ENC_UTF8
    return gd, ld, s, LK.init_read_data(gd, ld, s)
end

"A read data with something in every buffer `free_read_data` releases."
function _r1_filled()
    gd, ld, s, rd = _r1_rd("a.")
    LK.clearBuffer(rd)                                   # the read buffer: size 256
    push!(rd.vt.var_buffer, LK.variable(UInt8[0x58], 1, 0, 1, 0, LK.consVarInfo(1), false))
    rd.vt.var_hash_size = 4
    rd.vt.var_buckets = [0, 0, 0, 0]
    push!(rd.op.out_queue, LK.out_entry(0, 1200))
    push!(rd.op.side_queue, LK.op_entry{_R1}())
    LK.alloc_term(rd)
    LK.alloc_term(rd)
    return rd, s
end

"A put of `v` into a new term reference (a variable for the unbound arguments)."
function _r1_put(ld, v::_R1)::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, v, LK.PutVarMap())
    return t
end

@testset "READ1 free_read_data: every buffer back to its fresh state" begin
    rd, s = _r1_filled()
    # the premises: each buffer holds something, so an emptied one is the function's doing
    @test rd._rb.size == 256 && length(rd._rb.base) == 256
    @test length(rd.vt.var_buffer) == 1 && rd.vt.var_hash_size == 4 &&
        length(rd.vt.var_buckets) == 4
    @test length(rd.op.out_queue) == 1 && length(rd.op.side_queue) == 1
    @test rd.term_stack.allocated == 2 && rd.term_stack.top == 2 &&
        length(rd.term_stack.terms) == 2
    @test LK.free_read_data(rd) === nothing
    @test rd._rb.size == 0
    @test isempty(rd._rb.base)
    @test rd._rb.here == 0
    @test rd._rb.end_ == 0
    @test isempty(rd.vt.var_buffer)
    @test rd.vt.var_hash_size == 0
    @test isempty(rd.vt.var_buckets)
    @test isempty(rd.op.out_queue)
    @test isempty(rd.op.side_queue)
    @test isempty(rd.term_stack.terms)
    @test rd.term_stack.allocated == 0
    @test rd.term_stack.top == 0
    # freed twice: nothing left to free
    @test LK.free_read_data(rd) === nothing
    @test rd._rb.size == 0 && isempty(rd.vt.var_buffer) && rd.term_stack.top == 0
    # a freed read data is used again: the buffer starts as init_read_data's
    LK.clearBuffer(rd)
    @test rd._rb.size == 256
    t = LK.alloc_term(rd)
    @test t != 0 && rd.term_stack.terms == [t] && rd.term_stack.top == 1
    LK.Sclose(s)
end

@testset "READ1 free_read_data: a read data never used" begin
    gd, ld, s, rd = _r1_rd("a.")
    @test LK.free_read_data(rd) === nothing
    @test rd._rb.size == 0 && isempty(rd._rb.base)
    @test isempty(rd.vt.var_buffer) && rd.vt.var_hash_size == 0
    @test isempty(rd.op.out_queue) && isempty(rd.op.side_queue)
    @test rd.term_stack.allocated == 0 && rd.term_stack.top == 0
    LK.Sclose(s)
end

@testset "READ1 free_read_data after a real read_term" begin
    gd, ld, s, rd = _r1_rd("foo(X, Y, X).")
    term = _r1_put(ld, mk_var(_R1, LK.fresh_var_keys!(1)))
    @test LK.read_term(term, rd)
    @test length(rd.vt.var_buffer) == 2                  # X and Y
    @test rd._rb.size >= 256
    LK.free_read_data(rd)
    @test isempty(rd.vt.var_buffer)
    @test rd._rb.size == 0
    @test rd.term_stack.top == 0 && rd.term_stack.allocated == 0
    # the term read is untouched: foo(A, B, A)
    t = lk_answer(ld, term)
    @test nchildren(t) == 4
    @test String(lk_name(child(t, 1))) == "foo"
    @test kind(child(t, 2)) === VAR && kind(child(t, 3)) === VAR
    @test var_key(child(t, 2)) == var_key(child(t, 4))
    @test var_key(child(t, 2)) != var_key(child(t, 3))
    LK.Sclose(s)
end

"A frame of `kind` holding `functor` as its compound functor (3 arguments) and `bf` as its bracket functor."
function _r1_frame(kind, functor, bf)
    gd, ld, s, rd = _r1_rd("a.")
    cs = LK.cterm_state{_R1}(rd, 0, 0, 0, 0)
    return LK.pframe{_R1}(
        nothing, 0, 0, cs, LK.op_entry{_R1}(), 1200, 0, kind, LK.AF_OPERAND, LK.REDUCE_LEFT,
        0, functor, 3, 0, 0, nothing, 0, 0, 0, bf, 7, 8, "", 0, 0, 0, 0, 0
    )
end

@testset "READ1 discard_pframe: a compound frame drops its functor" begin
    f = _r1_frame(LK.PF_COMPOUND, _r1s(:foo), _r1s(:bar))
    @test f.compound_functor !== nothing
    @test LK.discard_pframe(f) === nothing
    @test f.compound_functor === nothing                 # PL_unregister_atom(functor)
    @test f.compound_arity == 3                          # nothing else changes
    @test f.bracket_functor !== nothing
    @test f.bracket_open == 7 && f.bracket_close == 8
    @test f.maxpri == 1200 && f.kind == LK.PF_COMPOUND
    # discarded again: nothing left to drop
    @test LK.discard_pframe(f) === nothing
    @test f.compound_functor === nothing
end

@testset "READ1 discard_pframe: the other kinds keep what they hold" begin
    for kind in (
        LK.PF_NONE, LK.PF_BLOB, LK.PF_LIST_ELEM, LK.PF_LIST_TAIL, LK.PF_DICT,
        LK.PF_BRACKET, LK.PF_QQ
    )
        f = _r1_frame(kind, _r1s(:foo), _r1s(:bar))
        @test LK.discard_pframe(f) === nothing
        @test f.compound_functor !== nothing             # `default: break`
        @test f.bracket_functor !== nothing
        @test f.compound_arity == 3
        @test f.kind == kind
    end
end

"`atom_to_term(Text, T, B)` on a new database: `(ok, T, B, gd, ld)`; the exception stays in `ld`."
function _r1_a2t(text::String)
    gd = LK.PL_global_data{_R1}()
    ld = LK.PL_local_data{_R1}(gd)
    a = _r1_put(ld, _r1s(text))
    t = _r1_put(ld, mk_var(_R1, LK.fresh_var_keys!(1)))
    b = _r1_put(ld, mk_var(_R1, LK.fresh_var_keys!(1)))
    ok = LK.atom_to_term(ld, a, t, b, LK.PL_ATOM)
    return ok, t, b, gd, ld
end

"The `X` of a syntax error `error(syntax_error(X), _)` the call left in `ld`."
function _r1_syntax(ld)::String
    e = lk_answer(ld, LK.PL_exception(ld, 0))
    @test nchildren(e) == 3 && String(lk_name(child(e, 1))) == "error"
    se = child(e, 2)
    @test nchildren(se) == 2 && String(lk_name(child(se, 1))) == "syntax_error"
    return String(lk_name(child(se, 2)))
end

@testset "READ1 atom_to_term/3 (read then free_read_data): bindings as swipl" begin
    ok, t, b, gd, ld = _r1_a2t("foo(X, Y, X)")
    @test ok
    tt, bb = lk_answers(ld, t, b)         # ONE export: the variables the term and the bindings share stay shared
    @test nchildren(tt) == 4 && String(lk_name(child(tt, 1))) == "foo"
    @test var_key(child(tt, 2)) == var_key(child(tt, 4))
    @test var_key(child(tt, 2)) != var_key(child(tt, 3))
    # bb = ['X'=A, 'Y'=B]
    @test nchildren(bb) == 3
    e1 = child(bb, 2)
    @test String(lk_name(child(e1, 1))) == "="
    @test String(lk_name(child(e1, 2))) == "X"
    @test var_key(child(e1, 3)) == var_key(child(tt, 2))
    rest = child(bb, 3)
    @test nchildren(rest) == 3
    e2 = child(rest, 2)
    @test String(lk_name(child(e2, 2))) == "Y"
    @test var_key(child(e2, 3)) == var_key(child(tt, 3))
    @test nchildren(child(rest, 3)) != 3                 # the list ends: two bindings
end

@testset "READ1 atom_to_term/3: anonymous variables are not bound" begin
    ok, t, b, gd, ld = _r1_a2t("g(Z, _W, _, Z)")
    @test ok
    tt = lk_answer(ld, t)
    @test nchildren(tt) == 5
    @test var_key(child(tt, 2)) == var_key(child(tt, 5))
    @test length(unique(var_key(child(tt, i)) for i in 2:4)) == 3
    bb = lk_answer(ld, b)                                # ['Z'=A, '_W'=B]: `_` is not listed
    names = String[]
    while nchildren(bb) == 3
        push!(names, String(lk_name(child(child(bb, 2), 2))))
        bb = child(bb, 3)
    end
    @test names == ["Z", "_W"]
end

@testset "READ1 atom_to_term/3: a syntax error is raised as swipl's" begin
    ok, t, b, gd, ld = _r1_a2t("foo(a, b")
    @test !ok
    @test _r1_syntax(ld) == "operator_expected"
    ok, t, b, gd, ld = _r1_a2t("f(a b)")
    @test !ok
    @test _r1_syntax(ld) == "operator_expected"
end
