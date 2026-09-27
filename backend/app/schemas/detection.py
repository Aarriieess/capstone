from pydantic import BaseModel, Field

class DetectionItemResponse(BaseModel):
    label: str
    confidence: float = Field(ge=0.0, le=1.0)
    ingredient_id: int | None = None
    ingredient_name: str | None = None
    alias_text: str | None = None
    box: list[float] | None = None   

class DetectionResponse(BaseModel):
    detections: list[DetectionItemResponse]
    total_detected: int
    
    