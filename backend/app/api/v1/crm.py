"""
CRM module routes
"""
from fastapi import APIRouter, Depends, HTTPException, status, BackgroundTasks
from sqlalchemy.ext.asyncio import AsyncSession
from typing import List, Optional
from app.db.database import get_db
from app.core.security import get_current_user, check_permission
from app.schemas import (
    CustomerCreate, CustomerResponse, CustomerUpdate,
    CustomerProfileResponse, TransactionResponse, TopCustomerResponse,
    CustomerOrdersResponse, ForgotPasswordRequest, ResetPasswordConfirm,
    CustomerRegisterRequest, TokenResponse
)
from app.services import CustomerService, RestaurantOrderService, AuthService

router = APIRouter(prefix="/api/v1/crm", tags=["crm"])


@router.post("/register", response_model=TokenResponse)
async def register_customer(
    request: CustomerRegisterRequest,
    db: AsyncSession = Depends(get_db)
):
    """Register a new customer self-service from mobile app"""
    if request.password != request.confirm_password:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Passwords do not match"
        )
    
    try:
        service = CustomerService(db)
        user, access_token, refresh_token = await service.register_customer(
            full_name=request.full_name,
            email=request.email,
            password=request.password,
            phone_number=request.phone_number,
            gender=request.gender,
            date_of_birth=request.date_of_birth,
            nationality=request.nationality,
            address=request.address,
            nin=request.nin,
            passport_number=request.passport_number
        )
        from app.api.v1.auth import build_token_response
        return await build_token_response(user, access_token, refresh_token, db)
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )


@router.get("/profile", response_model=CustomerResponse)
async def get_own_customer_profile(
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Get current user's customer profile details"""
    user_id = current_user.get("user_id")
    from app.models import Customer
    from sqlalchemy import select
    
    result = await db.execute(
        select(Customer).where(Customer.user_id == user_id)
    )
    customer = result.scalar_one_or_none()
    
    if not customer:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Customer profile not found"
        )
    return customer


@router.patch("/profile", response_model=CustomerResponse)
async def update_own_customer_profile(
    request: CustomerUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Update current user's customer profile self-service"""
    user_id = current_user.get("user_id")
    from app.models import Customer
    from sqlalchemy import select
    
    result = await db.execute(
        select(Customer).where(Customer.user_id == user_id)
    )
    customer = result.scalar_one_or_none()
    
    if not customer:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Customer profile not found"
        )
        
    # Update only provided fields
    if request.full_name is not None:
        customer.full_name = request.full_name
    if request.phone_number is not None:
        customer.phone_number = request.phone_number
    if request.email is not None:
        customer.email = request.email
    if request.gender is not None:
        customer.gender = request.gender
    if request.date_of_birth is not None:
        customer.date_of_birth = request.date_of_birth
    if request.nationality is not None:
        customer.nationality = request.nationality
    if request.address is not None:
        customer.address = request.address
    if request.nin is not None:
        customer.nin = request.nin
    if request.passport_number is not None:
        customer.passport_number = request.passport_number
    if request.is_contract_client is not None:
        customer.is_contract_client = request.is_contract_client
        
    db.add(customer)
    await db.commit()
    await db.refresh(customer)
    
    return customer


@router.post("/customers", response_model=CustomerResponse, status_code=status.HTTP_201_CREATED)
async def create_customer(
    request: CustomerCreate,
    background_tasks: BackgroundTasks,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.create"))
):
    """Create a new customer"""
    try:
        service = CustomerService(db)
        customer = await service.create_customer(
            full_name=request.full_name,
            phone_number=request.phone_number,
            email=request.email,
            gender=request.gender,
            date_of_birth=request.date_of_birth,
            nationality=request.nationality,
            address=request.address,
            customer_type=request.customer_type,
            nin=request.nin,
            passport_number=request.passport_number,
            is_contract_client=request.is_contract_client,
            total_spent=request.total_spent,
            visit_count=request.visit_count,
            loyalty_points=request.loyalty_points,
            is_active=request.is_active,
            is_child=request.is_child,
            parent_id=request.parent_id,
            background_tasks=background_tasks
        )
        return customer
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )


@router.get("/customers/{customer_id}", response_model=CustomerResponse)
async def get_customer(
    customer_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.view"))
):
    """Get customer details"""
    service = CustomerService(db)
    customer = await service.get_customer(customer_id)
    
    if not customer:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Customer not found"
        )
    
    return customer


@router.get("/customers/lookup/{identifier}", response_model=CustomerResponse)
async def lookup_customer(
    identifier: str,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.view"))
):
    """Lookup customer by NIN, Passport, or Phone"""
    service = CustomerService(db)
    customer = await service.lookup_customer(identifier)
    
    if not customer:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Customer not found"
        )
    
    return customer


