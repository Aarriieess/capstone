import io
from uuid import uuid4
from PIL import Image

def get_auth_headers(client) -> dict[str, str]:
    """Helper to register and login a test user, returning the Bearer token header."""
    unique_email = f"user_{uuid4().hex[:8]}@example.com"
    password = "StrongPassword123!"
    
    # Register & login
    client.post("/auth/register", json={"email": unique_email, "password": password, "display_name": "Test User"})
    from conftest import verify_test_user
    verify_test_user(unique_email)
    login_res = client.post("/auth/login", json={"email": unique_email, "password": password})
    access_token = login_res.json()["access_token"]
    
    return {"Authorization": f"Bearer {access_token}"}


def create_test_image_bytes() -> bytes:
    """Helper to create a small 100x100 in-memory JPEG image."""
    buffer = io.BytesIO()
    image = Image.new("RGB", (100, 100), color="red")
    image.save(buffer, format="JPEG")
    return buffer.getvalue()


def test_detect_unauthenticated_fails(client):
    """Calling /detection/detect without an access token must return 401."""
    files = {"file": ("test.jpg", create_test_image_bytes(), "image/jpeg")}
    response = client.post("/detection/detect", files=files)
    
    assert response.status_code == 401


def test_detect_invalid_file_type_fails(client):
    """Uploading a non-image file (.txt) must return 400 Bad Request."""
    headers = get_auth_headers(client)
    files = {"file": ("document.txt", b"This is plain text, not an image", "text/plain")}
    
    response = client.post("/detection/detect", files=files, headers=headers)
    
    assert response.status_code == 400
    assert "Invalid image format" in response.json()["detail"]


def test_detect_valid_image_success(client):
    """Uploading a valid JPEG with valid authentication must return 200 with detection results."""
    headers = get_auth_headers(client)
    files = {"file": ("ingredient.jpg", create_test_image_bytes(), "image/jpeg")}
    
    response = client.post("/detection/detect", files=files, headers=headers)
    
    assert response.status_code == 200
    data = response.json()
    assert "detections" in data
    assert "total_detected" in data
    assert isinstance(data["detections"], list)
    assert data["total_detected"] == len(data["detections"])

    # Also verify canonical top-level POST /detect route alias per Spec §3.9
    alias_res = client.post("/detect", files={"file": ("ingredient.jpg", create_test_image_bytes(), "image/jpeg")}, headers=headers)
    assert alias_res.status_code == 200
    assert "detections" in alias_res.json()
