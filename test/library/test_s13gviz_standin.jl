# ORIGINAL: S13R1110H — library(graphviz) over a STAND-IN of the Graphviz libraries (s13gviz_standin.c), so that the rows run
# where no Graphviz is; no swipl-devel counterpart. A child process opens the stand-in (LD_LIBRARY_PATH), so that nothing of it
# stays loaded in this one. swipl has no Graphviz on the hosts that run this: the expected answers are read from upstream's
# packages/graphviz/graphviz4pl.c (@ c44e7eaba592) over the stand-in's fixed graph.
using Test
include(joinpath(@__DIR__, "..", "child_run.jl"))

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones

const _GVC_CC = Sys.which("cc")
const _GVC_SO = (
    "libgvc.so.6", "libcgraph.so.6",
    joinpath("graphviz", "libgvplugin_dot_layout.so.6"),     # one plugin below the directory of libgvc, one in it
    "libgvplugin_neato_layout.so.6"
)

# `t(Name, Text)`: the row's answer as writeq text; an error as its formal term
const _GVC_PROGRAM = raw"""
:- use_module(library(graphviz)).

r(G, Out, R) :- catch(( call(G) -> R = Out ; R = no ), error(R, _), true).
w(G, Out, L) :- r(G, Out, R), format(atom(L), "~q", [R]).

t(layout, L) :- w(graphviz_layout_dot(dot, "digraph g {}", X, M), X-M, L).
t(codes, L) :- atom_codes('digraph g {}', Cs), w(graphviz_layout_dot(dot, Cs, _, M), M, L).
t(unknown, L) :- w(graphviz_engine(nosuch), yes, L).
t(known, L) :- w(graphviz_engine(neato), yes, L).
t(list, L) :- graphviz:engines(E), ( is_list(E) -> format(atom(L), "~q", [E]) ; L = open ).
t(failed, L) :- w(graphviz_layout_dot(neato, "digraph g {}", _, _), yes, L).
t(syntax, L) :- w(graphviz_layout_dot(dot, "nonsense", _, _), yes, L).
"""

# the rows in the order they are asked: `layout` first, when no plugin is loaded yet, `unknown` before `known`
const _GVC_ROWS = [
    "layout" => string(
        "layout(bb(0.0,0.0,100.0,200.0),",
        "[node(a,point(10.0,20.0)),node(b,point(30.0,40.0))],",
        "[edge(e1,route([point(1.0,2.0),point(3.0,4.0)],point(0.5,0.5),none,point(5.0,6.0))),",
        "edge('',route([],none,none,none))],",
        "[cluster(cluster_outer,bb(0.0,0.0,50.0,60.0),point(7.0,8.0)),",
        "cluster(cluster_inner,bb(1.0,1.0,9.0,9.0),none)])",
        "-\"Warning: stand-in graph\\n\""
    ),
    "codes" => "\"Warning: stand-in graph\\n\"",
    "unknown" => "no",
    "known" => "yes",
    "list" => "[dot,neato]",
    "failed" => "graphviz(neato,layout,\"Warning: stand-in graph\\n\")",
    "syntax" => "graphviz(dot,syntax,\"\")"
]

@testset "S13GVIZ: library(graphviz) over a stand-in of the Graphviz libraries == upstream's C" begin
    @test length(_GVC_ROWS) == 7
    if !Sys.islinux() || _GVC_CC === nothing
        @test_skip "the stand-in is built by `cc` as shared objects with Linux's names"
    else
        dir = realpath(mktempdir())
        mkdir(joinpath(dir, "graphviz"))
        first_so = joinpath(dir, _GVC_SO[1])
        src = joinpath(@__DIR__, "s13gviz_standin.c")
        run(`$(_GVC_CC) -shared -fPIC -o $first_so $src`)
        for name in _GVC_SO[2:end]
            cp(first_so, joinpath(dir, name))
        end
        program = joinpath(dir, "standin.pl")
        write(program, _GVC_PROGRAM)
        child = joinpath(@__DIR__, "s13gviz_standin_child.jl")
        names = first.(_GVC_ROWS)
        path = get(ENV, "LD_LIBRARY_PATH", "")
        cmd = addenv(
            `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$(Base.active_project()) $child $program $names`,
            "LD_LIBRARY_PATH" => isempty(path) ? dir : string(dir, ":", path),
            "LOGICKERNEL_TERM" => "reference"       # the C is the same for each term type: no second kernel is compiled
        )
        got = split(chomp(lk_read_child("test_s13gviz_standin", cmd)), '\n')
        want = ["$n $a" for (n, a) in _GVC_ROWS]
        for i in 1:max(length(got), length(want))
            g, w = get(got, i, "(none)"), get(want, i, "(none)")
            g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
        end
        @test got == want
    end
end
