# ORIGINAL: the documentation of the home (S13MAN, audit D-1757) — upstream builds it with CMake, this script runs the same programs without it.
# tools/build_doc.jl — makes build/doc from the sources of the manual, and the link home/doc to it:
#
#     julia tools/build_doc.jl [option ...] [name ...]
#
#     name            build only these: a package (`table`, `http`, ...) or `man`, the reference manual. Default: all of them
#     --swipl=PROG    the swipl that does it (default: bin/swipl of this repository)
#     --out=DIR       the documentation (default: build/doc). DIR.work holds the generated .tex files
#     --source=DIR    a git checkout of swipl-devel to read man/ and packages/ from (default: LOGICKERNEL_UPSTREAM_SWIPL_DEVEL)
#     --each          one process per step, as upstream's build does it (default: the .tex steps of one name share one process)
#     --no-index      do not write manindex.db
#     --no-link       do not make the link home/doc (tools/build_home.jl makes it)
#     --list          print the steps, run nothing
#
# NO SOURCE OF A MANUAL IS IN THIS REPOSITORY. swipl-devel's man/ is under the Creative Commons Attribution-ShareAlike 3.0 licence
# (man/main.plx:101-108) and this repository under BSD: ShareAlike binds every changed copy to its own licence, and the kernel needs
# none of these files at run time (help/1 reads the BUILT manual from the home). So this script reads man/ and the packages' manual
# sources, and the programs doc2tex.pl, pldoc2tex.pl, select.pl and latex2html, from a checkout of upstream: the files of the pin
# (`git archive`, a package at the commit the pin names), so a checkout that stands at another commit is no fault. Never commit one of
# these files (test/test_vendored_packages.jl fails on it; docs/architecture.md, "What is not in this repository, and why").
#
# What it makes, as `make doc` does with BUILD_PDF_DOCUMENTATION=OFF: doc/Manual/*.html, doc/packages/*.html and doc/manindex.db, which
# library(help), library(explain) and the PlDoc server read (packages/pldoc/man_index.pl). No TeX program takes part: latex2html is a
# Prolog program (packages/ltx2htm), and the bibliographies come from upstream's gen/*.bbl files, as in upstream's own build without the PDF.
#
# THE STEPS are those of man/CMakeLists.txt and packages/cmake/PackageDoc.cmake at the pin of tools/SWIPL_VERSION:
#     x.plx -> x.tex                      man/doc2tex.pl
#     library(x) or x.md -> x.tex         man/pldoc2tex.pl (PlDoc's LaTeX back end)
#     main.plx -> SWI-Prolog-<v>.plx      man/select.pl
#     all .tex and .bbl -> HTML           library/ext/ltx2htm/latex2html.pl
# TIME, measured with this kernel: `man` 12 minutes, a package 3 to 4, nearly all of it the start of a process and loading PlDoc.
# The generated files are the manual under its own licence (NOTICE): they are built on the machine that reads them and never committed.
include("build_home.jl")

const _BD_ROOT = dirname(@__DIR__)

# --- upstream's sources -------------------------------------------------------------------------------------------------------------

const _BD_URL = "https://github.com/SWI-Prolog/swipl-devel"

"The commit of tools/SWIPL_VERSION."
doc_pin()::String = _bd_version_line("commit")

"The value of `key:` in tools/SWIPL_VERSION."
function _bd_version_line(key::String)::String
    for l in eachline(joinpath(_BD_ROOT, "tools", "SWIPL_VERSION"))
        startswith(l, key * ":") && return String(strip(l[(length(key) + 2):end]))
    end
    return error("build_doc: no $key: in tools/SWIPL_VERSION")
end

_bd_has_commit(dir::String, commit::String)::Bool =
    success(pipeline(`git -C $dir cat-file -e $commit^\{commit\}`; stderr=devnull))

function _bd_archive(dir::String, commit::String, paths::Vector{String}, dest::String)
    mkpath(dest)
    run(pipeline(`git -C $dir archive $commit -- $paths`, `tar -x -f - -C $dest`))
    return nothing
end

