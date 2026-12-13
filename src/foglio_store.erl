-module(foglio_store).
-behaviour(gen_server).

-export([start/0, init/1, handle_call/3, handle_cast/2, handle_info/2]).

start() ->
    gen_server:start({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    {ok, #{}}.

handle_call({put, Cell, Value}, _From, Cells) ->
    {reply, ok, maps:put(Cell, Value, Cells)};
handle_call({get, Cell}, _From, Cells) ->
    {reply, maps:find(Cell, Cells), Cells}.

handle_cast(_Message, Cells) ->
    {noreply, Cells}.

handle_info(_Message, Cells) ->
    {noreply, Cells}.
