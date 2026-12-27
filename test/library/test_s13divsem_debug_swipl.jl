# ORIGINAL: a differential of the debug support of library(semweb/rdf_db): rdf_debug/1 with the messages of its
# levels, rdf_print_predicate_cloud/2, rdf_checks_literal_references/1, rdf_lookup_resource/1.
# test/library/test_s13divsem_debug_swipl.jl — one program (test_s13divsem_debug_swipl.pl) whose rows write to the
# error stream; the kernel's lines are compared with test_s13divsem_debug_swipl.err, written by swipl 10.1.12
# (/usr/local/bin/swipl; its Prolog files of packages/semweb are byte-identical to the pin's). An address or a hash
# value (a hexadecimal number of five digits or more) is `0x?` on both sides.
# NOT RUN on the kernel when written (edit-only, S13DIVSEM): every expectation on the kernel is UNVERIFIED.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DSD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DSD_PL = joinpath(@__DIR__, "test_s13divsem_debug_swipl.pl")
const _DSD_ERR = joinpath(@__DIR__, "test_s13divsem_debug_swipl.err")

"An engine with the program loaded, and the buffer behind its error stream."
function _dsd_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _DSD_PL)
    @test st === :ok && ball === nothing
    err = IOBuffer()
    s = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, err)
    s isa LK.IOSTREAM && (s.encoding = LK.ENC_UTF8)
    return ld, err
end

"The goal `user:Name`."
_dsd_goal(::Type{T}, name::Symbol) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), lk_sym(T, name)])

# The generation in which each `lit_` row asserts its one triple (the row lit_term of the .err shows its own: rd_gen=13).
const _DSD_LIT_GEN = Dict(
    "== lit_" * r => 7 + i for (i, r) in enumerate((
        "plain", "lang", "type", "integer", "float", "term", "latin1", "wide", "nul",
        "shared"
    ))
)

# The other rows that walk a hash at level 2 or more.
const _DSD_WALK_ROWS = (
    "== search", "== search_prefix", "== sub_property", "== duplicate", "== new_predicate"
)

"Is `l` a line that a walk writes for any living triple in its bucket?"
function _dsd_walk_line(l::AbstractString)::Bool
    m = match(r"^q: rd_gen=(\d+); tr_gen=T0\+0; t: (\d+)\.\.GEN_MAX$", l)
    m === nothing || return parse(Int, m[2]) <= parse(Int, m[1])
    return occursin(r"^Search(?: \(prefetch\))?: <.* \(\d+\.\.GEN_MAX L\) &0x\?>$", l)
end

"""
Whether `got` is `want`: every line of `want`, in its order, and between them in the rows of `_DSD_WALK_ROWS` only lines of
living triples that share the bucket walked (`_dsd_walk_line`). A predicate's hash comes from its cloud's address, so any triple may
share one. 56 of 240 runs of swipl 10.1.12 (with 1 to 240 more atoms) write such lines, by chance of the hash, and none lacks a line
outside row lit_term. An empty side is never the same. The first difference goes to `io`.
"""
function _dsd_same(got::Vector{String}, want::Vector{String}, io::IO=devnull)::Bool
    if isempty(got) || isempty(want)
        println(io, "  nothing to compare: ", length(got), " and ", length(want), " lines")
        return false
    end
    row, j = "", 1
    for (i, l) in enumerate(got)
        if j <= length(want) && l == want[j]
            startswith(l, "== ") && (row = l)
            j += 1
        elseif !(row in _DSD_WALK_ROWS && _dsd_walk_line(l))
            println(
                io, "  ", row, ", line ", i, " kernel: ", l, "\n  want: ",
                get(want, j, "(none)")
            )
            return false
        end
    end
    j > length(want) || println(io, "  not written by the kernel: ", want[j])
    return j > length(want)
end

"""
The text with addresses and hash values blanked, as lines. In a `lit_` row the `q:` line of a living triple read in the
row's own generation is left out: there rdf_assert4 (rdf_db.c) looks for a duplicate in one bucket, and which other triples share
the bucket depends on the atom handles. swipl 10.1.12 itself writes none in row lit_term when the program first makes 1, 2 or 7
more atoms. A `q:` line with another generation, of a dead triple or in another row stays.
"""
function _dsd_lines(text::String)::Vector{String}
    out = String[]
    gen = 0
    for l in split(replace(text, r"0x[0-9a-f]{5,}" => "0x?"), '\n')
        startswith(l, "== ") && (gen = get(_DSD_LIT_GEN, l, 0))
        m = match(r"^q: rd_gen=(\d+); tr_gen=T0\+0; t: (\d+)\.\.GEN_MAX$", l)
        gen != 0 && m !== nothing && parse(Int, m[1]) == gen && parse(Int, m[2]) <= gen &&
            continue
        push!(out, l)
    end
    return out
end

