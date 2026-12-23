# Purple OS 1.0 (VAIO Edition)

Sistema operacional leve, portátil (estilo Windows To Go com persistência) e com atualizações automáticas, pensado especialmente para o **Sony VAIO SVE141D11X**.

## O que já vem incluso
- **Base:** Debian 12 (Bookworm) LTS x86_64 — super estável e com drivers maduros para Intel HD 3000/4000.
- **Interface leve:** XFCE customizado com tema escuro/roxo (`Papirus-Dark` + acentos violeta + papel de parede Purple OS).
- **Programas prontos:**
  - **Navegador:** Firefox ESR (em português do Brasil)
  - **Explorador de arquivos:** Thunar
  - **Configurações:** Gerenciador de Configurações do XFCE, Wi-Fi/Rede (`NetworkManager`), Som (`PulseAudio` / `pavucontrol`), Energia
  - **Extras:** Terminal, Editor de Texto (`Mousepad`), Visualizador de Imagens (`Ristretto`), Compactador (`File Roller`)
- **Otimizações para 2–4 GB de RAM:** `zram` com compressão `zstd` (60% da RAM).
- **Correções de vídeo para Sony VAIO SVE141D11X:**
  - Sem o driver legado problemático `xserver-xorg-video-intel` (usa **`modesetting`** moderno).
  - Firmwares inclusos (`firmware-linux-nonfree`, `firmware-amd-graphics`, `intel-microcode`, Wi-Fi Intel/Realtek/Atheros).
  - Menu de boot (GRUB) híbrido (**BIOS Legacy + UEFI**) com 4 modos:
    1. **Padrão (Intel HD / Persistente)**
    2. **VAIO — Correção de Brilho / Tela Escura** (`acpi_backlight=vendor i915.enable_dc=0`)
    3. **Modo Seguro de Vídeo** (`nomodeset`)
    4. **Live — Sem Persistência**
  - App **Purple Video Doctor** na Área de Trabalho para diagnosticar GPU, driver e brilho.
- **Sistema de Atualização Automática (`purple-update` / `Purple Updater`):**
  - Verifica novidades na inicialização e a cada 6 horas (`purple-update.timer`).
  - Por padrão **sempre pede sua permissão** antes de instalar (pode alternar para automático).
  - Faz backup automático antes de atualizar e suporta `rollback`.
  - Funciona com **URL de `manifest.json` (GitHub)**, **repositório Git** ou **pasta local**.

**Usuário padrão:** `purple` | **Senha:** `purple` *(login automático ativo)*

---

## Como gravar no HD externo (sem pendrive)

> **Atenção:** se o HD for de gabinete (**3.5"**), use um adaptador SATA→USB com **fonte externa 12V**. Se for de notebook (**2.5"**), a USB normal já alimenta.

1. Faça backup de qualquer arquivo importante do HD antes.
2. Conecte o HD externo ao computador onde você está gravando.
3. Grave o arquivo `output/purple-os-1.0.0-amd64.iso` usando:
   - **Balena Etcher** (Windows/Linux/Mac) — escolha a ISO e selecione o HD externo.
   - Ou **Rufus** (Windows) — modo **DD Image** se ele perguntar.
   - Ou **Linux (`dd`)**:
     ```bash
     sudo dd if=output/purple-os-1.0.0-amd64.iso of=/dev/sdX bs=4M status=progress conv=fsync
     ```
     *(Troque `/dev/sdX` pelo disco do HD externo — confira antes com `lsblk`!)*
4. **(Opcional, modo "Windows To Go" com persistência):** crie uma partição extra `ext4` no espaço livre do HD externo com o rótulo **`persistence`** e coloque dentro dela um arquivo chamado `persistence.conf` com o conteúdo:
   ```
   / union
   ```
   O Purple OS detecta essa partição automaticamente e salva seus arquivos, logins, programas e atualizações!

---

## Como ativar as atualizações automáticas

**Já vem pré-configurado!** O Purple OS 1.0 já aponta direto para:
```
https://raw.githubusercontent.com/threepurple/purple-os-vaio/main/updates/manifest.json
```
Sempre que criarmos um novo recurso (como a **Purple AI**, novos ícones ou apps), publicamos em `updates/` neste repositório e o **Purple Updater** no seu VAIO detecta automaticamente e pede sua permissão para instalar.

Via terminal:
```bash
purple-update status
purple-update check
sudo purple-update apply
sudo purple-update rollback
```

Baixe a ISO pronta na aba **Releases** (`v1.0.0`):
https://github.com/threepurple/purple-os-vaio/releases/tag/v1.0.0

---

## Como reconstruir a ISO

```bash
chmod +x build-iso.sh
sudo ./build-iso.sh
```
O arquivo final sai em `output/purple-os-1.0.0-amd64.iso` acompanhado do checksum `.sha256`.
