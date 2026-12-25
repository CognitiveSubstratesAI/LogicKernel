# ORIGINAL: LK-ONLY — the `encoding` and `unicode_atoms` arms of set_prolog_flag/2 (pl-prologflag.c setEncoding, setUnicodeAtoms) and what reads the two settings when a stream is made (pl-stream.c Snew and Sopen_string, pl-file.c open/4 and set_stream/2); upstream tests them through plunit files.
# test/core_lang/test_flag_encoding_swipl.jl — every row of `_PROGRAM` succeeds in swipl 10.1.20 (`-f none -F none`), and each
# row's own comparisons are the expected values. The last two testsets are hand-written: swipl has no way to make two
# databases or an engine that no thread holds (the C has one `LD` per engine, so a flag set in one is not seen in
# another), and a query does not show a stream made outside its predicates (pl-stream.c:3543-3548, :4440-4441).
using Test, LogicKernel

const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _PROGRAM = raw"""
t_read_default :- current_prolog_flag(encoding, utf8), current_prolog_flag(unicode_atoms, accept).
t_enc_octet :- set_prolog_flag(encoding, octet), current_prolog_flag(encoding, octet),
    open('{D}/a', write, S), stream_property(S, encoding(E)), close(S), E == octet.
t_enc_latin :- set_prolog_flag(encoding, iso_latin_1), current_prolog_flag(encoding, iso_latin_1),
    open('{D}/b', write, S), stream_property(S, encoding(E)), close(S), E == iso_latin_1.
t_enc_option :- set_prolog_flag(encoding, iso_latin_1),
    open('{D}/c', write, S, [encoding(utf8)]), stream_property(S, encoding(E)), close(S), E == utf8.
t_enc_set_stream :- set_prolog_flag(encoding, iso_latin_1),
    open('{D}/d', write, S, [type(binary)]), stream_property(S, encoding(E0)),
    set_stream(S, type(text)), stream_property(S, encoding(E)), close(S), E0 == octet, E == iso_latin_1.
t_enc_unknown :- set_prolog_flag(encoding, octet),
    catch(set_prolog_flag(encoding, foo), error(F, _), true), F == domain_error(encoding, foo),
    current_prolog_flag(encoding, octet).
t_enc_not_atom :- catch(set_prolog_flag(encoding, 1), error(F, _), true), F == type_error(atom, 1).
t_ua_reject :- set_prolog_flag(unicode_atoms, reject), current_prolog_flag(unicode_atoms, reject),
    open('{D}/e', write, W), close(W),
    open('{D}/e', read, S), stream_property(S, unicode_atoms(U)), close(S), U == reject.
t_ua_binary :- set_prolog_flag(unicode_atoms, reject),
    open('{D}/f', write, S, [type(binary)]), stream_property(S, unicode_atoms(U)), close(S), U == accept.
t_ua_unknown :- set_prolog_flag(unicode_atoms, error),
    catch(set_prolog_flag(unicode_atoms, foo), error(F, _), true), F == domain_error(unicode_atoms, foo),
    current_prolog_flag(unicode_atoms, error).
t_ua_not_atom :- catch(set_prolog_flag(unicode_atoms, 1), error(F, _), true), F == type_error(atom, 1).
t_ua_term_to_atom :- set_prolog_flag(unicode_atoms, reject),
    catch(term_to_atom(_, 'h\xe9\llo'), error(syntax_error(M), _), true), M == non_ascii_atom.
t_ua_atom_to_term :- set_prolog_flag(unicode_atoms, reject),
    catch(atom_to_term('h\xe9\llo', _, _), error(syntax_error(M), _), true), M == non_ascii_atom.
t_ua_read_from_atom :- set_prolog_flag(unicode_atoms, reject),
    catch(read_term_from_atom('h\xe9\llo', _, []), error(syntax_error(M), _), true), M == non_ascii_atom.
t_ua_term_string :- set_prolog_flag(unicode_atoms, reject),
    catch(term_string(_, "h\xe9\llo"), error(syntax_error(M), _), true), M == non_ascii_atom.
t_ua_quoted :- set_prolog_flag(unicode_atoms, reject), term_to_atom(T, '\'h\xe9\llo\''), T == 'h\xe9\llo'.
t_ua_open_string :- set_prolog_flag(unicode_atoms, reject),
    open_string("x", S), stream_property(S, unicode_atoms(U)), close(S), U == reject.
t_ua_null :- set_prolog_flag(unicode_atoms, reject),
    open_null_stream(S), stream_property(S, unicode_atoms(U)), close(S), U == reject.
t_ua_tmp_text :- set_prolog_flag(unicode_atoms, reject), '$tmp_file_stream'('', text, F, S),
    stream_property(S, unicode_atoms(U)), close(S), delete_file(F), U == reject.
t_ua_tmp_binary :- set_prolog_flag(unicode_atoms, reject), '$tmp_file_stream'('', binary, F, S),
    stream_property(S, unicode_atoms(U)), close(S), delete_file(F), U == accept.
t_ua_output_to :- set_prolog_flag(unicode_atoms, reject),
    with_output_to(string(_), (current_output(S), stream_property(S, unicode_atoms(U)))), U == reject.
t_set_reject :- set_prolog_flag(unicode_atoms, reject).
t_still_reject :- current_prolog_flag(unicode_atoms, reject),
    catch(term_to_atom(_, 'h\xe9\llo'), error(syntax_error(M), _), true), M == non_ascii_atom.
t_still_accept :- current_prolog_flag(unicode_atoms, accept), term_to_atom(T, 'h\xe9\llo'), T == 'h\xe9\llo'.
"""

