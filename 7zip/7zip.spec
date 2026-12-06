%global debug_package %{nil}

Name:           7zip
Version:        26.06
Release:        %autorelease
Summary:        The official 7-Zip console version for Linux

License:        LGPL-2.1-or-later AND BSD-3-Clause
URL:            https://7-zip.org
Source0:        https://github.com/ip7z/7zip/releases/download/%{version}/7z%(v='%{version}'; echo "${v//.}")-src.tar.xz

BuildRequires:  gcc
BuildRequires:  gcc-c++
BuildRequires:  make

%description
A file archiver with a high compression ratio.

%prep
tar xvf %{SOURCE0}

%build
pushd CPP/7zip/Bundles/Alone2
%make_build -f ../../cmpl_gcc.mak CFLAGS_WARN_WALL="-Wall -Wextra" DISABLE_RAR_COMPRESS=1

%install
install -Dpm755 CPP/7zip/Bundles/Alone2/b/g/7zz %{buildroot}%{_bindir}/7zz

%files
%license DOC/copying.txt DOC/License.txt
%doc DOC/readme.txt
%{_bindir}/7zz

%changelog
%autochangelog
