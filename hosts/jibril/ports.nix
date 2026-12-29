# Fixed ports of this server. Dynamic ports are declared by each service
# through `ggg.portRegistry.dynamic` (see modules/server/ports.nix).
{
  ggg.portRegistry.fixed = {
    # NOTE: Cannot be a dynamic port since it has an external dependency.
    dns = 53;
    http = 80;
    https = 443;
    dns-over-tls = 853;

    # NOTE: Cannot be a dynamic port since it has an external dependency.
    postgres = 5432;

    # RESERVED: Games (60000-60999)

    # NOTE: Needs to be a fixed port since we can't statically configure this through nix
    mqtt = 61001;

    # Tang's conventional/default port.
    tang = 7654;
  };
}