const _ROWS = [
    "read_default",
    "enc_octet",
    "enc_latin",
    "enc_option",
    "enc_set_stream",
    "enc_unknown",
    "enc_not_atom",
    "ua_reject",
    "ua_binary",
    "ua_unknown",
    "ua_not_atom",
    "ua_term_to_atom",
    "ua_atom_to_term",
    "ua_read_from_atom",
    "ua_term_string",
    "ua_quoted",
    "ua_open_string",
    "ua_null",
    "ua_tmp_text",
    "ua_tmp_binary",
    "ua_output_to"
]

# a database and its first engine (in this task's slot) with `_PROGRAM` loaded
function _database(dir::String)
    path = joinpath(mktempdir(), "p.pl")
    write(path, replace(_PROGRAM, "{D}" => dir))
    gd = LK.PL_global_data{_TF}()
    ld = LK.PL_local_data{_TF}(gd)
    st, _ = LK.load_file!(gd, ld, path)
    @assert st === :ok
    return gd, ld
end

# whether the row `name` succeeds on the engine `ld`
function _runs(gd, ld, name::String)::Bool
    key = sym_key(lk_sym(_TF, Symbol("t_", name)))
    proc = LK.isCurrentProcedure(key, 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

# the rows whose goal succeeds, each run once, in order, on one database and one engine
function _succeeding(dir::String)::Vector{String}
    gd, ld = _database(dir)
    return String[name for name in _ROWS if _runs(gd, ld, name)]
end

@testset "set_prolog_flag encoding and unicode_atoms: read back, effect on a later open, error terms" begin
    mktempdir() do dir
        @test _succeeding(dir) == _ROWS
    end
end

@testset "a unicode_atoms flag set in one database is not seen in another" begin
    before = LK.GLOBAL_LD()
    mktempdir() do dir
        gd1, ld1 = _database(dir)
        gd2, ld2 = _database(dir)
        try
            @test _runs(gd1, ld1, "set_reject")
            @test _runs(gd2, ld2, "still_accept")
            LK.TLD_set_LD(ld2)                  # the other database's engine in the slot
            @test _runs(gd1, ld1, "still_reject")
            @test _runs(gd1, ld1, "ua_open_string")
        finally
            LK.TLD_set_LD(before)
        end
    end
end

@testset "a new stream takes the given engine's encoding and unicode_atoms" begin
    before = LK.GLOBAL_LD()
    gd = LK.PL_global_data{_TF}()
    ld = LK.PL_local_data{_TF}(gd)
    ld.GD = gd
    gd2 = LK.PL_global_data{_TF}()
    other = LK.PL_local_data{_TF}(gd2)
    other.GD = gd2
    ld.encoding = LK.ENC_ISO_LATIN_1
    ld.unicode_atoms = LK.S_UATOMS_REJECT
    other.encoding = LK.ENC_UTF8
    other.unicode_atoms = LK.S_UATOMS_ACCEPT
    text = LK.SIO_OUTPUT | LK.SIO_TEXT
    mem() = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    takes_ld(s) =
        s.encoding === LK.ENC_ISO_LATIN_1 && s.unicode_atoms === LK.S_UATOMS_REJECT
    try
        for slot in (other, nothing)
            LK.TLD_set_LD(slot)
            @test takes_ld(LK.Snew(ld, nothing, text, LK.Snullfunctions))
            b = LK.Snew(ld, nothing, LK.SIO_OUTPUT, LK.Snullfunctions)
            @test b.encoding === LK.ENC_OCTET
            @test b.unicode_atoms === LK.S_UATOMS_ACCEPT
            @test takes_ld(LK.Sopen_string(ld, UInt8[0x61], 1, "r"))
            @test takes_ld(LK.Sopenmem(ld, mem(), Ref(0), "w"))
            m = LK.Sopenmem(ld, mem(), Ref(0), "wb")
            @test m.encoding === LK.ENC_OCTET
            @test m.unicode_atoms === LK.S_UATOMS_ACCEPT
            chars = LK.PL_chars_t(UInt8[0x61], 1, LK.ENC_UTF8, false)
            r = LK.Sopen_text(ld, chars, "r")
            @test r.encoding === LK.ENC_UTF8                    # the text's
            @test r.unicode_atoms === LK.S_UATOMS_REJECT
            # a standard stream is a record of S__iob0: SinitStreams gives it the encoding only, `unicode_atoms` stays 0
            o = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, IOBuffer())
            @test o.encoding === LK.ENC_ISO_LATIN_1
            @test o.unicode_atoms === LK.S_UATOMS_ACCEPT
            t = LK.PL_new_term_ref(ld)
            bytes = Vector{UInt8}(codeunits("h\u00e9llo"))
            @test !LK.PL_put_term_from_chars(ld, t, LK.REP_UTF8, -1, bytes)
            @test LK.GLOBAL_LD() === slot                       # no write of the slot
        end
        # the forms without an engine: the task's engine, or the start values
        LK.TLD_set_LD(ld)
        @test takes_ld(LK.Snew(nothing, text, LK.Snullfunctions))
        @test LK.Sopen_string(UInt8[0x61], 1, "r").unicode_atoms === LK.S_UATOMS_REJECT
        LK.TLD_set_LD(nothing)
        n = LK.Snew(nothing, text, LK.Snullfunctions)
        @test n.encoding === LK.ENC_ANSI                        # !HAS_LD (pl-ctype.c:1035)
        @test n.unicode_atoms === LK.S_UATOMS_ACCEPT
    finally
        LK.TLD_set_LD(before)
    end
end
