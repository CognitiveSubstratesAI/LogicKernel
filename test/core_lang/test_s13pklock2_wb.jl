# ORIGINAL: LK-ONLY — S13PKLOCK2: tables all threads share that upstream reads without a lock (`GD->prolog_flag.table`, `threadTable`,
# `GD->thread.debug_classes`, `GD->format.predicates`, pl-tabling.c `answer_delay_infos`, the linked lists of libedit4pl.c and
# pdt_console.c), and the table of wrapped streams' engines. swipl has no answer for these rows: they are read off the C
# (swipl-devel 18168e629eab). Every wait is bounded. NOT RUN when written (edit-only). Run with `-t 2`.
using LogicKernel, Test
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/os/pl-prologflag.jl, src/pl-thread.jl, src/os/pl-fmt.jl, src/os/pl-stream.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "alloc_pin.jl"))
include(joinpath(@__DIR__, "..", "held_lock.jl"))
const _PK = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _PK_N = 4000

"A database of this test's own and an engine of it."
function _pk_db()
    gd = LK.PL_global_data_from_template(_PK)
    ld = LK.PL_local_data{_PK}(gd)
    ld.GD = gd
    return gd, ld
end

"The Prolog goal `text`, called once."
function _pk_call(gd, ld, text::String)::Bool
    t = LK.PL_new_term_ref(ld)
    return LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) &&
           LK.PL_call(gd, ld, t, 0)
end

_pk_sym(name) = LK.mk_sym(_PK, Symbol(name))
_pk_mutex(gd, id) = gd.mutexes[id + 1].mutex
_pk_lookup_bytes(tab, w) = @lk_least_allocated LK._prolog_flag_table_get(tab, w)
_pk_alias_bytes(tab, w) = @lk_least_allocated get(tab, w, UInt64(0))

@testset "K1 a flag is looked up while others hold L_PLFLAG and the writers' locks, and nothing is allocated" begin
    gd, ld = _pk_db()
    tab = gd.prolog_flag
    @test tab.entries isa LK.module_blocks && tab.names isa LK.module_blocks
    @test tab.table isa LK.name_table
    ls = (_pk_mutex(gd, LK.L_PLFLAG), tab.entries.lock, tab.names.lock, tab.table.lock)
    w = LK._atom_word!(ld, _pk_sym("bounded"))
    f = LK._prolog_flag_table_get(gd, w)
    @test f !== nothing
    waited, g = while_held(() -> LK.lookupFlag(gd, w, ld), ls...)
    @test !waited && g === f
    # FOR_TABLE(GD->prolog_flag.table, n, v) of checkPrologFlagsAccess takes no lock either (pl-prologflag.c:2979)
    @test gd.thread_enabled
    waited, ok = while_held(() -> LK.checkPrologFlagsAccess(gd, ld), ls...)
    @test !waited && ok
    _pk_lookup_bytes(tab, w)
    @test _pk_lookup_bytes(tab, w) == 0
end

@testset "K2 two threads add flags while a third reads: each add is whole, the name is there before the flag" begin
    tab = LK.prolog_flag_table{_PK}()
    done = Threads.Atomic{Bool}(false)
    reader = Threads.@spawn begin
        ok = true
        while !done[]
            for _ in 1:100
                m = length(tab.entries)
                m > 0 && tab.names[m]                       # a BoundsError where the flag came first
            end
            m = length(tab.entries)
            if m > 0
                f = tab.entries[m]
                ok &= LK.sym_text(tab.names[m]) == "pk$(f.i)"
                g = LK._prolog_flag_table_get(tab, UInt64(f.i))
                ok &= g === nothing || g === f              # the table finds it last
            end
            yield()
        end
        ok
    end
    adders = map(1:2) do k
        Threads.@spawn for i in k:2:_PK_N
            f = LK.prolog_flag{_PK}(UInt32(LK.FT_INTEGER), _pk_sym("false"))
            f.i = i
            LK._add_prolog_flag!(tab, UInt64(i), _pk_sym("pk$i"), f)
        end
    end
    foreach(wait, adders)
    done[] = true
    @test fetch(reader)
    @test length(tab.entries) == length(tab.names) == length(tab.table) == _PK_N
    @test all(i -> LK.sym_text(tab.names[i]) == "pk$(tab.entries[i].i)", 1:_PK_N)
    @test all(i -> LK._prolog_flag_table_get(tab, UInt64(i)).i == i, 1:_PK_N)

    # deleteHTableWP answers the flag to one thread only; its slot is empty, the name stays
    counts = map(1:2) do _
        Threads.@spawn count(i -> LK.deletePrologFlag!(tab, UInt64(i)), 1:400)
    end
    @test sum(fetch, counts) == 400
    @test length(tab.table) == _PK_N - 400 && count(isnothing, tab.entries) == 400
    @test length(tab.names) == _PK_N &&
        LK._prolog_flag_table_get(tab, UInt64(1)) === nothing
    @test all(f -> f === nothing || f.i > 400, tab.entries)
