{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  workProfile = {
    sops = {
      age.keyFile = "${config.xdg.configHome}/sops/age/keys.txt";
      defaultSopsFile = ../../secrets/work.yaml;
      defaultSopsFormat = "yaml";
      secrets."vcs/user/name" = { };
      secrets."vcs/user/email" = { };

      templates = {
        git-config.content = # gitconfig
          ''
            [user]
            name = ${config.sops.placeholder."vcs/user/name"}
            email = ${config.sops.placeholder."vcs/user/email"}
          '';

        jujutsu-config = {
          content = # toml
            ''
              [user]
              name = "${config.sops.placeholder."vcs/user/name"}"
              email = "${config.sops.placeholder."vcs/user/email"}"

              [revsets]
              # Only sign commits with my work email
              git-sign-on-push = '~signed() & mine() & author_email(exact-i:"${
                config.sops.placeholder."vcs/user/email"
              }")'
            '';
          path = "${config.xdg.configHome}/jj/conf.d/user.toml";
        };
      };
    };

    programs.git = {
      includes = [ { path = config.sops.templates.git-config.path; } ];
    };

    services.ssh-agent.enable = true;

    services.gpg-agent = {
      enable = true;
      enableSshSupport = false;
      pinentry.package = pkgs.pinentry-curses;
    };

    home.packages = [
      pkgs.azure-cli
      pkgs.flyway
      pkgs.grpcurl
      pkgs.terraform
      pkgs.claude-code

      # LSP
      (pkgs.roslyn-ls.overrideAttrs (
        old:
        let
          dotnetCombined = pkgs.callPackage ./dotnet-combined.nix { };
        in
        {
          postFixup = (old.postFixup or "") + ''
            for bin in $out/bin/*; do
                wrapProgram "$bin" \
                    --set DOTNET_ROOT "${dotnetCombined}/share/dotnet" \
                    --prefix PATH : "${dotnetCombined}/bin"
            done
          '';
        }
      ))
      pkgs.typescript-language-server
      pkgs.angular-language-server
      pkgs.buf
      pkgs.vscode-html-languageserver
      pkgs.lua-language-server
      pkgs.dockerfile-language-server
      pkgs.yaml-language-server
      pkgs.phpactor
      pkgs.terraform-ls
      pkgs.jdt-language-server
      pkgs.ols
      pkgs.lemminx

      # Formatters/linters
      pkgs.tflint
    ];

    # Used by lemminx in neovim
    xdg.configFile =
      let
        msbuildRev = "refs/tags/v18.12.2";
        fetchPatchedXsd =
          {
            name,
            url,
            hash,
            substitutions ? { },
          }:
          pkgs.substitute {
            src = pkgs.fetchurl {
              inherit url hash;
            };
            substitutions = lib.flatten (
              lib.mapAttrsToList (from: to: [
                "--replace-quiet"
                from
                to
              ]) substitutions
            );
          };
        coreXsd = fetchPatchedXsd {
          name = "Microsoft.Build.Core.xsd";
          url = "https://raw.githubusercontent.com/dotnet/msbuild/${msbuildRev}/src/MSBuild/MSBuild/Microsoft.Build.Core.xsd";
          hash = "sha256-7VrOndFpz8OoTXk8qa1wp4SIl3QZmAb8nmx4H8oEw4I=";
        };
        commonTypesXsd = fetchPatchedXsd {
          name = "Microsoft.Build.CommonTypes.xsd";
          url = "https://raw.githubusercontent.com/dotnet/msbuild/${msbuildRev}/src/MSBuild/MSBuild/Microsoft.Build.CommonTypes.xsd";
          hash = "sha256-M/6/ObfZ/9BWxy4DGShDUtM99TQlpC8CoJswLW6Wncs=";
        };
        buildXsd = fetchPatchedXsd {
          name = "Microsoft.Build.xsd";
          url = "https://raw.githubusercontent.com/dotnet/msbuild/${msbuildRev}/src/MSBuild/Microsoft.Build.xsd";
          hash = "sha256-DnOKeoqBjaGplVKdAQNS6QYM5leGTX/bZvEaq0Pza10=";
          substitutions = {
            "MSBuild\\Microsoft.Build.CommonTypes.xsd" = "MSBuild/Microsoft.Build.CommonTypes.xsd";
          };
        };
      in
      {
        "xsd/Microsoft.Build.xsd".source = buildXsd;
        "xsd/MSBuild/Microsoft.Build.Core.xsd".source = coreXsd;
        "xsd/MSBuild/Microsoft.Build.CommonTypes.xsd".source = commonTypesXsd;
      };
  };
  personalProfile =
    let
      user.name = "Guilherme Neubaner";
      user.email = "guilherme.neubaner@gmail.com";
    in
    {
      programs.git = {
        settings = { inherit user; };
      };
      programs.jujutsu = {
        settings = { inherit user; };
      };
    };
in
{
  imports = [ inputs.sops-nix.homeManagerModules.sops ];
  options = {
    profile = lib.mkOption {
      type = lib.types.enum [
        "work"
        "personal"
      ];
      description = "The homemanager profile";
    };
  };
  config = lib.mkMerge [
    (lib.mkIf (config.profile == "work") workProfile)
    (lib.mkIf (config.profile == "personal") personalProfile)
  ];
}
