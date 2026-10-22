"""
Pydantic schemas for request/response validation
"""
from pydantic import BaseModel, ConfigDict, Field, EmailStr, field_validator, model_validator
from datetime import datetime, date, time
from typing import Optional, List, Any, Union
from decimal import Decimal


# =====================================================================
# AUTH SCHEMAS
# =====================================================================

class UserRegisterRequest(BaseModel):
    full_name: str
    email: EmailStr
    phone_number: Optional[str] = None
    password: str
    confirm_password: str
    role_ids: Optional[List[int]] = Field(default=None, description="Optional role IDs (leave empty for default Customer role)")
    is_staff: Optional[bool] = False
    verification_token: Optional[str] = None

    @field_validator("role_ids", mode="before")
    @classmethod
    def validate_role_ids(cls, v):
        if not v:
            return None
        if isinstance(v, list):
            filtered = [int(r) for r in v if isinstance(r, (int, str)) and str(r).isdigit() and int(r) > 0]
            return filtered if filtered else None
        return v
    
    @field_validator("password")
    @classmethod
    def validate_password(cls, v):
        if len(v) < 8:
            raise ValueError("Password must be at least 8 characters")
        return v


class EmailVerificationRequest(BaseModel):
    email: EmailStr


class EmailVerificationVerify(BaseModel):
    email: EmailStr
    code: str = Field(..., min_length=4, max_length=6, description="4-digit verification code")


class EmailVerificationResponse(BaseModel):
    status: str = "success"
    message: str
    email: EmailStr
    expires_in_seconds: Optional[int] = None
    resend_cooldown_seconds: Optional[int] = None
    verification_token: Optional[str] = None


class UserLoginRequest(BaseModel):
    email: EmailStr
    password: str


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int
    user_id: Optional[int] = None
    full_name: Optional[str] = None
    email: Optional[EmailStr] = None
    is_staff: Optional[bool] = False
    customer_id: Optional[int] = None
    roles: Optional[List[str]] = []
    permissions: Optional[List[str]] = []


class RefreshTokenRequest(BaseModel):
    refresh_token: str


class LogoutRequest(BaseModel):
    refresh_token: str


# =====================================================================
# USER SCHEMAS
# =====================================================================

class UserBase(BaseModel):
    full_name: str
    email: Optional[EmailStr] = None
    phone_number: Optional[str] = None
    is_staff: Optional[bool] = False
    is_active: Optional[bool] = True


class UserCreate(UserBase):
    password: str


class UserUpdate(BaseModel):
    full_name: Optional[str] = None
    email: Optional[EmailStr] = None
    phone_number: Optional[str] = None
    password: Optional[str] = None
    is_staff: Optional[bool] = None
    is_active: Optional[bool] = None
    role_ids: Optional[List[int]] = None


class UserResponse(UserBase):
    user_id: int
    last_login_at: Optional[datetime] = None
    roles: Optional[List[str]] = []
    
    @model_validator(mode="before")
    @classmethod
    def extract_roles(cls, data: Any) -> Any:
        if isinstance(data, dict):
            return data
            
        roles_list = []
        if hasattr(data, "roles") and data.roles:
            roles_list = [ur.role.role_name for ur in data.roles if ur.role]
            
        # Create dictionary from ORM attributes
        return {
            "user_id": data.user_id,
            "full_name": data.full_name,
            "email": data.email,
            "phone_number": data.phone_number,
            "is_staff": data.is_staff,
            "is_active": data.is_active,
            "last_login_at": data.last_login_at,
            "roles": roles_list
        }

    class Config:
        from_attributes = True


# =====================================================================
# CUSTOMER SCHEMAS
# =====================================================================

class CustomerBase(BaseModel):
    full_name: str
    phone_number: Optional[str] = None
    email: Optional[EmailStr] = None
    gender: Optional[str] = None
    date_of_birth: Optional[date] = None
    nationality: Optional[str] = None
    address: Optional[str] = None
    nin: Optional[str] = None
    passport_number: Optional[str] = None
    customer_type: Optional[str] = "Registered"
    is_contract_client: Optional[bool] = False
    is_active: Optional[bool] = True
    is_child: Optional[bool] = False
    parent_id: Optional[int] = None


class CustomerCreate(CustomerBase):
    user_id: Optional[int] = None
    total_spent: Optional[Decimal] = Decimal(0)
    visit_count: Optional[int] = 0
    loyalty_points: Optional[int] = 0


class CustomerRegisterRequest(BaseModel):
    full_name: str
    email: EmailStr
    phone_number: str
    password: str
    confirm_password: str
    gender: Optional[str] = None
    date_of_birth: Optional[date] = None
    nationality: Optional[str] = None
    address: Optional[str] = None
    nin: Optional[str] = None
    passport_number: Optional[str] = None

    @field_validator("password")
    @classmethod
    def validate_password(cls, v):
        if len(v) < 6:
            raise ValueError("Password must be at least 6 characters")
        return v



class CustomerUpdate(BaseModel):
    full_name: Optional[str] = None
    phone_number: Optional[str] = None
    email: Optional[EmailStr] = None
    gender: Optional[str] = None
    date_of_birth: Optional[date] = None
    nationality: Optional[str] = None
    address: Optional[str] = None
    nin: Optional[str] = None
    passport_number: Optional[str] = None
    customer_type: Optional[str] = None
    is_contract_client: Optional[bool] = None
    is_active: Optional[bool] = None
    is_child: Optional[bool] = None
    parent_id: Optional[int] = None


class CustomerResponse(CustomerBase):
    customer_id: int
    customer_code: str
    user_id: Optional[int] = None
    total_spent: Decimal
    visit_count: int
    loyalty_points: int
    created_at: datetime
    updated_at: datetime
    
    class Config:
        from_attributes = True


# =====================================================================
# ROLES AND PERMISSIONS SCHEMAS
# =====================================================================

class PermissionResponse(BaseModel):
    permission_id: int
    group_id: Optional[int] = None
    permission_key: str
    display_name: str
    description: Optional[str] = None
    is_active: Optional[bool] = True

    class Config:
        from_attributes = True


class PermissionGroupResponse(BaseModel):
    group_id: int
    group_name: str
    permissions: List[PermissionResponse] = []

    class Config:
        from_attributes = True


class RolePermissionResponse(BaseModel):
    role_permission_id: int
    role_id: int
    permission_id: int
    permission: Optional[PermissionResponse] = None

    class Config:
        from_attributes = True


class RoleResponse(BaseModel):
    role_id: int
    role_name: str
    description: Optional[str] = None
    parent_role_id: Optional[int] = None
    is_active: bool
    is_system_role: bool
    permissions: List[RolePermissionResponse] = []

    class Config:
        from_attributes = True


class RoleCreate(BaseModel):
    role_name: str
    description: Optional[str] = None
    parent_role_id: Optional[int] = None
    is_active: Optional[bool] = True
    is_system_role: Optional[bool] = False
    permission_ids: Optional[List[int]] = []


class RoleUpdate(BaseModel):
    role_name: Optional[str] = None
    description: Optional[str] = None
    parent_role_id: Optional[int] = None
    is_active: Optional[bool] = None
    permission_ids: Optional[List[int]] = None


class UserRoleAssign(BaseModel):
    role_id: int
    expires_at: Optional[datetime] = None


class RolePermissionAssign(BaseModel):
    permission_ids: List[int]


class TransactionResponse(BaseModel):
    type: str
    reference_id: int
    amount: Optional[Decimal] = None
    currency: Optional[str] = None
    date: datetime
    description: Optional[str] = None


class CustomerProfileResponse(CustomerResponse):
    num_restaurant_orders: int
    num_accommodation_reservations: int
    num_conference_reservations: int
    recent_transactions: List[TransactionResponse] = []
    reviews: Optional[List[str]] = []
    customer_tier: Optional[str] = None


class TopCustomerResponse(BaseModel):
    customer_id: int
    customer_code: str
    full_name: str
    total_spent: Decimal

    class Config:
        from_attributes = True


# =====================================================================
# RESTAURANT SCHEMAS
# =====================================================================

class MenuCategoryResponse(BaseModel):
    category_id: int
    category_name: str
    description: Optional[str] = None
    image_url: Optional[str] = None
    sort_order: int
    is_active: bool
    
    class Config:
        from_attributes = True


class MenuCategoryCreate(BaseModel):
    category_name: str
    description: Optional[str] = None
    image_url: Optional[str] = None
    sort_order: Optional[int] = 0
    is_active: Optional[bool] = True


class MenuCategoryUpdate(BaseModel):
    category_name: Optional[str] = None
    description: Optional[str] = None
    image_url: Optional[str] = None
    sort_order: Optional[int] = None
    is_active: Optional[bool] = None


class MenuExtraResponse(BaseModel):
    extra_id: int
    extra_name: str
    price: Decimal
    is_available: bool
    image_url: Optional[str] = None
    
    class Config:
        from_attributes = True


class MenuChoiceCreate(BaseModel):
    choice_name: str
    price: Optional[Decimal] = None
    is_available: Optional[bool] = True


class MenuChoiceUpdate(BaseModel):
    choice_name: Optional[str] = None
    price: Optional[Decimal] = None
    is_available: Optional[bool] = None


class MenuChoiceResponse(BaseModel):
    choice_id: int
    menu_item_id: int
    choice_name: str
    price: Optional[Decimal] = None
    is_available: bool
    
    class Config:
        from_attributes = True


