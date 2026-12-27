# ORIGINAL: S13BDB's mutant list — no swipl-devel counterpart.
# tools/mutants/S13BDB.py — the mutation battery of S13BDB (packages/bdb: bdb4pl.c). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13bdb_swipl.jl"]
M17 = ["test/core_lang/test_s13mut17.jl"]     # no libdb call: a closed handle is looked at, not followed
TARGETS = T + M17
B = "packages/bdb/bdb4pl.jl"

MUTANTS = [
    dict(id="BDB-1 the handles of a closed environment are kept", file=B, targets=M17,
         old="        p.dbenv == ptr && (p.db = C_NULL)\n", new=""),
    dict(id="BDB-2 a closed database is answered to every caller", file=B, targets=M17,
         old="p !== nothing && p.symbol && (!need_db || p.db != C_NULL) && return p",
         new="p !== nothing && p.symbol && return p"),
    dict(id="BDB-3 a negative status raises", file=B, targets=T,
         old="    rval < 0 && return false                                        # normal failure\n",
         new=""),
    dict(id="BDB-4 the sub database name is not terminated", file=B, targets=T,
         old="subdb = push!(r[2][1:r[1]], 0x00)", new="subdb = nothing"),
    dict(id="BDB-5 an unknown option is ignored", file=B, targets=T,
         old='                PL_domain_error(ld, "db_option", head)\n                return (false, nothing)\n',
         new='                continue\n'),
    dict(id="BDB-6 the database flags are not set", file=B, targets=T,
         old="            flags |= fv\n        end\n    end\n    PL_get_nil_ex(ld, tail) || return (false, nothing)\n",
         new="        end\n    end\n    PL_get_nil_ex(ld, tail) || return (false, nothing)\n"),
    dict(id="BDB-7 an enum redo after close is not refused", file=B, targets=T,
         old="""        if c.db.db == C_NULL
            _bdb_out(ld, handle, c, 0, Cint(0), false)
            PL_permission_error(ld, "access", "closed_bdb", handle)
            return FFALSE
        end
        return _bdb_enum_next(ld, handle, key, value, c, 0)""",
         new="""        if c.db.db == C_NULL
            _bdb_out(ld, handle, c, 0, Cint(0), false)
            return FFALSE
        end
        return _bdb_enum_next(ld, handle, key, value, c, 0)"""),
    dict(id="BDB-8 the version has no patch level", file=B, targets=M17,
         old="5 * 10000 + 3 * 100 + 28", new="5 * 10000"),
    dict(id="BDB-9 config/1 is not validated", file=B, targets=T,
         old='            PL_domain_error(ld, "db_config", h)\n            return false\n',
         new='            return true\n'),
    dict(id="BDB-10 an environment property of a flag is always false", file=B, targets=T,
         old="PL_unify_bool(ld, a, (env.flags & flag) != 0)", new="PL_unify_bool(ld, a, false)"),
    dict(id="BDB-11 the home of an environment is not kept", file=B, targets=T,
         old="    env.home = home === nothing ? nothing : String(home)\n", new=""),
    dict(id="BDB-12 an initialised environment is initialised again", file=B, targets=T,
         old='            PL_permission_error(ld, "initialize", "environment", e)\n        return FFALSE\n',
         new='            false\n'),
]
