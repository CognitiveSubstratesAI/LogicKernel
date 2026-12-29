# UPSTREAM: swipl-devel packages/graphviz/graphviz4pl.c @ 84c2fdf3cfb4
# CLASS: code
# COPYRIGHT: Copyright (c)  2026, SWI-Prolog Solutions b.v.
# AUTHOR: Jan Wielemaker
# allow-new-artifact: packages/graphviz C port (Phase 1)
#
# packages/graphviz/graphviz4pl.c, the foreign half of library(graphviz), registered by `install_graphviz4pl`: a graph in the DOT
# language is laid out by the Graphviz libraries, which are called where upstream links them (libgvc, libcgraph).
#
# The differences from upstream, cited by number below:
# (1) the C reads the results through the macros of Graphviz's <types.h>, which a C compiler turns into offsets. They belong to
#     one version of Graphviz: graphviz_offsets.jl holds those of one, and `gv_check_version` refuses every other one at load.
# (2) upstream's module is linked with the libraries and cannot be opened without them. Here `install_graphviz4pl` looks for
#     them, once, and raises the loader's error when they are not there.
# (3) this build is upstream's with OWN_PLUGINS and HAVE_DL and no linked layout plugin (the `else` side of
#     HAVE_GVPLUGIN_DOT_LAYOUT), the one its CMakeLists.txt makes where the plugins lie in Graphviz's own directory. On
#     Windows that file links the dot plugin; here it is opened on demand there too, as the port links nothing.
# (4) an object of Graphviz is a `Ptr{Cvoid}`; a C string for it is a byte vector that ends in a NUL.

# ORIGINAL (S13PLAT5, S13PLAT6): the four DLL names are in the file list of MSYS2's mingw-w64-x86_64-graphviz-12.2.1-1 (libgvc-6.dll,
# libcgraph-6.dll, libgvplugin_dot_layout-6.dll, libgvplugin_neato_layout-6.dll). The number is that of (1)'s version too: Graphviz
# 2.42.2 has 6:0:0 in lib/gvc/Makefile.am:4, lib/cgraph/Makefile.am:4 and configure.ac:59 (the plugins), as 12.2.1 has.
"The file name of the library `base` of Graphviz on this system."
gv_library(base::String, darwin::Bool=Sys.isapple(), win::Bool=Sys.iswindows())::String =
    os_library("lib" * base * ".so.6", base, darwin, win)

# ORIGINAL (S13GVIZ): the shared objects upstream's module is linked with.
const libgvc = gv_library("gvc")
const libcgraph = gv_library("cgraph")

# PORT: graphviz4pl.c loadable_plugin as gv_loadable_plugin
# DIVERGES: no `path`: it is the file CMake found when upstream's module was built, and nothing is built here.
"A layout plugin opened on demand: its file name, the symbol of its library record, whether it was tried (graphviz4pl.c)."
mutable struct gv_loadable_plugin
    const name::String
    const symbol::String
    tried::Bool
end

# ORIGINAL (S13GVIZ): the static variables of graphviz4pl.c, one set per process, as Graphviz's own state is.
"The process-wide state of library(graphviz): `gv_mutex`, `gvc`, the message buffer and `loadable`."
struct gv_statics_t
    gv_mutex::ReentrantLock
    gvc::Base.RefValue{Ptr{Cvoid}}
    msg_buf::Vector{UInt8}
    loadable::Vector{gv_loadable_plugin}
end

# PORT: graphviz4pl.c loadable as gv_statics
# DIVERGES: the four statics (`gv_mutex`, `gvc`, `msg_buf` with its two sizes, `loadable`) are the fields of one record.
const gv_statics = gv_statics_t(
    ReentrantLock(), Ref{Ptr{Cvoid}}(C_NULL), UInt8[],
    [
        gv_loadable_plugin(
            gv_library("gvplugin_dot_layout"), "gvplugin_dot_layout_LTX_library", false
        ),
        gv_loadable_plugin(
            gv_library("gvplugin_neato_layout"), "gvplugin_neato_layout_LTX_library", false
        )
    ]
)

# ORIGINAL (S13GVIZ): (4).
"`text` up to its first NUL, with a NUL behind it: what C's `char *` of it reads."
gv_cstring(text::AbstractVector{UInt8})::Vector{UInt8} =
    push!(Vector{UInt8}(text[1:_c_strlen(text)]), 0x00)

