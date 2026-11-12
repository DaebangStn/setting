"""Tests for the setup CLI against a throwaway public root, private overlay and HOME."""
import os
import shutil
import subprocess
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]


def write(p: Path, text: str, mode: int | None = None) -> None:
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(textwrap.dedent(text))
    if mode is not None:
        p.chmod(mode)


class SetupCLITest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="setup-test-"))
        self.home = self.tmp / "home"
        self.home.mkdir()
        self.pub = self.tmp / "pub"
        self.priv = self.tmp / "priv"
        (self.pub).mkdir()
        shutil.copy(REPO / "setup", self.pub / "setup")
        shutil.copytree(REPO / "lib", self.pub / "lib")
        # module a: one file link, one dir link, install script writes a marker
        write(self.pub / "modules/a/module.toml", """
            name = "a"
            purpose = "test module a"
            [[link]]
            src = "files/a.conf"
            dst = "~/.config/a.conf"
            [[link]]
            src = "files/adir"
            dst = "~/.config/adir"
            ignore = ["lock.json"]
            [[secret]]
            name = "a-token"
            check = "test -f $HOME/.a-token"
            how = "put it at ~/.a-token"
            path = "~/.a-token"
        """)
        write(self.pub / "modules/a/files/a.conf", "public a\n")
        write(self.pub / "modules/a/files/adir/x.txt", "x\n")
        write(self.pub / "modules/a/install.sh", """
            . "$SETUP_ROOT/lib/common.sh"
            run touch "$HOME/a-installed"
            dry || printf '%s\\n' "$SETUP_CFG" > "$HOME/a-cfg"
        """)
        write(self.pub / "modules/a/verify.sh", """
            . "$SETUP_ROOT/lib/common.sh"
            if [ -f "$HOME/a-installed" ]; then ok "marker"; else fail "marker missing"; fi
            verify_done
        """)
        # module b: depends on a, needs gui
        write(self.pub / "modules/b/module.toml", """
            name = "b"
            purpose = "test module b"
            depends = ["a"]
            needs = ["gui"]
            [[link]]
            src = "files/b.conf"
            dst = "~/.b.conf"
        """)
        write(self.pub / "modules/b/files/b.conf", "b\n")
        # module c: install fails
        write(self.pub / "modules/c/module.toml", 'name = "c"\npurpose = "fails"\n')
        write(self.pub / "modules/c/install.sh", "exit 3\n")
        write(self.pub / "modules/d/module.toml", 'name = "d"\ndepends = ["c"]\n')
        # private overlay: replaces a.conf, adds a link and a host file
        write(self.priv / "modules/a/files/a.conf", "private a\n")
        write(self.priv / "modules/a/module.toml", """
            [[link]]
            src = "files/extra.conf"
            dst = "~/.extra.conf"
        """)
        write(self.priv / "modules/a/files/extra.conf", "extra\n")
        write(self.priv / "hosts/testhost.toml", """
            gui = false
            modules = ["b"]
            [module.a]
            items = ["one", "two"]
        """)

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def run_setup(self, *args, private=True, check=None):
        env = {k: v for k, v in os.environ.items() if not k.startswith("SETUP_")}
        env["HOME"] = str(self.home)
        cmd = [sys.executable, str(self.pub / "setup"), "--host", "testhost"]
        cmd += ["--private", str(self.priv if private else self.tmp / "nope")]
        r = subprocess.run(cmd + list(args), env=env, capture_output=True, text=True)
        if check is not None:
            self.assertEqual(r.returncode, check, r.stdout + r.stderr)
        return r

    def test_install_links_overlay_and_order(self):
        r = self.run_setup("install", check=0)
        # host file selects b; a comes first as its dependency; b is skipped (gui=false)
        self.assertLess(r.stdout.index("== a"), r.stdout.index("== b"))
        self.assertIn("needs a GUI session", r.stdout)
        conf = self.home / ".config/a.conf"
        self.assertTrue(conf.is_symlink())
        self.assertEqual(conf.read_text(), "private a\n")          # overlay wins
        self.assertEqual((self.home / ".extra.conf").read_text(), "extra\n")  # overlay adds
        self.assertTrue((self.home / ".config/adir").is_symlink())
        self.assertFalse((self.home / ".b.conf").exists())
        self.assertIn('"items": ["one", "two"]', (self.home / "a-cfg").read_text())

    def test_public_only_mode(self):
        self.run_setup("install", "a", private=False, check=0)
        self.assertEqual((self.home / ".config/a.conf").read_text(), "public a\n")
        self.assertFalse((self.home / ".extra.conf").exists())

    def test_dry_run_changes_nothing(self):
        r = self.run_setup("--dry-run", "install", "a", check=0)
        self.assertIn("would link", r.stdout)
        self.assertIn("would run: touch", r.stdout)
        self.assertEqual(list(self.home.iterdir()), [])

    def test_idempotent(self):
        self.run_setup("install", "a", check=0)
        r = self.run_setup("install", "a", check=0)
        self.assertNotIn("  +  ", r.stdout)

    def test_identical_live_file_becomes_link_differing_left_alone(self):
        write(self.home / ".extra.conf", "extra\n")          # identical
        write(self.home / ".config/a.conf", "live edit\n")   # differs
        r = self.run_setup("install", "a", check=1)
        self.assertTrue((self.home / ".extra.conf").is_symlink())
        self.assertFalse((self.home / ".config/a.conf").is_symlink())
        self.assertEqual((self.home / ".config/a.conf").read_text(), "live edit\n")
        self.assertIn("exists and differs", r.stdout)

    def test_adopt_replace_keeps_backup(self):
        write(self.home / ".config/a.conf", "live edit\n")
        self.run_setup("adopt", "a", "--replace", check=0)
        self.assertEqual((self.home / ".config/a.conf").read_text(), "private a\n")
        self.assertEqual(list((self.home / ".config").glob("a.conf.*")), [])  # not beside it
        baks = list((self.home / ".local/state/setup-backups").glob("*/.config/a.conf"))
        self.assertEqual(len(baks), 1)
        self.assertEqual(baks[0].read_text(), "live edit\n")

    def test_adopt_does_not_pull_in_dependencies(self):
        write(self.home / ".config/a.conf", "live edit\n")
        self.run_setup("adopt", "b", "--replace", check=0)   # b depends on a
        self.assertFalse((self.home / ".config/a.conf").is_symlink())
        self.assertEqual((self.home / ".config/a.conf").read_text(), "live edit\n")
        self.assertTrue((self.home / ".b.conf").is_symlink())

    def test_adopt_take_live_copies_into_repo(self):
        write(self.home / ".config/a.conf", "live edit\n")
        write(self.home / ".config/adir/x.txt", "live x\n")
        write(self.home / ".config/adir/lock.json", "{}\n")  # ignored
        self.run_setup("adopt", "a", "--take-live", check=0)
        self.assertEqual((self.priv / "modules/a/files/a.conf").read_text(), "live edit\n")
        self.assertEqual((self.pub / "modules/a/files/adir/x.txt").read_text(), "live x\n")
        self.assertFalse((self.pub / "modules/a/files/adir/lock.json").exists())
        self.assertTrue((self.home / ".config/a.conf").is_symlink())

    def test_dir_compare_ignores_listed_names(self):
        write(self.home / ".config/adir/x.txt", "x\n")
        write(self.home / ".config/adir/lock.json", "{}\n")
        self.run_setup("install", "a", check=0)
        self.assertTrue((self.home / ".config/adir").is_symlink())

    def test_failed_module_blocks_dependents_only(self):
        r = self.run_setup("install", "d", "a", check=1)
        self.assertIn("skipped: depends on incomplete c", r.stdout)
        self.assertTrue((self.home / ".config/a.conf").is_symlink())

    def test_status_and_verify(self):
        r = self.run_setup("status", "a", check=1)
        self.assertIn("missing", r.stdout)
        self.run_setup("install", "a", check=0)
        self.run_setup("status", "a", check=0)
        r = self.run_setup("verify", "a", check=0)
        self.assertIn("ok   marker", r.stdout)

    def test_plan(self):
        r = self.run_setup("plan", "a", check=0)
        self.assertRegex(r.stdout, r"a\s+missing")
        self.run_setup("install", "a", check=0)
        r = self.run_setup("plan", "a", check=0)
        self.assertRegex(r.stdout, r"a\s+installed")

    def test_secrets(self):
        r = self.run_setup("secrets", "list", "a", check=1)
        self.assertIn("MISS", r.stdout)
        write(self.home / ".a-token", "t\n")
        r = self.run_setup("secrets", "list", "a", check=0)
        self.assertIn("ok", r.stdout)

    def test_unknown_module(self):
        r = self.run_setup("install", "zzz", check=2)
        self.assertIn("unknown module", r.stderr)


