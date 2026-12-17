"""Tests for bexio-mint against a fake OAuth token endpoint on 127.0.0.1:0.

Run by the pack's test: python3 -m unittest discover -s testdata/mint -p 'test_*.py'
No real bexio call is made.
"""

import calendar
import fcntl
import http.server
import importlib.machinery
import importlib.util
import json
import os
import shutil
import socket
import stat
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import unittest.mock
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
MINT = os.path.join(HERE, "..", "..", "bexio-mint")


def load_mint():
    loader = importlib.machinery.SourceFileLoader("bexio_mint", MINT)
    spec = importlib.util.spec_from_loader("bexio_mint", loader)
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    return mod


class BrokenIPv6:
    """The socket module as the mint sees it on a machine with an IPv6 route
    but no IPv6 connectivity: every name resolves to two AAAA addresses
    before its A address, and a connect to an AAAA address hangs until its
    timeout. Addresses in `black` hang the same way. A hang sleeps, or with
    a clock moves that clock on instead."""

    def __init__(self, black=(), clock=None):
        self.black = set(black)
        self.clock = clock
        self.tried = []  # (address, timeout) per connect

    def __getattr__(self, name):
        return getattr(socket, name)

    def getaddrinfo(self, host, port, family=0, kind=0, *rest):
        return [(socket.AF_INET6, socket.SOCK_STREAM, 6, "", ("2001:db8::1", port, 0, 0)),
                (socket.AF_INET6, socket.SOCK_STREAM, 6, "", ("2001:db8::2", port, 0, 0)),
                (socket.AF_INET, socket.SOCK_STREAM, 6, "", ("127.0.0.1", port))]

    def socket(self, family, kind, proto=0):
        net = self

        class Hanging:
            def settimeout(self, t):
                self.t = t

            def connect(self, addr):
                net.tried.append((addr[0], self.t))
                if net.clock:
                    net.clock.now += self.t
                else:
                    time.sleep(self.t)
                raise socket.timeout("timed out")

            def close(self):
                pass

        if family == socket.AF_INET6:
            return Hanging()
        if self.black:
            return Hanging()

        class Recorded(socket.socket):
            def connect(self, addr):
                net.tried.append((addr[0], self.gettimeout()))
                return super().connect(addr)

        return Recorded(family, kind, proto)


class Clock:
    """The time module with a monotonic clock that moves only when told."""

    now = 1000.0

    def __getattr__(self, name):
        return getattr(time, name)

    def monotonic(self):
        return self.now


class FakeBexio:
    """A token endpoint that rotates refresh tokens and refuses a used one."""

    def __init__(self, delay=0.0):
        self.lock = threading.Lock()
        self.valid = {"rt-0"}
        self.n = 0
        self.delay = delay
        self.error_description = "Token is not active"
        self.requests = []
        fake = self

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_POST(self):
                form = urllib.parse.parse_qs(self.rfile.read(int(self.headers["Content-Length"])).decode())
                form = {k: v[0] for k, v in form.items()}
                time.sleep(fake.delay)
                with fake.lock:
                    fake.requests.append(form)
                    if form.get("client_id") != "cid" or form.get("client_secret") != "csecret":
                        return self._json(401, {"error": "invalid_client"})
                    if form.get("grant_type") != "refresh_token" or form.get("refresh_token") not in fake.valid:
                        return self._json(400, {"error": "invalid_grant", "error_description": fake.error_description})
                    fake.valid.discard(form["refresh_token"])
                    fake.n += 1
                    new = "rt-%d" % fake.n
                    fake.valid.add(new)
                    self._json(200, {"access_token": "at-%d" % fake.n, "expires_in": 3600,
                                     "refresh_token": new, "token_type": "Bearer"})

            def _json(self, status, obj):
                body = json.dumps(obj).encode()
                self.send_response(status)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *args):
                pass

        self.srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.url = "http://127.0.0.1:%d/realms/bexio/protocol/openid-connect/token" % self.srv.server_address[1]
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()

    def close(self):
        self.srv.shutdown()
        self.srv.server_close()