"""
Write man/ and packages/<p> (each of `packages`) of the pin, taken from the git checkout `source`, below `dest`. A package is a
submodule: its files are those of the commit the pin names. What the checkout has not ends with the git commands that fetch it.
"""
function doc_upstream(source::String, packages::Vector{String}, dest::String)::Nothing
    pin = doc_pin()
    isempty(source) && error(
        "build_doc: no swipl-devel checkout: give --source=DIR or set LOGICKERNEL_UPSTREAM_SWIPL_DEVEL. To make one:\n" *
        "  git clone $_BD_URL DIR\n  git -C DIR checkout $pin\n  git -C DIR submodule update --init"
    )
    ispath(joinpath(source, ".git")) || error(
        "build_doc: $source is not a git checkout. To make one:\n" *
        "  git clone $_BD_URL $source\n  git -C $source checkout $pin\n  git -C $source submodule update --init"
    )
    _bd_has_commit(source, pin) || error(
        "build_doc: $source has not the commit of the pin. Fetch it:\n  git -C $source fetch origin $pin"
    )
    subs = Tuple{String, String}[]
    missing_ = String[]
    for p in packages
        path = "packages/" * p
        entry = split(readchomp(`git -C $source ls-tree $pin $path`))
        length(entry) >= 3 && entry[2] == "commit" ||
            error("build_doc: $path is not a submodule of $pin in $source")
        commit = String(entry[3])
        sub = joinpath(source, "packages", p)
        if !ispath(joinpath(sub, ".git"))
            push!(
                missing_,
                "git -C $source submodule update --init $path",
                "git -C $sub fetch origin $commit"
            )
        elseif !_bd_has_commit(sub, commit)
            push!(missing_, "git -C $sub fetch origin $commit")
        end
        push!(subs, (p, commit))
    end
    isempty(missing_) || error(
        "build_doc: $source has not every package commit of the pin. Fetch them:\n  " *
        join(missing_, "\n  ")
    )
    rm(dest; recursive=true, force=true)
    _bd_archive(source, pin, ["man"], dest)
    for (p, commit) in subs
        _bd_archive(
            joinpath(source, "packages", p), commit, ["."], joinpath(dest, "packages", p)
        )
    end
    return nothing
end

"One command of the build: run `prog` with `args` in the directory `dir` of the work tree; it writes `out`."
struct DocStep
    dir::String                                         # relative to the work tree
    prog::Symbol                                        # :doc2tex, :pldoc2tex, :select, :latex2html, :copy
    args::Vector{String}
    out::String                                         # relative to dir
end

"What a name of the command line builds: its steps and the files it installs, `from => to` (work tree, documentation)."
struct DocPart
    name::String
    steps::Vector{DocStep}
    install::Vector{Pair{String, String}}
end

"Where the build reads and writes."
struct DocTree
    man::String                                         # upstream's man/
    packages::String                                    # upstream's packages/
    work::String
    out::String
end

# --- man/CMakeLists.txt -------------------------------------------------------------------------------------------------------------

