# Maintainer: Chris McGimpsey-Jones <chrisjones.unixmen@gmail.com>
# Contributor: Greg White <gwhite@kupulau.com>

pkgname=h-navigator
pkgver=7.0.0sp1
pkgrel=1
pkgdesc='A highly modified, privacy-hardened service runtime and web browser for GNU Operating System / H-Linux, built on Brave Origin (nightly).'
codename=aaron
arch=(x86_64)
url='https://www.freedompublishersunion.net/h-linux.html'
license=('MPL2')
depends=('x86_64-vendor' 'gcc' 'clang' 'ccache' 'gtk3' 'fakeroot' 'dpkg' 'nss' 'alsa-lib' 'libxss' 'ttf-font' 'bc' 'nullfsvfs-dkms' 'dust')
optdepends=('cups: Printer support'
            'mesa: Hardware accelerated rendering'
            'mesa-amber: Alternate hardware accelerated rendering'
            'libglvnd: Support multiple different OpenGL drivers at any given time'
            'libgnome-keyring: gnome keyring support')
            # adwaita-amoled-main > $HOME/.themes/    ## for appropriate UI detection
provides=("${pkgname}")
conflicts=('brave-nightly-bin')
replaces=('brave-nightly-bin')
source=("$pkgname.sh")
options=(!strip)
source_x86_64=("https://github.com/brave/brave-browser/releases/download/v1.103.33/brave-browser-nightly_1.103.33_amd64.deb")
sha512sums=('SKIP')
sha512sums_x86_64=('SKIP')

prepare() {
  mkdir -p h-navigator
  tar xf data.tar.xz -C h-navigator
  # Delete unneeded cron job <<< an Arch/CachyOS leftover
  rm -rf h-navigator/opt/brave.com/brave-nightly/cron
  # Change Brave > H Navigator .desktop
  mv h-navigator/usr/share/applications/brave-browser-nightly.desktop h-navigator/usr/share/applications/h-navigator.desktop
  # Use our script to launch (allows overriding flags, sets up data dir) <<< an Arch/CachyOS leftover
  sed -i "s/\/usr\/bin\/brave-browser-nightly/\/usr\/bin\/h-navigator/g" h-navigator/usr/share/applications/h-navigator.desktop
  # Change brave.com inside dir string > hlinux
  mv h-navigator/opt/brave.com h-navigator/opt/hlinux
}

package() {
    cp -a --reflink=auto h-navigator/opt "$pkgdir/opt"
    cp -a --reflink=auto h-navigator/usr "$pkgdir/usr"
    
    install -Dm0755 "$pkgname.sh" "$pkgdir/usr/bin/h-navigator"
    install -Dm0644 "h-navigator/opt/hlinux/brave-nightly/product_logo_128_nightly.png" "$pkgdir/usr/share/pixmaps/brave-browser-nightly.png"
    install -Dm0664 -t "$pkgdir/usr/share/licenses/$pkgname" "h-navigator/opt/hlinux/brave-nightly/LICENSE"
    # allow firejail users to get the suid sandbox working <<< an Arch/CachyOS leftover
    chmod 4755 "$pkgdir/opt/hlinux/brave-nightly/chrome-sandbox"
}
