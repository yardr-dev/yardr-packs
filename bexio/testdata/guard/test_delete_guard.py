"""The guard of timesheet_delete, run as the yard runs a build: the params on
stdin, BEXIO_TOKEN and YARDR_SOURCE_BASE in the environment. A stand-in
bexio on 127.0.0.1 answers the three reads; the guard prints {} only for the
logged-in user's own entry that is open or in progress, and refuses every
other.

The stand-in's statuses are one of two accounts', whose ids differ:
statuses-3-done.json, one account's answer (3 is done, 4 invoiced), and
statuses-3-invoiced.json, the same statuses ordered as another account's,
where 3 is invoiced."""
import http.server
import json
import os
import subprocess
import threading
import unittest

HERE = os.path.dirname(__file__)
KEY = "lib.model.monitoring_status."
GUARD = os.path.join(HERE, "..", "..", "bexio-timesheet-delete-guard")
TOKEN = "tok-guard-test"



def statuses_where(name):
    with open(os.path.join(HERE, "statuses-%s.json" % name)) as f:
        return json.load(f)


THREE_IS_INVOICED = statuses_where("3-invoiced")
THREE_IS_DONE = statuses_where("3-done")

# What the stand-in answers: the logged-in user is 7, and each entry id
# below has an owner and a status. 404 is any other entry. Entry 10s is the
# user's own in status s, as a number; 106 has it as a string.
ME = {"id": 7, "firstname": "Example"}
ENTRIES = {
    "101": {"id": 101, "user_id": 7, "status_id": 1},
    "102": {"id": 102, "user_id": 7, "status_id": 2},
    "103": {"id": 103, "user_id": 7, "status_id": 3},
    "104": {"id": 104, "user_id": 7, "status_id": 4},
    "105": {"id": 105, "user_id": 7, "status_id": 5},
    "106": {"id": 106, "user_id": 7, "status_id": "3"},
    "107": {"id": 107, "user_id": 7, "status_id": None},
    "108": {"id": 108, "user_id": 7},
    "109": {"id": 109, "user_id": 7, "status_id": "1 or 2"},
    "201": {"id": 201, "user_id": 8, "status_id": 1},
}


