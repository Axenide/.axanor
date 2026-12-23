#!/usr/bin/env python3
import argparse
import base64
import json
import re
import shutil
import subprocess
import sys
import urllib.request
from datetime import datetime
from pathlib import Path


def version_tuple(v):
    parts = []
    for piece in v.lstrip("v").split("."):
        digits = re.match(r"\d+", piece)
        parts.append(int(digits.group()) if digits else 0)
    return tuple(parts)


def is_newer(latest, current):
    a = version_tuple(latest)
    b = version_tuple(current)
    n = max(len(a), len(b))
    a += (0,) * (n - len(a))
    b += (0,) * (n - len(b))
    return a > b


class AxUpdate:
    def __init__(self, dry_run, yes, no_service_restart):
        self.dry_run = dry_run
        self.yes = yes
        self.no_service_restart = no_service_restart
        stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
        self.log_path = Path(f"/tmp/ax-update-{stamp}.log")
        self.log_path.touch()
        try:
            latest_link = Path("/tmp/ax-update.log")
            if latest_link.is_symlink() or latest_link.exists():
                latest_link.unlink()
            latest_link.symlink_to(self.log_path.name)
        except OSError:
            pass
        self.repo = self.resolve_repo()

    @staticmethod
    def resolve_repo():
        link = Path.home() / ".config/home-manager"
        if link.exists():
            return link.resolve()
        return Path.home() / ".axanor"

    def log(self, msg=""):
        print(msg, flush=True)
        with self.log_path.open("a") as f:
            f.write(msg + "\n")

    def fail(self, msg):
        self.log(f"\nERROR: {msg}")
        self.log(f"Log completo: {self.log_path} (también en /tmp/ax-update.log)")
        self.log("No se aplicó ningún switch. Revisa el log para depurar.")
        return 1

    def run_stream(self, cmd, cwd=None):
        self.log(f"$ {' '.join(cmd)}")
        proc = subprocess.Popen(
            cmd,
            cwd=cwd or self.repo,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
        )
        output = []
        for line in proc.stdout:
            print(line, end="", flush=True)
            with self.log_path.open("a") as f:
                f.write(line)
            output.append(line)
        proc.wait()
        return proc.returncode, "".join(output)

    def run_capture(self, cmd, cwd=None):
        self.log(f"$ {' '.join(cmd)}")
        proc = subprocess.run(
            cmd,
            cwd=cwd or self.repo,
            capture_output=True,
            text=True,
        )
        if proc.stdout:
            self.log(proc.stdout.rstrip())
        if proc.returncode != 0 and proc.stderr:
            self.log(proc.stderr.rstrip())
        return proc.returncode, proc.stdout, proc.stderr

    @staticmethod
    def fetch_json(url):
        req = urllib.request.Request(
            url,
            headers={"User-Agent": "ax-update", "Accept": "application/json"},
        )
        with urllib.request.urlopen(req, timeout=30) as resp:
            return json.loads(resp.read().decode())

    def prefetch_hash(self, url):
        rc, out, _ = self.run_capture(["nix", "store", "prefetch-file", "--json", url])
        if rc != 0:
            raise RuntimeError(f"prefetch falló para {url}")
        return json.loads(out.strip().splitlines()[-1])["hash"]

    @staticmethod
    def sri_to_hex(sri):
        return base64.b64decode(sri.removeprefix("sha256-")).hex()

    @staticmethod
    def replace_once(text, pattern, repl, label):
        new, n = re.subn(pattern, repl, text, count=1)
        if n != 1:
            raise RuntimeError(f"no se encontró el pin de {label} para reemplazar")
        return new

    def fetch_latest(self):
        self.log("== Consultando versiones más recientes ==")
        npm = self.fetch_json("https://registry.npmjs.org/@opencode/cli-linux-x64/latest")
        opencode_npm = npm["version"]
        bun_rel = self.fetch_json("https://api.github.com/repos/oven-sh/bun/releases/latest")
        bun = re.search(r"(\d+\.\d+\.\d+)", bun_rel["tag_name"]).group(1)
        cliamp_rel = self.fetch_json("https://api.github.com/repos/bjarneo/cliamp/releases/latest")
        cliamp = re.search(r"(\d+\.\d+\.\d+)", cliamp_rel["tag_name"]).group(1)
        self.log(f"OpenCode latest en npm: {opencode_npm}")
        self.log(f"Bun latest:             {bun}")
        self.log(f"cliamp latest:          {cliamp}")
        return opencode_npm, bun, cliamp

    def warn_opencode_lag(self, npm_latest):
        expr = (
            "let f = builtins.getFlake "
            + json.dumps(str(self.repo))
            + "; in f.inputs.llm-agents.packages.${builtins.currentSystem}.opencode.version"
        )
        rc, out, _ = self.run_capture(["nix", "eval", "--impure", "--raw", "--expr", expr])
        version = out.strip()
        if rc != 0 or not version:
            self.log("AVISO: no se pudo evaluar la versión de llm-agents#opencode; se omite la comprobación de lag.")
            return
        self.log(f"OpenCode en llm-agents#opencode: {version}")
        if is_newer(npm_latest, version):
            self.log(f"AVISO: llm-agents#opencode ({version}) va por detrás de npm ({npm_latest}).")
            self.log("Si un plugin exige la versión de npm, habrá que esperar a que llm-agents la incorpore o volver al pin manual.")

    def read_pins(self):
        packages = (self.repo / "modules/term/packages.nix").read_text()
        flake = (self.repo / "flake.nix").read_text()
        cur_bun = re.search(r'bunVersion = "([^"]+)";', packages).group(1)
        tag = re.search(r"github:bjarneo/cliamp/(v[\d.]+)", flake).group(1)
        return packages, flake, cur_bun, tag.lstrip("v")

    @staticmethod
    def plan(cur_bun, cur_cliamp, latest_bun, latest_cliamp):
        changes = []
        if is_newer(latest_bun, cur_bun):
            changes.append(f"Bun {cur_bun} -> {latest_bun}")
        if is_newer(latest_cliamp, cur_cliamp):
            changes.append(f"cliamp {cur_cliamp} -> {latest_cliamp}")
        return changes

    def bump_bun(self, text, version):
        text = self.replace_once(
            text, r'bunVersion = "[^"]+";', f'bunVersion = "{version}";', "Bun versión"
        )
        sri_x64 = self.prefetch_hash(
            f"https://github.com/oven-sh/bun/releases/download/bun-v{version}/bun-linux-x64.zip"
        )
        sri_arm = self.prefetch_hash(
            f"https://github.com/oven-sh/bun/releases/download/bun-v{version}/bun-linux-aarch64.zip"
        )
        text = self.replace_once(
            text,
            r'(bun-linux-x64\.zip";\s+sha256 = ")[0-9a-f]+(")',
            rf"\g<1>{self.sri_to_hex(sri_x64)}\g<2>",
            "Bun sha256 x86_64",
        )
        text = self.replace_once(
            text,
            r'(bun-linux-aarch64\.zip";\s+sha256 = ")[0-9a-f]+(")',
            rf"\g<1>{self.sri_to_hex(sri_arm)}\g<2>",
            "Bun sha256 aarch64",
        )
        return text

    @staticmethod
    def cliamp_block(flake):
        start = flake.index("cliampFor = system:")
        end = flake.index("axworkerFor", start)
        return start, end

    def bump_cliamp_tag(self, flake, version):
        flake = self.replace_once(
            flake,
            r"github:bjarneo/cliamp/v[\d.]+",
            f"github:bjarneo/cliamp/v{version}",
            "cliamp tag del input",
        )
        start, end = self.cliamp_block(flake)
        block = flake[start:end]
        block = self.replace_once(block, r'version = "[^"]+";', f'version = "{version}";', "cliamp versión")
        return flake[:start] + block + flake[end:]

    def set_cliamp_vendor_hash(self, flake, vendor_hash):
        start, end = self.cliamp_block(flake)
        block = flake[start:end]
        if "vendorHash" in block:
            block = self.replace_once(
                block, r'vendorHash = "[^"]+";', f'vendorHash = "{vendor_hash}";', "cliamp vendorHash"
            )
        else:
            block = block.replace("pkgs.callPackage", "(pkgs.callPackage", 1)
            idx = block.rfind("};")
            if idx == -1:
                raise RuntimeError("no se encontró el cierre de cliampFor para aplicar overrideAttrs")
            block = (
                block[:idx]
                + '}).overrideAttrs (_: {\n'
                + f'        vendorHash = "{vendor_hash}";\n'
                + "      });"
                + block[idx + 2 :]
            )
        return flake[:start] + block + flake[end:]

    def current_cliamp_vendor_hash(self, flake):
        start, end = self.cliamp_block(flake)
        block = flake[start:end]
        m = re.search(r'vendorHash = "(sha256-[^"]+)";', block)
        return m.group(1) if m else None

    def format_nix(self):
        if shutil.which("alejandra"):
            self.run_capture(
                ["alejandra", "flake.nix", "modules/term/packages.nix"], cwd=self.repo
            )

    def show_diff(self):
        self.run_capture(["git", "diff", "--stat"])
        rc, out2, _ = self.run_capture(["git", "diff", "--", "flake.nix", "modules/term/packages.nix"])
        self.log("\n== Diff de pins (flake.nix, packages.nix) ==")
        self.log(out2 if out2.strip() else "(sin cambios en pins)")

    def confirm(self):
        if self.yes:
            return True
        if not sys.stdin.isatty():
            self.log("Sin TTY: abortando antes del switch (usa --yes para automatizar).")
            return False
        reply = input("¿Aplicar con home-manager switch? [y/N] ")
        return reply.strip().lower().startswith("y")

    def build_with_vendor_repair(self):
        attempts = 0
        while True:
            self.log("\n== home-manager build (validación previa al switch) ==")
            rc, output = self.run_stream(["home-manager", "build", "--flake", ".#full"])
            if rc == 0:
                return True
            if attempts >= 2:
                return False
            m = re.search(r"got:\s*(sha256-[A-Za-z0-9+/=]+)", output)
            if not m:
                return False
            got = m.group(1)
            flake_path = self.repo / "flake.nix"
            flake = flake_path.read_text()
            if self.current_cliamp_vendor_hash(flake) == got:
                return False
            self.log(f"\nvendorHash de cliamp desactualizado; aplicando {got} vía overrideAttrs y reintentando…")
            flake_path.write_text(self.set_cliamp_vendor_hash(flake, got))
            self.format_nix()
            attempts += 1

    def main(self):
        self.log(f"ax-update — repo: {self.repo}")
        self.log(f"Log: {self.log_path}")
        if not (self.repo / "flake.nix").exists():
            return self.fail(f"no existe {self.repo}/flake.nix")
        _, dirty, _ = self.run_capture(["git", "status", "--porcelain"])
        if dirty.strip():
            self.log("Cambios previos sin commitear (se conservan):")
            self.log(dirty.rstrip())

        try:
            latest_opencode, latest_bun, latest_cliamp = self.fetch_latest()
            packages, flake, cur_bun, cur_cliamp = self.read_pins()
            changes = self.plan(cur_bun, cur_cliamp, latest_bun, latest_cliamp)
        except Exception as e:
            return self.fail(f"consultando versiones/pins: {e}")

        self.log(f"Pines actuales: Bun {cur_bun}, cliamp {cur_cliamp} (OpenCode viene de llm-agents#opencode, sin pin)")
        if not changes:
            self.log("Pins ya están en la última versión; solo se actualiza el flake.")
        else:
            self.log("Cambios de pins a aplicar:")
            for c in changes:
                self.log(f"  - {c}")
        self.warn_opencode_lag(latest_opencode)

        if self.dry_run:
            self.log("\n--dry-run: no se modificó nada.")
            return 0

        try:
            if is_newer(latest_bun, cur_bun):
                packages = self.bump_bun(packages, latest_bun)
            if is_newer(latest_cliamp, cur_cliamp):
                flake = self.bump_cliamp_tag(flake, latest_cliamp)
        except Exception as e:
            return self.fail(f"calculando hashes/aplicando pines: {e}")

        (self.repo / "modules/term/packages.nix").write_text(packages)
        (self.repo / "flake.nix").write_text(flake)
        self.format_nix()

        self.log("\n== nix flake update ==")
        rc, _ = self.run_stream(["nix", "flake", "update"])
        if rc != 0:
            return self.fail("nix flake update falló")

        self.warn_opencode_lag(latest_opencode)
        self.show_diff()

        if not self.confirm():
            self.log("\nAbortado antes del switch. Los cambios quedan en el árbol de trabajo para revisarlos.")
            self.log(f"Log: {self.log_path}")
            return 1

        self.log("\n== nix flake check --no-build ==")
        rc, _ = self.run_stream(["nix", "flake", "check", "--no-build"])
        if rc != 0:
            return self.fail("nix flake check falló")

        if not self.build_with_vendor_repair():
            return self.fail("el build falló (ver log; posible vendorHash u otro error no reparable automáticamente)")

        self.log("\n== git diff --stat tras la reparación, si la hubo ==")
        self.run_capture(["git", "diff", "--stat"])

        self.log("\n== home-manager switch --flake .#full ==")
        rc, _ = self.run_stream(["home-manager", "switch", "--flake", ".#full"])
        if rc != 0:
            return self.fail("home-manager switch falló")

        if self.no_service_restart:
            self.log("Omitido el reinicio del servicio de OpenCode (--no-service-restart).")
        else:
            self.log("\n== Reiniciando servicio de OpenCode ==")
            rc, _, _ = self.run_capture(["opencode", "service", "status"])
            if rc == 0:
                rc2, _ = self.run_stream(["opencode", "service", "restart"])
                if rc2 != 0:
                    self.log("AVISO: el reinicio del servicio falló; reinícialo manualmente con `opencode service restart`.")
            else:
                self.log("El servicio de OpenCode no parece estar corriendo; nada que reiniciar.")

        self.log("\n== Versiones instaladas ==")
        for cmd in (["opencode", "--version"], ["bun", "--version"], ["cliamp", "--version"]):
            rc, out, _ = self.run_capture(cmd)
            self.log(f"{cmd[0]}: {out.strip().splitlines()[0] if out.strip() else 'sin salida'}")
        self.log(f"\nax-update completado. Log: {self.log_path}")
        return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Actualiza el flake, los pins de Bun/cliamp y aplica home-manager switch. OpenCode viene de llm-agents#opencode.")
    parser.add_argument("--dry-run", action="store_true", help="solo muestra qué cambiaría, sin tocar nada")
    parser.add_argument("--yes", action="store_true", help="omite la confirmación antes del switch")
    parser.add_argument("--no-service-restart", action="store_true", help="no reinicia el servicio de OpenCode al final")
    args = parser.parse_args()
    sys.exit(AxUpdate(args.dry_run, args.yes, args.no_service_restart).main())
