# ORIGINAL: helper of test/static_analysis_body.jl; no swipl-devel counterpart.
# test/static_analysis_split.jl — JET's "no errors anywhere" with two bounds (audit D-1829 item 1): the kernel has none, and
# the errors with a frame in packages/xpce are counted and may not rise. C's pointer reads without a test are the bulk of
# them; the number goes down as they are repaired, and is lowered here with them.

"The number of possible errors JET may report for packages/xpce. Only ever lowered."
const _SA_XPCE_ERRORS = 2436

"Is `report` one of xpce: is a frame of its stack in packages/xpce? The kernel does not call into xpce."
_sa_xpce_report(report) =
    any(f -> occursin(r"[/\\]packages[/\\]xpce[/\\]", String(f.file)), report.vst)

"""
The verdict on `reports`: the kernel's and xpce's, counted by the one test above, against `bound`. `ok` holds when the kernel
has none and xpce has no more than `bound`; `note` asks for a lower bound when xpce has fewer.
"""
function _sa_jet_verdict(reports, bound::Int)
    kernel = [r for r in reports if !_sa_xpce_report(r)]
    xpce = length(reports) - length(kernel)
    note = xpce < bound ? "xpce has $xpce possible errors: lower the number to $xpce" : ""
    return (; kernel, xpce, ok=isempty(kernel) && xpce <= bound, note)
end
