# ORIGINAL: S13GVIZ — white box of packages/graphviz/graphviz4pl.jl: what needs no Graphviz. The results of a layout are read out
# of memory that is laid out here by hand, with the offsets written as numbers (those a C program printed from the headers of
# Graphviz 2.42.2-9ubuntu0.1), so a wrong line of graphviz_offsets.jl is found on a host without the library. Expected values
# of the routes are read from graphviz4pl.c (packages-graphviz 339d59372f1e), unify_route and unify_point_or_none.
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — packages/graphviz/graphviz4pl.jl, included by src/LogicKernel.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GVW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _gvw_engine()
    gd = LK.setupProlog(_GVW)
    ld = LK.PL_local_data{_GVW}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The writeq text of the term `t` references."
_gvw_text(ld, t)::String =
    String(copy(LK.PL_get_chars(ld, t, UInt32(LK.CVT_WRITEQ | LK.REP_UTF8))))

"The text argument of the pending `error(shared_object(open, Msg), _)`, which is cleared; said when none is pending."
function _gvw_refusal(ld)::String
    LK.PL_exception(ld, 0) == 0 && return "no exception is pending"   # a term 0 is not to be read
    formal = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, LK.PL_exception(ld, 0), formal)
    name, arity = LK.PL_get_name_arity(ld, formal)
    @test LK.sym_text(name) == "shared_object" && arity == 2
    arg = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, formal, arg)
    @test _gvw_text(ld, arg) == "open"
    @test LK.PL_get_arg(ld, 2, formal, arg)
    msg = String(copy(LK.PL_get_chars(ld, arg, UInt32(LK.CVT_ATOM | LK.REP_UTF8))))
    LK.PL_clear_exception(ld)
    return msg
end

"Write `x` into the block `b` at byte `offset`."
_gvw_put!(b::Vector{UInt8}, offset::Int, x) =
    copyto!(b, offset + 1, reinterpret(UInt8, [x]), 1, sizeof(x))

"A label with its place at (9.5, -10.25); the bytes beside `set` are not 0."
function _gvw_label(set::Bool)
    b = zeros(UInt8, 112)
    _gvw_put!(b, 72, 9.5)
    _gvw_put!(b, 80, -10.25)
    b[105] = UInt8('c')                                         # valign, byte 104
    b[106] = set                                                # set, byte 105
    b[107] = 0x01                                               # html, byte 106
    return b
end

"""
The answer of `gv_unify_route` for an edge of `n` beziers (`nothing`: no splines); the first has the points (1,2) .. (`np`,
`np`+1), the start (30,31) if `sflag`, the end (40,41) if `eflag`; `label` is a block of `_gvw_label` or `nothing`.
"""
function _gvw_route(ld, n, np::Int, sflag::Int, eflag::Int, label)::String
    points = Float64[i + j for j in 0:1, i in 1:np]
    bezier = zeros(UInt8, 56 * max(something(n, 0), 1))
    splines = zeros(UInt8, 48)
    data = zeros(UInt8, 256)
    other = zeros(UInt8, 256)                                   # an empty record beside the real one
    edge = zeros(UInt8, 64)
    t = LK.PL_new_term_ref(ld)
    GC.@preserve points bezier splines data other edge label begin
        _gvw_put!(bezier, 0, Ptr{Cvoid}(pointer(points)))
        _gvw_put!(bezier, 8, Cint(np))
        _gvw_put!(bezier, 12, Cint(sflag))
        _gvw_put!(bezier, 16, Cint(eflag))
        foreach(i -> _gvw_put!(bezier, 24 + 8i, 30.0 + i), 0:1)
        foreach(i -> _gvw_put!(bezier, 40 + 8i, 40.0 + i), 0:1)
        _gvw_put!(splines, 0, Ptr{Cvoid}(pointer(bezier)))
        _gvw_put!(splines, 8, Cint(something(n, 0)))
        n === nothing || _gvw_put!(data, 16, Ptr{Cvoid}(pointer(splines)))
        label === nothing || _gvw_put!(data, 120, Ptr{Cvoid}(pointer(label)))
        _gvw_put!(edge, 8, Ptr{Cvoid}(pointer(other)))
        _gvw_put!(edge, 16, Ptr{Cvoid}(pointer(data)))
        @test LK.gv_unify_route(ld, t, Ptr{Cvoid}(pointer(edge)))
    end
    return _gvw_text(ld, t)
end

