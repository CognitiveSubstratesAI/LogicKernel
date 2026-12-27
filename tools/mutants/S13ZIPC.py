# ORIGINAL: S13ZIPC's mutant list — the local data the zip close paths report in, and the atom reference of the delayed close.
# tools/mutants/S13ZIPC.py — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as S13AGC1.py).
# Verdicts: the battery has not run.
ZP = 'src/pl-zip.jl'
TARGETS = ['test/core_lang/test_zip_close_s13zipc.jl', 'test/core_lang/test_zip1.jl',
           'test/core_lang/test_zip1_swipl.jl', 'test/core_lang/test_zipb_blob.jl',
           'test/core_lang/test_zip2_ioapi.jl', 'test/core_lang/test_init3_swipl.jl',
           'test/core_lang/test_leftrows16.jl']
MUTANTS = [
    dict(id='S13ZIPC-1 the file stream is not given the closing local data', file=ZP,
         old='    stream.ld = ld\n    return nothing\n', new='    return nothing\n'),
    dict(id='S13ZIPC-2 the stream source keeps the local data of the open', file=ZP,
         old='    src.ld = ld\n', new='    nothing\n'),
    dict(id='S13ZIPC-3 the writer is closed without the closing local data', file=ZP,
         old='        ld === nothing || _zip_on_member(_zip_closer!, zf, (ld,))\n', new=''),
    dict(id='S13ZIPC-4 the input stream is closed without the closing local data', file=ZP,
         old='Sclose(inp::IOSTREAM, ld)', new='Sclose(inp::IOSTREAM)'),
    dict(id='S13ZIPC-5 zip_close_/2 closes without its local data', file=ZP,
         old='    elseif close_zipper(z, ld) == 0\n', new='    elseif close_zipper(z) == 0\n'),
    dict(id='S13ZIPC-6 the delayed close runs without the entry local data', file=ZP,
         old='        close_zipper(z, ld)\n        ld isa', new='        close_zipper(z)\n        ld isa'),
    dict(id='S13ZIPC-7 the delayed close does not register the atom', file=ZP,
         old='        ld isa PL_local_data && PL_register_atom(ld.atoms, z.symbol)',
         new='        ld isa PL_local_data && nothing'),
    dict(id='S13ZIPC-8 SopenZIP makes a write entry without local data', file=ZP,
         old='            return Snew(ZipEntry(z, ld), UInt32(SIO_OUTPUT), Sfilterfunctions)',
         new='            return Snew(ZipEntry(z), UInt32(SIO_OUTPUT), Sfilterfunctions)'),
]