end

@testset "K3 an add of a flag waits for another add, whatever the caller holds" begin
    gd, _ = _pk_db()
    tab = gd.prolog_flag
    n = length(tab.entries)
    waited, _ = while_held(
        () -> LK.setPrologFlag(gd, "zz_pk", LK.FT_INTEGER, 7), tab.entries.lock
    )
    @test waited && length(tab.entries) == n + 1
    @test LK.current_prolog_flag(gd, "zz_pk", nothing).i == 7
end

@testset "K4 a thread alias is looked up while others hold L_THREAD and the writers' lock" begin
    gd, ld = _pk_db()
    ts = gd.thread
    key = LK.sym_key(_pk_sym("main"))
    @test ts.thread_table isa LK.name_table &&
        get(ts.thread_table, key, UInt64(0)) == ts.infos[1].symbol != 0
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, _pk_sym("main"))
    waited, info = while_held(
        () -> LK.get_thread(ld, t, false), _pk_mutex(gd, LK.L_THREAD), ts.thread_table.lock
    )
    @test !waited && info !== nothing && info === ts.infos[1]
    _pk_alias_bytes(ts.thread_table, key)
    @test _pk_alias_bytes(ts.thread_table, key) == 0

    # an alias that two threads take away goes to one (deleteHTable answers its symbol once)
    tab = LK.name_table{UInt64, UInt64}()
    foreach(i -> tab[UInt64(i)] = UInt64(i), 1:_PK_N)
    sums = map(1:2) do _
        Threads.@spawn sum(i -> pop!(tab, UInt64(i), UInt64(0)), 1:_PK_N)
    end
    @test sum(fetch, sums) == sum(1:_PK_N)
    @test isempty(tab) && pop!(tab, UInt64(1), -1) == -1 && pop!(tab, UInt64(0), -1) == -1
end

@testset "K5 the debug flag of a thread class is read while another sets one" begin
    gd, ld = _pk_db()
    classes = gd.thread.debug_classes
    @test classes isa LK.name_table && !LK.debug_thread_class(ld, LK.mk_sym(_PK, :pk_class))
    classes[LK.sym_key(LK.mk_sym(_PK, :pk_class))] = true
    waited, dbg = while_held(
        () -> LK.debug_thread_class(ld, LK.mk_sym(_PK, :pk_class)), classes.lock
    )
    @test !waited && dbg

    # a copy of a database has the classes and the aliases, in tables of its own (src/gd_template.jl)
    gd2 = LK.PL_global_data_from_template(_PK)
    gd2.thread.debug_classes[LK.sym_key(LK.mk_sym(_PK, :pk_class))] = true
    c = LK.copy_global_data(gd2).thread
    @test c.debug_classes[LK.sym_key(LK.mk_sym(_PK, :pk_class))] &&
        c.debug_classes !== gd2.thread.debug_classes
    @test c.thread_table[LK.sym_key(_pk_sym("main"))] == c.infos[1].symbol != 0
    # the handle of the copy's thread 1 names the copy's record
    @test only(h for h in c.handles if h !== nothing && h.engine_id == 1).info ===
        c.infos[1]
    @test c.thread_table !== gd2.thread.thread_table
end

@testset "K6 format/2 finds a directive while another defines one; two definitions wait for each other" begin
    gd, ld = _pk_db()
    tbl = gd.format_predicates
    @test tbl isa LK.module_blocks && isempty(tbl)
    waited, ok = while_held(
        () -> _pk_call(gd, ld, "format_predicate(q, pk_foo(_,_))"), tbl.lock
    )
    @test waited && ok && length(tbl) == 1 && tbl[1][1] == Int('q')
    waited, ok = while_held(
        () -> _pk_call(gd, ld, "current_format_predicate(_, _)"), tbl.lock
    )
    @test !waited && ok
    waited, ok = while_held(
        () -> _pk_call(gd, ld, "format(atom(_), \"~w\", [x])"), tbl.lock
    )
    @test !waited && ok
