# ORIGINAL: the kernel's home tree (R2 LB4 chunk a, design evidence/r2/design/loader_boot.md LD6) — no swipl-devel counterpart; the shape is cmake/InstallSource.cmake:8-25.
# test/test_home_tree.jl — tools/build_home.jl builds the tree of relative links the `home` flag names: home/boot/<f>.pl,
# home/app/<f> and home/library/<path> link each vendored file (vendor/swipl-devel), home/library/ext/plunit links packages/plunit and home/library/ext/clib links packages/clib and home/library/ext/sgml links packages/sgml. Rows: every link
# is relative and resolves to its vendored file; the set of links is EXACTLY the vendored files plus ext/plunit, ext/clib and ext/sgml (one extractor for the
# wanted set and the found set, both non-empty); a stale tree is repaired (a link with another target, a link nothing wants, a
# missing link, an ext/plunit link with another target, an empty directory left behind) and a second build changes nothing; a real file in
# the tree is an error and is not deleted.
using Test

const _HT_ROOT = joinpath(@__DIR__, "..")
include(joinpath(_HT_ROOT, "tools", "build_home.jl"))
const _HT_VENDOR = joinpath(_HT_ROOT, "vendor", "swipl-devel")

"Every file under `dir`, relative to it, as a sorted `/`-joined list (links are not followed)."
function _ht_files(dir::String)::Vector{String}
    out = String[]
    for (d, _, files) in walkdir(dir)
        append!(out, relpath(joinpath(d, f), dir) for f in files)
    end
    return sort!(out)
end

"Every link under `home` (a link to a directory included, not followed): relative path => the link's text."
function _ht_links(home::String)::Dict{String, String}
    out = Dict{String, String}()
    for (d, dirs, files) in walkdir(home)
        for e in vcat(dirs, files)
            p = joinpath(d, e)
            islink(p) && (out[relpath(p, home)] = readlink(p))
        end
    end
    return out
end

const _HT_NOT_INSTALLED = [
    "wasm.pl",
    "dom.pl",
    joinpath("build", "build.pl"),
    joinpath("dialect", "tau.pl"),
    joinpath("dialect", "tau", "dom.pl")
]
Sys.iswindows() || append!(_HT_NOT_INSTALLED, ["dde.pl", "progman.pl"])

"The links the vendored tree calls for, found by this file's own extractor: boot/ and library/ files, and ext/plunit and ext/clib."
function _ht_wanted()::Vector{String}
    want = String[]
    for top in ("app", "boot", "customize", "demo", "library"),
        f in _ht_files(joinpath(_HT_VENDOR, top))

        # src/CMakeLists.txt:181-185, :224-226: not installed by upstream's build (dde.pl and progman.pl: only for Windows)
        top == "library" && f in _HT_NOT_INSTALLED && continue
        push!(want, joinpath(top, f))
    end
    push!(want, joinpath("library", "ext", "plunit"))
    push!(want, joinpath("library", "ext", "clib"))
    push!(want, joinpath("library", "ext", "sgml"))
    push!(want, joinpath("library", "ext", "http", "http"))
    push!(want, joinpath("library", "http", "jquery.pl"))
    push!(want, joinpath("library", "ext", "json"))
    push!(want, joinpath("library", "ext", "zlib"))
    push!(want, joinpath("library", "ext", "nlp"))
    push!(want, joinpath("library", "ext", "archive"))
    push!(want, joinpath("library", "ext", "protobufs"))
    push!(want, joinpath("library", "ext", "table"))
    push!(want, joinpath("library", "ext", "pcre"))
    push!(want, joinpath("library", "ext", "redis"))
    push!(want, joinpath("library", "ext", "inclpr", "inclpr"))
    push!(want, joinpath("library", "ext", "inclpr", "inclpr.pl"))
    push!(want, joinpath("library", "ext", "semweb", "semweb"))
    push!(want, joinpath("library", "ext", "ssl"))
    push!(want, joinpath("library", "ext", "utf8proc"))
    push!(want, joinpath("library", "ext", "yaml"))
    push!(want, joinpath("library", "ext", "bdb"))
    push!(want, joinpath("library", "ext", "tipc", "tipc"))
    push!(want, joinpath("library", "ext", "paxos"))
    push!(want, joinpath("library", "ext", "RDF"))
    push!(want, joinpath("library", "ext", "stomp"))
    push!(want, joinpath("library", "ext", "pengines"))
    push!(want, joinpath("library", "ext", "mqi"))
    push!(want, joinpath("library", "ext", "chr", "chr"))
    push!(want, joinpath("library", "ext", "chr", "chr.pl"))
    push!(want, joinpath("library", "ext", "clpqr"))
    push!(want, joinpath("library", "ext", "pldoc", "pldoc"))
    for f in (
        "pldoc.pl", "doc_latex.pl", "doc_files.pl", "doc_markdown.pl", "doc_http.pl",
        "INDEX.pl"
    )
        push!(want, joinpath("library", "ext", "pldoc", f))
    end
    push!(want, joinpath("library", "ext", "cql", "cql"))
    push!(want, joinpath("library", "ext", "libedit"))
    push!(want, joinpath("library", "ext", "graphviz"))
    push!(want, joinpath("library", "ext", "odbc"))
    push!(want, joinpath("library", "ext", "swipy"))
    push!(want, joinpath("library", "ext", "ltx2htm"))
    push!(want, joinpath("app", "latex2html.pl"))
    push!(want, joinpath("app", "mqi.pl"))
    push!(want, joinpath("library", "ext", "sweep"))
    push!(want, joinpath("library", "ext", "PDT"))
    push!(want, joinpath("library", "ext", "jpl"))
    for f in ("boot", "contrib", "demo", "lib", "swipl-rc")
        push!(want, joinpath("xpce", "prolog", f))
    end
    push!(want, joinpath("xpce", "bitmaps"))
    push!(want, joinpath("xpce", "Defaults.user"))     # CMakeLists.txt:258-260
    return sort!(want)
