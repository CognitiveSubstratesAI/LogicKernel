# ORIGINAL: S13CU's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CU.py: a new stream takes `encoding` and `unicode_atoms` from the engine the caller holds, not from the task's slot
# (src/os/pl-stream.jl and the callers that hand `ld` down). Run ONCE, in CI. Format: tools/mutate_drive.py's (as S13BD.py).
# Verdicts: NOT RUN. Every `old` was counted by tools' anchor check (exactly once in its file), no Julia.
# TARGETS (audit D-0238): the new testsets of test_flag_encoding_swipl.jl; the read predicates (test_read_swipl.jl, test_read1_swipl.jl,
# test_thr_a11_swipl.jl), the temporary files (test_tmp_files_swipl.jl) and the standard streams (test_open_close_swipl.jl) run the same lines.
TARGETS = [
    "test/core_lang/test_flag_encoding_swipl.jl",
    "test/core_lang/test_read_swipl.jl",
    "test/core_lang/test_read1_swipl.jl",
    "test/core_lang/test_thr_a11_swipl.jl",
    "test/files/test_tmp_files_swipl.jl",
    "test/files/test_open_close_swipl.jl",
    "test/core_lang/test_s13rows12_wb.jl",
]
S = "src/os/pl-stream.jl"
F = "src/os/pl-file.jl"

_SNEW = "    if (flags & SIO_TEXT) != 0\n        e = ld::PL_local_data\n"
_SMEM = "    if (s.flags & SIO_TEXT) != 0\n        e = ld::PL_local_data\n"
_ENC = "        s.encoding = initEncoding(e)\n"
_UA = "        s.unicode_atoms = initUnicodeAtoms(e)\n"

MUTANTS = [
    dict(id="S13CU-1 Snew with an engine keeps the slot's encoding (KILL the new-stream testset)", file=S, targets=TARGETS,
         old=_SNEW + _ENC, new=_SNEW),
    dict(id="S13CU-2 Snew with an engine keeps the slot's unicode_atoms (KILL the new-stream testset)", file=S, targets=TARGETS,
         old=_SNEW + _ENC + _UA, new=_SNEW + _ENC),
    dict(id="S13CU-3 Snew with an engine reads the engine in the slot (KILL the new-stream testset, the other engine in the slot)",
         file=S, targets=TARGETS, old=_SNEW, new="    if (flags & SIO_TEXT) != 0\n        e = GLOBAL_LD()::PL_local_data\n"),
    dict(id="S13CU-4 Sopenmem with an engine keeps the slot's encoding (KILL the new-stream testset)", file=S, targets=TARGETS,
         old=_SMEM + _ENC, new=_SMEM),
    dict(id="S13CU-5 Sopenmem with an engine keeps the slot's unicode_atoms (KILL the new-stream testset)", file=S, targets=TARGETS,
         old=_SMEM + _ENC + _UA, new=_SMEM + _ENC),
    dict(id="S13CU-6 Sopen_string with an engine keeps the slot's unicode_atoms (KILL the new-stream testset)", file=S, targets=TARGETS,
         old="    s.unicode_atoms = initUnicodeAtoms(ld::PL_local_data)\n", new=""),
    dict(id="S13CU-7 Sopen_text does not hand the engine on (KILL rows ua_term_to_atom, ua_atom_to_term)",
         file="src/os/pl-text.jl", targets=TARGETS,
         old="Sopen_string(ld, txt.text, size, mode)", new="Sopen_string(txt.text, size, mode)"),
    dict(id="S13CU-8 PL_put_term_from_chars does not hand the engine on (KILL the new-stream testset)",
         file="src/pl-read.jl", targets=TARGETS,
         old="Sopen_string(ld, UInt8[view(s, 1:len);], len, \"r\")", new="Sopen_string(UInt8[view(s, 1:len);], len, \"r\")"),
    dict(id="S13CU-9 open_string does not hand the engine on (KILL row ua_open_string)", file="src/pl-string.jl", targets=TARGETS,
         old="s = Sopenmem(ld, bufp, Ref(", new="s = Sopenmem(bufp, Ref("),
    dict(id="S13CU-10 open_null_stream does not take the flag (KILL test_s13rows12_wb.jl)", file=F, targets=TARGETS[-1:],
         old="    s.unicode_atoms = ld.unicode_atoms\n    s.encoding = ENC_UTF8\n", new="    s.encoding = ENC_UTF8\n"),
    dict(id="S13CU-11 tmp_file_stream does not take the flag (KILL test_s13rows12_wb.jl)", file="src/os/pl-files.jl", targets=TARGETS[-1:],
         old="    (s.flags & SIO_TEXT) != 0 && (s.unicode_atoms = ld.unicode_atoms)\n    Ssetenc(s, enc)\n", new="    Ssetenc(s, enc)\n"),
    dict(id="S13CU-12 with_output_to's stream does not take the engine (KILL test_s13rows12_wb.jl)", file=F, targets=TARGETS[-1:],
         old="Sopenmem(ld, ctx.data, ctx.size, \"w\")", new="Sopenmem(ctx.data, ctx.size, \"w\")"),
    dict(id="S13CU-13 a standard stream does not take the engine (KILL the new-stream testset: set_standard_stream!)",
         file=F, targets=TARGETS,
         old="s = Snew(ld, Sjulia_io(io, false), flags, Siofunctions)", new="s = Snew(Sjulia_io(io, false), flags, Siofunctions)"),
]
