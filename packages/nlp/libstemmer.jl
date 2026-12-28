# UPSTREAM: swipl-devel packages/nlp/libstemmer_c/libstemmer/libstemmer_utf8.c @ b8570e776407
# CLASS: code
# UPSTREAM NOTICE: none in packages/nlp/libstemmer_c/libstemmer/libstemmer_utf8.c (licence: the package's)
#
# S13SNOW1: the libstemmer interface over the translated stemmers of packages/nlp/stemmer/. Only the UTF-8 encoding
# exists.
# NOT PORTED: libstemmer.c, the same six functions as libstemmer_utf8.c (`sb_getenc`, `sb_stemmer_delete`, `sb_stemmer_length`,
# `sb_stemmer_list`, `sb_stemmer_new`, `sb_stemmer_stem`) over the table with the other encodings: libstemmer_c/CMakeLists.txt
# compiles libstemmer_utf8.c only. `sb_stemmer_delete` of that file frees a stemmer, which Julia's collector does.

# PORT: libstemmer_utf8.c sb_stemmer
# DIVERGES: the three function pointers are the stemmer's number `module_` (stemmer/modules_utf8.jl); `close` is the GC's.
"A stemmer: which one, and its state (libstemmer_utf8.c)."
struct sb_stemmer
    module_::Int
    env::SN_env
end

# ORIGINAL: C's stemmer_encoding_t and encodings[] (modules_utf8.h); ENC_UNKNOWN is the
# engine's IOENC name.
const SB_ENC_UNKNOWN = 0
const SB_ENC_UTF_8 = 1
const sb_encodings = (("UTF_8", SB_ENC_UTF_8),)

# PORT: libstemmer_utf8.c sb_getenc
"The encoding named `charenc`; UTF-8 for `nothing` (the C's NULL)."
function sb_getenc(charenc::Union{Nothing, String})::Int
    charenc === nothing && return SB_ENC_UTF_8
    for (name, enc) in sb_encodings
        name == charenc && return enc
    end
    return SB_ENC_UNKNOWN
end

# PORT: libstemmer_utf8.c sb_stemmer_list
"The names of the algorithms (libstemmer_utf8.c)."
sb_stemmer_list() = algorithm_names

# PORT: libstemmer_utf8.c sb_stemmer_new
# DIVERGES: `nothing` where the C returns NULL.
"A new stemmer for `algorithm`, or `nothing` (libstemmer_utf8.c)."
function sb_stemmer_new(
    algorithm::String, charenc::Union{Nothing, String}=nothing
)::Union{Nothing, sb_stemmer}
    sb_getenc(charenc) == SB_ENC_UNKNOWN && return nothing
    for (name, id) in modules
        name == algorithm && return sb_stemmer(id, sn_module_create(id))
    end
    return nothing
end

# `sb_stemmer_delete` is the GC's.

# PORT: libstemmer_utf8.c sb_stemmer_stem
# DIVERGES: `word` is a byte vector; returns the state's buffer (its first `sb_stemmer_length` bytes are the stem) or
# `nothing`.
"Stem the `size` bytes of `word` (libstemmer_utf8.c)."
function sb_stemmer_stem(
    stemmer_::sb_stemmer, word_::Vector{UInt8}, size::Int
)::Union{Nothing, Vector{UInt8}}
    env = stemmer_.env
    if SN_set_current(env, size, word_) != 0
        env.l = 0
        return nothing
    end
    ret = sn_module_stem(stemmer_.module_, env)
    ret < 0 && return nothing
    env.p[env.l + 1] = 0
    return env.p
end

# PORT: libstemmer_utf8.c sb_stemmer_length
"The length of the last stem (libstemmer_utf8.c)."
sb_stemmer_length(stemmer_::sb_stemmer) = stemmer_.env.l
