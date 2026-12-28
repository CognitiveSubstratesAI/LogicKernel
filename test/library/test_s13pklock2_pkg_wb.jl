# ORIGINAL: LK-ONLY — S13PKLOCK2: a blob of a package holds a number where the C's holds a pointer, so a lookup goes through a table all
# threads share: it takes the lock of the writers (clib time and sockets, odbc, table) or needs none (turtle: a table whose entries stay).
# swipl has no answer for these rows. Every wait is bounded. NOT RUN when written (edit-only). pcre: test_pcre_blob.jl; yaml:
# test_yaml_events.jl.
using LogicKernel, Test
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "held_lock.jl"))
const _PL2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _pl2_db()
    gd = LK.PL_global_data_from_template(_PL2)
    ld = LK.PL_local_data{_PL2}(gd)
    ld.GD = gd
    return gd, ld
end

"The context of a retry whose state is the number `k`."
_pl2_redo(k) = LK.control_t{_PL2}(LK.FRG_REDO, UInt(k) << LK.FRG_REDO_BITS, nothing)

@testset "L1 time.c: an alarm is made, found and freed under the lock of the event table" begin
    gd, ld = _pl2_db()
    s = gd.time_schedule
    t = LK.PL_new_term_ref(ld)
    waited, ev = while_held(() -> LK.allocEvent(ld, t), s.events_lock)
    @test waited && ev !== nothing && s.events[ev.serial] === ev
    waited, e = while_held(() -> LK.get_timer(ld, t), s.events_lock)
    @test waited && e === ev
    ev.flags |= LK.EV_REMOVED
    # the release hook runs in the atom collector: it takes this lock and not the schedule's (`cond`)
    waited, ok = while_held(() -> LK.release_alarm_symbol(ld, ev.symbol), s.events_lock)
    @test waited && ok && s.events[ev.serial] === nothing
end

@testset "L2 nonblockio.c: a socket is looked up under NBIO_LOCK" begin
    waited, s = while_held(() -> LK._nbio_find(Int64(-1)), LK.NBIO_LOCK)
    @test waited && s === nothing
end

@testset "L3 odbc.c: a connection and a statement are looked up under their locks" begin
    gd, ld = _pl2_db()
    st = LK.odbc_state{_PL2}()
    waited, c = while_held(
        () -> LK._odbc_context_at(ld, st, _pl2_redo(1)), st.context_mutex
    )
    @test waited && c === nothing
    t, a, p = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits("'\$odbc_connection'(_)")), t)
    @test LK._PL_get_arg(ld, 1, t, a) !== false
    @test LK.PL_put_pointer(ld, p, 1) && LK.PL_unify(ld, a, p)
    waited, c = while_held(() -> LK.get_connection(ld, st, t), st.mutex)
    @test waited && c === nothing && LK.PL_exception(ld, 0) != 0        # existence_error(odbc_connection, _)
    LK.PL_clear_exception(ld)
end

@testset "L4 table.c: a retry of in_table/3 takes its query under the lock" begin
    gd, ld = _pl2_db()
    st = gd.table_handles
    push!(st.queries, nothing)                              # no query there: the retry ends at its type assertion
    t0 = LK.PL_new_term_refs(ld, 3)
    waited, e = while_held(st.lock) do
        try
            LK.pl_in_table3_va(ld, t0, 3, _pl2_redo(length(st.queries)))
        catch e
            e
        end
    end
    @test waited && e isa TypeError
end

@testset "L5 turtle.c: two parsers get two numbers, a parser is found while another is entered" begin
    gd, ld = _pl2_db()
    tab = gd.turtle_parsers
    @test tab isa LK.module_blocks && isempty(tab)
    parsers = map(1:2) do _
        bytes = Vector{UInt8}(codeunits(" "))
        s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(bytes), Ref(length(bytes)), "r")
        LK.ttl_new_turtle_parser(ld, s)
    end
    ts = [LK.PL_new_term_ref(ld) for _ in 1:2]
    for (t, p) in zip(ts, parsers)
        waited, ok = while_held(() -> LK.ttl_unify_turtle_parser(ld, t, p), tab.lock)
        @test waited && ok
    end
    @test length(tab) == 2
    for (t, p) in zip(ts, parsers)
        waited, q = while_held(() -> LK.ttl_get_turtle_parser(ld, t), tab.lock)
        @test !waited && q === p
    end
end