# ORIGINAL (S13GVIZ): (4).
"The bytes of the C string at `p`, without its NUL."
gv_bytes(p::Ptr{UInt8})::Vector{UInt8} =
    copy(unsafe_wrap(Array, p, Int(@ccall strlen(p::Ptr{UInt8})::Csize_t)))

#                    ******************************
#                    *          MESSAGES          *
#                    ******************************

# PORT: graphviz4pl.c collect_message as gv_collect_message
# DIVERGES: the buffer is a vector, which grows by itself; it holds no NUL.
"Graphviz's callback for its errors and warnings, which has no closure argument: add `msg` to the buffer (graphviz4pl.c)."
function gv_collect_message(msg::Ptr{UInt8})::Cint
    append!(gv_statics.msg_buf, gv_bytes(msg))
    return Cint(0)
end

# PORT: graphviz4pl.c clear_messages as gv_clear_messages
"Empty the message buffer (graphviz4pl.c)."
function gv_clear_messages()::Nothing
    empty!(gv_statics.msg_buf)
    return nothing
end

# PORT: graphviz4pl.c messages as gv_messages
"The messages collected since `gv_clear_messages` (graphviz4pl.c)."
gv_messages()::Vector{UInt8} = gv_statics.msg_buf

#                    ******************************
#                    *           OUTPUT           *
#                    ******************************

# ORIGINAL (S13GVIZ): Graphviz's `pointf` and `boxf`.
"A point (Graphviz's `pointf`)."
struct gv_pointf
    x::Float64
    y::Float64
end
"A box, lower left and upper right corner (Graphviz's `boxf`)."
struct gv_boxf
    LL::gv_pointf
    UR::gv_pointf
end

# ORIGINAL (S13GVIZ): (1), the reading of a field.
"The `X` that lies `offset` bytes from `p`."
@inline gv_load(::Type{X}, p::Ptr{Cvoid}, offset::Int) where {X} =
    unsafe_load(Ptr{X}(p + offset))
"The `pointf` that lies `offset` bytes from `p`."
gv_load_pointf(p::Ptr{Cvoid}, offset::Int)::gv_pointf = gv_pointf(
    gv_load(Float64, p, offset + GV_OFF_POINTF_X),
    gv_load(Float64, p, offset + GV_OFF_POINTF_Y)
)
"The `boxf` that lies `offset` bytes from `p`."
gv_load_boxf(p::Ptr{Cvoid}, offset::Int)::gv_boxf = gv_boxf(
    gv_load_pointf(p, offset + GV_OFF_BOXF_LL),
    gv_load_pointf(p, offset + GV_OFF_BOXF_UR)
)
"The record of layout data of the graph, node or edge `obj` (Graphviz's `AGDATA`)."
gv_agdata(obj::Ptr{Cvoid})::Ptr{Cvoid} = gv_load(Ptr{Cvoid}, obj, GV_OFF_AGOBJ_DATA)

# PORT: graphviz4pl.c unify_point as gv_unify_point
"Unify `t` with `point(X, Y)` (graphviz4pl.c)."
function gv_unify_point(ld::PL_local_data{T}, t::term_t, p::gv_pointf)::Bool where {T}
    return PL_unify_term(
        _query_gd(ld), ld, t,
        PL_FUNCTOR_CHARS, codeunits("point"), 2,
        PL_FLOAT, p.x,
        PL_FLOAT, p.y
    )
end

# PORT: graphviz4pl.c unify_point_or_none as gv_unify_point_or_none
"Unify `t` with the point `p` if it is `set`, else with `none` (graphviz4pl.c)."
function gv_unify_point_or_none(
    ld::PL_local_data{T}, t::term_t, set::Bool, p::gv_pointf
)::Bool where {T}
    set && return gv_unify_point(ld, t, p)
    return PL_unify_atom(ld, t, mk_sym(T, :none))
end

