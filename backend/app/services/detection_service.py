import io
from pathlib import Path
from fastapi import HTTPException
from PIL import Image, ImageOps
from sqlalchemy.orm import Session, joinedload
from ultralytics import YOLO

from app.models.ingredient_detection_labels import IngredientDetectionLabel
from app.schemas.detection import DetectionResponse, DetectionItemResponse

MODEL_PATH = Path(__file__).resolve().parent.parent / "ml" / "best-2.pt"
_model = None

def get_model() -> YOLO:
    global _model
    if _model is None:
        _model = YOLO(str(MODEL_PATH))
    return _model


def detect_ingredients(
    image_bytes: bytes,
    db: Session,
    confidence_threshold: float = 0.25,
) -> DetectionResponse:
    try:
        verify_img = Image.open(io.BytesIO(image_bytes))
        verify_img.verify()
        raw_image = Image.open(io.BytesIO(image_bytes))
        image = ImageOps.exif_transpose(raw_image).convert("RGB")
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid or corrupted image file")

    model = get_model()

    results = model.predict(
        source=image,
        conf=confidence_threshold,
        verbose=False,
    )

    db_labels = (
        db.query(IngredientDetectionLabel)
        .options(joinedload(IngredientDetectionLabel.ingredient))
        .all()
    )

    label_to_record = {item.label: item for item in db_labels}

    merged_detections = {}

    if results and results[0].boxes is not None:
        for box in results[0].boxes:
            cls_id = int(box.cls[0].item())
            predicted_label = model.names[cls_id]
            confidence = round(float(box.conf[0].item()), 4)

            detection_record = label_to_record.get(predicted_label)

            ingredient_id = (
                detection_record.ingredient_id
                if detection_record
                else None
            )

            group_key = (
                ingredient_id
                if ingredient_id is not None
                else predicted_label
            )

            ingredient_name = (
                detection_record.ingredient.name
                if detection_record and detection_record.ingredient
                else predicted_label.replace("_", " ").title()
            )

            coords = [
                round(float(c), 2)
                for c in box.xyxy[0].tolist()
            ]

            current_item = DetectionItemResponse(
                label=predicted_label,
                confidence=confidence,
                ingredient_id=ingredient_id,
                ingredient_name=ingredient_name,
                box=coords,
            )

            if (
                group_key not in merged_detections
                or confidence
                > merged_detections[group_key].confidence
            ):
                merged_detections[group_key] = current_item

    detections = list(merged_detections.values())

    return DetectionResponse(
        detections=detections,
        total_detected=len(detections),
    )
