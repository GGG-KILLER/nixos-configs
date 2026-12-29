{ self, ... }:
{
  imports = with self.nixosModules; [
    base-profile
    server-ports
    server-services
  ];
}
