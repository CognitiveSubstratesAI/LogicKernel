/* ORIGINAL: a STAND-IN of the Graphviz libraries for test_s13gviz_standin.jl; no text of Graphviz is in it and nothing here lays
 * a graph out.  The one file is compiled once and copied to the four names library(graphviz) opens (libgvc, libcgraph and the two
 * layout plugins), so each copy has its own state.  The graph is fixed; its structures have the offsets of
 * packages/graphviz/graphviz_offsets.jl, which the assertions below hold them to.
 */
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

typedef struct { double x, y; } point;
typedef struct { point LL, UR; } box;
typedef struct { char pad[72]; point pos; char pad2[105 - 88]; char set; } label;
typedef struct { point *list; int size; char pad[0]; int sflag; int eflag; point sp; point ep; } bezier;
typedef struct { bezier *list; int size; } splines;

typedef struct { char pad[24]; label *lbl; box bb; } graph_data;
typedef struct { char pad[32]; point coord; } node_data;
typedef struct { char pad[16]; splines *spl; char pad2[120 - 24]; label *lbl; } edge_data;

_Static_assert(offsetof(label, pos) == 72 && offsetof(label, set) == 105, "label");
_Static_assert(offsetof(bezier, size) == 8 && offsetof(bezier, sflag) == 12 && offsetof(bezier, eflag) == 16, "bezier");
_Static_assert(offsetof(bezier, sp) == 24 && offsetof(bezier, ep) == 40, "bezier ends");
_Static_assert(offsetof(splines, size) == 8, "splines");
_Static_assert(offsetof(graph_data, lbl) == 24 && offsetof(graph_data, bb) == 32, "graph data");
_Static_assert(offsetof(node_data, coord) == 32, "node data");
_Static_assert(offsetof(edge_data, spl) == 16 && offsetof(edge_data, lbl) == 120, "edge data");

/* a graph, node or edge: the layout record lies 16 bytes in; `first` is the first subgraph, node or out edge */
typedef struct obj {
    char pad[16];
    void *data;
    const char *name;                   /* of an edge: its `id` attribute, NULL when it has none */
    struct obj *first;
    struct obj *next;
} obj;
_Static_assert(offsetof(obj, data) == 16, "obj");

static label outer_label = { .pos = { 7, 8 }, .set = 1 };
static label edge_label = { .pos = { 5, 6 }, .set = 1 };
static point edge_points[] = { { 1, 2 }, { 3, 4 } };
static bezier edge_bezier = { .list = edge_points, .size = 2, .sflag = 1, .eflag = 0, .sp = { 0.5, 0.5 }, .ep = { 9, 9 } };
static splines edge_splines = { .list = &edge_bezier, .size = 1 };

static graph_data root_data = { .bb = { { 0, 0 }, { 100, 200 } } };
static graph_data outer_data = { .lbl = &outer_label, .bb = { { 0, 0 }, { 50, 60 } } };
static graph_data inner_data = { .bb = { { 1, 1 }, { 9, 9 } } };
static graph_data plain_data = { .bb = { { 2, 2 }, { 3, 3 } } };
static node_data a_data = { .coord = { 10, 20 } }, b_data = { .coord = { 30, 40 } };
static edge_data e1_data = { .spl = &edge_splines, .lbl = &edge_label }, e2_data;

/* a cluster in a cluster, then a subgraph that is no cluster */
static obj inner = { .data = &inner_data, .name = "cluster_inner" };
static obj plain = { .data = &plain_data, .name = "plain" };
static obj outer = { .data = &outer_data, .name = "cluster_outer", .first = &inner, .next = &plain };
static obj e2 = { .data = &e2_data };
static obj e1 = { .data = &e1_data, .name = "e1", .next = &e2 };
static obj node_b = { .data = &b_data, .name = "b" };
static obj node_a = { .data = &a_data, .name = "a", .first = &e1, .next = &node_b };
static obj root = { .data = &root_data, .name = "g", .first = &outer };

/* ---- libcgraph ---- */
typedef int (*errf)(char *);
static errf report;

errf agseterrf(errf f) { errf old = report; report = f; return old; }

obj *agmemread(const char *dot)
{
    static char warning[] = "Warning: stand-in graph\n";
    if (strncmp(dot, "digraph", 7) != 0)
        return NULL;
    if (report)
        report(warning);
    return &root;
}

obj *agfstsubg(obj *g) { return g->first; }
obj *agnxtsubg(obj *g) { return g->next; }
const char *agnameof(obj *o) { return o->name; }
void *aggetrec(obj *o, const char *name, int mtf) { (void)mtf; return strcmp(name, "Agraphinfo_t") == 0 ? o->data : NULL; }
obj *agfstnode(obj *g) { (void)g; return &node_a; }
obj *agnxtnode(obj *g, obj *n) { (void)g; return n->next; }
obj *agfstout(obj *g, obj *n) { (void)g; return n->first; }
obj *agnxtout(obj *g, obj *e) { (void)g; return e->next; }
const char *agget(obj *o, const char *attr) { return strcmp(attr, "id") == 0 ? o->name : NULL; }
int agclose(obj *g) { (void)g; return 0; }

/* ---- the plugins: one engine each ---- */
typedef struct { const char *engine; } library;
library gvplugin_dot_layout_LTX_library = { "dot" };
library gvplugin_neato_layout_LTX_library = { "neato" };

/* ---- libgvc ---- */
static const char *engines[8];
static int nengines;
static int context;

void *gvContext(void) { return &context; }
void *gvContextPlugins(const void *builtins, int demand) { (void)builtins; (void)demand; return &context; }
void gvAddLibrary(void *gvc, library *lib) { (void)gvc; if (nengines < 8) engines[nengines++] = lib->engine; }
char *gvcVersion(void *gvc) { (void)gvc; return "2.43.0"; }
char *gvcBuildDate(void *gvc) { (void)gvc; return "0"; }

char **gvPluginList(void *gvc, const char *kind, int *count, char *str)
{
    (void)gvc; (void)str;
    *count = 0;
    if (strcmp(kind, "layout") != 0 || nengines == 0)
        return NULL;
    char **list = malloc(nengines * sizeof *list);
    for (int i = 0; i < nengines; i++)
        list[i] = strdup(engines[i]);
    *count = nengines;
    return list;
}

/* `neato` is listed and lays nothing out: the engine whose layout fails */
int gvLayout(void *gvc, obj *g, const char *engine)
{
    (void)gvc; (void)g;
    for (int i = 0; i < nengines; i++)
        if (strcmp(engines[i], engine) == 0)
            return strcmp(engine, "neato") == 0 ? -1 : 0;
    return -1;
}

int gvFreeLayout(void *gvc, obj *g) { (void)gvc; (void)g; return 0; }
