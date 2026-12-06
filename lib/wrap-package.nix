# ==================================================================================================
# Package Wrapper
# ==================================================================================================

{
  lib,
}:

{
  pkgs,
  pkg,
  name ? pkg.name,
  bin ? pkg.meta.mainProgram or pkg.pname or pkg.name,
  wrapArgs ? [ ],
  envVars ? { },
  envFiles ? { },
}:

let
  esc = lib.escapeShellArg;

  # Static values follow raw arguments, which may load a dynamic environment.
  envVarArgs = lib.concatLists (
    lib.mapAttrsToList (varName: value: [
      "--set"
      varName
      value
    ]) envVars
  );

  # File contents are read at launch so secrets stay out of the store.
  envFileArgs = lib.concatLists (
    lib.mapAttrsToList (varName: file: [
      "--run"
      ''export ${esc varName}="$(${lib.getExe' pkgs.coreutils "cat"} ${esc file})"''
    ]) envFiles
  );

  allArgs = wrapArgs ++ envVarArgs ++ envFileArgs;
in
pkgs.buildEnv {
  inherit name;
  paths = [ pkg ];
  # Listing "/bin" makes $out/bin a real directory for postBuild while other entries stay shallow.
  pathsToLink = [
    "/"
    "/bin"
  ];
  nativeBuildInputs = [
    pkgs.makeWrapper
  ];
  postBuild = ''
    # Wrap the source binary directly because renaming a shell launcher (as wrapProgram does) can
    # change the argv[0] it forwards.
    rm "$out/bin/"${esc bin}
    makeWrapper ${esc (lib.getExe' pkg bin)} "$out/bin/"${esc bin}${
      lib.optionalString (allArgs != [ ]) " \\\n  ${lib.escapeShellArgs allArgs}"
    }
  '';

  meta = builtins.removeAttrs (pkg.meta or { }) [ "outputsToInstall" ] // {
    mainProgram = bin;
  };
  passthru = pkg.passthru or { };
}