class MenuAccompanimentCreate(BaseModel):
    accompaniment_name: str
    price: Optional[Decimal] = None
    is_available: Optional[bool] = True


class MenuAccompanimentUpdate(BaseModel):
    accompaniment_name: Optional[str] = None
    price: Optional[Decimal] = None
    is_available: Optional[bool] = None


class MenuAccompanimentResponse(BaseModel):
    accompaniment_id: int
    menu_item_id: int
    accompaniment_name: str
    price: Optional[Decimal] = None
    is_available: bool
    
    class Config:
        from_attributes = True


class MenuExtraUpdate(BaseModel):
    extra_name: Optional[str] = None
    price: Optional[Decimal] = None
    is_available: Optional[bool] = None
    image_url: Optional[str] = None


class MenuItemResponse(BaseModel):
    menu_item_id: int
    category_id: int
    item_name: str
    description: Optional[str] = None
    price: Decimal
    quantity: int
    image_url: Optional[str] = None
    allergen_info: Optional[str] = None
    preparation_time: Optional[int] = None
    is_vat_inclusive: Optional[bool] = True
    is_available: bool
    is_active: bool
    extras: Optional[List[MenuExtraResponse]] = []
    choices: Optional[List[MenuChoiceResponse]] = []
    accompaniments: Optional[List[MenuAccompanimentResponse]] = []
    
    class Config:
        from_attributes = True


class MenuItemCreate(BaseModel):
    category_id: int
    item_name: str
    description: Optional[str] = None
    price: Decimal
    quantity: Optional[int] = 0
    image_url: Optional[str] = None
    allergen_info: Optional[str] = None
    preparation_time: Optional[int] = None
    is_vat_inclusive: Optional[bool] = True
    is_available: Optional[bool] = True
    is_active: Optional[bool] = True


class MenuItemUpdate(BaseModel):
    category_id: Optional[int] = None
    item_name: Optional[str] = None
    description: Optional[str] = None
    price: Optional[Decimal] = None
    quantity: Optional[int] = None
    image_url: Optional[str] = None
    allergen_info: Optional[str] = None
    preparation_time: Optional[int] = None
    is_vat_inclusive: Optional[bool] = None
    is_available: Optional[bool] = None
    is_active: Optional[bool] = None


class MenuExtraCreate(BaseModel):
    extra_name: str
    price: Decimal = 0
    is_available: Optional[bool] = True
    image_url: Optional[str] = None


class MenuExtraResponse(BaseModel):
    extra_id: int
    extra_name: str
    price: Decimal
    is_available: bool
    
    class Config:
        from_attributes = True


class OrderItemExtraCreate(BaseModel):
    extra_id: int
    quantity: int = 1


class OrderItemCreate(BaseModel):
    menu_item_id: int
    quantity: int = 1
    special_notes: Optional[str] = None
    choice_id: Optional[int] = None
    accompaniment_id: Optional[int] = None
    extras: Optional[List[OrderItemExtraCreate]] = None


class RestaurantOrderCreate(BaseModel):
    customer_id: Optional[int] = None
    seating_location: Optional[str] = None
    delivery_option: str = "Premises"
    delivery_address: Optional[str] = None
    delivery_lat: Optional[Decimal] = None
    delivery_lng: Optional[Decimal] = None
    delivery_charge: Optional[Decimal] = None
    preferred_time: Optional[datetime] = None
    special_instr: Optional[str] = None
    allergy_info: Optional[str] = None
    assigned_waiter: Optional[int] = None
    payment_status: Optional[str] = "Pending"
    amount_paid: Optional[Decimal] = None
    items: List[OrderItemCreate]


class RestaurantOrderUpdate(BaseModel):
    order_status: Optional[str] = None
    payment_status: Optional[str] = None
    amount_paid: Optional[Decimal] = None
    seating_location: Optional[str] = None
    delivery_option: Optional[str] = None
    delivery_address: Optional[str] = None
    delivery_lat: Optional[Decimal] = None
    delivery_lng: Optional[Decimal] = None
    delivery_charge: Optional[Decimal] = None
    preferred_time: Optional[datetime] = None
    special_instr: Optional[str] = None
    allergy_info: Optional[str] = None
    assigned_waiter: Optional[int] = None
    tracking_number: Optional[str] = None


class OrderItemExtraResponse(BaseModel):
    order_item_extra_id: int
    extra_id: int
    quantity: int
    unit_price: Decimal
    total_price: Decimal
    extra: Optional[MenuExtraResponse] = None
    
    class Config:
        from_attributes = True


class MenuItemSummary(BaseModel):
    menu_item_id: int
    name: str
    price: Decimal
    
    class Config:
        from_attributes = True


class MenuChoiceSummary(BaseModel):
    choice_id: int
    name: str
    price: Optional[Decimal] = None
    
    class Config:
        from_attributes = True


class MenuAccompanimentSummary(BaseModel):
    accompaniment_id: int
    name: str
    price: Optional[Decimal] = None
    
    class Config:
        from_attributes = True


class OrderItemResponse(BaseModel):
    order_item_id: int
    menu_item_id: int
    quantity: int
    unit_price: Decimal
    total_price: Decimal
    special_notes: Optional[str] = None
    choice_id: Optional[int] = None
    accompaniment_id: Optional[int] = None
    
    menu_item: Optional[MenuItemSummary] = None
    choice: Optional[MenuChoiceSummary] = None
    accompaniment: Optional[MenuAccompanimentSummary] = None
    extras: List[OrderItemExtraResponse] = []
    
    class Config:
        from_attributes = True


class RestaurantOrderResponse(BaseModel):
    order_id: int
    customer_id: Optional[int] = None
    order_number: str
    seating_location: Optional[str] = None
    delivery_option: Optional[str] = None
    delivery_address: Optional[str] = None
    delivery_lat: Optional[Decimal] = None
    delivery_lng: Optional[Decimal] = None
    delivery_distance_km: Optional[Decimal] = Decimal(0)
    price_per_km_used: Optional[Decimal] = Decimal(0)
    delivery_charge: Optional[Decimal] = Decimal(0)
    tax_amount: Optional[Decimal] = Decimal(0)
    preferred_time: Optional[datetime] = None
    special_instr: Optional[str] = None
    allergy_info: Optional[str] = None
    sub_total: Optional[Decimal] = Decimal(0)
    total_amount: Optional[Decimal] = Decimal(0)
    amount_paid: Optional[Decimal] = Decimal(0)
    balance_due: Optional[Decimal] = Decimal(0)
    order_status: Optional[str] = "Pending"
    payment_status: Optional[str] = "Pending"
    assigned_waiter: Optional[int] = None
    tracking_number: Optional[str] = None
    items: List[OrderItemResponse]
    created_at: datetime
    updated_at: datetime
    cancelled_at: Optional[datetime] = None
    cancel_reason: Optional[str] = None
    
    class Config:
        from_attributes = True


class DeliveryPricingCreate(BaseModel):
    restaurant_lat: Decimal
    restaurant_lng: Decimal
    price_per_km: Decimal
    minimum_delivery_fee: Optional[Decimal] = None
    maximum_delivery_distance_km: Optional[Decimal] = None
    is_active: Optional[bool] = True


class DeliveryPricingUpdate(BaseModel):
    restaurant_lat: Optional[Decimal] = None
    restaurant_lng: Optional[Decimal] = None
    price_per_km: Optional[Decimal] = None
    minimum_delivery_fee: Optional[Decimal] = None
    maximum_delivery_distance_km: Optional[Decimal] = None
    is_active: Optional[bool] = None


class DeliveryPricingResponse(BaseModel):
    pricing_id: int
    restaurant_lat: Decimal
    restaurant_lng: Decimal
    price_per_km: Decimal
    minimum_delivery_fee: Optional[Decimal] = None
    maximum_delivery_distance_km: Optional[Decimal] = None
    is_active: bool
    created_at: datetime
    updated_at: datetime
    
    class Config:
        from_attributes = True


class DeliveryCalculationRequest(BaseModel):
    delivery_lat: Decimal
    delivery_lng: Decimal


class DeliveryCalculationResponse(BaseModel):
    is_deliverable: bool
    distance_km: Optional[Decimal] = None
    price_per_km: Optional[Decimal] = None
    delivery_charge: Optional[Decimal] = None
    message: str


class CustomerOrdersResponse(BaseModel):
    customer_id: int
    total_orders: int
    orders: List[RestaurantOrderResponse]

    class Config:
        from_attributes = True


# =====================================================================
# ACCOMMODATION SCHEMAS
# =====================================================================

class RoomCategoryPhotoResponse(BaseModel):
    photo_id: int
    photo_url: str
    
    class Config:
        from_attributes = True


class BedItem(BaseModel):
    type: str
    quantity: int = Field(default=1, ge=1)

    @model_validator(mode='before')
    @classmethod
    def map_bed_type(cls, data):
        if hasattr(data, 'bed_type'):
            return {"type": data.bed_type, "quantity": getattr(data, 'quantity', 1)}
        if isinstance(data, dict):
            if 'bed_type' in data and 'type' not in data:
                data['type'] = data['bed_type']
        return data

    class Config:
        from_attributes = True


class ImageItem(BaseModel):
    url: str
    is_primary: bool = False

    @model_validator(mode='before')
    @classmethod
    def map_image(cls, data):
        if isinstance(data, str):
            return {"url": data, "is_primary": False}
        if hasattr(data, 'image_url'):
            return {"url": data.image_url, "is_primary": getattr(data, 'is_primary', False)}
        if hasattr(data, 'photo_url'):
            return {"url": data.photo_url, "is_primary": getattr(data, 'is_primary', False)}
        if isinstance(data, dict):
            if 'image_url' in data and 'url' not in data:
                data['url'] = data['image_url']
            elif 'photo_url' in data and 'url' not in data:
                data['url'] = data['photo_url']
        return data

    class Config:
        from_attributes = True