@testset "S13GVIZ: the route of an edge ($LK_TERM_IMPL)" begin
    _, ld = _gvw_engine()
    p2 = "[point(1.0,2.0),point(2.0,3.0)]"
    @test _gvw_route(ld, 1, 2, 0, 0, nothing) == "route($p2,none,none,none)"
    @test _gvw_route(ld, 1, 2, 1, 0, nothing) == "route($p2,point(30.0,31.0),none,none)"
    @test _gvw_route(ld, 1, 2, 0, 1, nothing) == "route($p2,none,point(40.0,41.0),none)"
    # more than one bezier: the first one counts
    @test _gvw_route(ld, 3, 1, 1, 1, nothing) ==
        "route([point(1.0,2.0)],point(30.0,31.0),point(40.0,41.0),none)"
    # no splines, and splines of size 0: the flags are not looked at
    @test _gvw_route(ld, nothing, 2, 1, 1, nothing) == "route([],none,none,none)"
    @test _gvw_route(ld, 0, 2, 1, 1, nothing) == "route([],none,none,none)"
    # the label counts when it has a place, also without splines
    @test _gvw_route(ld, 1, 1, 0, 0, _gvw_label(true)) ==
        "route([point(1.0,2.0)],none,none,point(9.5,-10.25))"
    @test _gvw_route(ld, nothing, 1, 0, 0, _gvw_label(true)) ==
        "route([],none,none,point(9.5,-10.25))"
    @test _gvw_route(ld, 1, 1, 0, 0, _gvw_label(false)) ==
        "route([point(1.0,2.0)],none,none,none)"
end

@testset "S13GVIZ: a box, the fields of a graph and of a node ($LK_TERM_IMPL)" begin
    _, ld = _gvw_engine()
    data = zeros(UInt8, 256)
    foreach(i -> _gvw_put!(data, 32 + 8i, 1.5 + i), 0:3)
    obj = zeros(UInt8, 64)
    GC.@preserve data obj begin
        _gvw_put!(obj, 16, Ptr{Cvoid}(pointer(data)))
        @test LK.gv_agdata(Ptr{Cvoid}(pointer(obj))) == Ptr{Cvoid}(pointer(data))
        rec = Ptr{Cvoid}(pointer(data))
        # GD_bb and ND_coord both lie at 32
        bb = LK.gv_load_boxf(rec, LK.GV_OFF_GD_BB)
        @test bb == LK.gv_boxf(LK.gv_pointf(1.5, 2.5), LK.gv_pointf(3.5, 4.5))
        @test LK.gv_load_pointf(rec, LK.GV_OFF_ND_COORD) == LK.gv_pointf(1.5, 2.5)
        t = LK.PL_new_term_ref(ld)
        @test LK.gv_unify_bb(ld, t, bb)
        @test _gvw_text(ld, t) == "bb(1.5,2.5,3.5,4.5)"
        # a bound term is compared
        @test LK.gv_unify_bb(ld, t, bb)
        @test !LK.gv_unify_bb(ld, t, LK.gv_boxf(bb.UR, bb.LL))
    end
    @test LK.GV_OFF_GD_LABEL == 24
    @test LK.GV_SIZEOF_LT_SYMLIST == 16
end

@testset "S13GVIZ: messages are collected until they are cleared" begin
    lock(LK.gv_statics.gv_mutex) do
        LK.gv_clear_messages()
        @test isempty(LK.gv_messages())
        for s in ("Error: ", "m\n")
            GC.@preserve s @test LK.gv_collect_message(pointer(s)) == 0
        end
        @test LK.gv_messages() == b"Error: m\n"
        _, ld = _gvw_engine()
        @test !LK.graphviz_error(ld, LK.gv_cstring(b"d\xc3\xb6t"), "syntax")
        formal = LK.PL_new_term_ref(ld)
        @test LK.PL_get_arg(ld, 1, LK.PL_exception(ld, 0), formal)
        @test _gvw_text(ld, formal) == "graphviz(döt,syntax,\"Error: m\\n\")"
        LK.PL_clear_exception(ld)
        LK.gv_clear_messages()
        @test isempty(LK.gv_messages())
    end
    # a C string ends at the first NUL
    @test LK.gv_cstring(b"dot\0x") == b"dot\0"
    @test LK.gv_cstring(UInt8[]) == [0x00]
end

# DIVERGES (pinned): upstream compiles against the version it finds; here the offsets belong to one, and any other is refused.
@testset "S13GVIZ: every other version of Graphviz is refused ($LK_TERM_IMPL)" begin
    _, ld = _gvw_engine()
    @test LK.gv_check_version(ld, "2.43.0", "0", 8)
    @test LK.PL_exception(ld, 0) == 0
    want =
        "library(graphviz) needs Graphviz 2.43.0 (build date 0, 64 bits; Ubuntu package " *
        "2.42.2-9ubuntu0.1): libgvc.so.6 is Graphviz "
    for (version, date, size, is) in (
        ("2.42.2", "0", 8, "2.42.2 (build date 0, 64 bits)"),
        ("2.44.0", "20200408.0750", 8, "2.44.0 (build date 20200408.0750, 64 bits)"),
        ("2.43.0", "20191011.1743", 8, "2.43.0 (build date 20191011.1743, 64 bits)"),
        ("2.43.0", "0", 4, "2.43.0 (build date 0, 32 bits)"),
        ("", "", 8, " (build date , 64 bits)")
    )
        @test !LK.gv_check_version(ld, version, date, size)
        @test _gvw_refusal(ld) == want * is
    end
