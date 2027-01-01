# ORIGINAL: S13XBIT (audit D-1700 item 3) — xpce's data folders in the home tree, searched through xpce's file search path; no
# swipl-devel counterpart. The path is packages/xpce/prolog/lib/pce.pl:276, `user:file_search_path(image, pce(bitmaps))`; here `pce`
# names the built tree's `xpce` directory directly (library(pce), whose rc file defines that alias, needs SDL and is not loaded: no
# display is needed). swipl 10.1.20 answers the same rows over the same files.
# test/library/test_s13xbit_icons.jl
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the search is the loader's; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _XB = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _XB_ROOT = normpath(joinpath(@__DIR__, "..", ".."))
isdefined(@__MODULE__, :build_home) || include(joinpath(_XB_ROOT, "tools", "build_home.jl"))

# the predicate, the icon it asks for (the last is in no folder)
const _XB_ICONS = [
    ("i1", "32x32/books.png"), ("i2", "16x16/pen.png"), ("i3", "ide/tools/editor.svg")
]

function _xb_program(xpce::String)
    rows = join(
        (
        "$p :- absolute_file_name(image('$icon'), P, [access(read), file_errors(fail)]), atom_concat(_, '/xpce/bitmaps/$icon', P).\n"
        for (p, icon) in _XB_ICONS
    )
    )
    return """
    :- multifile user:file_search_path/2.
    user:file_search_path(pce, '$xpce').
    user:file_search_path(image, pce(bitmaps)).
    none :- \\+ absolute_file_name(image('no_such_icon.png'), _, [access(read), file_errors(fail)]).
    $rows"""
end

function _xb_holds(gd, ld, name::String)
    key = LK.sym_key(lk_sym(_XB, Symbol(name)))
    proc = LK.isCurrentProcedure(key, 0, LK.MODULE_user(gd))
    proc === nothing && return false
    fid = LK.PL_open_foreign_frame(ld)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc,
        LK.PL_new_term_ref(ld)
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

@testset "S13XBIT: xpce's icons are found through image -> pce(bitmaps)" begin
    mktempdir() do tmp
        dir = realpath(tmp)
        home = build_home(joinpath(dir, "home"))
        # the clause the program repeats is the one xpce declares
        pce = read(joinpath(home, "xpce", "prolog", "lib", "pce.pl"), String)
        @test occursin(r"user:file_search_path\(image, +pce\(bitmaps\)\)\.", pce)
        f = joinpath(dir, "s13xbit.pl")
        write(f, _xb_program(joinpath(home, "xpce")))
        gd = LK.PL_global_data{_XB}()
        ld = LK.PL_local_data{_XB}(gd)
        ld.GD = gd
        st, _ = LK.load_file!(gd, ld, f)
        @test st === :ok
        for (p, _) in _XB_ICONS
            @test _xb_holds(gd, ld, p)
        end
        @test _xb_holds(gd, ld, "none")
    end
end
