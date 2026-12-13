-module(foglio_tests).
-include_lib("eunit/include/eunit.hrl").

validation_test() ->
    ?assertEqual({error, {invalid_cell, "a1"}}, foglio:set("a1", 1)),
    ?assertEqual({error, {invalid_cell, "A0"}}, foglio:get("A0")),
    ?assertEqual({error, {invalid_cell, "A1\n"}}, foglio:get("A1\n")),
    ?assertEqual({error, {invalid_cell, [256]}}, foglio:get([256])),
    ?assertEqual({error, {invalid_value, {add, "A1", "b2"}}},
                 foglio:set("A1", {add, "A1", "b2"})),
    ?assertEqual({error, {invalid_value, {divide, "A1", "B1"}}},
                 foglio:set("A1", {divide, "A1", "B1"})).

store_test() ->
    {ok, Pid} = foglio_store:start(),
    try
        ?assertEqual(error, gen_server:call(foglio_store, {get, "A1"})),
        ?assertEqual(ok, gen_server:call(foglio_store, {put, "A1", 42})),
        ?assertEqual({ok, 42}, gen_server:call(foglio_store, {get, "A1"}))
    after
        gen_server:stop(Pid)
    end.
