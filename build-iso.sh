#!/usr/bin/env bash
set -euo pipefail

# Purple OS ISO Builder (Debian 12 Bookworm — Hybrid BIOS Legacy + UEFI)
# Optimized for Sony VAIO SVE141D11X (Intel Core i3, 2-4GB RAM, Intel HD 3000/4000)

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(cat "$PROJECT_DIR/overlay/etc/purple-os/version" | tr -d '[:space:]')"
SUITE="bookworm"
MIRROR="http://deb.debian.org/debian"
WORK_DIR="${PURPLE_WORK_DIR:-/tmp/purple-os-build}"
CHROOT_DIR="$WORK_DIR/chroot"
ISO_DIR="$WORK_DIR/iso"
OUT_DIR="$PROJECT_DIR/output"
ISO_NAME="purple-os-${VERSION}-amd64.iso"
ISO_PATH="$OUT_DIR/$ISO_NAME"

if [ "$(id -u)" -ne 0 ]; then
    echo "Este script precisa rodar como root (use: sudo ./build-iso.sh)" >&2
    exit 1
fi

cleanup() {
    set +e
    for mp in "$CHROOT_DIR/dev/pts" "$CHROOT_DIR/dev" "$CHROOT_DIR/proc" "$CHROOT_DIR/sys" "$CHROOT_DIR/run"; do
        if mountpoint -q "$mp" 2>/dev/null; then
            umount -lf "$mp" 2>/dev/null || true
        fi
    done
}
trap cleanup EXIT

echo "=== [1/7] Preparando diretorios de build ==="
rm -rf "$WORK_DIR"
mkdir -p "$CHROOT_DIR" "$ISO_DIR/live" "$ISO_DIR/boot/grub" "$OUT_DIR"

echo "=== [2/7] Executando debootstrap (Debian $SUITE amd64) ==="
debootstrap \
    --arch=amd64 \
    --variant=minbase \
    --keyring=/usr/share/keyrings/debian-archive-keyring.gpg \
    --include=apt-utils,ca-certificates,systemd-sysv,gnupg,locales,sudo \
    "$SUITE" "$CHROOT_DIR" "$MIRROR"

echo "=== [3/7] Configurando APT (main + contrib + non-free + non-free-firmware) ==="
cat > "$CHROOT_DIR/etc/apt/sources.list" <<EOF
deb $MIRROR $SUITE main contrib non-free non-free-firmware
deb http://deb.debian.org/debian-security ${SUITE}-security main contrib non-free non-free-firmware
deb $MIRROR ${SUITE}-updates main contrib non-free non-free-firmware
EOF

echo "purple-os" > "$CHROOT_DIR/etc/hostname"
cat > "$CHROOT_DIR/etc/hosts" <<EOF
127.0.0.1 localhost
127.0.1.1 purple-os
::1       localhost ip6-localhost ip6-loopback
EOF

mount --bind /dev "$CHROOT_DIR/dev"
mount --bind /dev/pts "$CHROOT_DIR/dev/pts"
mount -t proc proc "$CHROOT_DIR/proc"
mount -t sysfs sysfs "$CHROOT_DIR/sys"
mount --bind /run "$CHROOT_DIR/run" 2>/dev/null || true

rm -f "$CHROOT_DIR/etc/resolv.conf"
cp -L /etc/resolv.conf "$CHROOT_DIR/etc/resolv.conf" 2>/dev/null || true

echo "=== [4/7] Instalando kernel, XFCE leve, Firefox, firmware VAIO e ferramentas ==="
chroot "$CHROOT_DIR" /bin/bash -e <<'CHROOT_EOF'
export DEBIAN_FRONTEND=noninteractive
export LC_ALL=C

echo "pt_BR.UTF-8 UTF-8" >> /etc/locale.gen
locale-gen
update-locale LANG=pt_BR.UTF-8
ln -sf /usr/share/zoneinfo/America/Sao_Paulo /etc/localtime

cat > /etc/default/keyboard <<KB_EOF
XKBMODEL="abnt2"
XKBLAYOUT="br"
XKBVARIANT=""
XKBOPTIONS=""
BACKSPACE="guess"
KB_EOF

apt-get update -qq

# Kernel + live boot + persistence
apt-get install -y --no-install-recommends \
    linux-image-amd64 \
    live-boot \
    live-config \
    live-config-systemd \
    dbus \
    dbus-x11 \
    udev \
    kmod \
    systemd-timesyncd