class RoomPhotoResponse(BaseModel):
    photo_id: Optional[int] = None
    photo_url: str
    caption: Optional[str] = None
    sort_order: int = 0

    @model_validator(mode='before')
    @classmethod
    def map_photo(cls, data):
        if hasattr(data, 'image_url'):
            return {
                "photo_id": getattr(data, 'id', None),
                "photo_url": data.image_url,
                "caption": getattr(data, 'caption', None),
                "sort_order": getattr(data, 'display_order', 0)
            }
        return data

    class Config:
        from_attributes = True


class AmenityCategoryBase(BaseModel):
    name: str
    description: Optional[str] = None
    is_active: Optional[bool] = True


class AmenityCategoryCreate(AmenityCategoryBase):
    pass


class AmenityCategoryUpdate(BaseModel):
    name: Optional[str] = None
    description: Optional[str] = None
    is_active: Optional[bool] = None


class AmenityCategoryResponse(AmenityCategoryBase):
    category_id: int
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True


class AmenityBase(BaseModel):
    category_id: Optional[int] = None
    name: str
    description: Optional[str] = None
    icon: Optional[str] = None
    is_active: Optional[bool] = True


class AmenityCreate(AmenityBase):
    pass


class AmenityUpdate(BaseModel):
    category_id: Optional[int] = None
    name: Optional[str] = None
    description: Optional[str] = None
    icon: Optional[str] = None
    is_active: Optional[bool] = None


class AmenityResponse(AmenityBase):
    amenity_id: int
    category: Optional[AmenityCategoryResponse] = None
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True


class RoomAmenityItem(BaseModel):
    id: int
    name: str
    description: Optional[str] = None
    icon: Optional[str] = None
    category_id: Optional[int] = None
    category_name: Optional[str] = None
    category: Optional[AmenityCategoryResponse] = None

    class Config:
        from_attributes = True


class GroupedRoomAmenity(BaseModel):
    category_id: Optional[int] = None
    category_name: str
    category_description: Optional[str] = None
    amenities: List[RoomAmenityItem]


class RoomRatePlanBase(BaseModel):
    rate_name: str
    rate_code: Optional[str] = None
    description: Optional[str] = None
    price: Decimal
    pricing_basis: Optional[str] = "PER_NIGHT"
    meal_plan: Optional[str] = None
    cancellation_policy: Optional[str] = None
    includes_breakfast: Optional[bool] = False
    includes_wifi: Optional[bool] = False
    includes_gym: Optional[bool] = False
    includes_spa: Optional[bool] = False
    includes_parking: Optional[bool] = False
    taxes_included: Optional[bool] = False
    fees_included: Optional[bool] = False
    refundable: Optional[bool] = False
    minimum_nights: Optional[int] = 1
    maximum_nights: Optional[int] = None
    valid_from: Optional[date] = None
    valid_to: Optional[date] = None
    is_active: Optional[bool] = True


class RoomRatePlanCreate(RoomRatePlanBase):
    pass


class RoomRatePlanUpdate(BaseModel):
    rate_name: Optional[str] = None
    rate_code: Optional[str] = None
    description: Optional[str] = None
    price: Optional[Decimal] = None
    pricing_basis: Optional[str] = None
    meal_plan: Optional[str] = None
    cancellation_policy: Optional[str] = None
    includes_breakfast: Optional[bool] = None
    includes_wifi: Optional[bool] = None
    includes_gym: Optional[bool] = None
    includes_spa: Optional[bool] = None
    includes_parking: Optional[bool] = None
    taxes_included: Optional[bool] = None
    fees_included: Optional[bool] = None
    refundable: Optional[bool] = None
    minimum_nights: Optional[int] = None
    maximum_nights: Optional[int] = None
    valid_from: Optional[date] = None
    valid_to: Optional[date] = None
    is_active: Optional[bool] = None


class RoomRatePlanResponse(RoomRatePlanBase):
    rate_id: int
    room_category_id: int
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True


class PolicyBase(BaseModel):
    policy_type: str
    title: str
    description: Optional[str] = None
    is_active: Optional[bool] = True

class PolicyCreate(PolicyBase):
    pass

class PolicyUpdate(BaseModel):
    policy_type: Optional[str] = None
    title: Optional[str] = None
    description: Optional[str] = None
    is_active: Optional[bool] = None

class PolicyResponse(PolicyBase):
    policy_id: int
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class RoomPolicyBase(BaseModel):
    policy_id: int
    value: Optional[str] = None
    is_active: Optional[bool] = True


class RoomPolicyCreate(RoomPolicyBase):
    pass


class RoomPolicyUpdate(BaseModel):
    policy_id: Optional[int] = None
    value: Optional[str] = None
    is_active: Optional[bool] = None


class RoomPolicyResponse(RoomPolicyBase):
    id: int
    room_category_id: int
    policy: PolicyResponse
    created_at: datetime
    updated_at: datetime

    model_config = ConfigDict(from_attributes=True)


