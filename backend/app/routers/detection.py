import io
from PIL import Image
from sqlalchemy.orm import Session
from fastapi import UploadFile, File, APIRouter, Depends, HTTPException

from app.dependencies import get_current_user
from app.models.users import User
from app.db.session import get_db
from app.schemas.detection import DetectionResponse
from app.services.detection_service import detect_ingredients

router = APIRouter()

ALLOWED_TYPES = [
    "image/jpeg",
    "image/png",
    "image/webp",
    "image/jpg",
    "image/pjpeg",
    "application/octet-stream",
]
ALLOWED_EXTENSIONS = (".jpg", ".jpeg", ".png", ".webp")
MAX_FILE_SIZE = 10 * 1024 * 1024

@router.post("/detect", response_model=DetectionResponse)
async def detect_image(
    file: UploadFile = File(...), 
    db: Session = Depends(get_db), 
    current_user: User = Depends(get_current_user)
) -> DetectionResponse:
    content_type = (file.content_type or "").lower()
    filename = (file.filename or "").lower()

    if content_type not in ALLOWED_TYPES and not filename.endswith(ALLOWED_EXTENSIONS):
        raise HTTPException(status_code=400, detail="Invalid image format. Supported: JPEG, PNG, WebP")
    
    image_bytes = await file.read()

    if len(image_bytes) > MAX_FILE_SIZE:
        raise HTTPException(status_code=400, detail="Image size exceeds 10MB limit")
    
    try:
        img = Image.open(io.BytesIO(image_bytes))
        img.verify()
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid or corrupted image file")
    
    return detect_ingredients(image_bytes, db, 0.25)


