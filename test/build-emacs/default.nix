{ pkgs, ... }:
pkgs.emacsWithPackagesFromUsePackage {
  package = pkgs.emacs-31;
  config = ./config.el;
  configAsDefaultInitFile = true;
}
