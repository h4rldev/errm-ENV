-module(errm_env_demo).
-export([main/1]).

main(_) ->
    try
        io:format("Hello, let's begin~n"),
        load_demo(),
        get_demo()
    after
        cleanup()
    end.

load_demo() ->
    io:format("errm_env:load/0 loads the current working directory, and checks if any acceptable .env files exist~n~n"),
    io:format("If none are found, it returns an error~n"),

    io:format("Let's create a .env file in the current working directory with the contents:~n~n"),
    io:format(".env~n"),
    io:format("---~n"),
    io:format("FOO=bar~n"),
    file:write_file(".env", "FOO=bar\n"),

    io:format("Now, let's load the .env file~n"),
    case errm_env:load() of
        ok -> io:format("errm_env:load/0: Successfully loaded the .env file~n");
        {error, Reason1} -> io:format("errm_env_load/0: Failed to load the .env file: ~p~n", [Reason1])
    end,

    io:format("~nNow lets check with os:get_env/1~n"),
    Value = case os:getenv("FOO") of
        false -> io:format("os:get_env/1: FOO is not set~n"), undefined;
        Val -> io:format("os:get_env/1: FOO is set to ~p~n", [Val]), Val
    end,

    io:format("~nAnd as you see, it's set to ~p as intended~n~n", [Value]),

    io:format("There's also errm_env:load/1, and errm_env:load/2~n"),
    io:format("errm_env:load/1 loads a specific directory, and checks if any acceptable .env files exist~n"),
    io:format("errm_env:load/2 loads a specific directory with options to override or not, and checks if any acceptable .env files exist~n~n"),

    io:format("Let's create a .env file in the current working directory with the contents:~n~n"),
    io:format(".env2~n"),
    io:format("---~n"),
    io:format("BAR=hi~n~n"),
    file:write_file(".env2", "BAR=hi\n"),

    io:format("Now, let's load the .env and .env2 file, with errm_env:load/1~n"),
    case errm_env:load(".") of
        ok -> io:format("errm_env:load/1: Successfully loaded the .env files~n");
        {error, Reason2} -> io:format("errm_env:load/1: Failed to load the .env file: ~p~n", [Reason2])
    end,

    io:format("~nNow lets check with os:get_env/1~n"),
    Value1 = case os:getenv("BAR") of
        false -> io:format("os:get_env/1: BAR is not set~n"), undefined;
        Val1 -> io:format("os:get_env/1: BAR is set to ~p~n", [Val1]), Val1
    end,

    io:format("~nNow as you see, it's set to ~p as intended~n~n", [Value1]),
    io:format("Just a heads up! every errm_env:load function skips .env.sample and .env.example files~n~n"),

    io:format("Now, lets try errm_env:load/2~n"),
    io:format("errm_env:load/2 loads a specific directory with options to override or not, and checks if any acceptable .env files exist, the override option lets you override an env variable already set in the current process~n~n"),
    io:format("So lets write a third .env file in the current working directory with the contents:~n~n"),
    io:format(".env3~n"),
    io:format("---~n"),
    io:format("BAR=bye~n~n"),
    file:write_file(".env3", "BAR=bye\n"),

    io:format("Now, let's load the .env, .env2 and .env3 file, with errm_env:load/2, but with override false (default)~n"),
    case errm_env:load(".", #{override => false}) of
        ok -> io:format("errm_env:load/2: Successfully loaded the .env files~n");
        {error, Reason3} -> io:format("errm_env:load/2: Failed to load the .env files: ~p~n", [Reason3])
    end,

    io:format("~nNow lets check with os:get_env/1~n"),
    Value2 = case os:getenv("BAR") of
        false -> io:format("os:get_env/1: BAR is not set~n"), undefined;
        Val2 -> io:format("os:get_env/1: BAR is set to ~p~n", [Val2]), Val2
    end,
    io:format("~nNow as you see, it's set to ~p, intended is: ~p~n~n", [Value2, "hi"]),
    io:format("Another heads up! If there's already files, with multiple of the same key, ~nit will take the first one after sorting alphabetically~n~n"),

    io:format("Now, lets try errm_env:load/2 with override true~n"),
    case errm_env:load(".", #{override => true}) of
        ok -> io:format("errm_env:load/2: Successfully loaded the .env files~n");
        {error, Reason4} -> io:format("errm_env:load/2: Failed to load the .env files: ~p~n", [Reason4])
    end,

    io:format("~nNow lets check with os:get_env/1~n"),
    Value3 = case os:getenv("BAR") of
        false -> io:format("os:get_env/1: BAR is not set~n"), undefined;
        Val3 -> io:format("os:get_env/1: BAR is set to ~p~n", [Val3]), Val3
    end,

    io:format("~nNow as you see, it's set to ~p, intended is: ~p~n~n", [Value3, "bye"]).

%% -------------------------------------------------------------------
%% errm_env:get demo – fluid step‑by‑step like the load_demo
%% -------------------------------------------------------------------
get_demo() ->
    io:format("=== errm_env:get functions ===~n~n"),
    io:format("errm_env:get/1 looks for a key in the default .env files in the current directory~n"),
    io:format("errm_env:get/2 looks for a key in a specific file~n"),
    io:format("errm_env:get_files/2 looks for a key in a list of files, in order~n~n"),

    %% Create .env for get/1
    io:format("First, let's make sure we have a .env file with some values:~n~n"),
    io:format(".env~n"),
    io:format("---~n"),
    io:format("FOO=bar~n"),
    io:format("BAZ=qux~n~n"),
    file:write_file(".env", "FOO=bar\nBAZ=qux\n"),
    ok = errm_env:load(),

    io:format("Now let's try errm_env:get/1 on some keys:~n"),
    io:format("errm_env:get(\"FOO\") -> ~p~n", [errm_env:get("FOO")]),
    io:format("errm_env:get(\"BAZ\") -> ~p~n", [errm_env:get("BAZ")]),
    io:format("errm_env:get(\"NONEXISTENT\") -> ~p~n", [errm_env:get("NONEXISTENT")]),

    io:format("~nNow let's create a separate file named 'specific.env' with a key:~n~n"),
    io:format("specific.env~n"),
    io:format("---~n"),
    io:format("SECRET=xyz~n~n"),
    file:write_file("specific.env", "SECRET=xyz\n"),

    io:format("Using errm_env:get/2 to read from that file:~n"),
    io:format("errm_env:get(\"SECRET\", \"specific.env\") -> ~p~n", [errm_env:get("SECRET", "specific.env")]),
    io:format("errm_env:get(\"FOO\", \"specific.env\") -> ~p~n", [errm_env:get("FOO", "specific.env")]),

    io:format("~nFinally, let's demonstrate errm_env:get_files/2 with two files:~n~n"),
    io:format("first.env~n"),
    io:format("---~n"),
    io:format("KEY=first~n~n"),
    file:write_file("first.env", "KEY=first\n"),
    io:format("second.env~n"),
    io:format("---~n"),
    io:format("KEY=second~n~n"),
    file:write_file("second.env", "KEY=second\n"),

    io:format("Searching for 'KEY' in [first.env, second.env]:~n"),
    io:format("errm_env:get_files(\"KEY\", [\"first.env\", \"second.env\"]) -> ~p~n",
              [errm_env:get_files("KEY", ["first.env", "second.env"])]),

    io:format("Searching in [second.env, first.env]:~n"),
    io:format("errm_env:get_files(\"KEY\", [\"second.env\", \"first.env\"]) -> ~p~n",
              [errm_env:get_files("KEY", ["second.env", "first.env"])]),

    io:format("~nAs you can see, the order of the list determines which value is returned.~n"),
    io:format("If a key is not found in any file, {error, not_found} is returned.~n~n"),
    ok.

%% -------------------------------------------------------------------
%% Cleanup – remove all temporary files created during the demo
%% -------------------------------------------------------------------
cleanup() ->
    Files = [".env", ".env2", ".env3", "specific.env", "first.env", "second.env"],
    [file:delete(F) || F <- Files, filelib:is_regular(F)],
    ok.