# DOC_CORE and DOC_LIB: the .plx files of the reference manual (man/CMakeLists.txt:16-37)
const _BD_CORE = split(
    """abstract intro overview builtin module foreign wasm runtime hack summary xpce glossary ide license threads
       engines streams attvar chr xref bit64 dialect extensions ssu tabling packs profile"""
)
const _BD_LIB = split(
    "assoc broadcast clpb clpfd clpqr library libsummary nbset pio predicateoptions record registry simplex"
)
# FIGS (:24)
const _BD_FIGS = ("broadcast", "by-sa", "profnode", "swipl", "xrefchatdep", "xrefchatfile")
# libsdoc(...) (:196-210): lib/<x without _>.tex from library(x)
const _BD_LIBSDOC = split(
    """apply dicts error url pairs option optparse ordsets aggregate charsio debug csv lists check random
varnumbers writef quasi_quotations solution_sequences iostream persistency yall settings occurs ansi_term readutil prolog_xref
intercept prolog_jiti tables listing strings terms ugraphs portray_text increval prolog_debug prolog_trace rbtrees statistics heaps
fastrw gensym www_browser macros prolog_versions prolog_coverage exceptions tableutil shell thread_pool thread rwlocks
threadutil"""
)
# the other pldoc(tex input options) lines (:211-258): .tex file, input, options, has a .pl among its inputs (then --summaries)
const _BD_PLDOC = (
    ("lib/shlib.tex", "library(shlib)", ["--subsection"], true),
    ("lib/pureinput.tex", "library(pure_input)", ["--subsection"], true),
    ("lib/explain.tex", "library(explain)", ["--subsection"], true),
    ("lib/prologpack.tex", "library(prolog_pack)", ["--section"], true),
    ("lib/assoclib.tex", "lib/assoclib.md", ["--lib=assoc", "--module=assoc"], true),
    ("lib/clpblib.tex", "lib/clpblib.md", ["--lib=clpb", "--module=clpb"], true),
    ("textdebugger.tex", "textdebugger.md", String[], false),
    ("lib/clpfdlib.tex", "lib/clpfdlib.md", ["--lib=clpfd", "--module=clpfd"], true),
    (
        "lib/simplexlib.tex",
        "lib/simplexlib.md",
        ["--lib=simplex", "--module=simplex"],
        true
    ),
    ("lib/predopts.tex", "lib/predopts.txt", ["--lib=predicate_options"], true),
    ("lib/help.tex", "library(help)", ["--subsection"], true),
    ("lib/main.tex", "library(main)", String[], true),
    ("lib/dcgbasics.tex", "library(dcg/basics)", String[], true),
    ("lib/dcghighorder.tex", "library(dcg/high_order)", String[], true),
    ("libprofile.tex", "library(prolog_profile)", ["--subsection"], false)
)

"The version of tools/SWIPL_VERSION, which names the main file of the manual."
function doc_version()::String
    return _bd_version_line("version")
end

_bd_copy(dir::String, from::String, to::String)::DocStep = DocStep(dir, :copy, [from], to)

"The steps of the reference manual (man/CMakeLists.txt)."
function man_part(t::DocTree)::DocPart
    steps = DocStep[]
    plx(f) = push!(
        steps,
        DocStep("man", :doc2tex, [joinpath(t.man, f * ".plx"), f * ".tex"], f * ".tex")
    )
    function pldoc(tex, input, options, haspl)
        args = ["--source=" * t.man, "--out=" * tex]
        append!(args, options)
        haspl && push!(args, "--summaries")
        push!(args, input)
        push!(steps, DocStep("man", :pldoc2tex, args, tex))
    end
    foreach(f -> plx(String(f)), _BD_CORE)
    for l in _BD_LIBSDOC
        pldoc("lib/" * replace(l, "_" => "") * ".tex", "library($l)", String[], true)
    end
    for (tex, input, options, haspl) in _BD_PLDOC
        pldoc(tex, input, options, haspl)
    end
    foreach(f -> plx("lib/" * f), _BD_LIB)
    doc = "SWI-Prolog-" * doc_version()
    push!(
        steps, DocStep("man", :select, ["PDF", joinpath(t.man, "main.plx")], doc * ".plx")
    )
    push!(steps, DocStep("man", :doc2tex, [doc * ".plx", doc * ".tex"], doc * ".tex"))
    push!(steps, _bd_copy("man", joinpath(t.man, "gen", "swipl.bbl"), doc * ".bbl"))
    for f in _BD_FIGS, ext in (".pdf", ".png")
        from = joinpath(t.man, "figs", f * ext)
        isfile(from) && push!(steps, _bd_copy("man", from, "figs/" * f * ext))
    end
    push!(
        steps,
        DocStep(
            "man", :latex2html, ["--quiet", "--texinputs=lib::", doc], "Manual/index.html"
        )
    )
    return DocPart("man", steps, ["man/Manual" => "Manual"])
end

# --- packages/cmake/PackageDoc.cmake ------------------------------------------------------------------------------------------------

"One input of a package's manual: a .plx, .pl or .md file, the .tex it gives (\"\": by the file's name) and the options of pldoc2tex.pl."
struct DocInput
    file::String
    tex::String
    options::Vector{String}
    library::String                                     # "": library(<subdir>/<base>), or the .md file itself