class LibTest(unittest.TestCase):
    def sh(self, script, **env):
        e = dict(os.environ, SETUP_ROOT=str(REPO), **env)
        return subprocess.run(["bash", "-c", f'. "$SETUP_ROOT/lib/common.sh"; {script}'],
                              env=e, capture_output=True, text=True)

    def test_cfg(self):
        cfg = '{"apps": ["chrome", "slack"], "name": "x"}'
        self.assertEqual(self.sh('cfg_list apps', SETUP_CFG=cfg).stdout, "chrome\nslack\n")
        self.assertEqual(self.sh('cfg_get name', SETUP_CFG=cfg).stdout, "x\n")
        self.assertEqual(self.sh('cfg_get none dflt', SETUP_CFG=cfg).stdout, "dflt\n")
        self.assertEqual(self.sh('cfg_has_item apps slack && echo y', SETUP_CFG=cfg).stdout, "y\n")

    def test_managed_block_idempotent(self):
        with tempfile.TemporaryDirectory() as d:
            f, c = Path(d, "hosts"), Path(d, "block")
            f.write_text("127.0.0.1 localhost\n")  # privacy-scan: allow
            c.write_text("10.0.0.1 box\n")  # privacy-scan: allow
            self.sh(f'managed_block {f} net {c}')
            first = f.read_text()
            r = self.sh(f'managed_block {f} net {c}')
            self.assertEqual(f.read_text(), first)
            self.assertIn("=", r.stdout)
            self.assertIn("127.0.0.1 localhost", first)  # privacy-scan: allow
            self.assertIn("# >>> setup:net >>>\n10.0.0.1 box\n# <<< setup:net <<<", first)  # privacy-scan: allow

    def test_verify_exit_code(self):
        self.assertEqual(self.sh('ok a; verify_done').returncode, 0)
        self.assertEqual(self.sh('ok a; fail b; verify_done').returncode, 1)


if __name__ == "__main__":
    unittest.main()
