import logging
import smtplib
from email.message import EmailMessage

from app.core.config import get_settings

logger = logging.getLogger(__name__)


def send_verification_email(to_email: str, code: str) -> None:
    """Send a 6-digit verification code via SMTP, or log it in local dev/test."""
    settings = get_settings()
    if not settings.smtp_host:
        logger.info("Verification code for %s: %s", to_email, code)
        return

    msg = EmailMessage()
    msg["Subject"] = "Your SakaLuto Verification Code"
    msg["From"] = settings.smtp_from or settings.smtp_user
    msg["To"] = to_email
    msg.set_content(
        f"Your SakaLuto verification code is: {code}\n\n"
        "This code expires in 15 minutes."
    )

    with smtplib.SMTP(settings.smtp_host, settings.smtp_port, timeout=10) as server:
        server.starttls()
        if settings.smtp_user and settings.smtp_password:
            server.login(settings.smtp_user, settings.smtp_password)
        server.send_message(msg)