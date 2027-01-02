"""Prints a short-lived Claude token for key_cmd: cluster identity, then Pocket ID, then Anthropic."""
import fcntl
import json
import os
import sys
import time
from pathlib import Path

import anthropic
import httpx

CLUSTER_TOKEN = Path("/var/run/secrets/pocket-id/token")
POCKET_ID_TOKEN = Path("/run/pocket-id-token")

os.umask(0o077)
# Agents take turns, so they share one login.
lock = open("/run/claude-login.lock", "w")
fcntl.flock(lock, fcntl.LOCK_EX)

try:
    answer = httpx.post(
        "https://auth.la.fish/api/oidc/token",
        data={
            "grant_type": "client_credentials",
            "client_id": "f3733e19-6d2d-4748-9809-b1991a4aa922",
            "client_assertion_type": "urn:ietf:params:oauth:client-assertion-type:jwt-bearer",
            "client_assertion": CLUSTER_TOKEN.read_text().strip(),
        },
        timeout=8,
    )
    POCKET_ID_TOKEN.write_text(answer.raise_for_status().json()["access_token"])
except httpx.HTTPError as error:
    # The stored Claude login still works until it expires.
    print(f"Pocket ID: {error}", file=sys.stderr)

login = anthropic.Anthropic().credentials()
print(json.dumps({"access_token": login.token, "expires_in": login.expires_at - int(time.time())}))
