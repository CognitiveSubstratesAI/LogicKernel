# UPSTREAM: swipl-devel packages/nlp/libstemmer_c/examples/stemwords.c @ b8570e776407
# CLASS: code
# UPSTREAM NOTICE: none in packages/nlp/libstemmer_c/examples/stemwords.c (licence: the package's)
#
# S13CLIBC: the example program of libstemmer, a command line interface over `sb_stemmer`. packages/nlp/CMakeLists.txt
# does not build it.
#
# DIVERGES (named once here, cited by the functions):
#   (1) the standard streams and `argv` (with the program name first) are arguments, `exit(n)` is the return value of
#       `stemwords_main`;
#   (2) the line buffer is a Julia vector: no allocation failure, so no `error` label.

# PORT: stemwords.c stem_file as stemwords_stem_file
# DIVERGES: (2). `isupper`/`tolower` are those of the C locale, which the program never leaves.
"Stem the words of `f_in`, one per line, to `f_out`, laid out as `pretty` says (stemwords.c)."
function stemwords_stem_file(stemmer::sb_stemmer, f_in::IO, f_out::IO, pretty::Int)::Int
    b = UInt8[]
    while true
        eof(f_in) && return 0
        ch = Int(read(f_in, UInt8))
        empty!(b)
        inlen = 0
        while true
            (ch == Int('\n') || ch == -1) && break
            (ch < 0x80 || ch > 0xbf) && (inlen += 1)    # update count of utf-8 characters
            Int('A') <= ch <= Int('Z') && (ch += 32)    # force lower case
            push!(b, ch % UInt8)
            ch = eof(f_in) ? -1 : Int(read(f_in, UInt8))
        end

        i = length(b)
        stemmed = sb_stemmer_stem(stemmer, b, i)
        if stemmed === nothing
            return 1                                    # "Out of memory"
        end
        if pretty == 1
            write(f_out, b)
            write(f_out, " -> ")
        elseif pretty == 2
            write(f_out, b)
            if sb_stemmer_length(stemmer) > 0
                if inlen < 30
                    for _ in (30 - inlen):-1:1
                        write(f_out, " ")
                    end
                else
                    write(f_out, "\n")
                    for _ in 30:-1:1
                        write(f_out, " ")
                    end
                end
            end
        end
        n = findfirst(==(0x00), stemmed)                # fputs
        write(f_out, view(stemmed, 1:(n === nothing ? length(stemmed) : n - 1)))
        write(f_out, "\n")
    end
end

# PORT: stemwords.c usage as stemwords_usage
# DIVERGES: (1).
"Write the command line syntax to `out` and give `n` (stemwords.c)."
function stemwords_usage(out::IO, progname::String, n::Int)::Int
    write(
        out,
        "usage: ", progname,
        " [-l <language>] [-i <input file>] [-o <output file>] [-c <character encoding>] [-p[2]] [-h]\n",
        "\n",
        "The input file consists of a list of words to be stemmed, one per\n",
        "line. Words should be in lower case, but (for English) A-Z letters\n",
        "are mapped to their a-z equivalents anyway. If omitted, stdin is\n",
        "used.\n",
        "\n",
        "If -c is given, the argument is the character encoding of the input\n",
        "and output files.  If it is omitted, the UTF-8 encoding is used.\n",
        "\n",
        "If -p is given the output file consists of each word of the input\n",
        "file followed by \"->\" followed by its stemmed equivalent.\n",
        "If -p2 is given the output file is a two column layout containing\n",
        "the input words in the first column and the stemmed eqivalents in\n",
        "the second column.\n",
        "Otherwise, the output file consists of the stemmed words, one per\n",
        "line.\n",
        "\n",
        "-h displays this help\n"
    )
    return n
end

# PORT: stemwords.c main as stemwords_main
# DIVERGES: (1).
"The program: options of `argv`, then `stemwords_stem_file`; the exit status (stemwords.c `main`)."
function stemwords_main(argv::Vector{String}, stdin_::IO, stdout_::IO, stderr_::IO)::Int
    in_ = nothing
    out = nothing
    language = "english"
    charenc = nothing
    i = 2
    pretty = 0
    progname = argv[1]

    while i <= length(argv)
        s = argv[i]
        i += 1
        if startswith(s, "-")
            if s == "-o" || s == "-i" || s == "-l" || s == "-c"
                if i > length(argv)
                    write(stderr_, s, " requires an argument\n")
                    return 1
                end
                value = argv[i]
                i += 1
                if s == "-o"
                    out = value
                elseif s == "-i"
                    in_ = value
                elseif s == "-l"
                    language = value
                else
                    charenc = value
                end
            elseif s == "-p2"
                pretty = 2
            elseif s == "-p"
                pretty = 1
            elseif s == "-h"
                return stemwords_usage(stdout_, progname, 0)
            else
                write(stderr_, "option ", s, " unknown\n")
                return stemwords_usage(stdout_, progname, 1)
            end
        else
            write(stderr_, "unexpected parameter ", s, "\n")
            return stemwords_usage(stdout_, progname, 1)
        end
    end

    # prepare the files
    local f_in::IO
    local f_out::IO
    try
        f_in = if in_ === nothing
            stdin_
        elseif isdir(in_)                       # fopen(3) opens it, and the first getc(3) answers EOF
            IOBuffer()
        else
            open(in_, "r")
        end
    catch e
        e isa SystemError || rethrow()
        write(stderr_, "file ", in_::String, " not found\n")
        return 1
    end
    try
        f_out = out === nothing ? stdout_ : open(out, "w")
    catch e
        e isa SystemError || rethrow()
        in_ === nothing || close(f_in)
        write(stderr_, "file ", out::String, " cannot be opened\n")
        return 1
    end

    # do the stemming process
    stemmer = sb_stemmer_new(language, charenc)
    status = 1
    if stemmer === nothing
        if charenc === nothing
            write(stderr_, "language `", language, "' not available for stemming\n")
        else
            write(
                stderr_,
                "language `",
                language,
                "' not available for stemming in encoding `",
                charenc,
                "'\n"
            )
        end
    else
        status = stemwords_stem_file(stemmer, f_in, f_out, pretty)
        status == 0 || write(stderr_, "Out of memory")
    end

    in_ === nothing || close(f_in)
    out === nothing || close(f_out)
    return status
end
