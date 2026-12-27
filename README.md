# Shinobi Splash

[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)
![Platform](https://img.shields.io/badge/Platform-Arch%20Linux-1793D1.svg)
![Boot](https://img.shields.io/badge/Boot-Plymouth-orange.svg)

A ring-of-fire Plymouth boot animation and a matching SDDM login theme.
Change the colour, text, picture, background, or use your own animation.

![preview](preview.gif)

## What you get
- Boot animation with a loading bar, installer with backup and `--undo`
- Login screen with blurred wallpaper, clock and password box
- A theme builder for your own version

## Requirements
- GRUB and mkinitcpio, with `plymouth` installed and listed in `HOOKS`
- SDDM (Qt 6) for the login theme
- For building your own animation: `python-numpy python-opencv python-pillow noto-fonts-cjk`

## Install the boot animation
This changes boot files, so keep a live USB handy.

```bash
git clone <this-repository-url> Shinobi_Splash && cd Shinobi_Splash
sudo bash install.sh          # install
sudo bash install.sh --undo   # restore the previous setup
```

## Make your own
Build, then install. Options can be combined.

| Option | Changes |
|---|---|
| `--color orange\|blue\|purple\|green\|red` | fire and loading bar colour |
| `--title "TEXT"`, `--subtitle "TEXT"` | captions |
| `--symbol 影` | character inside the ring |
| `--image me.png` | your picture inside the ring |
| `--background wall.jpg` | picture behind the animation |
| `--from anim.gif` (or a folder of images) | your own animation instead of fire |
| `--preview out.gif` | a preview to check before installing |

```bash
python3 tools/make_theme.py --color blue --title "MY NAME" --image ~/me.png --preview out.gif
sudo bash install.sh
```
Use animations and pictures you have the right to use. Long animations are cut to 60 frames.
To get the original back: `git checkout theme/`, then install again.

## Login theme
```bash
bash sddm/shinobi_sddm.sh                      # uses your current wallpaper
bash sddm/shinobi_sddm.sh ~/path/to/image.jpg  # or any picture
QUOTE="Your own line" bash sddm/shinobi_sddm.sh
```
It installs the theme without switching to it. Test it first:
```bash
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/shinobi
```
Then set `Current=shinobi` under `[Theme]` in `/etc/sddm.conf`.

## Project layout
```
install.sh   boot animation installer
theme/       Plymouth script and frames
tools/       theme builder
sddm/        login theme installer
```

## Troubleshooting
- **Boot hangs:** press `e` in GRUB, replace `splash` with `plymouth.enable=0`, then `Ctrl+X`.
- **No animation:** check that `splash` is in your kernel command line.
- **Installer refuses to run:** it says what is missing and changes nothing.

## License
GPL-3.0


---
Contributions and suggestions are welcome. ⭐
