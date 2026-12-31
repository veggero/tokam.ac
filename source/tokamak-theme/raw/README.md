# Tokamak

The icon theme, the light and dark global themes and the light and dark syntax highlighting themes of Tokamak.

## Making it the default

A distribution or a session makes Tokamak the default for new users with these keys in `kdeglobals` in one of its configuration
directories (`XDG_CONFIG_DIRS`, for example `/etc/xdg`):

```ini
[KDE]
LookAndFeelPackage=org.kde.tokamak.desktop
DefaultLightLookAndFeel=org.kde.tokamak.desktop
DefaultDarkLookAndFeel=org.kde.tokamakdark.desktop
```

The first key is the theme new users start with. The other two are the themes that Quick Settings offers and that are used
when the theme follows the time of day.

Don't set `ColorScheme`, `widgetStyle` or the icon theme there: at login Plasma writes the values of the global theme to
`~/.config/kdedefaults`, which comes before the system's directories, so such keys have no effect.
