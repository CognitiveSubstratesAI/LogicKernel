# ORIGINAL: S13PROTO's mutant list — no swipl-devel counterpart.
# tools/mutants/S13PROTO.py — the mutation battery of S13PROTO (packages/protobufs/protobufs.c). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13proto_swipl.jl"]
TARGETS = T
P = "packages/protobufs/protobufs.jl"

MUTANTS = [
    dict(id="PROTO-1 the bytes are put in the other order", file=P, targets=T,
         old="        to[i + 1] = from[(i ⊻ j) + 1]", new="        to[i + 1] = from[(i ⊻ (size - 1)) + 1]"),
    dict(id="PROTO-2 zigzag decode drops the sign", file=P, targets=T,
         old="((v_ZigZag >> 1) ⊻ (-(v_ZigZag & UInt64(1)))) % Int64", new="(v_ZigZag >> 1) % Int64"),
    dict(id="PROTO-3 zigzag encode drops the sign", file=P, targets=T,
         old="((v_Integer % UInt64) << 1) ⊻ ((v_Integer >> 63) % UInt64)", new="((v_Integer % UInt64) << 1)"),
    dict(id="PROTO-4 uint32_codes accepts a list of any length", file=P, targets=T,
         old="length(data) == sizeof(UInt32)", new="length(data) >= 1"),
    dict(id="PROTO-5 int32_codes reads the bytes unsigned", file=P, targets=T,
         old="Int(union_value(Int32, val1))", new="Int(union_value(UInt32, val1))"),
    dict(id="PROTO-6 uint64_codes takes a negative number", file=P, targets=T,
         old="        v_Number = PL_get_uint64_ex(ld, Number_)\n", new="        v_Number = (x = PL_get_int64_ex(ld, Number_); x === nothing ? nothing : x % UInt64)\n"),
    dict(id="PROTO-7 float32_codes writes eight bytes", file=P, targets=T,
         old="cp_net_order(val1, union_codes(Float32(tmp)), sizeof(Float32))\n        return PL_unify_list_ncodes(ld, Codes, sizeof(Float32), val1)",
         new="cp_net_order(val1, union_codes(Float32(tmp)), sizeof(Float32))\n        return PL_unify_list_ncodes(ld, Codes, 3, val1)"),
    dict(id="PROTO-8 uint32_int32 refuses the sign-extended form", file=P, targets=T,
         old="        if uint64 > 0x00000000ffffffff &&\n            (uint64 & 0xffffffff00000000) != 0xffffffff00000000\n",
         new="        if uint64 > 0x00000000ffffffff\n"),
    dict(id="PROTO-9 uint32_int32 takes any 64 bit number", file=P, targets=T,
         old='            PL_domain_error(ld, "32_bit_integer", Uint32)\n            return FFALSE\n', new=''),
    dict(id="PROTO-10 int32_float32 converts the value, not the bits", file=P, targets=T,
         old="asFloat = reinterpret(Float32, asInt_ % Int32)", new="asFloat = Float32(asInt_)"),
    dict(id="PROTO-11 int64_float64 converts the value, not the bits", file=P, targets=T,
         old="PL_unify_float(ld, Float64_, reinterpret(Float64, asInt))", new="PL_unify_float(ld, Float64_, Float64(asInt))"),
    dict(id="PROTO-12 uint64_int64 refuses nothing when both are free", file=P, targets=T,
         old="            PL_instantiation_error(ld, Uint64)              # Int64 also is uninstantiated\n", new=""),
]
