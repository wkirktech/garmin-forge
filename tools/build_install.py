"""Build Forge (was Bonus; the PRG keeps the name Bonus.prg so the watch replaces it, no duplicate) and copy it to the watch.

python tools/build_install.py [--no-copy]
"""
import os, shutil, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HOME = os.path.expanduser("~")
SDK = os.path.join(HOME, "AppData", "Roaming", "Garmin", "ConnectIQ", "Sdks")
JDK = r"C:\Program Files\Microsoft\jdk-17.0.21.21-hotspot\bin"
PRG = os.path.join(ROOT, "bin", "Bonus.prg")


def main():
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "make_media.py")], check=True)
    sdk = sorted(d for d in os.listdir(SDK) if "9.3.0" in d)[-1]
    env = dict(os.environ, PATH=JDK + os.pathsep + os.path.join(SDK, sdk, "bin") + os.pathsep + os.environ["PATH"],
               _JAVA_OPTIONS="-Xmx3g")
    subprocess.run(["monkeyc.bat", "-f", "monkey.jungle", "-d", "instinct3amoled45mm", "-o", PRG,
                    "-y", "developer_key.der"], check=True, cwd=ROOT, env=env, shell=True)
    print("built:", PRG, f"{os.path.getsize(PRG) / 1e3:.0f} KB")
    if "--no-copy" in sys.argv[1:]:
        return
    tmp = os.path.join(os.environ.get("TEMP", ROOT), "Bonus.prg")
    shutil.copy(PRG, tmp)
    ps = (r"$sh=New-Object -ComObject Shell.Application; $w=$sh.Namespace(17).Items()|?{$_.Name -like 'Instinct*'};"
          r"if(-not $w){'watch not connected - plug it in and run again'; exit 0};"
          r"$g=($w.GetFolder.Items()|select -First 1).GetFolder.Items()|?{$_.Name -eq 'GARMIN'};"
          r"$a=$g.GetFolder.Items()|?{$_.Name -eq 'Apps'}; $a.GetFolder.CopyHere('" + tmp + r"', 0x14); Start-Sleep 8;"
          r"'copied to the watch: unplug it to install'")
    print(subprocess.run(["powershell", "-NoProfile", "-Command", ps], capture_output=True, text=True).stdout.strip())


if __name__ == "__main__":
    main()