# ORIGINAL (S13GVIZ): the C's `lbl && lbl->set, lbl ? lbl->pos : (pointf){0,0}`, written there at two places.
"Unify `t` with the place of the label `lbl`, `none` when there is no label or it has no place."
function gv_unify_label(ld::PL_local_data{T}, t::term_t, lbl::Ptr{Cvoid})::Bool where {T}
    lbl == C_NULL && return gv_unify_point_or_none(ld, t, false, gv_pointf(0.0, 0.0))
    return gv_unify_point_or_none(
        ld, t, gv_load(UInt8, lbl, GV_OFF_TEXTLABEL_SET) != 0,
        gv_load_pointf(lbl, GV_OFF_TEXTLABEL_POS)
    )
end

# PORT: graphviz4pl.c unify_route as gv_unify_route
"""
Unify `t` with `route(Points, Start, End, Label)` of the edge `e`. An edge merged with others has more than one bezier: the
first one counts, as in the pos attribute of the JSON output (graphviz4pl.c).
"""
function gv_unify_route(ld::PL_local_data{T}, t::term_t, e::Ptr{Cvoid})::Bool where {T}
    av = PL_new_term_refs(ld, 4)
    av == 0 && return false
    data = gv_agdata(e)
    spl = gv_load(Ptr{Cvoid}, data, GV_OFF_ED_SPL)
    lbl = gv_load(Ptr{Cvoid}, data, GV_OFF_ED_LABEL)

    if spl != C_NULL && gv_load(Cint, spl, GV_OFF_SPLINES_SIZE) > 0
        bz = gv_load(Ptr{Cvoid}, spl, GV_OFF_SPLINES_LIST)      # &spl->list[0]
        tail = PL_copy_term_ref(ld, av + 0)
        head = PL_new_term_ref(ld)

        list = gv_load(Ptr{Cvoid}, bz, GV_OFF_BEZIER_LIST)
        for i in 0:(Int(gv_load(Cint, bz, GV_OFF_BEZIER_SIZE)) - 1)
            PL_unify_list(ld, tail, head, tail) || return false
            gv_unify_point(ld, head, gv_load_pointf(list, i * GV_SIZEOF_POINTF)) ||
                return false
        end
        PL_unify_nil(ld, tail) || return false
        gv_unify_point_or_none(
            ld, av + 1, gv_load(Cint, bz, GV_OFF_BEZIER_SFLAG) != 0,
            gv_load_pointf(bz, GV_OFF_BEZIER_SP)
        ) || return false
        gv_unify_point_or_none(
            ld, av + 2, gv_load(Cint, bz, GV_OFF_BEZIER_EFLAG) != 0,
            gv_load_pointf(bz, GV_OFF_BEZIER_EP)
        ) || return false
    else
        PL_unify_nil(ld, av + 0) || return false
        PL_unify_atom(ld, av + 1, mk_sym(T, :none)) || return false
        PL_unify_atom(ld, av + 2, mk_sym(T, :none)) || return false
    end

    gv_unify_label(ld, av + 3, lbl) || return false

    return PL_cons_functor_v(ld, av + 0, PL_new_functor(ld, mk_sym(T, :route), 4), av) &&
           PL_unify(ld, t, av + 0)
end

# PORT: graphviz4pl.c unify_bb as gv_unify_bb
"Unify `t` with `bb(X0, Y0, X1, Y1)` (graphviz4pl.c)."
function gv_unify_bb(ld::PL_local_data{T}, t::term_t, bb::gv_boxf)::Bool where {T}
    return PL_unify_term(
        _query_gd(ld), ld, t,
        PL_FUNCTOR_CHARS, codeunits("bb"), 4,
        PL_FLOAT, bb.LL.x, PL_FLOAT, bb.LL.y,
        PL_FLOAT, bb.UR.x, PL_FLOAT, bb.UR.y
    )
end

# ORIGINAL (S13GVIZ): the C's `PL_unify_chars(t, PL_ATOM|REP_UTF8, (size_t)-1, s)`.
"Unify `t` with the atom of the UTF-8 text `s`."
gv_unify_atom_text(ld::PL_local_data{T}, t::term_t, s::Vector{UInt8}) where {T} =
    PL_unify_chars(ld, t, Int(PL_ATOM) | Int(REP_UTF8), -1, s)