class RoomCategoryResponse(BaseModel):
    room_category_id: int
    category_name: str
    description: Optional[str] = None
    base_rate: Decimal
    base_rate_usd: Optional[Decimal] = None
    room_size: Optional[Union[float, str]] = None
    room_size_unit: Optional[str] = "m²"
    max_occupancy: Optional[int] = None
    available_count: Optional[int] = 0
    image_url: Optional[str] = None
    is_active: bool = True
    amenities: List[Any] = []
    beds: List[Any] = []
    views: List[str] = []
    bathroom_features: List[str] = []
    room_facilities: List[str] = []
    images: List[Any] = []
    photos: List[Any] = []
    available_rates: List[Any] = []
    policies: List[Any] = []

    @model_validator(mode='before')
    @classmethod
    def map_category_orm(cls, data):
        if isinstance(data, dict):
            return data
        
        if hasattr(data, 'room_category_id'):
            d = getattr(data, '__dict__', {})
            beds_raw = d.get('beds', []) or []
            beds_val = []
            for b in beds_raw:
                if isinstance(b, dict):
                    beds_val.append(b)
                elif hasattr(b, '__dict__'):
                    beds_val.append({
                        'id': getattr(b, 'id', None),
                        'room_category_id': getattr(b, 'room_category_id', None),
                        'type': getattr(b, 'bed_type', 'King Bed'),
                        'bed_type': getattr(b, 'bed_type', 'King Bed'),
                        'quantity': getattr(b, 'quantity', 1)
                    })

            views_raw = d.get('views', []) or []
            views_val = [v.view_name if hasattr(v, 'view_name') else (v.get('view_name') if isinstance(v, dict) else str(v)) for v in views_raw]
            bf_raw = d.get('bathroom_features', []) or []
            bf_val = [f.feature_name if hasattr(f, 'feature_name') else (f.get('feature_name') if isinstance(f, dict) else str(f)) for f in bf_raw]
            rf_raw = d.get('room_facilities', []) or []
            rf_val = [f.facility_name if hasattr(f, 'facility_name') else (f.get('facility_name') if isinstance(f, dict) else str(f)) for f in rf_raw]
            
            imgs_raw = d.get('images', None) if 'images' in d else (d.get('photos', None) if 'photos' in d else [])
            imgs_val = []
            if imgs_raw:
                for img in imgs_raw:
                    if isinstance(img, dict):
                        imgs_val.append(img)
                    elif hasattr(img, '__dict__'):
                        imgs_val.append({
                            'id': getattr(img, 'id', getattr(img, 'photo_id', None)),
                            'room_category_id': getattr(img, 'room_category_id', None),
                            'image_url': getattr(img, 'image_url', getattr(img, 'photo_url', '')),
                            'photo_url': getattr(img, 'photo_url', getattr(img, 'image_url', '')),
                            'display_order': getattr(img, 'display_order', 0),
                            'is_primary': getattr(img, 'is_primary', False),
                            'caption': getattr(img, 'caption', None)
                        })
                
            grouped_amenities = []
            amenity_assignments = data.__dict__.get('amenity_assignments') or []
            if amenity_assignments:
                cat_dict = {}
                for assignment in amenity_assignments:
                    am = assignment.__dict__.get('amenity') if hasattr(assignment, '__dict__') else None
                    if not am: continue
                    cat = am.__dict__.get('category') if hasattr(am, '__dict__') else None
                    
                    cat_id = cat.category_id if cat else 0
                    cat_name = cat.name if cat else "Other Room Amenities"
                    cat_desc = cat.description if cat else None
                    
                    if cat_id not in cat_dict:
                        cat_dict[cat_id] = {
                            "category_id": cat_id if cat_id != 0 else None,
                            "category_name": cat_name,
                            "category_description": cat_desc,
                            "amenities": []
                        }
                    
                    cat_obj = None
                    if cat:
                        cat_obj = {
                            "category_id": cat.category_id,
                            "name": cat.name,
                            "description": cat.description,
                            "is_active": cat.is_active,
                            "created_at": getattr(cat, 'created_at', None),
                            "updated_at": getattr(cat, 'updated_at', None)
                        }

                    cat_dict[cat_id]["amenities"].append({
                        "id": am.amenity_id,
                        "name": am.name,
                        "description": am.description,
                        "icon": am.icon,
                        "category_id": cat_id if cat_id != 0 else None,
                        "category_name": cat_name,
                        "category": cat_obj
                    })
                
                grouped_amenities = sorted(cat_dict.values(), key=lambda x: (x["category_id"] is None, x["category_name"]))
            
            final_amenities = grouped_amenities

            rates_raw = d.get('available_rates', []) or []
            rates_val = []
            if rates_raw:
                for r in rates_raw:
                    if isinstance(r, dict):
                        rates_val.append(r)
                    elif hasattr(r, '__dict__'):
                        rates_val.append({
                            'rate_id': getattr(r, 'rate_id', None),
                            'room_category_id': getattr(r, 'room_category_id', None),
                            'rate_name': getattr(r, 'rate_name', ''),
                            'rate_code': getattr(r, 'rate_code', None),
                            'description': getattr(r, 'description', None),
                            'price': float(getattr(r, 'price', 0) or 0),
                            'currency': getattr(r, 'currency', 'USD'),
                            'pricing_basis': getattr(r, 'pricing_basis', 'PER_NIGHT'),
                            'meal_plan': getattr(r, 'meal_plan', None),
                            'cancellation_policy': getattr(r, 'cancellation_policy', None),
                            'includes_breakfast': getattr(r, 'includes_breakfast', False),
                            'includes_wifi': getattr(r, 'includes_wifi', False),
                            'includes_gym': getattr(r, 'includes_gym', False),
                            'includes_spa': getattr(r, 'includes_spa', False),
                            'includes_parking': getattr(r, 'includes_parking', False),
                            'taxes_included': getattr(r, 'taxes_included', False),
                            'fees_included': getattr(r, 'fees_included', False),
                            'refundable': getattr(r, 'refundable', False),
                            'minimum_nights': getattr(r, 'minimum_nights', 1),
                            'maximum_nights': getattr(r, 'maximum_nights', None),
                            'valid_from': getattr(r, 'valid_from', None),
                            'valid_to': getattr(r, 'valid_to', None),
                            'is_active': getattr(r, 'is_active', True),
                        })
            if not rates_val:
                b_rate = float(getattr(data, 'base_rate', 250000.0) or 250000.0)
                rates_val = [
                    {
                        "rate_id": 1,
                        "room_category_id": data.room_category_id,
                        "rate_name": "Standard Flex Rate",
                        "rate_code": "FLEX",
                        "description": "Free cancellation up to 24h before stay • Pay at check-in",
                        "price": b_rate,
                        "currency": "UGX",
                        "pricing_basis": "PER_NIGHT",
                        "meal_plan": "Room Only",
                        "cancellation_policy": "Free cancellation up to 24 hours prior to arrival",
                        "includes_breakfast": False,
                        "includes_wifi": True,
                        "refundable": True,
                    },
                    {
                        "rate_id": 2,
                        "room_category_id": data.room_category_id,
                        "rate_name": "Gourmet Breakfast Package",
                        "rate_code": "BB",
                        "description": "Daily international buffet breakfast & lounge access included",
                        "price": round(b_rate * 1.15, 2),
                        "currency": "UGX",
                        "pricing_basis": "PER_NIGHT",
                        "meal_plan": "Breakfast Included",
                        "cancellation_policy": "Free cancellation up to 24 hours prior to arrival",
                        "includes_breakfast": True,
                        "includes_wifi": True,
                        "refundable": True,
                    },
                    {
                        "rate_id": 3,
                        "room_category_id": data.room_category_id,
                        "rate_name": "Non-Refundable Advance Saver",
                        "rate_code": "NREF",
                        "description": "Save 15% on immediate booking • Non-refundable",
                        "price": round(b_rate * 0.85, 2),
                        "currency": "UGX",
                        "pricing_basis": "PER_NIGHT",
                        "meal_plan": "Room Only",
                        "cancellation_policy": "Non-refundable upon booking confirmation",
                        "includes_breakfast": False,
                        "includes_wifi": True,
                        "refundable": False,
                    }
                ]

            policies_raw = d.get('policies', []) or []
            policies_val = []
            if policies_raw:
                for p in policies_raw:
                    if isinstance(p, dict):
                        policies_val.append(p)
                    elif hasattr(p, '__dict__'):
                        pol_obj = getattr(p, 'policy', None)
                        pol_dict = None
                        if pol_obj:
                            pol_dict = {
                                'policy_id': getattr(pol_obj, 'policy_id', None),
                                'policy_type': getattr(pol_obj, 'policy_type', ''),
                                'title': getattr(pol_obj, 'title', ''),
                                'description': getattr(pol_obj, 'description', None),
                                'is_active': getattr(pol_obj, 'is_active', True),
                                'created_at': getattr(pol_obj, 'created_at', None),
                                'updated_at': getattr(pol_obj, 'updated_at', None)
                            }
                        policies_val.append({
                            'id': getattr(p, 'id', None),
                            'room_category_id': getattr(p, 'room_category_id', None),
                            'policy_id': getattr(p, 'policy_id', None),
                            'value': getattr(p, 'value', None),
                            'is_active': getattr(p, 'is_active', True),
                            'policy': pol_dict
                        })
            if not policies_val:
                policies_val = [
                    {
                        "id": 1,
                        "room_category_id": data.room_category_id,
                        "policy_id": 1,
                        "value": "Check-in from 3:00 PM • Check-out until 12:00 PM",
                        "is_active": True,
                        "policy": {
                            "policy_id": 1,
                            "policy_type": "Check-in & Check-out",
                            "title": "Check-in & Check-out Hours",
                            "description": "Standard check-in starts at 3:00 PM; check-out is strictly until 12:00 PM.",
                            "is_active": True
                        }
                    },
                    {
                        "id": 2,
                        "room_category_id": data.room_category_id,
                        "policy_id": 2,
                        "value": "Free cancellation up to 24h prior to arrival",
                        "is_active": True,
                        "policy": {
                            "policy_id": 2,
                            "policy_type": "Cancellation",
                            "title": "Cancellation Guarantee",
                            "description": "Free cancellation up to 24 hours prior to arrival date with full refund.",
                            "is_active": True
                        }
                    },
                    {
                        "id": 3,
                        "room_category_id": data.room_category_id,
                        "policy_id": 3,
                        "value": "Pay online or at front desk check-in",
                        "is_active": True,
                        "policy": {
                            "policy_id": 3,
                            "policy_type": "Payment",
                            "title": "Payment & Pre-Authorization",
                            "description": "Card or Mobile Money payment required to confirm reservation.",
                            "is_active": True
                        }
                    },
                    {
                        "id": 4,
                        "room_category_id": data.room_category_id,
                        "policy_id": 4,
                        "value": "Children of all ages welcome",
                        "is_active": True,
                        "policy": {
                            "policy_id": 4,
                            "policy_type": "Children",
                            "title": "Children & Extra Bed Rules",
                            "description": "Complimentary baby cribs available upon request.",
                            "is_active": True
                        }
                    }
                ]

            # Determine main image_url
            img_url = None
            if imgs_val:
                for img in imgs_val:
                    url_val = getattr(img, 'image_url', getattr(img, 'photo_url', None)) if hasattr(img, '__dict__') else (img.get('image_url') or img.get('photo_url') if isinstance(img, dict) else str(img))
                    if url_val:
                        is_p = getattr(img, 'is_primary', False) if hasattr(img, '__dict__') else (img.get('is_primary', False) if isinstance(img, dict) else False)
                        if is_p or not img_url:
                            img_url = str(url_val)
            if not img_url:
                img_url = getattr(data, 'image_url', None) or "https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=600&q=80"

            # Calculate available count
            rooms_list = d.get('rooms', []) or []
            avail_cnt = sum(1 for r in rooms_list if getattr(r, 'room_status', '') == 'Available') if rooms_list else (getattr(data, 'available_count', 1) or 1)

            res = {
                'room_category_id': data.room_category_id,
                'category_name': data.category_name,
                'description': data.description or "Experience world-class luxury accommodation crafted with high-end architectural elegance.",
                'base_rate': getattr(data, 'base_rate', 0),
                'base_rate_usd': float(getattr(data, 'base_rate', 0) or 0),
                'room_size': getattr(data, 'room_size', None),
                'room_size_unit': getattr(data, 'room_size_unit', 'm²'),
                'max_occupancy': getattr(data, 'max_occupancy', 2),
                'available_count': avail_cnt,
                'image_url': img_url,
                'amenities': final_amenities,
                'is_active': data.is_active,
                'beds': beds_val,
                'views': views_val,
                'bathroom_features': bf_val,
                'room_facilities': rf_val,
                'images': imgs_val,
                'photos': imgs_val,
                'available_rates': rates_val,
                'policies': policies_val
            }
            return res
        return data

    class Config:
        from_attributes = True
class RoomResponse(BaseModel):
    id: int
    room_id: int
    room_category_id: int
    room_number: str
    room_name: Optional[str] = None
    building: Optional[str] = None
    wing: Optional[str] = None
    floor: Optional[str] = None
    room_status: str
    is_active: bool

    @model_validator(mode='before')
    @classmethod
    def map_room_orm(cls, data):
        if isinstance(data, dict):
            if 'id' not in data and 'room_id' in data:
                data['id'] = data['room_id']
            elif 'room_id' not in data and 'id' in data:
                data['room_id'] = data['id']
            return data
        
        if hasattr(data, 'room_id'):
            res = {
                'id': data.room_id,
                'room_id': data.room_id,
                'room_category_id': data.room_category_id,
                'room_number': data.room_number,
                'room_name': getattr(data, 'room_name', None),
                'building': getattr(data, 'building', None),
                'wing': getattr(data, 'wing', None),
                'floor': getattr(data, 'floor', None),
                'room_status': data.room_status,
                'is_active': data.is_active
            }
            return res
        return data

    class Config:
        from_attributes = True


