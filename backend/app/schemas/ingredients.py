from pydantic import BaseModel, ConfigDict


class IngredientResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    ingredient_id: int
    name: str


class QuickAddResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    basics: list[IngredientResponse]
    non_detectable: list[IngredientResponse]
    detectable: list[IngredientResponse] = []