{ serviceName, peerName }:
{ pkgs, ... }:

let
  source = pkgs.requireFile {
    name = "wg-peer";
    hash = "sha256-6nP/1FCYLl9eo1x7wNCMJ2ITHR2tSJWJ6hBDF/oGExE=";
    message = ''
      Import the wg-peer build from Sibyl (2026-12-10, SHA-256 ea73ffd45098...) with
      nix-store --add-fixed sha256 /path/to/wg-peer
    '';
  };
  wgPeer = pkgs.runCommandLocal "wg-peer-sibyl-ea73ffd45098" {
    nativeBuildInputs = [ pkgs.patchelf ];
  } ''
    install -Dm755 ${source} "$out/bin/wg-peer"
    patchelf --set-interpreter ${pkgs.stdenv.cc.bintools.dynamicLinker} \
      --set-rpath ${pkgs.lib.makeLibraryPath [ pkgs.glibc ]} "$out/bin/wg-peer"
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
