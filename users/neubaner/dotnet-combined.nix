{ pkgs }:
with pkgs.dotnetCorePackages;
combinePackages [
  sdk_8_0
  sdk_10_0
]
