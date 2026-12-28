# ORIGINAL: S13H2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13H2.py — the mutation battery of S13H2 (library(http/websocket): packages/http/websocket.c and its
# static-extension entry). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13h2_swipl.jl"]
TARGETS = T
W = "packages/http/websocket.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="WS-L1 library(http/websocket) is no static extension", file=L, targets=T,
         old='("websocket", install_websocket)', new='("no_websocket", install_websocket)'),
    dict(id="WS-H1 a 126-byte payload takes the short length", file=W, targets=T,
         old='if payload_len < 126\n', new='if payload_len < 127\n'),
    dict(id="WS-H2 a 65536-byte payload takes the 16-bit length", file=W, targets=T,
         old='elseif payload_len < 65536\n', new='elseif payload_len <= 65536\n'),
    dict(id="WS-H3 the frame of a fragmented message repeats the opcode", file=W, targets=T,
         old='opcode = ctx.payload_written != 0 ? WS_OP_CONTINUE : ctx.opcode', new='opcode = ctx.opcode'),
    dict(id="WS-H4 the mask bytes are written low first", file=W, targets=T,
         old='(mask >> ((3 - i) * 8)) % UInt8', new='(mask >> (i * 8)) % UInt8'),
    dict(id="WS-M1 the mask offset is ignored", file=W, targets=T,
         old='msk[((i + offset) % 4) + 1]', new='msk[(i % 4) + 1]'),
    dict(id="WS-R1 the fin bit is not read", file=W, targets=T,
         old='fin = (c & (1 << 7)) != 0', new='fin = true'),
    dict(id="WS-R2 the reserved bits are not read", file=W, targets=T,
         old='rsv = (c >> 4) & 0x7', new='rsv = 0'),
    dict(id="WS-R3 a pong between fragments is refused", file=W, targets=T,
         old='elseif ctx.opcode == WS_OP_PONG\n', new='elseif ctx.opcode == 15\n'),
    dict(id="WS-R4 a close message leaves the stream open", file=W, targets=T,
         old='ctx.opcode == WS_OP_CLOSE ? WS_CLOSED : WS_MSG_END', new='WS_MSG_END'),
    dict(id="WS-S1 a second start_message is accepted", file=W, targets=T,
         old='PL_permission_error(ld, "start_message", "ws_stream", ws_t)\n        return FFALSE\n',
         new='PL_get_stream(ld, ws_t, SIO_OUTPUT)\n'),
    dict(id="WS-S2 ws_send without a message is accepted", file=W, targets=T,
         old='PL_permission_error(ld, "send", "ws_stream", ws_t)\n        return false\n',
         new='return true\n'),
    dict(id="WS-C1 close_parent is ignored", file=W, targets=T,
         old='parent = ctx.close_parent ? ctx.stream : nothing', new='parent = nothing'),
]
