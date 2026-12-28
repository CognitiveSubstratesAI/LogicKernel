# ORIGINAL: S13SG1 — the records, character maps, content-model engine and name space lookup of packages/sgml; upstream tests
# them only through the parser (packages/sgml/test_sgml.pl), which is a later step. Term-free.
# test/library/test_s13sg1.jl. Expected values are read from the C at 8161f403ecdb; the line numbers are theirs.
using Test, LogicKernel
const LK = LogicKernel

_sg_text(s::String) = LK.ichar[UInt32(c) for c in s]

function _sg_element(name::String)
    e = LK.dtd_element()
    sym = LK.dtd_symbol()
    sym.name = _sg_text(name)
    sym.element = e
    e.name = sym
    return e
end

function _sg_leaf(e::LK.dtd_element, card::Int=LK.MC_ONE)
    m = LK.dtd_model()
    m.type = LK.MT_ELEMENT
    m.cardinality = card
    m.content_element = e
    return m
end

function _sg_group(type::Int, card::Int, members::LK.dtd_model...)
    m = LK.dtd_model()
    m.type = type
    m.cardinality = card
    for i in 1:(length(members) - 1)
        members[i].next = members[i + 1]
    end
    m.content_group = members[1]
    return m
end

function _sg_define!(e::LK.dtd_element, content::Union{Nothing, LK.dtd_model};
    type::Int=LK.C_PCDATA, omit_open::Bool=false)
    def = LK.dtd_edef()
    def.type = type
    def.content = content
    def.omit_open = omit_open
    e.structure = def
    return e
end

# an element `p` with the content `m`: (initial state, final state)
function _sg_engine(m::LK.dtd_model)
    p = _sg_define!(_sg_element("p"), m)
    s0 = LK.make_state_engine(p)
    return s0, p.structure.final_state
end

_sg_step(s, e) = LK.make_dtd_transition(s, e)

function _sg_allowed(s)
    allow = LK.dtd_element_ref[]
    n = LK.state_allows_for(s, allow, 256)
    @test n == length(allow)
    return allow
end

