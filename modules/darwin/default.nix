# ==================================================================================================
# Darwin Modules
# ==================================================================================================

{
  self,
}:

let
  mkDarwinModule = name: module: {
    _class = "darwin";
    _file = "${self}/flake.nix#darwinModules.${name}";
    key = "${self}/flake.nix#darwinModules.${name}";
    imports = [ module ];
  };

  individualDarwinModules = {
    agy = mkDarwinModule "agy" (import ./agy.nix);
    computer-use = mkDarwinModule "computer-use" (import ./computer-use.nix);
    desktop-apps = mkDarwinModule "desktop-apps" (import ./desktop-apps.nix);
  };
in
individualDarwinModules
// {
  default = mkDarwinModule "default" {
    imports = builtins.attrValues individualDarwinModules;
  };
}
