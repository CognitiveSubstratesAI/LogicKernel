# ORIGINAL: G1-GC's safe-point audit run against the kernel (piece G1-2); no swipl-devel counterpart. The answers of the rows are swipl's (the .out).
# allow-new-artifact: G1-2, the test of the safe-point table docs/g1gc_safe_points.md and of the hook (src/pl-gc.jl considerGC), after test/core_lang/test_trie_gen_swipl.{jl,pl,out}
# test/core_lang/test_g1gc_safe_points.jl — what the safe-point audit claims, checked on the code (docs/g1gc_safe_points.md, pin 18168e62):
#   * TABLE == CODE: the `SITE <name> <file> <upstream>` block of the table and the `ALLOW_GC ... # G1-GC safe point: <name>` lines of src/*.jl
#     with the VM's `@ENSURE_GLOBAL_SPACE(n, :<name>, ..)` calls (G1-C6) are the same set of names (each side read through ONE extractor, both non-empty), each name's line is in the file the table names, and
#     every row of the tables carries a verdict word;
#   * THE HOOK, by hand: `ensureGlobalSpace(ld, n, flags, site)` with `ld.gc_force` records `site` only when `flags` has ALLOW_GC, and a
#     BLOCKED collection (the collector declines) moves nothing (the global stack's words, its top, the trail, the value table are as they were);
#   * THE SITES, through a program: test_g1gc_safe_points.pl holds a row `gN(R)` per SAFE site; every row runs on a fresh kernel with
#     `ld.gc_force` off and on; the answers equal the .out (swipl's) either way, the heap with the flag on is never larger than with it off (the
#     collector runs at a foreign site, G1-6c: the answers are compared equal in the same row), with the flag off
#     nothing is recorded, with it on the row's site is recorded and nothing outside the table is (a site the table rules NEEDS-ROOT passes no ALLOW_GC).
# `ld.gc_force` is the model of upstream's FAKE_GC (pl-vmi.c:238-251). The collector is src/pl-gcdriver.jl (G1-6c): it runs at a foreign safe point (functor/3, =../2, '$length'/2:
# I_FCALLDET* saves the registers, so the query is inside the VM; `considerGC` passes G1-2b's `get_vmi_state`, which builds its state); the hook test
# by hand blocks the collector.
# The VM macro sites (since G1-C4 `@ENSURE_GLOBAL_SPACE` passes ALLOW_GC with the VMI's name as its site, pl-vmi.c:220-235
# `ensureStackSpace(g, t)` = `ensureStackSpace_ex(g, t, ALLOW_GC)`, pl-gc.h:95) are `SITE` lines since G1-C6: a row whose VMI crosses the end of
# the global stack's vector under `gc_force` records one, and it is inside the table. No row here REQUIRES one (which VMI reaches the end depends on
# the heap's size): their reach, and the signal and exception points (table C), are test_g1c_wiring_swipl.jl's.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_gcodes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function enc(t::_GP, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _gcodes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _gcodes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _gcodes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _G_ROOT = joinpath(@__DIR__, "..", "..")
const _G_PL = joinpath(@__DIR__, "test_g1gc_safe_points.pl")
const _G_OUT = joinpath(@__DIR__, "test_g1gc_safe_points.out")
const _G_DOC = joinpath(_G_ROOT, "docs", "g1gc_safe_points.md")

# the rows' names, in the order of the program
_g_names() =
    unique([String(m[1]) for m in eachmatch(r"^(g\d+)\(R\) :-"m, read(_G_PL, String))])

