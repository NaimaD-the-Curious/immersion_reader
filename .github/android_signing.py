"""Recreate the custom APK identity. Changing the derivation or DER breaks updates."""
import os
import secrets
from datetime import datetime, timezone
from hashlib import pbkdf2_hmac
from pathlib import Path

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.serialization import pkcs12

os.umask(0o077)
seed = os.environ.pop("ANDROID_SIGNING_SEED", "").encode()
if len(seed) < 32:
    raise SystemExit("Set ANDROID_SIGNING_SEED to a long random repository secret")

material = pbkdf2_hmac("sha512", seed, b"com.immersionkit.immersion_reader.custom/v1", 600000)
curve = ec.SECP256R1()
scalar = 1 + int.from_bytes(material, "big") % (curve.group_order - 1)
key = ec.derive_private_key(scalar, curve)
name = x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME, "Immersion Reader Custom")])
cert = (
    x509.CertificateBuilder()
    .subject_name(name)
    .issuer_name(name)
    .public_key(key.public_key())
    .serial_number(1)
    .not_valid_before(datetime(2025, 1, 1, tzinfo=timezone.utc))
    .not_valid_after(datetime(2125, 1, 1, tzinfo=timezone.utc))
    .sign(key, hashes.SHA256(), ecdsa_deterministic=True)
)
fingerprint = cert.fingerprint(hashes.SHA256()).hex()
print("Signing certificate SHA-256:", fingerprint)
password = secrets.token_hex(32)
if os.getenv("GITHUB_ACTIONS") == "true":
    print(f"::add-mask::{password}")
path = Path(os.environ["RUNNER_TEMP"]) / "custom.p12"
path.write_bytes(pkcs12.serialize_key_and_certificates(
    b"custom", key, cert, None, serialization.BestAvailableEncryption(password.encode())
))
Path("android/key.properties").write_text(
    f"storeFile={path}\nstorePassword={password}\nkeyPassword={password}\nkeyAlias=custom\n"
)
