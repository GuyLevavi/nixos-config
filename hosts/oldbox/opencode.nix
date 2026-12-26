{ pkgs, username, ... }:
{
  # opencode never starts its own server after a reboot, and the paired phone
  # app needs it running.
  home-manager.users.${username}.systemd.user.services.opencode = {
    Unit = {
      Description = "opencode background server";
      X-SwitchMethod = "keep-old"; # a rebuild must not kill running agents
    };
    Service = {
      Type = "oneshot"; # it detaches, and does nothing if one is running
      RemainAfterExit = true;
      # A login shell, or its agents get no user packages on PATH.
      ExecStart = "${pkgs.bash}/bin/bash -lc 'opencode service start'";
    };
    Install.WantedBy = [ "default.target" ];
  };
}