# THE SITES THE ROWS MUST RECORD (the table's names): one or more per row. A row that reaches a site only through another
# predicate lists that site too (g3 and g4 build their attvar with put_attr/3 first).
const _G_REQ = Dict{String, Vector{Symbol}}(
    "g1" => [:put_attr3],
    "g2" => [:put_attrs2],
    "g3" => [:put_attr3, :del_attr2],
    "g4" => [:put_attr3, :del_attrs1],
    "g5" => [:put_attr3, :attv_unify2],
    "g6" => [:dfreeze2],
    "g7" => [:dsuspend3],
    "g8" => [:functor3],
    "g9" => [:compound_name_arity3],
    "g10" => [:univ2],
    "g11" => [:compound_name_arguments3],
    "g12" => [:length2],
    "g13" => [:setval],
    "g14" => [:setval],
    "g15" => [:collect_findall_bag, :copyRecordToGlobal],
    "g16" => [:copyRecordToGlobal],
    "g17" => [:copy_term_refs],
    "g18" => [:get_dict_ex],
    "g19" => [:put_environment],
    "g20" => Symbol[],    # the wakeup of a frozen variable: the VM caller of bind_attvar_const passes flags 0 (table A pl-attvar.c:212)
    "g21" => [:copyRecordToGlobal],   # recorded/3 with a bound reference (pl-rec.jl, the first call site)
    "g22" => [:copyRecordToGlobal],   # instance/2 of a record reference
    "g23" => [:copyRecordToGlobal],  # PL_recorded through a trie value
    "g24" => [:functor3, :bind_attvar_const],              # G1-B: the attributed variable bound to a compound, p and c rooted
    "g25" => [:compound_name_arity3, :bind_attvar_const],
    "g26" => [:setarg],                                    # G1-B: apos re-derived after the call
    "g27" => [:put_dict3],                                 # G1-B2: the dict predicates' retry loops (the helper reports, the predicate collects and retries)
    "g28" => [:select_dict3],
    "g29" => [:del_dict4],
    "g30" => [:copy_keys_dict],
    "g31" => [:sort_list],                                  # msort/2: the sorted list's room
    "g32" => [:callBreakHook],                              # S13BRK7: prolog:break_hook/7 called at a break-point
    "g33" => [:functor4],                                   # S13DIVPRIMS4
    "g34" => [:filled_array4],
    "g35" => [:build_term],                                 # S13READ3: the parser's builders; its operands are term references
    "g36" => [:read_list_resume_elem],
    "g37" => [:build_dict],
    "g38" => [:build_attvar],
    "g39" => [:build_labeled_subterm],
    "g40" => [:put_fastheap],                               # S13DIVDICT1
    "g41" => [:get_dict5],
    "g42" => [:put_dict4],
    "g43" => [:INIT_SEQ_STRING],                            # S13DIVSTR8: the lists of a text
    "g44" => [:INIT_SEQ_STRING],
    "g45" => [:INIT_SEQ_STRING],
    "g46" => [:INIT_SEQ_STRING],
    "g47" => [:update_delay_list_any, :unify_dependency],   # S13TAB7: the delays of an undefined answer, the dependencies of a left recursion
    "g48" => [:tbl_set_delay_list],
    "g49" => [:tbl_set_delay_list, :answer_update_delay_list],
    "g50" => [:set_idg_current, :put_supervisor_goal],     # S13TAB8: an incremental table over a dynamic predicate
    "g51" => [:put_supervisor_goal],                        # S13TAB8: a call that is not flat to a complete table
    "g52" => [:new_position, :unify_position, :position_list],             # S13READ4: the reader's position terms
    "g53" => [:new_position, :read_dict_key],
    "g54" => [:btree_avl_put],                              # S13TGTA: the insertion of put_assoc/4
    "g55" => [:undo1],                                      # S13UPROWS2: the cell of the undo list
    "g56" => [:prolog_frame_attribute]                      # S13RULE1R: argument(N) of a frame
)

# sites of functions that only foreign code calls (no predicate of the kernel): the white-box set "S13DIVSTR8" reaches them
const _G_C_ONLY = Set([:PL_put_list_ncodes, :PL_put_list_nchars])

# ── the table and the code, each through ONE extractor ──────────────────────────────────────────
# the table's `SITE <name> <file> <upstream>` lines: (name, file)
function doc_sites(text::String)::Vector{Tuple{String, String}}
    return [
        (String(m[1]), String(m[2])) for
        m in eachmatch(r"^SITE (\w+) (\S+) (\S+)\s*$"m, text)
    ]