end

@testset "S13GVIZ: a library that is not there is refused by name ($LK_TERM_IMPL)" begin
    _, ld = _gvw_engine()
    @test !LK.gv_find_library(ld, "libgvc_s13gviz_absent.so.6")
    @test startswith(
        _gvw_refusal(ld),
        "library(graphviz) needs the system library libgvc_s13gviz_absent.so.6: "
    )
    # the first is there, the second is not
    @test !LK.gv_find_library(ld, "libc.so.6", "libcgraph_s13gviz_absent.so.6")
    @test startswith(
        _gvw_refusal(ld),
        "library(graphviz) needs the system library libcgraph_s13gviz_absent.so.6: "
    )
end

@testset "S13GVIZ: the directory of an address, and a plugin in it" begin
    h = LK.PL_dlopen("libc.so.6", LK.RTLD_NOW)
    dir = LK.gv_dir_of(LK.PL_dlsym(h, "puts"))
    @test dir !== nothing && isfile(joinpath(dir, "libc.so.6"))
    @test LK.gv_dir_of(C_NULL) === nothing
    @test LK.gv_try_open(dirname(dir), "/" * basename(dir), "libc.so.6") != C_NULL
    @test LK.gv_try_open(dir, "/graphviz_s13gviz_absent", "libc.so.6") == C_NULL
    @test LK.gv_dirname("/usr/lib/libgvc.so.6", '/') == "/usr/lib"
    @test LK.gv_dirname("C:\\é\\bin\\libgvc-6.dll", '\\') == "C:\\é\\bin"
    @test LK.gv_dirname("libgvc.so.6", '/') === nothing
    @test LK.gv_wide_path("C:\\gv/bin/é.dll") == transcode(UInt16, "C:\\gv\\bin\\é.dll")
    # the names of the libraries on Linux, macOS and Windows
    @test [
        LK.gv_library("gvc", d, w) for
        (d, w) in ((false, false), (true, false), (false, true))
    ] ==
        ["libgvc.so.6", "libgvc.dylib", "libgvc-6.dll"]
end

@testset "S13GVIZ: the registered predicates (graphviz4pl.c install_graphviz4pl)" begin
    @test [(e.predicate_name, e.arity) for e in LK.graphviz4pl_extension] ==
        [("graphviz_layout_dot", 4), ("engines", 1), ("has_engine", 1)]
    # the plugins and their order: dot first, so that `dot` does not load the other
    @test [(p.name, p.symbol) for p in LK.gv_statics.loadable] == [
        ("libgvplugin_dot_layout.so.6", "gvplugin_dot_layout_LTX_library"),
        ("libgvplugin_neato_layout.so.6", "gvplugin_neato_layout_LTX_library")
    ]
end

# What the glue does before it first calls Graphviz, or without calling it (graphviz4pl.c).
@testset "S13GVIZ: a name is UTF-8 text, and a plugin is tried once" begin
    _, ld = _gvw_engine()
    t = LK.PL_new_term_ref(ld)
    @test LK.gv_unify_atom_text(ld, t, Vector{UInt8}(codeunits("é")))
    @test _gvw_text(ld, t) == "é"                               # PL_ATOM|REP_UTF8 (unify_cluster, unify_node)

    lock(LK.gv_statics.gv_mutex) do
        tried = [p.tried for p in LK.gv_statics.loadable]
        try
            foreach(p -> p.tried = true, LK.gv_statics.loadable)
            @test LK.gv_load_plugins() == 0                     # load_plugins(): a plugin that was tried is left
        finally
            foreach((p, was) -> p.tried = was, LK.gv_statics.loadable, tried)
        end
    end
end

# Where there is no Graphviz: the call ends at the first function of the library, with what came before done.
@testset "S13GVIZ: graphviz_layout_dot/4 up to the first call into Graphviz" begin
    s = "old\n\0"                                             # Graphviz's message of an earlier call
    GC.@preserve s @test LK.gv_collect_message(pointer(s)) == 0
    if LK.PL_dlopen(LK.libcgraph, LK.RTLD_NOW) != C_NULL
        @info "S13GVIZ: Graphviz is here; test_s13gviz_swipl.jl asks the same of the whole call"
    else
        _, ld = _gvw_engine()
        args = LK.PL_new_term_refs(ld, 4)
        @test LK.PL_put_chars(ld, args, Int(LK.PL_ATOM), -1, b"dot\0")
        # the text of the graph as a code list (CVT_LIST)
        @test LK.PL_put_chars(ld, args + 1, Int(LK.PL_CODE_LIST), -1, b"digraph{}\0")
        ctx = LK.control_t{_GVW}(LK.FRG_FIRST_CALL, UInt(0), nothing)
        @test_throws ErrorException LK.pl_graphviz_layout_dot4_va(ld, args, 4, ctx)
        @test isempty(LK.gv_messages())                         # an earlier call's messages are gone
    end
end