class RoomCategoryCreate(BaseModel):
    category_name: str
    description: Optional[str] = None
    base_rate: Decimal
    room_size: Optional[float] = Field(None, gt=0)
    room_size_unit: Optional[str] = "m²"
    max_occupancy: int = Field(2, gt=0)
    is_vat_inclusive: Optional[bool] = True
    is_active: bool = True
    photos: Optional[List[str]] = []
    beds: List[BedItem] = []
    views: List[str] = []
    bathroom_features: List[str] = []
    room_facilities: List[str] = []
    images: List[Union[ImageItem, str]] = []
    amenity_ids: Optional[List[int]] = []
    amenities: Optional[List[Union[int, dict]]] = []
    available_rates: Optional[List[RoomRatePlanCreate]] = []
    rates: Optional[List[RoomRatePlanCreate]] = []
    price_rates: Optional[List[RoomRatePlanCreate]] = []
    policy_ids: Optional[List[int]] = []
    policies: Optional[List[Union[int, RoomPolicyCreate, dict]]] = []


class RoomCategoryUpdate(BaseModel):
    category_name: Optional[str] = None
    description: Optional[str] = None
    base_rate: Optional[Decimal] = None
    room_size: Optional[float] = Field(None, gt=0)
    room_size_unit: Optional[str] = None
    max_occupancy: Optional[int] = Field(None, gt=0)
    is_vat_inclusive: Optional[bool] = None
    is_active: Optional[bool] = None
    photos: Optional[List[str]] = None
    beds: Optional[List[BedItem]] = None
    views: Optional[List[str]] = None
    bathroom_features: Optional[List[str]] = None
    room_facilities: Optional[List[str]] = None
    images: Optional[List[Union[ImageItem, str]]] = None
    amenity_ids: Optional[List[int]] = None
    amenities: Optional[List[Union[int, dict]]] = None
    available_rates: Optional[List[RoomRatePlanCreate]] = None
    rates: Optional[List[RoomRatePlanCreate]] = None
    price_rates: Optional[List[RoomRatePlanCreate]] = None
    policy_ids: Optional[List[int]] = None
    policies: Optional[List[Union[int, RoomPolicyCreate, dict]]] = None


ALLOWED_ROOM_STATUSES = {"Available", "Occupied", "Reserved", "Maintenance", "Out of Service"}


class RoomCreate(BaseModel):
    room_category_id: int
    room_number: str
    room_name: Optional[str] = None
    building: Optional[str] = None
    wing: Optional[str] = None
    floor: Optional[str] = None
    room_status: str = "Available"
    is_active: bool = True

    @field_validator("room_status")
    @classmethod
    def validate_room_status(cls, v):
        if v not in ALLOWED_ROOM_STATUSES:
            raise ValueError(f"room_status must be one of: {', '.join(sorted(ALLOWED_ROOM_STATUSES))}")
        return v


class RoomUpdate(BaseModel):
    room_category_id: Optional[int] = None
    room_number: Optional[str] = None
    room_name: Optional[str] = None
    building: Optional[str] = None
    wing: Optional[str] = None
    floor: Optional[str] = None
    room_status: Optional[str] = None
    is_active: Optional[bool] = None

    @field_validator("room_status")
    @classmethod
    def validate_room_status(cls, v):
        if v is not None and v not in ALLOWED_ROOM_STATUSES:
            raise ValueError(f"room_status must be one of: {', '.join(sorted(ALLOWED_ROOM_STATUSES))}")
        return v



class GuestReservationDetail(BaseModel):
    guest_name: str
    phone_number: Optional[str] = None
    nationality: Optional[str] = None
    passport_number: Optional[str] = None
    nin: Optional[str] = None
    is_primary: bool = False
    is_child: bool = False
    customer_id: Optional[int] = None


class AccommodationReservationCreate(BaseModel):
    customer_id: int
    room_id: Optional[int] = None
    room_category_id: Optional[int] = None
    category_id: Optional[int] = None
    check_in_date: date
    check_out_date: date
    reservation_status: Optional[str] = "Pending"
    num_adults: int = 1
    num_children: int = 0
    special_requests: Optional[str] = None
    total_amount: Optional[Decimal] = None
    guests: List[GuestReservationDetail] = []


class GuestCheckInDetailCreate(BaseModel):
    guest_name: str
    nationality: Optional[str] = None
    phone_number: Optional[str] = None
    passport_number: Optional[str] = None
    is_primary: bool = False


class GuestCheckInDetailResponse(BaseModel):
    checkin_detail_id: int
    guest_name: str
    nationality: Optional[str] = None
    phone_number: Optional[str] = None
    passport_number: Optional[str] = None
    nin: Optional[str] = None
    is_primary: bool
    is_child: bool
    customer_id: Optional[int] = None

    class Config:
        from_attributes = True


class AccommodationReservationUpdate(BaseModel):
    room_id: Optional[int] = None
    room_category_id: Optional[int] = None
    category_id: Optional[int] = None
    reservation_status: Optional[str] = None
    payment_status: Optional[str] = None
    amount_paid: Optional[Decimal] = None


class AccommodationReservationResponse(BaseModel):
    reservation_id: int
    customer_id: int
    room_id: Optional[int] = None
    room_category_id: Optional[int] = None
    category_id: Optional[int] = None
    reservation_code: str
    check_in_date: date
    check_out_date: date
    num_nights: int
    total_amount: Decimal
    amount_paid: Decimal
    balance_due: Decimal
    reservation_status: str
    payment_status: str
    created_at: datetime
    updated_at: datetime
    guest_name: Optional[str] = None
    guest_email: Optional[str] = None
    guest_details: List[GuestCheckInDetailResponse] = []
    
    class Config:
        from_attributes = True


# =====================================================================
# CONFERENCE SCHEMAS
# =====================================================================

class ConferenceHallCreate(BaseModel):
    hall_name: str
    capacity: int
    standard_price: Optional[Decimal] = Decimal('0.00')
    hourly_rate: Optional[Decimal] = Decimal('0.00')
    half_day_rate: Optional[Decimal] = Decimal('0.00')
    full_day_rate: Optional[Decimal] = Decimal('0.00')
    description: Optional[str] = None
    image: Optional[str] = None
    photos: Optional[List[str]] = None
    main_photo_index: Optional[int] = 0
    facility_ids: Optional[List[int]] = None
    facilities: Optional[Any] = None


class ConferenceHallUpdate(BaseModel):
    hall_name: Optional[str] = None
    capacity: Optional[int] = None
    standard_price: Optional[Decimal] = None
    hourly_rate: Optional[Decimal] = None
    half_day_rate: Optional[Decimal] = None
    full_day_rate: Optional[Decimal] = None
    description: Optional[str] = None
    image: Optional[str] = None
    photos: Optional[List[str]] = None
    main_photo_index: Optional[int] = None
    is_active: Optional[bool] = None
    facility_ids: Optional[List[int]] = None
    facilities: Optional[Any] = None


class ConferenceHallResponse(BaseModel):
    hall_id: int
    hall_name: str
    capacity: int
    standard_price: Optional[Decimal] = Decimal('0.00')
    hourly_rate: Optional[Decimal] = Decimal('0.00')
    half_day_rate: Optional[Decimal] = Decimal('0.00')
    full_day_rate: Optional[Decimal] = Decimal('0.00')
    description: Optional[str] = None
    image: Optional[str] = None
    photos: Optional[List[str]] = None
    main_photo_index: Optional[int] = 0
    is_active: Optional[bool] = True
    facilities: List["ConferenceHallFacilityResponse"] = []
    
    class Config:
        from_attributes = True


class ConferenceHallFacilitiesAssign(BaseModel):
    facility_ids: Optional[List[int]] = None
    facilities: Optional[Any] = None


class ConferenceResourceResponse(BaseModel):
    resource_id: int
    resource_name: str
    daily_rate: Decimal
    quantity: int
    is_available: bool
    
    class Config:
        from_attributes = True


class ConferenceMealPackageResponse(BaseModel):
    package_id: int
    package_name: str
    description: Optional[str] = None
    price_per_person: Decimal
    min_participants: int
    
    class Config:
        from_attributes = True


class ConferenceResourceBookingCreate(BaseModel):
    resource_id: int
    quantity: int = 1


class ConferenceMealBookingCreate(BaseModel):
    package_id: int
    num_participants: int


class ConferenceReservationCreate(BaseModel):
    customer_id: int
    hall_id: int
    event_name: str
    event_start_date: date
    event_end_date: date
    start_time: time
    end_time: time
    num_participants: Optional[int] = 1
    hall_standard_price: Optional[Decimal] = None
    subtotal: Optional[Decimal] = None
    total_amount: Optional[Decimal] = None
    amount_paid: Optional[Decimal] = Decimal('0.00')
    balance_due: Optional[Decimal] = None
    booking_type: Optional[str] = "Standard"
    payment_responsibility: Optional[str] = "Individual"
    special_requests: Optional[str] = None
    facilities: Optional[List['ConferenceBookingFacilityCreate']] = None


