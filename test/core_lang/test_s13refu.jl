# ORIGINAL: S13REFU: the engine arms of `reset_answer_table` (pl-tabling.c:2640-2675 at 18168e629eab) on the ways a program has into the
# release chain of a variant table node: `'$tbl_variant_table'/1` with `trie_delete/3` and `trie_destroy/1`, and the clear of the shared
# variant table.
#   * Oracle: the rows of `_S13_ROWS` are the pin's swipl (10.1.20); the kernel proves `rN(R), R == Answer`, and so does a live swipl.
#   * No oracle: what the destroy of the variant table leaves behind is not read; the last testset reads the kernel's own state.
#   * UNVERIFIED (nothing was compiled or run when these rows were written): every kernel answer; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the rows go through the FLI; s13r04 compares two atom terms of its own literal table
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S13_PROGRAM = raw"""
:- dynamic([d/1, sd/1], [incremental(true)]).
d(1).
sd(1).
:- table p/1 as incremental.
p(X) :- d(X).
:- table s/1 as (shared, incremental).
s(X) :- sd(X).
del(N) :- '$tbl_variant_table'(V), trie_gen(V, M:H, T), functor(H, N, _), !, trie_delete(V, M:H, T).
% a complete incremental table has an IDG node: its variant is deleted, the table is made again and follows the database
r1([L1,L2,L3]) :- findall(X, p(X), L1), del(p), findall(X, p(X), L2), assertz(d(3)), findall(X, p(X), L3).
% the same for a shared table: its IDG node stays on the trie over `idg_reset`
r2([L1,L2,L3]) :- findall(X, s(X), L1), del(s), findall(X, s(X), L2), assertz(sd(3)), findall(X, s(X), L3).
% the whole variant table is destroyed
r3(done) :- findall(X, p(X), _), '$tbl_variant_table'(V), !, trie_destroy(V).
fs :- s(_), !.
% s13triet01: `trie_lookup_delete/3` on a variant table node (swipl at the pin has no such predicate: hand-built node, see the testset)
lfill :- findall(X, p(X), L), L == [1].
lafter :- findall(X, p(X), L1), L1 == [1], assertz(d(3)), findall(X, p(X), L2), L2 == [1,3].
"""

const _S13_ROWS = [("r1", "[[1],[1],[1,3]]"), ("r2", "[[1],[1],[1,3]]"), ("r3", "done")]

"The program with a clause `cN :- rN(R), R == Answer` per row, in a fresh directory; the file."
function _s13_file()::String
    f = joinpath(realpath(mktempdir()), "s13refu.pl")
    write(
        f,
        _S13_PROGRAM * join(["c$(r[2:end]) :- $r(R), R == $a.\n" for (r, a) in _S13_ROWS])
    )

    return f
end

function _s13_load()
    gd = LK.PL_global_data{_S13}()
    ld = LK.PL_local_data{_S13}(gd)
    st, _ = LK.load_file!(gd, ld, _s13_file())
    @test st === :ok

    return gd, ld
end

"`name`/0 called once: \"true\", \"false\" or \"exception\"; a refusal by name is the `NotPortedError`."
function _s13_ask(gd, ld, name::String)::Union{String, LK.NotPortedError}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_S13, Symbol(name))), 0, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc,
        LK.PL_new_term_ref(ld)                      # not read: no argument
    )
    rc = try
        LK.PL_next_solution(gd, ld, qid)
    catch e
        e isa LK.NotPortedError || rethrow()
        return e                                    # the caller drops this kernel: the query stays open
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)

    return if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        "true"
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "false"
    end
end

@testset "s13r01: swipl answers the rows as pinned (live)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "S13REFU DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the kernel is compared with the pinned answers)."
        # without swipl the pins are all there is: one for each row predicate of the program, in its order
        @test first.(_S13_ROWS) ==
            [m[1] for m in eachmatch(r"^(r\d+)\("m, _S13_PROGRAM)]
    else
        for (r, _) in _S13_ROWS
            g = "consult('$(_s13_file())'),(c$(r[2:end])->write(yes);write(no)),halt"
            cmd = `$swipl -q -f none -F none -g $g`
            @test (r, read(pipeline(cmd; stdin=devnull, stderr=devnull), String)) ==
                (r, "yes")
        end
    end
end

@testset "s13r02: the kernel answers the rows as swipl, a fresh kernel for each" begin
    for (r, _) in _S13_ROWS
        gd, ld = _s13_load()
        @test (r, _s13_ask(gd, ld, "c$(r[2:end])")) == (r, "true")
    end
end

@testset "s13r03: clear_shared_variant_table passes a shared incremental table's IDG node (pl-tabling.c:2659-2661)" begin
    gd, ld = _s13_load()
    @test _s13_ask(gd, ld, "fs") == "true"
    @test gd.tabling_variant_table != 0
    LK.clear_shared_variant_table(ld)
    @test gd.tabling_variant_table == 0
