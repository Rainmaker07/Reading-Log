"""Revokes the development certificates that earlier builds left behind.

Each runner starts without a certificate, so Xcode makes one through the API, and its private key is gone
with the runner. They are useless afterwards, and Apple only allows a few. Only development certificates
made through the API are revoked: distribution ones, and ones made by a person, are left alone.

The log of this repository is public, so certificate names, which can hold a person's name, are not printed.
"""
import base64, json, os, subprocess, sys, time, urllib.request

API = "https://api.appstoreconnect.apple.com/v1/certificates"


def encode(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def raw_signature(der):
    """openssl writes the two numbers of a signature as DER; a token wants them as 32 bytes each."""
    at, numbers = 2 if der[1] < 128 else 3, []
    for _ in range(2):
        length = der[at + 1]
        numbers.append(int.from_bytes(der[at + 2:at + 2 + length], "big").to_bytes(32, "big"))
        at += 2 + length
    return b"".join(numbers)


def token(key_file, key_id, issuer):
    now = int(time.time())
    head = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    body = {"iss": issuer, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}
    text = ".".join(encode(json.dumps(part).encode()) for part in (head, body))
    der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key_file], input=text.encode(),
                         capture_output=True, check=True).stdout
    return f"{text}.{encode(raw_signature(der))}"


def is_left_over(certificate):
    about = certificate.get("attributes", {})
    names = f"{about.get('name')} {about.get('displayName')}"
    return about.get("certificateType") in ("DEVELOPMENT", "IOS_DEVELOPMENT") and "Created via API" in names


def call(url, auth, method="GET"):
    request = urllib.request.Request(url, method=method, headers={"Authorization": f"Bearer {auth}"})
    with urllib.request.urlopen(request, timeout=30) as reply:
        return json.loads(reply.read() or "{}")


def main(key_file):
    auth = token(key_file, os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"])
    certificates = call(f"{API}?limit=200", auth)["data"]
    left_over = [c for c in certificates if is_left_over(c)]
    for certificate in left_over:
        call(f"{API}/{certificate['id']}", auth, "DELETE")
    print(f"::notice::Revoked {len(left_over)} old build certificates, kept {len(certificates) - len(left_over)} others")


if __name__ == "__main__":
    try:
        main(sys.argv[1])
    except Exception as error:  # The build may still work, so this never stops it.
        print(f"::warning::Old certificates could not be revoked: {type(error).__name__} {getattr(error, 'code', '')}")
