% The rows of test_s13proto_swipl.jl: the foreign library protobufs (packages/protobufs/protobufs.c) and, through it,
% library(protobufs). ONE program on both sides.
:- use_module('../../packages/protobufs/protobufs').
:- use_module('../../packages/protobufs/protobufs/gen_pb/google/protobuf/descriptor_pb').
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% errors: the formal term only
norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

zz(I, Z) :- protobufs:int64_zigzag(I, Z).

% uint32_codes/2
t(t01, L) :- r(protobufs:uint32_codes(16'01020304, C), C, L).
t(t02, L) :- r(protobufs:uint32_codes(N, [1,2,3,4]), N, L).
t(t03, L) :- r(protobufs:uint32_codes(_, _), x, L).
t(t04, L) :- r(protobufs:uint32_codes(_, [1,2,3]), x, L).
t(t05, L) :- r(protobufs:uint32_codes(-1, _), x, L).
t(t06, L) :- r(protobufs:uint32_codes(16'100000000, _), x, L).
t(t07, L) :- r(protobufs:uint32_codes(foo, _), x, L).
% int32_codes/2
t(t08, L) :- r(protobufs:int32_codes(-2, C), C, L).
t(t09, L) :- r(protobufs:int32_codes(N, [254,255,255,255]), N, L).
t(t10, L) :- r(protobufs:int32_codes(_, _), x, L).
t(t11, L) :- r(protobufs:int32_codes(_, abc), x, L).
t(t12, L) :- r(protobufs:int32_codes(16'80000000, _), x, L).
% uint64_codes/2
t(t13, L) :- r(protobufs:uint64_codes(16'0102030405060708, C), C, L).
t(t14, L) :- r(protobufs:uint64_codes(N, [255,255,255,255,255,255,255,255]), N, L).
t(t15, L) :- r(protobufs:uint64_codes(_, _), x, L).
t(t16, L) :- r(protobufs:uint64_codes(-1, _), x, L).
t(t17, L) :- r(protobufs:uint64_codes(_, [1]), x, L).
% int64_codes/2
t(t18, L) :- r(protobufs:int64_codes(-3, C), C, L).
t(t19, L) :- r(protobufs:int64_codes(N, [253,255,255,255,255,255,255,255]), N, L).
t(t20, L) :- r(protobufs:int64_codes(_, _), x, L).
t(t21, L) :- r(protobufs:int64_codes(1.5, _), x, L).
t(t22, L) :- r(protobufs:int64_codes(_, [1,2,3,4]), x, L).
% float32_codes/2
t(t23, L) :- r(protobufs:float32_codes(1.5, C), C, L).
t(t24, L) :- r(protobufs:float32_codes(F, [0,0,192,63]), F, L).
t(t25, L) :- r(protobufs:float32_codes(3, C), C, L).
t(t26, L) :- r(protobufs:float32_codes(_, _), x, L).
t(t27, L) :- r(protobufs:float32_codes(F, [0,0,128,127]), F, L).
t(t28, L) :- r(protobufs:float32_codes(1.0e300, C), C, L).
% float64_codes/2
t(t29, L) :- r(protobufs:float64_codes(-2.5, C), C, L).
t(t30, L) :- r(protobufs:float64_codes(F, [0,0,0,0,0,0,4,192]), F, L).
t(t31, L) :- r(protobufs:float64_codes(_, [1,2]), x, L).
% int64_zigzag/2
t(t32, L) :- r(maplist(zz, [0,-1,1,-2,9223372036854775807,-9223372036854775808], Zs), Zs, L).
t(t33, L) :- r(maplist(zz, Is, [0,1,2,3,18446744073709551615]), Is, L).
t(t34, L) :- r(protobufs:int64_zigzag(_, _), x, L).
t(t35, L) :- r(protobufs:int64_zigzag(_, -1), x, L).
t(t36, L) :- r(protobufs:int64_zigzag(9223372036854775808, _), x, L).
% uint32_int32/2
t(t37, L) :- r(protobufs:uint32_int32(16'ffffffff, I), I, L).
t(t38, L) :- r(protobufs:uint32_int32(U, -2), U, L).
t(t39, L) :- r(protobufs:uint32_int32(16'ffffffff80000000, I), I, L).
t(t40, L) :- r(protobufs:uint32_int32(16'100000000, _), x, L).
t(t41, L) :- r(protobufs:uint32_int32(_, _), x, L).
% uint64_int64/2
t(t42, L) :- r(protobufs:uint64_int64(18446744073709551615, I), I, L).
t(t43, L) :- r(protobufs:uint64_int64(U, -2), U, L).
t(t44, L) :- r(protobufs:uint64_int64(_, _), x, L).
t(t45, L) :- r(protobufs:uint64_int64(-1, _), x, L).
% int64_float64/2
t(t46, L) :- r(protobufs:int64_float64(I, 1.0), I, L).
t(t47, L) :- r(protobufs:int64_float64(4611686018427387904, F), F, L).
t(t48, L) :- r(protobufs:int64_float64(_, _), x, L).
t(t49, L) :- r(protobufs:int64_float64(_, abc), x, L).
% int32_float32/2
t(t50, L) :- r(protobufs:int32_float32(I, 1.0), I, L).
t(t51, L) :- r(protobufs:int32_float32(-1077936128, F), F, L).
t(t52, L) :- r(protobufs:int32_float32(_, _), x, L).
t(t53, L) :- r(protobufs:int32_float32(16'80000000, _), x, L).
% end to end: protobuf_message/2,3
t(t54, L) :- r(protobuf_message(protobuf([integer(1,300), string(2,abc)]), C), C, L).
t(t55, L) :- r(protobuf_message(protobuf([integer(1,I), string(2,S)]), [8,172,2,18,3,97,98,99]), I-S, L).
t(t56, L) :- r(protobuf_message(protobuf([float(1,1.5), double(2,-2.5), signed64(3,-5), integer32(4,-7),
                                          unsigned64(5,9), boolean(6,true)]), C), C, L).
t(t57, L) :- r(protobuf_message(protobuf([integer(1,I)]), [8,1,255], Rest), I-Rest, L).
% end to end: serialize and parse with the descriptor meta data
t(t58, L) :- r(protobuf_serialize_to_codes(
                   _{name: "a.proto", package: "p",
                     message_type: [_{name: "M",
                                      field: [_{name: "f", number: 1, label: 'LABEL_OPTIONAL', type: 'TYPE_INT32'}]}]},
                   '.google.protobuf.FileDescriptorProto', C), C, L).
t(t59, L) :- r(( protobuf_serialize_to_codes(_{name: "a.proto", package: "p"},
                                             '.google.protobuf.FileDescriptorProto', C2),
                 protobuf_parse_from_codes(C2, '.google.protobuf.FileDescriptorProto', D),
                 get_dict(name, D, N), get_dict(package, D, P) ), N-P, L).

% utf8_codes_strict/2: t60 to t69, 10.1.21 (packages-protobufs 37f6ae2), values from protobufs.c and upstream's
% test_protobufs.pl; the installed swipl is 10.1.20 and answers existence_error(procedure, ...).
invalid_utf8([0xff]).
invalid_utf8([0x80]).
invalid_utf8([0xc0,0x80]).
invalid_utf8([0xc2,0x41]).
invalid_utf8([0xe0,0x9f,0xbf]).
invalid_utf8([0xe1,0x80,0x41]).
invalid_utf8([0xed,0xa0,0x80]).
invalid_utf8([0xf0,0x8f,0xbf,0xbf]).
invalid_utf8([0xf4,0x90,0x80,0x80]).
invalid_utf8([0xf1,0x80,0x41,0x80]).
invalid_utf8([0xf1,0x80,0x80,0x41]).
invalid_utf8([0xf5,0x80,0x80,0x80]).
invalid_utf8([0xe2,0x82]).
invalid_utf8([0xf0,0x9f,0x98]).
invalid_utf8([0x41,0xc3]).

t(t60, L) :- r(findall(B, ( invalid_utf8(B), protobufs:utf8_codes_strict(_, B) ), Bs), Bs, L).
t(t61, L) :-
    r(protobufs:utf8_codes_strict(C, [0x41, 0xc3,0xa9, 0xe2,0x82,0xac, 0xf0,0x9f,0x98,0x80, 0xef,0xbf,0xbf]), C, L).
t(t62, L) :- r(protobufs:utf8_codes_strict([0x41, 0xe9, 0x20ac, 0x1f600, 0xffff], B), B, L).
t(t63, L) :- r(protobufs:utf8_codes_strict([0xd800], B), B, L).
t(t64, L) :- r(protobufs:utf8_codes_strict([0'a|_], B), B, L).
t(t65, L) :- r(protobufs:utf8_codes_strict(foo, B), B, L).
t(t66, L) :- r(protobufs:utf8_codes_strict(C, [300]), C, L).
t(t67, L) :- r(protobufs:utf8_codes_strict([65,66], [65,67]), x, L).
t(t68, L) :-
    r(protobufs:utf8_codes_strict(C, [0xc2,0x80, 0xdf,0xbf, 0xe0,0xa0,0x80, 0xed,0x9f,0xbf, 0xee,0x80,0x80,
                                      0xf0,0x90,0x80,0x80, 0xf4,0x8f,0xbf,0xbf]), C, L).
t(t69, L) :- r(( protobufs:utf8_codes_strict(C, []), protobufs:utf8_codes_strict([], B) ), C-B, L).
