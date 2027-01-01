# ORIGINAL: S13XRUN7 — no swipl-devel counterpart.
# tools/mutants/S13XRUN7.py — the mutation list of what running xpce's tests over the kernel changed. Run in CI by tools/mutate_ci.py;
# each `old` occurs EXACTLY once.

TARGETS = ["packages/xpce/test/test_interface.jl"]
T = TARGETS

MUTANTS = [
    dict(id="XR1 new bytes at every call (equivalent)", file="packages/xpce/swipl/interface.jl", targets=T,
         old="get!(() -> collect(reinterpret(UInt8, [obj.address])), S_pl2xpce.blob_data, obj)",
         new="collect(reinterpret(UInt8, [obj.address]))",
         equivalent="src/pl-atom.jl same_name compares the data of a PL_BLOB_NOCOPY blob by its bytes, and the bytes of one object's address are "
                    "the same in every copy: the same atom is found; the kept vector only saves the allocation"),
]
