# ORIGINAL: the rows of S13SYNB, changes of swipl-devel between 10.1.20 and 11.1.0 in the text, stream and atom files that had not been
# ported: pl-fli.c f9f297f26 (`_PL_utf8_code_point`). It is a C function, which no goal reaches: the expected values are read from
# `_PL__utf8_code_point` of pl-utf8.c at af9e2e7e (the shortest encoding up to 0x10FFFF, else -1 and one byte consumed).
# pl-tabling.c fddce0916 (integer handles with a serial and a kind): the errors of sb3 are what swipl 11.1.0 (af9e2e7e) answers for
# '$tbl_wkl_work'/6 and '$tbl_table_complete_all'/3; 10.1.20 answers otherwise, so they are written here and not compared live.
# test/core_text/test_synb_fixes.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the handles are read from cells, which every term layer fills: src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "sb1 _PL_utf8_code_point decodes as Prolog does" begin
    at(b, i=1, e=length(b) + 1) = LK._PL_utf8_code_point(UInt8.(b), i, e)
    @test at([0x41, 0x42]) == (1, 2, 0x41)                          # ASCII
    @test at([0x41, 0xc3, 0xa9], 2) == (2, 4, 0xe9)                 # é, from the index given
    @test at([0xf0, 0x9f, 0x98, 0x80]) == (4, 5, 0x1f600)
    @test at([0xe2, 0x82, 0xac], 1, 3)[1:2] == (-1, 2)              # the end is inside the sequence: one byte is consumed
    @test at([0xe2, 0x82, 0xac], 1, 4) == (3, 4, 0x20ac)
    @test at([0xc0, 0xaf]) == (-1, 2, 0xc0)                         # an overlong "/"
    @test at([0xf4, 0x90, 0x80, 0x80]) == (-1, 2, 0xf4)             # above 0x10FFFF
end

@testset "sb2 a stale handle names nothing, also when its slot is reused" begin
    gd = LK.PL_global_data{_SB}()
    ld = LK.PL_local_data{_SB}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    find(h) = (LK.PL_put_int64(ld, t, h); LK.handle_component(ld, t))
    mk() = (x=LK.tbl_component{_SB}(); x.owner=ld.tabling.handles; x)
    a, b, c = mk(), mk(), mk()
    ha, hb = LK.tbl_pointer!(ld, a), LK.tbl_pointer!(ld, b)
    @test ha != hb && LK.tbl_pointer!(ld, a) == ha                  # an object keeps its handle
    @test find(ha) === (a, false) && find(hb) === (b, false)
    @test LK.handle_worklist(ld, t) === (nothing, false)            # a component is no worklist
    LK.tbl_pointer_release!(ld, a)
    @test a.ptr == 0 && find(ha) === (nothing, true)
    hc = LK.tbl_pointer!(ld, c)
    @test hc & LK.TBL_HANDLE_INDEX_MASK == ha & LK.TBL_HANDLE_INDEX_MASK    # the slot is reused
    @test find(hc) === (c, false) && find(ha) === (nothing, true)   # the old handle does not name the new object
    LK.tbl_pointer_release!(ld, b)
    LK.tbl_pointer_release!(ld, c)
    @test isempty(ld.tabling.handles.slots) && ld.tabling.handles.free == 0     # truncated when none is in use
    d = mk()
    @test LK.tbl_pointer!(ld, d) != ha                              # the serial is not reset
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "sb3 the errors of a wrong handle" begin
    gd = LK.PL_global_data{_SB}()
    ld = LK.PL_local_data{_SB}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    function err(get, put!)
        put!(ld, t)
        @test get(ld, t) === nothing
        ex, f = LK.PL_exception(ld, 0), LK.PL_new_term_ref(ld)
        LK._PL_get_arg(ld, 1, ex, f)
        r = nothing
        for k in (:existence_error, :type_error)
            LK.PL_is_functor(ld, f, lk_sym(_SB, k), 2) && (r = k)
        end
        LK.PL_clear_exception(ld)
        return r
    end
    int(n) = (ld, t) -> LK.PL_put_int64(ld, t, n)
    foo(ld, t) = LK.PL_put_atom(ld, t, lk_sym(_SB, :foo))
    @test err(LK.get_worklist, foo) === :type_error
    @test err(LK.get_worklist, int(12)) === :existence_error
    @test err(LK.get_worklist, int(-1)) === :type_error
    @test err(LK.get_scc, foo) === :type_error
    @test err(LK.get_scc, int(12)) === :type_error
    @test err(LK.get_scc, int(-1)) === :existence_error
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "sb4 the table of another thread: its worklist has no handle here" begin
    gd = LK.PL_global_data{_SB}()
    ld1, ld2 = LK.PL_local_data{_SB}(gd), LK.PL_local_data{_SB}(gd)
    fid = LK.PL_open_foreign_frame(ld2)
    t = LK.PL_new_term_ref(ld2)
    tr = LK.trie_create(_SB)
    LK.trie_symbol(gd, tr)
    wl = LK.new_worklist(ld1, tr)
    @test wl.owner === ld1.tabling.handles
    h = LK.tbl_pointer!(ld1, wl)
    @test LK.unify_table_status(ld2, t, tr, nothing, false)
    @test LK.PL_get_atom(ld2, t) !== nothing &&
        sym_text(LK.PL_get_atom(ld2, t)) == "incomplete"
    @test ld2.tabling.handles.live == 0 && wl.ptr == h
    # the other thread takes the table over: a handle of its own; the old slot is not touched by its release
    c = LK.new_component(ld2)
    @test c.owner === ld2.tabling.handles
    @test LK.tbl_add_worklist(ld2, tr, c) === wl
    @test wl.owner === ld2.tabling.handles && wl.ptr == 0
    h2 = LK.tbl_pointer!(ld2, wl)
    LK.PL_put_variable(ld2, t)
    @test LK.unify_table_status(ld2, t, tr, nothing, false) &&
        LK.handle_worklist(ld2, t) === (wl, false)
    @test h2 != 0 && ld1.tabling.handles.live == 1 && ld2.tabling.handles.live == 1
    LK.tbl_pointer_release!(ld1, wl)                        # not the owner: the handle goes, the slot of ld2 stays
    @test wl.ptr == 0 && ld1.tabling.handles.live == 1 && ld2.tabling.handles.live == 1
    LK.PL_close_foreign_frame(ld2, fid)
end
