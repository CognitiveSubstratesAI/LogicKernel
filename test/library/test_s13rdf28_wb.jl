# ORIGINAL: white-box tests of packages/semweb/rdf_db_save.jl and rdf_db_load.jl (S13RDF28). The integer bytes are
# those of rdf_db.c's save_int, compiled at the pin; the saved files and the digests are swipl 10.1.20's
# (rdf_save_db_/3 and rdf_md5/2 of the foreign library), one graph per file. None is taken from our output.
# NOT RUN when written (edit-only): every expectation is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RDF28 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine, a new database and the lookup of an atom's word by its text."
function _rdf28_setup()
    ld = LK.PL_local_data{_RDF28}(LK.PL_global_data{_RDF28}())
    db = LK.new_db()
    atom(s) = LK._atom_word!(ld, LK.mk_sym(_RDF28, Symbol(s)))
    return ld, db, atom
end

_rdf28_reader(bytes::Vector{UInt8}) = LK.Sopen_string(copy(bytes), length(bytes), "r")

"The bytes `f` writes to a memory stream."
function _rdf28_written(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    f(s)
    LK.Sclose(s)
    b = bufp[]
    return (b === nothing || sizep[] == 0) ? UInt8[] : b[1:sizep[]]
end

"`load_db` of `bytes`: its answer and the context."
function _rdf28_load(ld, db, bytes::Vector{UInt8})
    ctx = LK.ld_context()
    LK.init_atomset(ctx.graph_table)
    LK.init_triple_buffer(ctx.triples)
    rc = LK.load_db(ld, db, _rdf28_reader(bytes), ctx)
    return rc, ctx
end

"What `rdf_load_db` does with a context that was read: the graph, then the triples."
function _rdf28_add(ld, db, ctx)
    @test LK.prepare_loaded_triples(ld, db, ctx)
    q = LK.open_query(ld, db)
    LK.add_triples(ld, db, q, ctx.triples.items, length(ctx.triples.items))
    LK.close_query(ld, db, q)
    g = ctx.graph
    if g !== nothing && ctx.has_digest
        LK.sum_digest(g.digest, ctx.digest)
        g.md5 = true
    end
    return g
end

"The bytes `save_db` writes of the graph `src`."
function _rdf28_save(ld, db, src, version)
    q = LK.open_query(ld, db)
    ok = false
    out = _rdf28_written(s -> (ok = LK.save_db(ld, db, q, s, src, version)))
    LK.close_query(ld, db, q)
    @test ok
    return out
end

# (n, the bytes of save_int(n)), from the C
const _RDF28_INTS = [
    (0, "00"), (1, "01"), (-1, "3f"), (31, "1f"), (32, "4020"), (-31, "21"), (-32, "7fe0"),
    (8191, "5fff"), (8192, "802000"), (-8191, "6001"), (-8192, "bfe000"),
    (2097151, "9fffff"), (2097152, "c3200000"), (-2097151, "a00001"),
    (-2097152, "c3e00000"),
    (8388607, "c37fffff"), (8388608, "c400800000"), (-8388608, "c4ff800000"),
    (2147483648, "c50080000000"), (-2147483648, "c5ff80000000"),
    (36028797018963968, "c80080000000000000"), (4611686018427387904, "c84000000000000000"),
    (9223372036854775807, "c87fffffffffffffff"),
    (-9223372036854775807, "c88000000000000001"),
    (typemin(Int64), "c88000000000000000")
]

# (graph, version, rdf_md5 of the graph, the saved file, its number of triples), from swipl
const _RDF28_FILES = [
    ("g_res", 2, "c93600209fe037e7fc2682d118ab207a",
        "5244462d64756d700a02534105675f7265734dc93600209fe037e7fc2682d118ab207a544101734101705241016f58000045",
        1),
    ("g_res", 3, "c93600209fe037e7fc2682d118ab207a",
        "5244462d64756d700a03534105675f7265734dc93600209fe037e7fc2682d118ab207a54410173504101705241016f58000045",
        1),
    ("g_wide", 2, "b78c0c5a0c73e54b94ccd79d9e4f5f3d",
        "5244462d64756d700a02534106675f776964654db78c0c5a0c73e54b94ccd79d9e4f5f3d544101e94101704c5702e282accf8958000045",
        1),
    ("g_wsub", 2, "7b3c67d59a920dc18e3f4ba2fe743c27",
        "5244462d64756d700a02534106675f777375624d7b3c67d59a920dc18e3f4ba2fe743c27545701ceb14101704c410058000045",
        1),
    ("g_lang", 2, "670b325b6dcc8d3a8346f8d942495af2",
        "5244462d64756d700a02534106675f6c616e674d670b325b6dcc8d3a8346f8d942495af2544101734101706c4102656e4c410568656c6c6f58000045",
        1),
    ("g_type", 2, "b08cf22da1b1b668b51427f84857cd3d",
        "5244462d64756d700a02534106675f747970654db08cf22da1b1b668b51427f84857cd3d54410173410170744108687474703a2f2f744c41017658000045",
        1),
    ("g_int", 2, "8b371a6395c3bd5cab37e42959ec5d87",
        "5244462d64756d700a02534105675f696e744d8b371a6395c3bd5cab37e42959ec5d87544101734101704980200058000045",
        1),
    ("g_neg", 2, "d3ba7b66d09a0535d84e7b314f730c97",
        "5244462d64756d700a02534105675f6e65674dd3ba7b66d09a0535d84e7b314f730c9754410173410170497fe058000045",
        1),
    ("g_dbl", 2, "a424ef877205733c8d558119b7fbf25d",
        "5244462d64756d700a02534105675f64626c4da424ef877205733c8d558119b7fbf25d5441017341017046000000000000f83f58000045",
        1),
    ("g_mz", 2, "ee85d3e958d4be9e1e5321c23e4e48d4",
        "5244462d64756d700a02534104675f6d7a4dee85d3e958d4be9e1e5321c23e4e48d45441017341017046000000000000008058000045",
        1),
    ("g_two", 2, "7ced8b1c2d938437828c0f90180b1ff0",
        "5244462d64756d700a02534105675f74776f4d7ced8b1c2d938437828c0f90180b1ff0544101614101705241016258000054410163580252580158000045",
        2),
    ("g_two", 3, "7ced8b1c2d938437828c0f90180b1ff0",
        "5244462d64756d700a03534105675f74776f4d7ced8b1c2d938437828c0f90180b1ff054410161504101705241016258000054410163580052580158000045",
        2)
]

# ORIGINAL: S13RDF28's mutant list — no swipl-devel counterpart.
@testset "s13rdf28: save_int and load_int at the byte limits" begin
    for (n, hex) in _RDF28_INTS
        bytes = hex2bytes(hex)
        @test _rdf28_written(s -> LK.save_int(s, Int64(n))) == bytes
        # a byte after the integer: load_int takes no more than its own
        s = _rdf28_reader(vcat(bytes, 0x5a))
        @test LK.load_int(s) === Int64(n)
        @test LK.Sgetc(s) == 0x5a
    end
end

@testset "s13rdf28: save_double and load_double" begin
    for (f, hex) in [(1.5, "000000000000f83f"), (-0.0, "0000000000000080"),
        (1.0e300, "9c7500883ce4377e"),
        (-2.5, "00000000000004c0")]
        @test _rdf28_written(s -> LK.save_double(s, f)) == hex2bytes(hex)
        @test LK.load_double(_rdf28_reader(hex2bytes(hex))) === f
    end
    @test LK.load_double(_rdf28_reader(hex2bytes("00000000000004"))) === nothing
end

@testset "s13rdf28: load_atom, its text, wide and numbered forms" begin
    ld, db, atom = _rdf28_setup()
    ctx = LK.ld_context()
    # "A" 3 "abc", "A" 1 é, "W" 2 € ω, "X" 0, "X" 2, "X" 9
    s = _rdf28_reader(hex2bytes("41036162634101e95702e282accf89580058025809"))
    @test LK.load_atom(ld, s, ctx) == atom("abc")
    @test LK.load_atom(ld, s, ctx) == atom("é")
    @test LK.load_atom(ld, s, ctx) == atom("€ω")
    @test s.encoding != LK.ENC_UTF8                  # the encoding is put back
    @test LK.load_atom(ld, s, ctx) == atom("abc")
    @test LK.load_atom(ld, s, ctx) == atom("€ω")
    @test LK.Sferror(s) == 0
    @test LK.load_atom(ld, s, ctx) == LK.word(0)
    @test LK.Sferror(s) == 1
    @test s.message == "Illegal atom reference in RDF triple file"
end

@testset "s13rdf28: load_error, load_length and a length without memory" begin
    s = _rdf28_reader(hex2bytes("053f"))
    @test LK.load_length(s, 1) === Int64(5)
    @test LK.Sferror(s) == 0
    @test LK.load_length(s, 1) === Int64(-1)
    @test s.message == "Illegal length in RDF triple file"
    @test !LK.load_error(s, "another")               # the first message stays
    @test s.message == "Illegal length in RDF triple file"
    @test LK.load_malloc(UInt8, typemax(Int)) === nothing
    @test length(LK.load_malloc(UInt32, 3)::Vector{UInt32}) == 3
end

@testset "s13rdf28: a triple that is cut short gives its literal back" begin
    ld, db, atom = _rdf28_setup()
    # version 3: "T" a, "P" b, "L" x, then no graph
    head = "5244462d64756d700a03" * "54410161" * "50410162" * "4c410178"
    rc, ctx = _rdf28_load(ld, db, hex2bytes(head * "51"))
    @test !rc && isempty(ctx.triples.items)
    lit = only(ctx.literals.loaded_objects)
    @test lit.references == 0                        # the triple held the one reference
end

@testset "s13rdf28: a stream in error: at a triple's line number, and at the end mark" begin
    ld, db, atom = _rdf28_setup()
    # "T" a, "P" b, "L" x, the graph g, then a line number of 9 bytes (0xc9): load_int sets the stream's error, and
    # load_triple drops the triple it has read (rdf_db.c:5985)
    head = "5244462d64756d700a03" * "54410161" * "50410162" * "4c410178" * "410167"
    rc, ctx = _rdf28_load(ld, db, hex2bytes(head * "c9"))
    @test !rc && isempty(ctx.triples.items)
    @test only(ctx.literals.loaded_objects).references == 0

    # the end mark of a stream that is in error already: the load fails (rdf_db.c:6067)
    ld, db, atom = _rdf28_setup()
    s = _rdf28_reader(hex2bytes("5244462d64756d700a0345"))
    LK.Sseterr(s, LK.SIO_FERR, "an error of the stream")
    ctx = LK.ld_context()
    LK.init_atomset(ctx.graph_table)
    LK.init_triple_buffer(ctx.triples)
    @test !LK.load_db(ld, db, s, ctx)
    @test LK.PL_exception(ld, 0) == 0
end

@testset "s13rdf28: the files of swipl" begin
    for (name, version, md5, hex, n) in _RDF28_FILES
        ld, db, atom = _rdf28_setup()
        bytes = hex2bytes(hex)
        rc, ctx = _rdf28_load(ld, db, bytes)
        @test rc
        @test ctx.version == version
        @test ctx.graph_name == atom(name)
        @test ctx.has_digest
        @test ctx.digest == hex2bytes(md5)
        @test length(ctx.triples.items) == n

        g = _rdf28_add(ld, db, ctx)
        @test g.digest == hex2bytes(md5)

        # the sum of the triples' digests is the graph's (byte by byte, mod 256); after the adding, which finds the
        # predicate of a version 2 triple
        total = zeros(UInt8, 16)
        for t in ctx.triples.items
            d = zeros(UInt8, 16)
            LK.md5_triple(ld, t, d)
            LK.sum_digest(total, d)
        end
        @test total == hex2bytes(md5)

        @test _rdf28_save(ld, db, atom(name), version) == bytes

        # rdf_md5(-, X): the sum over the graphs of the database, here the one graph (rdf_db.c:6369-6380)
        push!(LK._query_gd(ld).rdf_dbs, db)
        av = LK.PL_new_term_refs(ld, 2)
        @test LK.rdf_md5(ld, av, 2, LK.control_t{_RDF28}(0, UInt(0), nothing)) == LK.FTRUE
        text = LK.PL_get_atom(ld, av + 1)
        @test text !== nothing && lk_eq(text, LK.mk_sym(_RDF28, Symbol(md5)))
    end
end

@testset "s13rdf28: a file without a digest" begin
    ld, db, atom = _rdf28_setup()
    name, version, md5, hex, n = _RDF28_FILES[1]
    bytes = hex2bytes(replace(hex, "4d" * md5 => ""))
    rc, ctx = _rdf28_load(ld, db, bytes)
    @test rc
    @test !ctx.has_digest
    g = _rdf28_add(ld, db, ctx)
    @test g.digest == hex2bytes(md5)                 # computed as the triple was added
end

@testset "s13rdf28: the source of a graph" begin
    ld, db, atom = _rdf28_setup()
    # magic, 2, "S" g, "F" file:x, "t" 2.5, "E"
    head = "5244462d64756d700a02" * "53410167"
    source = "46410666696c653a78" * "740000000000000440"
    rc, ctx = _rdf28_load(ld, db, hex2bytes(head * source * "45"))
    @test rc
    @test ctx.graph_source == atom("file:x")
    @test ctx.modified === 2.5
    g = _rdf28_add(ld, db, ctx)
    @test g.source == atom("file:x")
    @test g.modified === 2.5
    @test _rdf28_save(ld, db, atom("g"), 2) ==
        hex2bytes(head * source * "4d" * "00"^16 * "45")
end

@testset "s13rdf28: a bad magic, a bad version, a file cut short" begin
    ld, db, atom = _rdf28_setup()
    for hex in ["5844462d64756d700a0245", "5244462d64756d70200245", "524446"]
        rc, _ = _rdf28_load(ld, db, hex2bytes(hex))
        @test !rc
        @test LK.PL_exception(ld, 0) == 0
    end
    for hex in ["5244462d64756d700a0145", "5244462d64756d700a0445"]
        rc, _ = _rdf28_load(ld, db, hex2bytes(hex))
        @test !rc
        @test LK.PL_exception(ld, 0) != 0            # domain_error(rdf_db_save_version, V)
        LK.PL_clear_exception(ld)
    end
    rc, _ = _rdf28_load(ld, db, hex2bytes("5244462d64756d700a02"))   # no "E"
    @test !rc
    @test LK.PL_exception(ld, 0) == 0                # PL_release_stream raises the error of the stream
end

# (text, times, MD5) from swipl 10.1.12 rdf_atom_md5/3
const _RDF28_ATOM_MD5 = [
    ("abc", 1, "900150983cd24fb0d6963f7d28e17f72"),
    ("abc", 2, "af5da9f45af7a300e3aded972f8ff687"),
    ("", 1, "d41d8cd98f00b204e9800998ecf8427e"),
    ("é", 1, "66ddcd97cfdeabb2f6fb8a999b4bc76f")
]

@testset "s13rdf28: rdf_atom_md5/3" begin
    ld = LK.PL_local_data{_RDF28}(LK.PL_global_data{_RDF28}())
    LK.PL_open_foreign_frame(ld)
    ctx = LK.control_t{_RDF28}(0, UInt(0), nothing)
    av = LK.PL_new_term_refs(ld, 3)
    # the answer for `text` (put as an atom) and `times`, with the printed exception or ""
    function md5(text, times, want)
        @test LK.PL_put_atom(ld, av, lk_sym(_RDF28, Symbol(text)))
        @test LK.PL_put_integer(ld, av + 1, times)
        @test LK.PL_put_atom(ld, av + 2, lk_sym(_RDF28, Symbol(want)))
        rc = LK.rdf_atom_md5(ld, av, 3, ctx)
        ex = LK.PL_exception(ld, 0)
        ex == 0 && return rc, ""
        ball = sprint(print, lk_answer(ld, ex))
        LK.PL_clear_exception(ld)
        return rc, ball
    end
    for (text, times, want) in _RDF28_ATOM_MD5
        @test md5(text, times, want) == (LK.FTRUE, "")
    end
    @test md5("abc", 1, _RDF28_ATOM_MD5[2][3]) == (LK.FFALSE, "")
    rc, ball = md5("a", 0, "x")     # domain_error(positive_integer, 0)
    @test rc == LK.FFALSE
    @test occursin("domain_error", ball) && occursin("positive_integer", ball)
end
