{ serviceName, peerName }:
{ pkgs, ... }:

let
  network = "net_3MMubxL8w2RZRuaxFmQK7ls1UY4";
  source = pkgs.requireFile {
    name = "ngrok-wgpeer-quiet-logs";
    hash = "sha256-DMyJ8Q6suDr4GF7PICHxMrrHabT71FbCQmGgKHErVUM=";
    message = ''
      Copy sibyl:/usr/local/libexec/ngrok-network-peer/ngrok to
      /path/to/ngrok-wgpeer-quiet-logs, then run
      nix-store --add-fixed sha256 /path/to/ngrok-wgpeer-quiet-logs
    '';
  };
  # A static build of the ngrok agent from ngrok-agent c4b283e9
  # (euan/wgpeer-quiet-logs).
  ngrok = pkgs.runCommandLocal "ngrok-agent-sibyl-c4b283e9" { } ''
    install -Dm755 ${source} "$out/bin/ngrok"
  '';
  agentConfig = pkgs.writeText "${serviceName}-agent.yml" ''
    version: 4

    agent:
      log:
        level: info
        output: stderr
      connect:
        # This daemon only holds the ngrok Network membership.
        enable_private_endpoint_tun: false
      updates:
        check: false
  '';
  # The directory keeps its wg-peer name because the PAT is already there.
  stateDir = "/var/lib/wg-peer-personal";
  credential = "${stateDir}/pat";
  socket = "/run/${serviceName}/agent.sock";
  # The CLI for this daemon, e.g. `sudo ${serviceName} network peers`.
  cli = pkgs.writeShellScriptBin serviceName ''
    exec env HOME=/root ${ngrok}/bin/ngrok --socket ${socket} "$@"
  '';
in
{
  # The agent puts the network's search domain on its TUN link with
  # resolvectl, and a join fails without systemd-resolved.
  services.resolved.enable = true;

  environment.systemPackages = [ cli ];

  systemd.services.${serviceName} = {
    description = "ngrok Network peer (personal)";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [
      "network-online.target"
      "systemd-resolved.service"
    ];
    unitConfig.ConditionPathExists = credential;
    # resolvectl
    path = [ pkgs.systemd ];
    environment.HOME = "/root";
    serviceConfig = {
      ExecStart = "${ngrok}/bin/ngrok agent serve --agent-config ${agentConfig} --state-file ${stateDir}/agent.db --socket ${socket}";
      LoadCredential = "pat:${credential}";
      RuntimeDirectory = serviceName;
      StateDirectory = "wg-peer-personal";
      StateDirectoryMode = "0700";
      Restart = "always";
      RestartSec = "5s";
    };
    # The daemon keeps the membership in its state file and starts it again
    # by itself. This stores the PAT again, so that a new one in the
    # credential file takes effect, and joins the network on the first start.
    # A failure here restarts the unit, which is the retry.
    postStart = ''
      for _ in $(seq 50); do
        [ -S ${socket} ] && break
        sleep 0.2
      done
      ngrok() { ${ngrok}/bin/ngrok --socket ${socket} "$@"; }
      tr -d '\n' < "$CREDENTIALS_DIRECTORY/pat" | ngrok login --pat - --no-register
      if ! ngrok network list --no-header | grep -q ${network}; then
        ngrok network join ${network} --name ${peerName} --accept-routes
      fi
    '';
  };
}
