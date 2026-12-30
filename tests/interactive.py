#!/usr/bin/env python3
"""Exercise the real ZLE widgets through a pseudo-terminal."""
import os
import pty
import select
import shlex
import signal
import tempfile
import time
from pathlib import Path

root = Path(__file__).resolve().parent.parent
with tempfile.TemporaryDirectory(prefix="tree-zle-") as tmp:
    work = Path(tmp).resolve()
    (work / "carpeta").mkdir()
    (work / "otraCarpeta").mkdir()
    (work / "Proyectos" / "Otra Carpeta").mkdir(parents=True)
    (work / "settings.json").write_text('{"enableUpdateCheck":false}')
    pid, fd = pty.fork()
    if pid == 0:
        os.chdir(work)
        os.environ["TERM"] = "xterm"
        os.environ["ZSH_TREE_AUTOSUGGEST_SETTINGS_FILE"] = str(work / "settings.json")
        os.environ["ZSH_TREE_AUTOSUGGEST_REJECTED_COMMANDS_FILE"] = str(work / "rejected")
        os.execvp("zsh", ["zsh", "-f", "-i"])

    log = bytearray()
    def receive(seconds=0.6):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            ready, _, _ = select.select([fd], [], [], max(0, end - time.monotonic()))
            if ready:
                try:
                    data = os.read(fd, 65536)
                except OSError:
                    break
                if not data:
                    break
                log.extend(data)
    def send(data):
        os.write(fd, data.encode())
        receive()
    def require(marker):
        if marker.encode() not in log:
            raise AssertionError(f"Missing {marker!r} in terminal output:\n{log.decode(errors='replace')}")
    try:
        receive()
        # Keep the default typed-text row, which protects Enter from accidental acceptance.
        send(f"source {shlex.quote(str(root / 'tree_autosuggestions.plugin.zsh'))}; PROMPT='READY> '\n")
        send("cd peta")
        send("\x1b[B")  # Down: select the first suggestion after the typed-text row.
        send("\x1b[B")  # Down: select the next suggestion.
        send("\x1b[A")  # Up: return to the first suggestion.
        send("\x1b[C")  # Right: accept
        send("\n")
        send("print -r -- RESULT:$PWD\n")
        require(f"RESULT:{work}/carpeta")
        send("cd ..\n\n")
        send("cd PROY/Otra\\ C")
        send("\t")  # Tab: collect completions
        send("\x1b[B")  # Select a completion after the typed-text row.
        send("\x1b[C")
        send("\n")
        send("print -r -- NESTED:$PWD\n")
        require(f"NESTED:{work}/Proyectos/Otra Carpeta")
        send("cd ../..\n\n")
        send("cd peta")
        send("\x1b")  # Escape closes suggestions, preserving the input.
        send("\x15")  # Ctrl-U clears the line.
        send("print -r -- CANCELLED\n")
        require("CANCELLED")
        print("Interactive ZLE tests passed.")
    finally:
        try:
            os.kill(pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        os.close(fd)
        os.waitpid(pid, 0)
