# tools/mutants/S13RDF28.py — the mutation battery of the saving, loading and MD5 digests of packages/semweb/rdf_db.c
# (packages/semweb/rdf_db_save.jl, rdf_db_load.jl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T28 = "test/library/test_s13rdf28_wb.jl"
TARGETS = [T28]
S = "packages/semweb/rdf_db_save.jl"
L = "packages/semweb/rdf_db_load.jl"

MUTANTS = [
    dict(id="RDF28-1 32 is written in one byte", file=S, targets=TARGETS,
         old="if absn < (1 << 5)", new="if absn <= (1 << 5)"),
    dict(id="RDF28-2 8192 is written in two bytes", file=S, targets=TARGETS,
         old="elseif absn < (1 << 13)", new="elseif absn <= (1 << 13)"),
    dict(id="RDF28-3 the long form takes no room for the sign", file=S, targets=TARGETS,
         old="(((m - 1) * 8) - 1)) & 0x1ff", new="((m - 1) * 8)) & 0x1ff"),
    dict(id="RDF28-4 a double is written highest byte first", file=S, targets=TARGETS,
         old="(bits >> (8 * i)) & 0xff", new="(bits >> (8 * (7 - i))) & 0xff"),
    dict(id="RDF28-5 a short negative integer is not sign extended", file=L, targets=TARGETS,
         old="        first >>= (64 - 6)\n", new=""),
    dict(id="RDF28-6 the two and three byte forms are shifted wrongly", file=L, targets=TARGETS,
         old="(sizeof(first) - 1 - bytes) * 8 + 2", new="(sizeof(first) - 1 - bytes) * 8"),
    dict(id="RDF28-7 a double cut short is read as a number", file=L, targets=TARGETS,
         old="        c == -1 && return nothing\n", new=""),
    dict(id="RDF28-8 a wide atom is read without its encoding", file=L, targets=TARGETS,
         old="        in_.encoding = ENC_UTF8\n", new=""),
    dict(id="RDF28-9 any magic is taken", file=L, targets=TARGETS,
         old="Sgetc(in_) != Int(s) && return false", new="Sgetc(in_)"),
    dict(id="RDF28-10 version 1 is taken", file=L, targets=TARGETS,
         old="if ctx.version < 2 || ctx.version > 3", new="if ctx.version < 1 || ctx.version > 3"),
    dict(id="RDF28-11 the MD5 of the file is not kept", file=L, targets=TARGETS,
         old="            ctx.has_digest = true\n", new=""),
    dict(id="RDF28-12 the time of the source is dropped", file=L, targets=TARGETS,
         old="            g.modified = ctx.modified\n", new=""),
    dict(id="RDF28-13 the digest leaves out the graph", file=S, targets=TARGETS,
         old="        _md5_add(state, UInt8[UInt8('S')])\n", new=""),
    dict(id="RDF28-14 the digest leaves out the language or type", file=S, targets=TARGETS,
         old="        _md5_add(state, _rdf_blob(ld, ID_ATOM(lit.type_or_lang)))\n", new=""),
    dict(id="RDF28-15 the source is written without its time", file=S, targets=TARGETS,
         old="        save_double(out, s.modified)\n", new=""),
    dict(id="RDF28-16 version 3 repeats a predicate in full", file=S, targets=TARGETS,
         old="if ctx.version > 2\n        s = lookup_saved_predicate(ctx, p)",
         new="if ctx.version > 3\n        s = lookup_saved_predicate(ctx, p)"),
]
