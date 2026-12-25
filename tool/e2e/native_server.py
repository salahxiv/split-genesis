"""The local server without Docker: PostgreSQL from the system, plus the
official builds of PostgREST and Supabase Auth. For machines that cannot run
`supabase start`, like the iOS runners of GitHub. No Realtime.

  python3 tool/e2e/native_server.py FOLDER     prints URL and key, runs until killed

Needs macOS on ARM and the PostgreSQL programs in PATH.
"""
import base64, hashlib, hmac, http.client, json, os, pathlib, signal, subprocess, sys, time
import urllib.error, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

REPO = pathlib.Path(__file__).resolve().parents[2]
PORT = int(os.environ.get("PORT", 55321))
AUTH, REST, DB = PORT + 4, PORT + 5, PORT + 111
SECRET = "only-for-local-tests-0123456789abcdef0123456789"
PROGRAMS = {
    "auth": (
        "https://github.com/supabase/auth/releases/download/v2.200.0/auth-v2.200.0-darwin-arm64.tar.gz",
        "efd84a45ee53120da82cc469773c1cedd19c315dc4d271d57033b15b12b17a83",
    ),
    "postgrest": (
        "https://github.com/PostgREST/postgrest/releases/download/v16.8/postgrest-v16.8-macos-aarch64.tar.xz",
        "44d414776e6f3f2ee0082557e7bfbc63fbebe258431a6de6a71d4d010033bcad",
    ),
}
# What Supabase prepares before the first migration runs.
ROLES = """
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create role authenticator login noinherit;
create role supabase_auth_admin login createrole;
grant anon, authenticated, service_role to authenticator;
alter role supabase_auth_admin set search_path = auth;
create schema auth authorization supabase_auth_admin;
grant usage on schema auth to anon, authenticated;
grant create on database postgres to supabase_auth_admin;
create extension pgcrypto;
create extension "uuid-ossp";
grant usage on schema public to anon, authenticated;
alter default privileges in schema public grant all on tables to anon, authenticated;
alter default privileges in schema public grant all on functions to anon, authenticated;
create publication supabase_realtime;
"""


def key(role):
    part = lambda b: base64.urlsafe_b64encode(b).rstrip(b"=")
    head = part(json.dumps({"alg": "HS256", "typ": "JWT"}).encode())
    body = part(json.dumps({"role": role, "iss": "local", "iat": 1700000000, "exp": 2000000000}).encode())
    seal = hmac.new(SECRET.encode(), head + b"." + body, hashlib.sha256).digest()
    return b".".join([head, body, part(seal)]).decode()


def fetch(name, folder):
    url, expected = PROGRAMS[name]
    target = folder / name
    if not target.exists():
        archive = folder / url.rsplit("/", 1)[1]
        urllib.request.urlretrieve(url, archive)
        if hashlib.sha256(archive.read_bytes()).hexdigest() != expected:
            sys.exit(f"{archive.name} is not the expected file")
        target.mkdir()
        subprocess.run(["tar", "-xf", archive, "-C", target], check=True)
    return target / name


class Entrance(BaseHTTPRequestHandler):
    """One address for both services, like on Supabase."""

    protocol_version = "HTTP/1.1"

    def answer(self):
        port = {"/auth/v1": AUTH, "/rest/v1": REST}.get(self.path[:8])
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        status, headers, data = 404, [], b""
        if port:
            skip = ("host", "connection", "content-length", "transfer-encoding")
            c = http.client.HTTPConnection("127.0.0.1", port, timeout=30)
            sent = {k: v for k, v in self.headers.items() if k.lower() not in skip}
            c.request(self.command, self.path[8:] or "/", body, sent)
            r = c.getresponse()
            status, data = r.status, r.read()
            headers = [h for h in r.getheaders() if h[0].lower() not in skip]
            c.close()
        self.send_response(status)
        for h in headers:
            self.send_header(*h)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    do_GET = do_POST = do_PUT = do_PATCH = do_DELETE = do_OPTIONS = answer

    def log_message(self, *_):
        pass


def reachable(url):
    for _ in range(120):
        try:
            return urllib.request.urlopen(url, timeout=1)
        except urllib.error.HTTPError:
            return
        except OSError:
            time.sleep(0.25)
    sys.exit(f"no answer: {url}")


def main():
    folder = pathlib.Path(sys.argv[1]).resolve()
    folder.mkdir(parents=True, exist_ok=True)
    auth, rest = fetch("auth", folder), fetch("postgrest", folder)
    data = folder / "data"
    if data.exists():
        sys.exit(f"{data} exists already, start with a new folder")
    log = open(folder / "server.log", "w")
    run = lambda *cmd, **more: subprocess.run(cmd, check=True, stdout=log, stderr=log, **more)
    run("initdb", "-D", data, "-U", "postgres", "-A", "trust", "-E", "UTF8")
    running = []
    # A normal end, so that everything started here is stopped again.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    try:
        run("pg_ctl", "-D", data, "-w", "-o", f"-p {DB} -c listen_addresses=127.0.0.1 -k ''", "start")
        psql = ["psql", "-qX", "-v", "ON_ERROR_STOP=1", "-h", "127.0.0.1", "-p", str(DB), "-U", "postgres"]
        run(*psql, "-c", ROLES)
        env = os.environ | {
            "GOTRUE_DB_DRIVER": "postgres",
            "DATABASE_URL": f"postgres://supabase_auth_admin@127.0.0.1:{DB}/postgres?sslmode=disable",
            "GOTRUE_API_HOST": "127.0.0.1",
            "PORT": str(AUTH),
            "API_EXTERNAL_URL": f"http://127.0.0.1:{PORT}/auth/v1",
            "GOTRUE_SITE_URL": "http://127.0.0.1",
            "GOTRUE_JWT_SECRET": SECRET,
            "GOTRUE_JWT_AUD": "authenticated",
            "GOTRUE_JWT_DEFAULT_GROUP_NAME": "authenticated",
            "GOTRUE_EXTERNAL_ANONYMOUS_USERS_ENABLED": "true",
            "GOTRUE_EXTERNAL_EMAIL_ENABLED": "false",
            "GOTRUE_RATE_LIMIT_ANONYMOUS_USERS": "10000",
            "GOTRUE_RATE_LIMIT_TOKEN_REFRESH": "10000",
        }
        run(auth, "migrate", env=env, cwd=auth.parent)
        for migration in sorted((REPO / "supabase/migrations").glob("*.sql")):
            run(*psql, "-1", "-f", migration)
        start = lambda *cmd, **more: running.append(subprocess.Popen(cmd, stdout=log, stderr=log, **more))
        start(auth, "serve", env=env, cwd=auth.parent)
        start(rest, env=os.environ | {
            "PGRST_DB_URI": f"postgres://authenticator@127.0.0.1:{DB}/postgres",
            "PGRST_DB_SCHEMAS": "public",
            "PGRST_DB_ANON_ROLE": "anon",
            "PGRST_JWT_SECRET": SECRET,
            "PGRST_SERVER_HOST": "127.0.0.1",
            "PGRST_SERVER_PORT": str(REST),
        })
        reachable(f"http://127.0.0.1:{AUTH}/health")
        reachable(f"http://127.0.0.1:{REST}/")
        entrance = ThreadingHTTPServer(("127.0.0.1", PORT), Entrance)
        print(f'API_URL="http://127.0.0.1:{PORT}"\nANON_KEY="{key("anon")}"', flush=True)
        entrance.serve_forever()
    finally:
        for p in running:
            p.terminate()
        run("pg_ctl", "-D", data, "-m", "immediate", "stop")


main()
