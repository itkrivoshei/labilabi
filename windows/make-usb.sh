#!/usr/bin/env bash
# Makes the Windows 11 USB stick on Linux or macOS. On Windows, use Rufus instead.
# ERASES THE WHOLE STICK. It shows the drive and asks before it does that.
#
#   Linux:  sudo ./make-usb.sh windows11-en-us.iso /dev/sdX [machine]
#   macOS:  sudo ./make-usb.sh windows11-en-us.iso /dev/diskN [machine]
#
# machine is a file name in machines/ without .env (default: main-pc). It sets
# the PC name and user name written into autounattend.xml on the stick.
# Keep it next to autounattend.xml. Needs wimlib:
#   Debian/Ubuntu: wimtools   Fedora: wimlib-utils   Arch: wimlib   macOS: brew install wimlib
set -euo pipefail

iso=${1:-}; disk=${2:-}; machine=${3:-main-pc}
here=$(cd "$(dirname "$0")" && pwd)
os=$(uname -s)
die() { echo "Stopped: $*" >&2; exit 1; }

[ -f "$iso" ] && [ -n "$disk" ] || die "use it like this: sudo $0 windows.iso /dev/sdX"
[ "$(id -u)" = 0 ] || die "run it with sudo"
[ -f "$here/autounattend.xml" ] || die "autounattend.xml is not next to this script"
command -v wimlib-imagex >/dev/null || die "wimlib is missing, see the top of this file"

# Per-machine settings: COMPUTER_NAME and USER_NAME
env="$here/machines/$machine.env"
[ -f "$env" ] || die "no machines/$machine.env (have: $(ls "$here/machines" 2>/dev/null | sed 's/\.env$//' | tr '\n' ' '))"
COMPUTER_NAME=; USER_NAME=
# shellcheck disable=SC1090
. "$env"
[[ $COMPUTER_NAME =~ ^[A-Za-z0-9-]{1,15}$ ]] || die "COMPUTER_NAME in $env must be 1-15 letters, digits or -"
[[ $USER_NAME =~ ^[A-Za-z0-9._-]{1,20}$ ]] || die "USER_NAME in $env must be 1-20 letters, digits, . _ or -"
xml=$(mktemp)
sed -e "s|<ComputerName>[^<]*</ComputerName>|<ComputerName>$COMPUTER_NAME</ComputerName>|" \
    -e "/<LocalAccount /,/<\/LocalAccount>/s|<Name>[^<]*</Name>|<Name>$USER_NAME</Name>|" \
    -e "s|<Username>[^<]*</Username>|<Username>$USER_NAME</Username>|" \
    "$here/autounattend.xml" > "$xml"
echo "Machine: $machine (PC name $COMPUTER_NAME, user $USER_NAME)"

if [ "$os" = Darwin ]; then
  diskutil info "$disk" | grep -E 'Device / Media Name|Disk Size|Device Location|Whole' || die "$disk was not found"
  diskutil info "$disk" | grep -Eq 'Whole: +Yes' || die "$disk is a partition, not a whole drive"
  diskutil info "$disk" | grep -Eq 'Device Location: +External' || die "$disk is not an external drive"
else
  [ -b "$disk" ] || die "$disk was not found"
  case $(lsblk -dno TYPE "$disk") in disk|loop) ;; *) die "$disk is a partition, not a whole drive" ;; esac
  lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS "$disk"
  if [ "$(lsblk -dno TYPE "$disk")" = disk ] && [ "$(lsblk -dno TRAN "$disk" | tr -d ' ')" != usb ]; then
    die "$disk is not a USB drive"
  fi
fi

read -r -p "Everything on $disk will be ERASED. Type ERASE to go on: " answer
[ "$answer" = ERASE ] || die "nothing was changed"

src=$(mktemp -d); dst=$(mktemp -d)
cleanup() {
  rm -f "$xml"
  if [ "$os" = Darwin ]; then
    hdiutil detach "$src" >/dev/null 2>&1 || true
  else
    umount "$src" 2>/dev/null || true
    umount "$dst" 2>/dev/null || true
  fi
}
trap cleanup EXIT

echo "Formatting ..."
if [ "$os" = Darwin ]; then
  diskutil eraseDisk MS-DOS WIN11 GPT "$disk"
  dst=/Volumes/WIN11
  hdiutil attach -readonly -nobrowse -mountpoint "$src" "$iso" >/dev/null
else
  for part in $(lsblk -lnpo NAME "$disk" | tail -n +2); do umount "$part" 2>/dev/null || true; done
  wipefs -aq "$disk"
  # FAT32 so that the PC can start from it with Secure Boot on.
  printf 'label: gpt\n,30G,EBD0A0A2-B9E5-4433-87C0-68B6B72699C7\n' > "$src.layout"
  size=$(blockdev --getsize64 "$disk")
  [ "$size" -gt 34000000000 ] || printf 'label: gpt\n,,EBD0A0A2-B9E5-4433-87C0-68B6B72699C7\n' > "$src.layout"
  sfdisk -q "$disk" < "$src.layout"
  rm -f "$src.layout"
  partprobe "$disk" 2>/dev/null || true
  command -v udevadm >/dev/null && udevadm settle || true
  part=$(lsblk -lnpo NAME "$disk" | sed -n 2p)
  [ -n "$part" ] || die "the new partition did not appear, unplug the stick and try again"
  mkfs.vfat -F 32 -n WIN11 "$part" >/dev/null
  mount -o loop,ro "$iso" "$src"
  mount "$part" "$dst"
fi

[ -f "$src/sources/install.wim" ] || die "this ISO has no sources/install.wim"

echo "Copying Windows (takes a few minutes) ..."
for item in "$src"/*; do
  [ "$(basename "$item")" = sources ] || cp -R "$item" "$dst/"
done
mkdir -p "$dst/sources"
for item in "$src"/sources/*; do
  [ "$(basename "$item")" = install.wim ] || cp -R "$item" "$dst/sources/"
done
# FAT32 cannot hold files above 4 GB, so the big one is split. Windows Setup supports that.
wimlib-imagex split "$src/sources/install.wim" "$dst/sources/install.swm" 3800

echo "Adding your setup files ..."
cp "$xml" "$dst/autounattend.xml"
cp "$here/START-HERE.cmd" "$here/setup.ps1" "$here/configuration.winget" "$dst/"
cp -R "$here/config" "$dst/"

echo "Writing everything to the stick, do not unplug it yet ..."
sync
if [ "$os" = Darwin ]; then diskutil eject "$disk"; else umount "$dst"; fi
echo "Done. You can unplug the stick."