# Firmware e drivers de video/rede seguros para VAIO SVE141D11X
# Nota: NAO instalamos xserver-xorg-video-intel legado para evitar tela preta/flicker.
# O Xorg usa 'modesetting' moderno em Intel HD 3000/4000 e faz fallback para fbdev/vesa com nomodeset.
apt-get install -y --no-install-recommends \
    xserver-xorg-core \
    xserver-xorg-input-all \
    xserver-xorg-video-fbdev \
    xserver-xorg-video-vesa \
    xserver-xorg-video-amdgpu \
    xserver-xorg-video-ati \
    x11-xserver-utils \
    libgl1-mesa-dri \
    mesa-utils \
    firmware-linux-free \
    firmware-linux-nonfree \
    firmware-misc-nonfree \
    firmware-amd-graphics \
    firmware-iwlwifi \
    firmware-realtek \
    firmware-atheros \
    intel-microcode \
    pciutils \
    usbutils \
    acpi

# Ambiente grafico XFCE leve + Explorador + Configuracoes + Navegador funcional
apt-get install -y --no-install-recommends \
    xfce4 \
    xfce4-terminal \
    xfce4-whiskermenu-plugin \
    xfce4-pulseaudio-plugin \
    xfce4-power-manager \
    xfce4-power-manager-plugins \
    xfce4-notifyd \
    xfce4-screenshooter \
    xfce4-settings \
    thunar \
    thunar-archive-plugin \
    thunar-volman \
    gvfs \
    gvfs-backends \
    file-roller \
    mousepad \
    ristretto \
    lightdm \
    lightdm-gtk-greeter \
    firefox-esr \
    firefox-esr-l10n-pt-br \
    xdg-utils \
    xdg-user-dirs \
    desktop-file-utils \
    fonts-dejavu \
    fonts-liberation \
    fonts-noto-color-emoji \
    papirus-icon-theme \
    adwaita-icon-theme \
    gnome-themes-extra

# Rede, som e utilitarios leves
apt-get install -y --no-install-recommends \
    network-manager \
    network-manager-gnome \
    wpasupplicant \
    wireless-tools \
    iproute2 \
    iputils-ping \
    pulseaudio \
    pavucontrol \
    alsa-utils \
    zram-tools \
    policykit-1 \
    pkexec \
    lxpolkit \
    zenity \
    libnotify-bin \
    python3 \
    git \
    curl \
    wget \
    nano \
    htop \
    unzip \
    zip \
    tar \
    parted \
    e2fsprogs

# Garante ausencia do driver intel legado problematico
apt-get purge -y xserver-xorg-video-intel 2>/dev/null || true

# Identificacao do sistema como Purple OS
cat > /etc/os-release <<OS_EOF
PRETTY_NAME="Purple OS 1.0 (VAIO Edition)"
NAME="Purple OS"
VERSION_ID="1.0.0"
VERSION="1.0.0 (Purple Aurora)"
VERSION_CODENAME=bookworm
ID=purpleos
ID_LIKE=debian
HOME_URL="https://github.com/"
OS_EOF

# Cria usuario padrao 'purple' (senha: purple)
if ! id -u purple >/dev/null 2>&1; then
    useradd -m -s /bin/bash -G sudo,audio,video,netdev,plugdev purple
fi
echo "purple:purple" | chpasswd
echo "root:purple" | chpasswd

# Ativa servicos essenciais (purple-update.timer e ativado apos o overlay ser copiado)
systemctl enable lightdm NetworkManager zramswap 2>/dev/null || true

# Garante que live-config nao substitua configuracoes do usuario
mkdir -p /etc/live/config.conf.d
cat > /etc/live/config.conf.d/purple-os.conf <<LC_EOF
LIVE_HOSTNAME="purple-os"
LIVE_USERNAME="purple"
LIVE_USER_FULLNAME="Misael"
LIVE_LOCALES="pt_BR.UTF-8"
LIVE_TIMEZONE="America/Sao_Paulo"
LIVE_KEYBOARD_LAYOUTS="br"
LIVE_KEYBOARD_MODEL="abnt2"
LC_EOF

# Corrige aviso do live-boot quando ainda nao ha particao 'persistence'
if [ -f /lib/live/boot/9990-overlay.sh ]; then
    sed -i '/rm -f \${custom_mounts}/a \\t\ttouch ${custom_mounts}' /lib/live/boot/9990-overlay.sh
fi

# Atualiza initramfs para incluir modulos live-boot, USB e GPU
update-initramfs -u -k all

# Limpeza para manter ISO leve
apt-get autoremove -y --purge
apt-get clean
rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*
CHROOT_EOF

echo "=== [5/7] Aplicando overlay visual e ferramentas Purple OS ==="
cp -a "$PROJECT_DIR/overlay/." "$CHROOT_DIR/"
chown -R root:root \
    "$CHROOT_DIR/etc/purple-os" \
    "$CHROOT_DIR/etc/systemd/system/purple-update."* \
    "$CHROOT_DIR/etc/default/zramswap" \
    "$CHROOT_DIR/etc/lightdm" \
    "$CHROOT_DIR/usr/local/bin/purple-"* \
    "$CHROOT_DIR/usr/share/applications/purple-"* \
    "$CHROOT_DIR/usr/share/backgrounds/purple-os"
