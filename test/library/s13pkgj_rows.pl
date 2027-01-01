% ORIGINAL: S13PKGJ. Rows for upstream's fixes in the package files that need something newer.
% Each answers as 11.1.3 does; http_peer_local_peer_trusted also does on 11.1.0 (it must stay so).

:- discontiguous row/1.
:- dynamic row_dir/1.
:- prolog_load_context(directory, D), assertz(row_dir(D)).

refuse_address(_Host, _IP) :-
    fail.

row(ip_class_classes) :-
    use_module(library(socket)),
    socket:ip_class(ip(127,0,0,1), loopback),
    socket:ip_class(ip(172,32,0,1), global),
    socket:ip_class(ip(100,64,0,1), private),
    socket:ip_class(ip(0,0,0,0,0,0xffff,0xa9fe,0xa9fe), link_local),
    socket:ip_class(ip(0x2001,0xdb8,0,0,0,0,0,1), reserved).
row(tcp_connect_address_refused) :-
    use_module(library(socket)),
    catch(tcp_connect(ip(127,0,0,1):1, _Stream,
                      [bypass_proxy(true), address_filter(refuse_address)]),
          E, true),
    nonvar(E),
    E = error(permission_error(connect, address, _), _).
row(tcp_connect_filter_needs_a_host) :-
    use_module(library(socket)),
    catch(tcp_connect('/nonexistent/s13pkgj', _Stream,
                      [bypass_proxy(true), address_filter(refuse_address)]),
          E, true),
    nonvar(E),
    E = error(permission_error(connect, address, _), _).
row(http_peer_global_peer_not_trusted) :-
    use_module(library(http/http_wrapper)),
    httpd_wrapper:http_peer([peer(ip(8,8,8,8)), x_forwarded_for('1.2.3.4')], IP),
    IP == '8.8.8.8'.
row(http_peer_local_peer_trusted) :-
    use_module(library(http/http_wrapper)),
    httpd_wrapper:http_peer([peer(ip(127,0,0,1)), x_forwarded_for('5.6.7.8, 1.2.3.4')], IP),
    IP == '1.2.3.4'.
row(http_peer_ip6_peer) :-
    use_module(library(http/http_wrapper)),
    httpd_wrapper:http_peer([peer(ip(0x2a00,0x1450,0,0,0,0,0,1))], IP),
    IP == '2a00:1450::1'.
row(safe_goal_module_given) :-
    use_module(library(sandbox)),
    catch(safe_goal(sbx_own:(sbx_victim:assertz(secret(2))), [module(sbx_own)]), E, true),
    nonvar(E),
    E = error(permission_error(call, sandboxed, _), _),
    safe_goal(sbx_own:assertz(secret(2)), [module(sbx_own)]).
row(epilog_dropped_code_other_module) :-          % by its path: xpce's library folder is on the path only with xpce loaded
    row_dir(D),
    atomic_list_concat([D, '/../../packages/xpce/prolog/lib/epilog_safe.pl'], Path),
    use_module(Path),
    epilog_safe:code_issues(":- sbx_victim:assertz(secret(2)).\n", Issues),
    Issues == ["runs at load time: calls assertz/1"].
row(pengine_goal_sandboxed_in_its_module) :-
    src_has('pengines/pengines.pl', "safe_goal(Module:Goal, [module(Module)])").

src_has(Rel, Part) :-
    row_dir(D),
    atomic_list_concat([D, '/../../packages/', Rel], Path),
    setup_call_cleanup(open(Path, read, In, [encoding(utf8)]),
                       read_string(In, _, Text),
                       close(In)),
    once(sub_string(Text, _, _, _, Part)).

row(editline_alert_signo_passed) :-
    src_has('libedit/editline.pl', "findall(alert_signo(SigNo), el_default(alert_signo(SigNo)), Options),").
row(ssl_always_check_subject_declared) :-
    src_has('ssl/ssl.pl', "always_check_subject(boolean),").