class ConferenceReservationUpdate(BaseModel):
    reservation_status: Optional[str] = None
    payment_status: Optional[str] = None
    amount_paid: Optional[Decimal] = None
    total_amount: Optional[Decimal] = None
    balance_due: Optional[Decimal] = None


class ConferenceReservationResponse(BaseModel):
    conference_res_id: int
    customer_id: int
    hall_id: int
    reservation_code: str
    event_name: str
    event_start_date: date
    event_end_date: date
    start_time: time
    end_time: time
    num_participants: int
    hall_standard_price: Optional[Decimal] = None
    subtotal: Decimal
    total_amount: Decimal
    amount_paid: Decimal
    balance_due: Decimal
    booking_type: Optional[str] = None
    payment_responsibility: str
    reservation_status: str
    payment_status: str
    special_requests: Optional[str] = None
    created_at: datetime
    updated_at: datetime
    customer: Optional[CustomerResponse] = None
    hall: Optional[ConferenceHallResponse] = None
    facilities: Optional[List['ConferenceBookingFacilityResponse']] = Field(None, alias="facility_bookings")
    
    class Config:
        from_attributes = True


class ConferenceEventCreate(BaseModel):
    event_name: str
    description: Optional[str] = None
    photo_url: Optional[str] = None
    price: Decimal = Decimal('0.00')
    discount: Optional[Decimal] = Decimal('0.00')
    event_date: Optional[datetime] = None
    location: Optional[str] = None
    capacity: Optional[int] = None
    is_active: Optional[bool] = True


class ConferenceEventUpdate(BaseModel):
    event_name: Optional[str] = None
    description: Optional[str] = None
    photo_url: Optional[str] = None
    price: Optional[Decimal] = None
    discount: Optional[Decimal] = None
    event_date: Optional[datetime] = None
    location: Optional[str] = None
    capacity: Optional[int] = None
    is_active: Optional[bool] = None


class ConferenceEventResponse(BaseModel):
    event_id: int
    event_name: str
    description: Optional[str] = None
    photo_url: Optional[str] = None
    price: Decimal
    discount: Decimal
    event_date: Optional[datetime] = None
    location: Optional[str] = None
    capacity: Optional[int] = None
    is_active: bool
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True


class ConferenceFacilityCategoryBase(BaseModel):
    name: str
    description: Optional[str] = None
    icon_name: Optional[str] = "Folder"
    is_active: Optional[bool] = True


class ConferenceFacilityCategoryCreate(ConferenceFacilityCategoryBase):
    pass


class ConferenceFacilityCategoryUpdate(BaseModel):
    name: Optional[str] = None
    description: Optional[str] = None
    icon_name: Optional[str] = None
    is_active: Optional[bool] = None


class ConferenceCategoryFacilitiesAssign(BaseModel):
    facility_ids: List[int]


class ConferenceFacilityCategoryResponse(ConferenceFacilityCategoryBase):
    id: int
    created_at: Optional[datetime] = None
    facilities: List["ConferenceFacilityResponse"] = []

    class Config:
        from_attributes = True


class ConferenceFacilityBase(BaseModel):
    name: str
    category_id: Optional[int] = None
    category: Optional[str] = "General Services"
    description: Optional[str] = None
    price: Decimal = Decimal('0.00')
    pricing_type: Optional[str] = "FIXED"
    icon_name: Optional[str] = "Sparkles"
    is_active: Optional[bool] = True


class ConferenceFacilityCreate(ConferenceFacilityBase):
    pass


class ConferenceFacilityUpdate(BaseModel):
    name: Optional[str] = None
    category_id: Optional[int] = None
    category: Optional[str] = None
    description: Optional[str] = None
    price: Optional[Decimal] = None
    pricing_type: Optional[str] = None
    icon_name: Optional[str] = None
    is_active: Optional[bool] = None


class ConferenceFacilityResponse(ConferenceFacilityBase):
    facility_id: int
    created_at: Optional[datetime] = None
    updated_at: Optional[datetime] = None

    class Config:
        from_attributes = True


class ConferenceHallFacilityResponse(BaseModel):
    id: int
    hall_id: int
    facility_id: int
    status: str
    facility: Optional[ConferenceFacilityResponse] = None
    
    class Config:
        from_attributes = True


class ConferenceBookingFacilityCreate(BaseModel):
    facility_id: int
    quantity: int = 1
    unit_price: Optional[Decimal] = None
    total_price: Optional[Decimal] = None


class ConferenceBookingFacilityResponse(BaseModel):
    id: int
    booking_id: int
    facility_id: int
    quantity: int
    unit_price: Decimal
    total_price: Decimal
    facility: Optional[ConferenceFacilityResponse] = None

    class Config:
        from_attributes = True

ConferenceReservationCreate.model_rebuild()
ConferenceReservationResponse.model_rebuild()
ConferenceHallFacilityResponse.model_rebuild()
ConferenceHallResponse.model_rebuild()


# =====================================================================
# PAYMENT SCHEMAS
# =====================================================================

class PaymentCreate(BaseModel):
    customer_id: Optional[int] = None
    payment_type: str  # RestaurantOrder | AccommodationReservation | ConferenceReservation
    reference_type: str  # RestaurantOrder | AccommodationReservation | ConferenceReservation
    reference_id: int
    payment_method: str  # MobileMoney | VISA | FlexPay | BankTransfer
    amount_paid: Decimal
    is_deposit: bool = False
    deposit_percent: Optional[Decimal] = None


class PaymentResponse(BaseModel):
    payment_id: int
    customer_id: Optional[int] = None
    payment_type: str
    reference_type: str
    reference_id: int
    payment_method: str
    amount_paid: Decimal
    payment_status: str
    payment_date: datetime
    created_at: datetime
    
    class Config:
        from_attributes = True


class PaymentMethodCreate(BaseModel):
    payment_type: str  # card | mobile_money | digital_wallet
    provider: str      # Visa | Mastercard | MTN MoMo | Airtel Money | PayPal | Apple Pay | Google Pay
    nickname: Optional[str] = None
    
    # Card fields
    cardholder_name: Optional[str] = None
    card_number: Optional[str] = None
    expiry_month: Optional[int] = None
    expiry_year: Optional[int] = None
    billing_address: Optional[str] = None
    cvv: Optional[str] = None
    
    # Mobile Money fields
    account_name: Optional[str] = None
    phone_number: Optional[str] = None
    country_code: Optional[str] = None
    
    # PayPal / Digital Wallet fields
    email: Optional[str] = None
    wallet_name: Optional[str] = None
    wallet_token: Optional[str] = None
    device_id: Optional[str] = None

    @model_validator(mode="after")
    def validate_payment_method(self) -> 'PaymentMethodCreate':
        # Smart fuzzy normalization of payment type and provider first
        ptype_raw = self.payment_type or ""
        prov_raw = self.provider or ""
        
        ptype_clean = ptype_raw.lower().strip().replace(" ", "").replace("_", "")
        prov_clean = prov_raw.lower().strip().replace(" ", "").replace("_", "")
        
        detected_type = None
        detected_provider = None
        
        # 1. Card check
        if "visa" in ptype_clean or "visa" in prov_clean:
            detected_type = "card"
            detected_provider = "Visa"
        elif "mastercard" in ptype_clean or "mastercard" in prov_clean:
            detected_type = "card"
            detected_provider = "Mastercard"
        elif ptype_clean == "card":
            detected_type = "card"
            if prov_clean == "mastercard":
                detected_provider = "Mastercard"
            else:
                detected_provider = "Visa"
                
        # 2. Mobile Money check
        elif "mtn" in ptype_clean or "mtn" in prov_clean or "momo" in ptype_clean or "momo" in prov_clean:
            detected_type = "mobile_money"
            detected_provider = "MTN MoMo"
        elif "airtel" in ptype_clean or "airtel" in prov_clean:
            detected_type = "mobile_money"
            detected_provider = "Airtel Money"
        elif ptype_clean in ["mobilemoney", "mobile_money"]:
            detected_type = "mobile_money"
            if "airtel" in prov_clean:
                detected_provider = "Airtel Money"
            else:
                detected_provider = "MTN MoMo"
                
        # 3. Digital Wallet check
        elif "paypal" in ptype_clean or "paypal" in prov_clean or "pay" in ptype_clean or "pay" in prov_clean:
            detected_type = "digital_wallet"
            if "apple" in prov_clean or "apple" in ptype_clean:
                detected_provider = "Apple Pay"
            elif "google" in prov_clean or "google" in ptype_clean:
                detected_provider = "Google Pay"
            else:
                detected_provider = "PayPal"
        elif ptype_clean in ["digitalwallet", "digital_wallet", "wallet"]:
            detected_type = "digital_wallet"
            if "apple" in prov_clean:
                detected_provider = "Apple Pay"
            elif "google" in prov_clean:
                detected_provider = "Google Pay"
            else:
                detected_provider = "PayPal"
                
        if detected_type:
            self.payment_type = detected_type
        if detected_provider:
            self.provider = detected_provider
            
        ptype = self.payment_type
        prov = self.provider

        # Now clean Swagger placeholders for fields NOT relevant or NOT required for the active payment type:
        always_clean = ["nickname", "billing_address", "country_code", "wallet_name"]
        fields_to_clean = list(always_clean)
        
        if ptype == "card":
            fields_to_clean.extend(["account_name", "phone_number", "email", "wallet_token", "device_id"])
        elif ptype == "mobile_money":
            fields_to_clean.extend(["cardholder_name", "card_number", "cvv", "email", "wallet_token", "device_id"])
        elif ptype == "digital_wallet":
            fields_to_clean.extend(["cardholder_name", "card_number", "cvv", "account_name", "phone_number"])
            if prov == "PayPal":
                fields_to_clean.extend(["wallet_token", "device_id"])
            else: # Apple/Google Pay
                fields_to_clean.extend(["email"])
                
        for field in fields_to_clean:
            val = getattr(self, field, None)
            if val is not None:
                val_str = str(val).strip()
                if val_str.lower() == "string" or val_str == "":
                    setattr(self, field, None)
        
        # General validations
        if ptype not in ["card", "mobile_money", "digital_wallet"]:
            raise ValueError(f"Invalid payment_type: {ptype_raw} (Cleaned: {ptype})")
            
        if ptype == "card":
            if prov not in ["Visa", "Mastercard"]:
                raise ValueError("Card provider must be Visa or Mastercard")
            if not self.cardholder_name:
                raise ValueError("cardholder_name is required for card payments")
            if not self.card_number:
                raise ValueError("card_number is required for card payments")
            if self.expiry_month is None:
                raise ValueError("expiry_month is required for card payments")
            if self.expiry_year is None:
                raise ValueError("expiry_year is required for card payments")
                
            from app.utils.validation import validate_card_details
            is_valid, err = validate_card_details(self.card_number, self.expiry_month, self.expiry_year)
            if not is_valid:
                raise ValueError(err)
                
        elif ptype == "mobile_money":
            if prov not in ["MTN MoMo", "Airtel Money"]:
                raise ValueError("Mobile money provider must be MTN MoMo or Airtel Money")
            if not self.account_name:
                raise ValueError("account_name is required for mobile money")
            if not self.phone_number:
                raise ValueError("phone_number is required for mobile money")
                
            from app.utils.validation import validate_mobile_money
            is_valid, err, normalized = validate_mobile_money(self.phone_number, prov, self.country_code)
            if not is_valid:
                raise ValueError(err)
            self.phone_number = normalized
                
        elif ptype == "digital_wallet":
            if prov not in ["PayPal", "Apple Pay", "Google Pay"]:
                raise ValueError("Digital wallet provider must be PayPal, Apple Pay, or Google Pay")
                
            if prov == "PayPal":
                if not self.email:
                    raise ValueError("email is required for PayPal")
                from app.utils.validation import validate_paypal_email
                is_valid, err = validate_paypal_email(self.email)
                if not is_valid:
                    raise ValueError(err)
            else: # Apple Pay or Google Pay
                if not self.wallet_token:
                    raise ValueError("wallet_token is required for digital wallets")
                if not self.device_id:
                    raise ValueError("device_id is required for digital wallets")
                    
        return self