@testset "S13DIVSEM: which q: lines the comparison leaves out" begin
    row(q, name="lit_term") = "== $name\n$q\nInsert"
    kept(text) = _dsd_lines(text) == split(text, '\n')
    q = "q: rd_gen=13; tr_gen=T0+0; t: 8..GEN_MAX"
    @test _dsd_lines(row(q)) == ["== lit_term", "Insert"]
    @test kept(row(q, "lit_float"))                             # another generation than the row's
    @test kept(row(q, "duplicate"))                             # a row that is not lit_
    @test kept(row("q: rd_gen=12; tr_gen=T0+0; t: 8..GEN_MAX"))
    @test kept(row("q: rd_gen=13; tr_gen=T0+1; t: 8..GEN_MAX"))
    @test kept(row("q: rd_gen=13; tr_gen=T0+0; t: 14..GEN_MAX"))
    @test kept(row("q: rd_gen=13; tr_gen=T0+0; t: 8..9"))
    # of the 15 in swipl's text one is left out
    err = read(_DSD_ERR, String)
    @test count(startswith("q: "), split(err, '\n')) == 15
    @test count(startswith("q: "), _dsd_lines(err)) == 14
end

@testset "S13DIVSEM: which lines the kernel may write more" begin
    q(gen, span) = "q: rd_gen=$gen; tr_gen=T0+0; t: $span"
    s = "Search: <a3 sp3 \"b\" [user] (15..GEN_MAX L) &0x?>"
    want = ["== sub_property", q(31, "31..GEN_MAX"), q(31, "30..GEN_MAX"), "-- true"]
    with(l; row=want[1], at=2) = [row; want[2:at]; l; want[(at + 1):end]]
    @test _dsd_same(want, want)
    for l in (
        q(31, "15..GEN_MAX"), q(31, "29..GEN_MAX"), q(31, "31..GEN_MAX"), s,
        replace(s, "Search" => "Search (prefetch)")
    )
        @test _dsd_same(with(l), want)
        @test !_dsd_same(with(l; row="== inverse"), ["== inverse"; want[2:end]])
    end
    # a dead triple, one not yet born, any other line
    for l in (q(31, "15..30"), q(31, "32..GEN_MAX"), "[a1-sp1]", "-- true")
        @test !_dsd_same(with(l), want)
    end
    # a line of the pinned text is missing: alone, at the end, and with another line in its place (what CI showed)
    @test !_dsd_same(want[[1, 3, 4]], want)
    @test !_dsd_same(want[1:3], want)
    @test !_dsd_same([want[1], q(31, "15..GEN_MAX"), want[3], want[4]], want)
    # an empty side
    @test !_dsd_same(String[], String[])
    @test !_dsd_same(String[], want) && !_dsd_same(want, String[])
    # swipl's own text with one such line more after the head of a row: accepted in the five rows, refused in every other
    text = _dsd_lines(read(_DSD_ERR, String))
    heads = filter(startswith("== "), text)
    @test length(_DSD_WALK_ROWS) == 5 && issubset(_DSD_WALK_ROWS, heads)
    @test length(heads) > 20
    for h in heads, l in (q(31, "15..GEN_MAX"), s)
        at = findfirst(==(h), text)::Int
        @test (h, _dsd_same([text[1:at]; l; text[(at + 1):end]], text)) ==
            (h, h in _DSD_WALK_ROWS)
    end
end

@testset "S13DIVSEM: the messages of the RDF database's debug support against swipl" begin
    ld, err = _dsd_load(_DSD)
    n = 0
    for _ in LK.query_answers(ld, _dsd_goal(_DSD, :main))
        n += 1
    end
    @test n == 1
    LK.Sflush(ld.IO_streams[LK.SNO_USER_ERROR + 1]::LK.IOSTREAM)
    got = _dsd_lines(String(take!(err)))
    want = _dsd_lines(read(_DSD_ERR, String))
    @test length(want) > 100
    @test length(got) > 100
    @test _dsd_same(got, want, stderr)
end

# `print_triple_hash` is called by nothing (in C too). A hash is filled by the first query that uses it (create_triple_hashes),
# so `two_triples` ends with one. An argument that is no predicate raises: C goes on with a
# record it did not fill (DIVERGES in packages/semweb/debug.jl). One that is no object raises in both.
@testset "S13DIVSEM: the hash printer and the errors of the arguments" begin
    ld, err = _dsd_load(_DSD)
    db = LK.rdf_current_db(ld)
    for g in (:cloud_type_error, :refs_type_error)
        n = 0
        for _ in LK.query_answers(ld, _dsd_goal(_DSD, g))
            n += 1
        end
        @test n == 1
    end
    for _ in LK.query_answers(ld, _dsd_goal(_DSD, :two_triples))
    end
    take!(err)
    LK.print_triple_hash(ld, db, LK.index_col[LK.BY_S + 1], 0)
    LK.Sflush(ld.IO_streams[LK.SNO_USER_ERROR + 1]::LK.IOSTREAM)
    text = String(take!(err))
    @test occursin("<h1 hp h2>", text) && occursin("<h1 hp h3>", text)
    @test occursin(r"^\d+: c=2; d=1\n\t"m, text)
end
