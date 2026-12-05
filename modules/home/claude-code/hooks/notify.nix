# ==================================================================================================
# Claude Code Notification Hooks
# ==================================================================================================

{
  projectNotify,
}:

{
  PermissionRequest = [
    {
      matcher = "AskUserQuestion";
      hooks = [
        {
          type = "command";
          command = "${projectNotify} --app claude --stdin 'Claude Code' 'Question asked'";
        }
      ];
    }
  ];

  Stop = [
    {
      hooks = [
        {
          type = "command";
          command = "${projectNotify} --app claude --claude-stop 'Claude Code' 'Response complete'";
          timeout = 15;
        }
      ];
    }
  ];
}
