# ORIGINAL: the kernel's home tree (R2 LB4 chunk a, design evidence/r2/design/loader_boot.md LD6) — no swipl-devel counterpart; the shape is cmake/InstallSource.cmake:8-25.
# tools/build_home.jl — builds (or repairs) the HOME TREE the `home` flag names: a tree of relative symbolic links, as swipl's build home is
# (cmake/InstallSource.cmake `symlink`: `ln -s` of the path relative to the link's own directory), over the vendored files:
#
#     home/boot/<f>.pl          -> vendor/swipl-devel/boot/<f>.pl         (one link per file; directories are real)
#     home/library/<path>       -> vendor/swipl-devel/library/<path>      (one link per file, INDEX.pl files included;
#                                  only what upstream's build installs: _bh_installed)
#     home/app/<f>              -> vendor/swipl-devel/app/<f>             (one link per file; `swipl <app>` finds them through
#                                                                          file_search_path(app, swi(app)), boot/init.pl:1107; upstream
#                                                                          installs them there, src/CMakeLists.txt:245-276 SWIPL_DATA_app)
#     home/customize/<f>, home/demo/<f> -> vendor/swipl-devel/customize/<f>, demo/<f>   (one link per file; src/CMakeLists.txt:242-243
#                                                                          SWIPL_DATA_demo, SWIPL_DATA_customize; file_search_path(demo, swi(demo)))
#     home/library/ext/plunit   -> packages/plunit                        (the directory itself: library(plunit) resolves through boot/init.pl's
#                                                                          '$ext_library_directory', no file_search_path/2 clause of ours)
#     home/library/ext/clib     -> packages/clib                          (library(filesex), the same way; its foreign half is the Julia port in
#                                                                          the same directory, files.jl, FILESEX-1)
#     home/library/ext/sgml     -> packages/sgml                         (library(sgml), library(xpath), library('DTD/..'), S13SG3)
#     home/library/ext/http/http -> packages/http                       (library(http/http_stream), S13H1: swipl installs the
#                                                                          package's library files under `http/`)
#     home/library/http/jquery.pl -> packages/http/jquery.pl            (library(http/jquery): jquery.pl.in configured with JQUERYDIR
#                                                                          web/js and jquery-3.6.0.min.js, CMake's choice without a system jQuery)
#     home/library/ext/json     -> packages/json                         (library(json), S13JSON; packages/json/http holds what upstream installs
#                                                                          under http/: its compat/ files and http_json.pl, so library(http/json) resolves)
#     home/library/ext/zlib     -> packages/zlib                         (library(zlib), S13ZY)
#     home/library/ext/nlp      -> packages/nlp                          (library(isub), library(porter_stem), library(double_metaphone))
#     home/library/ext/archive   -> packages/archive                     (library(archive), S13ARCH)
#     home/library/ext/protobufs -> packages/protobufs                   (library(protobufs), S13PROTO)
#     home/library/ext/table     -> packages/table                       (library(table), S13TAB)
#     home/library/ext/redis    -> packages/redis                         (library(redis), library(redis_streams), S13REDIS; its
#                                  foreign half is the Julia port in packages/redis/redis4pl.jl)
#     home/library/ext/inclpr/inclpr.pl -> packages/inclpr/inclpr.pl     (library(inclpr), S13INCL), and
#     home/library/ext/inclpr/inclpr    -> packages/inclpr                (its library(inclpr/...) files)
#     home/library/ext/semweb/semweb    -> packages/semweb               (library(semweb/rdf_ntriples), S13RDF1)
#     home/library/ext/ssl      -> packages/ssl                           (library(crypto), S13SSL1; its foreign half is
#                                  the Julia port in packages/ssl/crypto4pl.jl)
#     home/library/ext/utf8proc -> packages/utf8proc                      (library(unicode), unicode_security, uniname; S13UTF8)
#     home/library/ext/yaml     -> packages/yaml                          (library(yaml); its foreign half is packages/yaml/yaml4pl.jl)
#     home/library/ext/bdb       -> packages/bdb                           (library(bdb), S13BDB; its foreign half is the
#                                  Julia port in packages/bdb/bdb4pl.jl)
#     home/library/ext/tipc/tipc -> packages/tipc                        (library(tipc/tipc), tipc_broadcast, ...; S13TIPC)
#     home/library/ext/paxos     -> packages/paxos                      (library(paxos))
#     home/library/ext/stomp     -> packages/stomp                      (library(stomp))
#     home/library/ext/pengines  -> packages/pengines                   (library(pengines); packages/pengines/http holds the js and css upstream installs under http/web/)
#     home/library/ext/mqi       -> packages/mqi                        (library(mqi))
#     home/app/mqi.pl            -> packages/mqi/mqi_app.pl (packages/mqi/CMakeLists.txt installs it under that name)
#     home/library/ext/chr/chr.pl -> packages/chr/chr_swi.pl           (library(chr), S13CHR), and
#     home/library/ext/chr/chr    -> packages/chr                      (its library(chr/...) files)
#     home/library/ext/clpqr     -> packages/clpqr                          (library(clpq), library(clpr); S13CHR)
#
# THE GPL FILES. 24 files of packages/clpqr (library(clpq), library(clpr)) and packages/http (library(http/http_server_health)) are under
# the GNU GPL and are not in this repository (tools/package_blobs_pending.txt: their paths and blob ids). `--upstream=<checkout of
# swipl-devel, submodules included>` links them from the user's own checkout, each checked against its id. Then ext/clpqr and ext/http/http
# are real directories with one link per file, and ext/http/http/INDEX.pl is written with the index line swipl has for server_health/1. A
# later build without the option keeps the links a tree already has (as the manual page below is kept); remove home/ to be rid of them.
#     home/library/ext/pldoc/<f>.pl -> packages/pldoc/<f>.pl            (library(pldoc), doc_latex, doc_files, doc_markdown, doc_http), and
#     home/library/ext/pldoc/pldoc  -> packages/pldoc                   (library(pldoc/...) files and the web files, S13PLDOC)
#     home/library/ext/cql/cql      -> packages/cql                     (library(cql/cql), the SQL side of it needs library(odbc))
#     home/library/ext/libedit   -> packages/libedit                    (library(editline); its foreign half is packages/libedit/libedit4pl.jl)
#     home/library/ext/graphviz  -> packages/graphviz                   (library(graphviz); its foreign half is packages/graphviz/graphviz4pl.jl)
#     home/library/ext/odbc      -> packages/odbc
#     home/library/ext/swipy     -> packages/swipy
#     home/library/ext/ltx2htm   -> packages/ltx2htm
#     home/app/latex2html.pl     -> packages/ltx2htm/app.pl (packages/ltx2htm/CMakeLists.txt installs it under that name)
#     home/library/ext/sweep     -> packages/sweep
#     home/xpce/prolog/<d>      -> packages/xpce/prolog/<d>              (boot, lib, contrib, demo: upstream installs xpce beside library/, S13XRUN6),
#     home/xpce/prolog/swipl-rc -> packages/xpce/swipl/swipl-rc         (what defines library(pce); upstream installs it as home/swipl.rc too, which
#                                  comes with the foreign half in src/LogicKernel.jl: the toplevel loads that file)
#     home/xpce/bitmaps         -> packages/xpce/bitmaps                (upstream installs appl-help and man/refmanual/md there too: xpce's help
#                                  and manual pages, which are manual text and not in this repository; opening one finds no page)
#     home/library/ext/jpl      -> packages/jpl                           (library(jpl); its foreign half is the Julia port in
#                                  packages/jpl/*.jl, its Java classes are compiled by the test)
#     home/doc                   -> build/doc                              (the HTML manual and its index for library(help),
#                                  only where tools/build_doc.jl has built it)
#
#     home/man/man1/swipl.1     the manual page of the command, src/swipl.1.in with its five @VARS@ filled (src/CMakeLists.txt:438
#                                  configure_file, :914 install): the one file of the tree that is written, not linked. `man -M home/man swipl` shows it.
#                                  Its source is no file of this repository (docs/architecture.md: no manual sources): it is read from
#                                  the checkout of upstream that LOGICKERNEL_UPSTREAM_SWIPL_DEVEL names; without one no page is written.
#                                  src/swipl-ld.1 is not there: the kernel has no swipl-ld
#
# Directories are real and files are links, because the `ext/<package>` links must sit INSIDE library/ without writing into vendor/.
# The tree is gitignored (/home); `build_home(dest)` brings any state to the wanted one: a missing link is made, a link to another target
# is replaced, a link nothing wants is removed, a directory left empty by that is removed. A REAL FILE in the tree that is not the manual page is never deleted: it is
# an error (the destination is not ours). The .qlf files `build_qlf` wrote are the other real files: one is removed when no .pl beside it
# is wanted. Julia 1.13, no packages; run it as `julia tools/build_home.jl [--qlf] [--upstream=<checkout>] [dest]`.
#
# `--qlf` then compiles the library to .qlf files beside the sources (`build_qlf`, tools/qlf_home.pl), as swipl's INSTALL_QLF does.

