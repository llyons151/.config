# themer

Switches the whole Hyprland desktop between themes with one circle-reveal transition.

- `SUPER+SHIFT+T` theme picker, `SUPER+ALT+T` next theme
- `themer set NAME`, `themer original`, `themer list`, `themer check`

"Original" is the normal setup: files are saved when you leave it and put back exactly when you return.

Covers Hyprland, Waybar, wofi, kitty, tmux, herdr, Neovim, GTK, KDE, Firefox, Vesktop, VS Code, zathura and the wallpaper.

## Setup on a new machine

    ln -s ~/.config/themer/themer ~/.local/bin/themer
    ~/.config/themer/get-wallpapers

Needs: python-gobject, python-cairo, python-pillow, gtk-layer-shell, mpv, ffmpeg, grim, swww (awww), imagemagick,
papirus-icon-theme, adw-gtk-theme and JetBrainsMono Nerd Font.
Firefox also needs `toolkit.legacyUserProfileCustomizations.stylesheets` set to `true`.

## Live wallpapers

A theme with `live = "live.mp4"` plays that loop behind the windows (libmpv, decoded on the built-in graphics).
It rests in focus mode, behind fullscreen windows, when the screen is off, and on battery while windows are open.

## Adding a theme

Copy a folder in `themes/`, then edit `theme.toml` (colors, shape) and `waybar.css`, and run `themer check`.

## Wallpapers

Not included, since they belong to their artists. `wallpapers.tsv` lists where each came from: collections by
[orangci](https://github.com/orangci/walls-catppuccin-mocha), [AngelJumbo](https://github.com/AngelJumbo/gruvbox-wallpapers),
[D3Ext](https://github.com/D3Ext/aesthetic-wallpapers),
[dharmx](https://github.com/dharmx/walls) and, for the grove themes, uploads on [Wallhaven](https://wallhaven.cc).

The animated ASCII art is by [noimpurity](https://github.com/noimpurity/ascii-live-wallpapers) (Koi Pond, Sakura Gate,
Jellyfish, Event Horizon, Golden Tree) and [yusen-dev](https://github.com/yusen-dev/living-ascii) (Living Grass, MIT).
Jungle Falls and Aurora Fjord are recordings of scenes by [bas3line](https://github.com/bas3line/ascii) (ascii.rest, MIT);
they have no ready-made download, so `get-wallpapers` does not fetch them.

The loops are played by `player/player.c`, a small program that `themer` compiles on first use (about 60 MB of
memory and 1-2% of a core). It needs gcc, wayland-protocols and an AMD or Intel graphics chip; without them
`themer` falls back to its built-in mpv player, which looks the same but uses about 340 MB.