# PORT: graphviz4pl.c unify_clusters as gv_unify_clusters
# DIVERGES: a cluster without the layout record is skipped, as upstream's own later source does (packages-graphviz 84c2fdf): at
# this commit the C reads the fields without asking, which has no defined answer to copy.
"Add `cluster(Name, BB, Label)` to the list `clusters` for each cluster below `g`, outer clusters first (graphviz4pl.c)."
function gv_unify_clusters(
    ld::PL_local_data{T}, clusters::term_t, g::Ptr{Cvoid}
)::Bool where {T}
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)

    sg = @ccall libcgraph.agfstsubg(g::Ptr{Cvoid})::Ptr{Cvoid}
    while sg != C_NULL
        name = gv_bytes(@ccall libcgraph.agnameof(sg::Ptr{Cvoid})::Ptr{UInt8})

        if length(name) >= 7 && view(name, 1:7) == b"cluster" &&
            (@ccall libcgraph.aggetrec(
                sg::Ptr{Cvoid}, "Agraphinfo_t"::Cstring, 1::Cint
            )::Ptr{Cvoid}) != C_NULL
            data = gv_agdata(sg)
            PL_unify_list(ld, clusters, head, clusters) || return false
            PL_unify_functor(ld, head, mk_sym(T, :cluster), 3) || return false
            PL_get_arg(ld, 1, head, tmp) || return false
            gv_unify_atom_text(ld, tmp, name) || return false
            PL_get_arg(ld, 2, head, tmp) || return false
            gv_unify_bb(ld, tmp, gv_load_boxf(data, GV_OFF_GD_BB)) || return false
            PL_get_arg(ld, 3, head, tmp) || return false
            gv_unify_label(ld, tmp, gv_load(Ptr{Cvoid}, data, GV_OFF_GD_LABEL)) ||
                return false
        end
        gv_unify_clusters(ld, clusters, sg) || return false
        sg = @ccall libcgraph.agnxtsubg(sg::Ptr{Cvoid})::Ptr{Cvoid}
    end

    return true
end

# PORT: graphviz4pl.c unify_layout as gv_unify_layout
"Unify `t` with `layout(BB, Nodes, Edges, Clusters)` of the graph `g`, which is laid out (graphviz4pl.c)."
function gv_unify_layout(ld::PL_local_data{T}, t::term_t, g::Ptr{Cvoid})::Bool where {T}
    av = PL_new_term_refs(ld, 4)
    av == 0 && return false
    nodes = PL_copy_term_ref(ld, av + 1)
    edges = PL_copy_term_ref(ld, av + 2)
    clusters = PL_copy_term_ref(ld, av + 3)
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)

    gv_unify_bb(ld, av + 0, gv_load_boxf(gv_agdata(g), GV_OFF_GD_BB)) || return false

    n = @ccall libcgraph.agfstnode(g::Ptr{Cvoid})::Ptr{Cvoid}
    while n != C_NULL
        PL_unify_list(ld, nodes, head, nodes) || return false
        PL_unify_functor(ld, head, mk_sym(T, :node), 2) || return false
        PL_get_arg(ld, 1, head, tmp) || return false
        gv_unify_atom_text(
            ld, tmp, gv_bytes(@ccall libcgraph.agnameof(n::Ptr{Cvoid})::Ptr{UInt8})
        ) || return false
        PL_get_arg(ld, 2, head, tmp) || return false
        gv_unify_point(ld, tmp, gv_load_pointf(gv_agdata(n), GV_OFF_ND_COORD)) ||
            return false

        e = @ccall libcgraph.agfstout(g::Ptr{Cvoid}, n::Ptr{Cvoid})::Ptr{Cvoid}
        while e != C_NULL
            id = @ccall libcgraph.agget(e::Ptr{Cvoid}, "id"::Cstring)::Ptr{UInt8}

            PL_unify_list(ld, edges, head, edges) || return false
            PL_unify_functor(ld, head, mk_sym(T, :edge), 2) || return false
            PL_get_arg(ld, 1, head, tmp) || return false
            gv_unify_atom_text(ld, tmp, id != C_NULL ? gv_bytes(id) : UInt8[]) ||
                return false
            PL_get_arg(ld, 2, head, tmp) || return false
            gv_unify_route(ld, tmp, e) || return false
            e = @ccall libcgraph.agnxtout(g::Ptr{Cvoid}, e::Ptr{Cvoid})::Ptr{Cvoid}
        end
        n = @ccall libcgraph.agnxtnode(g::Ptr{Cvoid}, n::Ptr{Cvoid})::Ptr{Cvoid}
    end

    return PL_unify_nil(ld, nodes) &&
           PL_unify_nil(ld, edges) &&
           gv_unify_clusters(ld, clusters, g) &&
           PL_unify_nil(ld, clusters) &&
           PL_cons_functor_v(ld, head, PL_new_functor(ld, mk_sym(T, :layout), 4), av) &&
           PL_unify(ld, t, head)
