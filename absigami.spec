#
# spec file for package absigami
#
# Copyright (c) 2026 SUSE LLC and contributors
#
# All modifications and additions to the file contributed by third parties
# remain the property of their copyright owners, unless otherwise agreed
# upon. The license for this file, and modifications and additions to the
# file, is the same license as for the pristine package itself (unless the
# license for the pristine package is not an Open Source License, in which
# case the license is the MIT License). An "Open Source License" is a
# license that conforms to the Open Source Definition (Version 1.9)
# published by the Open Source Initiative.

# Please submit bugfixes or comments via https://bugs.opensuse.org/
#


Name:           absigami
Version:        AUTOCHANGEBYSERVICE
Release:        0
Summary:        Kirigami client for Audiobookshelf
License:        GPL-3.0-only
URL:            https://gitlab.com/13werwolf13/absigami
Source:         %{name}-%{version}.tar.zst
BuildRequires:  zstd
BuildRequires:  cmake
BuildRequires:  make
BuildRequires:  cmake(KF6IdleTime)
BuildRequires:  cmake(KF6Kirigami)
BuildRequires:  cmake(KF6Wallet)
BuildRequires:  cmake(Qt6Core)
BuildRequires:  cmake(Qt6DBus)
BuildRequires:  cmake(Qt6Multimedia)
BuildRequires:  cmake(Qt6Network)
BuildRequires:  cmake(Qt6Quick)
BuildRequires:  cmake(Qt6QuickControls2)
BuildRequires:  cmake(Qt6Widgets)
BuildRequires:  cmake(Qt6Keychain)
BuildRequires:  cmake(Qt6LinguistTools)
BuildRequires:  cmake(Qt6WebChannel)
BuildRequires:  cmake(Qt6WebChannelQuick)
BuildRequires:  cmake(Qt6WebEngineQuick)
%if 0%{?suse_version} != 1600
BuildRequires:  python314-cpplint
%endif

%description
Kirigami client for Audiobookshelf

%prep
%autosetup -p1

%build
# Workaround: cpplint not available in Leap 16, remove from default target
%if 0%{?suse_version} == 1600
	sed -i 's/^all: label lint build$/all: label build/' Makefile
%endif
%make_build VERSION=%version

%install
%make_install

%if 0%{?suse_version} != 1600
%check
%make_build lint
%endif

%files
%{_bindir}/%{name}
%{_datadir}/applications/absigami.desktop
%{_datadir}/icons/hicolor/scalable/apps/absigami.svg
%dir /usr/share/icons/hicolor
%dir /usr/share/icons/hicolor/scalable
%dir /usr/share/icons/hicolor/scalable/apps
%license LICENSE
%doc README.md

%changelog

