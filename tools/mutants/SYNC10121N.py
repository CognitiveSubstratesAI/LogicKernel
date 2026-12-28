# ORIGINAL: the mutant list of the rest of the upstream sync 10.1.20 -> 10.1.21 (swipl-devel V10.1.21; os/pl-file.c, os/pl-stream.c, os/pl-utf8.c
# and the small files); the list itself is the kernel's own. tools/mutants/SYNC10121N.py: each id names the testset that kills it. NOTHING was
# run when this list was written.
STREAM = [
    "test/files/test_sync10121_stream.jl",
    "test/files/test_stream_swipl.jl",
    "test/files/test_stream2c_functions.jl",
    "test/files/test_s13divstr13_swipl.jl",
    "test/core_lang/test_lane_d_swipl.jl",
]
SMALL = [
    "test/core_text/test_sync10121_small.jl",
    "test/core_lang/test_format_swipl.jl",
]
TARGETS = [*STREAM, *SMALL]
F = 'src/os/pl-file.jl'
S = 'src/os/pl-stream.jl'
U = 'src/os/pl-utf8.jl'
FMT = 'src/os/pl-fmt.jl'
CT = 'src/pl-copyterm.jl'


def m(id, old, new, file=F, targets=STREAM):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('EE-1 encoding_errors(error) prints the warning (KILL st01)', '        elseif s.encoding_errors && (s.flags & SIO_INPUT) != 0 ', '        elseif false '),
    m("EE-2 the reader's error is replaced (KILL st03)", '            if ld.exception_term == 0                               # keep', '            if true                                                 # keep'),
    m('EE-3 the warning stays on the stream after the error (KILL st01 st03)', '            Sseterr(s, UInt32(0), nothing)\n\n            return false\n', '            return false\n'),
    m('EE-4 open/4 drops the option (KILL st02)', '        encoding_errors_opt = _opt_atom(T, vals[15])\n', ''),
    m('EE-5 an output stream has the property (KILL st02)', '    (s.flags & SIO_INPUT) == 0 && return false\n\n    return _unify_sym(ld, prop, s.enc', '    return _unify_sym(ld, prop, s.enc'),
    m('EE-6 warning does not reset the mode (KILL st02)', '        s.encoding_errors = false\n', ''),
    m('EE-7 another mode is accepted (KILL st02)', '        return PL_domain_error(ld, "encoding_errors", t)\n', '        return true\n'),
    m('RP-1 an incomplete character at the end of the file is kept back (KILL st04)', 'utf8_incomplete(buf, us, es) && (s.flags & SIO_FEOF) == 0 && break', 'utf8_incomplete(buf, us, es) && break'),
    m('RP-2 a byte that is not decoded is its own code (KILL st04)', '                Sseterr(s, SIO_WARN, "Illegal UTF-8 sequence")\n                c = UTF8_MALFORMED_REPLACEMENT\n', '                Sseterr(s, SIO_WARN, "Illegal UTF-8 sequence")\n'),
    m('RP-3 utf8_incomplete takes any bytes for continuation bytes (KILL st05)', '        ISUTF8_CB(Int(b[us])) || return false\n', ''),
    m('RP-4 utf8_incomplete waits for a sequence of five bytes (KILL st05)', '(ex < 1 || ex > 3 || us + ex + 1 <= es)', '(ex < 1 || us + ex + 1 <= es)'),
    m('GC-1 Sgetcode takes 0x80 for ASCII (KILL st06)', 'c >= 128 && Sseterr', 'c > 128 && Sseterr', S),
    m('GC-2 Sgetcode reads five and six bytes (KILL st06)', '                if extra < 1 || extra > 3 ', '                if extra < 1 ', S),
    m('GC-3 Sgetcode pushes EOF back (KILL st06, test_stream_swipl)', '                            c2 != EOF && Sungetc(c2, s)\n', '                            Sungetc(c2, s)\n', S),
    m('GC-4 Sgetcode accepts an overlong sequence (KILL st06)', 'if code < utf8_min_code[bytes + 1] || code > UNICODE_MAX', 'if code > UNICODE_MAX', S),
    m('GC-5 Sgetcode accepts a code above the last code point (KILL st06)', 'if code < utf8_min_code[bytes + 1] || code > UNICODE_MAX', 'if code < utf8_min_code[bytes + 1]', S),
    m('GC-6 a UCS character is not checked (KILL test_stream2c_functions)', '    if !VALID_CODE_POINT(c)\n        Sseterr(s, SIO_WARN, "Illegal UCS', '    if false\n        Sseterr(s, SIO_WARN, "Illegal UCS', S),
    m('U8-1 an overlong sequence is decoded (KILL st07)', '(code < utf8_min_code[n + 1] || code > UNICODE_MAX) &&', 'code > UNICODE_MAX &&', U),
    m('U8-2 a code above the last code point is decoded (KILL st07)', '(code < utf8_min_code[n + 1] || code > UNICODE_MAX) &&', 'code < utf8_min_code[n + 1] &&', U),
    m('FM-1 the numeric argument has no largest value (KILL sm01)', '    arg == FMT_DEFAULT || arg <= max || (PL_format_error(ld, msg); false)', '    true', FMT, SMALL),
    m('FM-2 the largest value itself is refused (KILL sm01)', '    arg == FMT_DEFAULT || arg <= max || ', '    arg == FMT_DEFAULT || arg < max || ', FMT, SMALL),
    m('FM-3 ~NI takes any group size (KILL sm01)', '                    (arg < 0 || arg >= typemax(Int8)) ', '                    false ', FMT, SMALL),
    m('FM-4 ~127I is a group size (KILL sm01)', 'arg >= typemax(Int8))', 'arg > typemax(Int8))', FMT, SMALL),
    m('FM-5 the column has no largest value (KILL sm01)', '                arg > MAX_COLUMN && return', '                false && return', FMT, SMALL),
    m('FM-6 the sum of ~N+ has no largest value (KILL sm01)', '                stop > MAX_COLUMN && return', '                false && return', FMT, SMALL),
    m('FM-7 formatFloat has no largest precision (KILL sm01)', '    elseif arg > MAX_PRECISION\n', '    elseif false\n', FMT, SMALL),
    m('FM-8 ~Ns has no largest value (KILL sm01)', '                _fmt_arg_max(ld, arg, MAX_COLUMN, "column too large") || return false\n', '', FMT, SMALL),
    m('CT-1 an attribute list that is none is walked for ever (KILL sm02, by the time limit)', '        else\n            return nothing                                  # end or invalid attribute list\n', '', CT, SMALL),
]
