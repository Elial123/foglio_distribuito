-module(foglio_store).
-behaviour(gen_server).

-export([start/0, start_link/0, init/1, handle_call/3, handle_cast/2, handle_info/2]).

%% Interfaccia pubblica del modulo foglio_store
%% start/0: avvia il gen_server locale
%% init/1: inizializza lo stato del gen_server
%% handle_call/3: gestisce le chiamate sincrone
%% handle_cast/2: gestisce i messaggi asincroni
%% handle_info/2: gestisce i messaggi non standard
%% Nota: non serve chiamare direttamente handle_call/3: 
%%       è gen_server a invocarla quando arriva una gen_server:call.

start() ->
    gen_server:start({local, ?MODULE}, ?MODULE, [], []).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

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