end

# PORT: graphviz4pl.c graphviz_error
"Raise `error(graphviz(Engine, What, Messages), _)` (graphviz4pl.c)."
function graphviz_error(
    ld::PL_local_data{T}, engine::Vector{UInt8}, what::String
)::Bool where {T}
    ex = PL_new_term_ref(ld)
    ex == 0 && return false
    PL_unify_term(
        _query_gd(ld), ld, ex,
        PL_FUNCTOR_CHARS, codeunits("error"), 2,
        PL_FUNCTOR_CHARS, codeunits("graphviz"), 3,
        PL_UTF8_CHARS, engine,
        PL_UTF8_CHARS, codeunits(what),
        PL_UTF8_STRING, gv_messages(),
        PL_VARIABLE
    ) || return false
    return PL_raise_exception(ld, ex)
end

#                    ******************************
#                    *         PREDICATE          *
#                    ******************************

# PORT: graphviz4pl.c gv_context
# DIVERGES: `builtins`, which holds only its end mark in this build (3), is memory of the C library: Graphviz keeps its address.
"The Graphviz context, made if needed; `C_NULL` when it cannot be. Called with `gv_mutex` held (graphviz4pl.c)."
function gv_context()::Ptr{Cvoid}
    if gv_statics.gvc[] == C_NULL
        @ccall libcgraph.agseterrf(
            @cfunction(gv_collect_message, Cint, (Ptr{UInt8},))::Ptr{Cvoid}
        )::Ptr{Cvoid}
        builtins = Libc.calloc(1, GV_SIZEOF_LT_SYMLIST)
        gv_statics.gvc[] = @ccall libgvc.gvContextPlugins(
            builtins::Ptr{Cvoid}, 0::Cint
        )::Ptr{Cvoid}
    end

    return gv_statics.gvc[]
end

# ORIGINAL (S13PLAT5): the `strrchr(buf, sep)` and the cut there of the C's two `dir_of`.
"`fname` up to its last `sep`; `nothing` without one."
function gv_dirname(fname::String, sep::Char)::Union{Nothing, String}
    i = findlast(sep, fname)
    return i === nothing ? nothing : String(SubString(fname, 1, prevind(fname, i)))
end

# ORIGINAL (S13PLAT5): the wide path of the C's `dl_open` on Windows.
"The UTF-16 text of `path` with `\\\\` for each `/`, which LOAD_WITH_ALTERED_SEARCH_PATH wants."
gv_wide_path(path::String)::Vector{UInt16} = _win32_w(replace(path, '/' => '\\'))

# upstream's `dl_sym` and `dl_close` are `PL_dlsym` and `PL_dlclose` on every system.
if Sys.iswindows()
    # the values: mingw-w64 libloaderapi.h:56, :57 and :143, winerror.h:259
    "Open the DLL `path`; `C_NULL` when it cannot be (graphviz4pl.c)."
    gv_dl_open(path::String)::Ptr{Cvoid} = something(
        win32_load_library_ex(gv_wide_path(path), 0x00000008), C_NULL    # LOAD_WITH_ALTERED_SEARCH_PATH
    )

    "The directory of the module that holds the address `addr` (graphviz4pl.c)."
    function gv_dir_of(addr::Ptr{Cvoid})::Union{Nothing, String}
        m = Ref{Ptr{Cvoid}}(C_NULL)
        ccall(                                          # ..._FLAG_FROM_ADDRESS | ..._FLAG_UNCHANGED_REFCOUNT
            (:GetModuleHandleExW, "kernel32"), stdcall, Cint,
            (UInt32, Ptr{Cvoid}, Ref{Ptr{Cvoid}}), 0x4 | 0x2, addr, m
        ) == 0 && return nothing
        wpath = win32_get_module_file_name(m[])
        wpath === nothing && return nothing
        win32_get_last_error() == 122 && return nothing             # ERROR_INSUFFICIENT_BUFFER
        return gv_dirname(transcode(String, wpath), '\\')
    end
