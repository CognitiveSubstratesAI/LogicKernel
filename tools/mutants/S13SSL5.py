# ORIGINAL: S13SSL5's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SSL5.py — the mutation battery of S13SSL5 (packages/ssl/crypto4pl.jl). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13ssl5_swipl.jl"]
TARGETS = T
R = "packages/ssl/crypto4pl.jl"

MUTANTS = [
    dict(id="SSL5-1 the inverse takes its arguments swapped", file=R, targets=T,
         old="C_NULL, x, m, ctx", new="C_NULL, m, x, ctx"),
    dict(id="SSL5-2 the number of bits is ignored", file=R, targets=T,
         old="prime, bits % Cint, safe % Cint", new="prime, Cint(32), safe % Cint"),
    dict(id="SSL5-3 a composite is a prime", file=R, targets=T,
         old="return ret != 0 ? FTRUE : FFALSE", new="return FTRUE"),
    dict(id="SSL5-4 the curve order is not unified", file=R, targets=T,
         old="rc = hex !== nothing && crypto_unify_hex(ld, torder, hex)", new="rc = hex !== nothing"),
    dict(id="SSL5-5 the generator's coordinates are swapped", file=R, targets=T,
         old="crypto_unify_hex(ld, tx, xhex) && crypto_unify_hex(ld, ty, yhex)",
         new="crypto_unify_hex(ld, tx, yhex) && crypto_unify_hex(ld, ty, xhex)"),
    dict(id="SSL5-6 the scalar is the x coordinate", file=R, targets=T,
         old="curve.group, r, C_NULL, q, s, curve.ctx", new="curve.group, r, C_NULL, q, x, curve.ctx"),
    dict(id="SSL5-7 a bound curve argument is kept quiet", file=R, targets=T,
         old="return PL_uninstantiation_error(ld, tcurve)", new="return false"),
    dict(id="SSL5-8 the type error names another type", file=R, targets=T,
         old='PL_type_error(ld, "crypto_curve", tcurve)', new='PL_type_error(ld, "curve", tcurve)'),
    dict(id="SSL5-9 the curve is written without its name", file=R, targets=T,
         old='"<crypto_curve>(%s, %p)", String(name), n', new='"<crypto_curve>(%s, %p)", "", n'),
    dict(id="SSL5-10 set_debug reads no integer", file=R, targets=T,
         old="l = PL_get_integer_ex(ld, level)", new="l = 0"),
    dict(id="SSL5-11 a short key is extended with ones", file=R, targets=T,
         old="function crypto_padded(bytes::Vector{UInt8}, n::Int)::Vector{UInt8}",
         new="function crypto_padded(bytes::Vector{UInt8}, n::Int)::Vector{UInt8}\n    bytes = length(bytes) < n ? vcat(bytes, fill(0x01, n - length(bytes))) : bytes"),
]
