# ==================================================================================================
# Codex Plugins
# ==================================================================================================

{
  pkgs,
  lib,
}:

lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
  "browser@openai-bundled".enabled = true;
  "chrome@openai-bundled".enabled = true;
  "code-review@openai-bundled".enabled = false;
  "codex-app-tools@openai-bundled".enabled = true;
  "computer-history@openai-bundled".enabled = true;
  "computer-use@openai-bundled".enabled = true;
  "unified-computer-use@openai-bundled".enabled = true;
  "visualize@openai-bundled".enabled = true;

  "documents@openai-primary-runtime".enabled = true;
  "pdf@openai-primary-runtime".enabled = true;
  "presentations@openai-primary-runtime".enabled = true;
  "spreadsheets@openai-primary-runtime".enabled = true;
  "template-creator@openai-primary-runtime".enabled = true;
}
