# absigami

![OBS openSUSE Tumbleweed x86_64](https://img.shields.io/obs/home%3AWerwolf2517/absigami/openSUSE_Tumbleweed/x86_64?label=Tumbleweed-x86_64)
![OBS openSUSE Tumbleweed aarch64](https://img.shields.io/obs/home%3AWerwolf2517/absigami/openSUSE_Tumbleweed/aarch64?label=Tumbleweed-aarch64)
![OBS openSUSE Leap 16.0 x86_64](https://img.shields.io/obs/home%3AWerwolf2517/absigami/16.0/x86_64?label=Leap16.0-x86_64)
![OBS openSUSE Leap 16.0 aarch64](https://img.shields.io/obs/home%3AWerwolf2517/absigami/16.0/aarch64?label=Leap16.0-aarch64)

[KDE Kirigami](https://develop.kde.org/frameworks/kirigami/) client for [Audiobookshelf](https://www.audiobookshelf.org/) — a self-hosted ebooks, audiobook and podcast server.

## Features

- Browse and search your Audiobookshelf library
- Stream audiobooks with playback progress tracking
- Read ebooks (EPUB, PDF, FB2, MOBI, comic books) via embedded web reader
- Cache books for offline listening
- MPRIS integration (media keys, lock screen controls)
- Credential storage via Qt6 Keychain
- Single instance enforcement
- Adapts to mobile and desktop form factors

## Dependencies

- Qt6 (Core, Quick, QuickControls2, Widgets, Network, Multimedia, DBus, WebEngine, WebChannel)
- KF6 Kirigami
- KF6 Config
- Qt6 Keychain

## Building

```bash
git clone --recursive https://github.com/Werwolf2517/absigami.git ./absigami && cd $_
make build
```

## Installation

### openSUSE

Packages are available via [OBS home:Werwolf2517](https://build.opensuse.org/package/show/home:Werwolf2517/absigami):

```bash
sudo zypper addrepo --gpgcheck --refresh obs://home:Werwolf2517 home:Werwolf2517
sudo zypper --gpg-auto-import-keys refresh
sudo zypper install --no-confirm absigami
```

## License

[GPL-3.0](LICENSE)