end

# the VM's sites (G1-C6): a code line of `src` (not a comment) calling `@ENSURE_GLOBAL_SPACE(n, :<name>, ..)`, the macro that passes ALLOW_GC
# with its second argument as the site (src/pl-wam.jl, pl-vmi.c:220-235): (name, file)
function src_vm_sites(src::String)::Vector{Tuple{String, String}}
    out = Tuple{String, String}[]
    for f in sort(readdir(src))
        endswith(f, ".jl") || continue
        # over the whole file text: the Blue formatter wraps a long call so that the site name is on the next line (pl-wam.jl: T_FUNCTOR,
        # H_RFUNCTOR, H_RLIST); `^[^#\n]*` keeps a comment line out
        text = read(joinpath(src, f), String)
        for m in eachmatch(r"^[^#\n]*@ENSURE_GLOBAL_SPACE\(\s*[^,]+,\s*:(\w+)"m, text)
            push!(out, (String(m[1]), "src/" * f))
        end
    end
    return out
end

# the code's sites: a line of `src` passing ALLOW_GC as an argument and marked `# G1-GC safe point: <name>`, and the VM's: (name, file)
function src_sites(src::String)::Vector{Tuple{String, String}}
    out = Tuple{String, String}[]
    for f in vcat(sort(readdir(src)), "os/" .* sort(readdir(joinpath(src, "os"))))
        endswith(f, ".jl") || continue
        for line in eachline(joinpath(src, f))
            m = match(r",\s*ALLOW_GC\b.*#\s*G1-GC safe point:\s*(\w+)", line)
            m === nothing || push!(out, (String(m[1]), "src/" * f))
        end
    end
    return vcat(out, src_vm_sites(src))
end

const _G_VERDICT = r"\b(SAFE-REGISTERS|SAFE|NEEDS-ROOT|NEEDS-REFACTOR|NOT-A-SAFE-POINT|NO-COUNTERPART|MACRO|OPEN)\b"

@testset "G1-GC: the SITE table == the ALLOW_GC lines of src, every row has a verdict" begin
    text = read(_G_DOC, String)
    ds = doc_sites(text)
    ss = src_sites(joinpath(_G_ROOT, "src"))
    @test !isempty(ds) && !isempty(ss)
    @test length(ds) == length(unique(first.(ds)))                    # a name once in the table
    @test Set(first.(ds)) == Set(first.(ss))                          # the same names
    for (name, file) in ds
        @test (name, file) in ss                                      # and the file the table names holds the line
    end
    @test length(ds) >= 18
    vs = src_vm_sites(joinpath(_G_ROOT, "src"))
    @test length(unique(first.(vs))) == 25                            # the names of the macro calls in pl-wam.jl, each a SITE line
    @test all(v -> v in ds, unique(vs))
    # the rows: Table A has the 131 upstream sites; B and C have rows of their own; each row has one verdict word
    a = split(text, "## Table A")[2]
    arows = filter(l -> startswith(l, "| pl-"), split(first(split(a, "## Table B")), '\n'))
    @test length(arows) == 131
    @test all(l -> occursin(_G_VERDICT, l), arows)
    rows = filter(
        l -> startswith(l, "| ") && !occursin("| verdict |", l) && !startswith(l, "|---"),
        split(text, '\n')
    )
    @test length(rows) >= 140                                         # 129 + the rows of B and C
    @test all(l -> occursin(_G_VERDICT, l), rows)
    # an OPEN row names the callers nobody has read yet: a new one, or one that is settled, changes this number
    @test count(l -> occursin("| **OPEN** |", l), rows) == 0
    # every site of the code carries a SAFE verdict in the table, or an OPEN one (its name is in an `ALLOW_GC passed` action)
    for (name, _) in ds
        @test any(
            l -> occursin("`$name`", l) && occursin(r"SAFE|\| \*\*OPEN\*\* \|", l), rows
        )
    end
end

