{ pkgs }:
let
  virtualbox = pkgs.virtualbox.override {
    enableHardening = true;
    extensionPack = null;
  };
in
pkgs.writeShellApplication {
  name = "windows-vm";
  runtimeInputs = [
    virtualbox
    pkgs.coreutils
    pkgs.util-linux
  ];
  text = ''
    usage() {
      cat <<'EOF'
    Usage: windows-vm COMMAND [ARGUMENT]
      create WINDOWS.iso    Create a Windows 11 VM (does not start or install it)
      start                 Open its desktop
      stop                  Request a normal Windows shutdown
      status                Show configuration and current state
      eject                 Eject the Windows installer DVD (while powered off)
      additions             Attach matching Guest Additions DVD (while powered off)
      network on|off        Enable NAT or disconnect networking (while powered off)
      share DIRECTORY       Share a directory read-only as 'input' (while powered off)
      unshare               Remove the input share (while powered off)

    Defaults: 4 CPUs, 8 GiB RAM, 128 GiB dynamically allocated disk, shared 3D,
    EFI, TPM 2.0, audio output only, network/clipboard/drag-and-drop disabled.
    Install Windows, then Guest Additions inside Windows for Direct3D acceleration.
    WINDOWS_VM_NAME selects a VM name (default: windows-sandbox).
    EOF
    }
    command=''${1:-help}
    if [[ "$command" == help || "$command" == --help || "$command" == -h ]]; then
      usage
      exit 0
    fi
    shift
    vm=''${WINDOWS_VM_NAME:-windows-sandbox}
    [[ "$vm" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || { echo 'Invalid WINDOWS_VM_NAME' >&2; exit 2; }
    base="''${XDG_DATA_HOME:-$HOME/.local/share}/windows-vm"
    umask 077
    mkdir -p "$base"
    base=$(realpath -e -- "$base")
    exec 9>"$base/.$vm.lock"
    flock -n 9 || { echo 'Another windows-vm command is running' >&2; exit 1; }
    # VBoxSVC can outlive this command. Do not let it inherit our lock.
    vbox() { command VBoxManage "$@" 9>&-; }
    need_args() {
      if (( $# != 2 || $1 != $2 )); then usage >&2; exit 2; fi
    }
    powered_off() {
      info=$(vbox showvminfo "$vm" --machinereadable)
      if [[ "$info" != *'VMState="poweroff"'* ]]; then
        echo 'Shut Windows down completely before changing this setting.' >&2
        exit 1
      fi
    }
    case "$command" in
      create)
        need_args "$#" 1
        iso=$(realpath -e -- "$1")
        [[ -f "$iso" && -r "$iso" ]] || { echo 'Windows ISO is not readable' >&2; exit 2; }
        if vbox showvminfo "$vm" >/dev/null 2>&1 || [[ -e "$base/$vm" ]]; then
          echo "VM or storage already exists: $vm. Use start; existing data will not be overwritten." >&2
          exit 1
        fi
        vbox createvm --name "$vm" --ostype Windows11_64 --basefolder "$base" --register
        vbox modifyvm "$vm" \
          --memory 8192 --cpus 4 --ioapic on --firmware efi64 --tpm-type 2.0 \
          --graphicscontroller vboxsvga --vram 256 --accelerate-3d on \
          --boot1 dvd --boot2 disk --boot3 none --boot4 none \
          --nic1 none --clipboard-mode disabled --drag-and-drop disabled \
          --audio-controller hda --audio-driver pulse --audio-enabled on --audio-in off --audio-out on
        vbox modifynvram "$vm" inituefivarstore
        vbox modifynvram "$vm" enrollmssignatures
        vbox modifynvram "$vm" enrollorclpk
        vbox modifynvram "$vm" secureboot --enable
        vbox createmedium disk --filename "$base/$vm/windows.vdi" --size 131072 --format VDI --variant Standard
        vbox storagectl "$vm" --name SATA --add sata --controller IntelAhci --portcount 3 --bootable on
        vbox storageattach "$vm" --storagectl SATA --port 0 --device 0 --type hdd --medium "$base/$vm/windows.vdi"
        vbox storageattach "$vm" --storagectl SATA --port 1 --device 0 --type dvddrive --medium "$iso"
        vbox storageattach "$vm" --storagectl SATA --port 2 --device 0 --type dvddrive \
          --medium ${virtualbox}/share/virtualbox/VBoxGuestAdditions.iso
        echo "Created $vm. Run 'windows-vm start' to install Windows."
        ;;
      start)
        need_args "$#" 0
        if [[ ! -e /dev/vboxdrv ]]; then
          echo 'VirtualBox host driver is not loaded. Activate the NixOS configuration and reboot first.' >&2
          exit 1
        fi
        vbox startvm "$vm" --type gui
        ;;
      stop)
        need_args "$#" 0
        vbox controlvm "$vm" acpipowerbutton
        ;;
      status)
        need_args "$#" 0
        vbox showvminfo "$vm"
        ;;
      eject)
        need_args "$#" 0
        powered_off
        vbox storageattach "$vm" --storagectl SATA --port 1 --device 0 --type dvddrive --medium emptydrive
        ;;
      additions)
        need_args "$#" 0
        powered_off
        vbox storageattach "$vm" --storagectl SATA --port 2 --device 0 --type dvddrive \
          --medium ${virtualbox}/share/virtualbox/VBoxGuestAdditions.iso
        ;;
      network)
        need_args "$#" 1
        case "$1" in
          on) nic=nat ;;
          off) nic=none ;;
          *) usage >&2; exit 2 ;;
        esac
        powered_off
        vbox modifyvm "$vm" --nic1 "$nic"
        ;;
      share)
        need_args "$#" 1
        directory=$(realpath -e -- "$1")
        [[ -d "$directory" ]] || { echo 'Share must be a directory' >&2; exit 2; }
        powered_off
        vbox sharedfolder add "$vm" --name input --hostpath "$directory" --readonly --automount
        ;;
      unshare)
        need_args "$#" 0
        powered_off
        vbox sharedfolder remove "$vm" --name input
        ;;
      *) usage >&2; exit 2 ;;
    esac
  '';
}
