# Daily age-encrypted snapshots of Vaultwarden and Headscale state on denriken.
#
# Plaintext SQLite `.backup` copies and server keys are staged in a 0700 tmpfs
# RuntimeDirectory (/run/denriken-backup) and piped directly through zstd + age
# into /var/backup/denriken/denriken-<UTC>.tar.zst.age (mode 0640, root:users).
# No private key lives on denriken; the laptop pulls these bundles daily into
# ~/Documents/Backups/denriken (replicated by Syncthing).
#
# Trigger manually on denriken:
#   sudo systemctl start denriken-backup.service
#
# Decrypt and inspect on nixos:
#   age -d -i <(ssh-to-age -private-key -i ~/.ssh/id_ed25519_personal) \
#     ~/Documents/Backups/denriken/denriken-<UTC>.tar.zst.age | tar --zstd -tvf -
{ pkgs, ... }:
let
  # Derived from ~/.ssh/id_ed25519_personal.pub (same recipient as .sops.yaml).
  ageRecipient = "age1q6c9tyazszpanl0n5ptfculfand6ffn405xps6llrrgakl7k03nsjj62lv";
  exportDir = "/var/backup/denriken";
  retentionDays = 14;
in
{
  # Required on the remote side when the laptop pulls bundles over `rsync`.
  environment.systemPackages = [ pkgs.rsync ];

  systemd.tmpfiles.rules = [
    "d ${exportDir} 0750 root users -"
  ];

  systemd.services.denriken-backup = {
    description = "Create age-encrypted snapshot of Vaultwarden and Headscale";
    path = with pkgs; [
      age
      coreutils
      findutils
      gnutar
      rsync
      sqlite
      zstd
    ];
    serviceConfig = {
      Type = "oneshot";
      UMask = "0077";
      RuntimeDirectory = "denriken-backup";
      RuntimeDirectoryMode = "0700";
      ExecStart = pkgs.writeShellScript "denriken-backup" ''
        set -euo pipefail

        stage="$RUNTIME_DIRECTORY/stage"
        mkdir -p "$stage/vaultwarden" "$stage/headscale"

        if [ -d /var/lib/vaultwarden ]; then
          if [ -f /var/lib/vaultwarden/db.sqlite3 ]; then
            sqlite3 /var/lib/vaultwarden/db.sqlite3 \
              ".timeout 5000" \
              ".backup '$stage/vaultwarden/db.sqlite3'"
          fi
          rsync -a \
            --exclude='db.sqlite3*' \
            --exclude='icon_cache' \
            --exclude='tmp' \
            /var/lib/vaultwarden/ "$stage/vaultwarden/"
        fi

        if [ -d /var/lib/headscale ]; then
          if [ -f /var/lib/headscale/db.sqlite ]; then
            sqlite3 /var/lib/headscale/db.sqlite \
              ".timeout 5000" \
              ".backup '$stage/headscale/db.sqlite'"
          fi
          rsync -a \
            --exclude='db.sqlite*' \
            --exclude='*.sock' \
            /var/lib/headscale/ "$stage/headscale/"
        fi

        ts="$(date -u +%Y%m%dT%H%M%SZ)"
        tmp_out="${exportDir}/.denriken-$ts.tar.zst.age.tmp"
        final_out="${exportDir}/denriken-$ts.tar.zst.age"

        tar -C "$stage" -cf - . \
          | zstd -q -T0 \
          | age -r "${ageRecipient}" -o "$tmp_out"

        chown root:users "$tmp_out"
        chmod 0640 "$tmp_out"
        mv "$tmp_out" "$final_out"

        find "${exportDir}" -maxdepth 1 -type f \
          -name 'denriken-*.tar.zst.age' \
          -mtime +${toString retentionDays} -delete
      '';
    };
  };

  systemd.timers.denriken-backup = {
    description = "Daily age-encrypted snapshot of Vaultwarden and Headscale";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "02:30";
      Persistent = true;
      RandomizedDelaySec = "10m";
    };
  };
}