const _BH_ROOT = normpath(joinpath(@__DIR__, ".."))
const _BH_VENDOR = joinpath(_BH_ROOT, "vendor", "swipl-devel")
const _BH_PLUNIT = joinpath(_BH_ROOT, "packages", "plunit")
const _BH_CLIB = joinpath(_BH_ROOT, "packages", "clib")
const _BH_DIRS = ("app", "boot", "customize", "demo", "library")
const _BH_SGML = joinpath(_BH_ROOT, "packages", "sgml")
const _BH_HTTP = joinpath(_BH_ROOT, "packages", "http")
const _BH_JSON = joinpath(_BH_ROOT, "packages", "json")
const _BH_ZLIB = joinpath(_BH_ROOT, "packages", "zlib")
const _BH_NLP = joinpath(_BH_ROOT, "packages", "nlp")
const _BH_ARCHIVE = joinpath(_BH_ROOT, "packages", "archive")
const _BH_PROTOBUFS = joinpath(_BH_ROOT, "packages", "protobufs")
const _BH_TABLE = joinpath(_BH_ROOT, "packages", "table")
const _BH_PCRE = joinpath(_BH_ROOT, "packages", "pcre")
const _BH_REDIS = joinpath(_BH_ROOT, "packages", "redis")
const _BH_INCLPR = joinpath(_BH_ROOT, "packages", "inclpr")
const _BH_SEMWEB = joinpath(_BH_ROOT, "packages", "semweb")
const _BH_SSL = joinpath(_BH_ROOT, "packages", "ssl")
const _BH_UTF8PROC = joinpath(_BH_ROOT, "packages", "utf8proc")
const _BH_YAML = joinpath(_BH_ROOT, "packages", "yaml")
const _BH_BDB = joinpath(_BH_ROOT, "packages", "bdb")
const _BH_TIPC = joinpath(_BH_ROOT, "packages", "tipc")
const _BH_PAXOS = joinpath(_BH_ROOT, "packages", "paxos")
const _BH_RDF = joinpath(_BH_ROOT, "packages", "RDF")
const _BH_STOMP = joinpath(_BH_ROOT, "packages", "stomp")
const _BH_PENGINES = joinpath(_BH_ROOT, "packages", "pengines")
const _BH_MQI = joinpath(_BH_ROOT, "packages", "mqi")
const _BH_CHR = joinpath(_BH_ROOT, "packages", "chr")
const _BH_CLPQR = joinpath(_BH_ROOT, "packages", "clpqr")
const _BH_PLDOC = joinpath(_BH_ROOT, "packages", "pldoc")
const _BH_CQL = joinpath(_BH_ROOT, "packages", "cql")
# what packages/pldoc/CMakeLists.txt installs above pldoc/ (PLDOC_PUBL)
const _BH_PLDOC_PUBL = (
    "pldoc.pl", "doc_latex.pl", "doc_files.pl", "doc_markdown.pl", "doc_http.pl"
)
const _BH_LIBEDIT = joinpath(_BH_ROOT, "packages", "libedit")
const _BH_GRAPHVIZ = joinpath(_BH_ROOT, "packages", "graphviz")
const _BH_ODBC = joinpath(_BH_ROOT, "packages", "odbc")
const _BH_SWIPY = joinpath(_BH_ROOT, "packages", "swipy")
const _BH_LTX2HTM = joinpath(_BH_ROOT, "packages", "ltx2htm")
const _BH_SWEEP = joinpath(_BH_ROOT, "packages", "sweep")
const _BH_PDT = joinpath(_BH_ROOT, "packages", "PDT")
const _BH_WINDOWS = joinpath(_BH_ROOT, "packages", "windows")
const _BH_JPL = joinpath(_BH_ROOT, "packages", "jpl")
const _BH_DOC = joinpath(_BH_ROOT, "build", "doc")
const _BH_XPCE = joinpath(_BH_ROOT, "packages", "xpce")
# the directories of packages/xpce/prolog that upstream installs (packages/xpce/cmake/XPCESources.cmake XPCE_DATA_DIRS)
const _BH_XPCE_DIRS = ("boot", "contrib", "demo", "lib")
# the data folders of packages/xpce that upstream installs into home/xpce (CMakeLists.txt:242-249 over XPCE_DATA_DIRS). A folder is
# one link, so bitmaps upstream's lists leave out show too. DIVERGES: upstream also installs appl-help and man/refmanual/md, its help
# and manual pages: no source of a manual is in this repository (test/test_home_tree.jl pins that neither is linked).
const _BH_XPCE_DATA = ("bitmaps",)
const _BH_GPL_LIST = joinpath(_BH_ROOT, "tools", "package_blobs_pending.txt")
# the line swipl's index of library/ext/http/http has for the one file of packages/http among them, and the line it follows
const _BH_HEALTH_INDEX = "index(server_health(?), http_server_health, http_server_health).\n"
const _BH_HEALTH_AFTER = "index(serve_files_in_directory(?,?), http_server_files, http_server_files).\n"