end
_bd_in(file::String, options::String...)::DocInput = DocInput(file, "", [options...], "")
_bd_to(file::String, tex::String, options::String...)::DocInput =
    DocInput(file, tex, [options...], "")
_bd_all(level::String, files::AbstractString)::Vector{DocInput} =
    [_bd_in(String(f), level) for f in split(files)]

"The pkg_doc(...) call of one package."
struct DocPackage
    dir::String                                         # packages/<dir>
    name::String                                        # <name>.plx, <name>.html
    libsubdir::String
    inputs::Vector{DocInput}
    images::Vector{String}
end
DocPackage(name::String, inputs::Vector{DocInput}=DocInput[]) =
    DocPackage(name, name, "", inputs, String[])

const _BD_S = "--section"
const _BD_SS = "--subsection"
const _BD_SSS = "--subsubsection"

# the pkg_doc(...) call of each packages/*/CMakeLists.txt
const _BD_PACKAGES = [
    DocPackage("archive", [_bd_to("archive.pl", "archive4pl.tex")]),
    DocPackage("bdb", "bdb4pl", "", [_bd_in("bdb.pl")], String[]),
    DocPackage(
        "clib",
        _bd_in.([
            "process.pl",
            "desktop.pl",
            "uri.pl",
            "filesex.pl",
            "uid.pl",
            "udp_broadcast.pl",
            "uuid.pl",
            "unix.pl",
            "syslog.pl",
            "socket.pl",
            "prolog_stream.pl",
            "md5.pl",
            "hash_stream.pl",
            "time.pl"
        ])
    ),
    DocPackage("cpp", "pl2cpp", "", DocInput[], String[]),
    DocPackage("cql", [DocInput("cql.pl", "cqldoc.tex", String[], "library('cql/cql')")]),
    DocPackage("graphviz", [_bd_to("graphviz.pl", "libgraphviz.tex", _BD_S)]),
    DocPackage(
        "http",
        "http",
        "http",
        [
            _bd_in("post.md", "--lib=http/html_write");
            _bd_all(_BD_S, "websocket.pl hub.pl sse.pl");
            _bd_all(
                _BD_SS,
                """js_write.pl http_path.pl html_head.pl http_open.pl mimepack.pl http_client.pl http_header.pl http_log.pl
             http_dispatch.pl http_dirindex.pl http_digest.pl http_session.pl http_openid.pl http_dyn_workers.pl http_pwp.pl
             http_files.pl http_cors.pl http_authenticate.pl http_host.pl http_server_health.pl htmx.pl"""
            );
            _bd_in("http_unix_daemon.pl", _BD_SSS)
        ],
        String[]
    ),
    DocPackage("jpl", [_bd_to("jpl.pl", "jpldoc.tex", _BD_SS)]),
    DocPackage("json", [_bd_in("jsonmd.md")]),
    DocPackage("libedit", [_bd_in("editline.pl", _BD_S)]),
    DocPackage(
        "mqi", [_bd_in("mqi_overview.md", _BD_S), _bd_to("mqi.pl", "mqipl.tex", _BD_S)]
    ),
    DocPackage("nlp", _bd_all(_BD_S, "snowball.pl isub.pl")),
    DocPackage("odbc"),
    DocPackage("paxos", [_bd_to("paxos.pl", "libpaxos.tex", _BD_S)]),
    DocPackage("pcre", [_bd_to("pcre.pl", "pcre4pl.tex", _BD_S)]),
    DocPackage(
        "pengines",
        "pengines",
        "",
        [
            _bd_to("pendoc.md", "pendoc.tex"),
            _bd_to("pengines.pl", "penlib.tex", _BD_SS),
            _bd_to("term_to_json.pl", "termtojson.tex", _BD_SS)
        ],
        ["pltpsynch.png", "penarch.png", "pltpruncolour.png"]
    ),
    DocPackage(
        "pldoc", [_bd_in("latex.md", "--lib=doc_latex"), _bd_in("doc_files.pl", _BD_SS)]
    ),
    DocPackage("plunit"),
    DocPackage(
        "protobufs",
        [
            _bd_in("protobufs_overview.md", _BD_S),
            _bd_to("protobufs.pl", "protobufspl.tex", _BD_S)
        ]
    ),
    DocPackage("RDF", "rdf2pl", "", DocInput[], String[]),
    DocPackage(
        "redis",
        [
            _bd_all(_BD_S, "overview.md redis_streams.pl");
            _bd_to("redis.pl", "libredis.tex", _BD_S)
        ]
    ),
    DocPackage(
        "semweb",
        "semweb",
        "semweb",
        [
            _bd_in("rdflib.plx");
            _bd_all(
                _BD_S,
                "turtle.pl rdfa.pl rdf_ntriples.pl rdf_compare.pl rdf_portray.pl sparql_client.pl"
            );
            _bd_all(_BD_SS, "rdf_cache.pl rdf11_containers.pl");
            _bd_to("doc/rdfdb.md", "rdfdb.tex", _BD_SS, "--rdfdb");
            _bd_to("doc/rdf11.md", "rdf11.tex", _BD_SS, "--rdf11")
        ],
        String[]
    ),
    DocPackage(
        "sgml", [_bd_all(_BD_S, "xpath.pl pwp.pl"); _bd_in("c14n2.pl", _BD_SS)]
    ),
    DocPackage(
        "ssl",
        [
            _bd_in("crypto.plx");
            _bd_to("ssl.pl", "ssllib.tex", _BD_S);
            _bd_in("cryptolib.md", _BD_S, "--lib=crypto", "--module=crypto");
            _bd_all(_BD_SS, "saml.pl xmldsig.pl xmlenc.pl")
        ]
    ),
    DocPackage("stomp", [_bd_to("stomp.pl", "libstomp.tex", _BD_S)]),
    DocPackage("sweep"),
    DocPackage("swipy", "janus", "", [_bd_to("janus/janus.pl", "libjanus.tex")], String[]),
    DocPackage("table"),
    DocPackage(
        "tipc",
        "tipc",
        "tipc",
        [
            _bd_in("tipc_overview.md", _BD_S);
            _bd_all(_BD_SS, "tipc_broadcast.pl tipc_paxos.pl tipc_linda.pl");
            _bd_to("tipc.pl", "tipcpl.tex", _BD_SS)
        ],
        String[]
    ),
    DocPackage("utf8proc", _bd_all(_BD_S, "unicode.pl unicode_security.pl uniname.pl")),
    DocPackage("yaml", [_bd_to("yaml.pl", "libyaml.tex", _BD_S)]),
    DocPackage("zlib")
]

