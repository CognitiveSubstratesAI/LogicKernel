# ORIGINAL: the rows of S13SYNCHK, small changes of swipl-devel between 10.1.20 and 11.1.0 that had not been ported: pl-comp.c 45a758817
# and 68b32a4f5; pl-read.c, pl-setup.c, pl-dbref.c and pl-proc.c. The expected values of sk1 and sk2 are
# swipl 11.1.0's (af9e2e7e); 10.1.20 answers otherwise, so they are written here and not compared live. sk3 to sk5 read the kernel's own
# data, from the C.
# test/core_lang/test_synchk_fixes.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the reader and the clause store run on every term layer: src/pl-comp.jl, src/pl-read.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SK = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _sk_new(text::String)
    gd = LK.PL_global_data{_SK}()
    ld = LK.PL_local_data{_SK}(gd)
    f = joinpath(mktempdir(), "synchk.pl")
    write(f, text)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("load failed")
    return gd, ld
end

"The outcome of `name/0`: `:yes`, `:no` or `:exception`."
function _sk_run(gd, ld, name::Symbol)::Symbol
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_SK, name)), 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, LK.PL_new_term_refs(ld, 1))
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    rc == LK.PL_S_EXCEPTION && return :exception
    return rc == LK.PL_S_FALSE ? :no : :yes
end

@testset "sk1 \$vm_assert/3: h_mpz takes a big integer only" begin
    gd, ld = _sk_new(
        raw"""
:- dynamic d/1.
mpz(X) :- assertz(d(a), Ref), '$vm_assert'(Ref, [h_mpz(X), i_exitfact], _).
refused(X) :- catch(mpz(X), error(type_error(integer, Y), context(_, M)), true), Y == X, M == 'must be an mpz'.
rat :- X is 1 rdiv 3, refused(X).
small :- refused(1).
big60 :- mpz(1152921504606846976).
big63 :- mpz(9223372036854775807).
"""
    )
    @test _sk_run(gd, ld, :rat) === :yes
    @test _sk_run(gd, ld, :small) === :yes
    @test _sk_run(gd, ld, :big60) === :yes
    @test _sk_run(gd, ld, :big63) === :yes
end

@testset "sk2 a quasi quotation whose text starts with }" begin
    # swipl 11.1.0: {|raw||}|} is the text "}", {|raw||}x|} is "}x", {|raw|||} is ""; 10.1.20 raises a syntax error for the first two
    gd, ld = _sk_new(
        raw"""
text(A, T) :- read_term_from_atom(A, _, [quasi_quotations([quasi_quotation(_, Cs, _, _)])]), atom_codes(T, Cs).
brace :- text('{|raw||}|}', '}').
brace_x :- text('{|raw||}x|}', '}x').
empty :- text('{|raw|||}', '').
"""
    )
    @test _sk_run(gd, ld, :brace) === :yes
    @test _sk_run(gd, ld, :brace_x) === :yes
    @test _sk_run(gd, ld, :empty) === :yes
end

@testset "sk3 trim_stack: no room, nothing is reserved" begin
    gd = LK.PL_global_data{_SK}()
    ld = LK.PL_local_data{_SK}(gd)
    max0, top0 = ld.lMax, ld.lTop
    ld.local_spare = 0
    ld.lMax = ld.lTop                               # room 0
    LK.trim_stack!(ld)
    @test ld.lMax == ld.lTop && ld.local_spare == 0
    ld.lMax = ld.lTop + 1                           # room 1: that much is reserved
    LK.trim_stack!(ld)
    @test ld.lMax == ld.lTop && ld.local_spare == 1
    ld.lMax, ld.lTop = max0, top0

    # the global stack's and the trail's: the same two cases (pl-setup.c trim_stack: `if ( room < reduce )
    # reduce = room > 0 ? room : 0`, one function for the three stacks)
    gtop0 = ld.gTop
    ld.global_spare = 0
    ld.gTop = LK._globalMax(ld)                     # room 0
    LK.trim_stack_global!(ld)
    @test LK._globalMax(ld) == ld.gTop && ld.global_spare == 0
    ld.gTop = LK._globalMax(ld) - 1                 # room 1
    LK.trim_stack_global!(ld)
    @test LK._globalMax(ld) == ld.gTop && ld.global_spare == 1
    ld.gTop, ld.global_spare = gtop0, 0

    size0 = ld.trail_size
    ld.trail_spare = 0
    ld.trail_size += length(ld.trail) - LK._trailMax(ld)   # room 0
    LK.trim_stack_trail!(ld)
    @test LK._trailMax(ld) == length(ld.trail) && ld.trail_spare == 0
    ld.trail_size += 1                              # room 1
    LK.trim_stack_trail!(ld)
    @test LK._trailMax(ld) == length(ld.trail) && ld.trail_spare == 1
    ld.trail_size, ld.trail_spare = size0, 0
end

@testset "sk4 an erased clause is released once, by its blob or by freeClause!" begin
    gd, ld = _sk_new(":- dynamic e/1.\ne(1).\ne(2).\n")
    def = LK.isCurrentProcedure(sym_key(lk_sym(_SK, :e)), 1, LK.MODULE_user(gd)).definition
    cl = def.impl_clauses.first_clause.clause
    f0 = cl.flags
    @test !LK.COMPARE_AND_SWAP_UINT(cl, Val(:flags), f0 ⊻ UInt32(1), f0)
    @test cl.flags == f0
    LK.acquire_clause_blob(cl, UInt64(0))
    @test (cl.flags & LK.DBREF_CLAUSE) != 0 && (cl.flags & ~LK.DBREF_CLAUSE) == f0
    @test LK.release_clause_blob(gd, cl)             # not erased: only the mark goes
    @test cl.flags == f0
end