"The home tree's default place: `home` in the package directory (src/os/pl-prologflag.jl's `home` flag names the same path)."
home_dir()::String = joinpath(_BH_ROOT, "home")

# The files of vendor/swipl-devel/library that upstream's build does not install: the lists SWIPL_DATA_library* of src/CMakeLists.txt
# name the files of a library directory. dde.pl and progman.pl are listed under WIN32; wasm.pl, dom.pl and library/dialect/tau* under
# EMSCRIPTEN (no build of this package is one); library/build/build.pl is in no list. help.pl is under INSTALL_DOCUMENTATION, on by
# default, and tools/build_doc.jl builds the manual: it is linked.
const _BH_NOT_INSTALLED = (
    "wasm.pl", "dom.pl", "build/build.pl", "dialect/tau.pl", "dialect/tau/dom.pl"
)
const _BH_WIN32_LIBRARY = ("dde.pl", "progman.pl")
# the lines a Windows build's library/INDEX.pl has on top (tools/gen_library_index.sh writes them)
const _BH_WINDOWS_INDEX = joinpath(_BH_ROOT, "tools", "library_index_windows.txt")

"Whether upstream's build installs `vendor/swipl-devel/<top>/<rel>`; `windows`: the build is for Windows."
function _bh_installed(top::String, rel::String, windows::Bool)::Bool
    top == "library" || return true
    name = replace(rel, '\\' => '/')
    name in _BH_NOT_INSTALLED && return false
    return windows || !(name in _BH_WIN32_LIBRARY)
end

"Every file under `dir`, relative to it (links are not followed)."
function _bh_files(dir::String)::Vector{String}
    out = String[]
    for (d, _, files) in walkdir(dir)
        for f in files
            push!(out, relpath(joinpath(d, f), dir))
        end
    end
    return sort!(out)
end

"The rows of the list of GPL files: (blob id, upstream's path)."
function _bh_gpl_rows()::Vector{Tuple{String, String}}
    return [
        (m[1], m[2]) for m in (
            match(r"^100644 blob ([0-9a-f]{40})\t(packages/\S+)$", l) for
            l in eachline(_BH_GPL_LIST)
        ) if m !== nothing
    ]
