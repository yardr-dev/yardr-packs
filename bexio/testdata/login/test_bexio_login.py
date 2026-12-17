"""Tests for bexio-login, short of its browser flow: what it refuses before it
asks anything, the scopes it asks for, and what it says when the token
endpoint refuses it. The endpoint is a stand-in on 127.0.0.1.

Run by the pack's test: python3 -m unittest discover -s testdata/login -p 'test_*.py'
"""

import contextlib
import http.server
import importlib.machinery
import importlib.util
import io
import os
import re
import subprocess
import sys
import tempfile
import threading
import unittest
import unittest.mock

PACK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
LOGIN = os.path.join(PACK, "bexio-login")


def load_login(extra=""):
    loader = importlib.machinery.SourceFileLoader("bexio_login", LOGIN)
    mod = importlib.util.module_from_spec(importlib.util.spec_from_loader("bexio_login", loader))
    with unittest.mock.patch.dict(os.environ, {"BEXIO_EXTRA_SCOPES": extra}):
        loader.exec_module(mod)
    return mod


def setup_scopes():
    """The scopes SETUP.md step 2 lists: the names that lead each bullet."""
    with open(os.path.join(PACK, "SETUP.md"), encoding="utf-8") as f:
        step = f.read().split("\n2. **The scopes.**")[1].split("\n3. **")[0]
    leads = re.findall(r"^   - (`[a-z_]+`(?: and `[a-z_]+`)*)", step, re.M)
    return [s for lead in leads for s in re.findall(r"`([a-z_]+)`", lead)]


class Echo(http.server.BaseHTTPRequestHandler):
    """Refuses every request with what was submitted in its error body."""

    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"]))
        self.send_response(401)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


class LoginTest(unittest.TestCase):
    def refused(self, account, code, words, **env):
        with tempfile.TemporaryDirectory(prefix="bl-") as home:
            got = subprocess.run([sys.executable, LOGIN, account], stdin=subprocess.DEVNULL, capture_output=True,
                                 text=True, timeout=30, env=dict(env, PATH="/usr/bin:/bin", HOME=home))
            self.assertFalse(os.path.exists(os.path.join(home, ".config")), "a refusal should write no login")
        self.assertEqual((got.returncode, got.stdout), (code, ""), got.stderr)
        self.assertIn(words, got.stderr)

    def test_bad_account_is_refused(self):
        for account in ["../../etc/passwd", "two words", "", "a" * 65]:
            with self.subTest(account=account):
                self.refused(account, 1, "is not a valid account name")

    def test_bad_extra_scope_is_refused(self):
        for extra in ["contact_show Bad-Scope", "a&b=c", "x" * 41]:
            with self.subTest(extra=extra):
                self.refused("example", 2, "is not a scope name", BEXIO_EXTRA_SCOPES=extra)

    def test_scopes(self):
        wanted = setup_scopes()
        self.assertIn("offline_access", wanted)
        self.assertEqual(sorted(load_login().SCOPES.split()), sorted(wanted))
        # An extra scope is added once, and one asked for anyway not again.
        extra = load_login("article_show task_show").SCOPES.split()
        self.assertEqual(sorted(extra), sorted(wanted + ["article_show"]))

    def test_error_body_is_kept_out(self):
        srv = http.server.HTTPServer(("127.0.0.1", 0), Echo)
        threading.Thread(target=srv.serve_forever, kwargs={"poll_interval": 0.05}, daemon=True).start()
        self.addCleanup(srv.server_close)
        self.addCleanup(srv.shutdown)
        err = io.StringIO()
        with contextlib.redirect_stderr(err), self.assertRaises(SystemExit) as cm:
            load_login().post_form("http://127.0.0.1:%d/token" % srv.server_address[1],
                                   {"client_secret": "csecret", "code": "one-time"})
        self.assertEqual(cm.exception.code, 1)
        self.assertIn("answered HTTP 401", err.getvalue())
        self.assertNotIn("csecret", err.getvalue())
        self.assertNotIn("one-time", err.getvalue())

    def test_callback_error_is_not_echoed(self):
        login = load_login()
        # Error details come from the browser callback and could contain
        # terminal control sequences. The program records only refusal.
        self.assertTrue(login.callback_refused({"error": ["denied\x1b[2J"]}))
        self.assertFalse(login.callback_refused({"code": ["authorization-code"]}))


if __name__ == "__main__":
    unittest.main()
