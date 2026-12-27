# UPSTREAM: swipl-devel packages/clib/md5passwd.c @ 1bf95202fc6b
# CLASS: code
# COPYRIGHT: "THE BEER-WARE LICENSE" (Revision 42):
# COPYRIGHT: <phk@login.dknet.dk> wrote this file.  As long as you retain this notice you
# COPYRIGHT: can do whatever you want with this stuff. If we meet some day, and you think
# COPYRIGHT: this stuff is worth it, you can buy me a beer in return.   Poul-Henning Kamp
#
# S13CCRY: the `\$1\$` (MD5) password hash of library(crypt), over md5.c (packages/clib/md5.jl).
# DIVERGES (named once here): `pw` and `salt` are byte vectors without a NUL (C strings); the result is a new vector
# where md5passwd.c returns its static buffer `passwd[120]`.

# PORT: md5passwd.c itoa64
"0 ... 63 => the characters of the hash."
const itoa64 = "./0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"

# PORT: md5passwd.c to64
# DIVERGES: appends to `s`.
"Append `n` characters of `v`, six bits each, low bits first (md5passwd.c)."
function to64(s::Vector{UInt8}, v::UInt32, n::Int)::Nothing
    for _ in 1:n
        push!(s, codeunit(itoa64, Int(v & 0x3f) + 1))
        v >>= 6
    end
    return nothing
end

# ORIGINAL (S13R5): the expression `(final[a]<<16) | (final[b]<<8) | final[c]` that `md5_crypt` writes out five times.
"The three bytes `a`, `b`, `c` (counted from 0) of the digest `final` as one number."
md5_word(final::Vector{UInt8}, a::Int, b::Int, c::Int)::UInt32 =
    (UInt32(final[a + 1]) << 16) | (UInt32(final[b + 1]) << 8) | UInt32(final[c + 1])

# PORT: md5passwd.c md5_crypt
"The `\$1\$` hash of the password `pw` with the salt `salt` (md5passwd.c)."
function md5_crypt(pw::Vector{UInt8}, salt::Vector{UInt8})::Vector{UInt8}
    magic = UInt8[0x24, 0x31, 0x24]                             # "$1$": this string is magic for this algorithm
    pwlen = length(pw)

    # Refine the salt first: skip the magic string; it stops at the first '$', max 8 chars
    sp = 0
    length(salt) >= 3 && view(salt, 1:3) == magic && (sp = 3)
    ep = sp
    while ep < length(salt) && salt[ep + 1] != UInt8('$') && ep < sp + 8
        ep += 1
    end
    rawsalt = salt[(sp + 1):ep]
    sl = length(rawsalt)                                        # the length of the true salt

    ctx = md5_state_t()
    ctx1 = md5_state_t()
    md5_init(ctx)
    md5_append(ctx, pw, pwlen)                                  # the password first
    md5_append(ctx, magic, 3)                                   # then our magic string
    md5_append(ctx, rawsalt, sl)                                # then the raw salt

    md5_init(ctx1)                                              # then as many characters of the MD5(pw,salt,pw)
    md5_append(ctx1, pw, pwlen)
    md5_append(ctx1, rawsalt, sl)
    md5_append(ctx1, pw, pwlen)
    final = md5_finish(ctx1)
    pl = pwlen
    while pl > 0
        md5_append(ctx, final, pl > 16 ? 16 : pl)
        pl > 16 || break
        pl -= 16
    end

    fill!(final, 0x00)                  # don't leave anything around in vm they could use

    i = pwlen                                                   # then something really weird...
    while i != 0
        md5_append(ctx, (i & 1) != 0 ? final : pw, 1)
        i >>= 1
    end

    passwd = vcat(magic, rawsalt, UInt8('$'))                   # now make the output string
    final = md5_finish(ctx)

    # and now, just to make sure things don't run too fast
    for i in 0:999
        md5_init(ctx1)
        if (i & 1) != 0
            md5_append(ctx1, pw, pwlen)
        else
            md5_append(ctx1, final, 16)
        end
        i % 3 != 0 && md5_append(ctx1, rawsalt, sl)
        i % 7 != 0 && md5_append(ctx1, pw, pwlen)
        if (i & 1) != 0
            md5_append(ctx1, final, 16)
        else
            md5_append(ctx1, pw, pwlen)
        end
        final = md5_finish(ctx1)
    end

    to64(passwd, md5_word(final, 0, 6, 12), 4)
    to64(passwd, md5_word(final, 1, 7, 13), 4)
    to64(passwd, md5_word(final, 2, 8, 14), 4)
    to64(passwd, md5_word(final, 3, 9, 15), 4)
    to64(passwd, md5_word(final, 4, 10, 5), 4)
    to64(passwd, UInt32(final[12]), 2)

    fill!(final, 0x00)                  # don't leave anything around in vm they could use
    return passwd
end
