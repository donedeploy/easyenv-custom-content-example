# Shared prelude, written once in _shared/judge_prelude.py. Every check is a
# row in the results file, so a broken setup reads as "failed" with the reason,
# never as a playbook that died before it wrote anything. Ansible templates
# this block: no double braces, no brace-percent, no brace-hash below.
import json, shlex, subprocess, sys, time

tests = []

def _crashed(kind, value, trace):
    tests.append(dict(name="the judge ran to completion", passed=False,
                      message="%s: %s" % (kind.__name__, str(value)[:200]), unreadable=True))
    print(json.dumps(dict(tests=tests)))
sys.excepthook = _crashed

def sh(cmd, root=False, timeout=60):
    argv = ["sudo", "-n", "bash", "-c", cmd] if root else ["bash", "-c", cmd]
    try:
        p = subprocess.run(argv, capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return 124, "timed out after %ss" % timeout
    return p.returncode, (p.stdout + p.stderr).strip()

def check(name, cmd, ok, tries=1, delay=5, root=False, timeout=60):
    out = ""
    for i in range(tries):
        rc, out = sh(cmd, root=root, timeout=timeout)
        try:
            passed = bool(ok(rc, out))
        except Exception as exc:
            passed, out = False, "%s | %s" % (exc, out)
        if passed:
            tests.append(dict(name=name, passed=True, message="ok"))
            return True
        if i + 1 < tries:
            time.sleep(delay)
    tests.append(dict(name=name, passed=False, message=out[-300:] or "no output"))
    return False

def finish():
    print(json.dumps(dict(tests=tests)))
    raise SystemExit(0)