# ── the hook, by hand ───────────────────────────────────────────────────────────────────────────
# the heap as the hook must leave it: the global stack's words and top, the trail's and the value table's lengths
_heap(ld::LK.PL_local_data) =
    (ld.gTop, copy(ld.gstack[1:ld.gTop]), length(ld.trail), length(ld.vtable))

@testset "G1-GC: ensureGlobalSpace(.., flags, site) records the site only with ALLOW_GC under gc_force, and moves nothing" begin
    gd = LK.PL_global_data{_GP}()
    ld = LK.PL_local_data{_GP}(gd)
    LK.allocGlobalCells!(ld, 5)
    before = _heap(ld)
    @test before[1] >= 5 && !isempty(before[2])                       # something on the heap to move
    ld.gc.status.blocked = 1          # G1-6c: the collector is real now and would compact this heap; blocked it declines, as the placeholder did
    @test !ld.gc_force && isempty(ld.gc_safe_hits)

    # not forced: the hook may run (the area is full) but nothing is recorded (it records only under the flag)
    @test LK.ensureGlobalSpace(ld, 4, LK.ALLOW_GC, :probe_site)
    @test LK.ensureGlobalSpace(ld, length(ld.gstack) + 10, LK.ALLOW_GC, :probe_full)
    @test isempty(ld.gc_safe_hits)

    ld.gc_force = true
    @test LK.ensureGlobalSpace(ld, 4, LK.ALLOW_GC, :probe_site)
    @test ld.gc_safe_hits == [:probe_site]                            # forced, ALLOW_GC: recorded
    @test LK.ensureGlobalSpace(ld, 4)                                  # flags 0 (the default): the hook is not reached
    @test LK.ensureGlobalSpace(ld, 4, LK.ALLOW_SHIFT, :probe_shift)    # ALLOW_SHIFT alone: not reached either
    @test ld.gc_safe_hits == [:probe_site]
    @test LK.ensureGlobalSpace(ld, 4, LK.ALLOW_GC | LK.ALLOW_SHIFT, :probe_both)
    @test ld.gc_safe_hits == [:probe_site, :probe_both]               # ALLOW_GC among other bits: reached

    # considerGC directly: the blocked collector declines, the hook says so
    @test !LK.considerGC(ld, LK.ALLOW_GC, LK.GC_USER, :probe_direct)
    @test ld.gc_safe_hits == [:probe_site, :probe_both, :probe_direct]
    @test !LK.considerGC(ld, 0, LK.GC_USER, :probe_none)
    @test length(ld.gc_safe_hits) == 3
    @test LK.garbageCollect(ld, Int(LK.GC_USER)) == LK.BOOLEX_FALSE     # blocked: BOOLEX_FALSE
    @test !LK.considerGarbageCollect(ld)

    @test _heap(ld) == before                                          # nothing moved, nothing freed
    ld.gc_force = false
    @test LK.ensureGlobalSpace(ld, 4, LK.ALLOW_GC, :probe_off)
    @test length(ld.gc_safe_hits) == 3                                 # the flag off again: nothing more
end

# ── the sites, through a program ────────────────────────────────────────────────────────────────
# a fresh kernel with `path` consulted: `(gd, ld, "ok" or "exc <ball>")`
function _tp_load(::Type{T}, path::String) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    return gd, ld, (st === :ok ? "ok" : "exc " * enc(ball::T))
end

# the driver's line for the row `name`/1 (every answer, at most 100): the name, then each solution
function _tp_row(
    gd::LK.PL_global_data{T}, ld::LK.PL_local_data{T}, name::String
)::String where {T}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, Symbol(name))), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$name undefined"
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 100
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(
                sols,
                try
                    enc(
                        mk_expr(T, T[lk_sym(T, Symbol(name)), lk_answers(ld, (a:a)...)...])
                    )
                catch e
                    "export-error " * first(sprint(showerror, e), 80)
                end
            )
            rc == LK.PL_S_LAST && break
        elseif rc == LK.PL_S_EXCEPTION
            push!(sols, "exception")
            break
        else
            break
        end
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return "$name" * join(" " .* sols)
end

