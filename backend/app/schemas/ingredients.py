from pydantic import BaseModel

class IngredientResponse(BaseModel):
    model_config = {"from_attributes": True}

    ingredient_id: int
    name: str
    