"The steps of one package's manual (pkg_doc of packages/cmake/PackageDoc.cmake)."
function package_part(t::DocTree, p::DocPackage)::DocPart
    src = joinpath(t.packages, p.dir)
    dir = "packages/" * p.dir
    steps = DocStep[]
    plx(f) = push!(
        steps,
        DocStep(dir, :doc2tex, [joinpath(src, f * ".plx"), f * ".tex"], f * ".tex")
    )
    for i in p.inputs
        base, ext = splitext(i.file)
        if ext == ".plx"
            plx(base)
            continue
        end
        tex = isempty(i.tex) ? replace(base, "_" => "") * ".tex" : i.tex
        lib = if !isempty(i.library)
            i.library
        elseif ext == ".md"
            joinpath(src, i.file)
        elseif isempty(p.libsubdir)
            "library('$(basename(base))')"
        else
            "library('$(p.libsubdir)/$(basename(base))')"
        end
        push!(steps, DocStep(dir, :pldoc2tex, ["--out=" * tex; i.options; lib], tex))
    end
    bbl = joinpath(src, "gen", p.name * ".bbl")
    isfile(bbl) && push!(steps, _bd_copy(dir, bbl, p.name * ".bbl"))
    plx(p.name)
    push!(steps, DocStep(dir, :latex2html, ["--quiet", p.name], p.name * ".html"))
    install = Pair{String, String}[
        "$dir/$(p.name).html" => "packages/$(p.name).html"
    ]
    for f in p.images
        push!(steps, _bd_copy(dir, joinpath(src, f), f))
        push!(install, "$dir/$f" => "packages/$f")
    end
    return DocPart(p.dir, steps, install)