# every row on a fresh kernel (`force` = ld.gc_force, set after the program is loaded): the lines (`ok`, then each row), each row's recorded
# sites, the heap's size after each row (the global stack's top, the trail's and the value table's lengths), the number of collections that ran
# and how many of them were minor. `gen`: collect by generations, with upstream's check of the barrier on (the topic MSG_GC_GEN_VERIFY: a
# missing old-to-young pointer is a system error)
function run_rows(path::String, names::Vector{String}; force::Bool, gen::Bool=false)
    gd, ld, st = _tp_load(_GP, path)
    if gen
        LK.setPrologFlagMask!(ld, LK.PLFLAG_GC_GENERATIONAL)
        push!(gd.debug_topics, LK.MSG_GC_GEN_VERIFY)
    end
    ld.gc_force = force
    lines = String[st]
    hits = Vector{Vector{Symbol}}()
    heap = Vector{Tuple{Int, Int, Int}}()
    ncoll = Int(ld.gc.stats.totals.collections)
    nminor = Int(ld.gc.stats.totals.minor_collections)
    for name in names
        empty!(ld.gc_safe_hits)
        push!(lines, _tp_row(gd, ld, name))
        push!(hits, copy(ld.gc_safe_hits))
        push!(heap, (ld.gTop, length(ld.trail), length(ld.vtable)))
    end
    return lines, hits, heap, Int(ld.gc.stats.totals.collections) - ncoll,
    Int(ld.gc.stats.totals.minor_collections) - nminor
end

# the driver swipl runs to print its lines (the .out is its output; the text of test_trie_gen_swipl.jl's DRIVER)
const DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
enc(T, S, S) :- rational(T, N, D), !, format("q~wr~w", [N, D]).
enc(T, S, S) :- float(T), !, format("f~w", [T]).
enc(T, S0, S) :- compound_name_arity(T, N, A),
    ( N == [] -> write('c[]') ; atom_codes(N, Cs), format("c~w", [Cs]) ),
    format("/~w(", [A]), encargs(1, A, T, S0, S), write(')').
encargs(I, A, _, S, S) :- I > A, !.
encargs(I, A, T, S0, S) :- arg(I, T, X), enc(X, S0, S1), ( I < A -> write(',') ; true ),
    I1 is I+1, encargs(I1, A, T, S1, S).
