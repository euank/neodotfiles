{ serviceName, peerName }:
{ pkgs, ... }:

let
  source = pkgs.requireFile {
    name = "wg-peer";
    hash = "sha256-fdc4Gj2gZjZYRqCTKfAzcqoi+rWs9g9zau1oJeBmqpM=";
    message = ''
      Import the static wg-peer build from internal commit 117fbbeee60 with
      nix-store --add-fixed sha256 /path/to/wg-peer
    '';
  };
  wgPeer = pkgs.runCommandLocal "wg-peer-117fbbeee60" { } ''
    install -Dm755 ${source} "$out/bin/wg-peer"
  '';
  credential = "/var/lib/wg-peer-personal/pat";
in
{
  systemd.services.${serviceName} = {
    description = "ngrok Network peer (personal)";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    unitConfig.ConditionPathExists = credential;
    path = [ pkgs.iproute2 ];
    serviceConfig = {
      LoadCredential = "pat:${credential}";
      StateDirectory = "wg-peer-personal";
      StateDirectoryMode = "0700";
      Restart = "always";
      RestartSec = "5s";
    };
    script = ''
      export NGROK_PAT="$(<"$CREDENTIALS_DIRECTORY/pat")"
      exec ${wgPeer}/bin/wg-peer \
        --relay relay.network.ngrok.com:443 \
        --network net_3MMubxL8w2RZRuaxFmQK7ls1UY4 \
        --name ${peerName} --tun ngg0 --accept-routes
    '';
  };
}
