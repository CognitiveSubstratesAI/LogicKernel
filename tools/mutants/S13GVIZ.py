# ORIGINAL: S13GVIZ's mutant list — no swipl-devel counterpart.
# tools/mutants/S13GVIZ.py — the mutation battery of library(graphviz) (packages/graphviz/graphviz4pl.jl, graphviz_offsets.jl).
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
# W needs no Graphviz. S compares its rows (and runs upstream's test file) only where Ubuntu's Graphviz 2.42.2-9ubuntu0.1 is installed: the mutants under
# LIVE can be killed there only; on another host they survive, which says nothing about them.
W = ["test/library/test_s13gviz_wb.jl"]
# N runs over a stand-in of the libraries (no Graphviz needed, Linux with `cc`): it kills the LIVE rows on the runner too.
N = ["test/library/test_s13gviz_standin.jl"]
S = ["test/library/test_s13gviz_swipl.jl", "test/library/test_s13plt_graphviz.jl"] + N
H = ["test/test_home_tree.jl"]
TARGETS = W + S + H
F = "packages/graphviz/graphviz4pl.jl"
O = "packages/graphviz/graphviz_offsets.jl"


def m(id, old, new, targets=W + S, file=F):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


OFFSETS = [
    # W only: it has a readable record at the other offset, a real graph has not
    m("GV-O1 AGDATA at another offset", "const GV_OFF_AGOBJ_DATA = 16", "const GV_OFF_AGOBJ_DATA = 8", W, O),
    m("GV-O2 the label of a graph at another offset", "const GV_OFF_GD_LABEL = 24", "const GV_OFF_GD_LABEL = 16", file=O),
    m("GV-O3 the box of a graph at another offset", "const GV_OFF_GD_BB = 32", "const GV_OFF_GD_BB = 40", file=O),
    m("GV-O4 the place of a node at another offset", "const GV_OFF_ND_COORD = 32", "const GV_OFF_ND_COORD = 40", file=O),
    m("GV-O5 the splines at another offset", "const GV_OFF_ED_SPL = 16", "const GV_OFF_ED_SPL = 24", file=O),
    m("GV-O6 the label of an edge at another offset", "const GV_OFF_ED_LABEL = 120", "const GV_OFF_ED_LABEL = 128", file=O),
    m("GV-O7 the number of beziers at another offset", "const GV_OFF_SPLINES_SIZE = 8", "const GV_OFF_SPLINES_SIZE = 12", file=O),
    m("GV-O8 the number of points at another offset", "const GV_OFF_BEZIER_SIZE = 8", "const GV_OFF_BEZIER_SIZE = 20", file=O),
    m("GV-O9 sflag at eflag's offset", "const GV_OFF_BEZIER_SFLAG = 12", "const GV_OFF_BEZIER_SFLAG = 16", file=O),
    m("GV-O10 eflag at sflag's offset", "const GV_OFF_BEZIER_EFLAG = 16", "const GV_OFF_BEZIER_EFLAG = 12", file=O),
    m("GV-O11 the start at the end's offset", "const GV_OFF_BEZIER_SP = 24", "const GV_OFF_BEZIER_SP = 40", file=O),
    m("GV-O12 the end at the start's offset", "const GV_OFF_BEZIER_EP = 40", "const GV_OFF_BEZIER_EP = 24", file=O),
    m("GV-O13 the place of a label at another offset", "const GV_OFF_TEXTLABEL_POS = 72", "const GV_OFF_TEXTLABEL_POS = 56", file=O),
    m("GV-O14 set is the byte before it", "const GV_OFF_TEXTLABEL_SET = 105", "const GV_OFF_TEXTLABEL_SET = 104", file=O),
    m("GV-O15 y is x", "const GV_OFF_POINTF_Y = 8", "const GV_OFF_POINTF_Y = 0", file=O),
    m("GV-O16 the upper corner is the lower one", "const GV_OFF_BOXF_UR = 16", "const GV_OFF_BOXF_UR = 0", file=O),
    m("GV-O17 the points lie closer", "const GV_SIZEOF_POINTF = 16", "const GV_SIZEOF_POINTF = 8", file=O),
    m("GV-O18 the version is the package's number", 'const GV_VERSION = "2.43.0"', 'const GV_VERSION = "2.42.2"', file=O),
    m("GV-O19 the end mark of builtins is smaller", "const GV_SIZEOF_LT_SYMLIST = 16", "const GV_SIZEOF_LT_SYMLIST = 8", file=O),
]