end

# No oracle (nothing swipl answers): from the C text, a `CA1_DATA` operand is written as the XR word it holds and read back into the
# same word, whatever the instruction (pl-qlf.c:3001-3011, :1583-1609), and a `CA1_JUMP` as a label (V_LABEL at its target).
@testset "s13r04: a clause with t_try_atom, t_pop and t_atom comes back from a state file word for word" begin
    gd, ld = _s13_load()
    user = LK.MODULE_user(gd)
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_S13, :fs)), 0, user)
    cl = proc.definition.impl_clauses.first_clause.clause
    foo, bar = lk_sym(_S13, :s13foo), lk_sym(_S13, :s13bar)
    empty!(cl.codes)
    empty!(cl.literals)
    push!(cl.literals, foo, bar)
    # [t_try_atom(L, s13foo), t_pop, L: t_atom(s13bar), i_exit]; the jump is the distance from the next instruction to L
    append!(
        cl.codes,
        [
            LK.T_TRY_ATOM, LK.code(1), LK.atom_operand(LK.code(1), LK._atom_word!(ld, foo)),
            LK.T_POP,
            LK.T_ATOM, LK.atom_operand(LK.code(2), LK._atom_word!(ld, bar)),
            LK.I_EXIT
        ]
    )

    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    st = LK.wic_state{_S13}()
    st.wicFd = w
    LK.initXR(st)
    wl = LK.vm_wlabel_state()
    LK.init_wlabels(wl)
    pc = 1
    while pc <= length(cl.codes)
        pc = LK._qlf_save_instruction!(ld, st, cl, wl, pc)
    end
    LK.exit_wlabels(wl)
    LK.Sclose(w)
    bytes = bufp[][1:sizep[]]

    rst = LK.wic_state{_S13}()
    rst.wicFd = LK.Sopen_string(copy(bytes), length(bytes), "r")
    rst.saved_version = 72
    rst.wicFile = "x.qlf"
    rst.load_state = LK.qlf_state{_S13}("", "", false, nothing, nothing)
    LK.pushXrIdTable(rst)
    b = LK.qlf_clause_code(user, false)
    # up to I_EXIT, as loadPredicate's loop: a string stream has no position (Stell64 is -1, pl-stream.c:2204)
    while !LK._qlf_instruction!(ld, rst, b, LK.qlfGetUInt32(rst.wicFd))
    end
    @test b.codes == cl.codes
    @test length(b.literals) == 2 && lk_eq(b.literals[1], foo) && lk_eq(b.literals[2], bar)
end

# trie_lookup_delete/3 (pl-trie.c :4425-4452, `#if O_NESTED_TRIES`: not compiled at the pin, so swipl cannot be asked) takes the node of
# `Value` below the node of `Index`. A variant key is one whole term and has no child, so the test moves the table of `user:p(_)` to a child
# `k` below that node: then `Index` is `user:p(_)` and `Value` is `k`. After the delete the table is made again and follows the database,
# as s13r01's r1 pins for `trie_delete/3`.
@testset "s13triet01: trie_lookup_delete/3 of a variant table node runs the engine arms" begin
    gd, ld = _s13_load()
    @test _s13_ask(gd, ld, "lfill") == "true"
    vt = LK.variant_table(ld, false)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 3)
    @test LK.unify_trie(gd, ld, a, vt)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}("user:p(_)"), a + 1)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}("k"), a + 2)
    rc, n = LK.trie_lookup(ld, vt, 0, -(a + 1 + 1), false, nothing)
    @test rc == 1
    v = vt.nodes[n].value
    @test v != 0
    atrie = LK.value_trie(gd, v)
    @test atrie.IDG !== nothing
    @test atrie.variant == n
    rc, m = LK.trie_lookup(ld, vt, n, -(a + 2 + 1), true, nothing)
    @test rc == 1
    bits = LK.TN_PRIMARY | LK.TN_SECONDARY
    vt.nodes[m].value = v
    vt.nodes[m].flags |= vt.nodes[n].flags & bits
    vt.nodes[n].value = 0
    vt.nodes[n].flags &= ~bits
    atrie.variant = m
    ctx = LK.foreign_context{_S13}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_trie_lookup_delete3_va(ld, a, 3, ctx) == LK.FTRUE
    @test ld.exception_term == 0
    @test atrie.IDG === nothing
    @test atrie.variant == 0
    @test LK.trie_lookup(ld, vt, 0, -(a + 1 + 1), false, nothing)[1] != 1
    LK.PL_close_foreign_frame(ld, fid)
    @test _s13_ask(gd, ld, "lafter") == "true"
end
