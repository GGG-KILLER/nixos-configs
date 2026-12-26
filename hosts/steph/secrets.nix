{ ... }:
{
  age.secrets = {
    "backup.env".file = ../../secrets/backup/restic-b2.env.age;
    "backup.key".file = ../../secrets/backup/restic-steph-pass.age;
    nix-github-token = {
      file = ../../secrets/steph/nix-github-token.age;
      owner = "ggg";
      group = "wheel";
    };
  };
}