end

"Where the home tree has the GPL file `path` (packages/clpqr/… or packages/http/…)."
function _bh_gpl_dest(home::String, path::String)::String
    parts = split(path, '/')
    top = parts[2] == "http" ? ("http", "http") : (String(parts[2]),)
    return joinpath(home, "library", "ext", top..., parts[3:end]...)
end

"The blob id git gives the bytes of each of `files`."
function _bh_blob_ids(files::Vector{String})::Vector{String}
    isempty(files) && return String[]
    return String.(split(read(`git hash-object --no-filters -- $files`, String)))
end

"""
The GPL files to link: upstream's path => the file it is linked to. With `upstream` (a checkout of swipl-devel) every file of the list,
each of which must be there with its blob id; without it those the tree at `home` already links, where they still have their ids.
"""
function home_gpl(home::String, upstream::String="")::Dict{String, String}
    rows = _bh_gpl_rows()
    have = Tuple{String, String, String}[]                  # (blob, path, file)
    for (blob, path) in rows
        if isempty(upstream)
            dest = _bh_gpl_dest(home, path)
            islink(dest) && isfile(dest) || continue
            push!(have, (blob, path, normpath(joinpath(dirname(dest), readlink(dest)))))
        else
            file = joinpath(abspath(upstream), path)
            isfile(file) || error(
                "build_home: no $file (--upstream wants a checkout of swipl-devel with its submodules packages/clpqr and packages/http)"
            )
            push!(have, (blob, path, file))
        end
    end
    ids = _bh_blob_ids(String[file for (_, _, file) in have])
    out = Dict{String, String}()
    for ((blob, path, file), id) in zip(have, ids)
        if id == blob
            out[path] = file
        elseif !isempty(upstream)
            error(
                "build_home: $file is blob $id, not $blob ($(relpath(_BH_GPL_LIST, _BH_ROOT))): the checkout is not at the version of tools/SWIPL_VERSION"
            )
        end
    end
    return out
end

"""
Replace the link of a package directory, `want[top]`, by one link per file of the package and of `gpl` (upstream's path `packages/<pkg>/…`).
"""
function _bh_open_package!(
    want::Dict{String, String}, top::String, dir::String, pkg::String,
    gpl::Dict{String, String}
)::Nothing
    prefix = "packages/$pkg/"
    any(startswith(prefix), keys(gpl)) || return nothing
    delete!(want, top)
    for rel in _bh_files(dir)
        link = joinpath(top, rel)
        want[link] = relpath(joinpath(dir, rel), dirname(link))
    end
    for (path, file) in gpl
        startswith(path, prefix) || continue
        link = joinpath(top, path[(ncodeunits(prefix) + 1):end])
        want[link] = relpath(file, dirname(link))
    end
    return nothing
end