else
    # PORT: graphviz4pl.c dl_open as gv_dl_open
    "Open the shared object `path`; `C_NULL` when it cannot be (graphviz4pl.c)."
    gv_dl_open(path::String)::Ptr{Cvoid} = PL_dlopen(path, RTLD_NOW)     # RTLD_NOW|RTLD_LOCAL: local is the default

    # ORIGINAL (S13GVIZ): `Dl_info` (<dlfcn.h>), the same four members in glibc and on macOS.
    struct gv_Dl_info
        dli_fname::Ptr{UInt8}
        dli_fbase::Ptr{Cvoid}
        dli_sname::Ptr{UInt8}
        dli_saddr::Ptr{Cvoid}
    end

    # PORT: graphviz4pl.c dir_of as gv_dir_of
    # DIVERGES: the directory is returned, `nothing` for the C's `false`; there is no buffer it could be too long for.
    "The directory of the file that holds the address `addr` (graphviz4pl.c)."
    function gv_dir_of(addr::Ptr{Cvoid})::Union{Nothing, String}
        info = Ref(gv_Dl_info(C_NULL, C_NULL, C_NULL, C_NULL))
        ccall((:dladdr, LIBC), Cint, (Ptr{Cvoid}, Ref{gv_Dl_info}), addr, info) == 0 &&
            return nothing
        info[].dli_fname == C_NULL && return nothing
        return gv_dirname(unsafe_string(info[].dli_fname), '/')
    end
end

# PORT: graphviz4pl.c try_open as gv_try_open
# DIVERGES: no PATH_MAX buffer: a longer path is refused by the system.
"Open the plugin `name` in `dir` with `sub` behind it (graphviz4pl.c)."
gv_try_open(dir::String, sub::String, name::String)::Ptr{Cvoid} =
    gv_dl_open(string(dir, sub, "/", name))

# PORT: graphviz4pl.c open_plugin as gv_open_plugin
# DIVERGES: two of upstream's four places: the directory of this library has no counterpart (the port is no shared object that
# plugins could lie beside), nor has the path found when the library was built.
"Open the plugin `p`: in the graphviz directory below the one that holds libgvc, then in that one (graphviz4pl.c)."
function gv_open_plugin(p::gv_loadable_plugin)::Ptr{Cvoid}
    dir = gv_dir_of(cglobal((:gvContext, libgvc)))
    dir === nothing && return C_NULL
    h = gv_try_open(dir, "/graphviz", p.name)
    h == C_NULL && (h = gv_try_open(dir, "", p.name))
    return h
end

# PORT: graphviz4pl.c load_plugins as gv_load_plugins
"Open the plugins that were not tried yet; the number of plugins added. One that cannot be opened is tried once (graphviz4pl.c)."
function gv_load_plugins()::Int
    added = 0

    for p in gv_statics.loadable
        p.tried && continue
        p.tried = true
        h = gv_open_plugin(p)
        h == C_NULL && continue
        lib = PL_dlsym(h, p.symbol)
        if lib != C_NULL
            @ccall libgvc.gvAddLibrary(
                gv_statics.gvc[]::Ptr{Cvoid}, lib::Ptr{Cvoid}
            )::Cvoid
            added += 1
        else
            PL_dlclose(h)
        end
    end

    return added
end

# ORIGINAL (S13GVIZ): the C's `gvPluginList(gvc, "layout", &count)` with the loop that frees the list, written there at two places.
# DIVERGES: the call has the fourth argument this version of Graphviz declares, and which it does not use; upstream's later source
# (packages-graphviz c729ca2) passes NULL for it, as here.
"The names of the layout engines of the plugins loaded so far."
function gv_layout_engines()::Vector{Vector{UInt8}}
    engines = Vector{UInt8}[]
    count = Ref{Cint}(0)
    list = @ccall libgvc.gvPluginList(
        gv_statics.gvc[]::Ptr{Cvoid}, "layout"::Cstring, count::Ref{Cint},
        C_NULL::Ptr{UInt8}
    )::Ptr{Ptr{UInt8}}
    list == C_NULL && return engines
    for i in 1:Int(count[])
        name = unsafe_load(list, i)
        push!(engines, gv_bytes(name))
        Libc.free(name)
    end
    Libc.free(list)
    return engines
