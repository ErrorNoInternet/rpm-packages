Name:           qtengine
Version:        0.2.4
Release:        1%{?dist}
Summary:        Qt platform theme made easy

License:        BSD-2-Clause
URL:            https://github.com/kossLAN/qtengine
Source:         %{url}/archive/%{version}/%{name}-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  cmake(KF5Config)
BuildRequires:  cmake(KF5ConfigWidgets)
BuildRequires:  cmake(KF5IconThemes)
BuildRequires:  cmake(KF6ColorScheme)
BuildRequires:  cmake(KF6Config)
BuildRequires:  cmake(KF6IconThemes)
BuildRequires:  cmake(Qt5Core)
BuildRequires:  cmake(Qt5DBus)
BuildRequires:  cmake(Qt5Gui)
BuildRequires:  cmake(Qt5QuickControls2)
BuildRequires:  cmake(Qt5Widgets)
BuildRequires:  cmake(Qt6Core)
BuildRequires:  cmake(Qt6DBus)
BuildRequires:  cmake(Qt6Gui)
BuildRequires:  cmake(Qt6QuickControls2)
BuildRequires:  cmake(Qt6Widgets)
BuildRequires:  extra-cmake-modules
BuildRequires:  gcc-c++
BuildRequires:  qt5-qtbase-private-devel
BuildRequires:  qt5-qtbase-static
BuildRequires:  qt6-qtbase-private-devel

%description
A Qt5 and Qt6 platform theme that uses the KDE color scheme format and is
configured through a single JSON file.

%prep
%autosetup -p1

%build
%cmake \
    -DCMAKE_SKIP_INSTALL_RPATH=ON \
    -DQT5_PLUGINDIR=%{_qt5_plugindir} \
    -DQT6_PLUGINDIR=%{_qt6_plugindir}
%cmake_build

%install
%cmake_install

%files
%license LICENSE
%doc README.md
%{_libdir}/libqt5engine-common.so
%{_libdir}/libqt6engine-common.so
%{_qt5_plugindir}/platformthemes/libqt5engine-plugin.so
%{_qt5_plugindir}/styles/libqt5engine-style.so
%{_qt6_plugindir}/platformthemes/libqt6engine-plugin.so
%{_qt6_plugindir}/styles/libqt6engine-style.so

%changelog
%autochangelog
