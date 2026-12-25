# ORIGINAL (S13ATREF3): white-box: the mutex of a memory file (memfile.c LOCK, UNLOCK, release_memfile), and the
# text of a memory file of the empty atom.
# NOT RUN when written (edit-only).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _A3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh database with a new memory file: the local data, 5 argument references (the handle first), the file."
function _a3_memfile()
    gd = LK.PL_global_data{_A3}()
    ld = LK.PL_local_data{_A3}(gd)
    h = LK.PL_new_term_refs(ld, 5)
    @test LK.pl_new_memory_file_1_va(ld, h, 1, _a3_ctx()) == LK.FTRUE
    return ld, h, gd.memory_files[end]::LK.clib_memfile
end

_a3_ctx() = LK.control_t{_A3}(0, UInt(0), nothing)

"Make the arguments after the handle `h` fresh variables and forget a pending exception."
function _a3_clear(ld, h)
    LK.PL_clear_exception(ld)
    for i in 1:4
        LK.PL_put_variable(ld, h + i)
    end
end

@testset "memfile.c get_memfile locks, release_memfile unlocks ($LK_TERM_IMPL)" begin
    ld, h, m = _a3_memfile()
    @test !islocked(m.mutex)
    @test LK.get_memfile(ld, h) === m
    @test islocked(m.mutex)
    @test !fetch(Threads.@spawn trylock(m.mutex))           # another thread waits
    LK.release_memfile(m)
    @test !islocked(m.mutex)
end

@testset "memfile.c: every predicate releases the memory file ($LK_TERM_IMPL)" begin
    ld, h, m = _a3_memfile()
    # with variables for the other arguments: an answer, or an error raised between LOCK and UNLOCK
    for (f, arity, answer) in (
        (LK.pl_size_memory_file_2_va, 2, LK.FTRUE),
        (LK.pl_size_memory_file_3_va, 3, LK.FFALSE),
        (LK.pl_open_memory_file_3_va, 3, LK.FFALSE),
        (LK.pl_open_memory_file_4_va, 4, LK.FFALSE),
        (LK.pl_memory_file_to_atom_2_va, 2, LK.FTRUE),
        (LK.pl_memory_file_to_codes_2_va, 2, LK.FTRUE),
        (LK.pl_memory_file_to_string_2_va, 2, LK.FTRUE),
        (LK.pl_memory_file_to_string_3_va, 3, LK.FFALSE),
        (LK.pl_utf8_position_memory_file_3_va, 3, LK.FTRUE),
        (LK.pl_insert_memory_file_3_va, 3, LK.FFALSE),
        (LK.pl_delete_memory_file_3_va, 3, LK.FFALSE),
        (LK.pl_memory_file_substring_5_va, 5, LK.FFALSE),
        (LK.pl_memory_file_line_position_4_va, 4, LK.FFALSE),
    )
        _a3_clear(ld, h)
        @test f(ld, h, arity, _a3_ctx()) == answer
        @test !islocked(m.mutex)
    end

    # open, and open again: "already open"
    _a3_clear(ld, h)
    @test LK.PL_unify_atom_chars(ld, h + 1, codeunits("write"))
    @test LK.pl_open_memory_file_3_va(ld, h, 3, _a3_ctx()) == LK.FTRUE
    @test !islocked(m.mutex) && m.stream !== nothing
    @test LK.pl_open_memory_file_3_va(ld, h, 3, _a3_ctx()) == LK.FFALSE
    @test !islocked(m.mutex)

    # free, then every use is a permission error: UNLOCK in get_memfile
    _a3_clear(ld, h)
    @test LK.pl_free_memory_file_1_va(ld, h, 1, _a3_ctx()) == LK.FTRUE
    @test !islocked(m.mutex) && m.symbol == 0 && m.stream === nothing
    @test LK.get_memfile(ld, h) === nothing
    @test !islocked(m.mutex)
end

@testset "memfile.c: a throw between LOCK and UNLOCK unlocks ($LK_TERM_IMPL)" begin
    ld, h, m = _a3_memfile()
    # the state free_on_close leaves: sizes without data, DIVERGES (7) of packages/clib/memfile.jl
    m.end_ = m.gap_start = 3
    m.char_count = LK.MEMFILE_NOSIZE
    @test_throws LK.NotPortedError{_A3} LK.pl_size_memory_file_2_va(ld, h, 2, _a3_ctx())
    @test !islocked(m.mutex)
end

const _A3_PROGRAM = """
:- use_module(library(memfile)).
a3(empty_be, R) :- atom_to_memory_file('', M), a3_text(M, unicode_be, R).
a3(empty_utf8, R) :- atom_to_memory_file('', M), a3_text(M, utf8, R).
a3(new_be, R) :- new_memory_file(M), a3_text(M, unicode_be, R).
a3_text(M, Enc, R) :-
    catch(( memory_file_to_atom(M, A, Enc), R = text(A) ), error(E, _), R = E).
"""

# the answers of swipl 10.1.20: domain_error(encoding,unicode_be), text(''), text('')
@testset "memfile.c mf_to_text: the empty atom has data, a new file has none ($LK_TERM_IMPL)" begin
    gd = LK.PL_global_data{_A3}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_A3}(gd)
    path = joinpath(mktempdir(), "a3.pl")
    write(path, _A3_PROGRAM)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    for (row, want) in (
        (:empty_be, ["domain_error", "encoding", "unicode_be"]),
        (:empty_utf8, ["text", ""]),
        (:new_be, ["text", ""]),
    )
        goal = LK.mk_expr(
            _A3, _A3[lk_sym(_A3, :a3), lk_sym(_A3, row), lk_var(_A3, UInt64(1))]
        )
        q = LK.mk_expr(_A3, _A3[lk_sym(_A3, Symbol(":")), lk_sym(_A3, :user), goal])
        answers = collect(LK.query_answers(ld, q))
        @test length(answers) == 1
        r = LK.child(LK.child(only(answers), 3), 3)
        @test [LK.sym_text(LK.child(r, i)) for i in eachindex(want)] == want
    end
end
