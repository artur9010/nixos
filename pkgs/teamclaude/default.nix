# TeamClaude: multi-account proxy for Claude Code and Codex; pools your own
# subscription/API accounts and rotates on quota.
# Packaging mirrors upstream nix/package.nix: the CLI is pure Node built-ins
# (no npm dependencies), so it runs straight off the source tree.
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  nodejs_24,
  makeWrapper,
}:

stdenvNoCC.mkDerivation {
  pname = "teamclaude";
  version = "1.1.27";

  src = fetchFromGitHub {
    owner = "KarpelesLab";
    repo = "teamclaude";
    rev = "19b871d1b901843d2d001accbfdbc9e406fd24e6"; # v1.1.27
    hash = "sha256-A0QTtl8sKE/PoI0toJVqLG89JGV3jyqnyqilVqt5/No=";
  };

  nativeBuildInputs = [ makeWrapper ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/share/teamclaude
    cp -R package.json src LICENSE $out/share/teamclaude/

    makeWrapper ${lib.getExe nodejs_24} $out/bin/teamclaude \
      --add-flags "$out/share/teamclaude/src/index.js" \
      --set-default TEAMCLAUDE_DISABLE_AUTOUPDATE 1

    runHook postInstall
  '';

  meta = {
    description = "Multi-account proxy for Claude Code and Codex: pools accounts and rotates on quota";
    homepage = "https://github.com/KarpelesLab/teamclaude";
    changelog = "https://github.com/KarpelesLab/teamclaude/releases/tag/v${"1.1.27"}";
    license = lib.licenses.mit;
    mainProgram = "teamclaude";
    platforms = nodejs_24.meta.platforms;
  };
}
