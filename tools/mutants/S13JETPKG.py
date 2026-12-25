# ORIGINAL: S13JETPKG's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JETPKG.py — the call faults `JET.report_package` named, each put back. Format: tools/mutate_drive.py's. NOT RUN
# when written (edit-only): no mutant has a verdict yet.
FLI = ["test/core_lang/test_fli_api1_cells.jl"]
FFI = ["test/library/test_s13cppx_ffi.jl"]
REDIS = ["test/library/test_s13redis_swipl.jl"]
TAB = ["test/library/test_s13tab2_swipl.jl"]
RDF = ["test/library/test_s13rdf32_swipl.jl"]
RDFLOAD = ["test/library/test_s13rdf28_wb.jl"]
TTL = ["test/library/test_s13ttl_swipl.jl"]
XSD = ["test/library/test_s13sg3_swipl.jl"]
SGML = ["test/library/test_s13sgmltool_sgml.jl"]
ZLIB = ["test/library/test_s13zlib_swipl.jl", "test/library/test_zlib_filter.jl", "test/library/test_zlib_open.jl"]
PCRE = ["test/library/test_pcre_match.jl"]
JPL = ["test/foreign/test_jpl_convert.jl"]
SOCK = ["test/library/test_s13csock2_swipl.jl"]
TARGETS = FLI + FFI + REDIS + TAB + RDF + RDFLOAD + TTL + XSD + SGML + ZLIB + PCRE + JPL + SOCK

