"""FastAPI application entry point."""

from fastapi import FastAPI, HTTPException, status
from sqlalchemy.exc import SQLAlchemyError
from app.routers.auth import get_me, router as auth_router
from app.routers.detection import detect_image, router as detection_router
from app.core.rate_limit import limiter
from app.routers.ingredients import router as ingredients_router
from app.routers.recipes import match_recipes, router as recipes_router
from app.routers.preferences import router as preferences_router
from app.routers.plans import router as plans_routers
from app.schemas.auth import UserResponse
from app.schemas.detection import DetectionResponse
from app.schemas.recipe_match import RecipeMatchResponse
from slowapi import _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.middleware import SlowAPIMiddleware

from app.db.session import check_database_connection

app = FastAPI(title="SakaLuto API", version="0.1.0")


@app.get("/health", tags=["health"])
def health_check() -> dict[str, str]:
    """Report whether the API and configured database are reachable."""
    try:
        is_connected = check_database_connection()
    except SQLAlchemyError as error:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Database is unavailable.",
        ) from error

    if not is_connected:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Database is not configured.",
        )

    return {"status": "ok", "database": "connected"}

app.include_router(auth_router, prefix="/auth", tags=["authentication"])
app.add_api_route("/me", get_me, methods=["GET"], response_model=UserResponse, tags=["authentication"])

app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)
app.add_middleware(SlowAPIMiddleware)   

app.include_router(detection_router, prefix="/detection", tags=["detection"])
app.add_api_route("/detect", detect_image, methods=["POST"], response_model=DetectionResponse, tags=["detection"])
app.include_router(ingredients_router, prefix="/ingredients", tags=["ingredients"])

app.include_router(recipes_router, prefix="/recipes", tags=["recipes"])
app.add_api_route("/recommendations", match_recipes, methods=["POST"], response_model=RecipeMatchResponse, tags=["recipes"])

app.include_router(preferences_router, tags=["preferences"])

app.include_router(plans_routers, tags=["plans"])