chmod +x "$CHROOT_DIR"/usr/local/bin/purple-*
chmod +x "$CHROOT_DIR"/etc/skel/Desktop/*.desktop

# Garante tema roxo e Papirus-Dark tambem no nivel global /etc/xdg
mkdir -p "$CHROOT_DIR/etc/xdg/xfce4/xfconf/xfce-perchannel-xml"
cp -a "$CHROOT_DIR/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/." \
    "$CHROOT_DIR/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/"

# Reaplica /etc/skel na pasta /home/purple com permissoes corretas
cp -a "$CHROOT_DIR/etc/skel/." "$CHROOT_DIR/home/purple/"
chroot "$CHROOT_DIR" /bin/bash -e <<'PERM_EOF'
chown -R purple:purple /home/purple
chmod +x /home/purple/Desktop/*.desktop
# Reabilita timer de atualizacao apos copiar overlay
systemctl enable purple-update.timer 2>/dev/null || true
PERM_EOF

# Desmonta filesystems virtuais antes do mksquashfs
cleanup

echo "=== [6/7] Gerando filesystem.squashfs e copiando kernel/initrd ==="
KERNEL_FILE="$(ls "$CHROOT_DIR"/boot/vmlinuz-* | sort | tail -n 1)"
INITRD_FILE="$(ls "$CHROOT_DIR"/boot/initrd.img-* | sort | tail -n 1)"
cp "$KERNEL_FILE" "$ISO_DIR/live/vmlinuz"
cp "$INITRD_FILE" "$ISO_DIR/live/initrd.img"

rm -f "$ISO_DIR/live/filesystem.squashfs"
mksquashfs "$CHROOT_DIR" "$ISO_DIR/live/filesystem.squashfs" \
    -noappend -comp zstd -Xcompression-level 9 \
    -e boot/vmlinuz-* boot/initrd.img-*

echo "=== [7/7] Gerando GRUB (BIOS Legacy + UEFI) e ISO hibrida ==="
mkdir -p "$ISO_DIR/boot/grub/fonts"
if [ -f /usr/share/grub/unicode.pf2 ]; then
    cp /usr/share/grub/unicode.pf2 "$ISO_DIR/boot/grub/fonts/unicode.pf2"
fi
python3 -c "
from PIL import Image
im = Image.open('$PROJECT_DIR/overlay/usr/share/backgrounds/purple-os/grub-bg.png').convert('RGB')
im.resize((1024, 768), Image.Resampling.LANCZOS).save('$ISO_DIR/boot/grub/purple-bg.png', 'PNG', optimize=True)
"

cat > "$ISO_DIR/boot/grub/grub.cfg" <<'GRUB_EOF'
set default=0
set timeout=10
set gfxmode=1024x768,800x600,auto
set gfxpayload=keep

if loadfont /boot/grub/fonts/unicode.pf2; then
    insmod all_video
    insmod gfxterm
    insmod png
    terminal_output gfxterm
    background_image /boot/grub/purple-bg.png
fi

set menu_color_normal=light-magenta/black
set menu_color_highlight=white/magenta

menuentry "Purple OS 1.0 (Padrao - Intel HD / Persistente)" {
    linux /live/vmlinuz boot=live components persistence locales=pt_BR.UTF-8 keyboard-layouts=br timezone=America/Sao_Paulo quiet
    initrd /live/initrd.img
}

menuentry "Purple OS 1.0 (VAIO - Correcao de Brilho / Tela Escura)" {
    linux /live/vmlinuz boot=live components persistence locales=pt_BR.UTF-8 keyboard-layouts=br timezone=America/Sao_Paulo acpi_backlight=vendor i915.enable_dc=0
    initrd /live/initrd.img
}

menuentry "Purple OS 1.0 (Modo Seguro de Video - nomodeset)" {
    linux /live/vmlinuz boot=live components persistence locales=pt_BR.UTF-8 keyboard-layouts=br timezone=America/Sao_Paulo nomodeset
    initrd /live/initrd.img
}

menuentry "Purple OS 1.0 (Live - Sem Persistencia)" {
    linux /live/vmlinuz boot=live components locales=pt_BR.UTF-8 keyboard-layouts=br timezone=America/Sao_Paulo quiet
    initrd /live/initrd.img
}
GRUB_EOF

grub-mkrescue \
    -o "$ISO_PATH" \
    "$ISO_DIR" \
    -- -volid "PURPLE_OS"

sha256sum "$ISO_PATH" > "${ISO_PATH}.sha256"

echo ""
echo "=== CONCLUIDO! ==="
ls -lh "$ISO_PATH" "${ISO_PATH}.sha256"
