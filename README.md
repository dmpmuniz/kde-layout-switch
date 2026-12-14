# KDE Layout Switch

English · [Português](README.pt-BR.md) · [Español](README.es.md)

![The Panel Layout window with the four layouts, over a desktop using the Modern layout](assets/screenshot.webp)

Change your KDE Plasma 6 panels in one click. Pick one of 4 ready-made layouts, apply it, and go back to your own panels any time. You can also export your panels to a file and import layouts that other people shared.

## Install

You need KDE Plasma 6 (Plasma 5 does not work). No root.

```sh
git clone https://github.com/dmpmuniz/kde-layout-switch.git
cd kde-layout-switch
./install.sh
```

Then open **Panel Layout** from your app menu, pick a layout and click **Apply**. **Restore** brings your own panels back.

To update, run `git pull` and `./install.sh` again. To remove, run `./install.sh --uninstall` (keeps your backups) or `./install.sh --purge` (deletes them too).

## The layouts

| Name | What you get |
|---|---|
| **Modern** | Top bar plus a floating dock at the bottom. Inspired by GNOME. |
| **Classic** | One panel at the bottom. |
| **Side dock** | Top bar plus a dock on the left, with a full-screen launcher. Inspired by Ubuntu. |
| **Compact** | One slim panel at the top. |

Only panels and their widgets change. Your theme, icons, colors, wallpaper and desktop widgets stay as they are.

## Share your layout

- **Export** saves your current panels to a `.json` file. Send it to anyone.
- **Import** adds a file someone shared as a new card. Select it and **Apply**.

The file only holds panel layout, never personal data like your user name, file paths or wallpaper. It is plain data and is never run.

## Good to know

- **Apply replaces all your panels, on every screen.** Restore brings them back. Plasma is not restarted, so open apps stay open.
- The window follows your system language: English, Portuguese, Spanish, German or French. The Spanish, German and French texts were translated with AI and not yet reviewed by native speakers; corrections are welcome in [translations.js](plasmoid/contents/ui/translations.js).
- Tested on Fedora 45 and Debian 13 (Plasma 6.3). Other distros with Plasma 6 should work but are untested. If something breaks, please open an issue.

## Command line

```sh
kde-layout-switch                  # open the window
kde-layout-switch --list           # list layouts
kde-layout-switch modern-dock      # apply one
kde-layout-switch --restore        # undo the last change
```

The full reference, with every layout in detail, is in [DETAILS.md](DETAILS.md).

## License

GPL-2.0. See [LICENSE](LICENSE).
