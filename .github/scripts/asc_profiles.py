#!/usr/bin/env python3
"""Prepares TestFlight signing through the App Store Connect API.

  - creates the app identifier if it is missing, with the capabilities the app uses;
  - recreates an "App Store" profile linked to the imported distribution certificate;
  - installs the profile for Xcode.
Writes the profile name to $GITHUB_ENV (APP_PROFILE).
Never prints the key or its identifiers.

Usage: asc_profiles.py <certificate serial number> <app identifier>
Environment: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH.
"""
import base64
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt  # pyjwt

API = "https://api.appstoreconnect.apple.com/v1"


def token():
    key = pathlib.Path(os.environ["ASC_KEY_PATH"]).read_text()
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
        key,
        algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"},
    )


def call(method, path, body=None):
    url = path if path.startswith("http") else API + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token())
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")
        try:
            errs = json.loads(detail).get("errors", [])
            detail = " | ".join(f"{x.get('title')}: {x.get('detail')}" for x in errs)
        except ValueError:
            pass
        sys.exit(f"error: App Store Connect API {method} {path.split('?')[0]} -> {e.code} {detail}")


def norm(serial):
    return serial.replace(":", "").upper().lstrip("0")


def certificate_id(serial):
    res = call("GET", "/certificates?limit=200")
    for c in res.get("data", []):
        if norm(c["attributes"].get("serialNumber", "")) == norm(serial):
            return c["id"], c["attributes"].get("certificateType")
    sys.exit("error: the imported certificate is not in the developer account (BUILD_CERT_P12 secret?)")


def bundle_id(identifier, name):
    res = call("GET", f"/bundleIds?filter[identifier]={urllib.parse.quote(identifier)}&limit=200")
    for b in res.get("data", []):
        if b["attributes"]["identifier"] == identifier:
            return b["id"]
    print(f"Creating identifier {identifier}")
    res = call("POST", "/bundleIds", {"data": {"type": "bundleIds", "attributes": {
        "identifier": identifier, "name": name, "platform": "IOS"}}})
    return res["data"]["id"]


def enable_capability(bid, kind):
    """Turns a capability on for the App ID (needed before the profile carries the entitlement)."""
    res = call("GET", f"/bundleIds/{bid}/bundleIdCapabilities?limit=200")
    if any(c["attributes"].get("capabilityType") == kind for c in res.get("data", [])):
        return
    print(f"Enabling capability {kind}")
    call("POST", "/bundleIdCapabilities", {"data": {
        "type": "bundleIdCapabilities",
        "attributes": {"capabilityType": kind},
        "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bid}}}}})


def fresh_profile(name, bid, cert):
    old = call("GET", f"/profiles?filter[name]={urllib.parse.quote(name)}&limit=200")
    for p in old.get("data", []):
        if p["attributes"]["name"] == name:
            call("DELETE", f"/profiles/{p['id']}")
    res = call("POST", "/profiles", {"data": {
        "type": "profiles",
        "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
        "relationships": {
            "bundleId": {"data": {"type": "bundleIds", "id": bid}},
            "certificates": {"data": [{"type": "certificates", "id": cert}]}}}})
    attrs = res["data"]["attributes"]
    content = base64.b64decode(attrs["profileContent"])
    for folder in ("Library/MobileDevice/Provisioning Profiles",
                   "Library/Developer/Xcode/UserData/Provisioning Profiles"):
        d = pathlib.Path.home() / folder
        d.mkdir(parents=True, exist_ok=True)
        (d / f"{attrs['uuid']}.mobileprovision").write_bytes(content)
    print(f"Profile ready: {name}")


def main():
    serial, app_id = sys.argv[1:3]
    cert, kind = certificate_id(serial)
    print(f"Certificate found ({kind})")
    bid = bundle_id(app_id, "Anticipe")
    # Keep in step with the entitlements in project.yml.
    enable_capability(bid, "USERNOTIFICATIONS_TIMESENSITIVE")
    name = f"Anticipe TestFlight {app_id}"
    fresh_profile(name, bid, cert)
    with open(os.environ["GITHUB_ENV"], "a") as f:
        f.write(f"APP_PROFILE={name}\n")


if __name__ == "__main__":
    main()
