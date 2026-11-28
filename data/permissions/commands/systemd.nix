# ==================================================================================================
# Allowed Commands - systemd
# ==================================================================================================

{
  readOnly = [
    "hostnamectl status"
    "localectl status"

    "loginctl list-seats"
    "loginctl list-sessions"
    "loginctl list-users"
    "loginctl session-status"
    "loginctl show-seat"
    "loginctl show-session"
    "loginctl show-user"
    "loginctl user-status"

    "systemctl --user is-active"
    "systemctl --user is-enabled"
    "systemctl --user is-failed"
    "systemctl --user is-system-running"
    "systemctl --user list-automounts"
    "systemctl --user list-dependencies"
    "systemctl --user list-jobs"
    "systemctl --user list-machines"
    "systemctl --user list-paths"
    "systemctl --user list-sockets"
    "systemctl --user list-timers"
    "systemctl --user list-unit-files"
    "systemctl --user list-units"
    "systemctl --user show"
    "systemctl --user status"

    "systemctl is-active"
    "systemctl is-enabled"
    "systemctl is-failed"
    "systemctl is-system-running"
    "systemctl list-automounts"
    "systemctl list-dependencies"
    "systemctl list-jobs"
    "systemctl list-machines"
    "systemctl list-paths"
    "systemctl list-sockets"
    "systemctl list-timers"
    "systemctl list-unit-files"
    "systemctl list-units"
    "systemctl show"
    "systemctl status"

    "timedatectl show"
    "timedatectl status"
    "timedatectl timesync-status"
  ];

  mutating = [
    "networkctl"
    "resolvectl"
  ];
}