end

# home/doc is there only where tools/build_doc.jl has built the manual: these testsets ask for a tree without it
_ht_build(home::String; doc::String=joinpath(home, "..", "none"))::String =
    build_home(home; doc)

mktempdir() do tmp
    home = joinpath(tmp, "home")
    want = _ht_wanted()

    @testset "the home tree: relative links, one per vendored file, one per package" begin
        @test _ht_build(home) == home
        links = _ht_links(home)
        # NON-VACUITY: 6 app files + 26 boot files + 3 customize files + 5 demo files + 203 library files (210 less the 7 upstream's build does not install) + 5 INDEX.pl + the packages, xpce's 7 links
        @test length(want) == 6 + 26 + 3 + 5 + 203 + 5 + 47 + 7
        @test !isempty(links)
        @test sort!(collect(keys(links))) == want       # nothing missing, nothing extra
        for (rel, text) in links
            @test !isabspath(text)                      # relative, as cmake's symlink() makes them
            target = joinpath(home, dirname(rel), text)
            if rel == joinpath("library", "ext", "plunit")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "plunit"))
            elseif rel == joinpath("library", "ext", "clib")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "clib"))
            elseif rel == joinpath("library", "ext", "sgml")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "sgml"))
            elseif rel == joinpath("library", "ext", "http", "http")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "http"))
            elseif rel == joinpath("library", "http", "jquery.pl")
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "http", "jquery.pl"))
            elseif rel == joinpath("library", "ext", "json")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "json"))
            elseif rel == joinpath("library", "ext", "zlib")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "zlib"))
            elseif rel == joinpath("library", "ext", "nlp")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "nlp"))
            elseif rel == joinpath("library", "ext", "archive")
                @test isdir(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "archive"))
            elseif rel == joinpath("library", "ext", "protobufs")
                @test isdir(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "protobufs"))
            elseif rel == joinpath("library", "ext", "table")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "table"))
            elseif rel == joinpath("library", "ext", "pcre")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "pcre"))
            elseif rel == joinpath("library", "ext", "redis")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "redis"))
            elseif rel == joinpath("library", "ext", "inclpr", "inclpr.pl")
                @test isfile(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "inclpr", "inclpr.pl"))
            elseif rel == joinpath("library", "ext", "inclpr", "inclpr")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "inclpr"))
            elseif rel == joinpath("library", "ext", "semweb", "semweb")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "semweb"))
            elseif rel == joinpath("library", "ext", "ssl")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "ssl"))
            elseif rel == joinpath("library", "ext", "utf8proc")
                @test isdir(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "utf8proc"))
            elseif rel == joinpath("library", "ext", "yaml")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "yaml"))
            elseif rel == joinpath("library", "ext", "bdb")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "bdb"))
            elseif rel == joinpath("library", "ext", "tipc", "tipc")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "tipc"))
            elseif rel == joinpath("library", "ext", "paxos")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "paxos"))
            elseif rel == joinpath("library", "ext", "RDF")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "RDF"))
            elseif rel == joinpath("library", "ext", "stomp")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "stomp"))
            elseif rel == joinpath("library", "ext", "pengines")
                @test isdir(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "pengines"))
            elseif rel == joinpath("library", "ext", "mqi")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "mqi"))
            elseif rel == joinpath("library", "ext", "chr", "chr.pl")
                @test isfile(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "chr", "chr_swi.pl"))
            elseif rel == joinpath("library", "ext", "chr", "chr")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "chr"))
            elseif rel == joinpath("library", "ext", "clpqr")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "clpqr"))
            elseif rel == joinpath("library", "ext", "pldoc", "pldoc")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "pldoc"))
            elseif rel == joinpath("library", "ext", "cql", "cql")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "cql"))
            elseif dirname(rel) == joinpath("library", "ext", "pldoc")
                @test isfile(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "pldoc", basename(rel)))
            elseif rel == joinpath("library", "ext", "libedit")
                @test isdir(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "libedit"))
            elseif rel == joinpath("library", "ext", "graphviz")
                @test isdir(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "graphviz"))
            elseif rel == joinpath("library", "ext", "odbc")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "odbc"))
            elseif rel == joinpath("library", "ext", "swipy")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "swipy"))
            elseif rel == joinpath("library", "ext", "ltx2htm")
                @test isdir(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "ltx2htm"))
            elseif rel == joinpath("app", "mqi.pl")
                @test isfile(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "mqi", "mqi_app.pl"))
            elseif rel == joinpath("app", "latex2html.pl")
                @test isfile(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "ltx2htm", "app.pl"))
            elseif rel == joinpath("library", "ext", "sweep")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "sweep"))
            elseif rel == joinpath("library", "ext", "PDT")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "PDT"))
            elseif rel == joinpath("library", "ext", "jpl")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", "jpl"))
            elseif rel == joinpath("xpce", "prolog", "swipl-rc")
                @test isfile(target)
                @test realpath(target) ==
                    realpath(joinpath(_HT_ROOT, "packages", "xpce", "swipl", "swipl-rc"))
            elseif dirname(rel) == joinpath("xpce", "prolog")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", rel))
            elseif rel == joinpath("xpce", "Defaults.user")
                @test isfile(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", rel))
            elseif rel == joinpath("xpce", "bitmaps")
                @test isdir(target)
                @test realpath(target) == realpath(joinpath(_HT_ROOT, "packages", rel))
            else
                @test isfile(target)                    # the link resolves
                @test realpath(target) == realpath(joinpath(_HT_VENDOR, rel))
            end
        end
        # the files init.pl finds through its own search paths
        @test isfile(joinpath(home, "boot", "init.pl"))
        for app in ("app", "pack", "qlf", "splfr", "sys")       # SWIPL_DATA_app, src/CMakeLists.txt:245-276
            @test isfile(joinpath(home, "app", app * ".pl"))
        end
        @test isfile(joinpath(home, "app", "README.md"))
        @test !islink(joinpath(home, "app"))
        for (d, files) in (                             # src/CMakeLists.txt:242-243 SWIPL_DATA_demo, SWIPL_DATA_customize
            ("demo", ["README.md", "colours.pl", "likes.pl", "trace.pl", "unicode.pl"]),
            ("customize", ["README.md", "edit", "init.pl"])
        )
            @test !islink(joinpath(home, d))
            @test readdir(joinpath(home, d)) == files
        end
        @test isfile(joinpath(home, "library", "lists.pl"))
        @test isfile(joinpath(home, "library", "INDEX.pl"))
        @test isfile(joinpath(home, "library", "dcg", "basics.pl"))
        @test isfile(joinpath(home, "library", "ext", "plunit", "plunit.pl"))
        @test isfile(joinpath(home, "library", "ext", "clib", "filesex.pl"))
        @test isfile(joinpath(home, "library", "ext", "sgml", "xpath.pl"))
        @test isfile(
            joinpath(home, "library", "ext", "http", "http", "http_stream.pl")
        )
        @test isfile(joinpath(home, "library", "ext", "http", "http", "html_write.pl"))
        @test isfile(
            joinpath(home, "library", "ext", "http", "http", "web", "css", "dirindex.css")
        )
        @test isfile(
            joinpath(
                home,
                "library",
                "ext",
                "http",
                "http",
                "web",
                "js",
                "jquery-3.6.0.min.js"
            )
        )
        @test isfile(joinpath(home, "library", "http", "jquery.pl"))
        # jquery.pl is jquery.pl.in with CMake's two values and nothing else
        @test read(joinpath(home, "library", "http", "jquery.pl"), String) == replace(
            read(joinpath(_HT_ROOT, "packages", "http", "jquery.pl.in"), String),
            "@JQUERYFILE@" => "jquery-3.6.0.min.js",
            "@JQUERYDIR@" => "web/js"
        )
        @test isfile(joinpath(home, "library", "ext", "sgml", "DTD", "HTML5.dtd"))
        @test isfile(joinpath(home, "library", "ext", "json", "json.pl"))
        @test isfile(joinpath(home, "library", "ext", "json", "http", "json.pl"))
        @test isfile(joinpath(home, "library", "ext", "nlp", "isub.pl"))
        @test isfile(joinpath(home, "library", "ext", "redis", "redis.pl"))
        @test isfile(
            joinpath(home, "library", "ext", "semweb", "semweb", "rdf_ntriples.pl")
        )
        @test isfile(joinpath(home, "library", "ext", "yaml", "yaml.pl"))
        @test isfile(joinpath(home, "library", "ext", "paxos", "paxos.pl"))
        @test isfile(joinpath(home, "library", "ext", "tipc", "tipc", "tipc.pl"))
        @test isfile(joinpath(home, "library", "ext", "inclpr", "inclpr.pl"))
        @test isfile(joinpath(home, "library", "ext", "inclpr", "inclpr", "inclpr_core.pl"))
        @test isfile(joinpath(home, "library", "ext", "semweb", "semweb", "turtle.pl"))
        @test isfile(joinpath(home, "library", "ext", "libedit", "editline.pl"))
        @test isfile(joinpath(home, "library", "ext", "graphviz", "graphviz.pl"))
        @test isfile(joinpath(home, "library", "ext", "chr", "chr.pl"))
        @test isfile(joinpath(home, "library", "ext", "RDF", "rdf.pl"))
        @test isfile(joinpath(home, "library", "ext", "stomp", "stomp.pl"))
        @test isfile(joinpath(home, "library", "ext", "pengines", "pengines.pl"))
        @test isfile(joinpath(home, "library", "ext", "mqi", "mqi.pl"))
        @test isfile(joinpath(home, "app", "mqi.pl"))
        @test isfile(joinpath(home, "library", "ext", "RDF", "rdf_diagram.pl"))
        @test isfile(joinpath(home, "library", "ext", "cql", "cql", "cql.pl"))
        @test isfile(joinpath(home, "library", "ext", "pldoc", "pldoc.pl"))
        @test isfile(joinpath(home, "library", "ext", "pldoc", "pldoc", "doc_man.pl"))
        @test isfile(joinpath(home, "library", "ext", "pldoc", "pldoc", "pldoc.css"))
        @test isfile(joinpath(home, "library", "ext", "jpl", "jpl.pl"))
        @test isfile(joinpath(home, "xpce", "prolog", "lib", "pce.pl"))
        @test isfile(joinpath(home, "xpce", "prolog", "boot", "pce_principal.pl"))
        # three icons through pce.pl:276's search path, image -> pce(bitmaps) (no display needed)
        for icon in ("32x32/books.png", "ide/lsp/apply-fix.svg", "16x16/cpalette2.png")
            @test isfile(joinpath(home, "xpce", "bitmaps", icon))
        end
        # upstream installs xpce's help and manual pages; they are not in this repository, so there is no directory
        @test !ispath(joinpath(home, "xpce", "appl-help"))
        @test !ispath(joinpath(home, "xpce", "man"))
        # the content read through the tree is the vendored file's
        @test read(joinpath(home, "boot", "init.pl")) ==
            read(joinpath(_HT_VENDOR, "boot", "init.pl"))
        # directories are real: nothing was written into vendor/ (app/ too: its files are links, src/CMakeLists.txt:245-276)
        @test !islink(joinpath(home, "library")) && !islink(joinpath(home, "boot"))
        @test isdir(joinpath(home, "app")) && !islink(joinpath(home, "app"))
        @test !ispath(joinpath(home, "tests"))                # tests/ is not linked
        vendored = String[
            joinpath(top, f) for
            top in
            ("app", "boot", "customize", "demo", "library", "scripts", "src", "tests") for
            f in _ht_files(joinpath(_HT_VENDOR, top))
        ]
        @test _ht_files(_HT_VENDOR) == sort!(vcat(vendored, ["LICENSE", "PIN"]))
    end

    @testset "the manual page is upstream's, its variables filled" begin
        page = joinpath(home, "man", "man1", "swipl.1")
        upstream = get(ENV, "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL", "")
        # its source is not in this repository (tools/build_home.jl). The variable may name a checkout that was not
        # fetched (a workflow sets it for every job and fetches only for the targets that read upstream's tree).
        if isempty(upstream) || !isdir(upstream)
            @info "test_home_tree: no upstream checkout: the manual page is not tested"
            @test_skip false
        else
            @test isfile(page) && !islink(page)
            lines = readlines(page)
            pin = match(
                r"^commit:\s*(\S+)"m,
                read(joinpath(_HT_ROOT, "tools", "SWIPL_VERSION"), String)
            )
            given = split(
                chomp(read(`git -C $upstream show $(pin[1]):src/swipl.1.in`, String)), '\n'
            )
            @test length(lines) == length(given) > 500
            # the lines swipl 11.1.0 installs (share/man/man1/swipl.1), its own prefix aside
            prefix = rstrip(normpath(_HT_ROOT), '/')
            for (n, line) in (
                2 => ".TH swipl 1 \"Oct 10, 2020\" \"SWI-Prolog 8\"",
                4 => "swipl \\- SWI-Prolog 11.1.0",
                76 => ".I eval `swipl --dump-runtime-variables`,",
                410 => "Location for finding the startup file  and the libraries.",
                456 => ".BI \\-\\-prefix= $prefix.",
                468 => ".I $prefix/lib/swipl-11.1.0/bin//",
                484 => "bin//swipl \\-O \\-o  \\-b boot/init.pl"
            )
                @test lines[n] == line
            end
            @test !any(contains(r"@[A-Za-z]+@"), lines)
            # every line without a variable is upstream's
            @test all(((l, g),) -> l == g || contains(g, '@'), zip(lines, given))
            write(page, "old")                              # a stale page is written again
            build_home(home)
            @test readlines(page) == lines
        end
    end

    @testset "a second build changes nothing" begin
        before = _ht_links(home)
        @test _ht_build(home) == home
        @test _ht_links(home) == before
    end

    @testset "a stale tree is repaired" begin
        good = _ht_links(home)
        @test !isempty(good)
        lists = joinpath(home, "library", "lists.pl")
        init = joinpath(home, "boot", "init.pl")
        plunit = joinpath(home, "library", "ext", "plunit")
        # a link with another target
        rm(lists)
        symlink(joinpath("..", "boot", "init.pl"), lists)
        @test readlink(lists) != good[joinpath("library", "lists.pl")]
        # a link nothing wants, in a directory nothing wants
        mkpath(joinpath(home, "library", "stale", "deeper"))
        symlink(joinpath("..", "..", "..", "boot", "init.pl"),
            joinpath(home, "library", "stale", "deeper", "x.pl"))
        symlink(joinpath("..", "library", "lists.pl"), joinpath(home, "boot", "extra.pl"))
        # a missing link, and an ext/plunit link with another target (a link to a directory: walkdir lists it in `files`, so the same removal row as any link)
        rm(init)
        rm(plunit)
        symlink(joinpath("..", "..", "boot"), plunit)
        @test !ispath(init) && !islink(init)
        @test readlink(plunit) != good[joinpath("library", "ext", "plunit")]
        @test _ht_links(home) != good
        @test _ht_build(home) == home
        @test _ht_links(home) == good
        @test !ispath(joinpath(home, "library", "stale"))      # the directory left empty is gone too
        @test isfile(init) && isfile(lists) && isdir(plunit)
        @test realpath(lists) == realpath(joinpath(_HT_VENDOR, "library", "lists.pl"))
    end

    @testset "home/doc links the built manual, where there is one" begin
        doc = mkpath(joinpath(tmp, "build", "doc"))
        @test _ht_build(home; doc) == home
        @test sort!(collect(keys(_ht_links(home)))) == sort!(vcat(want, "doc"))
        @test readlink(joinpath(home, "doc")) == joinpath("..", "build", "doc")
        @test _ht_build(home) == home                          # gone with the manual
        @test !islink(joinpath(home, "doc"))
    end

    @testset "a real file in the tree is an error and is kept" begin
        mine = joinpath(home, "library", "mine.pl")
        write(mine, "% not ours\n")
        @test_throws ErrorException _ht_build(home)
        @test isfile(mine) && !islink(mine)
        rm(mine)
        @test _ht_build(home) == home
    end

    @testset "a .qlf is kept beside a wanted source and removed without one" begin
        kept = joinpath(home, "library", "lists.qlf")          # build_qlf's file: a real file beside a link
        orphan = joinpath(home, "library", "no_such.qlf")
        write(kept, "kept\n")
        write(orphan, "orphan\n")
        @test _ht_build(home) == home
        @test read(kept, String) == "kept\n"
        @test !ispath(orphan)
        rm(kept)
    end

    @testset "the default place is home in the package directory" begin
        @test home_dir() == normpath(joinpath(_HT_ROOT, "home"))
    end
end
