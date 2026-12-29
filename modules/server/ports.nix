# Port Registry
#
# Central place where all ports used by a server (including containers and
# ports only used internally) are registered.
#
# - `ggg.portRegistry.fixed`: ports that must never change (external
#   dependencies, conventional ports, ...). Declare why next to each one.
# - `ggg.portRegistry.dynamic`: names that get a port assigned automatically.
#   Service modules append their own names to it.
# - `ggg.ports`: the resulting name -> port mapping that consumers read.
#
# Dynamic names are sorted before being assigned, so the result does not depend
# on module import order. Adding or removing a service can still renumber the
# others, so anything that needs a stable port must be registered as fixed.
{ config, lib, ... }:
let
  cfg = config.ggg.portRegistry;

  inherit (lib)
    attrNames
    attrValues
    concatStringsSep
    elem
    filter
    genList
    length
    listToAttrs
    mkOption
    nameValuePair
    sort
    take
    types
    unique
    zipListsWith
    ;

  fixedValues = attrValues cfg.fixed;
  dynamicNames = sort (a: b: a < b) cfg.dynamic;

  # Enough candidates that, even if every fixed port were inside the range, we
  # would still have `length dynamicNames` of them left over.
  candidates = genList (i: cfg.range.from + i) (length dynamicNames + length fixedValues);
  freePorts = take (length dynamicNames) (filter (p: !(elem p fixedValues)) candidates);

  dynamicPorts = listToAttrs (zipListsWith nameValuePair dynamicNames freePorts);

  duplicates = names: filter (n: length (filter (m: m == n) names) > 1) (unique names);
in
{
  options.ggg.portRegistry = {
    fixed = mkOption {
      description = "Ports that must stay the same (e.g. external dependencies).";
      type = with types; attrsOf port;
      default = { };
    };
    dynamic = mkOption {
      description = ''
        Names of services that get a port assigned automatically. Every name
        must be declared exactly once.
      '';
      type = with types; listOf singleLineStr;
      default = [ ];
    };
    range = {
      from = mkOption {
        description = "First port that may be assigned dynamically.";
        type = types.port;
        default = 1024;
      };
      to = mkOption {
        description = "Last port that may be assigned dynamically.";
        type = types.port;
        default = 59999;
      };
    };
  };

  options.ggg.ports = mkOption {
    internal = true;
    readOnly = true;
    description = "Ports of services used in this server (fixed and dynamic).";
    type = with types; attrsOf port;
  };

  config = {
    ggg.ports = cfg.fixed // dynamicPorts;

    assertions = [
      {
        assertion = duplicates cfg.dynamic == [ ];
        message = "ggg.portRegistry.dynamic: names declared more than once: ${concatStringsSep ", " (duplicates cfg.dynamic)}";
      }
      {
        assertion = filter (n: cfg.fixed ? ${n}) cfg.dynamic == [ ];
        message = "ggg.portRegistry: names both fixed and dynamic: ${
          concatStringsSep ", " (filter (n: cfg.fixed ? ${n}) cfg.dynamic)
        }";
      }
      {
        assertion = duplicates fixedValues == [ ];
        message = "ggg.portRegistry.fixed: port numbers used more than once: ${
          concatStringsSep ", " (
            map (
              p: "${toString p} (${concatStringsSep "/" (filter (n: cfg.fixed.${n} == p) (attrNames cfg.fixed))})"
            ) (duplicates fixedValues)
          )
        }";
      }
      {
        assertion = length dynamicNames == 0 || lib.last freePorts <= cfg.range.to;
        message = "ggg.portRegistry: ${toString (length dynamicNames)} dynamic ports do not fit in ${toString cfg.range.from}-${toString cfg.range.to} (${toString (length freePorts)} free ports).";
      }
    ];

    environment.etc."ggg-ports.json".text = builtins.toJSON config.ggg.ports;
  };
}
