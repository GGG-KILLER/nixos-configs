{ ... }:
{
  age.secrets = {
    "glorp.env".file = ../../secrets/jibril/glorp.env.age;
    "netprobesharp.env".file = ../../secrets/jibril/netprobesharp.env.age;

    "backup.env".file = ../../secrets/backup/restic-b2.env.age;
    "backup.key".file = ../../secrets/backup/restic-jibril-pass.age;

    grafana_secret_key = {
      file = ../../secrets/jibril/grafana/secret_key.age;
      owner = "grafana";
    };
  };
}