end

"The package of `dir`."
_bd_package(dir::AbstractString)::DocPackage = only(p for p in _BD_PACKAGES if p.dir == dir)

"Everything there is to build, the reference manual first."
doc_parts(t::DocTree)::Vector{DocPart} =
    [man_part(t); [package_part(t, p) for p in _BD_PACKAGES]]

# --- running ------------------------------------------------------------------------------------------------------------------------

"The program file of a step."
function doc_program(t::DocTree, prog::Symbol)::String
    prog === :latex2html && return joinpath(t.packages, "ltx2htm", "latex2html.pl")
    return joinpath(t.man, String(prog) * ".pl")
end

"The command of one step; `swipl` is the program with its options."
function doc_command(t::DocTree, swipl::Cmd, s::DocStep)::Cmd
    file = doc_program(t, s.prog)
    sep = s.prog in (:pldoc2tex, :latex2html) ? `--` : ``
    return Cmd(
        `$swipl -f none --no-packs $file $sep $(s.args)`; dir=joinpath(t.work, s.dir)
    )
end

"Run one step in a process of its own; true when it ended well and its file is there."
function run_step(t::DocTree, swipl::Cmd, s::DocStep)::Bool
    dir = joinpath(t.work, s.dir)
    out = joinpath(dir, s.out)
    mkpath(dirname(out))
    if s.prog === :copy
        cp(only(s.args), out; force=true)
        return true
    end
    cmd = doc_command(t, swipl, s)
    s.prog === :select && (cmd = pipeline(cmd; stdout=out))
    return success(pipeline(cmd; stderr=stderr, stdin=devnull)) && isfile(out)
end

# These steps never share a process: their text depends on what is loaded beside the library they document. rdf_db and rdf11 export
# the same names, and threadutil's text names a flag that library(prolog_stack) makes. All other steps give the same file either way
# (measured with swipl 11.1.0, 221 steps), but for the order of the predicates of library(semweb/turtle), which is the order of the
# module's export table: swipl gives one order in a saved state and another one without it.
const _BD_ALONE = ("lib/threadutil.tex", "rdf11.tex", "rdfdb.tex")

"A Prolog text for `s`, quoted as an atom."
_bd_atom(s::String)::String = "'" * replace(s, "\\" => "\\\\", "'" => "\\'") * "'"

"""
Run the doc2tex and pldoc2tex steps of one part in one process, in their order: the goals the two programs run for one command line
(`doc2tex:main/1`, `pltotex:main/1`), one after the other. A step that fails or raises does not stop the next one.
"""
function run_shared(t::DocTree, swipl::Cmd, steps::Vector{DocStep})::Nothing
    isempty(steps) && return nothing
    foreach(s -> mkpath(dirname(joinpath(t.work, s.dir, s.out))), steps)
    dir = joinpath(t.work, first(steps).dir)
    file = joinpath(dir, "steps.pl")
    open(file, "w") do io
        println(io, "% written by tools/build_doc.jl: the .tex steps of this directory")
        for prog in unique!([s.prog for s in steps])
            println(io, ":- use_module(", _bd_atom(doc_program(t, prog)), ", []).")
        end
        println(io, "step(G) :- catch(G, E, (print_message(error, E), fail)), !.")
        println(io, "step(G) :- format(user_error, 'build_doc: step failed: ~q~n', [G]).")
        println(io, "steps :-")
        for s in steps
            args = "[" * join(_bd_atom.(s.args), ", ") * "]"
            m = s.prog === :doc2tex ? "doc2tex" : "pltotex"
            println(io, "    step(", m, ":main(", args, ")),")
        end
        println(io, "    true.")
    end
    run(ignorestatus(Cmd(`$swipl -f none --no-packs -g steps -g halt $file`; dir)))      # halt: doc2tex.pl names a main goal
    return nothing
end

