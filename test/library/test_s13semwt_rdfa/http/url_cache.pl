% ORIGINAL: stands in for ClioPatria's library(http/url_cache) in test_s13semwt_rdfa (S13SEMWT): test_rdfa.pl fetches the
% W3C RDFa test suite over HTTP; here each URL names a local file, registered with user:semwt_url/2.
:- module(url_cache, [url_cache/3]).

url_cache(URL, File, 'text/plain') :-
    user:semwt_url(URL, File).
