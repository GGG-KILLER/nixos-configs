{ dockerTools }: {
  "eclipse-mosquitto:2.1-alpine" = dockerTools.pullImage {
    imageName = "eclipse-mosquitto";
    imageDigest = "sha256:fa12172a051310efe5bcb7a6a11b77bd5faacb82cbacd7742aa758bf024fd8e4";
    hash = "sha256-AdoQNggRBZechJUX+5s+7b+t+tL+uio2GcPIiHKXwXg=";
    finalImageName = "eclipse-mosquitto";
    finalImageTag = "2.1-alpine";
  };
  "redis:latest" = dockerTools.pullImage {
    imageName = "redis";
    imageDigest = "sha256:56a1737794e36c3ebe8a4544a8ab421af3ab1a6488fb2238aec228c404933fed";
    hash = "sha256-HukGMMfbY19j8kz6jL+vBHI0LtqQ2KPtSttCRYbx/QY=";
    finalImageName = "redis";
    finalImageTag = "latest";
  };
  "evazion/iqdb:latest" = dockerTools.pullImage {
    imageName = "evazion/iqdb";
    imageDigest = "sha256:3441fbe7b7e15da95624611c49821e457615bb5428cd9e08cb391a547c979622";
    hash = "sha256-eaLNlNBR3GEXI950QtcGzEj8hca+G/6XeUFwNLRIix8=";
    finalImageName = "evazion/iqdb";
    finalImageTag = "latest";
  };
  "gggdotdev/netprobesharp:dev" = dockerTools.pullImage {
    imageName = "gggdotdev/netprobesharp";
    imageDigest = "sha256:559615274832db5aa9d46cacac0699ace5792b540db6b0e0cd648020463ee406";
    hash = "sha256-6lEi7JpoVfwzAntrLY6kqwQQefOqA8+v67AElvrvnAU=";
    finalImageName = "gggdotdev/netprobesharp";
    finalImageTag = "dev";
  };
  "jlesage/jdownloader-2:latest" = dockerTools.pullImage {
    imageName = "jlesage/jdownloader-2";
    imageDigest = "sha256:deb1f5519e5434d2d22d87f5c91044986b302d2cfb86846d7e72b2ad4def4ea3";
    hash = "sha256-cewp0WAJsLRXR2fEmaNLaU8SJhx/OWIwXlqS6HMVeR8=";
    finalImageName = "jlesage/jdownloader-2";
    finalImageTag = "latest";
  };
  "klausmeyer/docker-registry-browser:latest" = dockerTools.pullImage {
    imageName = "klausmeyer/docker-registry-browser";
    imageDigest = "sha256:9a05300b13a43510524359beae2c2cb30796226d088a0125ecf1b8581f121ff9";
    hash = "sha256-rI1m8jyYg9ShiU3z879vG0h7QJ0STP9XjYtOBWxYGic=";
    finalImageName = "klausmeyer/docker-registry-browser";
    finalImageTag = "latest";
  };
  "zer0tonin/mikochi:latest" = dockerTools.pullImage {
    imageName = "zer0tonin/mikochi";
    imageDigest = "sha256:a36218f808908b290db7ed925a55eb970bf126b43d5deb8e600781ded3bc76e1";
    hash = "sha256-VrRPte0PozOTt7/cjfMJoZWZh49PU0CfU5F4ajdwdZk=";
    finalImageName = "zer0tonin/mikochi";
    finalImageTag = "latest";
  };
  "ghcr.io/danbooru/autotagger:latest" = dockerTools.pullImage {
    imageName = "ghcr.io/danbooru/autotagger";
    imageDigest = "sha256:9f0fa42bf0036b209c52b4ee5d9b79bdd5f0988a7d8143c71318506921a0fe8a";
    hash = "sha256-zROn3e+Sj8xUJ7k4g0FBXLodi1eclyNM3XL9tHyL6AU=";
    finalImageName = "ghcr.io/danbooru/autotagger";
    finalImageTag = "latest";
  };
  "ghcr.io/danbooru/danbooru:master" = dockerTools.pullImage {
    imageName = "ghcr.io/danbooru/danbooru";
    imageDigest = "sha256:75f8a4adc97f70cc86a0e9ee267eb8e42c2e7ab21fbd10af53c6a18bc3f15951";
    hash = "sha256-Vjva7yKM3yIw9WDNBSbUHAbvOiBfDv0BXvP/2ojSuFY=";
    finalImageName = "ghcr.io/danbooru/danbooru";
    finalImageTag = "master";
  };
  "ghcr.io/home-assistant/home-assistant:stable" = dockerTools.pullImage {
    imageName = "ghcr.io/home-assistant/home-assistant";
    imageDigest = "sha256:c9919da0a62f34530d1c640e15c4ec145e86360e22c30d6c55fb59304824f6b6";
    hash = "sha256-I/X2CFkJe8VOGC7Q3j1jwsHuP7pwKrvUs6pnl+ykSyw=";
    finalImageName = "ghcr.io/home-assistant/home-assistant";
    finalImageTag = "stable";
  };
  "ghcr.io/koenkk/zigbee2mqtt:latest" = dockerTools.pullImage {
    imageName = "ghcr.io/koenkk/zigbee2mqtt";
    imageDigest = "sha256:c8148d9f81561af71078b4d74515911748366c32ca6e8a722923b6d2e53ec76a";
    hash = "sha256-42iXsmZuYUaWet6wB4QV3u8pLi7CBUTeKxCl5XKjFZc=";
    finalImageName = "ghcr.io/koenkk/zigbee2mqtt";
    finalImageTag = "latest";
  };
  "ghcr.io/thephaseless/byparr:latest" = dockerTools.pullImage {
    imageName = "ghcr.io/thephaseless/byparr";
    imageDigest = "sha256:c66fa161187b8fa527bfad7eefa2647ea1c553f77df68cbffd6fe83366d1787b";
    hash = "sha256-4KaEN8j980eA11EO8YGzM4ZHTRXxR+rR4CpO7cJLHtY=";
    finalImageName = "ghcr.io/thephaseless/byparr";
    finalImageTag = "latest";
  };
}
