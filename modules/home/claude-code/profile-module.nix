# ==================================================================================================
# Claude Code Profile Override Submodule
# ==================================================================================================

{
  lib,
}:

lib.types.submodule {
  options = {
    extraEnv = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Additional environment variables merged into this profile";
    };

    nativeWebSearch = lib.mkOption {
      type = lib.types.nullOr lib.types.bool;
      default = null;
      description = "Override whether native WebSearch is exposed for this profile";
    };
  };
}
