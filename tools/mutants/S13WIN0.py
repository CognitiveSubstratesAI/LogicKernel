# ORIGINAL: S13WIN0's mutant list — no swipl-devel counterpart.
# tools/mutants/S13WIN0.py — the mutation battery of packages/windows/plregtry.jl and of the platform-free part of the Windows
# files of the step. Format: tools/mutate_drive.py's. NOT RUN when written. The Win32 calls themselves (src/os/windows/win32.jl
# behind `Sys.iswindows()`) are not mutated: no test can reach them outside Windows.
T = ["test/core_lang/test_s13win_plregtry.jl"]
TARGETS = T
F = "packages/windows/plregtry.jl"
MUTANTS = [
    dict(id="REG-K1 current_user is another root", file=F, targets=T,
         old="const HKEY_CURRENT_USER = _predefined_hkey(0x80000001)", new="const HKEY_CURRENT_USER = _predefined_hkey(0x80000003)"),
    dict(id="REG-K2 the root is not sign extended", file=F, targets=T,
         old="Ptr{Cvoid}(Int(reinterpret(Int32, n)) % UInt)", new="Ptr{Cvoid}(UInt(n))"),
    dict(id="REG-K3 the key handed out is unsigned", file=F, targets=T,
         old="Int((UInt(rk) % UInt32) % Int32)", new="Int(UInt(rk) % UInt32)"),
    dict(id="REG-E1 the neutral language is not tried", file=F, targets=T,
         old="if st.lang_initialised == 0\n            st.lang = LANGID", new="if st.lang_initialised == 9\n            st.lang = LANGID"),
    dict(id="REG-E2 a found text does not settle the language", file=F, targets=T,
         old="        if msg !== nothing\n            st.lang_initialised = 1\n", new="        if msg !== nothing\n"),
    dict(id="REG-E3 access denied is a system error", file=F, targets=T,
         old="if err == ERROR_ACCESS_DENIED", new="if err == ERROR_MORE_DATA"),
    dict(id="REG-S1 the first key is skipped", file=F, targets=T,
         old="    k == C_NULL && return false\n\n    i = 0\n    while true\n        rval, kname", new="    k == C_NULL && return false\n\n    i = 1\n    while true\n        rval, kname"),
    dict(id="REG-A1 the masks of a list are not joined", file=F, targets=T,
         old="mode |= access_code(ld, a)", new="mode = access_code(ld, a)"),
    dict(id="REG-O1 a missing key is an error", file=F, targets=T,
         old="    rval == ERROR_FILE_NOT_FOUND && return false\n", new=""),
    dict(id="REG-C1 a named root is closed", file=F, targets=T,
         old="if PL_is_integer(ld, h)", new="if true"),
    dict(id="REG-V1 more data is not asked for again", file=F, targets=T,
         old="if rval == ERROR_MORE_DATA", new="if rval == ERROR_NO_MORE_ITEMS"),
    dict(id="REG-V2 big endian is read as little endian", file=F, targets=T,
         old="elseif type == REG_DWORD_BIG_ENDIAN", new="elseif type == -1"),
    dict(id="REG-V3 a multi-string stops at its first text", file=F, targets=T,
         old="s += length(str) + 1", new="s = length(data) + 1"),
    dict(id="REG-V4 expand and link change places", file=F, targets=T,
         old="elseif type == REG_EXPAND_SZ", new="elseif type == REG_LINK"),
    dict(id="REG-W1 an atom goes without its NUL", file=F, targets=T,
         old="        s === nothing && return PL_instantiation_error(ld, value)\n        data = push!(_reg_cstr(s), 0x00)                            # len = strlen(data) + 1\n        type = REG_SZ",
         new="        s === nothing && return PL_instantiation_error(ld, value)\n        data = _reg_cstr(s)\n        type = REG_SZ"),
    dict(id="REG-W2 the largest int is a QWORD", file=F, targets=T,
         old="if intval > typemax(Cint)", new="if intval >= typemax(Cint)"),
    dict(id="REG-N1 volatile is not set", file=F, targets=T,
         old="ops |= REG_OPTION_VOLATILE", new="ops |= REG_OPTION_NON_VOLATILE"),
    dict(id="REG-N2 an unknown option is passed over", file=F, targets=T,
         old="            continue\n        end\n        return false\n    end\n    PL_get_nil(ld, tail) || return false\n\n    rval, skey", new="            continue\n        end\n    end\n    PL_get_nil(ld, tail) || return false\n\n    rval, skey"),
    dict(id="WIN-B1 the text keeps what follows its NUL", file="src/os/windows/win32.jl", targets=T,
         old="z === nothing ? n : min(n, z - 1)", new="n"),
]
