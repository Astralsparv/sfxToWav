from pathlib import Path
import subprocess
import os
import sys
import shutil

# MODIFY THIS
picotron = Path("/home/sparvy/Documents/Picotron/picotron")

# Avoid editing
path = Path(__file__).parent.resolve()
sfx = Path(__file__).parent.resolve() / "0.sfx"
sfxLoc = Path(__file__).parent.resolve() / "home" / "drive" / "0.sfx"
output = Path(__file__).parent.resolve() / "home" / "drive" / "output.raw"

wavs=Path(__file__).parent.resolve() / "wav"

fn=input("Filename of output: ").strip()
while (len(fn)==0):
    fn=input("Filename of output: ").strip()

if picotron.is_file():
    output.unlink(missing_ok=True)
    os.chmod(picotron,0o755)
    print(f"Launching {picotron}")
    # copy sfx to sfxLoc
    sfxLoc.unlink(missing_ok=True)
    if (sfx.is_file()):
        shutil.copy2(sfx,sfxLoc)
    else:
        print("Place a 0.sfx in the root of this folder (with main.py)")
        sys.exit()

    subprocess.run([str(picotron), "-home", "home"], cwd=path)
    if (output.is_file()):
        print("Picotron audio capture complete")
        wavs.mkdir(exist_ok=True)
        subprocess.run([
            "ffmpeg",
            "-f", "s16le",
            "-ar", "44100",
            "-ac", "2",
            "-i", str(output),
            str(wavs) + f"/{fn}.wav"
        ], check=True)
        print("Complete.")
        output.unlink(missing_ok=True)
    else:
        print("Picotron failed to capture audio")
else:
    print(f"Failed to launch {picotron}, picotron not found.")
    sys.exit()