"The wanted links: absolute link path => the link's text (the target relative to the link's directory)."
function home_links(
    home::String;
    vendor::String=_BH_VENDOR,
    plunit::String=_BH_PLUNIT,
    clib::String=_BH_CLIB,
    sgml::String=_BH_SGML,
    http::String=_BH_HTTP,
    json::String=_BH_JSON,
    zlib::String=_BH_ZLIB,
    nlp::String=_BH_NLP,
    archive::String=_BH_ARCHIVE,
    protobufs::String=_BH_PROTOBUFS,
    table::String=_BH_TABLE,
    pcre::String=_BH_PCRE,
    redis::String=_BH_REDIS,
    inclpr::String=_BH_INCLPR,
    semweb::String=_BH_SEMWEB,
    ssl::String=_BH_SSL,
    utf8proc::String=_BH_UTF8PROC,
    yaml::String=_BH_YAML,
    bdb::String=_BH_BDB,
    tipc::String=_BH_TIPC,
    paxos::String=_BH_PAXOS,
    rdf::String=_BH_RDF,
    stomp::String=_BH_STOMP,
    pengines::String=_BH_PENGINES,
    mqi::String=_BH_MQI,
    chr::String=_BH_CHR,
    clpqr::String=_BH_CLPQR,
    pldoc::String=_BH_PLDOC,
    cql::String=_BH_CQL,
    libedit::String=_BH_LIBEDIT,
    graphviz::String=_BH_GRAPHVIZ,
    odbc::String=_BH_ODBC,
    swipy::String=_BH_SWIPY,
    ltx2htm::String=_BH_LTX2HTM,
    sweep::String=_BH_SWEEP,
    pdt::String=_BH_PDT,
    jpl::String=_BH_JPL,
    doc::String=_BH_DOC,
    xpce::String=_BH_XPCE,
    gpl::Dict{String, String}=Dict{String, String}(),
    windows::Bool=Sys.iswindows()
)::Dict{String, String}
    want = Dict{String, String}()
    for top in _BH_DIRS
        for rel in _bh_files(joinpath(vendor, top))
            _bh_installed(top, rel, windows) || continue
            link = joinpath(home, top, rel)
            want[link] = relpath(joinpath(vendor, top, rel), dirname(link))
        end
    end
    ext = joinpath(home, "library", "ext", "plunit")
    want[ext] = relpath(plunit, dirname(ext))
    extclib = joinpath(home, "library", "ext", "clib")
    want[extclib] = relpath(clib, dirname(extclib))
    extsgml = joinpath(home, "library", "ext", "sgml")
    want[extsgml] = relpath(sgml, dirname(extsgml))
    exthttp = joinpath(home, "library", "ext", "http", "http")
    want[exthttp] = relpath(http, dirname(exthttp))
    # packages/http/CMakeLists.txt installs the configured jquery.pl under library/http, not under ext
    jquery = joinpath(home, "library", "http", "jquery.pl")
    want[jquery] = relpath(joinpath(http, "jquery.pl"), dirname(jquery))
    extjson = joinpath(home, "library", "ext", "json")
    want[extjson] = relpath(json, dirname(extjson))
    extzlib = joinpath(home, "library", "ext", "zlib")
    want[extzlib] = relpath(zlib, dirname(extzlib))
    extnlp = joinpath(home, "library", "ext", "nlp")
    want[extnlp] = relpath(nlp, dirname(extnlp))
    extarchive = joinpath(home, "library", "ext", "archive")
    want[extarchive] = relpath(archive, dirname(extarchive))
    extprotobufs = joinpath(home, "library", "ext", "protobufs")
    want[extprotobufs] = relpath(protobufs, dirname(extprotobufs))
    exttable = joinpath(home, "library", "ext", "table")
    want[exttable] = relpath(table, dirname(exttable))
    extpcre = joinpath(home, "library", "ext", "pcre")
    want[extpcre] = relpath(pcre, dirname(extpcre))
    extredis = joinpath(home, "library", "ext", "redis")
    want[extredis] = relpath(redis, dirname(extredis))
    extinclpr = joinpath(home, "library", "ext", "inclpr", "inclpr")
    want[extinclpr] = relpath(inclpr, dirname(extinclpr))
    want[string(extinclpr, ".pl")] = relpath(
        joinpath(inclpr, "inclpr.pl"), dirname(extinclpr)
    )
    extsemweb = joinpath(home, "library", "ext", "semweb", "semweb")
    want[extsemweb] = relpath(semweb, dirname(extsemweb))
    extssl = joinpath(home, "library", "ext", "ssl")
    want[extssl] = relpath(ssl, dirname(extssl))
    extutf8proc = joinpath(home, "library", "ext", "utf8proc")
    want[extutf8proc] = relpath(utf8proc, dirname(extutf8proc))
    extyaml = joinpath(home, "library", "ext", "yaml")
    want[extyaml] = relpath(yaml, dirname(extyaml))
    extbdb = joinpath(home, "library", "ext", "bdb")
    want[extbdb] = relpath(bdb, dirname(extbdb))
    exttipc = joinpath(home, "library", "ext", "tipc", "tipc")
    want[exttipc] = relpath(tipc, dirname(exttipc))
    extpaxos = joinpath(home, "library", "ext", "paxos")
    want[extpaxos] = relpath(paxos, dirname(extpaxos))
    extrdf = joinpath(home, "library", "ext", "RDF")
    want[extrdf] = relpath(rdf, dirname(extrdf))
    extstomp = joinpath(home, "library", "ext", "stomp")
    want[extstomp] = relpath(stomp, dirname(extstomp))
    extpengines = joinpath(home, "library", "ext", "pengines")
    want[extpengines] = relpath(pengines, dirname(extpengines))
    extmqi = joinpath(home, "library", "ext", "mqi")
    want[extmqi] = relpath(mqi, dirname(extmqi))
    appmqi = joinpath(home, "app", "mqi.pl")
    want[appmqi] = relpath(joinpath(mqi, "mqi_app.pl"), dirname(appmqi))
    extchr = joinpath(home, "library", "ext", "chr", "chr")
    want[extchr] = relpath(chr, dirname(extchr))
    # upstream installs chr_swi.pl as library(chr) (packages/chr/CMakeLists.txt)
    extchrpl = joinpath(home, "library", "ext", "chr", "chr.pl")
    want[extchrpl] = relpath(joinpath(chr, "chr_swi.pl"), dirname(extchrpl))
    extclpqr = joinpath(home, "library", "ext", "clpqr")
    want[extclpqr] = relpath(clpqr, dirname(extclpqr))
    extpldoc = joinpath(home, "library", "ext", "pldoc")
    want[joinpath(extpldoc, "pldoc")] = relpath(pldoc, extpldoc)
    for f in (_BH_PLDOC_PUBL..., "INDEX.pl")           # its index is tools/gen_package_index.sh's
        want[joinpath(extpldoc, f)] = relpath(joinpath(pldoc, f), extpldoc)
    end
    extcql = joinpath(home, "library", "ext", "cql", "cql")
    want[extcql] = relpath(cql, dirname(extcql))
    extlibedit = joinpath(home, "library", "ext", "libedit")
    want[extlibedit] = relpath(libedit, dirname(extlibedit))
    extgraphviz = joinpath(home, "library", "ext", "graphviz")
    want[extgraphviz] = relpath(graphviz, dirname(extgraphviz))
    extodbc = joinpath(home, "library", "ext", "odbc")
    want[extodbc] = relpath(odbc, dirname(extodbc))
    extswipy = joinpath(home, "library", "ext", "swipy")
    want[extswipy] = relpath(swipy, dirname(extswipy))
    extltx2htm = joinpath(home, "library", "ext", "ltx2htm")
    want[extltx2htm] = relpath(ltx2htm, dirname(extltx2htm))
    applatex = joinpath(home, "app", "latex2html.pl")
    want[applatex] = relpath(joinpath(ltx2htm, "app.pl"), dirname(applatex))
    extsweep = joinpath(home, "library", "ext", "sweep")
    want[extsweep] = relpath(sweep, dirname(extsweep))
    extpdt = joinpath(home, "library", "ext", "PDT")
    want[extpdt] = relpath(pdt, dirname(extpdt))
    windows && delete!(want, joinpath(home, "library", "INDEX.pl"))     # written (home_texts)
    if windows                                          # packages/windows/CMakeLists.txt: if(WIN32)
        extwindows = joinpath(home, "library", "ext", "windows")
        want[extwindows] = relpath(_BH_WINDOWS, dirname(extwindows))
    end
    extjpl = joinpath(home, "library", "ext", "jpl")
    want[extjpl] = relpath(jpl, dirname(extjpl))
    if isdir(doc)                                       # built on this machine or not there (INSTALL_DOCUMENTATION)
        homedoc = joinpath(home, "doc")
        want[homedoc] = relpath(doc, dirname(homedoc))
    end
    xpceprolog = joinpath(home, "xpce", "prolog")
    for d in _BH_XPCE_DIRS
        want[joinpath(xpceprolog, d)] = relpath(joinpath(xpce, "prolog", d), xpceprolog)
    end
    xpcerc = joinpath(xpceprolog, "swipl-rc")
    want[xpcerc] = relpath(joinpath(xpce, "swipl", "swipl-rc"), xpceprolog)
    for d in _BH_XPCE_DATA
        link = joinpath(home, "xpce", d)
        want[link] = relpath(joinpath(xpce, d), dirname(link))
    end
    # upstream installs this one file beside the folders (CMakeLists.txt:258-260); xpce's test_xpce.pl asks for it
    defaults = joinpath(home, "xpce", "Defaults.user")
    want[defaults] = relpath(joinpath(xpce, "Defaults.user"), dirname(defaults))
    _bh_open_package!(want, extclpqr, clpqr, "clpqr", gpl)
    _bh_open_package!(want, exthttp, http, "http", gpl)
    # its index is written (home_texts): swipl's has a line for server_health/1
    haskey(gpl, "packages/http/http_server_health.pl") &&
        delete!(want, joinpath(exthttp, "INDEX.pl"))
    return want