end

# PORT: graphviz4pl.c has_engine as gv_has_engine
"Whether a plugin loaded so far provides the layout engine `engine` (graphviz4pl.c)."
gv_has_engine(engine::Vector{UInt8})::Bool =
    view(engine, 1:_c_strlen(engine)) in gv_layout_engines()

# PORT: graphviz4pl.c ensure_engine as gv_ensure_engine
"""
Make sure `engine` is available, opening plugins if needed. Called with `gv_mutex` held, after `gv_context` (graphviz4pl.c).
"""
function gv_ensure_engine(engine::Vector{UInt8})::Bool
    gv_has_engine(engine) && return true
    gv_load_plugins() > 0 && return gv_has_engine(engine)
    return false
end

# PORT: graphviz4pl.c pl_graphviz_engines as pl_graphviz_engines1_va
"`engines(-Engines)`: the layout engines of all plugins (graphviz4pl.c)."
function pl_graphviz_engines1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    tail = PL_copy_term_ref(ld, PL__t0)
    head = PL_new_term_ref(ld)
    list = Vector{UInt8}[]

    lock(gv_statics.gv_mutex)
    try
        gv_clear_messages()
        if gv_context() != C_NULL
            gv_load_plugins()
            list = gv_layout_engines()
        end
    finally
        unlock(gv_statics.gv_mutex)
    end

    for name in list
        PL_unify_list(ld, tail, head, tail) || return FFALSE
        gv_unify_atom_text(ld, head, name) || return FFALSE
    end

    return PL_unify_nil(ld, tail) ? FTRUE : FFALSE
end

# PORT: graphviz4pl.c pl_graphviz_has_engine as pl_graphviz_has_engine1_va
"`has_engine(+Engine)`: the layout engine is there; plugins are opened if needed (graphviz4pl.c)."
function pl_graphviz_has_engine1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    text = PL_get_chars(
        ld, PL__t0, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION | REP_UTF8)
    )
    text === nothing && return FFALSE
    engine = gv_cstring(text)

    lock(gv_statics.gv_mutex)
    try
        gv_clear_messages()
        return gv_context() != C_NULL && gv_ensure_engine(engine) ? FTRUE : FFALSE
    finally
        unlock(gv_statics.gv_mutex)
    end
end

# PORT: graphviz4pl.c pl_graphviz_layout_dot as pl_graphviz_layout_dot4_va
# DIVERGES: the text of `Dot` is a Julia vector (no BUF_MALLOC, no PL_free); the work between the lock and `out:` is
# `gv_layout_dot`, so that the lock is released also when a Julia exception leaves it.
"`graphviz_layout_dot(+Engine, +Dot, -Layout, -Messages)`: lay out the graph `Dot` (graphviz4pl.c)."
function pl_graphviz_layout_dot4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    etext = PL_get_chars(
        ld, PL__t0, UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION | REP_UTF8)
    )
    etext === nothing && return FFALSE
    dtext = PL_get_chars(
        ld, PL__t0 + 1,
        UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | REP_UTF8)
    )
    dtext === nothing && return FFALSE
    engine = gv_cstring(etext)
    dot = gv_cstring(dtext)

    lock(gv_statics.gv_mutex)
    try
        return if gv_layout_dot(ld, engine, dot, PL__t0 + 2, PL__t0 + 3)
            FTRUE
        else
            FFALSE
        end
    finally
        unlock(gv_statics.gv_mutex)
    end
end

