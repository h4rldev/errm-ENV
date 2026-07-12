{
  description = "Errm.. ENV!, a .env file parser in Erlang/OTP 28";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
  };

  outputs = {
    self,
    nixpkgs,
  }: let
    system = "x86_64-linux";
    pkgs = import nixpkgs {inherit system;};
    beamPackages = pkgs.beamPackages;

    errm-prod = beamPackages.buildRebar3 {
      name = "errm-ENV";
      version = "0.1.0-prod";

      src = ./.;

      env = {
        REBAR_PROFILE = "prod";
      };
    };

    errm-debug = beamPackages.buildRebar3 {
      name = "errm-ENV";
      version = "0.1.0-debug";

      src = ./.;

      env = {
        REBAR_PROFILE = "debug";
      };
    };
  in {
    packages.${system} = {
      errm-env-prod = errm-prod;
      default = errm-prod;
      errm-env-debug = errm-debug;
    };

    devShells.${system}.default = pkgs.mkShell {
      name = "errm-JWT";

      buildInputs = with pkgs; [
        beamPackages.erlang
        beamPackages.rebar3
      ];

      packages = with pkgs; [
        erlang-language-platform
      ];
    };
  };
}