end

# ORIGINAL: the header of a stand-alone saved state (library/qsave.pl copies the file of the flag `executable`): bin/swipl with the
# project folder written in, as upstream's program knows its home. A copy of it may stand anywhere.
"`script`, the text of bin/swipl, with its line `built=` set to the project folder `root`."
function header_text(script::String, root::String)::String
    occursin("\nbuilt=\n", script) || error("build_home: bin/swipl has no line `built=`")
    quoted = replace(String(rstrip(root, '/')), "'" => "'\\''")
    return replace(script, "\nbuilt=\n" => "\nbuilt='$quoted'\n"; count=1)
end

# As upstream's build fills it: `PLARCH` and `BOOTFILE` are no CMake variables where swipl-devel configures the page (af9e2e7ed0be), so the
# installed page has nothing in their place. The prefix is the package directory, whose bin/ holds the command.
# DIVERGES: the page's source is not vendored (no source of a manual in this repository): it is read at the pinned commit from a checkout of
# upstream, as tools/build_doc.jl reads man/. Without a checkout no page is made; one made before is kept as it is.
"The files the tree holds as text, not as links: absolute path => content."
function home_texts(
    home::String; upstream::String=get(ENV, "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL", ""),
    gpl::Dict{String, String}=Dict{String, String}(), http::String=_BH_HTTP,
    vendor::String=_BH_VENDOR, windows::Bool=Sys.iswindows()
)::Dict{String, String}
    script = read(joinpath(_BH_ROOT, "bin", "swipl"), String)
    texts = Dict(joinpath(home, "bin", "swipl") => header_text(script, _BH_ROOT))
    if windows
        lines = filter(startswith("index("), readlines(_BH_WINDOWS_INDEX))
        isempty(lines) && error("build_home: $_BH_WINDOWS_INDEX has no index line")
        texts[joinpath(home, "library", "INDEX.pl")] =
            read(joinpath(vendor, "library", "INDEX.pl"), String) * join(lines .* "\n")
    end
    if haskey(gpl, "packages/http/http_server_health.pl")
        index = read(joinpath(http, "INDEX.pl"), String)
        occursin(_BH_HEALTH_AFTER, index) ||
            error("build_home: $http/INDEX.pl has no line to put server_health/1 after")
        texts[joinpath(home, "library", "ext", "http", "http", "INDEX.pl")] = replace(
            index, _BH_HEALTH_AFTER => _BH_HEALTH_AFTER * _BH_HEALTH_INDEX
        )
    end
    path = joinpath(home, "man", "man1", "swipl.1")
    if isempty(upstream) || !isdir(upstream)     # a folder that is named but not there: mutation.yml fetches it only for some lists
        isfile(path) && !islink(path) && (texts[path] = read(path, String))
        return texts
    end
    stamp = read(joinpath(_BH_ROOT, "tools", "SWIPL_VERSION"), String)
    version = match(r"^version:\s*(\S+)"m, stamp)
    version === nothing && error("build_home: no version: in tools/SWIPL_VERSION")
    pin = match(r"^commit:\s*(\S+)"m, stamp)
    pin === nothing && error("build_home: no commit: in tools/SWIPL_VERSION")
    page = read(`git -C $upstream show $(pin[1]):src/swipl.1.in`, String)
    page = replace(
        page, "@PL@" => "swipl", "@PLVERSION@" => version[1], "@PLARCH@" => "",
        "@BOOTFILE@" => "",
        "@prefix@" => String(rstrip(_BH_ROOT, '/'))
    )
    texts[path] = page
    return texts