class PaymentMethodUpdate(BaseModel):
    nickname: Optional[str] = None
    is_default: Optional[bool] = None
    
    # Expiry/billing updates for card
    expiry_month: Optional[int] = None
    expiry_year: Optional[int] = None
    billing_address: Optional[str] = None
    cvv: Optional[str] = None
    
    # Mobile money updates
    account_name: Optional[str] = None
    phone_number: Optional[str] = None
    country_code: Optional[str] = None
    
    # Digital wallet updates
    email: Optional[str] = None
    wallet_name: Optional[str] = None
    wallet_token: Optional[str] = None
    device_id: Optional[str] = None

    @model_validator(mode="after")
    def validate_expiry_and_details(self) -> 'PaymentMethodUpdate':
        # Auto-convert Swagger default "string" and empty values to None
        for field in ["nickname", "billing_address", "account_name", "phone_number", "country_code", "email", "wallet_name", "wallet_token", "device_id", "cvv"]:
            val = getattr(self, field, None)
            if val is not None:
                val_str = str(val).strip()
                if val_str.lower() == "string" or val_str == "":
                    setattr(self, field, None)

        # Auto-convert Swagger default 0 values to None
        if self.expiry_month == 0:
            self.expiry_month = None
        if self.expiry_year == 0:
            self.expiry_year = None

        if self.expiry_month is not None or self.expiry_year is not None:
            if self.expiry_month is None or self.expiry_year is None:
                raise ValueError("Both expiry_month and expiry_year must be provided to update expiry")
            if not (1 <= self.expiry_month <= 12):
                raise ValueError("Expiry month must be between 1 and 12")
            now = datetime.now()
            year = self.expiry_year + 2000 if self.expiry_year < 100 else self.expiry_year
            if year < now.year or (year == now.year and self.expiry_month < now.month):
                raise ValueError("New expiry date cannot be in the past")
                
        # Validate/normalize phone if provided
        if self.phone_number:
            from app.utils.validation import validate_mobile_money
            is_valid, err, normalized = validate_mobile_money(self.phone_number, "MTN MoMo", self.country_code)
            if not is_valid:
                raise ValueError(err)
            self.phone_number = normalized
            
        # Validate email if provided
        if self.email:
            from app.utils.validation import validate_paypal_email
            is_valid, err = validate_paypal_email(self.email)
            if not is_valid:
                raise ValueError(err)
                
        return self


class PaymentMethodResponse(BaseModel):
    id: int
    user_id: int
    payment_type: str
    provider: str
    nickname: Optional[str] = None
    is_default: bool
    is_verified: bool
    status: str
    created_at: datetime
    updated_at: datetime
    
    # Card details (optional)
    display_name: Optional[str] = None
    masked_card_number: Optional[str] = None
    expiry_month: Optional[int] = None
    expiry_year: Optional[int] = None
    billing_address: Optional[str] = None
    
    # Mobile money details (optional)
    account_name: Optional[str] = None
    phone_number: Optional[str] = None
    country_code: Optional[str] = None
    
    # PayPal / digital wallet details (optional)
    email: Optional[str] = None
    wallet_name: Optional[str] = None

    @model_validator(mode="before")
    @classmethod
    def resolve_details(cls, data: Any) -> Any:
        if isinstance(data, dict):
            return data
            
        res = {
            "id": data.id,
            "user_id": data.user_id,
            "payment_type": data.payment_type,
            "provider": data.provider,
            "nickname": data.nickname,
            "is_default": data.is_default,
            "is_verified": data.is_verified,
            "status": data.status,
            "created_at": data.created_at,
            "updated_at": data.updated_at,
        }
        
        # Parse details
        import json
        details_dict = {}
        if data.details:
            try:
                details_dict = json.loads(data.details) if isinstance(data.details, str) else data.details
            except Exception:
                pass
                
        res.update(details_dict)
        return res

    class Config:
        from_attributes = True


# =====================================================================
# REVIEW SCHEMAS
# =====================================================================

class CustomerReviewCreate(BaseModel):
    review_type: str
    reference_id: int
    rating: int = Field(ge=1, le=5)
    comment: Optional[str] = None


class CustomerReviewResponse(BaseModel):
    review_id: int
    customer_id: int
    review_type: str
    reference_id: int
    rating: int
    comment: Optional[str] = None
    management_reply: Optional[str] = None
    is_published: bool
    created_at: datetime
    
    class Config:
        from_attributes = True


# =====================================================================
# ERROR RESPONSE SCHEMA
# =====================================================================

class ErrorResponse(BaseModel):
    detail: str
    status_code: int
    timestamp: datetime = Field(default_factory=datetime.utcnow)


# =====================================================================
# PASSWORD RESET SCHEMAS
# =====================================================================

class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordConfirm(BaseModel):
    token: str
    new_password: str


# =====================================================================
# HOTEL DETAILS SCHEMAS & STANDARD RESPONSE
# =====================================================================
import re
from typing import Generic, TypeVar

T = TypeVar("T")

class StandardResponse(BaseModel, Generic[T]):
    success: bool = True
    message: str = ""
    data: Optional[T] = None


class HotelDetailsResponse(BaseModel):
    id: int
    hotel_name: str
    description: Optional[str] = None
    phone_number: str
    alternative_phone_number: Optional[str] = None
    email: str
    website: Optional[str] = None
    physical_address: str
    city: str
    country: str
    postal_code: Optional[str] = None
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    google_maps_pin: Optional[str] = None
    logo_url: Optional[str] = None
    cover_image_url: Optional[str] = None
    facebook_url: Optional[str] = None
    instagram_url: Optional[str] = None
    x_url: Optional[str] = None
    linkedin_url: Optional[str] = None
    youtube_url: Optional[str] = None
    check_in_time: Optional[str] = None
    check_out_time: Optional[str] = None
    currency: str
    timezone: str
    vat_rate: Optional[Decimal] = Decimal("18.00")
    is_active: bool
    created_at: datetime
    updated_at: datetime
    created_by: Optional[int] = None
    updated_by: Optional[int] = None

    class Config:
        from_attributes = True