vidx([X|_], V, I, I) :- X == V, !.
vidx([_|Xs], V, I0, I) :- I1 is I0+1, vidx(Xs, V, I1, I).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(100, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(
            pipeline(addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull),
            String
        )
    end
    return String.(split(chomp(out), '\n'))
end

@testset "G1-GC: every SAFE site is reached by its row; the hook records it and changes nothing (flag off == flag on == swipl)" begin
    names = _g_names()
    expected = String.(readlines(_G_OUT))
    table = Set(Symbol(first(s)) for s in doc_sites(read(_G_DOC, String)))
    @test length(names) == 56 && Set(keys(_G_REQ)) == Set(names)
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    @test !any(l -> occursin(r"export-error|undefined| exception$", l), expected)
    # every foreign site of the table is required by some row (both sides non-empty): a site no row reaches proves nothing. The VM's sites
    # (G1-C6) are in `table` for the check below; no row requires one (see the header): test_g1c_wiring_swipl.jl reaches them.
    vmtable = Set(Symbol(first(s)) for s in src_vm_sites(joinpath(_G_ROOT, "src")))
    required = Set(Symbol.(vcat(values(_G_REQ)...)))
    @test !isempty(required) && !isempty(table) && !isempty(vmtable)
    @test isempty(intersect(required, vmtable))
    @test isempty(intersect(required, _G_C_ONLY))
    @test union(required, _G_C_ONLY) == setdiff(table, vmtable)

    off_lines, off_hits, off_heap, _ = run_rows(_G_PL, names; force=false)
    on_lines, on_hits, on_heap, on_coll = run_rows(_G_PL, names; force=true)
    @test length(off_lines) == length(expected) == length(on_lines)
    for i in eachindex(expected)
        @test (i, off_lines[i]) == (i, expected[i])                   # the flag off: swipl's answers
        @test (i, on_lines[i]) == (i, expected[i])                    # the flag on: the same answers
    end
    for (i, name) in enumerate(names)
        @test isempty(off_hits[i])                                    # the flag off: nothing recorded
        for site in _G_REQ[name]
            @test (name, site, site in on_hits[i]) == (name, site, true)   # the flag on: the row's site recorded
        end
        @test all(s -> s in table, on_hits[i])                        # nothing outside the table (NEEDS-ROOT sites pass no ALLOW_GC)
        # G1-6c: the collector RUNS at a foreign safe point, so the heap may be SMALLER with the flag on (never larger). The answers are compared equal in
        # THIS row, through the same reader for both runs and swipl's (`expected`, the .out): equal answers and a heap that did not grow is the claim; a
        # different answer would be a collector bug, not a tolerance (audit D-0644 item 2).
        @test (
            i, on_lines[i + 1] == off_lines[i + 1] == expected[i + 1],
            !isempty(on_lines[i + 1]),
            on_heap[i][1] <= off_heap[i][1], on_heap[i][2] <= off_heap[i][2],
            on_heap[i][3] <= off_heap[i][3]
        ) == (i, true, true, true, true, true)
    end
    @info "G1-GC safe-points row" on_coll hits_on=length(union(on_hits...))    # diagnostic only (D-0644: the assertions stay strict)
    @test on_coll > 0                                                 # the collector ran at the foreign sites, so the `<=` above is not vacuous
    @test !isempty(union(on_hits...))

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "G1-GC DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test swipl_lines(_G_PL, names) == expected
    end
end

# S13BIGT2: the rows a third time, a minor collection at the safe points that allow one (25ebf765d), the barrier checked at each.
@testset "G1-GC: the rows under the generational collector with its check on answer as swipl" begin
    names = _g_names()
    expected = String.(readlines(_G_OUT))
    lines, _, _, ncoll, nminor = run_rows(_G_PL, names; force=true, gen=true)
    @test length(lines) == length(expected) == length(names) + 1
    for i in eachindex(expected)
        @test (i, lines[i]) == (i, expected[i])
    end
    @test ncoll >= nminor > 0                                   # minor collections ran: the check was not idle
end

# The kill rows: single rows, each fails on its own when the one thing it names breaks.
@testset "G1-GC kill rows: the answers of single rows and their sites" begin
    names = _g_names()
    lines, hits, _, _ = run_rows(_G_PL, names; force=true)
    kl = Dict(zip(["ok"; names], lines))
    kh = Dict(zip(names, hits))
    @test kl["ok"] == "ok"
    @test kl["g1"] == "g1 c[103,49]/1(i1)"                             # the attribute is kept
    @test kl["g3"] == "g3 c[103,51]/1(a[112,108,97,105,110])"          # del_attr/2 makes the variable plain
    @test kl["g8"] == "g8 c[103,56]/1(c[102,111,111]/3(V0,V1,V2))"     # functor/3: three fresh arguments
    @test kl["g12"] ==
        "g12 c[103,49,50]/1(c[91,124,93]/2(V0,c[91,124,93]/2(V1,c[91,124,93]/2(V2,nil))))"   # '$length'/2: three cells
    @test kl["g20"] == "g20 c[103,50,48]/1(i1)"                        # the wakeup of a frozen variable still binds
    @test :put_attr3 in kh["g1"] && :put_attr3 in kh["g3"]
    @test :functor3 in kh["g8"] && !(:univ2 in kh["g8"])               # a row records ITS site, not another's
    @test :univ2 in kh["g10"] && !(:functor3 in kh["g10"])
    @test :setval in kh["g13"] && :setval in kh["g14"]
    @test :copyRecordToGlobal in kh["g16"] && :copyRecordToGlobal in kh["g15"]
    @test all(n -> :copyRecordToGlobal in kh[n], ["g21", "g22", "g23"])   # each caller of copyRecordToGlobal has its own row
    @test kl["g21"] ==
        "g21 c[103,50,49]/1(c[45]/2(a[103,49,103,99,95,107,50],c[102,111,111]/1(a[97])))"   # the key is unified from the reference
    @test !(:bind_attvar_const in kh["g20"])                           # the VM caller passes flags 0: no ALLOW_GC at bind_attvar_const
    @test kl["g24"] == "g24 c[103,50,52]/1(c[102,111,111]/2(V0,V1))"   # G1-B: functor/3 binds a frozen variable to foo(_,_)
    @test :bind_attvar_const in kh["g24"] && :bind_attvar_const in kh["g25"]
    @test !(:bind_attvar_const in kh["g8"])                            # a plain variable: no attvar bind, no site
    @test kl["g26"] == "g26 c[103,50,54]/1(c[102]/2(a[97],a[121]))"    # G1-B: setarg undone by fail, then kept
    @test kh["g26"] == [:setarg, :setarg]                              # one hit per backtrackable assignment to a bound argument
    # G1-B2: the retry loops: the answers, and ONE safe point per call (the first pass reports, the retry does not)
    @test kl["g27"] ==
        "g27 c[103,50,55]/1(c[45]/2(a[116],c[91,124,93]/2(c[45]/2(a[97],i1),c[91,124,93]/2(c[45]/2(a[98],i2),nil))))"   # put_dict/3: t{a:1,b:2}
    @test kl["g28"] ==
        "g28 c[103,50,56]/1(c[45]/2(c[45]/2(i1,a[35]),c[91,124,93]/2(c[45]/2(a[98],i2),nil)))"   # select_dict/3: A=1, the rest holds b
    @test kl["g29"] ==
        "g29 c[103,50,57]/1(c[45]/2(c[45]/2(i1,a[116]),c[91,124,93]/2(c[45]/2(a[98],i2),nil)))"   # del_dict/4: V=1, tag t, b left
    @test kl["g30"] ==
        "g30 c[103,51,48]/1(c[45]/2(V0,c[91,124,93]/2(c[45]/2(a[97],V1),c[91,124,93]/2(c[45]/2(a[98],V2),nil))))"   # dict_same_keys/2: fresh values
    @test count(==(:put_dict3), kh["g27"]) == 1 && count(==(:select_dict3), kh["g28"]) == 1
    @test count(==(:del_dict4), kh["g29"]) == 1 &&
        count(==(:copy_keys_dict), kh["g30"]) == 1
    @test !(:put_dict3 in kh["g28"]) && !(:select_dict3 in kh["g27"])  # a row records ITS site, not another's
end

# ── G1-B: the PushPtr/PushVal twins keep a position and a word across a REAL collection ───────────────────
@testset "G1-B: PushPtr!/PushVal! root a position and a word over garbageCollect; the unrooted garbage is freed" begin
    gd = LK.PL_global_data{_GP}()
    ld = LK.PL_local_data{_GP}(gd)
    LK.allocGlobalCells!(ld, 4)                                       # garbage below: nothing refers to these cells
    p = LK.allocGlobalCells!(ld, 1)
    ld.gstack[p] = LK.consInt(7)                                      # a live cell, kept by position
    a = LK._alloc_compound!(ld, ld.functor_dot2, 2)                   # a live compound, kept by word
    c = LK.consPtr(a, LK.TAG_COMPOUND | LK.STG_GLOBAL)
    top = ld.gTop
    LK.PushPtr!(ld, p)
    LK.PushVal!(ld, c)
    @test ld.tmp_top == 2
    @test LK.garbageCollect(ld, Int(LK.GC_USER)) == LK.BOOLEX_TRUE
    @test ld.gTop < top                                               # the garbage went: the collector compacted
    c2 = LK.PopVal!(ld)
    p2 = LK.PopPtr!(ld)
    @test ld.tmp_top == 0
    @test p2 < p && ld.gstack[p2] == LK.consInt(7)                    # the position moved down and still names the cell
    @test LK.valPtr(c2) < a && ld.gstack[LK.valPtr(c2)] == ld.functor_dot2   # the word names the compound at its new place
    # a constant word comes back unchanged
    LK.PushVal!(ld, LK.consInt(5))
    @test LK.PopVal!(ld) == LK.consInt(5)
    @test ld.tmp_top == 0
    # a value-table word, pushed inside a foreign frame (the handles are older): the entry below it is dead, so its number changes
    fid = LK.PL_open_foreign_frame(ld)
    LK._vword!(ld, LK.mk_gnd(_GP, 1.5))                               # nothing refers to this one
    v = LK._vword!(ld, LK.mk_gnd(_GP, 2.5))
    n = length(ld.vtable)
    LK.PushVal!(ld, v)
    @test LK.garbageCollect(ld, Int(LK.GC_USER)) == LK.BOOLEX_TRUE
    @test length(ld.vtable) < n                                       # the dead entry left the table
    v2 = LK.PopVal!(ld)
    @test LK._is_vword(v2) && LK.valPtr(v2) < LK.valPtr(v)
    @test LK.gnd_equal(LK._indirect_value(ld, v2), LK.mk_gnd(_GP, 2.5))
    @test ld.tmp_top == 0
    LK.PL_close_foreign_frame(ld, fid)
end

# ── the lists of a C string: a collection before the cells are laid out, the terms held in references kept ──
# LK-ONLY: `PL_put_list_ncodes` and `PL_put_list_nchars` are called by foreign code only
@testset "S13DIVSTR8: PL_put_list_ncodes and PL_put_list_nchars collect at their room and keep what references hold" begin
    for (name, put) in (
        (:PL_put_list_ncodes, LK.PL_put_list_ncodes),
        (:PL_put_list_nchars, LK.PL_put_list_nchars)
    )
        gd = LK.PL_global_data{_GP}()
        ld = LK.PL_local_data{_GP}(gd)
        fid = LK.PL_open_foreign_frame(ld)
        LK.allocGlobalCells!(ld, 50)                                  # garbage
        keep = LK.PL_new_term_ref(ld)
        @test LK.PL_unify_functor(ld, keep, lk_sym(_GP, :keep), 1)
        t = LK.PL_new_term_ref(ld)
        top = ld.gTop
        ld.gc_force = true
        @test put(ld, t, 2, UInt8[0x61, 0x62])
        ld.gc_force = false
        @test ld.gc_safe_hits == [name]
        @test ld.gTop < top                                           # the garbage went, the six cells came
        want = name === :PL_put_list_ncodes ? "i97" : "a[97]"
        next = name === :PL_put_list_ncodes ? "i98" : "a[98]"
        @test enc(only(lk_answers(ld, (t:t)...))) ==
            "c[91,124,93]/2($want,c[91,124,93]/2($next,nil))"
        @test enc(only(lk_answers(ld, (keep:keep)...))) == "c[107,101,101,112]/1(V0)"
        empty!(ld.gc_safe_hits)
        ld.gc_force = true
        @test put(ld, t, 0, UInt8[])                                  # no cells: no room asked
        ld.gc_force = false
        @test isempty(ld.gc_safe_hits)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

# ── bind_attvar_const by hand: flags 0 pushes nothing and records nothing; ALLOW_GC under gc_force records the site and keeps the binding ──
@testset "G1-B: bind_attvar_const with and without ALLOW_GC binds the same way" begin
    for flags in (0, Int(LK.ALLOW_GC))
        gd = LK.PL_global_data{_GP}()
        ld = LK.PL_local_data{_GP}(gd)
        LK.allocGlobalCells!(ld, 3)                                   # garbage
        av = LK.alloc_attvar(ld)                                      # an attributed variable
        @test av != 0 && LK.isAttVar(ld.gstack[av])
        ld.gc_force = true
        @test LK.bind_attvar_const(ld, av, LK.consInt(9), flags)
        @test ld.tmp_top == 0                                         # nothing left pushed
        @test (flags == 0) == isempty(ld.gc_safe_hits)                # the site only with ALLOW_GC
        flags != 0 && @test ld.gc_safe_hits == [:bind_attvar_const]
    end
end