end

"Build or repair the home tree at `home`; returns `home`."
function build_home(
    home::String=home_dir();
    vendor::String=_BH_VENDOR,
    plunit::String=_BH_PLUNIT,
    clib::String=_BH_CLIB,
    sgml::String=_BH_SGML,
    http::String=_BH_HTTP,
    json::String=_BH_JSON,
    zlib::String=_BH_ZLIB,
    nlp::String=_BH_NLP,
    archive::String=_BH_ARCHIVE,
    protobufs::String=_BH_PROTOBUFS,
    table::String=_BH_TABLE,
    pcre::String=_BH_PCRE,
    redis::String=_BH_REDIS,
    inclpr::String=_BH_INCLPR,
    semweb::String=_BH_SEMWEB,
    ssl::String=_BH_SSL,
    utf8proc::String=_BH_UTF8PROC,
    yaml::String=_BH_YAML,
    bdb::String=_BH_BDB,
    tipc::String=_BH_TIPC,
    paxos::String=_BH_PAXOS,
    rdf::String=_BH_RDF,
    stomp::String=_BH_STOMP,
    pengines::String=_BH_PENGINES,
    mqi::String=_BH_MQI,
    chr::String=_BH_CHR,
    clpqr::String=_BH_CLPQR,
    pldoc::String=_BH_PLDOC,
    cql::String=_BH_CQL,
    libedit::String=_BH_LIBEDIT,
    graphviz::String=_BH_GRAPHVIZ,
    odbc::String=_BH_ODBC,
    swipy::String=_BH_SWIPY,
    ltx2htm::String=_BH_LTX2HTM,
    sweep::String=_BH_SWEEP,
    pdt::String=_BH_PDT,
    jpl::String=_BH_JPL,
    doc::String=_BH_DOC,
    xpce::String=_BH_XPCE,
    gpl_from::String="",
    windows::Bool=Sys.iswindows()
)::String
    isdir(joinpath(vendor, "boot")) ||
        error("build_home: no $vendor/boot (the vendored swipl-devel is not there)")
    isdir(plunit) || error("build_home: no $plunit (the vendored plunit is not there)")
    isdir(clib) || error("build_home: no $clib (the vendored clib is not there)")
    isdir(sgml) || error("build_home: no $sgml (the vendored sgml is not there)")
    isdir(http) || error("build_home: no $http (the vendored http is not there)")
    isdir(json) || error("build_home: no $json (the vendored json is not there)")
    isdir(zlib) || error("build_home: no $zlib (the vendored zlib is not there)")
    isdir(nlp) || error("build_home: no $nlp (the vendored nlp is not there)")
    isdir(archive) || error("build_home: no $archive (the vendored archive is not there)")
    isdir(protobufs) ||
        error("build_home: no $protobufs (the vendored protobufs is not there)")
    isdir(table) || error("build_home: no $table (the vendored table is not there)")
    isdir(pcre) || error("build_home: no $pcre (the vendored pcre is not there)")
    isdir(redis) || error("build_home: no $redis (the vendored redis is not there)")
    isdir(inclpr) || error("build_home: no $inclpr (the vendored inclpr is not there)")
    isdir(semweb) || error("build_home: no $semweb (the vendored semweb is not there)")
    isdir(ssl) || error("build_home: no $ssl (the vendored ssl is not there)")
    isdir(utf8proc) ||
        error("build_home: no $utf8proc (the vendored utf8proc is not there)")
    isdir(yaml) || error("build_home: no $yaml (the vendored yaml is not there)")
    isdir(bdb) || error("build_home: no $bdb (the vendored bdb is not there)")
    isdir(tipc) || error("build_home: no $tipc (the vendored tipc is not there)")
    isdir(paxos) || error("build_home: no $paxos (the vendored paxos is not there)")
    isdir(rdf) || error("build_home: no $rdf (the vendored rdf is not there)")
    isdir(stomp) || error("build_home: no $stomp (the vendored stomp is not there)")
    isdir(pengines) ||
        error("build_home: no $pengines (the vendored pengines is not there)")
    isdir(mqi) || error("build_home: no $mqi (the vendored mqi is not there)")
    isdir(chr) || error("build_home: no $chr (the vendored chr is not there)")
    isdir(clpqr) || error("build_home: no $clpqr (the vendored clpqr is not there)")
    isdir(pldoc) || error("build_home: no $pldoc (the vendored pldoc is not there)")
    isdir(cql) || error("build_home: no $cql (the vendored cql is not there)")
    isdir(libedit) || error("build_home: no $libedit (the vendored libedit is not there)")
    isdir(graphviz) ||
        error("build_home: no $graphviz (the vendored graphviz is not there)")
    isdir(odbc) || error("build_home: no $odbc (the vendored odbc is not there)")
    isdir(swipy) || error("build_home: no $swipy (the vendored swipy is not there)")
    isdir(ltx2htm) || error("build_home: no $ltx2htm (the vendored ltx2htm is not there)")
    isdir(sweep) || error("build_home: no $sweep (the vendored sweep is not there)")
    isdir(pdt) || error("build_home: no $pdt (the vendored pdt is not there)")
    isdir(jpl) || error("build_home: no $jpl (the vendored jpl is not there)")
    isdir(joinpath(xpce, "prolog")) ||
        error("build_home: no $xpce/prolog (the vendored xpce is not there)")
    home = String(rstrip(abspath(home), '/'))
    gpl = home_gpl(home, gpl_from)                          # before anything is changed
    want = home_links(
        home;
        vendor,
        plunit,
        clib,
        sgml,
        http,
        json,
        zlib,
        nlp,
        archive,
        protobufs,
        table,
        pcre,
        redis,
        inclpr,
        semweb,
        ssl,
        utf8proc,
        yaml,
        bdb,
        tipc,
        paxos,
        rdf,
        stomp,
        pengines,
        mqi,
        chr,
        clpqr,
        pldoc,
        cql,
        libedit,
        graphviz,
        odbc,
        swipy,
        ltx2htm,
        sweep,
        pdt,
        jpl,
        doc,
        xpce,
        gpl,
        windows
    )
    texts = home_texts(home; gpl, http, vendor, windows)
    # the index written for the GPL file, where none is written now, is ours to remove
    healthindex = joinpath(home, "library", "ext", "http", "http", "INDEX.pl")
    dirs = Set{String}([home])
    for link in Iterators.flatten((keys(want), keys(texts)))
        d = dirname(link)
        while d != home && !(d in dirs)
            push!(dirs, d)
            d = dirname(d)
        end
    end
    if ispath(home)
        # 1. remove what nothing wants: a link with another text, a link not wanted, a directory not wanted and empty
        for (d, subdirs, files) in walkdir(home; topdown=false)
            for e in files
                p = joinpath(d, e)
                haskey(texts, p) && !islink(p) && continue
                # a file of a tree without the GPL files lies behind a directory link, so a real file here is the written one
                if p == healthindex && !islink(p)
                    rm(p)
                    continue
                end
                if !islink(p) && endswith(e, ".qlf")    # compiled by build_qlf: kept while its source is wanted
                    haskey(want, string(chop(p; tail=4), ".pl")) || rm(p)
                    continue
                end
                islink(p) ||
                    error("build_home: $p is a file, not a link: $home is not a home tree")
                get(want, p, nothing) == readlink(p) || rm(p)
            end
            # walkdir (follow_symlinks=false) lists EVERY symlink in `files`, a link to a directory included: `subdirs`
            # holds real directories only
            for e in subdirs
                p = joinpath(d, e)
                if !(p in dirs) && isempty(readdir(p))
                    rm(p)
                end
            end
        end
    end
    # 2. make what is missing
    mkpath(home)
    for (link, text) in sort!(collect(want))
        islink(link) && continue
        ispath(link) && error("build_home: $link is in the way of a link")
        mkpath(dirname(link))
        symlink(text, link)
    end
    for (file, text) in texts
        isfile(file) && read(file, String) == text && continue
        mkpath(dirname(file))
        write(file, text)
        startswith(text, "#!") && chmod(file, 0o755)
    end
    return home
