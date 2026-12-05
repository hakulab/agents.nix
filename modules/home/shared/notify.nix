# ==================================================================================================
# Cross-Platform Notification Module (agents.resolved.notify)
# ==================================================================================================
# - macOS: osascript
# - Linux: notify-send
# - WSL: toasty
# ==================================================================================================

{
  devkitLib,
  scriptsDir,
}:

{
  pkgs,
  lib,
  ...
}:

let
  dk = devkitLib.mkLib pkgs;

  # ------------------------------------------------------------------------------------------------
  # Notification packages
  # ------------------------------------------------------------------------------------------------
  toasty =
    if pkgs.stdenv.hostPlatform.system == "x86_64-linux" then
      pkgs.runCommand "toasty" { } ''
        install -Dm0755 ${
          pkgs.fetchurl {
            url = "https://github.com/shanselman/toasty/releases/download/v0.8.1/toasty-x64.exe";
            hash = "sha256-HGx6JBXNkqEUjPngj9LoX6SOq1dSzj1+D9wfjqH6LaI=";
          }
        } "$out/bin/toasty.exe"
      ''
    else
      null;

  notifyWrapperArgs =
    lib.optionals (toasty != null) [
      "--set-default"
      "TOASTY_BIN"
      (lib.getExe' toasty "toasty.exe")
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      "--set-default"
      "NOTIFY_SEND_BIN"
      (lib.getExe pkgs.libnotify)
    ];

  notifyPackage = dk.writeNuApplication {
    name = "agents-notify";
    text = builtins.readFile (scriptsDir + "/shared/notify/notify.nu");
    makeWrapperArgs = notifyWrapperArgs;
  };

  notifyScript = lib.getExe notifyPackage;

  projectNotifyPackage = dk.writeNuApplication {
    name = "project-notify";
    text = builtins.readFile (scriptsDir + "/shared/notify/project-notify.nu");
    runtimeInputs = [ pkgs.coreutils ];
    flags.notify = notifyScript;
  };

  mkProjectNotifyScript = lib.getExe projectNotifyPackage;
in
{
  # ------------------------------------------------------------------------------------------------
  # Options
  # ------------------------------------------------------------------------------------------------
  options.agents.resolved.notify = lib.mkOption {
    type = lib.types.attrsOf lib.types.anything;
    readOnly = true;
    description = "Resolved notification helper script paths";
  };

  # ------------------------------------------------------------------------------------------------
  # Config
  # ------------------------------------------------------------------------------------------------
  config.agents.resolved.notify = {
    inherit
      notifyScript
      mkProjectNotifyScript
      ;
  };
}