WHITE = [
    m("GV-W1 every version is accepted", "version == GV_VERSION && date == GV_BUILD_DATE", "date == GV_BUILD_DATE"),
    m("GV-W2 every build date is accepted", "date == GV_BUILD_DATE && ptr_size", "ptr_size"),
    m("GV-W3 every pointer size is accepted", "ptr_size == GV_POINTER_SIZE &&\n", "true &&\n"),
    m("GV-W4 a refused version goes on", '(build date $date, $(8 * ptr_size) bits)"\n    )\n    return false',
      '(build date $date, $(8 * ptr_size) bits)"\n    )\n    return true'),
    m("GV-W5 only libgvc is looked for", "for soname in (gvc_name, cgraph_name)", "for soname in (gvc_name,)"),
    m("GV-W6 the missing library is not named", "needs the system library $soname: ", "needs a system library: "),
    m("GV-W7 a missing point is a point", "    set && return gv_unify_point(ld, t, p)\n", "    return gv_unify_point(ld, t, p)\n"),
    m("GV-W8 a label without a place has one", "gv_load(UInt8, lbl, GV_OFF_TEXTLABEL_SET) != 0", "true"),
    m("GV-W9 splines of size 0 are read", "gv_load(Cint, spl, GV_OFF_SPLINES_SIZE) > 0", "gv_load(Cint, spl, GV_OFF_SPLINES_SIZE) >= 0"),
    m("GV-W10 the last point is left out", "GV_OFF_BEZIER_SIZE)) - 1)", "GV_OFF_BEZIER_SIZE)) - 2)"),
    m("GV-W11 every point is the first", "gv_load_pointf(list, i * GV_SIZEOF_POINTF)", "gv_load_pointf(list, 0)"),
    m("GV-W12 a C string goes past its NUL", "push!(Vector{UInt8}(text[1:_c_strlen(text)]), 0x00)", "push!(Vector{UInt8}(text), 0x00)"),
    m("GV-W13 a message replaces the ones before", "    append!(gv_statics.msg_buf, gv_bytes(msg))\n",
      "    append!(empty!(gv_statics.msg_buf), gv_bytes(msg))\n"),
    m("GV-W14 the messages are never cleared", "    empty!(gv_statics.msg_buf)\n", ""),
    m("GV-W15 the error has another reason", "PL_UTF8_CHARS, codeunits(what)", "PL_UTF8_STRING, codeunits(what)"),
    m("GV-W16 the error's message is an atom", "PL_UTF8_STRING, gv_messages()", "PL_UTF8_CHARS, gv_messages()"),
    m("GV-W17 the directory is the file", "gv_dirname(unsafe_string(info[].dli_fname), '/')",
      "gv_dirname(unsafe_string(info[].dli_fname) * \"/\", '/')"),
    m("GV-W18 sub is left out of the path", 'string(dir, sub, "/", name)', 'string(dir, "/", name)'),
]

LIVE = [
    m("GV-L1 the layout record has another name", 'sg::Ptr{Cvoid}, "Agraphinfo_t"::Cstring', 'sg::Ptr{Cvoid}, "Agraphinfo"::Cstring', S),
    m("GV-L2 every subgraph is a cluster", 'length(name) >= 7 && view(name, 1:7) == b"cluster"', "length(name) >= 0", S),
    m("GV-L3 clusters in clusters are left out", "        gv_unify_clusters(ld, clusters, sg) || return false\n", "", S),
    m("GV-L4 an edge without an id has another", "id != C_NULL ? gv_bytes(id) : UInt8[]", 'id != C_NULL ? gv_bytes(id) : UInt8[0x6e]', S),
    m("GV-L5 the engine is not looked for", "    gv_ensure_engine(engine)                                    # gvLayout() reports if not\n", "", S),
    m("GV-L6 an earlier call's messages stay", "    gv_clear_messages()\n    gvc = gv_context()\n", "    gvc = gv_context()\n", W + S),
    m("GV-L7 a failed layout is a syntax error", 'graphviz_error(ld, engine, "layout")', 'graphviz_error(ld, engine, "syntax")', S),
    m("GV-L8 a plugin is tried again", "        p.tried && continue\n", "", W + S),
    m("GV-L9 the plugins are looked for beside libgvc only", '    h = gv_try_open(dir, "/graphviz", p.name)\n', "    h = C_NULL\n", S),
    m("GV-L10 an engine is there when a plugin was added", "gv_load_plugins() > 0 && return gv_has_engine(engine)", "gv_load_plugins() >= 0 && return true", S),
    m("GV-L11 code lists are not taken", "UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION | REP_UTF8)", "UInt32(CVT_ATOM | CVT_STRING | CVT_EXCEPTION | REP_UTF8)", W + S),
    m("GV-L12 the messages are an atom", "ld, Messages, Int(PL_STRING) | Int(REP_UTF8)", "ld, Messages, Int(PL_ATOM) | Int(REP_UTF8)", S),
    m("GV-L13 the list of engines stays open", "return PL_unify_nil(ld, tail) ? FTRUE : FFALSE", "return FTRUE", S),
    m("GV-L14 the names are not UTF-8", "Int(PL_ATOM) | Int(REP_UTF8), -1, s", "Int(PL_ATOM), -1, s", W + S),
]

HOME = [
    m("GV-H1 the home tree has no library(graphviz)", "    want[extgraphviz] = relpath(graphviz, dirname(extgraphviz))\n", "", H,
      "tools/build_home.jl"),
]

MUTANTS = OFFSETS + WHITE + LIVE + HOME
