% ORIGINAL: the rows of test/core_lang/test_remgap1.jl — no swipl-devel counterpart.
% test/core_lang/test_remgap1.pl — REMGAP1's rows: pl-arith.c's compareNumbers predicates (<, >, =<, >=, =\=, =:=), the macro members
% (UNAIRY_FLOAT_FUNCTION, BINAIRY_FLOAT_FUNCTION, BINAIRY_INT_FUNCTION) and pl-comp.c's variable slots (getVarDef, resetVarDefs,
% freeVarDefs, resetVars) and decompiled compounds (put_functor). Each `tN(R)` is one row; test_remgap1.out holds the pin's
% (swipl 10.1.20, 18168e62) answers. An error is err(Formal) (its context left out).
% UNTESTED on the kernel: written without a compile, the gate decides
cmpr(G, R) :- catch(( G -> R = true ; R = false ), error(E, _), R = err(E)).
val(Ex, R) :- catch(( X is Ex, R = X ), error(E, _), R = err(E)).
% the value to 6 digits: a last-bit difference of the libm cannot show
valr(Ex, R) :- catch(( X is integer(Ex*1.0e6), R = X ), error(E, _), R = err(E)).
% --- comparison predicates
t0(R) :- cmpr((1) < (2), R).
t1(R) :- cmpr((1) > (2), R).
t2(R) :- cmpr((1) =< (2), R).
t3(R) :- cmpr((1) >= (2), R).
t4(R) :- cmpr((1) =\= (2), R).
t5(R) :- cmpr((1) =:= (2), R).
t6(R) :- cmpr((2) < (1), R).
t7(R) :- cmpr((2) > (1), R).
t8(R) :- cmpr((2) =< (1), R).
t9(R) :- cmpr((2) >= (1), R).
t10(R) :- cmpr((2) =\= (1), R).
t11(R) :- cmpr((2) =:= (1), R).
t12(R) :- cmpr((3) < (3), R).
t13(R) :- cmpr((3) > (3), R).
t14(R) :- cmpr((3) =< (3), R).
t15(R) :- cmpr((3) >= (3), R).
t16(R) :- cmpr((3) =\= (3), R).
t17(R) :- cmpr((3) =:= (3), R).
t18(R) :- cmpr((1) < (1.0), R).
t19(R) :- cmpr((1) > (1.0), R).
t20(R) :- cmpr((1) =< (1.0), R).
t21(R) :- cmpr((1) >= (1.0), R).
t22(R) :- cmpr((1) =\= (1.0), R).
t23(R) :- cmpr((1) =:= (1.0), R).
t24(R) :- cmpr((1.0) < (1), R).
t25(R) :- cmpr((1.0) > (1), R).
t26(R) :- cmpr((1.0) =< (1), R).
t27(R) :- cmpr((1.0) >= (1), R).
t28(R) :- cmpr((1.0) =\= (1), R).
t29(R) :- cmpr((1.0) =:= (1), R).
t30(R) :- cmpr((0.5) < (1r2), R).
t31(R) :- cmpr((0.5) > (1r2), R).
t32(R) :- cmpr((0.5) =< (1r2), R).
t33(R) :- cmpr((0.5) >= (1r2), R).
t34(R) :- cmpr((0.5) =\= (1r2), R).
t35(R) :- cmpr((0.5) =:= (1r2), R).
t36(R) :- cmpr((1r3) < (0.3333333333333333), R).
t37(R) :- cmpr((1r3) > (0.3333333333333333), R).
t38(R) :- cmpr((1r3) =< (0.3333333333333333), R).
t39(R) :- cmpr((1r3) >= (0.3333333333333333), R).
t40(R) :- cmpr((1r3) =\= (0.3333333333333333), R).
t41(R) :- cmpr((1r3) =:= (0.3333333333333333), R).
t42(R) :- cmpr((9007199254740993) < (9007199254740992.0), R).
t43(R) :- cmpr((9007199254740993) > (9007199254740992.0), R).
t44(R) :- cmpr((9007199254740993) =< (9007199254740992.0), R).
t45(R) :- cmpr((9007199254740993) >= (9007199254740992.0), R).
t46(R) :- cmpr((9007199254740993) =\= (9007199254740992.0), R).
t47(R) :- cmpr((9007199254740993) =:= (9007199254740992.0), R).
t48(R) :- cmpr((9223372036854775807) < (9223372036854775808), R).
t49(R) :- cmpr((9223372036854775807) > (9223372036854775808), R).
t50(R) :- cmpr((9223372036854775807) =< (9223372036854775808), R).
t51(R) :- cmpr((9223372036854775807) >= (9223372036854775808), R).
t52(R) :- cmpr((9223372036854775807) =\= (9223372036854775808), R).
t53(R) :- cmpr((9223372036854775807) =:= (9223372036854775808), R).
t54(R) :- cmpr((100000000000000000000) < (100000000000000000001), R).
t55(R) :- cmpr((100000000000000000000) > (100000000000000000001), R).
t56(R) :- cmpr((100000000000000000000) =< (100000000000000000001), R).
t57(R) :- cmpr((100000000000000000000) >= (100000000000000000001), R).
t58(R) :- cmpr((100000000000000000000) =\= (100000000000000000001), R).
t59(R) :- cmpr((100000000000000000000) =:= (100000000000000000001), R).
t60(R) :- cmpr((-5) < (-5.0), R).
t61(R) :- cmpr((-5) > (-5.0), R).
t62(R) :- cmpr((-5) =< (-5.0), R).
t63(R) :- cmpr((-5) >= (-5.0), R).
t64(R) :- cmpr((-5) =\= (-5.0), R).
t65(R) :- cmpr((-5) =:= (-5.0), R).
t66(R) :- cmpr((2**100) < (1.0e30), R).
t67(R) :- cmpr((2**100) > (1.0e30), R).
t68(R) :- cmpr((2**100) =< (1.0e30), R).
t69(R) :- cmpr((2**100) >= (1.0e30), R).
t70(R) :- cmpr((2**100) =\= (1.0e30), R).
t71(R) :- cmpr((2**100) =:= (1.0e30), R).
t72(R) :- cmpr((1r3) < (1r2), R).
t73(R) :- cmpr((1r3) > (1r2), R).
t74(R) :- cmpr((1r3) =< (1r2), R).
t75(R) :- cmpr((1r3) >= (1r2), R).
t76(R) :- cmpr((1r3) =\= (1r2), R).
t77(R) :- cmpr((1r3) =:= (1r2), R).
t78(R) :- cmpr((1r2) < (1r2), R).
t79(R) :- cmpr((1r2) > (1r2), R).
t80(R) :- cmpr((1r2) =< (1r2), R).
t81(R) :- cmpr((1r2) >= (1r2), R).
t82(R) :- cmpr((1r2) =\= (1r2), R).
t83(R) :- cmpr((1r2) =:= (1r2), R).
t84(R) :- cmpr((nan) < (nan), R).
t85(R) :- cmpr((nan) > (nan), R).
t86(R) :- cmpr((nan) =< (nan), R).
t87(R) :- cmpr((nan) >= (nan), R).
t88(R) :- cmpr((nan) =\= (nan), R).
t89(R) :- cmpr((nan) =:= (nan), R).
t90(R) :- cmpr((nan) < (1), R).
t91(R) :- cmpr((nan) > (1), R).
t92(R) :- cmpr((nan) =< (1), R).
t93(R) :- cmpr((nan) >= (1), R).
t94(R) :- cmpr((nan) =\= (1), R).
t95(R) :- cmpr((nan) =:= (1), R).
t96(R) :- cmpr((inf) < (1), R).
t97(R) :- cmpr((inf) > (1), R).
t98(R) :- cmpr((inf) =< (1), R).
t99(R) :- cmpr((inf) >= (1), R).
t100(R) :- cmpr((inf) =\= (1), R).
t101(R) :- cmpr((inf) =:= (1), R).
t102(R) :- cmpr((2+3) < (5), R).
t103(R) :- cmpr((2+3) > (5), R).
t104(R) :- cmpr((2+3) =< (5), R).
t105(R) :- cmpr((2+3) >= (5), R).
t106(R) :- cmpr((2+3) =\= (5), R).
t107(R) :- cmpr((2+3) =:= (5), R).
t108(R) :- cmpr((7-1) < (2*3), R).
t109(R) :- cmpr((7-1) > (2*3), R).
t110(R) :- cmpr((7-1) =< (2*3), R).
t111(R) :- cmpr((7-1) >= (2*3), R).
t112(R) :- cmpr((7-1) =\= (2*3), R).
t113(R) :- cmpr((7-1) =:= (2*3), R).
t114(R) :- cmpr((max(1,2)) < (2), R).
t115(R) :- cmpr((max(1,2)) > (2), R).
t116(R) :- cmpr((max(1,2)) =< (2), R).
t117(R) :- cmpr((max(1,2)) >= (2), R).
t118(R) :- cmpr((max(1,2)) =\= (2), R).
t119(R) :- cmpr((max(1,2)) =:= (2), R).
% --- comparison errors
t120(R) :- cmpr(_ < 1, R).
t121(R) :- cmpr(a < 1, R).
t122(R) :- cmpr(1 < foo(2), R).
t123(R) :- cmpr(_ < foo(2), R).
t124(R) :- cmpr(foo < _, R).
t125(R) :- cmpr(_ > 1, R).
t126(R) :- cmpr(a > 1, R).
t127(R) :- cmpr(1 > foo(2), R).
t128(R) :- cmpr(_ > foo(2), R).
t129(R) :- cmpr(foo > _, R).
t130(R) :- cmpr(_ =< 1, R).
t131(R) :- cmpr(a =< 1, R).
t132(R) :- cmpr(1 =< foo(2), R).
t133(R) :- cmpr(_ =< foo(2), R).
t134(R) :- cmpr(foo =< _, R).
t135(R) :- cmpr(_ >= 1, R).
t136(R) :- cmpr(a >= 1, R).
t137(R) :- cmpr(1 >= foo(2), R).
t138(R) :- cmpr(_ >= foo(2), R).
t139(R) :- cmpr(foo >= _, R).
t140(R) :- cmpr(_ =\= 1, R).
t141(R) :- cmpr(a =\= 1, R).
t142(R) :- cmpr(1 =\= foo(2), R).
t143(R) :- cmpr(_ =\= foo(2), R).
t144(R) :- cmpr(foo =\= _, R).
t145(R) :- cmpr(_ =:= 1, R).
t146(R) :- cmpr(a =:= 1, R).
t147(R) :- cmpr(1 =:= foo(2), R).
t148(R) :- cmpr(_ =:= foo(2), R).
t149(R) :- cmpr(foo =:= _, R).
% --- unary float functions
t150(R) :- val(sin(0), R).
t151(R) :- valr(sin(1), R).
t152(R) :- valr(sin(0.5), R).
t153(R) :- valr(sin(1r2), R).
t154(R) :- valr(sin(-2), R).
t155(R) :- val(cos(0), R).
t156(R) :- valr(cos(1), R).
t157(R) :- valr(cos(0.5), R).
t158(R) :- valr(cos(1r2), R).
t159(R) :- valr(cos(-2), R).
t160(R) :- val(tan(0), R).
t161(R) :- valr(tan(1), R).
t162(R) :- valr(tan(0.5), R).
t163(R) :- valr(tan(1r2), R).
t164(R) :- valr(tan(-2), R).
t165(R) :- val(atan(0), R).
t166(R) :- valr(atan(1), R).
t167(R) :- valr(atan(0.5), R).
t168(R) :- valr(atan(1r2), R).
t169(R) :- valr(atan(-2), R).
t170(R) :- valr(atan(100000000000000000000), R).
t171(R) :- val(exp(0), R).
t172(R) :- valr(exp(1), R).
t173(R) :- valr(exp(0.5), R).
t174(R) :- valr(exp(1r2), R).
t175(R) :- valr(exp(-2), R).
t176(R) :- val(sinh(0), R).
t177(R) :- valr(sinh(1), R).
t178(R) :- valr(sinh(0.5), R).
t179(R) :- valr(sinh(1r2), R).
t180(R) :- valr(sinh(-2), R).
t181(R) :- val(cosh(0), R).
t182(R) :- valr(cosh(1), R).
t183(R) :- valr(cosh(0.5), R).
t184(R) :- valr(cosh(1r2), R).
t185(R) :- valr(cosh(-2), R).
t186(R) :- val(tanh(0), R).
t187(R) :- valr(tanh(1), R).
t188(R) :- valr(tanh(0.5), R).
t189(R) :- valr(tanh(1r2), R).
t190(R) :- valr(tanh(-2), R).
t191(R) :- valr(tanh(100000000000000000000), R).
t192(R) :- val(asinh(0), R).
t193(R) :- valr(asinh(1), R).
t194(R) :- valr(asinh(0.5), R).
t195(R) :- valr(asinh(1r2), R).
t196(R) :- valr(asinh(-2), R).
t197(R) :- valr(asinh(100000000000000000000), R).
t198(R) :- val(acosh(1), R).
t199(R) :- valr(acosh(2), R).
t200(R) :- valr(acosh(100), R).
t201(R) :- valr(acosh(1r2), R).
t202(R) :- valr(acosh(0.5), R).
t203(R) :- val(atanh(0), R).
t204(R) :- valr(atanh(0.5), R).
t205(R) :- valr(atanh(1r2), R).
t206(R) :- valr(atanh(-0.5), R).
t207(R) :- valr(atanh(1), R).
t208(R) :- valr(atanh(2), R).
t209(R) :- val(erf(0), R).
t210(R) :- valr(erf(1), R).
t211(R) :- valr(erf(0.5), R).
t212(R) :- valr(erf(1r2), R).
t213(R) :- valr(erf(-2), R).
t214(R) :- valr(erf(100000000000000000000), R).
t215(R) :- val(erfc(0), R).
t216(R) :- valr(erfc(1), R).
t217(R) :- valr(erfc(0.5), R).
t218(R) :- valr(erfc(1r2), R).
t219(R) :- valr(erfc(-2), R).
t220(R) :- valr(erfc(100000000000000000000), R).
t221(R) :- val(exp(1000), R).
t222(R) :- val(sinh(1000), R).
t223(R) :- val(cosh(-1000), R).
t224(R) :- val(sin(a), R).
t225(R) :- val(sin(_), R).
t226(R) :- val(sin(foo(1)), R).
t227(R) :- val(cos("a"), R).
t228(R) :- val(erf(a), R).
t229(R) :- val(acosh(0), R).
t230(R) :- val(atanh(-1), R).
t231(R) :- val(atan(a), R).
t232(R) :- val(exp(_), R).
% --- binary float function
t233(R) :- val(atan2(0,1), R).
t234(R) :- val(atan(0,1), R).
t235(R) :- valr(atan2(1,0), R).
t236(R) :- valr(atan(1,0), R).
t237(R) :- val(atan2(0,0), R).
t238(R) :- val(atan(0,0), R).
t239(R) :- val(atan2(0.0,-1), R).
t240(R) :- val(atan(0.0,-1), R).
t241(R) :- valr(atan2(1,1), R).
t242(R) :- valr(atan(1,1), R).
t243(R) :- valr(atan2(-1,-1), R).
t244(R) :- valr(atan(-1,-1), R).
t245(R) :- valr(atan2(1r2,3), R).
t246(R) :- valr(atan(1r2,3), R).
t247(R) :- valr(atan2(1000000000000000000000000000000,1), R).
t248(R) :- valr(atan(1000000000000000000000000000000,1), R).
t249(R) :- valr(atan2(2,0.5), R).
t250(R) :- valr(atan(2,0.5), R).
t251(R) :- val(atan2(-1,0), R).
t252(R) :- val(atan(-1,0), R).
t253(R) :- val(atan2(a,1), R).
t254(R) :- val(atan2(_,1), R).
t255(R) :- val(atan2(1,_), R).
t256(R) :- val(atan2(1,b), R).
t257(R) :- val(atan(1,2,3), R).
% --- binary integer functions
t258(R) :- val((5) \/ (3), R).
t259(R) :- val((5) /\ (3), R).
t260(R) :- val((5) xor (3), R).
t261(R) :- val((-1) \/ (5), R).
t262(R) :- val((-1) /\ (5), R).
t263(R) :- val((-1) xor (5), R).
t264(R) :- val((0) \/ (0), R).
t265(R) :- val((0) /\ (0), R).
t266(R) :- val((0) xor (0), R).
t267(R) :- val((2**64) \/ (1), R).
t268(R) :- val((2**64) /\ (1), R).
t269(R) :- val((2**64) xor (1), R).
t270(R) :- val((2**70+5) \/ (2**70), R).
t271(R) :- val((2**70+5) /\ (2**70), R).
t272(R) :- val((2**70+5) xor (2**70), R).
t273(R) :- val((-(2**65)) \/ (2**65-1), R).
t274(R) :- val((-(2**65)) /\ (2**65-1), R).
t275(R) :- val((-(2**65)) xor (2**65-1), R).
t276(R) :- val((9223372036854775807) \/ (1), R).
t277(R) :- val((9223372036854775807) /\ (1), R).
t278(R) :- val((9223372036854775807) xor (1), R).
t279(R) :- val((-9223372036854775808) \/ (9223372036854775807), R).
t280(R) :- val((-9223372036854775808) /\ (9223372036854775807), R).
t281(R) :- val((-9223372036854775808) xor (9223372036854775807), R).
t282(R) :- val((1.0) \/ (1), R).
t283(R) :- val((1.0) /\ (1), R).
t284(R) :- val((1.0) xor (1), R).
t285(R) :- val((1) \/ (1.5), R).
t286(R) :- val((1) /\ (1.5), R).
t287(R) :- val((1) xor (1.5), R).
t288(R) :- val((1r3) \/ (1), R).
t289(R) :- val((1r3) /\ (1), R).
t290(R) :- val((1r3) xor (1), R).
t291(R) :- val((a) \/ (1), R).
t292(R) :- val((a) /\ (1), R).
t293(R) :- val((a) xor (1), R).
t294(R) :- val((_) \/ (1), R).
t295(R) :- val((_) /\ (1), R).
t296(R) :- val((_) xor (1), R).
t297(R) :- val((1) \/ (_), R).
t298(R) :- val((1) /\ (_), R).
t299(R) :- val((1) xor (_), R).
t300(R) :- val((12345678901234567890123) \/ (98765432109876543210), R).
t301(R) :- val((12345678901234567890123) /\ (98765432109876543210), R).
t302(R) :- val((12345678901234567890123) xor (98765432109876543210), R).
% --- compiler: slots, compounds, decompile
t303(R) :- assertz((c0(X,Y,[X|T]) :- q(Y,f(T,X,g(Y))))), clause(c0(A,B,C), Bd), R = r(A,B,C,Bd).
t304(R) :- assertz((c1(_, X, _) :- q(X, _, _))), clause(c1(A,B,C), Bd), R = r(A,B,C,Bd).
t305(R) :- assertz(c2(f(g(h(i(X,Y),Z),[1,2|W]),"str",1.5,X,Y,Z,W))), c2(T), R = T.
t306(R) :- assertz((c3(X,Y,Z) :- ( a(X) -> b(Y) ; c(Z) ), \+ d(X,Z), findall(P,e(P,Y),_L))), clause(c3(A,B,C), Bd), R = r(A,B,C,Bd).
t307(R) :- assertz((c4(X) :- p1(X,Y), p2(Y,Z), p3(Z))), clause(c4(A), Bd), R = r(A,Bd).
t308(R) :- assertz(c5([A,B|C],[B,A|C])), c5(X,Y), R = r(X,Y).
t309(R) :- assertz(c5b([[X]|Y],X)), c5b(P,Q), R = r(P,Q).
t310(R) :- assertz((c6(A,B,C,D,E,F,G,H,I,J,K,L,A,B,C) :- c6x(L,K,J,I,H,G,F,E,D))), functor(G0,c6,15), clause(G0, Bd), R = r(G0,Bd).
t311(R) :- assertz((c17(f(X),g(X,Y)) :- h(Y,X))), clause(c17(A,B), Bd), R = r(A,B,Bd).
t312(R) :- length(Vs,40), Hd =.. [c7|Vs], reverse(Vs,Rv), Bd =.. [b|Rv], assertz((Hd :- Bd)), functor(G,c7,40), clause(G,B), R = r(G,B).
t313(R) :- length(Vs,70), Hd =.. [c8|Vs], reverse(Vs,Rv), Bd =.. [b|Rv], assertz((Hd :- Bd)), functor(G,c8,70), clause(G,B), R = r(G,B).
t314(R) :- length(Vs,33), Hd =.. [c8b|Vs], Bd =.. [b|Vs], assertz((Hd :- Bd)), functor(G,c8b,33), clause(G,B), R = r(G,B).
t315(R) :- T = f(X,Y,X), assertz(c9(T)), R = r(T,X,Y).
t316(R) :- T = g(X,Y,[X|Y]), assertz((c9b(T) :- k(X))), R = r(T,X,Y).
t317(R) :- catch(assertz((c10(X,Y) :- 1)), error(E,_), true), R = r(E,X,Y).
t318(R) :- catch(assertz((c12(X,Y) :- 1:foo(X,Y))), error(E,_), true), R = r(E,X,Y).
t319(R) :- catch(assertz((c12b(X,Y) :- call(X,Y), 1.5)), error(E,_), true), R = r(E,X,Y).
t320(R) :- assertz((c13(X,Y) :- m(X,Y))), assertz((c13(X,Y) :- m(X,Y))), findall(r(X,Y,B), clause(c13(X,Y),B), R).
t321(R) :- assertz((c15(A,B,C,D,E) :- q(E,D,C,B,A))), assertz((c16(A) :- r1(A,B), s1(B))), clause(c15(P1,P2,P3,P4,P5), B1), clause(c16(Q), B2), R = r(P1,P2,P3,P4,P5,B1,Q,B2).
t322(R) :- assertz((c18(X) :- X)), assertz((c18(X) :- \+ X)), findall(r(X,B), clause(c18(X),B), R).
t323(R) :- assertz((c19(X,Y) :- Y = f(X,Z), Z = [X|W], W == X)), clause(c19(A,B), Bd), R = r(A,B,Bd).
t324(R) :- assertz((c20(X,[Y|Z]) :- ( Y == X ; Z = [_|_] ; true ))), clause(c20(A,B), Bd), R = r(A,B,Bd).
