# absigami

![OBS openSUSE Tumbleweed x86_64](https://img.shields.io/obs/home%3AWerwolf2517/absigami/openSUSE_Tumbleweed/x86_64?label=Tumbleweed-x86_64)
![OBS openSUSE Tumbleweed aarch64](https://img.shields.io/obs/home%3AWerwolf2517/absigami/openSUSE_Tumbleweed/aarch64?label=Tumbleweed-aarch64)
![OBS openSUSE Leap 16.0 x86_64](https://img.shields.io/obs/home%3AWerwolf2517/absigami/16.0/x86_64?label=Leap16.0-x86_64)
![OBS openSUSE Leap 16.0 aarch64](https://img.shields.io/obs/home%3AWerwolf2517/absigami/16.0/aarch64?label=Leap16.0-aarch64)
![OBS openSUSE Leap 16.1 x86_64](https://img.shields.io/obs/home%3AWerwolf2517/absigami/16.1/x86_64?label=Leap16.1-x86_64)
![OBS openSUSE Leap 16.1 aarch64](https://img.shields.io/obs/home%3AWerwolf2517/absigami/16.1/aarch64?label=Leap16.1-aarch64)
[![build result](https://build.opensuse.org/projects/home:Werwolf2517/packages/absigami/badge.svg?type=default)](https://build.opensuse.org/package/show/home:Werwolf2517/absigami)

[KDE Kirigami](https://develop.kde.org/frameworks/kirigami/) client for [Audiobookshelf](https://www.audiobookshelf.org/) — a self-hosted ebooks, audiobook and podcast server.

Absigami is an independent third-party client for Audiobookshelf and is not
affiliated with or endorsed by the Audiobookshelf project. Made with love for
native software.

## Features

- Browse and search your Audiobookshelf library
- Stream audiobooks with playback progress tracking
- Read ebooks (EPUB, PDF, FB2, MOBI, comic books) with a native reader
- Optional RSVP speed-reading mode with ORP highlighting for text books
  (EPUB/FB2)
- Login via local account or OpenID Connect (SSO) using the system browser
- Cache books for offline listening
- MPRIS integration (media keys, lock screen controls)
- Credential storage via Qt6 Keychain
- Single instance enforcement
- i18n with multiple locales, auto-loaded from system locale
- Adapts to mobile and desktop form factors

## Dependencies

- Qt6 (Core, Quick, QuickControls2, Widgets, Network, Multimedia, DBus, Pdf, LinguistTools)
- KF6 Kirigami
- KF6 IdleTime
- KF6 Archive
- Qt6 Keychain

## Building

```bash
git clone https://github.com/Werwolf2517/absigami.git ./absigami && cd $_
make build
```

## Localization

Translation files are located in `locale/` and use Qt's `.ts` / `.qm` format.

### Update `.ts` files from QML sources

```bash
make update-translations
```

This runs `lupdate` to sync new or changed `qsTr()` strings into the `.ts` files.

### Translate with Qt Linguist

```bash
linguist6 locale/absigami_ru.ts
```

Edit each string and mark it as done. When finished, rebuild:

```bash
make build
```

The `.qm` binary files are regenerated automatically during build.

### Add a new locale

1.  Add the locale to `qt_add_translations()` in `CMakeLists.txt`:
    ```
    "locale/absigami_de.ts"
    ```
2.  Generate the new `.ts` file:
    ```bash
    make update-translations
    ```
3.  Translate with Qt Linguist:
    ```bash
    linguist6 locale/absigami_de.ts
    ```
4.  Build to verify:
    ```bash
    make build
    ```

### Submit your translation

1.  Fork the repository on [GitLab](https://gitlab.com/13werwolf13/absigami).
2.  Commit your `.ts` file changes:
    ```bash
    git add locale/absigami_XX.ts
    git commit -m "Add XX translation"
    ```
3.  Push and open a Merge Request.

## Installation

### openSUSE

Packages are available via [OBS home:Werwolf2517](https://build.opensuse.org/package/show/home:Werwolf2517/absigami):

```bash
sudo zypper addrepo --gpgcheck --refresh obs://home:Werwolf2517 home:Werwolf2517
sudo zypper --gpg-auto-import-keys refresh
sudo zypper install --no-confirm absigami
```

## OpenID Connect login

SSO login opens the sign-in page in your system browser. After a successful
login the browser hands the result back to Absigami through the
`absigami://oauth` URL scheme. The `absigami.desktop` file registers
this scheme, so make sure the `.desktop` file is installed (the package does
this automatically) and that `xdg-open` is available.

Because `absigami://oauth` is not an Audiobookshelf default, the server must
explicitly allow this redirect. In the Audiobookshelf server settings
(`Settings → Authentication → OpenID Connect`) add `absigami://oauth` to the
**Allowed Mobile Redirect URIs** field. Without this the server rejects
the login redirect.

## License

[GPL-3.0](LICENSE)
