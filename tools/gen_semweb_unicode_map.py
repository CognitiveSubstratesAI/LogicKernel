# ORIGINAL: writes packages/semweb/unicode_map.txt from the C table of swipl-devel packages/semweb/unicode_map.c.
# Usage: git -C <swipl-devel>/packages/semweb show 273ae2b588c1:unicode_map.c | python3 -I tools/gen_semweb_unicode_map.py
#            > packages/semweb/unicode_map.txt
# A line is `<code> <sort point>`, both hexadecimal, for each code whose sort point is not `code << 8`: that is
# sort_point's answer for a code without a table, so the omitted entries read the same.
import re
import sys

source = sys.stdin.read()
pages = re.findall(r"ucp0x([0-9a-f]{2})\[256\] =\n\{([^}]*)\}", source)
used = re.search(r"ucoll_map\[UNICODE_MAP_SIZE\] =\n\{([^}]*)\}", source).group(1)
slots = [s.strip() for s in used.split(",")]
assert len(slots) == 128
assert [int(p, 16) for p, _ in pages] == [i for i, s in enumerate(slots) if s != "NULL"]
assert all(s == "NULL" or s == "ucp0x%02x" % i for i, s in enumerate(slots))
print("# UPSTREAM: swipl-devel packages/semweb/unicode_map.c @ 273ae2b588c1 (written by tools/gen_semweb_unicode_map.py)")
for page, body in pages:
    values = [int(v, 16) for v in re.findall(r"0x[0-9a-f]+", body)]
    assert len(values) == 256
    for i, value in enumerate(values):
        code = int(page, 16) * 256 + i
        if value != code << 8:
            print("%x %x" % (code, value))
