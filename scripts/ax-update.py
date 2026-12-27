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
    def __init__(self, dry_run, yes, no_service_restart, restart_service):
        self.dry_run = dry_run
        self.yes = yes
        self.no_service_restart = no_service_restart
        self.restart_service = restart_service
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
        self.log(f"Full log: {self.log_path} (also at /tmp/ax-update.log)")
        self.log("No switch was applied. Check the log for details.")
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
            raise RuntimeError(f"prefetch failed for {url}")
        return json.loads(out.strip().splitlines()[-1])["hash"]

    @staticmethod
    def sri_to_hex(sri):
        return base64.b64decode(sri.removeprefix("sha256-")).hex()

    @staticmethod
    def replace_once(text, pattern, repl, label):
        new, n = re.subn(pattern, repl, text, count=1)
        if n != 1:
            raise RuntimeError(f"pin for {label} not found to replace")
        return new

    def fetch_latest(self):
        self.log("== Checking for the latest versions ==")
        npm = self.fetch_json("https://registry.npmjs.org/@opencode/cli-linux-x64/latest")
        opencode_npm = npm["version"]
        bun_rel = self.fetch_json("https://api.github.com/repos/oven-sh/bun/releases/latest")
        bun = re.search(r"(\d+\.\d+\.\d+)", bun_rel["tag_name"]).group(1)
        cliamp_rel = self.fetch_json("https://api.github.com/repos/bjarneo/cliamp/releases/latest")
        cliamp = re.search(r"(\d+\.\d+\.\d+)", cliamp_rel["tag_name"]).group(1)
        self.log(f"OpenCode latest on npm: {opencode_npm}")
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
            self.log("WARNING: could not evaluate the llm-agents#opencode version; skipping lag check.")
            return
        self.log(f"OpenCode en llm-agents#opencode: {version}")
        if is_newer(npm_latest, version):
            self.log(f"WARNING: llm-agents#opencode ({version}) is behind npm ({npm_latest}).")
            self.log("If a plugin requires the npm version, you will have to wait for llm-agents to pick it up or go back to a manual pin.")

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
            text, r'bunVersion = "[^"]+";', f'bunVersion = "{version}";', "Bun version"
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
            "cliamp input tag",
        )
        start, end = self.cliamp_block(flake)
        block = flake[start:end]
        block = self.replace_once(block, r'version = "[^"]+";', f'version = "{version}";', "cliamp version")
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
                raise RuntimeError("could not find the end of cliampFor to apply overrideAttrs")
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
        self.log("\n== Pin diff (flake.nix, packages.nix) ==")
        self.log(out2 if out2.strip() else "(no pin changes)")

    def confirm(self):
        if self.yes:
            return True
        if not sys.stdin.isatty():
            self.log("No TTY: aborting before switch (use --yes to automate).")
            return False
        reply = input("Apply with home-manager switch? [y/N] ")
        return reply.strip().lower().startswith("y")

    def build_with_vendor_repair(self):
        attempts = 0
        while True:
            self.log("\n== home-manager build (pre-switch validation) ==")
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
            self.log(f"\ncliamp vendorHash is outdated; applying {got} via overrideAttrs and retrying…")
            flake_path.write_text(self.set_cliamp_vendor_hash(flake, got))
            self.format_nix()
            attempts += 1

    def main(self):
        self.log(f"ax-update — repo: {self.repo}")
        self.log(f"Log: {self.log_path}")
        if not (self.repo / "flake.nix").exists():
            return self.fail(f"{self.repo}/flake.nix does not exist")
        _, dirty, _ = self.run_capture(["git", "status", "--porcelain"])
        if dirty.strip():
            self.log("Uncommitted pre-existing changes (kept as-is):")
            self.log(dirty.rstrip())

        try:
            latest_opencode, latest_bun, latest_cliamp = self.fetch_latest()
            packages, flake, cur_bun, cur_cliamp = self.read_pins()
            changes = self.plan(cur_bun, cur_cliamp, latest_bun, latest_cliamp)
        except Exception as e:
            return self.fail(f"fetching versions/pins: {e}")

        self.log(f"Current pins: Bun {cur_bun}, cliamp {cur_cliamp} (OpenCode comes from llm-agents#opencode, unpinned)")
        if not changes:
            self.log("Pins are already at the latest version; only updating the flake.")
        else:
            self.log("Pin changes to apply:")
            for c in changes:
                self.log(f"  - {c}")
        self.warn_opencode_lag(latest_opencode)

        if self.dry_run:
            self.log("\n--dry-run: nothing was modified.")
            return 0

        try:
            if is_newer(latest_bun, cur_bun):
                packages = self.bump_bun(packages, latest_bun)
            if is_newer(latest_cliamp, cur_cliamp):
                flake = self.bump_cliamp_tag(flake, latest_cliamp)
        except Exception as e:
            return self.fail(f"computing hashes/applying pins: {e}")

        (self.repo / "modules/term/packages.nix").write_text(packages)
        (self.repo / "flake.nix").write_text(flake)
        self.format_nix()

        self.log("\n== nix flake update ==")
        rc, _ = self.run_stream(["nix", "flake", "update"])
        if rc != 0:
            return self.fail("nix flake update failed")

        self.warn_opencode_lag(latest_opencode)
        self.show_diff()

        if not self.confirm():
            self.log("\nAborted before switch. Changes are left in the working tree for review.")
            self.log(f"Log: {self.log_path}")
            return 1

        self.log("\n== nix flake check --no-build ==")
        rc, _ = self.run_stream(["nix", "flake", "check", "--no-build"])
        if rc != 0:
            return self.fail("nix flake check failed")

        if not self.build_with_vendor_repair():
            return self.fail("build failed (see log; possibly vendorHash or another error that cannot be repaired automatically)")

        self.log("\n== git diff --stat after repair, if any ==")
        self.run_capture(["git", "diff", "--stat"])

        self.log("\n== home-manager switch --flake .#full ==")
        rc, _ = self.run_stream(["home-manager", "switch", "--flake", ".#full"])
        if rc != 0:
            return self.fail("home-manager switch failed")

        if not self.restart_service or self.no_service_restart:
            self.log("OpenCode service not restarted; restart it manually when ready with: opencode service restart")
        else:
            self.log("\n== Restarting OpenCode service ==")
            rc, _, _ = self.run_capture(["opencode", "service", "status"])
            if rc == 0:
                rc2, _ = self.run_stream(["opencode", "service", "restart"])
                if rc2 != 0:
                    self.log("WARNING: the service restart failed; restart it manually with `opencode service restart`.")
            else:
                self.log("The OpenCode service does not appear to be running; nothing to restart.")

        self.log("\n== Installed versions ==")
        for cmd in (["opencode", "--version"], ["bun", "--version"], ["cliamp", "--version"]):
            rc, out, _ = self.run_capture(cmd)
            self.log(f"{cmd[0]}: {out.strip().splitlines()[0] if out.strip() else 'no output'}")
        self.log(f"\nax-update completed. Log: {self.log_path}")
        return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Updates the flake, the Bun/cliamp pins and applies home-manager switch. OpenCode comes from llm-agents#opencode.")
    parser.add_argument("--dry-run", action="store_true", help="only shows what would change, without touching anything")
    parser.add_argument("--yes", action="store_true", help="skip confirmation before switch")
    parser.add_argument("--no-service-restart", action="store_true", help="do not restart the OpenCode service at the end (this is the default)")
    parser.add_argument("--restart-service", action="store_true", help="restart the OpenCode service at the end (off by default; restart is manual)")
    args = parser.parse_args()
    sys.exit(AxUpdate(args.dry_run, args.yes, args.no_service_restart, args.restart_service).main())
