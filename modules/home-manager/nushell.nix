args @ { pkgs, lib, ... }:
let
  on = { enable = true; };
  custom_completions = pkgs.fetchFromGitHub {
    rev = "3ffc5aa43194bb4d5295dec9fbf0a18b3a2dddfc";
    hash = "sha256-/6nbTNfpkNRUJcXnQKw9yrm3UAvgfUoyKbNRUkQAfPY=";
    owner = "nushell";
    repo = "nu_scripts";
  };
in
{
  home.packages = [ pkgs.nushell ];

  home.shell.enableNushellIntegration = true;

  programs.nushell = on // {

    configFile.text = ''

      # Doesn't work. Yet.
      # https://github.com/nushell/nushell/issues/16106
      # $env.CARAPACE_UNFILTERED = "1"
      $env.CARAPACE_LENIENT = 1

      $env.config.show_banner = false
      $env.config.completions.algorithm = "fuzzy"
      $env.config.table.mode = 'markdown'
      $env.PROMPT_COMMAND_RIGHT = {$"(ansi light_green_italic)($env.USER)@(sys host | get hostname) (date now | format date '%H:%M:%S')"}
      $env.PROMPT_INDICATOR = 'δ '
      $env.config.history = {
        file_format: sqlite
        max_size: 1_000_000
        sync_on_enter: true
        isolation: true
      }

      # multiple par-each on the same pipeline no wok on this nu, if thread count is the same,
      # cause it tries re-using the same threadpool and deadlocks. kkkkk
      # so — different thread counts per each par-each.
      def "manpages" [] {
        ^man -w
          | str trim
          | split row (char esep)
          | par-each -t 21 { glob $'($in)/man?' }
          | flatten
          | par-each -t 20 { ls $in | get name }
          | flatten
          | path basename
          | str replace ".gz" ""
      }

      export extern "man" [ ...targets: string@"manpages" ]

      ${ with builtins;
        [ ]#[ "man" "pass" "ssh" "make" "nix" "gh" "curl" "cargo" "claude" "rg" "adb" "man" "yarn" ]
        |> map (prog: "source ${custom_completions}/custom-completions/${prog}/${prog}-completions.nu")
        |> concatStringsSep "\n"
      }

      def mcd --env ( p: path = ./. ) {
        mkdir -v $p; cd $p;
      }

      def _what_complete [] { which | where type == external | get command }
      def what (cmd: string@_what_complete) {
        which $cmd | get path | path expand
      }

      def l ( p: path = ./. ) {
        ls -l $p | select type name mode user group size modified | sort-by type
      }

      def la ( p: path = ./. ) {
        ls -la $p | select type name mode user group size modified | sort-by type
      }
    '';

    shellAliases = {
      nix-shell = "nix-shell --command nu";
      nix-search = "nix search --offline nixpkgs";
      ag = "rg"; # on the home row!
    };

  };
}
