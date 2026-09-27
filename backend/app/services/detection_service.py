import io
from pathlib import Path
from PIL import Image
from sqlalchemy.orm import Session
from ultralytics import YOLO

from app.models.ingredient_aliases import IngredientAlias
from app.schemas.detection import DetectionResponse, DetectionItemResponse

MODEL_PATH = Path(__file__).resolve().parent.parent / "ml" / "best.pt"
_model = None

def get_model() -> YOLO:
    global _model
    if _model is None:
        _model = YOLO(str(MODEL_PATH))
    return _model


def detect_ingredients(
    image_bytes: bytes, 
    db: Session, 
    confidence_threshold: float = 0.25
) -> DetectionResponse:
    model = get_model()
    image = Image.open(io.BytesIO(image_bytes))

    results = model.predict(source=image, conf=confidence_threshold, verbose=False)
    
    detections: list[DetectionItemResponse] = []
    
    if results and results[0].boxes is not None:
        for box in results[0].boxes:
            cls_id = int(box.cls[0].item())
            label = model.names[cls_id]

            confidence = round(float(box.conf[0].item()), 4)

            coords = [round(float(c), 2) for c in box.xyxy[0].tolist()]

            alias = db.query(IngredientAlias).filter(IngredientAlias.alias_text == label).first()
            ingredient_id = alias.ingredient_id if alias else None
            alias_text = alias.alias_text if alias else label
            ingredient_name = (
                alias.ingredient.name
                if (alias and alias.ingredient)
                else label.replace("_", " ").title()
            )

            detections.append(
                DetectionItemResponse(
                    label=label,
                    confidence=confidence,
                    ingredient_id=ingredient_id,
                    ingredient_name=ingredient_name,
                    alias_text=alias_text,
                    box=coords,
                )
            )

    return DetectionResponse(detections=detections, total_detected=len(detections))