MUTANTS = [
    dict(id="JETPKG-T1 a range of a wide text is refused by PL_unify_termv", file="src/pl-fli.jl", targets=FLI,
         old="    return x::SubArray{UInt32, 1, Vector{UInt32}, Tuple{UnitRange{Int}}, true}\n",
         new="    return x::Vector{UInt32}\n"),
    dict(id="JETPKG-T2 test_ffi's text values hand over a String", file="packages/cpp/test_ffi.jl", targets=FFI,
         old="PL_FUNCTOR_CHARS, codeunits(name), 1, PL_TERM, a)", new="PL_FUNCTOR_CHARS, name, 1, PL_TERM, a)"),
    dict(id='JETPKG-T3 redis: the top flag is a UInt16 get_as_type refuses', file="packages/redis/redis4pl.jl", targets=REDIS,
         old='REDIS_AS_TOP = Int(0x0001)',
         new='REDIS_AS_TOP = 0x0001'),
    dict(id='JETPKG-T4 redis: the pair key flag is a UInt16', file="packages/redis/redis4pl.jl", targets=REDIS,
         old='REDIS_AS_PAIR_KEY = Int(0x0002)',
         new='REDIS_AS_PAIR_KEY = 0x0002'),
    dict(id='JETPKG-T5 redis: the pair value flag is a UInt16', file="packages/redis/redis4pl.jl", targets=REDIS,
         old='REDIS_AS_PAIR_VALUE = Int(0x0004)',
         new='REDIS_AS_PAIR_VALUE = 0x0004'),
    dict(id='JETPKG-T6 redis: the auto text flag is a UInt16', file="packages/redis/redis4pl.jl", targets=REDIS,
         old='REDIS_AS_AUTO_TEXT = Int(0x0008)',
         new='REDIS_AS_AUTO_TEXT = 0x0008'),
    dict(id='JETPKG-T7 redis: the auto number flag is a UInt16', file="packages/redis/redis4pl.jl", targets=REDIS,
         old='REDIS_AS_AUTO_NUMBER = Int(0x0010)',
         new='REDIS_AS_AUTO_NUMBER = 0x0010'),
    dict(id='JETPKG-T8 table: MR_BIND is a UInt8 match_record refuses', file="packages/table/table.jl", targets=TAB,
         old='const MR_BIND = Int(0x01)',
         new='const MR_BIND = 0x01'),
    dict(id='JETPKG-T9 table: MR_KEY_ONLY is a UInt8', file="packages/table/table.jl", targets=TAB,
         old='const MR_KEY_ONLY = Int(0x02)',
         new='const MR_KEY_ONLY = 0x02'),
    dict(id='JETPKG-T10 table: error_func gets the Int32 errno', file="packages/table/table.jl", targets=TAB,
         old='errno = Int(Libc.errno())',
         new='errno = Libc.errno()'),
    dict(id='JETPKG-T11 rdf/3 hands rdf a UInt8', file="packages/semweb/rdf_db_query.jl", targets=RDF,
         old='        Int(MATCH_EXACT | MATCH_NUMERIC)\n',
         new='        MATCH_EXACT | MATCH_NUMERIC\n'),
    dict(id='JETPKG-T12 rdf/4 hands rdf a UInt8', file="packages/semweb/rdf_db_query.jl", targets=RDF,
         old='        Int(MATCH_EXACT | MATCH_NUMERIC | MATCH_SRC)\n',
         new='        MATCH_EXACT | MATCH_NUMERIC | MATCH_SRC\n'),
    dict(id='JETPKG-T13 rdf_has/3 hands rdf a UInt8', file="packages/semweb/rdf_db_query.jl", targets=RDF,
         old=('term_t(0), term_t(0), PL__ctx,\n'
             '        Int(MATCH_EXACT | MATCH_NUMERIC | MATCH_SUBPROPERTY | MATCH_INVERSE)\n'),
         new=('term_t(0), term_t(0), PL__ctx,\n'
             '        MATCH_EXACT | MATCH_NUMERIC | MATCH_SUBPROPERTY | MATCH_INVERSE\n')),
    dict(id='JETPKG-T14 rdf_has/4 hands rdf a UInt8', file="packages/semweb/rdf_db_query.jl", targets=RDF,
         old=('PL__t0 + 3, PL__ctx,\n'
             '        Int(MATCH_EXACT | MATCH_NUMERIC | MATCH_SUBPROPERTY | MATCH_INVERSE)\n'),
         new=('PL__t0 + 3, PL__ctx,\n'
             '        MATCH_EXACT | MATCH_NUMERIC | MATCH_SUBPROPERTY | MATCH_INVERSE\n')),
    dict(id='JETPKG-T15 load_int: the shift binds to the type', file="packages/semweb/rdf_db_load.jl", targets=RDFLOAD,
         old='((first % UInt64) << shift) % Int64',
         new='(first % UInt64 << shift) % Int64'),
    dict(id='JETPKG-T16 ntriples skip_ws negates an Int', file="packages/semweb/ntriples.jl", targets=TTL,
         old='    while nt_is_ws(c)\n        c = Sgetcode(in)\n    end\n\n    return Sferror(in) == 0, c',
         new='    while nt_is_ws(c)\n        c = Sgetcode(in)\n    end\n\n    return !Sferror(in), c'),
    dict(id='JETPKG-T17 ntriples skip_comment_line negates an Int', file="packages/semweb/ntriples.jl", targets=TTL,
         old='    while nt_is_eol(c)\n        c = Sgetcode(in)\n    end\n\n    return Sferror(in) == 0, c',
         new='    while nt_is_eol(c)\n        c = Sgetcode(in)\n    end\n\n    return !Sferror(in), c'),
    dict(id='JETPKG-T18 turtle skip_ws_no_comment negates an Int', file="packages/semweb/turtle.jl", targets=TTL,
         old=('    while ttl_is_ws(c)\n'
             '        c = Sgetcode(in)\n'
             '    end\n'
             '    ts.current_char = c\n'
             '\n'
             '    return Sferror(in) == 0\n'),
         new=('    while ttl_is_ws(c)\n'
             '        c = Sgetcode(in)\n'
             '    end\n'
             '    ts.current_char = c\n'
             '\n'
             '    return !Sferror(in)\n')),
    dict(id='JETPKG-T19 turtle skip_comment_line negates an Int', file="packages/semweb/turtle.jl", targets=TTL,
         old=('    while ttl_is_eol(c)\n'
             '        c = Sgetcode(in)\n'
             '    end\n'
             '    ts.current_char = c\n'
             '\n'
             '    return Sferror(in) == 0\n'),
         new=('    while ttl_is_eol(c)\n'
             '        c = Sgetcode(in)\n'
             '    end\n'
             '    ts.current_char = c\n'
             '\n'
             '    return !Sferror(in)\n')),
    dict(id='JETPKG-T20 turtle next negates an Int', file="packages/semweb/turtle.jl", targets=TTL,
         old='    ts.current_char = Sgetcode(in)\n    return Sferror(in) == 0\n',
         new='    ts.current_char = Sgetcode(in)\n    return !Sferror(in)\n'),
    dict(id='JETPKG-T21 xsd_number_string calls the text as a function', file="packages/sgml/xsd.jl", targets=XSD,
         old='ok = !any(iszero, in)',
         new='ok = !in(0x00, in)'),
    dict(id='JETPKG-T22 xsd_number_string takes a text with a zero byte', file="packages/sgml/xsd.jl", targets=XSD,
         old='ok = !any(iszero, in)',
         new='ok = true'),
    dict(id='JETPKG-T23 zlib Sfilter_close asserts the type of an unset variable', file="packages/zlib/zlib4pl.jl", targets=ZLIB,
         old='    local rc::Int\n    if (parent.flags & SIO_INPUT) != 0                      # 356\n',
         new='    rc::Int\n    if (parent.flags & SIO_INPUT) != 0                      # 356\n'),
    dict(id='JETPKG-T24 pcre: the term capture gives the text before its length', file="packages/pcre/pcre4pl.jl", targets=PCRE,
         old='PL_put_term_from_chars(ld, t, REP_UTF8, len, s)',
         new='PL_put_term_from_chars(ld, t, REP_UTF8, s, len)'),
    dict(id='JETPKG-T25 jpl: the false of a boolean is a Bool', file="packages/jpl/jpl_convert.jl", targets=JPL,
         old='_sym_is(a, Symbol("false")) && return jboolean(0)',
         new='_sym_is(a, :false) && return jboolean(0)'),
    dict(id='JETPKG-T26 jpl: the true of a boolean is a Bool', file="packages/jpl/jpl_convert.jl", targets=JPL,
         old='_sym_is(a, Symbol("true")) && return jboolean(1)',
         new='_sym_is(a, :true) && return jboolean(1)'),
    dict(id='JETPKG-T27 socket: af_unix_connect gives a UInt8 flag', file="packages/clib/socket.jl", targets=SOCK,
         old='af_unix_address(ld, Address, Int(PL_FILE_READ))',
         new='af_unix_address(ld, Address, PL_FILE_READ)'),
    dict(id='JETPKG-T28 sgml: gripe calls the handler of a parser without a client', file="packages/sgml/parser.jl", targets=SGML,
         old='if p !== nothing && p.on_error && closure !== nothing',
         new='if p !== nothing && p.on_error'),
    dict(id='JETPKG-T29 sgml: the program sets on_decl', file="packages/sgml/sgml.jl", targets=SGML,
         old='        p.on_pi = true\n',
         new='        p.on_pi = true\n        p.on_decl = true\n'),
]