"Build one part; returns the steps whose file is not there."
function build_part(t::DocTree, swipl::Cmd, p::DocPart; each::Bool=false)::Vector{DocStep}
    for s in p.steps
        rm(joinpath(t.work, s.dir, s.out); force=true)
    end
    shared = each ? DocStep[] : filter(s -> s.prog in (:doc2tex, :pldoc2tex), p.steps)
    # the main file of the manual is made by select.pl first: its own doc2tex step stays a process of its own
    filter!(
        s -> s.prog === :pldoc2tex ? !(s.out in _BD_ALONE) : isabspath(first(s.args)),
        shared
    )
    run_shared(t, swipl, shared)
    bad = DocStep[]
    for s in p.steps
        ok = s in shared ? isfile(joinpath(t.work, s.dir, s.out)) : run_step(t, swipl, s)
        ok || push!(bad, s)
    end
    for (from, to) in p.install
        f = joinpath(t.work, from)
        ispath(f) || continue
        mkpath(dirname(joinpath(t.out, to)))
        cp(f, joinpath(t.out, to); force=true)
    end
    return bad
end

"The options and names of the command line."
function doc_main(argv::Vector{String})::Int
    swipl = joinpath(_BD_ROOT, "bin", "swipl")
    out = joinpath(_BD_ROOT, "build", "doc")
    source = get(ENV, "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL", "")
    each = list = false
    index = link = true
    names = String[]
    for a in argv
        if startswith(a, "--swipl=")
            swipl = a[9:end]
        elseif startswith(a, "--out=")
            out = abspath(a[7:end])
        elseif startswith(a, "--source=")
            source = abspath(a[10:end])
        elseif a == "--each"
            each = true
        elseif a == "--no-index"
            index = false
        elseif a == "--no-link"
            link = false
        elseif a == "--list"
            list = true
        elseif startswith(a, "-")
            println(stderr, "build_doc: unknown option $a")
            return 2
        else
            push!(names, a)
        end
    end
    all_ = [p.dir for p in _BD_PACKAGES]
    known = ["man"; all_]
    for n in names
        n in known || (println(stderr, "build_doc: no part $n: one of ", join(known, " "));
            return 2)
    end
    packages = isempty(names) ? all_ : filter(in(names), all_)
    upstream = joinpath(out * ".work", "upstream")
    isempty(source) || (source = abspath(source))
    doc_upstream(source, ["ltx2htm"; packages], upstream)
    t = DocTree(
        joinpath(upstream, "man"),
        joinpath(upstream, "packages"),
        out * ".work",
        out
    )
    parts = [
        p == "man" ? man_part(t) : package_part(t, _bd_package(p)) for p in
        (isempty(names) ? known : filter(in(names), known))
    ]
    prog = Cmd(String.(split(swipl)))
    if list
        for p in parts, s in p.steps
            println(join([s.dir, String(s.prog), s.out, join(s.args, " ")], "\t"))
        end
        return 0
    end
    failed = 0
    mkpath(joinpath(t.out, "packages"))
    link && build_home(; doc=t.out)
    for p in parts
        t0 = time()
        bad = build_part(t, prog, p; each)
        println(
            "build_doc: ", p.name, ": ", length(p.steps) - length(bad), " of ",
            length(p.steps),
            " steps, ", round(time() - t0; digits=1), " s"
        )
        for s in bad
            println("build_doc: ", p.name, ": NOT MADE: ", s.out)
        end
        failed += length(bad)
    end
    if index
        # CMakeLists.txt:336-343, the custom command of MAN_INDEX
        rm(joinpath(t.out, "manindex.db"); force=true)
        t0 = time()
        goal = "use_module(library(pldoc/man_index))"
        run(ignorestatus(`$prog -f none --no-packs -g $goal -g save_man_index -t halt`))
        ok = isfile(joinpath(t.out, "manindex.db"))
        println(
            "build_doc: manindex.db: ",
            ok ? "made" : "NOT MADE",
            ", ",
            round(time() - t0; digits=1),
            " s"
        )
        failed += !ok
    end
    return failed == 0 ? 0 : 1
end

if abspath(PROGRAM_FILE) == @__FILE__
    exit(doc_main(ARGS))
end