class Standin(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.server.seen.append((self.command, self.path, self.headers.get("Authorization")))
        if self.headers.get("Authorization") != "Bearer " + TOKEN:
            return self.answer(401, {"error_code": 401})
        if self.path == "/3.0/users/me":
            if self.server.me_status != 200:
                return self.answer(self.server.me_status, {"error_code": self.server.me_status})
            return self.answer(200, ME)
        if self.path == "/2.0/timesheet_status":
            if self.server.statuses_status != 200:
                return self.answer(self.server.statuses_status, {"error_code": self.server.statuses_status})
            return self.answer(200, self.server.statuses)
        prefix = "/2.0/timesheet/"
        if self.path.startswith(prefix) and self.path[len(prefix):] in ENTRIES:
            return self.answer(200, ENTRIES[self.path[len(prefix):]])
        return self.answer(404, {"error_code": 404, "message": "Not found"})

    def do_DELETE(self):
        self.server.seen.append((self.command, self.path, self.headers.get("Authorization")))
        self.answer(405, {})

    def answer(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


class DeleteGuardTest(unittest.TestCase):
    def setUp(self):
        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Standin)
        self.server.seen = []
        self.server.me_status = 200
        self.server.statuses = THREE_IS_DONE
        self.server.statuses_status = 200
        threading.Thread(target=self.server.serve_forever, kwargs={"poll_interval": 0.05}, daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)

    def guard(self, entry_id):
        env = {
            "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
            "BEXIO_TOKEN": TOKEN,
            "YARDR_SOURCE_BASE": "http://127.0.0.1:%d" % self.server.server_address[1],
        }
        return subprocess.run([GUARD], input=json.dumps({"params": {"id": entry_id}}),
                              capture_output=True, text=True, env=env, timeout=30)

    def refused(self, entry_id, words):
        got = self.guard(entry_id)
        self.assertNotEqual(got.returncode, 0)
        self.assertEqual(got.stdout, "")
        self.assertEqual(got.stderr.strip(), "bexio-timesheet-delete-guard: " + words)
        self.assertNotIn(TOKEN, got.stderr)
        return got

    def allowed(self, entry_id):
        got = self.guard(entry_id)
        self.assertEqual(got.returncode, 0, got.stderr)
        self.assertEqual(json.loads(got.stdout), {})
        return got

    def test_own_open_entry_may_go(self):
        self.allowed("101")
        # The three reads went with the token, and the guard deleted nothing
        # itself.
        self.assertEqual(self.server.seen, [
            ("GET", "/3.0/users/me", "Bearer " + TOKEN),
            ("GET", "/2.0/timesheet/101", "Bearer " + TOKEN),
            ("GET", "/2.0/timesheet_status", "Bearer " + TOKEN),
        ])
        refusal = "entry {} has status_id {} ({}): only an open or in-progress entry is deleted here"
        for statuses, open_ids, refused in [
            (THREE_IS_INVOICED, ["101", "102"], [
                ("103", 3, "type_invoiced"), ("106", 3, "type_invoiced"),
                ("104", 4, "type_done"), ("105", 5, "type_closed")]),
            (THREE_IS_DONE, ["101", "102"], [
                ("103", 3, "type_done"), ("106", 3, "type_done"),
                ("104", 4, "type_invoiced"), ("105", 5, "type_closed")]),
        ]:
            self.server.statuses = statuses
            with self.subTest(statuses=[s["name"] for s in statuses]):
                for entry_id in open_ids:
                    self.allowed(entry_id)
                for entry_id, status, key in refused:
                    self.refused(entry_id, refusal.format(entry_id, status, KEY + key))

        # Missing, duplicate, unknown and malformed status records all fail closed.
        self.server.statuses = THREE_IS_INVOICED[:3]
        self.refused("104", "entry 104 has status_id 4, which the account's statuses do not name once: whether it is billed is unknown, so it is not deleted here")
        # Named twice is no better than not at all.
        self.server.statuses = THREE_IS_INVOICED + [{"id": 1, "translation_key": KEY + "type_invoiced"}]
        self.refused("101", "entry 101 has status_id 1, which the account's statuses do not name once: whether it is billed is unknown, so it is not deleted here")
        self.server.statuses = [
            {"id": 1, "name": "Offen"},
            {"id": 2, "name": "In Arbeit", "translation_key": None},
            {"id": 3, "name": "Neu", "translation_key": KEY + "type_new"},
            {"id": 4, "name": "Offen", "translation_key": "Type Open"},
            {"id": 5, "name": "Offen", "translation_key": "type_open"},
        ]
        for entry_id in ["101", "102"]:
            self.refused(entry_id, "entry {} has status_id {}, which has no translation_key: whether it is billed is unknown, so it is not deleted here".format(entry_id, entry_id[-1]))
        self.refused("103", "entry 103 has status_id 3 (lib.model.monitoring_status.type_new): only an open or in-progress entry is deleted here")
        self.refused("104", "entry 104 has status_id 4, whose translation_key is unknown here: only an open or in-progress entry is deleted here")
        # The key is matched whole: without bexio's prefix it is another key.
        self.refused("105", "entry 105 has status_id 5 (type_open): only an open or in-progress entry is deleted here")
        self.server.statuses_status = 500
        self.refused("101", "the entry statuses could not be read: bexio answered 500")
        self.server.statuses_status = 200
        self.server.statuses = {"1": KEY + "type_open"}
        self.refused("101", "the entry statuses could not be read: the answer is no array")

    def test_entry_with_unknown_status_is_refused(self):
        words = "entry {} has no status_id: whether it is billed is unknown, so it is not deleted here"
        self.refused("107", words.format(107))
        self.refused("108", words.format(108))
        self.refused("109", "entry 109 has a status_id that is no number: whether it is billed is unknown, so it is not deleted here")

    def test_another_users_entry_is_refused(self):
        for statuses in [THREE_IS_INVOICED, THREE_IS_DONE]:
            self.server.statuses = statuses
            self.refused("201", "entry 201 is not the logged-in user's (user 7): only one's own entry is deleted here")

    def test_missing_entry_is_refused(self):
        self.refused("999", "entry 999 could not be read: bexio answered 404")

    def test_unread_user_is_refused(self):
        self.server.me_status = 401
        self.refused("101", "the logged-in user could not be read: bexio answered 401")

    def test_id_that_is_no_number_asks_nothing(self):
        self.refused("1/../me", "id is no entry number")
        self.refused("0101", "id is no entry number")
        self.assertEqual(self.server.seen, [])


if __name__ == "__main__":
    unittest.main()
