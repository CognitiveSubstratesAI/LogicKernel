# ORIGINAL: S13THIN12's mutant list — no swipl-devel counterpart.
# tools/mutants/S13THIN12.py — the mutation battery of S13THIN12 (packages/ssl). Format: tools/mutate_drive.py's. NOT RUN
# when written (edit-only): no mutant has a verdict yet.
WB = "test/library/test_s13sslt_wb.jl"
PLT = "test/library/test_s13plt_ssl.jl"
TARGETS = [WB, PLT, "test/library/test_s13thin12_ssl.jl"]
S = "packages/ssl/ssl4pl.jl"
C = "packages/ssl/cryptolib.jl"
Q = "test/library/test_s13thin12_ssl.jl"

M = [
    ("1 a name without an engine is served", S, [WB, PLT],
     "        else\n            error = true\n        end\n", "        end\n"),
    ("2 a failing SNI callback goes on", S, [WB, PLT],
     "        unsafe_store!(ad, SSL_AD_INTERNAL_ERROR)\n        return SSL_TLSEXT_ERR_ALERT_FATAL\n    end\nend\n",
     "        return SSL_TLSEXT_ERR_NOACK\n    end\nend\n"),
    ("3 the errors of other code on the OS thread stay", C, [Q],
     "    ccall((:ERR_clear_error, libcrypto), Cvoid, ())\n    for e in q.errors", "    for e in q.errors"),
    ("4 the engine's errors are not put back", C, [Q], "        ssl_put_error(e)\n    end\n    empty!", "    end\n    empty!"),
    ("5 one error alone is taken out", C, [Q],
     "        push!(q.errors, e)\n    end\n", "        push!(q.errors, e)\n        break\n    end\n"),
    ("6 a call inside a call empties the queue", C, [Q], "    q.live && return f()\n", ""),
    ("7 a system error is packed as another", C, [Q], "(e & 0x80000000) != 0", "false"),
    ("8 bio_gets keeps the errors", S, [Q],
     "        r += 1\n    end\n    ssl_reclaim_errors!(errors, lent)\n", "        r += 1\n    end\n"),
    ("9 the errors are lent without an owner", C, [Q],
     "    (q === nothing || !q.live) && return false\n", "    q === nothing && return false\n"),
]
MUTANTS = [
    dict(id="THIN12-" + i, file=f, targets=t, old=old, new=new) for (i, f, t, old, new) in M
]
