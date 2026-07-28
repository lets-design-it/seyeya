"""
SEYEYA Courts Integrated Booking & Reservation System
Main FastAPI application
"""
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from contextlib import asynccontextmanager
from app.core.config import settings
from app.api.v1.auth import router as auth_router
from app.api.v1.restaurant import router as restaurant_router
from app.api.v1.accommodation import router as accommodation_router
from app.api.v1.conference import router as conference_router
from app.api.v1.payments import router as payments_router
from app.api.v1.crm import router as crm_router
from app.api.v1.roles import router as roles_router
from fastapi.staticfiles import StaticFiles
import os
from app.api.v1.payment_methods import router as payment_methods_router
from app.api.v1.hotel_details import router as hotel_details_router
from app.db.database import engine, Base


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Lifespan context manager for startup and shutdown"""
    # Startup
    os.makedirs(settings.UPLOAD_DIR, exist_ok=True)
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    
    # Seed default customer user if not exists
    from app.db.database import AsyncSessionLocal
    from app.services import CustomerService
    from app.repositories import UserRepository
    
    async with AsyncSessionLocal() as session:
        user_repo = UserRepository(session)
        user = await user_repo.get_by_email("alexandra.sterling@royalgrand.com")
        if not user:
            try:
                service = CustomerService(session)
                await service.register_customer(
                    full_name="Alexandra Sterling",
                    email="alexandra.sterling@royalgrand.com",
                    password="password",
                    phone_number="+1 (555) 019-2834",
                    gender="Female",
                    nationality="American",
                    address="123 Royal Grand St"
                )
                print("Default customer Alexandra Sterling seeded successfully.")
            except Exception as e:
                print(f"Error seeding default customer: {e}")
    
    yield
    
    # Shutdown
    await engine.dispose()


# Create FastAPI app
app = FastAPI(
    title="SEYEYA Courts Integrated Booking System",
    description="Complete booking and reservation system for accommodation, restaurant, and conference halls",
    version="1.0.0",
    lifespan=lifespan
)

# Add CORS middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


# Include routers
app.include_router(auth_router)
app.include_router(restaurant_router)
app.include_router(accommodation_router)
app.include_router(conference_router)
app.include_router(payments_router)
app.include_router(crm_router)
app.include_router(roles_router)
app.include_router(payment_methods_router)
app.include_router(hotel_details_router)

# Mount upload directory to serve files statically
os.makedirs(settings.UPLOAD_DIR, exist_ok=True)
app.mount("/uploads", StaticFiles(directory=settings.UPLOAD_DIR), name="uploads")


@app.get("/")
async def root():
    """Root endpoint"""
    return {
        "message": "SEYEYA Courts Integrated Booking & Reservation System",
        "version": "1.0.0",
        "status": "running"
    }


@app.get("/health")
async def health_check():
    """Health check endpoint"""
    return {
        "status": "healthy",
        "database": "connected"
    }


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "app.main:app",
        host="0.0.0.0",
        port=8000,
        reload=settings.DEBUG
    )
