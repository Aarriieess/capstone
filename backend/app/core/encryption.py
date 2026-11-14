import base64
import json
import os
from typing import Any

from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from sqlalchemy import Text, TypeDecorator

from app.core.config import get_settings


def _get_aesgcm() -> AESGCM:
    raw_key = base64.b64decode(get_settings().preferences_encryption_key)
    if len(raw_key) != 32:
        raise ValueError("PREFERENCES_ENCRYPTION_KEY must decode to 32 bytes for AES-256-GCM.")
    return AESGCM(raw_key)


class EncryptedJSON(TypeDecorator):
    impl = Text
    cache_ok = True

    def process_bind_param(self, value: Any, dialect: Any) -> str | None:
        if value is None:
            return None

        plaintext = json.dumps(value).encode("utf-8")
        nonce = os.urandom(12)
        ciphertext = _get_aesgcm().encrypt(nonce, plaintext, None)

        return base64.b64encode(nonce + ciphertext).decode("ascii")

    def process_result_value(self, value: str | None, dialect: Any) -> Any:
        if value is None:
            return None

        raw = base64.b64decode(value)
        nonce = raw[:12]
        ciphertext = raw[12:]

        plaintext = _get_aesgcm().decrypt(nonce, ciphertext, None)

        return json.loads(plaintext.decode("utf-8"))