class HotelDetailsCreate(BaseModel):
    hotel_name: str = Field(..., min_length=1, max_length=255)
    description: Optional[str] = None
    phone_number: str = Field(..., min_length=7, max_length=50)
    alternative_phone_number: Optional[str] = None
    email: EmailStr
    website: Optional[str] = None
    physical_address: str = Field(..., min_length=1)
    city: str = Field(..., min_length=1, max_length=100)
    country: str = Field(..., min_length=1, max_length=100)
    postal_code: Optional[str] = None
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    google_maps_pin: Optional[str] = None
    facebook_url: Optional[str] = None
    instagram_url: Optional[str] = None
    x_url: Optional[str] = None
    linkedin_url: Optional[str] = None
    youtube_url: Optional[str] = None
    check_in_time: Optional[str] = None
    check_out_time: Optional[str] = None
    currency: str = "USD"
    timezone: str = "UTC"
    vat_rate: Optional[Decimal] = Decimal("18.00")
    is_active: bool = True

    @field_validator("latitude")
    @classmethod
    def validate_latitude(cls, v: Optional[float]) -> Optional[float]:
        if v is not None and (v < -90 or v > 90):
            raise ValueError("Latitude must be between -90 and 90")
        return v

    @field_validator("longitude")
    @classmethod
    def validate_longitude(cls, v: Optional[float]) -> Optional[float]:
        if v is not None and (v < -180 or v > 180):
            raise ValueError("Longitude must be between -180 and 180")
        return v

    @field_validator("website", "facebook_url", "instagram_url", "x_url", "linkedin_url", "youtube_url")
    @classmethod
    def validate_urls(cls, v: Optional[str]) -> Optional[str]:
        if not v:
            return v
        url_regex = re.compile(
            r'^https?://[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}'
        )
        if not url_regex.match(v):
            raise ValueError("Invalid URL format (must start with http:// or https://)")
        return v

    @field_validator("phone_number", "alternative_phone_number")
    @classmethod
    def validate_phones(cls, v: Optional[str]) -> Optional[str]:
        if not v:
            return v
        phone_regex = re.compile(r'^\+?[0-9\s\-\(\)\.]{7,25}$')
        if not phone_regex.match(v):
            raise ValueError("Invalid phone number format")
        return v


class HotelDetailsUpdate(BaseModel):
    hotel_name: Optional[str] = Field(None, min_length=1, max_length=255)
    description: Optional[str] = None
    phone_number: Optional[str] = Field(None, min_length=7, max_length=50)
    alternative_phone_number: Optional[str] = None
    email: Optional[EmailStr] = None
    website: Optional[str] = None
    physical_address: Optional[str] = None
    city: Optional[str] = None
    country: Optional[str] = None
    postal_code: Optional[str] = None
    latitude: Optional[float] = None
    longitude: Optional[float] = None
    google_maps_pin: Optional[str] = None
    facebook_url: Optional[str] = None
    instagram_url: Optional[str] = None
    x_url: Optional[str] = None
    linkedin_url: Optional[str] = None
    youtube_url: Optional[str] = None
    check_in_time: Optional[str] = None
    check_out_time: Optional[str] = None
    currency: Optional[str] = None
    timezone: Optional[str] = None
    vat_rate: Optional[Decimal] = None
    is_active: Optional[bool] = None

    @field_validator("latitude")
    @classmethod
    def validate_latitude(cls, v: Optional[float]) -> Optional[float]:
        if v is not None and (v < -90 or v > 90):
            raise ValueError("Latitude must be between -90 and 90")
        return v

    @field_validator("longitude")
    @classmethod
    def validate_longitude(cls, v: Optional[float]) -> Optional[float]:
        if v is not None and (v < -180 or v > 180):
            raise ValueError("Longitude must be between -180 and 180")
        return v

    @field_validator("website", "facebook_url", "instagram_url", "x_url", "linkedin_url", "youtube_url")
    @classmethod
    def validate_urls(cls, v: Optional[str]) -> Optional[str]:
        if not v:
            return v
        url_regex = re.compile(
            r'^https?://[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}'
        )
        if not url_regex.match(v):
            raise ValueError("Invalid URL format (must start with http:// or https://)")
        return v

    @field_validator("phone_number", "alternative_phone_number")
    @classmethod
    def validate_phones(cls, v: Optional[str]) -> Optional[str]:
        if not v:
            return v
        phone_regex = re.compile(r'^\+?[0-9\s\-\(\)\.]{7,25}$')
        if not phone_regex.match(v):
            raise ValueError("Invalid phone number format")
        return v


# =====================================================================
# NOTIFICATION SCHEMAS
# =====================================================================

from uuid import UUID

class NotificationEventResponse(BaseModel):
    id: UUID
    event_type: str
    reference_type: Optional[str] = None
    reference_id: Optional[str] = None
    triggered_by: Optional[int] = None
    created_at: datetime

    class Config:
        from_attributes = True


class NotificationResponse(BaseModel):
    id: UUID
    event_id: Optional[UUID] = None
    recipient_id: int
    title: str
    message: str
    notification_type: Optional[str] = None
    category: str
    priority: str
    channel: str
    status: str
    is_read: Optional[bool] = False
    read_at: Optional[datetime] = None
    action_url: Optional[str] = None
    reference_type: Optional[str] = None
    reference_id: Optional[str] = None
    email_sent: Optional[bool] = False
    email_sent_at: Optional[datetime] = None
    created_at: datetime
    expires_at: Optional[datetime] = None

    class Config:
        from_attributes = True


class NotificationPreferenceResponse(BaseModel):
    id: UUID
    user_id: int
    email_enabled: Optional[bool] = True
    in_app_enabled: Optional[bool] = True
    reservation_notifications: Optional[bool] = True
    order_notifications: Optional[bool] = True
    payment_notifications: Optional[bool] = True
    security_notifications: Optional[bool] = True
    marketing_notifications: Optional[bool] = True
    system_notifications: Optional[bool] = True
    updated_at: datetime

    class Config:
        from_attributes = True


class NotificationPreferenceUpdate(BaseModel):
    email_enabled: Optional[bool] = None
    in_app_enabled: Optional[bool] = None
    reservation_notifications: Optional[bool] = None
    order_notifications: Optional[bool] = None
    payment_notifications: Optional[bool] = None
    security_notifications: Optional[bool] = None
    marketing_notifications: Optional[bool] = None
    system_notifications: Optional[bool] = None


class AdminSendNotificationRequest(BaseModel):
    recipient_id: int
    title: str
    message: str
    notification_type: Optional[str] = "AdminAlert"
    category: Optional[str] = "General"
    priority: Optional[str] = "NORMAL"
    channel: Optional[str] = "IN_APP"  # IN_APP, EMAIL
    action_url: Optional[str] = None


class AdminBroadcastNotificationRequest(BaseModel):
    recipient_group: str  # all_customers, all_managers, all_staff, all_admins, role_name
    role_name: Optional[str] = None
    title: str
    message: str
    category: Optional[str] = "General"
    priority: Optional[str] = "NORMAL"
    channel: Optional[str] = "IN_APP"  # IN_APP, EMAIL
    action_url: Optional[str] = None


class NotificationStatistics(BaseModel):
    total_count: int
    unread_count: int
    read_count: int
    archived_count: int
    deleted_count: int
    category_counts: dict


class DeviceTokenRegister(BaseModel):
    token: str
    platform: Optional[str] = "android"  # ios, android, web


class DeviceTokenResponse(BaseModel):
    message: str
    status: str = "success"


# =====================================================================
# REPORT SCHEMAS
# =====================================================================

class ReportExecutiveSummary(BaseModel):
    total_revenue_ugx: Decimal
    total_revenue_usd: Decimal
    lodge_revenue: Decimal
    restaurant_revenue: Decimal
    conference_revenue: Decimal
    crm_revenue: Decimal
    active_checkins: int
    pending_orders: int
    pending_quotes: int
    distribution_data: List[dict]
    monthly_trend_data: List[dict]


class StaffPerformanceItem(BaseModel):
    user_id: int
    full_name: str
    email: str
    roles: List[str]
    orders_managed_count: int
    orders_managed_value: Decimal
    reservations_managed_count: int
    reservations_managed_value: Decimal
    accounts_created_count: int
    cancellations_count: int
    cash_collected: Decimal
    card_collected: Decimal
    mobile_money_collected: Decimal
    total_financial_collected: Decimal
    last_active: Optional[datetime] = None


class StaffPerformanceResponse(BaseModel):
    period_start: Optional[datetime] = None
    period_end: Optional[datetime] = None
    staff_members: List[StaffPerformanceItem]
    total_managed_value: Decimal


class GuestAnalyticsResponse(BaseModel):
    total_guests: int
    online_registered_count: int
    staff_provisioned_count: int
    contract_clients_count: int
    child_guests_count: int
    total_guest_spend: Decimal
    top_spending_guests: List[dict]


class GuestTimelineEvent(BaseModel):
    id: str
    event_type: str  # Accommodation | Restaurant | Conference | Payment
    title: str
    date: datetime
    amount: Decimal
    status: str
    details: dict


class GuestHistory360Response(BaseModel):
    customer_id: int
    customer_code: str
    full_name: str
    email: Optional[str] = None
    phone_number: Optional[str] = None
    customer_type: str
    created_at: datetime
    total_spent: Decimal
    visit_count: int
    timeline: List[GuestTimelineEvent]


class SalesChannelResponse(BaseModel):
    restaurant_eat_in_count: int
    restaurant_eat_in_value: Decimal
    restaurant_room_service_count: int
    restaurant_room_service_value: Decimal
    restaurant_external_delivery_count: int
    restaurant_external_delivery_value: Decimal
    accommodation_online_count: int
    accommodation_online_value: Decimal
    accommodation_front_desk_count: int
    accommodation_front_desk_value: Decimal


class FinancialVatResponse(BaseModel):
    gross_sales_ugx: Decimal
    taxable_subtotal: Decimal
    vat_collected_ugx: Decimal  # 18% VAT
    delivery_charge_total: Decimal
    amount_paid_total: Decimal
    balance_due_total: Decimal
    payment_method_breakdown: List[dict]


# Rebuild schemas with forward references
ConferenceFacilityCategoryResponse.model_rebuild()
