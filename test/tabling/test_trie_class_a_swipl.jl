# ORIGINAL: SURGE-S14's gate — the class-A rows of pl-trie.c (acquire_key, release_key, register_chunk_keys, link_chunk, unlink_chunk,
# register_trie_clause_atom, move_buffer, trie_insert_insert, trie_lookup_gen, trie_lookup_delete) are NOT functions of src/pl-trie.jl, each
# for a stated reason (evidence/SURGE-S14/handoff.md); this file checks what is observable of those reasons, against swipl 10.1.20.
# test/tabling/test_trie_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's interface and the
# shared rules helpers, whose engine `_RDB` is generic over the term type).
#
# ROWS
#   * trie_insert_insert/3, trie_lookup_gen/3, trie_lookup_delete/3 sit in pl-trie.c :5213-5216 inside `#if O_NESTED_TRIES`, a macro defined
#     nowhere at the pin: swipl 10.1.20 has no such predicates (`predicate_property(system:H, defined)` fails; calling one raises
#     `existence_error(procedure, Name/3)`), and neither has the kernel. The answers are swipl's, asked live when `swipl` is on PATH.
#   * acquire_key/release_key (the reference count of an atom key), register_chunk_keys, link_chunk, unlink_chunk and
#     register_trie_clause_atom exist for atom-GC, which the kernel has not (atoms live for ever): the observable is that a trie
#     keyed by atoms inserts, deletes, enumerates and is destroyed with the same answers as swipl's (rows s14_keys, s14_count).
#   * move_buffer moves the buffers of a trie_gen state from the C stack to the heap when the enumeration is left with an answer
#     pending; the kernel's state is a record of a pool (no static buffer), so the observable is that two enumerations of one trie,
#     one inside the other, keep their states apart (row s14_count: 3 x 3 answers).
# Expected values: swipl's; the program below is the same text swipl runs. Hand-written: only the two PL_predicates_from_trie
# checks (a table of the kernel, which swipl does not have).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

const _S14_PL = """
s14_u1(N, A) :- catch(trie_insert_insert(_, a, b), error(existence_error(procedure, N/A), _), true).
s14_u2(N, A) :- catch(trie_lookup_gen(_, a, b), error(existence_error(procedure, N/A), _), true).
s14_u3(N, A) :- catch(trie_lookup_delete(_, a, b), error(existence_error(procedure, N/A), _), true).
s14_fill(T) :- trie_new(T), trie_insert(T, f(a), 1), trie_insert(T, f(b), 2), trie_insert(T, f(c), 3).
s14_keys(L) :- s14_fill(T), trie_delete(T, f(b), _), findall(K, trie_gen(T, f(K), _), L0), msort(L0, L), trie_destroy(T).
s14_count(N) :- s14_fill(T), findall(p(K1, K2), (trie_gen(T, f(K1), _), trie_gen(T, f(K2), _)), L), length(L, N), trie_destroy(T).
"""
const _S14_ROWS = [
    ("s14_u1", 2, "s14_u1(trie_insert_insert,3)"),
    ("s14_u2", 2, "s14_u2(trie_lookup_gen,3)"),
    ("s14_u3", 2, "s14_u3(trie_lookup_delete,3)"),
    ("s14_keys", 1, "s14_keys([a,c])"),
    ("s14_count", 1, "s14_count(9)"),
]

"A kernel with `_S14_PL` consulted, and the answers of every row: `row name => its canonical answers`."
function _s14_kernel()
    path = joinpath(mktempdir(), "s14.pl")
    write(path, _S14_PL)
    db = _RDB()
    st, _ = LK.load_file!(db.gd, db.ld, path)
    answers = Dict{String, Vector{String}}()
    for (name, n, _) in _S14_ROWS
        goal = _rf(name, (_rv(i) for i in 1:n)...)
        answers[name] = [a for (a, _) in _rcall(db, goal)]
    end
    return st, db, answers
end

"swipl's own answers for the rows: its `write_canonical` line of the first answer of each row."
function _s14_swipl(swipl::String)::Dict{String, String}
    dir = mktempdir()
    path = joinpath(dir, "s14.pl")
    write(path, _S14_PL)
    driver = join(
        [
            begin
                vs = join(["R$(j)_$i" for i in 1:n], ",")
                "( $name($vs) -> write_canonical($name($vs)), nl ; write(failed), nl )"
            end for (j, (name, n, _)) in enumerate(_S14_ROWS)
        ], ",")
    out = read(pipeline(`$swipl -q -f $path -g $driver -t halt`; stdin=devnull), String)
    lines = split(strip(out), '\n')
    return Dict(zip([name for (name, _, _) in _S14_ROWS], String.(lines)))
end

@testset "SURGE-S14 pl-trie.c class A: kernel answers" begin
    st, db, answers = _s14_kernel()
    @test st === :ok
    for (name, _, expected) in _S14_ROWS
        @test answers[name] == [expected]
    end
end

@testset "SURGE-S14: the nested-trie predicates are defined nowhere" begin
    db = _RDB()
    sys, usr = LK.MODULE_system(db.gd), LK.MODULE_user(db.gd)
    for name in ("trie_insert_insert", "trie_lookup_gen", "trie_lookup_delete")
        key = sym_key(lk_sym(_R, Symbol(name)))
        @test LK.isCurrentProcedure(key, 3, sys) === nothing
        @test LK.isCurrentProcedure(key, 3, usr) === nothing
        @test !any(e -> e.predicate_name == name, LK.PL_predicates_from_trie)
    end
    # the guard can pass: the entries that ARE registered are found where the three above are not
    for (name, arity) in (("trie_new", 1), ("trie_gen", 3), ("trie_insert", 3))
        key = sym_key(lk_sym(_R, Symbol(name)))
        @test LK.isCurrentProcedure(key, arity, sys) !== nothing
        @test any(
            e -> e.predicate_name == name && e.arity == arity, LK.PL_predicates_from_trie
        )
    end
end

@testset "SURGE-S14: the rows against swipl, live" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "SURGE-S14 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the expected values are the probed ones). It runs in CI."
    else
        live = _s14_swipl(swipl)
        _, _, answers = _s14_kernel()
        for (name, _, expected) in _S14_ROWS
            @test live[name] == expected
            @test answers[name] == [live[name]]
        end
    end
end
