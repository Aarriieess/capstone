from pydantic import BaseModel, ConfigDict
from app.models.enums import IngredientCategory


class IngredientResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    ingredient_id: int
    name: str
    category: IngredientCategory | str | None = None


class QuickAddResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    basics: list[IngredientResponse]
    non_detectable: list[IngredientResponse]
    detectable: list[IngredientResponse] = []