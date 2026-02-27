#!/usr/bin/env swipl

:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_parameters)).
:- use_module(library(http/json_convert)).
:- use_module(library(http/http_cors)).
:- use_module(library(random)).
:- use_module(library(http/http_cors)).
:- set_setting(http:cors, [*]).

:- dynamic cell/3.

:- set_prolog_flag(encoding, utf8).

% Routes
:- http_handler(root(generate), handle_generate, []).
:- http_handler(root(solve), handle_solve, []).


% JSON conversion
:- json_object coord(r:integer, c:integer).

% Init serveur
server(Port) :- http_server(http_dispatch, [port(Port)]).

handle_generate(Request) :-
    cors_enable(Request, [methods([get])]),
    http_parameters(Request, [rows(R, [integer]), cols(C, [integer])]),
    gen_maze(R, C),
    maze_matrix(R, C, Matrix),
    reply_json(Matrix).

handle_solve(Request) :-
    cors_enable(Request, [methods([get])]),
    http_parameters(Request, [rows(R, [integer]), cols(C, [integer])]),
    solvable_path(R, C, Path),
    maplist(cell_to_json, Path, JsonPath),
    reply_json(JsonPath).

cell_to_json((R,C), coord{r:R, c:C}).

%%%%% Générateur %%%%%
init_maze(Rows, Cols) :-
    MaxR is Rows - 1,
    MaxC is Cols - 1,
    retractall(cell(_,_,_)),
    forall(between(0, MaxR, R),
           forall(between(0, MaxC, C),
                  assertz(cell(R, C, 0)))).

gen_maze(Rows, Cols) :-
    init_maze(Rows, Cols),
    carve_from(1, 1, Rows, Cols).

carve_from(R, C, Rows, Cols) :-
    retract(cell(R, C, _)),
    assertz(cell(R, C, 1)),
    neighbor_cells(R, C, Rows, Cols, Neighs),
    random_permutation(Neighs, Order),
    carve_paths(Order, R, C, Rows, Cols).

carve_paths([], _, _, _, _).
carve_paths([(R2,C2)|T], R, C, Rows, Cols) :-
    cell(R2, C2, 0),
    WallR is (R + R2) // 2,
    WallC is (C + C2) // 2,
    retract(cell(WallR, WallC, _)), assertz(cell(WallR, WallC, 1)),
    carve_from(R2, C2, Rows, Cols),
    carve_paths(T, R, C, Rows, Cols).
carve_paths([_|T], R, C, Rows, Cols) :- carve_paths(T, R, C, Rows, Cols).

neighbor_cells(R, C, Rows, Cols, Neighs) :-
    MaxR is Rows - 1,
    MaxC is Cols - 1,
    Deltas = [(-2,0),(2,0),(0,-2),(0,2)],
    findall((R2,C2),
        ( member((DR,DC), Deltas),
          R2 is R+DR, C2 is C+DC,
          between(1, MaxR, R2),
          between(1, MaxC, C2),
          cell(R2, C2, 0)
        ),
        Neighs).

%%%%% Résolution DFS %%%%%
dfs((R,C), (R,C), Visited, [(R,C)|Visited]).
dfs((R,C), Goal, Visited, Path) :-
    dfs_neighbors(R, C, Neighs),
    member((R2,C2), Neighs),
    \+ member((R2,C2), Visited),
    dfs((R2,C2), Goal, [(R,C)|Visited], Path).

dfs_neighbors(R, C, Passages) :-
    Deltas = [(-1,0),(1,0),(0,-1),(0,1)],
    findall((R2,C2),
        ( member((DR,DC), Deltas),
          R2 is R+DR, C2 is C+DC,
          cell(R2, C2, 1)
        ),
        Passages).

solvable_path(Rows, Cols, Path) :-
    EndR is Rows - 2,
    EndC is Cols - 2,
    dfs((1,1), (EndR,EndC), [], RevPath),
    reverse(RevPath, Path).

maze_matrix(Rows, Cols, Matrix) :-
    MaxR is Rows - 1,
    MaxC is Cols - 1,
    findall(Row,
        (between(0, MaxR, R),
         findall(Val,
            (between(0, MaxC, C),
             (cell(R,C,1) -> Val=1 ; Val=0)
            ),
            Row)),
        Matrix).

% Lancer le serveur automatiquement
:- initialization(server(8082)).
