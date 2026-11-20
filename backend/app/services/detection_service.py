import io
from pathlib import Path
from fastapi import HTTPException
from PIL import Image, ImageOps
from sqlalchemy.orm import Session, joinedload
from ultralytics import YOLOWorld

from app.models import Ingredient
from app.models.ingredient_detection_labels import IngredientDetectionLabel
from app.schemas.detection import DetectionResponse, DetectionItemResponse

MODEL_PATH = Path(__file__).resolve().parent.parent / "ml" / "yolov8s-worldv2.pt"

# Visual text prompts for YOLO-World mapped to canonical Ingredient.name values.
PROMPT_TO_INGREDIENT: dict[str, str] = {
    "chicken meat": "Chicken",
    "pork meat": "Pork",
    "beef meat": "Beef",
    "shrimp": "Shrimp",
    "milkfish": "Bangus",
    "tilapia fish": "Tilapia",
    "egg": "Egg",
    "garlic": "Garlic",
    "onion": "Onion",
    "tomato": "Tomato",
    "eggplant": "Eggplant",
    "string beans": "String Beans",
    "okra": "Okra",
    "water spinach": "Kangkong",
    "carrot": "Carrot",
    "cabbage": "Cabbage",
    "white radish": "Radish",
    "green chili pepper": "Long Green Chili",
    "calamansi lime": "Calamansi",
    "ginger": "Ginger",
    "green papaya": "Green Papaya",
    "potato": "Potato",
    "bell pepper": "Bell Pepper",
    "green peas": "Green Peas",
    "lemongrass": "Lemongrass",
    "tofu": "Tofu",
    "cheddar cheese": "Cheddar Cheese",
    "bok choy": "Pechay",
    "corn": "Corn",
    "squash": "Squash",
    "bitter melon": "Bitter Melon",
    "chayote": "Chayote",
    "butter": "Butter",
    "cashew nuts": "Cashew Nuts",
    "soy sauce bottle": "Soy Sauce",
    "vinegar bottle": "Vinegar",
    "fish sauce bottle": "Fish Sauce",
    "peanut butter jar": "Peanut Butter",
    "tomato sauce": "Tomato Sauce",
    "mayonnaise": "Mayonnaise",
    "rice": "Rice",
    "noodles": "Bihon Noodles",
    "bay leaf": "Bay Leaf",
}

_model: YOLOWorld | None = None


def get_model() -> YOLOWorld:
    global _model
    if _model is None:
        _model = YOLOWorld(str(MODEL_PATH))
        _model.set_classes(list(PROMPT_TO_INGREDIENT.keys()))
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
    ingredients_by_name = {
        ing.name.strip().lower(): ing
        for ing in db.query(Ingredient).all()
    }

    merged_detections = {}

    if results and results[0].boxes is not None:
        for box in results[0].boxes:
            cls_id = int(box.cls[0].item())
            predicted_label = model.names[cls_id]
            confidence = round(float(box.conf[0].item()), 4)

            detection_record = label_to_record.get(predicted_label)
            canonical_name = PROMPT_TO_INGREDIENT.get(predicted_label)
            matched_ingredient = (
                detection_record.ingredient
                if detection_record and detection_record.ingredient
                else (
                    ingredients_by_name.get(canonical_name.lower())
                    if canonical_name
                    else ingredients_by_name.get(predicted_label.strip().lower())
                )
            )

            ingredient_id = (
                matched_ingredient.ingredient_id
                if matched_ingredient
                else None
            )

            group_key = (
                ingredient_id
                if ingredient_id is not None
                else predicted_label
            )

            ingredient_name = (
                matched_ingredient.name
                if matched_ingredient
                else (canonical_name or predicted_label.replace("_", " ").title())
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