end

@testset "K7 the delay infos of answers: two threads add, a third looks up" begin
    gd, _ = _pk_db()
    tab = gd.tabling_answer_delay_infos
    @test tab isa LK.name_table && isempty(tab)
    info = LK.DL_UNDEFINED_INFO
    done = Threads.Atomic{Bool}(false)
    reader = Threads.@spawn begin
        ok = true
        while !done[]
            ok &= all(i -> (x=get(tab, i, nothing); x === nothing || x === info), 1:100)
            yield()
        end
        ok
    end
    adders = map(1:2) do k
        Threads.@spawn for i in k:2:_PK_N
            tab[i] = info
        end
    end
    foreach(wait, adders)
    done[] = true
    @test fetch(reader) && length(tab) == _PK_N && all(i -> haskey(tab, i), 1:_PK_N)
end

mutable struct _PkRec <: LK.AbstractSfilter
    const n::Int
end

@testset "K8 a list of records: a walk goes on where another adds or takes one out" begin
    gd, _ = _pk_db()
    @test gd.el_clist isa LK.shared_list && gd.pdt_consoles isa LK.shared_list
    l = LK.shared_list()
    a, b, c = _PkRec(1), _PkRec(2), _PkRec(3)
    @test pushfirst!(pushfirst!(l, a), b) === l && l[1] === b && l[2] === a     # newest first
    x, state = iterate(l)
    @test x === b
    wait(Threads.@spawn (pushfirst!(l, c); delete!(l, b)))      # the next record of the walk is still `a`
    x, state = iterate(l, state)
    @test x === a && iterate(l, state) === nothing
    @test length(l) == 2 && l[1] === c && l[2] === a
    delete!(l, b)                                               # not in the list: nothing
    @test length(l) == 2
    x, state = iterate(l)
    delete!(l, c)                                               # the record the walk is at
    x, _ = iterate(l, state)
    @test x === a && length(l) == 1 && l[1] === a
    pushfirst!(l, c)
    y = deepcopy(l)
    @test length(y) == 2 && y[1] !== c && y[1].n == 3 && y.lock !== l.lock
    waited, n = while_held(() -> count(r -> r.n > 0, l), l.lock)
    @test !waited && n == 2
    @test isempty(empty!(l)) && length(y) == 2

    foreach(
        wait,
        map(k -> Threads.@spawn(foreach(i -> pushfirst!(l, _PkRec(i)), k:2:1000)), 1:2)
    )
    @test sort!([r.n for r in l]) == 1:1000
end

mutable struct _PkEngine <: LK.AbstractLocalData
    const n::Int
end

@testset "K9 the table of wrapped streams' engines: a number each, an entry freed is used again" begin
    tbl = LK.LDTable()
    waited, i = while_held(() -> LK.registerLocalData!(tbl, _PkEngine(0)), tbl.lock)
    @test waited && i == 1
    waited, _ = while_held(() -> LK.unregisterLocalData!(tbl, 1), tbl.lock)
    @test waited && tbl[1] === nothing && length(tbl) == 1
    es = [_PkEngine(i) for i in 1:2000]
    ts = map(
        k -> Threads.@spawn([(e, LK.registerLocalData!(tbl, e)) for e in es[k:2:end]]), 1:2
    )
    got = reduce(vcat, fetch.(ts))
    @test allunique(last.(got)) && length(tbl) == 2000
    @test all(((e, i),) -> tbl[i] === e, got)
    waited, e = while_held(() -> tbl[got[1][2]], tbl.lock)      # a read waits: the entries may move
    @test waited && e === got[1][1]
    y = deepcopy(tbl)
    @test length(y) == 2000 && y.lock !== tbl.lock && y[1] !== tbl[1]
    foreach(i -> tbl[i] = nothing, 1:2000)
    z = LK._copy_stream_free(tbl)
    @test z isa LK.LDTable && length(z) == 2000 && all(isnothing, z) && z.lock !== tbl.lock
end
