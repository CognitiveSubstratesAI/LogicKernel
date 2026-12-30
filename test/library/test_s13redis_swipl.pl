% The rows of test_s13redis_swipl.jl: the foreign library redis4pl (packages/redis/redis4pl.c): the RESP protocol read
% from and written on a stream. No server. ONE program on both sides; the files are written in the working directory.
:- use_foreign_library(foreign(redis4pl)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

norm(ex(error(syntax_error(M), stream(_, L, P, C))), ex(syntax(M, L, P, C))) :- !.
norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

in_file(lk_s13redis_in).
out_file(lk_s13redis_out).

put_bytes(Text) :-
    in_file(F), open(F, write, S, [type(binary)]), format(S, "~s", [Text]), close(S).

% read the messages of the bytes Text: MsgIn is the argument, the answer Out-Error-Push
read1(Text, MsgIn, MsgOut, Error, Push) :-
    put_bytes(Text),
    in_file(F),
    setup_call_cleanup(
        open(F, read, S, [type(binary)]),
        redis_read_msg(S, MsgIn, MsgOut, Error, Push),
        close(S)).

m(Text, M-E-P, Line) :- r(read1(Text, M, M, E, P), M-E-P, Line).
as(Type, Text, M-E-P, Line) :-
    r(read1(Text, M as Type, M as Type, E, P), M-E-P, Line).

% the reply of the form `M as T` is M as T on output
t(t01, L) :- m("+OK\r\n", _, L).
t(t02, L) :- m(":1234\r\n", _, L).
t(t03, L) :- m(":-99999999999999999999\r\n", _, L).
t(t04, L) :- m("$5\r\nhello\r\n", _, L).
t(t05, L) :- m("$-1\r\n", _, L).
t(t06, L) :- m("_\r\n", _, L).
t(t07, L) :- m("#t\r\n", _, L).
t(t08, L) :- m("#x\r\n", _, L).
t(t09, L) :- m(",3.25\r\n", _, L).
t(t10, L) :- m(",-inf\r\n", _, L).
t(t11, L) :- m("(123456789012345678901234567890\r\n", _, L).
t(t12, L) :- m("*3\r\n:1\r\n$1\r\na\r\n*0\r\n", _, L).
t(t13, L) :- m("*-1\r\n", _, L).
t(t14, L) :- m("*?\r\n:7\r\n.\r\n", _, L).
t(t15, L) :- m("*?\r\n:1\r\n:2\r\n.\r\n", _, L).
t(t16, L) :- m("%2\r\n+a\r\n:1\r\n+b\r\n:2\r\n", _, L).
t(t17, L) :- m("%?\r\n+a\r\n:1\r\n+b\r\n:2\r\n.\r\n", _, L).
t(t18, L) :- m("~2\r\n:1\r\n:2\r\n", _, L).
t(t19, L) :- m("|1\r\n+k\r\n:1\r\n:5\r\n", _, L).
t(t20, L) :- m(">2\r\n+message\r\n+x\r\n", _, L).
t(t21, L) :- m("-ERR wrong number\r\n", _, L).
t(t22, L) :- m("!10\r\nWRONG type\r\n", _, L).
t(t23, L) :- m("=9\r\ntxt:abcde\r\n", _, L).
t(t24, L) :- m("$?\r\n;3\r\nabc\r\n;2\r\nde\r\n;0\r\n", _, L).
t(t25, L) :- m("*1\r\n", _, L).
t(t26, L) :- m("$3\r\nab", _, L).
t(t27, L) :- m(":12a\r\n", _, L).
t(t28, L) :- m("?x\r\n", _, L).
t(t29, L) :- m(".\r\n", _, L).
t(t30, L) :- m(":1\rx", _, L).

% typed replies
t(t31, L) :- as(atom, "$3\r\nabc\r\n", _, L).
t(t32, L) :- as(codes, "$2\r\n\xC3\\xA9\\r\n", _, L).
t(t33, L) :- as(bytes, "$2\r\n\xC3\\xA9\\r\n", _, L).
t(t34, L) :- as(chars, "$2\r\nab\r\n", _, L).
t(t35, L) :- as(string(bytes), "$2\r\n\xC3\\xA9\\r\n", _, L).
t(t36, L) :- as(integer, "$2\r\n42\r\n", _, L).
t(t37, L) :- as(integer, "$3\r\n4.5\r\n", _, L).
t(t38, L) :- as(float, "$2\r\n42\r\n", _, L).
t(t39, L) :- as(rational, "$3\r\n1r3\r\n", _, L).
t(t40, L) :- as(number, "$4\r\n-1.5\r\n", _, L).
t(t41, L) :- as(tagged_integer, "$20\r\n99999999999999999999\r\n", _, L).
t(t42, L) :- as(auto, "$2\r\n17\r\n", _, L).
t(t43, L) :- as(auto, "$3\r\nx17\r\n", _, L).
t(t44, L) :- as(auto(string, integer), "$3\r\n1.5\r\n", _, L).
t(t45, L) :- as(pairs(atom, integer), "*4\r\n$1\r\na\r\n$1\r\n1\r\n$1\r\nb\r\n$1\r\n2\r\n", _, L).
t(t46, L) :- as(dict(atom, auto), "%1\r\n+k\r\n$1\r\n7\r\n", _, L).
t(t47, L) :- as(dict(auto), "*2\r\n$3\r\nage\r\n$2\r\n30\r\n", _, L).
t(t48, L) :- as(pairs(atom, atom), "*3\r\n$1\r\na\r\n$1\r\nb\r\n$1\r\nc\r\n", _, L).
t(t49, L) :- as(dict_key, "$2\r\n12\r\n", _, L).
t(t50, L) :- as(foo, "+OK\r\n", _, L).
t(t51, L) :- as(atom(latin), "+OK\r\n", _, L).
t(t52, L) :- as(auto(integer, integer), "+OK\r\n", _, L).
t(t53, L) :- as(3, "+OK\r\n", _, L).
t(t54, L) :- m("$11\r\n\x00\T\x00\f(X,Y,X)\r\n", _, L).

% writing: the bytes of the command, as codes
written(Goal, Codes) :-
    out_file(F),
    setup_call_cleanup(
        open(F, write, S, [type(binary)]),
        call(Goal, S),
        close(S)),
    setup_call_cleanup(
        open(F, read, R, [type(binary)]),
        read_string(R, _, Str),
        close(R)),
    string_codes(Str, Codes).

w(Message, Codes, Line) :-
    r(written(wr(Message), Codes), Codes, Line).
wr(Message, S) :- redis_write_msg(S, Message).

t(t55, L) :- w(ping, _, L).
t(t56, L) :- w(set(key, "value"), _, L).
t(t57, L) :- w(set(a:b:c, 42), _, L).
t(t58, L) :- w(set(a:f(x), 1.5), _, L).
t(t59, L) :- w(set(k, f(X, 'A b', X)), _, L).
t(t60, L) :- w(set(k, prolog(f(_))), _, L).
t(t61, L) :- w(set(k, [a] as prolog), _, L).
t(t62, L) :- w(set(k, x as foo), _, L).
t(t63, L) :- w(set(k, '\u00E9'), _, L).
t(t64, L) :- w("str", _, L).
t(t65, L) :- w(f(), _, L).
t(t66, L) :- r(written(nf, C), C, L).
nf(S) :- redis_write_msg_no_flush(S, get(k)).

% resync: skip to the bulk string holding the magic, then read what follows
resync(Text, Magic, M) :-
    put_bytes(Text),
    in_file(F),
    setup_call_cleanup(
        open(F, read, S, [type(binary)]),
        ( '$redis_resync'(S, Magic), redis_read_msg(S, M, M, _, _) ),
        close(S)).
t(t67, L) :- r(resync("junk\r\n$4\r\n1234\r\n:9\r\n", "1234", M), M, L).
t(t68, L) :- r(resync("junk\r\n", "1234", M), M, L).
t(t69, L) :- r(resync("", foo, M), M, L).

% t70 is NOT swipl's answer: a `# DIVERGES` of packages/redis/redis4pl.jl, pinned as the kernel answers.
% auto/2 nested past the seven entries of upstream's type array: the array grows and the innermost type is refused.
deep_auto(0, auto) :- !.
deep_auto(N, auto(T, integer)) :- M is N - 1, deep_auto(M, T).
t(t70, L) :- deep_auto(10, Type), as(Type, "$2\r\n17\r\n", _, L).
t(t71, L) :- m("=3\r\nabc\r\n", _, L).

% 10.1.21 (packages-redis 899d1a6)
t(t72, L) :- m("=-1\r\n", _, L).
t(t73, L) :- m("=5\r\ntxt-a\r\n", _, L).
t(t74, L) :- m("=4\r\ntxt:\r\n", _, L).
t(t75, L) :- m("!-1\r\n", _, L).
t(t76, L) :- m("-ERR\r\n", _, L).
t(t77, L) :- m("-ERR-x y\r\n", _, L).
t(t78, L) :- m("-\r\n", _, L).
t(t79, L) :- r(( read1("!7\r\nAB x\u0000yz\r\n", _, _, error(redis_error(C, M), _), _), string_codes(M, Cs) ), C-Cs, L).
t(t80, L) :- m("*2\r\n:1\r\n-ERR nested one\r\n", _, L).
t(t81, L) :- m(",inf\r\n", _, L).
t(t82, L) :- m(",\r\n", _, L).
t(t83, L) :- m(",1.5x\r\n", _, L).
t(t84, L) :- m(",1e3\r\n", _, L).
t(t85, L) :- m(":9223372036854775807\r\n", _, L).
t(t86, L) :- m(":9223372036854775808\r\n", _, L).
t(t87, L) :- m(":-9223372036854775808\r\n", _, L).
t(t88, L) :- m(":\r\n", _, L).
t(t89, L) :- m(":-\r\n", _, L).
t(t90, L) :- m(":?\r\n", _, L).
t(t91, L) :- m("(-42\r\n", _, L).
t(t92, L) :- m("(\r\n", _, L).
t(t93, L) :- m("(-\r\n", _, L).
t(t94, L) :- m("(1+2\r\n", _, L).
t(t95, L) :- m("%?\r\n+a\r\n:1\r\n+b\r\n.\r\n", _, L).
t(t96, L) :- m("%?\r\n.\r\n", _, L).
t(t97, L) :- m("*1\r\n>1\r\n:1\r\n", _, L).
t(t98, L) :- as(integer, "$3\r\nabc\r\n", _, L).
t(t99, L) :- as(number, "$7\r\nfoo(X).\r\n", _, L).

% N arrays of one element around an integer
nested(N, Text) :-
    length(Ls, N),
    maplist(=("*1\r\n"), Ls),
    append(Ls, [":7\r\n"], Ts),
    atomics_to_string(Ts, Text).
depth(7, 0) :- !.
depth([X], N) :- depth(X, N0), N is N0+1.
t(t100, L) :- nested(255, Text), r(( read1(Text, M, M, _, _), depth(M, D) ), D, L).
t(t101, L) :- nested(256, Text), m(Text, _, L).
t(t102, L) :- m("+\u00C9A\r\n", _, L).

% 11.0.4 (packages-redis 7d9f58d): a stream that fails while it is read gives its own error, no syntax error.
:- use_module(library(prolog_stream)).
lk_s13redis_src:stream_read(_, _) :- throw(lk_s13redis_stop).
lk_s13redis_src:stream_close(_).
failing(Goal) :-
    setup_call_cleanup(
        open_prolog_stream(lk_s13redis_src, read, S, []),
        call(Goal, S),
        close(S)).
read_failing(S) :- redis_read_msg(S, M, M, _, _).
resync_failing(S) :- '$redis_resync'(S, "1234").
t(t103, L) :- r(failing(read_failing), x, L).
t(t104, L) :- r(failing(resync_failing), x, L).
