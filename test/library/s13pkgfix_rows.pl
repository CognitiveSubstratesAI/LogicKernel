% ORIGINAL: S13PKGFIXP. One row or more for each upstream fix taken into the package files after 11.1.0.
% Behaviour rows answer as 11.1.3 does and have no answer on 11.1.0. The rows that read a file
% (src_has/2, src_before/3) are for libraries that need something this repository cannot load or
% observe in one process.

:- dynamic row_dir/1.
:- prolog_load_context(directory, D), assertz(row_dir(D)).

src(Rel, Text) :-
    row_dir(D),
    atomic_list_concat([D, '/../../packages/', Rel], Path),
    setup_call_cleanup(open(Path, read, In, [encoding(utf8)]),
                       read_string(In, _, Text),
                       close(In)).

src_has(Rel, Part) :-
    src(Rel, Text),
    once(sub_string(Text, _, _, _, Part)).

src_before(Rel, First, Second) :-
    src(Rel, Text),
    once(sub_string(Text, B1, _, _, First)),
    once(sub_string(Text, B2, _, _, Second)),
    B1 < B2.

row(chr_colour_head) :-
    use_module(library(chr)),
    chr:chr_head(_, C),
    C == head.
row(chr_colour_term) :-
    use_module(library(chr)),
    \+ chr:term_colours(_, _).
row(chr_optimise_flag) :-
    use_module(library(chr)),
    current_prolog_flag(optimise, Old),
    setup_call_cleanup(set_prolog_flag(optimise, true),
                       chr:add_debug_decl([], C),
                       set_prolog_flag(optimise, Old)),
    C == [(:- chr_option(debug, off))].
row(copy_file_private_first) :-
    src_has('clib/filesex.pl', "chmod_(Dest, 0o600),").
row(udp_unwind_is_silent) :-
    use_module(library(udp_broadcast)),
    udp_broadcast:done_status_message_level(exception(unwind(halt(1))), Level),
    Level == silent.
row(cql_meta_declared_first) :-
    src_before('cql/cql_database.pl', "resolve_deadlock(0).", "cql_transaction(Schema, AccessToken, Goal):-").
% A server whose socket takes 0.4 s to close: the first wait (0.1 s) is over before the answer comes, and nothing of it stays in the queue.
row(httpd_stop_names_the_thread) :-
    use_module(library(http/thread_httpd)),
    use_module(library(prolog_wrap)),
    http_server([_]>>true, [port(localhost:Port), workers(1), silent(true)]),
    wrap_predicate(thread_httpd:close_server_socket(_), slow_stop, Closed, (sleep(0.4), Closed)),
    call_cleanup(http_stop_server(Port, []),
                 unwrap_predicate(thread_httpd:close_server_socket/1, slow_stop)),
    \+ thread_peek_message(http_stopped(_)).
row(http_open_unix_socket_conditional) :-
    src_has('http/http_open.pl', ":- if(current_predicate(unix_domain_socket/1)).\nhttp:http_connection_over_proxy(unix_socket(Path)").
row(doc_man_core_matches) :-
    src_has('pldoc/doc_man.pl', "core_matches(Obj, Matches0, Matches),").
row(doc_man_variable_in_object) :-
    use_module(library(pldoc/doc_man)),
    pldoc_man:man_param_object(object('f(X)'), Obj),
    Obj = f(V),
    V == 'X'.
row(doc_http_resource_404) :-
    src_has('pldoc/doc_http.pl', ";   http_404([], Request)\n    ).\n\nfile('pldoc.css'").
row(doc_htmlsrc_comment_fallback) :-
    src_has('pldoc/doc_htmlsrc.pl', "format_structured_comment(Comment, Prefix, In, Out) :-").
row(doc_html_qualified_export) :-
    src_has('pldoc/doc_html.pl', "PI = M:Name/Arity").
row(doc_search_only_not) :-
    use_module(library(pldoc/doc_search)),
    clause(http:bad_request_error(bad_search(_), _), true).
row(doc_html_unknown_object_name) :-
    use_module(library(pldoc/doc_html)),
    once(phrase(pldoc_html:object_name(title, some_removed_section, []), Tokens)),
    Tokens \== [].
row(doc_search_skips_unsummarised) :-
    src_has('pldoc/doc_search.pl', "convlist(obj_cat_sec, Objects, Pairs)").
row(doc_listing_links_inherit) :-
    src_has('pldoc/pllisting.css', "pre.listing a\t\t\t{ color: inherit; text-decoration: none; }").
row(doc_http_object_404) :-
    src_has('pldoc/doc_http.pl', "page_content(object_page(Obj, [header(Header)|EditOptions]), Obj,").
row(doc_wiki_bar_cell_is_quick) :-
    use_module(library(pldoc/doc_wiki)),
    length(Parts, 14),
    maplist(=(' =|*|= and *bold* '), Parts),
    atomic_list_concat(Parts, Cells),
    atomic_list_concat(['%  | a | ', Cells, ' |'], Comment),
    string_codes(Comment, Codes0),
    call_with_inference_limit(
        ( pldoc_wiki:indented_lines(Codes0, ["%"], Lines),
          pldoc_wiki:wiki_lines_to_dom(Lines, [], _) ),
        2000000, Result),
    Result \== inference_limit_exceeded.
row(protobufs_repeat_by_wire_type) :-
    use_module(library(protobufs)),
    protobufs:wire_repeat(repeat_packed, 'TYPE_INT32', varint(1, 2), R),
    R == repeat.
% After 11.1.3 (545dae3 is later): the expected answer is the one of upstream's file at that commit.
row(protobufs_unknown_field_skipped) :-
    use_module(library(protobufs)),
    predicate_property(protobufs:unknown_field(_, _), defined).
row(rdf_empty_prefix) :-
    use_module(library(semweb/rdf_prefixes)),
    rdf_prefixes:register_file_prefixes(''-'http://example.org/s13pkgfix#'),
    \+ rdf_current_prefix('', 'http://example.org/s13pkgfix#').
row(xml_write_unicode_name) :-
    use_module(library(sgml)),
    use_module(library(sgml_write)),
    atom_codes(Name, [0'd, 0xe9, 0'j, 0xe0]),
    catch(with_output_to(string(S), xml_write(current_output, element(Name, [], []), [header(false)])),
          error(_, _), fail),
    sub_string(S, _, _, _, Name).
row(pce_thread_not_saved) :-
    src_has('xpce/prolog/boot/pce_principal.pl', ":- volatile\n    pce:pce_thread/1.").