class MintTest(unittest.TestCase):
    def setUp(self):
        self.home = tempfile.mkdtemp(prefix="bm-")
        self.dir = os.path.join(self.home, ".config", "bexio-mint")
        self.path = os.path.join(self.dir, "example.json")
        self.fake = FakeBexio()

    def tearDown(self):
        self.fake.close()
        shutil.rmtree(self.home)

    def login(self, **over):
        os.makedirs(self.dir, mode=0o700)
        data = {"account": "example", "client_id": "cid", "client_secret": "csecret",
                "refresh_token": "rt-0", "token_endpoint": self.fake.url}
        data.update(over)
        with open(self.path, "w") as f:
            json.dump(data, f)
        os.chmod(self.path, 0o600)

    def run_mint(self, stdin=None, wait=True):
        if stdin is None:
            stdin = json.dumps({"inputs": {"BEXIO_ACCOUNT": "example"}, "scope": "read"})
        # The yard's mint environment, and nothing else.
        env = {"PATH": "/usr/bin:/bin", "HOME": self.home, "USER": "u", "LOGNAME": "u",
               "YARDR_SOURCE_BASE": "https://api.bexio.com"}
        p = subprocess.Popen([sys.executable, MINT], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                             stderr=subprocess.PIPE, env=env, cwd=self.home, text=True)
        p.stdin.write(stdin)
        p.stdin.close()
        if not wait:
            return p
        out, err = p.stdout.read(), p.stderr.read()
        p.wait(timeout=30)
        p.stdout.close()
        p.stderr.close()
        return p.returncode, out, err

    def stored(self):
        with open(self.path) as f:
            return json.load(f)

    def assertNoSecrets(self, *texts):
        for t in texts:
            for s in ("csecret", "rt-0", "rt-1", "rt-2"):
                self.assertNotIn(s, t)

    def test_contract(self):
        self.login()
        before = time.time()
        code, out, err = self.run_mint()
        self.assertEqual(code, 0, err)
        self.assertEqual(err, "")
        lines = out.strip().splitlines()
        self.assertEqual(len(lines), 1)
        ans = json.loads(lines[0])
        self.assertEqual(set(ans), {"token", "expires_at"})
        self.assertEqual(ans["token"], "at-1")
        exp = calendar.timegm(time.strptime(ans["expires_at"], "%Y-%m-%dT%H:%M:%SZ"))
        self.assertAlmostEqual(exp, before + 3600, delta=10)
        self.assertNoSecrets(out, err)
        sent = self.fake.requests[0]
        self.assertEqual(sent["grant_type"], "refresh_token")
        self.assertEqual(sent["refresh_token"], "rt-0")

    def test_rotation_written(self):
        self.login()
        ino = os.stat(self.path).st_ino
        code, _, err = self.run_mint()
        self.assertEqual(code, 0, err)
        data = self.stored()
        self.assertEqual(data["refresh_token"], "rt-1")
        self.assertEqual(data["client_secret"], "csecret")
        self.assertEqual(data["token_endpoint"], self.fake.url)
        st = os.stat(self.path)
        self.assertEqual(stat.S_IMODE(st.st_mode), 0o600)
        self.assertNotEqual(st.st_ino, ino, "the file should be replaced by rename, not rewritten in place")
        self.assertEqual([f for f in os.listdir(self.dir) if ".tmp." in f], [])
        # The next mint uses the rotated token; the old one is dead at the fake.
        code, out, err = self.run_mint()
        self.assertEqual(code, 0, err)
        self.assertEqual(json.loads(out)["token"], "at-2")
        self.assertEqual(self.stored()["refresh_token"], "rt-2")

    def test_missing_login(self):
        code, out, err = self.run_mint()
        self.assertEqual(code, 1)
        self.assertEqual(out, "")
        self.assertIn("bexio-login example", err)
        self.assertEqual(self.fake.requests, [])

    def test_missing_input(self):
        self.login()
        for stdin in ("not json", json.dumps({"inputs": {}}), json.dumps({"scope": "read"}),
                      json.dumps({"inputs": {"BEXIO_ACCOUNT": "../../etc/passwd"}})):
            code, out, err = self.run_mint(stdin)
            self.assertEqual(code, 1, stdin)
            self.assertEqual(out, "")
            self.assertTrue(err.startswith("bexio-mint: "), err)
        self.assertEqual(self.fake.requests, [])

    def test_revoked_login(self):
        self.login(refresh_token="rt-dead")
        self.fake.error_description = "csecret rt-dead"
        code, out, err = self.run_mint()
        self.assertEqual(code, 1)
        self.assertEqual(out, "")
        self.assertIn("bexio-login example", err)
        self.assertNotIn("csecret", err)
        self.assertNotIn("rt-dead", err)
        self.assertNoSecrets(err)
        self.assertEqual(self.stored()["refresh_token"], "rt-dead")

    def test_refuses_plain_http_elsewhere(self):
        self.login(token_endpoint="http://example.com/token")
        code, out, err = self.run_mint()
        self.assertEqual(code, 1)
        self.assertIn("not https", err)
        self.assertEqual(self.fake.requests, [])

    def test_lock_waits(self):
        self.login()
        fd = os.open(os.path.join(self.dir, "example.lock"), os.O_RDWR | os.O_CREAT, 0o600)
        fcntl.flock(fd, fcntl.LOCK_EX)
        try:
            p = self.run_mint(wait=False)
            time.sleep(0.7)
            self.assertIsNone(p.poll(), "the mint should wait for the lock")
            self.assertEqual(self.fake.requests, [])
        finally:
            fcntl.flock(fd, fcntl.LOCK_UN)
            os.close(fd)
        out = p.stdout.read()
        p.wait(timeout=30)
        p.stdout.close()
        p.stderr.close()
        self.assertEqual(p.returncode, 0)
        self.assertEqual(json.loads(out)["token"], "at-1")

    def test_racing_mints(self):
        # Each refresh takes a while, so the mints overlap; without the lock
        # the second would send the already-rotated rt-0 and be refused.
        self.fake.delay = 0.3
        self.login()
        procs = [self.run_mint(wait=False) for _ in range(4)]
        tokens = []
        for p in procs:
            out, err = p.stdout.read(), p.stderr.read()
            p.wait(timeout=30)
            p.stdout.close()
            p.stderr.close()
            self.assertEqual(p.returncode, 0, err)
            tokens.append(json.loads(out)["token"])
        self.assertEqual(sorted(tokens), ["at-1", "at-2", "at-3", "at-4"])
        self.assertEqual(self.stored()["refresh_token"], "rt-4")
        self.assertEqual([r["refresh_token"] for r in self.fake.requests], ["rt-0", "rt-1", "rt-2", "rt-3"])

    def mint_in_process(self, mod):
        raw = json.dumps({"inputs": {"BEXIO_ACCOUNT": "example"}, "scope": "read"})
        with unittest.mock.patch.dict(os.environ, {"HOME": self.home}):
            return mod.mint(raw)

    def test_broken_ipv6(self):
        # localhost passes the endpoint check; the stand-in resolves it to
        # two dead AAAA addresses first, as getaddrinfo does on such a Mac.
        self.login(token_endpoint=self.fake.url.replace("127.0.0.1", "localhost"))
        mod = load_mint()
        net = BrokenIPv6()
        with unittest.mock.patch.object(mod, "socket", net):
            out = self.mint_in_process(mod)
        self.assertEqual(out["token"], "at-1")
        self.assertEqual([a for a, _ in net.tried], ["127.0.0.1"])
        self.assertLessEqual(net.tried[0][1], mod.CONNECT_TIMEOUT_SECONDS)
        self.assertEqual(self.stored()["refresh_token"], "rt-1")

    def test_connect_bounded(self):
        # Every address hangs: each gets the short connect timeout in turn,
        # IPv4 first, and none runs past the deadline.
        mod = load_mint()
        clock = Clock()
        net = BrokenIPv6(black={"127.0.0.1"}, clock=clock)
        with unittest.mock.patch.object(mod, "socket", net), unittest.mock.patch.object(mod, "time", clock):
            with self.assertRaises(socket.timeout):
                mod.connect(("bexio.example", 443), clock.now + 7.5)
        self.assertEqual(net.tried, [("127.0.0.1", 3), ("2001:db8::1", 3), ("2001:db8::2", 1.5)])
        self.assertEqual(clock.now, 1007.5)

    def test_lock_wait_bounded(self):
        # Waiting for the lock leaves the call its reserve of the deadline.
        self.login()
        mod = load_mint()
        mod.DEADLINE_SECONDS = 2
        mod.HTTP_RESERVE_SECONDS = 1
        fd = os.open(os.path.join(self.dir, "example.lock"), os.O_RDWR | os.O_CREAT, 0o600)
        fcntl.flock(fd, fcntl.LOCK_EX)
        try:
            started = time.monotonic()
            with self.assertRaises(mod.Refused) as cm:
                self.mint_in_process(mod)
            waited = time.monotonic() - started
        finally:
            fcntl.flock(fd, fcntl.LOCK_UN)
            os.close(fd)
        self.assertIn("holds the lock", str(cm.exception))
        self.assertGreaterEqual(waited, 1)
        self.assertLess(waited, 2)
        self.assertEqual(self.fake.requests, [])


if __name__ == "__main__":
    unittest.main()
