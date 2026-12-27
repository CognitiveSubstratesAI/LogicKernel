# ORIGINAL: S13CCGI's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CCGI.py — the mutation battery of S13CCGI (library(cgi): packages/clib/cgi.c, form.c, the
# ERR_DOMAIN part of packages/clib/error.c, its static-extension entry). Format: tools/mutate_drive.py's.
# NOT LISTED: the `maxlen` branch of get_raw_form_data (cgi_get_form/1 passes none), the `resource_error(memory)` of a
# failed malloc, the EINTR and EAGAIN arms of the read loop.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13ccgi_swipl.jl"]
TARGETS = T
F = "packages/clib/form.jl"
C = "packages/clib/cgi.jl"
E = "packages/clib/error.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="CG-L1 library(cgi) is no static extension", file=L, targets=T,
         old='("cgi", install_cgi)', new='("no_cgi", install_cgi)'),
    dict(id="CG-D1 + is not a space", file=F, targets=T,
         old="push!(out, UInt8(' '))", new="push!(out, c)"),
    dict(id="CG-D2 a lower-case hex digit is bad", file=F, targets=T,
         old="chr >= UInt8('a') && chr <= UInt8('f')", new="chr >= UInt8('a') && chr < UInt8('a')"),
    dict(id="CG-D3 %XX needs one byte more", file=F, targets=T,
         old='if i + 2 < last', new='if i + 3 < last'),
    dict(id="CG-D4 a bad value is skipped", file=F, targets=T,
         old='return PL_syntax_error(ld, "cgi_value", nothing)', new='return true'),
    dict(id="CG-A1 a & at the end of a value is kept", file=F, targets=T,
         old='p = _form_at(formdata, e) != 0x00 ? e + 1 : e', new='p = e'),
    dict(id="CG-N1 a leading sign is no number", file=C, targets=T,
         old="(s[i] == UInt8('+') || s[i] == UInt8('-'))", new="s[i] == UInt8('+')"),
    dict(id="CG-N2 a value without a digit is a number", file=C, targets=T,
         old='return digits > 0 && i == e', new='return i == e'),
    dict(id="CG-N3 the exponent branch consumes", file=C, targets=T,
         old='        while _cgi_isdigit(_form_at(s, i))\n', new='        i += 1\n        while _cgi_isdigit(_form_at(s, i))\n'),
    dict(id="CG-N4 a number is an atom", file=C, targets=T,
         old='if isnumber(value)', new='if false'),
    dict(id="CG-B1 the boundary keeps its =", file=C, targets=T,
         old='[(eq + 1):end]', new='[eq:end]'),
    dict(id="CG-M1 the CR stays in a multipart value", file=F, targets=T,
         old="_form_at(formdata, e - 1) == UInt8('\\r') && (e -= 1)", new='nothing'),
    dict(id="CG-M2 the dashes belong to the value", file=F, targets=T,
         old="while data > 1 && s[data - 1] == UInt8('-')", new="while false"),
    dict(id="CG-M3 a field without a name names another", file=F, targets=T,
         old='PL_existence_error(ld, "field", t)', new='PL_existence_error(ld, "name", t)'),
    dict(id="CG-M4 one blank line ends the header", file=F, targets=T,
         old='looking_at_blank_lines(formdata, p, 2)', new='looking_at_blank_lines(formdata, p, 1)'),
    dict(id="CG-E1 a missing QUERY_STRING names another", file=F, targets=T,
         old='mk_sym(T, :QUERY_STRING)', new='mk_sym(T, :CONTENT_LENGTH)'),
    dict(id="CG-E2 a negative CONTENT_LENGTH reads nothing", file=F, targets=T,
         old='if len < 0\n', new='if len < -1\n'),
    dict(id="CG-E3 a domain error is raised under another name", file=E, targets=T,
         old='name = id == CLIB_ERR_TYPE ? :type_error : :domain_error\n',
         new='name = id == CLIB_ERR_TYPE ? :type_error : :range_error\n'),
    dict(id="CG-R1 one read is all", file=F, targets=T,
         old='len -= Int(done)\n                continue\n', new='len = 0\n                continue\n'),
    dict(id="CG-R2 a short input gives the data", file=F, targets=T,
         old='return _form_no_data(ld, e)', new='break'),
]