# ORIGINAL (S13GVIZ): the body of `pl_graphviz_layout_dot` under the lock.
"Lay out `dot` with `engine` and unify the two results; the layout and the graph are freed. Called with `gv_mutex` held."
function gv_layout_dot(
    ld::PL_local_data{T}, engine::Vector{UInt8}, dot::Vector{UInt8}, Layout::term_t,
    Messages::term_t
)::Bool where {T}
    gv_clear_messages()
    gvc = gv_context()
    gvc == C_NULL && return graphviz_error(ld, engine, "context")

    gv_ensure_engine(engine)                                    # gvLayout() reports if not
    g = @ccall libcgraph.agmemread(dot::Ptr{UInt8})::Ptr{Cvoid}
    g == C_NULL && return graphviz_error(ld, engine, "syntax")
    laid_out = false
    try
        rc = @ccall libgvc.gvLayout(
            gvc::Ptr{Cvoid}, g::Ptr{Cvoid}, engine::Ptr{UInt8}
        )::Cint
        rc != 0 && return graphviz_error(ld, engine, "layout")
        laid_out = true

        gv_unify_layout(ld, Layout, g) || return false
        return PL_unify_chars(
            ld, Messages, Int(PL_STRING) | Int(REP_UTF8), -1, gv_messages()
        )
    finally
        laid_out && @ccall libgvc.gvFreeLayout(gvc::Ptr{Cvoid}, g::Ptr{Cvoid})::Cint
        @ccall libcgraph.agclose(g::Ptr{Cvoid})::Cint
    end
end

# ORIGINAL (S13GVIZ): (1). The library is asked, not the package manager: it names no package revision.
"""
Whether the offsets of graphviz_offsets.jl are those of the Graphviz that calls itself `version`, built on `date`, with
pointers of `ptr_size` bytes; if not, raise `error(shared_object(open, Msg), _)`, `Msg` naming both versions.
"""
function gv_check_version(
    ld::PL_local_data{T}, version::String, date::String, ptr_size::Int=sizeof(Ptr{Cvoid})
)::Bool where {T}
    version == GV_VERSION && date == GV_BUILD_DATE && ptr_size == GV_POINTER_SIZE &&
        return true
    PL_shared_object_op_error(
        ld, :open,
        "library(graphviz) needs Graphviz $GV_VERSION (build date $GV_BUILD_DATE, " *
        "$(8 * GV_POINTER_SIZE) bits; Ubuntu package $GV_PACKAGE): $libgvc is Graphviz " *
        "$version (build date $date, $(8 * ptr_size) bits)"
    )
    return false
end

# ORIGINAL (S13GVIZ): (2), and (1) of the library that was found.
"""
Whether the Graphviz libraries can be opened and are of the version the offsets belong to; if not, an exception is raised.
"""
function gv_find_library(
    ld::PL_local_data{T}, gvc_name::String=libgvc, cgraph_name::String=libcgraph
)::Bool where {T}
    for soname in (gvc_name, cgraph_name)
        PL_dlopen(soname, RTLD_NOW) == C_NULL || continue
        PL_shared_object_op_error(
            ld, :open, "library(graphviz) needs the system library $soname: $(PL_dlerror())"
        )
        return false
    end
    lock(gv_statics.gv_mutex)
    try
        gvc = gv_context()
        gvc == C_NULL && return true                            # each call then raises `context`, as upstream's does
        return gv_check_version(
            ld,
            unsafe_string(@ccall libgvc.gvcVersion(gvc::Ptr{Cvoid})::Cstring),
            unsafe_string(@ccall libgvc.gvcBuildDate(gvc::Ptr{Cvoid})::Cstring)
        )
    finally
        unlock(gv_statics.gv_mutex)
    end
end

# ORIGINAL (S13GVIZ): the `PL_register_foreign` calls of `install_graphviz4pl`.
# DIVERGES: a table of the static-extension route (see `install_unix`), registered as varargs.
"graphviz4pl.c's registration table."
const graphviz4pl_extension = (
    PL_extension("graphviz_layout_dot", 4, pl_graphviz_layout_dot4_va, PL_FA_VARARGS),
    PL_extension("engines", 1, pl_graphviz_engines1_va, PL_FA_VARARGS),
    PL_extension("has_engine", 1, pl_graphviz_has_engine1_va, PL_FA_VARARGS)
)

# PORT: graphviz4pl.c install_graphviz4pl
# DIVERGES: the functors and the atom the C makes here are made where they are used. Nothing is registered, the licence included,
# when `gv_find_library` refuses (2).
"Register `library(graphviz)`'s foreign predicates in `m` (graphviz4pl.c)."
function install_graphviz4pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    gv_find_library(ld) || return nothing
    PL_license(gd, ld, "epl", "Graphviz (libgvc, used by library(graphviz))")
    for (k, e) in enumerate(graphviz4pl_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_GRAPHVIZ4PL_FIRST + k, e.flags
        )
    end
    return nothing
end
