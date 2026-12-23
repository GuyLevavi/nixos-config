# Shared by every host, the phone included: nothing here may assume a desktop,
# systemd or a checkout at /etc/nixos.
{ inputs, pkgs, ... }:
let
  agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  home.packages = [
    agents.opencode
    agents.pi # Pi Radius is built in: `pi auth login radius`
    # Started by hand on purpose: its agents run unsandboxed as you.
    (pkgs.callPackage ../pkgs/pi-roam { })
  ];
}
