# themer

Switches the whole Hyprland desktop between themes with one circle-reveal transition.

- `SUPER+SHIFT+T` theme picker, `SUPER+ALT+T` next theme
- `themer set NAME`, `themer original`, `themer list`, `themer check`

"Original" is the normal setup: files are saved when you leave it and put back exactly when you return.

Covers Hyprland, Waybar, wofi, kitty, tmux, herdr, Neovim, GTK, KDE, Firefox, Vesktop, VS Code, zathura and the wallpaper.

## Setup on a new machine

    ln -s ~/.config/themer/themer ~/.local/bin/themer
    ~/.config/themer/get-wallpapers

Needs: python-gobject, python-cairo, python-pillow, gtk-layer-shell, grim, swww (awww), imagemagick,
papirus-icon-theme, adw-gtk-theme and JetBrainsMono Nerd Font.
Firefox also needs `toolkit.legacyUserProfileCustomizations.stylesheets` set to `true`.

## Adding a theme

Copy a folder in `themes/`, then edit `theme.toml` (colors, shape) and `waybar.css`, and run `themer check`.

## Wallpapers

Not included, since they belong to their artists. `wallpapers.tsv` lists where each came from: collections by
[orangci](https://github.com/orangci/walls-catppuccin-mocha), [AngelJumbo](https://github.com/AngelJumbo/gruvbox-wallpapers),
[D3Ext](https://github.com/D3Ext/aesthetic-wallpapers),
[dharmx](https://github.com/dharmx/walls) and, for the grove themes, uploads on [Wallhaven](https://wallhaven.cc).
