{
  lib,
  writeShellApplication,
  bubblewrap,
  passt,
  util-linux,
  coreutils,
}:
writeShellApplication {
  name = "sandbox-game";
  runtimeInputs = [
    bubblewrap
    passt
    util-linux
    coreutils
  ];
  text = builtins.readFile ./sandbox-game.sh;

  meta = {
    description = "Run (Steam) games inside a bubblewrap sandbox with a blanked home directory (LLM-written, unreviewed)";
    longDescription = ''
      WARNING: this script was written entirely by an LLM (the only human input
      was the initial idea) and has not been properly reviewed by someone who
      understands how bwrap works. Do not rely on it as a security boundary.
    '';
    mainProgram = "sandbox-game";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
}