@testset "S13SG1 sgml records and state engine" begin
    a, b, c = _sg_element("a"), _sg_element("b"), _sg_element("c")

    @testset "a,b (model.c 374-383)" begin
        p = _sg_define!(
            _sg_element("p"), _sg_group(LK.MT_SEQ, LK.MC_ONE, _sg_leaf(a), _sg_leaf(b))
        )
        s0 = LK.make_state_engine(p)
        final = p.structure.final_state
        @test LK.make_state_engine(p) === s0                    # 442-460: made once
        @test _sg_step(s0, b) === nothing
        s1 = _sg_step(s0, a)
        @test s1 !== nothing
        @test _sg_step(s1, a) === nothing
        @test _sg_step(s1, b) === final
        @test !LK.same_state(final, s0)
        @test !LK.same_state(final, s1)
        @test LK.same_state(final, final)
    end

    @testset "cardinalities (model.c 420-436)" begin
        s0, final = _sg_engine(_sg_leaf(a, LK.MC_ONE))
        @test _sg_step(s0, a) === final
        @test !LK.same_state(final, s0)
        s0, final = _sg_engine(_sg_leaf(a, LK.MC_OPT))
        @test _sg_step(s0, a) === final
        @test LK.same_state(final, s0)
        @test _sg_step(final, a) === nothing
        s0, final = _sg_engine(_sg_leaf(a, LK.MC_REP))
        @test _sg_step(s0, a) === s0
        @test LK.same_state(final, s0)
        s0, final = _sg_engine(_sg_leaf(a, LK.MC_PLUS))
        @test !LK.same_state(final, s0)
        @test _sg_step(s0, a) === final
        @test _sg_step(final, a) === final
    end

    @testset "(a|b)* and the order of the allowed elements (model.c 297-305, 398-403)" begin
        s0, final = _sg_engine(_sg_group(LK.MT_OR, LK.MC_REP, _sg_leaf(a), _sg_leaf(b)))
        @test _sg_step(s0, a) === s0
        @test _sg_step(s0, b) === s0
        @test _sg_step(s0, c) === nothing
        @test LK.same_state(final, s0)
        @test _sg_allowed(s0) == [b, a]                         # link() puts the newest transition first
        @test _sg_allowed(nothing) == LK.dtd_element[]          # 231-232
        s0, final = _sg_engine(_sg_group(LK.MT_OR, LK.MC_ONE, _sg_leaf(a), _sg_leaf(a)))
        @test _sg_allowed(s0) == [a]                            # 212-217: an element once
    end

    @testset "a&b&c is expanded when read (model.c 323-355, 385-396)" begin
        s0, final = _sg_engine(
            _sg_group(LK.MT_AND, LK.MC_ONE, _sg_leaf(a), _sg_leaf(b), _sg_leaf(c))
        )
        @test s0.transitions === nothing
        @test s0.expander !== nothing
        @test _sg_allowed(s0) == [c, b, a]
        for (x, y, z) in ((a, b, c), (a, c, b), (b, a, c), (b, c, a), (c, a, b), (c, b, a))
            s1 = _sg_step(s0, x)
            @test _sg_step(s1, x) === nothing
            s2 = _sg_step(s1, y)
            @test _sg_step(s2, x) === nothing
            @test _sg_step(s2, y) === nothing
            @test !LK.same_state(final, s2)
            @test _sg_step(s2, z) === final
        end
    end

    @testset "character data (model.c 415-419, 452-457)" begin
        m = LK.dtd_model()
        m.type = LK.MT_PCDATA
        s0, final = _sg_engine(m)
        @test _sg_step(s0, LK.CDATA_ELEMENT) === s0
        @test LK.same_state(final, s0)
        for type in (LK.C_CDATA, LK.C_RCDATA)
            e = _sg_define!(_sg_element("x"), nothing; type=type)
            s = LK.make_state_engine(e)
            @test _sg_step(s, LK.CDATA_ELEMENT) === s
            @test LK.same_state(e.structure.final_state, s)
            @test _sg_step(s, a) === nothing
        end
        @test LK.make_state_engine(
            _sg_define!(_sg_element("x"), nothing; type=LK.C_EMPTY)
        ) === nothing
        @test LK.make_state_engine(_sg_element("x")) === nothing
        @test _sg_step(nothing, a) === nothing                  # 160-161
    end

    @testset "omitted tags (model.c 236-283)" begin
        span = _sg_element("span")
        div = _sg_define!(_sg_element("div"), _sg_leaf(span); omit_open=true)
        body = _sg_define!(_sg_element("body"), _sg_leaf(div); omit_open=true)
        s0, _ = _sg_engine(_sg_leaf(body))
        path = LK.dtd_element[a]
        @test LK.find_omitted_path(s0, body, path) == 0
        @test isempty(path)
        @test LK.find_omitted_path(s0, div, path) == 1
        @test path == [body]
        @test LK.find_omitted_path(s0, span, path) == 2
        @test path == [body, div]
        @test LK.find_omitted_path(s0, c, path) == -1
        @test LK.find_omitted_path(nothing, c, path) == -1
        body.structure.omit_open = false                        # 251
        @test LK.find_omitted_path(s0, span, path) == -1
        # over an equivalence link (261-270): x may be left out, `live` may be omitted
        live = _sg_define!(_sg_element("live"), _sg_leaf(c); omit_open=true)
        s0, _ = _sg_engine(
            _sg_group(LK.MT_SEQ, LK.MC_ONE, _sg_leaf(b, LK.MC_OPT), _sg_leaf(live))
        )
        @test LK.find_omitted_path(s0, c, path) == 1
        @test path == [live]
        # a dead end (the newest transition, tried first) is taken off the path again (254-256)
        dead = _sg_define!(_sg_element("dead"), _sg_leaf(a); omit_open=true)
        s0, _ = _sg_engine(
            _sg_group(LK.MT_OR, LK.MC_ONE, _sg_leaf(live),
                _sg_group(LK.MT_SEQ, LK.MC_ONE, _sg_leaf(dead), _sg_leaf(b)))
        )
        @test LK.find_omitted_path(s0, c, path) == 1
        @test path == [live]
        # DIVERGES (pinned): an omissible element without an engine leads nowhere
        hr = _sg_define!(_sg_element("hr"), nothing; type=LK.C_EMPTY, omit_open=true)
        s0, _ = _sg_engine(_sg_leaf(hr))
        @test LK.find_omitted_path(s0, c, path) == -1
    end

    @testset "character classes (charmap.c 40-74)" begin
        cls = LK.new_charclass().class
        of(c) = cls[Int(c) + 1]
        @test length(cls) == 256
        for (chars, mask) in (("azAZ", LK.sgml_CH_LCLETTER), ("09", LK.sgml_CH_DIGIT),
            (".-", LK.sgml_CH_CNM),
            (":_", LK.sgml_CH_CNMSTRT), (" \t", LK.sgml_CH_WHITE), ("\r", LK.sgml_CH_RE),
            ("\n", LK.sgml_CH_RS), ("`{@[/;", 0x00))
            for ch in chars
                @test of(ch) == mask
            end
        end
        @test of(183) == LK.sgml_CH_CNM
        for code in (192, 214, 216, 246, 248, 255)
            @test of(code) == LK.sgml_CH_CNMSTRT
        end
        for code in (0, 191, 215, 247)
            @test of(code) == 0x00
        end
    end

    @testset "character functions (charmap.c 77-113)" begin
        want = ['<', '>', '<', '/', '=', ':', '"', '\'', '%', '&', ';', '<', '!', '>', '<',
            '?', '>', '(', ')',
            ',', '&', '|', '?', '+', '[', ']', '*', '\n', '\r', '-', '\0']   # CF_NG is left 0 by sgml_calloc
        @test LK.new_charfunc().func == UInt32.(want)
        @test (LK.CF_STAGO, LK.CF_NS, LK.CF_NG, LK.CF_ENDTABLE) == (0, 5, 30, 31)     # dtd.h
    end

    @testset "dialects (dtd.h)" begin
        ds = (
            LK.DL_SGML,
            LK.DL_HTML,
            LK.DL_HTML5,
            LK.DL_XHTML,
            LK.DL_XHTML5,
            LK.DL_XML,
            LK.DL_XMLNS
        )
        @test map(LK.IS_SGML_DIALECT, ds) == (true, true, true, false, false, false, false)
        @test map(LK.IS_HTML_DIALECT, ds) == (false, true, true, true, true, false, false)
        @test map(LK.IS_HTML5_DIALECT, ds) ==
            (false, false, true, false, true, false, false)
        @test map(LK.IS_XML_DIALECT, ds) == (false, false, false, true, true, true, true)
    end

    @testset "name spaces (xmlns.c 80-110)" begin
        function ns(name)
            x = LK.xmlns()
            x.name = name
            return x
        end
        s1, s2 = LK.dtd_symbol(), LK.dtd_symbol()
        p = LK.dtd_parser{Nothing}()
        @test !p.on_begin_element && !p.on_xmlns                # DIVERGES (pinned): flags for the callbacks
        @test LK.xmlns_find(p, s1) === nothing
        outer, inner, parsers, dflt = ns(s1), ns(s1), ns(s2), ns(nothing)
        parsers.next = dflt
        p.xmlns = parsers
        parent, child = LK.sgml_environment(), LK.sgml_environment()
        child.parent = parent
        parent.xmlns = outer
        child.ns_parent = parent                                # push_element: the nearest ancestor with xmlns
        p.environments = child
        @test LK.xmlns_find(p, s1) === outer
        child.xmlns = inner
        @test LK.xmlns_find(p, s1) === inner
        @test LK.xmlns_find(p, s2) === parsers
        @test LK.xmlns_find(p, nothing) === dflt
        colon = UInt32(':')
        local_of(s) =
            (r=LK.isxmlns(_sg_text(s), colon); r === nothing ? nothing : collect(r))
        @test local_of("xmlns") == UInt32[]
        @test local_of("xmlns:ab") == _sg_text("ab")
        @test local_of("xmlns:") == UInt32[]
        @test local_of("xmlnsab") === nothing
        @test local_of("xml") === nothing
        @test local_of("ymlns") === nothing
    end

    @testset "the enumerators, in the order of dtd.h and parser.h" begin
        # the names of each C enum were taken from the two headers by script; each counts up from 0
        for names in (
            (:CF_STAGO, :CF_STAGC, :CF_ETAGO1, :CF_ETAGO2, :CF_VI, :CF_NS, :CF_LIT,
                :CF_LITA, :CF_PERO, :CF_ERO, :CF_ERC, :CF_MDO1, :CF_MDO2, :CF_MDC, :CF_PRO1,
                :CF_PRO2, :CF_PRC, :CF_GRPO, :CF_GRPC, :CF_SEQ, :CF_AND, :CF_OR, :CF_OPT,
                :CF_PLUS, :CF_DSO, :CF_DSC, :CF_REP, :CF_RS, :CF_RE, :CF_CMT, :CF_NG,
                :CF_ENDTABLE),
            (:SGML_ENC_ISO_LATIN1, :SGML_ENC_UTF8),
            (:C_CDATA, :C_PCDATA, :C_RCDATA, :C_EMPTY, :C_ANY),
            (:MC_ONE, :MC_OPT, :MC_REP, :MC_PLUS),
            (:MT_UNDEF, :MT_PCDATA, :MT_ELEMENT, :MT_SEQ, :MT_AND, :MT_OR),
            (:AT_CDATA, :AT_ENTITY, :AT_ENTITIES, :AT_ID, :AT_IDREF, :AT_IDREFS,
                :AT_NAME, :AT_NAMES, :AT_NAMEOF, :AT_NMTOKEN, :AT_NMTOKENS, :AT_NOTATION,
                :AT_NUMBER, :AT_NUMBERS, :AT_NUTOKEN, :AT_NUTOKENS),
            (:AT_FIXED, :AT_REQUIRED, :AT_CURRENT, :AT_CONREF, :AT_IMPLIED, :AT_DEFAULT),
            (:ET_SYSTEM, :ET_PUBLIC, :ET_LITERAL),
            (:EC_SGML, :EC_STARTTAG, :EC_ENDTAG, :EC_CDATA, :EC_SDATA, :EC_NDATA, :EC_PI),
            (:DL_SGML, :DL_HTML, :DL_HTML5, :DL_XHTML, :DL_XHTML5, :DL_XML, :DL_XMLNS),
            (:OPT_SHORTTAG, :OPT_CASE_SENSITIVE_ATTRIBUTES,
                :OPT_CASE_PRESERVING_ATTRIBUTES, :OPT_SYSTEM_ENTITIES, :OPT_KEEP_PREFIX),
            (:SP_PRESERVE, :SP_DEFAULT, :SP_REMOVE, :SP_SGML, :SP_INHERIT, :SP_STRICT),
            (:NU_TOKEN, :NU_INTEGER),
            (:ERS_WARNING, :ERS_ERROR, :ERS_STYLE),
            (:ERC_REPRESENTATION, :ERC_RESOURCE, :ERC_LIMIT, :ERC_VALIDATE,
                :ERC_SYNTAX_ERROR, :ERC_EXISTENCE, :ERC_REDEFINED, :ERC_ET_SYSTEM,
                :ERC_SYNTAX_WARNING, :ERC_DOMAIN, :ERC_OMITTED_CLOSE, :ERC_OMITTED_OPEN,
                :ERC_NOT_OPEN, :ERC_NOT_ALLOWED, :ERC_NOT_ALLOWED_PCDATA, :ERC_NO_ATTRIBUTE,
                :ERC_NO_ATTRIBUTE_VALUE, :ERC_NO_VALUE, :ERC_NO_DOCTYPE, :ERC_NO_CATALOGUE),
            (:IN_NONE, :IN_FILE, :IN_ENTITY),
            (:S_PCDATA, :S_UTF8, :S_CDATA, :S_RCDATA, :S_MSCDATA, :S_EMSCDATA1,
                :S_EMSCDATA2, :S_ECDATA1, :S_ECDATA2, :S_EMSC1, :S_EMSC2, :S_PI, :S_PI2,
                :S_DECL0, :S_DECL, :S_MDECL0, :S_STRING, :S_VAL0, :S_DECLCMT0, :S_DECLCMT,
                :S_DECLCMTE0, :S_CMTO, :S_CMT, :S_CMTE0, :S_CMTE1, :S_GROUP, :S_PENT,
                :S_ENT0, :S_ENT, :S_ENTCR),
            (:DCL_DTD, :DCL_BEGIN, :DCL_END),
            (:MS_IGNORE, :MS_INCLUDE, :MS_CDATA, :MS_RCDATA),
            (:EV_EXPLICIT, :EV_OMITTED, :EV_SHORTTAG, :EV_SHORTREF),
            (:DM_DTD, :DM_DATA),
            (:NONS_ERROR, :NONS_QUIET)
        )
            @test [getfield(LK, n) for n in names] == 0:(length(names) - 1)
        end
    end

    @testset "the constants that are no enumerators (dtd.h, parser.h)" begin
        @test (LK.sgml_CH_WHITE, LK.sgml_CH_LCLETTER, LK.sgml_CH_UCLETTER,
            LK.sgml_CH_CNMSTRT,
            LK.sgml_CH_CNM, LK.sgml_CH_DIGIT, LK.sgml_CH_RE, LK.sgml_CH_RS) ==
            (0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80)
        @test (LK.sgml_CH_LETTER, LK.sgml_CH_NMSTART, LK.sgml_CH_NAME, LK.sgml_CH_BLANK) ==
            (0x06, 0x0e, 0x3e, 0xc1)
        @test (LK.CHR_BLANK, LK.CHR_DBLANK, LK.SGML_DTD_MAGIC) == (0x1, 0x2, 0x7364573)
        @test (LK.SGML_AT_DEFAULT, LK.SGML_PARSER_NODEFS, LK.SGML_PARSER_QUALIFY_ATTS,
            LK.SGML_SUB_DOCUMENT) == (0x1, 0x01, 0x02, 0x1)
        @test LK.MAXOMITTED == 32 && LK.EX_AND == 0
    end

    @testset "the character-data mark is no element (model.h 40)" begin
        @test !ismutable(LK.CDATA_ELEMENT) && !(LK.CDATA_ELEMENT isa LK.dtd_element)
        m = LK.dtd_model()
        m.type = LK.MT_PCDATA
        body = _sg_define!(_sg_element("body"), m; omit_open=true)
        @test _sg_allowed(LK.make_state_engine(body)) == [LK.CDATA_ELEMENT]     # 217: listed as an element is
        s0, _ = _sg_engine(_sg_leaf(body))
        path = LK.dtd_element[a]
        @test LK.find_omitted_path(s0, LK.CDATA_ELEMENT, path) == 1             # 245-258: text opens `body`
        @test path == [body]
        s, _ = _sg_engine(_sg_leaf(a))
        @test LK.find_omitted_path(s, LK.CDATA_ELEMENT, path) == -1
    end

    @testset "the set of visited states (model.c 112-130)" begin
        v = LK.sgml_visited()
        states = [LK.dtd_state() for _ in 1:257]
        @test LK.MAX_VISITED == 256
        @test LK.visit(states[1], v) && !LK.visit(states[1], v) # new, then seen
        @test all(s -> LK.visit(s, v), states[2:256])
        @test !LK.visit(states[257], v)                         # full: said on standard error, not added
        @test length(v.states) == 256
        @test LK.free_state_engine(states[1]) === nothing &&
            LK.free_state_engine(nothing) === nothing
    end

    @testset "the empty records (parser.h, xmlns.h; sgml_calloc)" begin
        p = LK.dtd_parser{Nothing}()
        # DIVERGES (pinned): flags for the callbacks
        @test !any(
            f -> getfield(p, f),
            (:on_begin_element, :on_end_element, :on_data, :on_entity, :on_pi, :on_error,
                :on_decl, :on_xmlns)
        )
        @test p.dtd === nothing && p.environments === nothing && p.closure === nothing
        @test (p.state, p.dmode, p.event_class, p.xml_no_ns) ==
            (LK.S_PCDATA, LK.DM_DTD, LK.EV_EXPLICIT, LK.NONS_ERROR)
        @test p.location !== p.startloc && p.startloc !== p.startcdata      # three records, not one
        @test LK.SGML_PARSER_MAGIC == 0x834ab663 && LK.S_ENTCR == 29
        e = LK.sgml_environment()
        x = LK.xmlns()
        e.xmlns = x
        @test e.xmlns === x && e.thisns === nothing && x.name === nothing &&
            x.next === nothing
        d = LK.dtd()
        @test d.symbols === nothing && d.elements === nothing && d.dialect == LK.DL_SGML
        @test length(LK.dtd_shortref().ends) == 256 && length(LK.dtd_error().argv) == 2
    end
end
