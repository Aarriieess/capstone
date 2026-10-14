from pydantic import BaseModel, ConfigDict, Field

class DetectionItemResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    label: str
    confidence: float = Field(ge=0.0, le=1.0)
    ingredient_id: int | None = None
    ingredient_name: str | None = None
    box: list[float] | None = None   

class DetectionResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    detections: list[DetectionItemResponse]
    total_detected: int
    
    