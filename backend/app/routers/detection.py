from fastapi import UploadFile, File, APIRouter, Depends, HTTPException, Request
from fastapi.concurrency import run_in_threadpool
from sqlalchemy.orm import Session

from app.dependencies import get_current_user
from app.models.users import User
from app.db.session import get_db
from app.schemas.detection import DetectionResponse
from app.services.detection_service import detect_ingredients
from app.core.rate_limit import limiter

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
@limiter.limit("15/minute")
async def detect_image(
    request: Request,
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
    
    return await run_in_threadpool(detect_ingredients, image_bytes, db, 0.25)
