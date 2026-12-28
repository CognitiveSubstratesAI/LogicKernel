# ORIGINAL: the offsets of the Graphviz structures graphviz4pl.c reads through the macros of Graphviz's <types.h> (S13GVIZ).
# GENERATED, not written by hand: the output of a C program of `offsetof` and `sizeof` over the headers of ONE version, Ubuntu's
# package libgraphviz-dev 2.42.2-9ubuntu0.1 (amd64). Checked a second way, against values the library itself writes. No text of
# Graphviz is copied here. `install_graphviz4pl` (graphviz4pl.jl) refuses a library that does not name the version below.

"The Ubuntu package version the offsets belong to."
const GV_PACKAGE = "2.42.2-9ubuntu0.1"
"What that version's `gvcVersion()` answers (its headers' PACKAGE_VERSION; the package's own number differs)."
const GV_VERSION = "2.43.0"
"What its `gvcBuildDate()` answers."
const GV_BUILD_DATE = "0"
"The size of a pointer the offsets were made with."
const GV_POINTER_SIZE = 8

const GV_OFF_AGOBJ_DATA = 16               # Agobj_t.data, the record AGDATA() gives
const GV_OFF_GD_LABEL = 24                 # Agraphinfo_t.label
const GV_OFF_GD_BB = 32                    # Agraphinfo_t.bb
const GV_OFF_ND_COORD = 32                 # Agnodeinfo_t.coord
const GV_OFF_ED_SPL = 16                   # Agedgeinfo_t.spl
const GV_OFF_ED_LABEL = 120                # Agedgeinfo_t.label
const GV_OFF_SPLINES_LIST = 0              # splines.list
const GV_OFF_SPLINES_SIZE = 8              # splines.size, an int
const GV_OFF_BEZIER_LIST = 0               # bezier.list
const GV_OFF_BEZIER_SIZE = 8               # bezier.size, an int
const GV_OFF_BEZIER_SFLAG = 12             # bezier.sflag, an int
const GV_OFF_BEZIER_EFLAG = 16             # bezier.eflag, an int
const GV_OFF_BEZIER_SP = 24                # bezier.sp
const GV_OFF_BEZIER_EP = 40                # bezier.ep
const GV_OFF_TEXTLABEL_POS = 72            # textlabel_t.pos
const GV_OFF_TEXTLABEL_SET = 105           # textlabel_t.set, one byte
const GV_OFF_POINTF_X = 0                  # pointf.x, a double
const GV_OFF_POINTF_Y = 8                  # pointf.y, a double
const GV_OFF_BOXF_LL = 0                   # boxf.LL
const GV_OFF_BOXF_UR = 16                  # boxf.UR
const GV_SIZEOF_POINTF = 16                # sizeof(pointf)
const GV_SIZEOF_LT_SYMLIST = 16            # sizeof(lt_symlist_t)
