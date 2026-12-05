# ==================================================================================================
# Antigravity CLI Notification Hooks
# ==================================================================================================

{
  projectNotify,
}:

{
  Stop = [
    {
      type = "command";
      command = "${projectNotify} --app agy --stdin 'Antigravity' 'Response complete' >/dev/null && printf '{}'";
    }
  ];
}
