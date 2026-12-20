#!/usr/bin/env python3
"""Run a command on a terminal and act as the user's browser.

Opens the sign-in link the command prints, fills in Keycloak's login form with
each password in IDP_PASSWORDS (comma-separated) until one is accepted, and
follows the redirect back to the CLI's callback. Presses Ctrl-C if the identity
provider never redirects. Answers the "GitHub token" prompt with TOKEN_INPUT.
"""
import html, http.cookiejar, os, pty, re, sys, threading, urllib.error, urllib.parse, urllib.request

USER = os.environ.get("IDP_USER", "alice")
PASSWORDS = [p for p in os.environ.get("IDP_PASSWORDS", "").split(",") if p]
LOGIN_FORM = re.compile(r'<form[^>]*id="kc-form-login"[^>]*action="([^"]+)"')


class LocalhostJar(http.cookiejar.CookieJar):
    """Browsers treat http://localhost as a secure context and send Secure cookies; do the same."""

    def set_cookie(self, cookie):
        cookie.secure = False
        super().set_cookie(cookie)


def browse(url, fd):
    opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(LocalhostJar()))
    landed = False
    try:
        r = opener.open(url, timeout=30)
        page = r.read().decode(errors="replace")
        for password in PASSWORDS:
            form = LOGIN_FORM.search(page)
            if not form:
                break
            print(f"\n[browser] login page; submitting user '{USER}'", flush=True)
            data = urllib.parse.urlencode({"username": USER, "password": password}).encode()
            r = opener.open(html.unescape(form.group(1)), data, timeout=30)
            page = r.read().decode(errors="replace")
            if LOGIN_FORM.search(page):
                print("[browser] identity provider rejected the login", flush=True)
        final = r.geturl().split("?")[0]
        print(f"\n[browser] landed on {final} ({r.status})", flush=True)
        landed = final.endswith("/oidc/callback")
    except urllib.error.HTTPError as e:
        body = e.read().decode(errors="replace")
        msg = re.search(r'id="kc-error-message"[^>]*>\s*<p[^>]*>([^<]+)', body)
        print(f"\n[browser] identity provider answered {e.code}: {msg.group(1).strip() if msg else e.reason}", flush=True)
    except Exception as e:  # noqa: BLE001 - report anything and give up
        print(f"\n[browser] error: {e}", flush=True)
    if not landed:
        print("[browser] no callback will come; pressing Ctrl-C", flush=True)
        os.write(fd, b"\x03")


pid, fd = pty.fork()
if pid == 0:
    os.execvp(sys.argv[1], sys.argv[1:])
buf, opened, answered = b"", False, False
while True:
    try:
        chunk = os.read(fd, 4096)
    except OSError:
        break
    if not chunk:
        break
    buf += chunk
    sys.stdout.write(chunk.decode(errors="replace"))
    sys.stdout.flush()
    if not opened:
        link = re.search(rb"(https?://localhost:8080\S+)\s", buf)
        if link:
            opened = True
            threading.Thread(target=browse, args=(link.group(1).decode(), fd), daemon=True).start()
    if not answered and b"input hidden" in buf:
        answered = True
        os.write(fd, (os.environ.get("TOKEN_INPUT", "") + "\n").encode())
_, status = os.waitpid(pid, 0)
code = os.waitstatus_to_exitcode(status)
sys.exit(code if code >= 0 else 128 - code)
