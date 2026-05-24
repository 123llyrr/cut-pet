# cut-pet-appimage AUR template

This directory is a template for publishing the prebuilt AppImage package to AUR as `cut-pet-appimage`.

Before publishing:

1. Build and test `cut-pet-${pkgver}-x86_64.AppImage` locally.
2. Upload it to a versioned GitHub Release, for example `v0.1.0`.
3. Replace `REPLACE_ME` values in `PKGBUILD` with the real GitHub owner/repo and maintainer.
4. Replace the first `sha256sums_x86_64` value, currently `SKIP`, with the AppImage checksum.
5. Pick the real project license and update `license=(...)`.
6. Regenerate `.SRCINFO` with `makepkg --printsrcinfo > .SRCINFO` from this directory.
7. Build-test with `makepkg -Ccrs` in a clean environment before submitting.

Useful commands:

```bash
sha256sum cut-pet-0.1.0-x86_64.AppImage
makepkg --printsrcinfo > .SRCINFO
makepkg -Ccrs
namcap PKGBUILD cut-pet-appimage-*.pkg.tar.zst
```