end

"""
    build_qlf(home) -> String

Compile the library of the home tree at `home` to `.qlf` files beside the sources, as an installation of swipl has them
(tools/qlf_home.pl); a `.qlf` that is up to date is not written again. Runs the kernel in a new Julia process.
"""
function build_qlf(home::String=home_dir())::String
    code = "using LogicKernel; exit(LogicKernel.start_swipl(ARGS[2:end], ARGS[1]))"
    driver = joinpath(_BH_ROOT, "tools", "qlf_home.pl")
    list = joinpath(_BH_ROOT, "tools", "swipl_qlf_files.txt")
    flags = [
        "--home=$home", "--no-packs", "-f", "none", "-F", "none", "--on-error=status",
        "-l", driver, "-g", "qlf_home('$list')", "-t", "halt"
    ]
    cmd = Cmd(
        `$(Base.julia_cmd()) --project=$_BH_ROOT --startup-file=no --threads=4,1 -e $code -- $(joinpath(_BH_ROOT, "bin", "swipl")) swipl $flags`;
        dir=home
    )
    # the child does not end with this process (measured: a build cut by `timeout` left it writing .qlf files for hours)
    child = run(pipeline(cmd; stdout=stdout, stderr=stderr); wait=false)
    stop() = process_running(child) && kill(child, Base.SIGKILL)
    atexit(stop)
    try
        success(child) || error("build_qlf: the compilation of $home ended with an error")
    finally
        stop()
    end
    return home
end

"`[--qlf] [--upstream=<checkout of swipl-devel>] [dest]`."
function _bh_main(args::Vector{String})::String
    from, qlf, dest = "", false, String[]
    for a in args
        if startswith(a, "--upstream=")
            from = a[(ncodeunits("--upstream=") + 1):end]
            isempty(from) && error("build_home: --upstream= names no checkout")
        elseif a == "--qlf"
            qlf = true
        elseif startswith(a, "-")
            error("build_home: unknown option $a")
        else
            push!(dest, a)
        end
    end
    length(dest) <= 1 || error("build_home: one destination at most")
    home = build_home(dest...; gpl_from=from)
    qlf && build_qlf(home)
    return home
end

if abspath(PROGRAM_FILE) == @__FILE__
    println(_bh_main(ARGS))
end
