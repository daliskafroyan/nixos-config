{ pkgs }:

# RSCode (VS Code rebuilt in Rust, https://github.com/rokartur/rscode) from the
# upstream AppImage. Bump version and hash together; the release page lists
# the SHA-256 of every asset.
let
  version = "1.151.0.4";
  src = pkgs.fetchurl {
    url = "https://github.com/rokartur/rscode/releases/download/v${version}/RSCode-${version}-linux-x64.AppImage";
    hash = "sha256-wpjPgZBvfEyQe7Su3ylozko2+H2HOThdyTSzb6YgSRI=";
  };
  contents = pkgs.appimageTools.extract { pname = "rscode"; inherit version src; };
in
pkgs.appimageTools.wrapType2 {
  pname = "rscode";
  inherit version src;
  # The AppImage loads WebKitGTK 4.1, GTK 3, OpenSSL 3 and SQLite from the system.
  extraPkgs = p: [ p.webkitgtk_4_1 p.gtk3 p.openssl p.sqlite p.libsecret p.xdg-utils ];
  extraInstallCommands = ''
    for f in ${contents}/*.desktop; do
      install -Dm444 "$f" "$out/share/applications/rscode.desktop"
    done
    sed -i 's|^Exec=.*|Exec=rscode %F|' "$out/share/applications/rscode.desktop" 2>/dev/null || true
  '';
}
