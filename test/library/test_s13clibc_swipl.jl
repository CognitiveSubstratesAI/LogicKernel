# ORIGINAL: known vectors for packages/clib/bsd-crypt.c (the DES `crypt(3)` of library(crypt))
# test/library/test_s13clibc_swipl.jl — the vectors are swipl 10.1.20's `crypt/2` answers (the system's traditional
# DES `crypt(3)`, which bsd-crypt.c computes too); where libcrypt can be opened the two are also compared directly.
# NOT RUN when written (edit-only, S13CLIBC): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: NONE — `bsd_crypt` takes and gives bytes; no term is built

const _CB_VECTORS = [                               # (password, hash); the salt is the hash's first two characters
    ("password", "abJnggxhB/yWI"),
    ("", "..X8NBuQ4l6uQ"),
    ("abcdefgh", "zZx8AiUhD/THE"),
    ("abcdefghIJK", "zZx8AiUhD/THE"),               # only 8 bytes of the key count
    ("a", "./xT2u5QYaHcU"),
    ("foobar", "Az/bPFC5oIitA"),
    ("x y!", "9aBNf8ha4zWE6"),
    ("U*U*U*U*", "CCNf8Sbh3HDfQ")
]

_cb(pw, setting) = String(LK.bsd_crypt(Vector{UInt8}(pw), Vector{UInt8}(setting)))

@testset "bsd-crypt.c" begin
    @testset "known vectors" begin
        for (pw, hash) in _CB_VECTORS
            @test _cb(pw, hash[1:2]) == hash
            @test _cb(pw, hash) == hash             # the whole hash as the setting
        end
    end

    @testset "against the system's libcrypt" begin
        handle = LK.PL_dlopen("libcrypt.so.1", 2)
        if handle != C_NULL
            fn = LK.PL_dlsym(handle, "crypt")
            chars = String(copy(LK.bsd_itoa64))
            for i in 0:199
                pw = String([chars[mod(7i + 11j, 64) + 1] for j in 1:(i % 11)])
                salt = String([chars[mod(i, 64) + 1], chars[mod(13i + 5, 64) + 1]])
                p = ccall(fn, Ptr{UInt8}, (Cstring, Cstring), pw, salt)
                @test p != C_NULL && _cb(pw, salt) == unsafe_string(p)
            end
            pw = "\u00e9t\u00e9"                    # bytes of 128 and more in the key
            p = ccall(fn, Ptr{UInt8}, (Cstring, Cstring), pw, "ab")
            @test _cb(pw, "ab") == unsafe_string(p)
            LK.PL_dlclose(handle)
        end
    end

    # DIVERGES (bsd-crypt.jl (4)): upstream reads past `a64toi[128]`; here such a byte counts as 0, as `.` does
    @testset "a short or 8-bit setting" begin
        @test _cb("password", "") == _cb("password", "..")
        @test _cb("password", "a") == _cb("password", "a.")
        high = LK.bsd_crypt(Vector{UInt8}("password"), UInt8[0x80, 0xff])
        @test high[1:2] == UInt8[0x80, 0xff]
        @test String(high[3:end]) == _cb("password", "..")[3:end]
    end
end
