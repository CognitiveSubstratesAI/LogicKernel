# UPSTREAM: swipl-devel packages/semweb/turtle_chars.c @ 273ae2b588c1
# UPSTREAM: swipl-devel packages/semweb/turtle_chars.pl @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2009-2013, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# S13RDF1: the character classes of the RDF readers (turtle_chars.c, which turtle.c and ntriples.c include).

# PORT: turtle_chars.c wcis_pn_chars_base
"Whether the code `c` is a `PN_CHARS_BASE` (turtle_chars.c)."
function wcis_pn_chars_base(c::Int)::Bool
    if c <= 0x1fff
        if c <= 0x00d6
            if c <= 0x005a
                return c >= 0x0041 && c <= 0x005a
            else
                if c <= 0x007a
                    return c >= 0x0061 && c <= 0x007a
                else
                    return c >= 0x00c0 && c <= 0x00d6
                end
            end
        else
            if c <= 0x02ff
                if c <= 0x00f6
                    return c >= 0x00d8 && c <= 0x00f6
                else
                    return c >= 0x00f8 && c <= 0x02ff
                end
            else
                if c <= 0x037d
                    return c >= 0x0370 && c <= 0x037d
                else
                    return c >= 0x037f && c <= 0x1fff
                end
            end
        end
    else
        if c <= 0x2fef
            if c <= 0x200d
                return c >= 0x200c && c <= 0x200d
            else
                if c <= 0x218f
                    return c >= 0x2070 && c <= 0x218f
                else
                    return c >= 0x2c00 && c <= 0x2fef
                end
            end
        else
            if c <= 0xfdcf
                if c <= 0xd7ff
                    return c >= 0x3001 && c <= 0xd7ff
                else
                    return c >= 0xf900 && c <= 0xfdcf
                end
            else
                if c <= 0xfffd
                    return c >= 0xfdf0 && c <= 0xfffd
                else
                    return c >= 0x10000 && c <= 0xeffff
                end
            end
        end
    end
end

# PORT: turtle_chars.c wcis_pn_chars_extra
"Whether the code `c` is one of the characters `PN_CHARS` adds (turtle_chars.c)."
function wcis_pn_chars_extra(c::Int)::Bool
    if c <= 0x0039
        if c <= 0x002d
            return c == 0x002d
        else
            return c >= 0x0030 && c <= 0x0039
        end
    else
        if c <= 0x00b7
            return c == 0x00b7
        else
            if c <= 0x036f
                return c >= 0x0300 && c <= 0x036f
            else
                return c >= 0x203f && c <= 0x2040
            end
        end
    end
end