@router.patch("/customers/{customer_id}", response_model=CustomerResponse)
async def update_customer(
    customer_id: int,
    request: CustomerUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.edit"))
):
    """Update customer details"""
    service = CustomerService(db)
    customer = await service.get_customer(customer_id)
    
    if not customer:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Customer not found"
        )
    
    # Update only provided fields
    if request.full_name is not None:
        customer.full_name = request.full_name
    if request.phone_number is not None:
        customer.phone_number = request.phone_number
    if request.email is not None:
        customer.email = request.email
    if request.address is not None:
        customer.address = request.address
    if request.is_child is not None:
        customer.is_child = request.is_child
    if request.nationality is not None:
        customer.nationality = request.nationality
    if request.nin is not None:
        customer.nin = request.nin
    if request.passport_number is not None:
        customer.passport_number = request.passport_number
    if request.gender is not None:
        customer.gender = request.gender
    if request.date_of_birth is not None:
        customer.date_of_birth = request.date_of_birth
    if request.parent_id is not None:
        customer.parent_id = request.parent_id
    
    db.add(customer)
    await db.commit()
    await db.refresh(customer)
    
    return customer


@router.get("/customers", response_model=List[CustomerResponse])
async def list_customers(
    skip: int = 0,
    limit: int = 50,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.view"))
):
    service = CustomerService(db)
    customers = await service.list_customers(skip=skip, limit=limit)
    return customers


@router.put("/customers/{customer_id}", response_model=CustomerResponse)
async def put_customer(
    customer_id: int,
    request: CustomerUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.edit"))
):
    service = CustomerService(db)
    updated = await service.update_customer(customer_id, request.model_dump())
    if not updated:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Customer not found")
    return updated


@router.delete("/customers/{customer_id}")
async def delete_customer(
    customer_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.delete"))
):
    service = CustomerService(db)
    ok = await service.deactivate_customer(customer_id)
    if not ok:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Customer not found")
    return {"status": "deactivated"}


@router.get("/customers/search", response_model=List[CustomerResponse])
async def search_customers(
    q: str,
    skip: int = 0,
    limit: int = 50,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.view"))
):
    service = CustomerService(db)
    return await service.search_customers(q, skip=skip, limit=limit)


@router.get("/customers/{customer_id}/profile", response_model=CustomerProfileResponse)
async def customer_profile(
    customer_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.view"))
):
    service = CustomerService(db)
    profile = await service.get_customer_profile(customer_id)
    if not profile:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Customer not found")
    return profile


@router.get("/customers/{customer_id}/transactions", response_model=List[TransactionResponse])
async def customer_transactions(
    customer_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.view"))
):
    service = CustomerService(db)
    txs = await service.get_customer_transactions(customer_id)
    return txs


@router.get("/top-customers", response_model=List[TopCustomerResponse])
async def top_customers(
    limit: int = 10,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.view"))
):
    service = CustomerService(db)
    customers = await service.get_top_customers(limit=limit)
    return customers


@router.get("/vip-customers", response_model=List[CustomerResponse])
async def vip_customers(
    min_spent: Optional[float] = 1000000.0,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.view"))
):
    service = CustomerService(db)
    customers = await service.get_vip_customers(min_spent=min_spent)
    return customers


@router.get("/customers/{customer_id}/orders", response_model=CustomerOrdersResponse)
async def get_customer_orders_crm(
    customer_id: int,
    skip: int = 0,
    limit: Optional[int] = None,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(check_permission("crm.view"))
):
    """Get customer orders history and count"""
    from sqlalchemy import select, func
    from app.models import RestaurantOrder
    
    # Verify customer exists
    customer_service = CustomerService(db)
    customer = await customer_service.get_customer(customer_id)
    if not customer:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Customer not found")
        
    order_service = RestaurantOrderService(db)
    orders = await order_service.get_customer_orders(customer_id, skip=skip, limit=limit)
    
    # Also count total orders
    count_result = await db.execute(
        select(func.count(RestaurantOrder.order_id))
        .where(RestaurantOrder.customer_id == customer_id)
    )
    total_count = int(count_result.scalar_one())
    
    return {
        "customer_id": customer_id,
        "total_orders": total_count,
        "orders": orders
    }


@router.post("/customers/password-reset/request", status_code=status.HTTP_200_OK)
async def request_customer_password_reset(
    request: ForgotPasswordRequest,
    db: AsyncSession = Depends(get_db)
):
    """Request a password reset link for a customer to be sent via email"""
    from app.repositories import CustomerRepository
    repo = CustomerRepository(db)
    customer = await repo.get_by_email_or_phone(email=request.email)
    if not customer:
        return {"message": "If the email is registered in our system, a password reset link has been sent."}
        
    auth_service = AuthService(db)
    await auth_service.request_password_reset(request.email)
    return {"message": "If the email is registered in our system, a password reset link has been sent."}


@router.post("/customers/password-reset/confirm", status_code=status.HTTP_200_OK)
async def confirm_customer_password_reset(
    request: ResetPasswordConfirm,
    db: AsyncSession = Depends(get_db)
):
    """Confirm a customer's password reset using the token received via email"""
    auth_service = AuthService(db)
    success = await auth_service.confirm_password_reset(request.token, request.new_password)
    if not success:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired reset token."
        )
    return {"message": "Customer password has been reset successfully."}
