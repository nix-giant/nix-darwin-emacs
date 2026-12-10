self: super:
let
  mkEmacs =
    namePrefix: repoMetaFile: patches:
    { ... }@args:
    let
      repoMeta = super.lib.importJSON repoMetaFile;
      fetcher =
        if repoMeta.type == "savannah" then
          super.fetchFromSavannah
        else if repoMeta.type == "github" then
          super.fetchFromGitHub
        else
          throw "Unknown repo type ${repoMeta.type}";
    in
    builtins.foldl' (drv: fn: fn drv) super.emacs [
      (drv: drv.override ({ srcRepo = true; } // args))

      (
        drv:
        drv.overrideAttrs (old: {
          name = "${namePrefix}-${repoMeta.version}";
          inherit (repoMeta) version;
          src = fetcher (
            builtins.removeAttrs repoMeta [
              "type"
              "version"
              "branch"
            ]
          );

          postPatch = old.postPatch + ''
            substituteInPlace lisp/loadup.el \
            --replace-fail '(emacs-repository-get-version)' '"${repoMeta.rev}"' \
            --replace-fail '(emacs-repository-get-branch)' '"${repoMeta.branch}"'
          '';
        })
      )

      # filter out inapplicable patches
      (
        drv:
        drv.overrideAttrs (old: {
          patches =
            let
              inherit (super.lib) versionOlder versionAtLeast optionals;
              inapplicablePatches =
                optionals (versionAtLeast old.version "31") [
                  "fix-off-by-one-mistake-80851-CVE-2026-6861.patch"
                  "nullify-read-symbol-shorthands-around-risky-intern-calls-80574.patch"
                  "01_all_treesit-0.26.patch?id=d0f47979806d9be5a190fdb4ffa1bde439b2d616"
                  "02_all_ts-query-pred.patch?id=86190bf195b3e17108372d8ad89eb57037180dd2"
                  "CVE-2026-79992.patch"
                  "/nix/store/jm6hjlhhy87gwyx6dk659qq7krpc3liw-inhibit-lexical-cookie-warning-67916.patch"
                  "/nix/store/fll9x55c8ixljiynbpxnxrnqwncnbpm4-backport-tramp-get-connection-local-criteria-30.patch"
                ]
                ++ optionals (versionOlder "31.1" old.version) [
                  "CVE-2024-53920.patch"
                  "CVE-2026-108976.patch"
                ]
                ++ optionals (versionOlder "31.1.90" old.version) [
                  "fix-arbitrary-code-execution-in-dot-dir-locals-dot-el-handling.patch"
                  "fix-regression-after--fix-arbitrary-code-execution-in-dot-dir-locals-dot-el-handling.patch"
                ];
              isApplicable = patch: !(builtins.elem patch.name or patch inapplicablePatches);
            in
            builtins.filter isApplicable old.patches;
        })
      )

      # accept patches
      (
        drv:
        drv.overrideAttrs (old: {
          patches = old.patches ++ patches;
        })
      )

      # replace default icon
      (
        drv:
        drv.overrideAttrs (old: {
          postInstall = old.postInstall + ''
            cp ${./icons/Emacs.icns} $out/Applications/Emacs.app/Contents/Resources/Emacs.icns
          '';
        })
      )

      # make emacs package available on macOS only
      (
        drv:
        drv.overrideAttrs (old: {
          meta = old.meta // {
            platforms = super.lib.platforms.darwin;
          };
        })
      )

      # reconnect pkgs to the built emacs
      (
        drv:
        let
          result = drv.overrideAttrs (old: {
            passthru = old.passthru // {
              pkgs = self.emacsPackagesFor result;
            };
          });
        in
        result
      )
    ];
in
{
  emacs-31 = mkEmacs "emacs-31" ../repos/emacs/31.json [
    # patches from https://github.com/d12frosted/homebrew-emacs-plus
    ./patches-31/fix-ns-x-colors.patch
    ./patches-31/fix-ns-appdefined-window.patch
    ./patches-31/fix-ns-scroll-crash.patch
    ./patches-31/system-appearance.patch
    ./patches-31/round-undecorated-frame.patch
  ] { };

  emacs-30 = mkEmacs "emacs-30" ../repos/emacs/30.json [
    # patches from https://github.com/d12frosted/homebrew-emacs-plus
    ./patches-30/fix-window-role.patch
    ./patches-30/fix-ns-x-colors.patch
    ./patches-30/system-appearance.patch
    ./patches-30/round-undecorated-frame.patch
    ./patches-30/treesit-compatibility.patch
  ] { };

  emacsWithPackagesFromPackageRequires = import ../lib/package-requires.nix { pkgs = self; };
  emacsWithPackagesFromUsePackage = import ../lib/use-package.nix { pkgs = self; };
}
