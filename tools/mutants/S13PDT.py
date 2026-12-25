# ORIGINAL: S13PDT's mutant list — no swipl-devel counterpart.
# tools/mutants/S13PDT.py — the mutation battery of packages/PDT/pdt_console.jl. Format: tools/mutate_drive.py's. NOT RUN when
# written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13pdt_wb.jl"]
TARGETS = T
F = "packages/PDT/pdt_console.jl"

MUTANTS = [
    dict(id="PDT-W1 one ESC goes out once", file=F, targets=T,
         old="esc = UInt8[PDT_ESC, PDT_ESC]", new="esc = UInt8[PDT_ESC, UInt8('.')]"),
    dict(id="PDT-W2 the escapes are counted", file=F, targets=T,
         old="written += em - buf\n", new="written += em - buf + (em != e)\n"),
    dict(id="PDT-N1 no flush of an unbuffered stream", file=F, targets=T,
         old="(flush || (s.flags & SIO_NBUF) != 0)", new="flush"),
    dict(id="PDT-R1 the second byte is kept", file=F, targets=T,
         old="rc == 2 && (rc = 1)", new="rc == 2 && (rc = 2)"),
    dict(id="PDT-R2 the console is asked when cooked", file=F, targets=T,
         old="== PL_RAWTTY && out !== nothing", new="!= PL_NOTTY && out !== nothing"),
    dict(id="PDT-R3 another request", file=F, targets=T,
         old="UInt8[PDT_ESC, UInt8('s')]", new="UInt8[PDT_ESC, UInt8('g')]"),
    dict(id="PDT-C1 closing input leaves the handle", file=F, targets=T,
         old="            c.input_handle = 0\n", new=""),
    dict(id="PDT-C2 the record goes at the first close", file=F, targets=T,
         old="if c.input_handle == 0 && c.output_handle == 0",
         new="if c.input_handle == 0 || c.output_handle == 0"),
    dict(id="PDT-C3 output close restores user_output", file=F, targets=T,
         old="s = Suser_input(ld)::IOSTREAM\n            s.functions = c.org_output_functions",
         new="s = Suser_output(ld)::IOSTREAM\n            s.functions = c.org_output_functions"),
    dict(id="PDT-S1 no seek of the stream's own", file=F, targets=T,
         old="return S_has_seek_builtin(s) ? SSLOT_SEEK | SSLOT_SEEK64 : 0", new="return 0"),
    dict(id="PDT-K1 control is not delegated", file=F, targets=T,
         old="return S_control(s, op, arg)", new="return 0"),
    dict(id="PDT-A1 wrapping twice is allowed", file=F, targets=T,
         old="@assert !pdt_is_wrapped(sin, true)", new="@assert true"),
    dict(id="PDT-L1 the static extension has another name", file="src/pl-load.jl", targets=T,
         old='("pdt_console", install_pdt_console)', new='("pdt_off", install_pdt_console)'),
]
