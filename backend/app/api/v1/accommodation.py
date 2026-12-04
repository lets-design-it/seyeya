"""
Accommodation module routes
"""
from fastapi import APIRouter, Depends, HTTPException, status, UploadFile, File
from sqlalchemy.ext.asyncio import AsyncSession
from typing import List
from datetime import date
from app.db.database import get_db
from app.core.security import get_current_user
from app.schemas import (
    AccommodationReservationCreate, AccommodationReservationResponse, AccommodationReservationUpdate,
    RoomResponse, GuestCheckInDetailCreate, RoomCategoryResponse, RoomCategoryCreate,
    RoomCategoryUpdate, RoomCreate, RoomUpdate, DiscountVerificationRequest
)
from app.services import AccommodationService
from app.repositories import AccommodationRepository
from sqlalchemy import select, and_


router = APIRouter(prefix="/api/v1/accommodation", tags=["accommodation"])


@router.get("/rooms", response_model=List[RoomResponse])
async def get_available_rooms(
    check_in: date,
    check_out: date,
    db: AsyncSession = Depends(get_db)
):
    """Get available rooms for date range"""
    repo = AccommodationRepository(db)
    rooms = await repo.get_available_rooms(str(check_in), str(check_out))
    return rooms


@router.get("/rooms/all", response_model=List[RoomResponse])
async def get_all_rooms_list(
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Retrieve all rooms (both available and unavailable)"""
    from app.models import Room, RoomCategory, RoomAmenity, Amenity, RoomPolicy
    from sqlalchemy.orm import selectinload
    result = await db.execute(
        select(Room)
        .options(
            selectinload(Room.category).selectinload(RoomCategory.beds),
            selectinload(Room.category).selectinload(RoomCategory.views),
            selectinload(Room.category).selectinload(RoomCategory.bathroom_features),
            selectinload(Room.category).selectinload(RoomCategory.room_facilities),
            selectinload(Room.category).selectinload(RoomCategory.images),
            selectinload(Room.category).selectinload(RoomCategory.amenity_assignments).selectinload(RoomAmenity.amenity).selectinload(Amenity.category),
            selectinload(Room.category).selectinload(RoomCategory.available_rates),
            selectinload(Room.category).selectinload(RoomCategory.policies).selectinload(RoomPolicy.policy)
        )
        .order_by(Room.room_number)
    )
    return result.scalars().all()


@router.get("/rooms/checked-in")
async def get_checked_in_rooms(
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Retrieve all rooms with checked-in guests or occupied status"""
    from app.models import Room, AccommodationReservation, Customer, RoomCategory
    from sqlalchemy.orm import selectinload
    
    result = await db.execute(
        select(Room)
        .options(
            selectinload(Room.category),
            selectinload(Room.reservations).selectinload(AccommodationReservation.customer)
        )
        .order_by(Room.room_number)
    )
    all_rooms = result.scalars().all()
    
    checked_in = []
    for r in all_rooms:
        active_res = next(
            (res for res in (r.reservations or []) if res.reservation_status in ('CheckedIn', 'Checked In')),
            None
        )
        if active_res or r.room_status == 'Occupied':
            guest_name = None
            guest_phone = None
            customer_id = None
            res_id = None
            if active_res:
                res_id = active_res.reservation_id
                customer_id = active_res.customer_id
                if active_res.customer:
                    guest_name = active_res.customer.full_name
                    guest_phone = active_res.customer.phone_number
                elif hasattr(active_res, 'guest_details') and active_res.guest_details:
                    guest_name = active_res.guest_details[0].guest_name
                    guest_phone = getattr(active_res.guest_details[0], 'phone_number', None)
                else:
                    guest_name = getattr(active_res, 'guest_name', None)
                    
            cat_name = r.category.category_name if (r.category and hasattr(r.category, 'category_name')) else None
            label_parts = [f"Room {r.room_number}"]
            if cat_name:
                label_parts.append(f"({cat_name})")
            if guest_name:
                label_parts.append(f"- {guest_name}")
                
            checked_in.append({
                "room_id": r.room_id,
                "room_number": r.room_number,
                "room_name": r.room_name,
                "building": r.building,
                "category_name": cat_name,
                "reservation_id": res_id,
                "customer_id": customer_id,
                "guest_name": guest_name,
                "guest_phone": guest_phone,
                "display_label": " ".join(label_parts)
            })
            
    return checked_in


@router.get("/rooms/{room_id}", response_model=RoomResponse)
async def get_room(
    room_id: int,
    db: AsyncSession = Depends(get_db)
):
    """Get room details"""
    repo = AccommodationRepository(db)
    room = await repo.get_room_by_id(room_id)
    
    if not room:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Room not found"
        )
    
    return room


@router.post("/reservations", response_model=AccommodationReservationResponse)
async def create_reservation(
    request: AccommodationReservationCreate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Create an accommodation reservation"""
    try:
        from app.models import AccommodationReservation
        from sqlalchemy.orm import selectinload
        service = AccommodationService(db)
        
        # Calculate number of nights and rate
        num_nights = (request.check_out_date - request.check_in_date).days
        
        if num_nights <= 0:
            raise ValueError("Check-out date must be after check-in date")
        
        # Get room to get rate if room_id is provided
        repo = AccommodationRepository(db)
        room = None
        category = None
        room_category_id = request.room_category_id or request.category_id

        if request.room_id:
            room = await repo.get_room_by_id(request.room_id)
            if not room:
                raise ValueError("Room not found")
            if hasattr(room, 'category') and room.category:
                category = room.category
                room_category_id = room.room_category_id or room_category_id
        elif room_category_id:
            category = await repo.get_room_category_by_id(room_category_id)
        
        # Validate capacity levels
        adults_count = sum(1 for g in request.guests if not g.is_child)
        children_count = sum(1 for g in request.guests if g.is_child)
        
        if not request.guests:
            adults_count = request.num_adults
            children_count = request.num_children
            
        max_occupancy = None
        if room:
            max_occupancy = getattr(room, 'max_occupancy', None)
        if max_occupancy is None and category:
            max_occupancy = getattr(category, 'max_occupancy', 2)
        if max_occupancy is None:
            max_occupancy = 2
            
        if adults_count > max_occupancy:
            raise ValueError(f"Maximum capacity is {max_occupancy} adults. You cannot add {adults_count} adults.")

        # Check date collisions for the requested room only if room_id is assigned
        if request.room_id:
            collision_res = await db.execute(
                select(AccommodationReservation).where(
                    and_(
                        AccommodationReservation.room_id == request.room_id,
                        AccommodationReservation.reservation_status.in_(["Pending", "Confirmed", "CheckedIn", "Reserved"]),
                        AccommodationReservation.check_in_date < request.check_out_date,
                        AccommodationReservation.check_out_date > request.check_in_date
                    )
                )
            )
            if collision_res.scalar_one_or_none():
                room_num = getattr(room, 'room_number', str(request.room_id))
                raise ValueError(f"Room {room_num} is already reserved for the selected dates ({request.check_in_date} to {request.check_out_date}). Please select different dates or choose another room.")
        
        rate_per_night = getattr(category, 'base_rate', 0) if category else (getattr(room.category, 'base_rate', 0) if (room and hasattr(room, 'category') and room.category) else 0)
        gross_amount = rate_per_night * num_nights
        from decimal import Decimal
        discount_amt = max(Decimal("0.00"), min(gross_amount, Decimal(str(request.discount_amount or 0))))
        total_amount = max(Decimal("0.00"), gross_amount - discount_amt)
        
        reservation = await service.create_reservation(
            customer_id=request.customer_id,
            room_id=request.room_id,
            check_in_date=request.check_in_date,
            check_out_date=request.check_out_date,
            num_nights=num_nights,
            rate_per_night=rate_per_night,
            total_amount=total_amount,
            room_category_id=room_category_id
        )
        
        # Set additional fields
        reservation.check_in_time = request.check_in_time
        reservation.check_out_time = request.check_out_time
        reservation.discount_amount = discount_amt
        reservation.balance_due = max(Decimal("0.00"), total_amount - (reservation.amount_paid or Decimal("0.00")))
        if discount_amt > Decimal("0.00"):
            reservation.discounted_by = request.discounted_by
            reservation.discount_reason = request.discount_reason
            reservation.discount_authorizer_id = request.discount_authorizer_id
            reservation.discount_authorizer_name = request.discount_authorizer_name
            reservation.discount_verification_status = "Pending"
        reservation.num_adults = adults_count
        reservation.num_children = children_count
        reservation.special_requests = request.special_requests
        if request.reservation_status:
            reservation.reservation_status = request.reservation_status
        
        db.add(reservation)
        await db.commit()
        await db.refresh(reservation)

        # Save selected guests into guest_checkin_details
        from app.models import GuestCheckInDetail, Customer
        primary_saved = False
        if request.guests:
            for guest in request.guests:
                c_res = await db.execute(select(Customer).where(Customer.customer_id == guest.customer_id))
                customer_obj = c_res.scalar_one_or_none()
                if customer_obj:
                    is_primary = (customer_obj.customer_id == request.customer_id)
                    if is_primary:
                        primary_saved = True
                    guest_detail = GuestCheckInDetail(
                        reservation_id=reservation.reservation_id,
                        customer_id=customer_obj.customer_id,
                        guest_name=customer_obj.full_name,
                        phone_number=getattr(customer_obj, 'phone_number', None) or getattr(customer_obj, 'phone', None),
                        passport_number=getattr(customer_obj, 'passport_number', None) or getattr(customer_obj, 'id_number', None),
                        nin=getattr(customer_obj, 'nin', None),
                        is_primary=is_primary,
                        is_child=guest.is_child
                    )
                    db.add(guest_detail)
        
        if not primary_saved:
            c_res = await db.execute(select(Customer).where(Customer.customer_id == request.customer_id))
            primary_c = c_res.scalar_one_or_none()
            if primary_c:
                primary_detail = GuestCheckInDetail(
                    reservation_id=reservation.reservation_id,
                    customer_id=primary_c.customer_id,
                    guest_name=primary_c.full_name,
                    phone_number=getattr(primary_c, 'phone_number', None) or getattr(primary_c, 'phone', None),
                    passport_number=getattr(primary_c, 'passport_number', None) or getattr(primary_c, 'id_number', None),
                    nin=getattr(primary_c, 'nin', None),
                    is_primary=True,
                    is_child=False
                )
                db.add(primary_detail)
                
        await db.commit()
        
        # Sync room status if room_id is assigned
        if reservation.room_id and reservation.reservation_status:
            from app.models import Room
            r_res = await db.execute(select(Room).where(Room.room_id == reservation.room_id))
            r_obj = r_res.scalar_one_or_none()
            if r_obj:
                if reservation.reservation_status in ["CheckedIn", "Checked In"]:
                    r_obj.room_status = "Occupied"
                elif reservation.reservation_status in ["Confirmed", "Reserved"]:
                    r_obj.room_status = "Reserved"
                elif reservation.reservation_status in ["Available", "CheckedOut", "Checked Out", "Cancelled"]:
                    r_obj.room_status = "Available"
                db.add(r_obj)
                await db.commit()

        # Reload with customer relation loaded
        result = await db.execute(
            select(AccommodationReservation)
            .options(
                selectinload(AccommodationReservation.customer),
                selectinload(AccommodationReservation.guest_details)
            )
            .where(AccommodationReservation.reservation_id == reservation.reservation_id)
        )
        reservation = result.scalar_one()
        if reservation.customer:
            reservation.guest_name = reservation.customer.full_name
            reservation.guest_email = reservation.customer.email
        
        # Trigger notification event with all details committed
        try:
            from app.services.notifications import NotificationService
            notif_service = NotificationService(db)
            await notif_service.create_event(
                event_type="Reservation Created",
                reference_type="AccommodationReservation",
                reference_id=str(reservation.reservation_id)
            )
            if discount_amt > Decimal("0.00"):
                guest_label = reservation.guest_name or f"Customer #{reservation.customer_id}"
                disc_by_label = reservation.discounted_by or "Staff"
                verify_title = f"Discount Verification Required - {reservation.reservation_code}"
                verify_msg = (
                    f"{disc_by_label} applied a discount of UGX {discount_amt:,.0f} on reservation "
                    f"{reservation.reservation_code} for {guest_label}. Please verify to authorize."
                )
                if reservation.discount_authorizer_id:
                    await notif_service.create_notification(
                        recipient_id=reservation.discount_authorizer_id,
                        title=verify_title,
                        message=verify_msg,
                        category="Reservation",
                        notification_type="Discount Verification",
                        priority="HIGH",
                        channel="IN_APP",
                        reference_type="AccommodationReservation",
                        reference_id=str(reservation.reservation_id),
                    )
                else:
                    await notif_service.broadcast_notification(
                        title=verify_title,
                        message=verify_msg,
                        category="Reservation",
                        priority="HIGH",
                        channel="IN_APP",
                        recipient_group="ROLE",
                        role_name="Hotel Manager",
                    )
                    await notif_service.broadcast_notification(
                        title=verify_title,
                        message=verify_msg,
                        category="Reservation",
                        priority="HIGH",
                        channel="IN_APP",
                        recipient_group="ROLE",
                        role_name="Super Admin",
                    )
                await db.commit()
        except Exception:
            pass

        return reservation
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )


@router.get("/authorizers")
async def list_discount_authorizers(
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """List active staff members eligible to verify reservation discounts"""
    from app.models import User, UserRole
    from sqlalchemy.orm import selectinload

    result = await db.execute(
        select(User)
        .options(selectinload(User.user_roles).selectinload(UserRole.role))
        .where(User.is_active == True, User.is_staff == True)
        .order_by(User.full_name)
    )
    users = result.scalars().all()
    authorizers = []
    for u in users:
        roles = [ur.role.role_name for ur in (u.user_roles or []) if ur.role]
        authorizers.append({
            "user_id": u.user_id,
            "full_name": u.full_name,
            "email": u.email,
            "roles": roles,
        })
    return authorizers


@router.post("/reservations/{reservation_id}/verify-discount", response_model=AccommodationReservationResponse)
async def verify_reservation_discount(
    reservation_id: int,
    request: DiscountVerificationRequest,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Approve or reject a pending discount applied to an accommodation reservation"""
    from datetime import datetime
    from decimal import Decimal
    from app.models import AccommodationReservation
    from sqlalchemy.orm import selectinload

    result = await db.execute(
        select(AccommodationReservation)
        .options(
            selectinload(AccommodationReservation.customer),
            selectinload(AccommodationReservation.guest_details)
        )
        .where(AccommodationReservation.reservation_id == reservation_id)
    )
    reservation = result.scalar_one_or_none()
    if not reservation:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Reservation not found"
        )

    if request.approved:
        reservation.discount_verification_status = "Verified"
    else:
        reservation.discount_verification_status = "Rejected"
        discount_val = Decimal(str(reservation.discount_amount or 0))
        if discount_val > Decimal("0.00"):
            reservation.total_amount = (reservation.total_amount or Decimal("0.00")) + discount_val
            reservation.balance_due = max(
                Decimal("0.00"),
                reservation.total_amount - (reservation.amount_paid or Decimal("0.00"))
            )
        if request.note:
            existing_req = reservation.special_requests or ""
            reservation.special_requests = f"{existing_req} [Discount Rejected: {request.note}]".strip()

    reservation.discount_verified_by = current_user.get("user_id")
    reservation.discount_verified_at = datetime.utcnow()
    db.add(reservation)
    await db.commit()
    await db.refresh(reservation)

    if reservation.customer:
        reservation.guest_name = reservation.customer.full_name
        reservation.guest_email = reservation.customer.email

    return reservation


@router.get("/reservations/{reservation_id}", response_model=AccommodationReservationResponse)
async def get_reservation(
    reservation_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Get reservation by ID"""
    from app.models import AccommodationReservation
    from sqlalchemy.orm import selectinload
    result = await db.execute(
        select(AccommodationReservation)
        .options(
            selectinload(AccommodationReservation.customer),
            selectinload(AccommodationReservation.guest_details)
        )
        .where(AccommodationReservation.reservation_id == reservation_id)
    )
    reservation = result.scalar_one_or_none()
    
    if not reservation:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Reservation not found"
        )
    
    if reservation.customer:
        reservation.guest_name = reservation.customer.full_name
        reservation.guest_email = reservation.customer.email
        
    return reservation


@router.patch("/reservations/{reservation_id}", response_model=AccommodationReservationResponse)
async def update_reservation(
    reservation_id: int,
    request: AccommodationReservationUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Update reservation status and room assignment"""
    from app.models import AccommodationReservation, Room
    from sqlalchemy.orm import selectinload
    service = AccommodationService(db)
    reservation = await service.get_reservation(reservation_id)
    
    if not reservation:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Reservation not found"
        )
    
    if request.room_id is not None:
        reservation.room_id = request.room_id
    old_status = reservation.reservation_status
    cat_id = request.category_id if request.category_id is not None else request.room_category_id
    if cat_id is not None:
        reservation.room_category_id = cat_id
        
    if request.reservation_status:
        reservation.reservation_status = request.reservation_status
    
    if request.payment_status:
        reservation.payment_status = request.payment_status
    
    if request.amount_paid is not None:
        reservation.amount_paid = request.amount_paid
        reservation.balance_due = reservation.total_amount - request.amount_paid

    if request.check_in_time is not None:
        reservation.check_in_time = request.check_in_time
    if request.check_out_time is not None:
        reservation.check_out_time = request.check_out_time
    
    db.add(reservation)
    await db.commit()

    # Sync room status if room_id is assigned
    if reservation.room_id:
        r_res = await db.execute(select(Room).where(Room.room_id == reservation.room_id))
        r_obj = r_res.scalar_one_or_none()
        if r_obj:
            status_val = reservation.reservation_status
            if status_val in ["CheckedIn", "Checked In"]:
                r_obj.room_status = "Occupied"
            elif status_val in ["Confirmed", "Reserved"]:
                r_obj.room_status = "Reserved"
            elif status_val in ["Available", "CheckedOut", "Checked Out", "Cancelled"]:
                r_obj.room_status = "Available"
            db.add(r_obj)
            await db.commit()

    # Trigger notification if cancelled
    if request.reservation_status in ["Cancelled", "Canceled"] and old_status not in ["Cancelled", "Canceled"]:
        try:
            from app.services.notifications import NotificationService
            notif_service = NotificationService(db)
            await notif_service.create_event(
                event_type="Reservation Cancelled",
                reference_type="AccommodationReservation",
                reference_id=str(reservation.reservation_id)
            )
        except Exception:
            pass
    
    # Reload with customer
    result = await db.execute(
        select(AccommodationReservation)
        .options(
            selectinload(AccommodationReservation.customer),
            selectinload(AccommodationReservation.guest_details)
        )
        .where(AccommodationReservation.reservation_id == reservation_id)
    )
    reservation = result.scalar_one()
    if reservation.customer:
        reservation.guest_name = reservation.customer.full_name
        reservation.guest_email = reservation.customer.email
        
    return reservation


@router.post("/reservations/{reservation_id}/checkin", response_model=AccommodationReservationResponse)
async def check_in(
    reservation_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Check in guest"""
    from app.models import AccommodationReservation
    from sqlalchemy.orm import selectinload
    service = AccommodationService(db)
    reservation = await service.check_in(reservation_id, current_user["user_id"])
    
    if not reservation:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Reservation not found"
        )
        
    # Reload with customer
    result = await db.execute(
        select(AccommodationReservation)
        .options(
            selectinload(AccommodationReservation.customer),
            selectinload(AccommodationReservation.guest_details)
        )
        .where(AccommodationReservation.reservation_id == reservation_id)
    )
    reservation = result.scalar_one()
    if reservation.customer:
        reservation.guest_name = reservation.customer.full_name
        reservation.guest_email = reservation.customer.email
        
    return reservation


@router.post("/reservations/{reservation_id}/checkout", response_model=AccommodationReservationResponse)
async def check_out(
    reservation_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Check out guest"""
    from app.models import AccommodationReservation
    from sqlalchemy.orm import selectinload
    service = AccommodationService(db)
    reservation = await service.check_out(reservation_id, current_user["user_id"])
    
    if not reservation:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Reservation not found"
        )
    # Reload with customer & guest details
    result = await db.execute(
        select(AccommodationReservation)
        .options(
            selectinload(AccommodationReservation.customer),
            selectinload(AccommodationReservation.guest_details)
        )
        .where(AccommodationReservation.reservation_id == reservation_id)
    )
    return result.scalar_one()


# =====================================================================
# ADDITIONAL ENDPOINTS FOR WORKSPACE CRUD & LISTING
# =====================================================================

@router.get("/categories", response_model=List[RoomCategoryResponse])
async def get_all_categories(
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Retrieve all room categories"""
    from app.models import RoomCategory, RoomCategoryPhoto, RoomBed, RoomView, RoomBathroomFeature, RoomFacility, RoomImage, RoomAmenity, Amenity, RoomRatePlan, RoomPolicy
    from sqlalchemy.orm import selectinload
    result = await db.execute(
        select(RoomCategory)
        .options(
            selectinload(RoomCategory.photos),
            selectinload(RoomCategory.beds),
            selectinload(RoomCategory.views),
            selectinload(RoomCategory.bathroom_features),
            selectinload(RoomCategory.room_facilities),
            selectinload(RoomCategory.images),
            selectinload(RoomCategory.amenity_assignments).selectinload(RoomAmenity.amenity).selectinload(Amenity.category),
            selectinload(RoomCategory.available_rates),
            selectinload(RoomCategory.policies).selectinload(RoomPolicy.policy)
        )
        .order_by(RoomCategory.room_category_id)
    )
    return result.scalars().all()


@router.post("/categories", response_model=RoomCategoryResponse)
async def create_room_category(
    request: RoomCategoryCreate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Create a new room category"""
    from app.models import RoomCategory, RoomCategoryPhoto, RoomBed, RoomView, RoomBathroomFeature, RoomFacility, RoomImage, RoomAmenity, Amenity, RoomRatePlan, RoomPolicy
    from sqlalchemy.orm import selectinload
    category = RoomCategory(
        category_name=request.category_name,
        description=request.description,
        base_rate=request.base_rate,
        room_size=request.room_size,
        room_size_unit=request.room_size_unit,
        max_occupancy=request.max_occupancy,
        is_active=request.is_active
    )
    db.add(category)
    await db.flush()
    
    # Save beds
    for bed in request.beds:
        db.add(RoomBed(room_category_id=category.room_category_id, bed_type=bed.type, quantity=bed.quantity))

    # Save views
    for view_name in request.views:
        db.add(RoomView(room_category_id=category.room_category_id, view_name=view_name))

    # Save bathroom features
    for feature_name in request.bathroom_features:
        db.add(RoomBathroomFeature(room_category_id=category.room_category_id, feature_name=feature_name))

    # Save facilities
    for facility_name in request.room_facilities:
        db.add(RoomFacility(room_category_id=category.room_category_id, facility_name=facility_name))

    # Save images
    for idx, img in enumerate(request.images):
        if isinstance(img, str):
            image_url = img
            is_primary = (idx == 0)
        else:
            image_url = img.url
            is_primary = img.is_primary if hasattr(img, 'is_primary') else (idx == 0)
        db.add(RoomImage(room_category_id=category.room_category_id, image_url=image_url, display_order=idx, is_primary=is_primary))
    db.add(category)
    await db.flush()
    
    if request.photos:
        for photo_url in request.photos:
            photo = RoomCategoryPhoto(
                room_category_id=category.room_category_id,
                photo_url=photo_url
            )
            db.add(photo)

    # Save amenities
    amenity_ids_to_add = []
    seen_amenity_ids = set()
    if request.amenity_ids:
        for aid in request.amenity_ids:
            if aid not in seen_amenity_ids:
                seen_amenity_ids.add(aid)
                amenity_ids_to_add.append(aid)
    if request.amenities:
        for item in request.amenities:
            aid = item if isinstance(item, int) else (item.get("id") or item.get("amenity_id") if isinstance(item, dict) else None)
            if aid and int(aid) not in seen_amenity_ids:
                seen_amenity_ids.add(int(aid))
                amenity_ids_to_add.append(int(aid))

    for aid in amenity_ids_to_add:
        db.add(RoomAmenity(room_category_id=category.room_category_id, amenity_id=aid))

    # Save rates (price rates)
    rate_list = request.available_rates or request.rates or request.price_rates or []
    for rate_item in rate_list:
        rate_dict = rate_item.model_dump() if hasattr(rate_item, 'model_dump') else (rate_item.dict() if hasattr(rate_item, 'dict') else dict(rate_item))
        db.add(RoomRatePlan(room_category_id=category.room_category_id, **rate_dict))

    # Save policies
    policy_assignments = []
    if request.policy_ids:
        for pid in request.policy_ids:
            policy_assignments.append({"policy_id": pid})
    if request.policies:
        for item in request.policies:
            if isinstance(item, int):
                policy_assignments.append({"policy_id": item})
            elif hasattr(item, 'model_dump'):
                policy_assignments.append(item.model_dump())
            elif hasattr(item, 'dict'):
                policy_assignments.append(item.dict())
            elif isinstance(item, dict):
                policy_assignments.append(item)

    for pas in policy_assignments:
        pid = pas.get("policy_id")
        if pid:
            val = pas.get("value")
            is_act = pas.get("is_active", True)
            db.add(RoomPolicy(room_category_id=category.room_category_id, policy_id=pid, value=val, is_active=is_act))
            
    await db.commit()
    
    # Reload with photos and all relationships
    result = await db.execute(
        select(RoomCategory)
        .options(
            selectinload(RoomCategory.photos),
            selectinload(RoomCategory.beds),
            selectinload(RoomCategory.views),
            selectinload(RoomCategory.bathroom_features),
            selectinload(RoomCategory.room_facilities),
            selectinload(RoomCategory.images),
            selectinload(RoomCategory.amenity_assignments).selectinload(RoomAmenity.amenity),
            selectinload(RoomCategory.available_rates),
            selectinload(RoomCategory.policies).selectinload(RoomPolicy.policy)
        )
        .where(RoomCategory.room_category_id == category.room_category_id)
    )
    return result.scalar_one()


@router.get("/categories/{category_id}", response_model=RoomCategoryResponse)
async def get_room_category(
    category_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Retrieve a single room category by ID"""
    from app.models import RoomCategory, RoomAmenity, Amenity, RoomPolicy
    from sqlalchemy.orm import selectinload
    result = await db.execute(
        select(RoomCategory)
        .options(
            selectinload(RoomCategory.photos),
            selectinload(RoomCategory.beds),
            selectinload(RoomCategory.views),
            selectinload(RoomCategory.bathroom_features),
            selectinload(RoomCategory.room_facilities),
            selectinload(RoomCategory.images),
            selectinload(RoomCategory.amenity_assignments).selectinload(RoomAmenity.amenity).selectinload(Amenity.category),
            selectinload(RoomCategory.available_rates),
            selectinload(RoomCategory.policies).selectinload(RoomPolicy.policy)
        )
        .where(RoomCategory.room_category_id == category_id)
    )
    category = result.scalar_one_or_none()
    if not category:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Category not found")
    return category


@router.put("/categories/{category_id}", response_model=RoomCategoryResponse)
async def update_room_category(
    category_id: int,
    request: RoomCategoryUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Update room category details"""
    from app.models import RoomCategory, RoomCategoryPhoto, RoomBed, RoomView, RoomBathroomFeature, RoomFacility, RoomImage, RoomAmenity, Amenity, RoomRatePlan, RoomPolicy
    from sqlalchemy import delete
    from sqlalchemy.orm import selectinload
    
    result = await db.execute(
        select(RoomCategory)
        .options(
            selectinload(RoomCategory.photos),
            selectinload(RoomCategory.beds),
            selectinload(RoomCategory.views),
            selectinload(RoomCategory.bathroom_features),
            selectinload(RoomCategory.room_facilities),
            selectinload(RoomCategory.images)
        )
        .where(RoomCategory.room_category_id == category_id)
    )
    category = result.scalar_one_or_none()
    if not category:
        raise HTTPException(status_code=404, detail="Category not found")
    
    if request.category_name is not None:
        category.category_name = request.category_name
    if request.description is not None:
        category.description = request.description
    if request.base_rate is not None:
        category.base_rate = request.base_rate
    if request.room_size is not None:
        category.room_size = request.room_size
    if request.room_size_unit is not None:
        category.room_size_unit = request.room_size_unit
    if request.max_occupancy is not None:
        category.max_occupancy = request.max_occupancy
    if request.is_active is not None:
        category.is_active = request.is_active

    if request.beds is not None:
        category.beds.clear()
        for bed in request.beds:
            category.beds.append(RoomBed(room_category_id=category_id, bed_type=bed.type, quantity=bed.quantity))

    if request.views is not None:
        category.views.clear()
        for view_name in request.views:
            category.views.append(RoomView(room_category_id=category_id, view_name=view_name))

    if request.bathroom_features is not None:
        category.bathroom_features.clear()
        for feature_name in request.bathroom_features:
            category.bathroom_features.append(RoomBathroomFeature(room_category_id=category_id, feature_name=feature_name))

    if request.room_facilities is not None:
        category.room_facilities.clear()
        for facility_name in request.room_facilities:
            category.room_facilities.append(RoomFacility(room_category_id=category_id, facility_name=facility_name))

    if request.images is not None:
        category.images.clear()
        for idx, img in enumerate(request.images):
            if isinstance(img, str):
                image_url = img
                is_primary = (idx == 0)
            else:
                image_url = img.url
                is_primary = img.is_primary if hasattr(img, 'is_primary') else (idx == 0)
            category.images.append(RoomImage(room_category_id=category_id, image_url=image_url, display_order=idx, is_primary=is_primary))
        
    if request.photos is not None:
        category.photos.clear()
        for photo_url in request.photos:
            photo = RoomCategoryPhoto(
                room_category_id=category_id,
                photo_url=photo_url
            )
            category.photos.append(photo)

    # Sync amenities if provided
    if request.amenities is not None or request.amenity_ids is not None:
        await db.execute(delete(RoomAmenity).where(RoomAmenity.room_category_id == category_id))
        amenity_ids_to_add = []
        seen_amenity_ids = set()
        if request.amenity_ids:
            for aid in request.amenity_ids:
                if aid not in seen_amenity_ids:
                    seen_amenity_ids.add(aid)
                    amenity_ids_to_add.append(aid)
        if request.amenities:
            for item in request.amenities:
                aid = item if isinstance(item, int) else (item.get("id") or item.get("amenity_id") if isinstance(item, dict) else None)
                if aid and int(aid) not in seen_amenity_ids:
                    seen_amenity_ids.add(int(aid))
                    amenity_ids_to_add.append(int(aid))
        for aid in amenity_ids_to_add:
            db.add(RoomAmenity(room_category_id=category_id, amenity_id=aid))

    # Sync rate plans (price rates) if provided
    rate_list = request.available_rates if request.available_rates is not None else (
        request.rates if request.rates is not None else (
            request.price_rates if request.price_rates is not None else None
        )
    )
    if rate_list is not None:
        await db.execute(delete(RoomRatePlan).where(RoomRatePlan.room_category_id == category_id))
        for rate_item in rate_list:
            rate_dict = rate_item.model_dump() if hasattr(rate_item, 'model_dump') else (rate_item.dict() if hasattr(rate_item, 'dict') else dict(rate_item))
            db.add(RoomRatePlan(room_category_id=category_id, **rate_dict))

    # Sync policies if provided
    if request.policies is not None or request.policy_ids is not None:
        await db.execute(delete(RoomPolicy).where(RoomPolicy.room_category_id == category_id))
        policy_assignments = []
        if request.policy_ids:
            for pid in request.policy_ids:
                policy_assignments.append({"policy_id": pid})
        if request.policies:
            for item in request.policies:
                if isinstance(item, int):
                    policy_assignments.append({"policy_id": item})
                elif hasattr(item, 'model_dump'):
                    policy_assignments.append(item.model_dump())
                elif hasattr(item, 'dict'):
                    policy_assignments.append(item.dict())
                elif isinstance(item, dict):
                    policy_assignments.append(item)
        for pas in policy_assignments:
            pid = pas.get("policy_id")
            if pid:
                val = pas.get("value")
                is_act = pas.get("is_active", True)
                db.add(RoomPolicy(room_category_id=category_id, policy_id=pid, value=val, is_active=is_act))

    db.add(category)
    await db.commit()
    
    # Reload category with all relationships
    result = await db.execute(
        select(RoomCategory)
        .options(
            selectinload(RoomCategory.photos),
            selectinload(RoomCategory.beds),
            selectinload(RoomCategory.views),
            selectinload(RoomCategory.bathroom_features),
            selectinload(RoomCategory.room_facilities),
            selectinload(RoomCategory.images),
            selectinload(RoomCategory.amenity_assignments).selectinload(RoomAmenity.amenity),
            selectinload(RoomCategory.available_rates),
            selectinload(RoomCategory.policies).selectinload(RoomPolicy.policy)
        )
        .where(RoomCategory.room_category_id == category_id)
    )
    return result.scalar_one()


@router.delete("/categories/{category_id}")
async def delete_room_category(
    category_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Delete a room category"""
    from app.models import RoomCategory, Room
    result = await db.execute(select(RoomCategory).where(RoomCategory.room_category_id == category_id))
    category = result.scalar_one_or_none()
    if not category:
        raise HTTPException(status_code=404, detail="Category not found")
        
    # Check if category has rooms
    rooms_check = await db.execute(select(Room).where(Room.room_category_id == category_id))
    if rooms_check.scalars().first():
        raise HTTPException(status_code=400, detail="Cannot delete category with active rooms assigned to it.")
        
    await db.delete(category)
    await db.commit()
    return {"message": "Category deleted successfully"}


@router.post("/categories/upload")
async def upload_category_photo(
    file: UploadFile = File(...),
    current_user: dict = Depends(get_current_user)
):
    """Upload a room category photo"""
    from app.utils.upload import validate_and_save_upload
    photo_url = validate_and_save_upload(file, "categories")
    return {"photo_url": photo_url}


@router.post("/rooms", response_model=RoomResponse, status_code=status.HTTP_201_CREATED)
async def create_room_unit(
    request: RoomCreate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Create a new room unit with beds, views, bathroom features, facilities, and images"""
    from app.models import Room, RoomCategory, RoomBed, RoomView, RoomBathroomFeature, RoomFacility, RoomImage
    from sqlalchemy.exc import IntegrityError
    from sqlalchemy.orm import selectinload

    # Verify category exists
    cat_check = await db.execute(select(RoomCategory).where(RoomCategory.room_category_id == request.room_category_id))
    if not cat_check.scalar_one_or_none():
        raise HTTPException(status_code=404, detail="Room category not found")

    # Check room_number uniqueness
    existing = await db.execute(select(Room).where(Room.room_number == request.room_number))
    if existing.scalar_one_or_none():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Room number '{request.room_number}' already exists. Please choose a unique room number."
        )

    try:
        room = Room(
            room_category_id=request.room_category_id,
            room_number=request.room_number,
            room_name=request.room_name,
            building=request.building,
            wing=request.wing,
            floor=request.floor,
            room_status=request.room_status,
            is_active=request.is_active
        )
        db.add(room)

        await db.commit()
    except IntegrityError as e:
        await db.rollback()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Integrity error creating room: {str(e.orig) if hasattr(e, 'orig') else str(e)}"
        )
    except Exception as e:
        await db.rollback()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to create room: {str(e)}"
        )

    # Reload with category
    result = await db.execute(
        select(Room)
        .where(Room.room_id == room.room_id)
        .options(selectinload(Room.category))
    )
    return result.scalar_one()


@router.put("/rooms/{room_id}", response_model=RoomResponse)
async def update_room_unit(
    room_id: int,
    request: RoomUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Update room unit details and child collections"""
    from app.models import Room, RoomCategory, RoomBed, RoomView, RoomBathroomFeature, RoomFacility, RoomImage
    from sqlalchemy import delete
    from sqlalchemy.exc import IntegrityError
    from sqlalchemy.orm import selectinload

    result = await db.execute(
        select(Room)
        .where(Room.room_id == room_id)
        .options(selectinload(Room.category))
    )
    room = result.scalar_one_or_none()
    if not room:
        raise HTTPException(status_code=404, detail="Room not found")

    if request.room_category_id is not None:
        cat_check = await db.execute(select(RoomCategory).where(RoomCategory.room_category_id == request.room_category_id))
        if not cat_check.scalar_one_or_none():
            raise HTTPException(status_code=404, detail="Room category not found")
        room.room_category_id = request.room_category_id

    if request.room_number is not None and request.room_number != room.room_number:
        dup_check = await db.execute(select(Room).where(Room.room_number == request.room_number))
        if dup_check.scalar_one_or_none():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Room number '{request.room_number}' already exists. Please choose a unique room number."
            )
        room.room_number = request.room_number

    if request.room_name is not None:
        room.room_name = request.room_name
    if request.building is not None:
        room.building = request.building
    if request.wing is not None:
        room.wing = request.wing
    if request.floor is not None:
        room.floor = request.floor
    if request.room_status is not None:
        room.room_status = request.room_status
    if request.is_active is not None:
        room.is_active = request.is_active

    try:
        db.add(room)
        await db.commit()
    except IntegrityError as e:
        await db.rollback()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Integrity error updating room: {str(e.orig) if hasattr(e, 'orig') else str(e)}"
        )
    except Exception as e:
        await db.rollback()
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Failed to update room: {str(e)}"
        )

    res = await db.execute(
        select(Room)
        .where(Room.room_id == room_id)
        .options(selectinload(Room.category))
    )
    return res.scalar_one()


@router.delete("/rooms/{room_id}")
async def delete_room_unit(
    room_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Delete a room unit"""
    from app.models import Room, AccommodationReservation
    result = await db.execute(select(Room).where(Room.room_id == room_id))
    room = result.scalar_one_or_none()
    if not room:
        raise HTTPException(status_code=404, detail="Room not found")
        
    # Check if there are active bookings
    bookings_check = await db.execute(
        select(AccommodationReservation)
        .where(
            and_(
                AccommodationReservation.room_id == room_id,
                AccommodationReservation.reservation_status.in_(["Pending", "Confirmed", "CheckedIn"])
            )
        )
    )
    if bookings_check.scalars().first():
        raise HTTPException(status_code=400, detail="Cannot delete room with active reservations.")
        
    await db.delete(room)
    await db.commit()
    return {"message": "Room deleted successfully"}


@router.get("/reservations", response_model=List[AccommodationReservationResponse])
async def get_all_reservations(
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Retrieve all reservations"""
    from app.models import AccommodationReservation
    from sqlalchemy.orm import selectinload
    result = await db.execute(
        select(AccommodationReservation)
        .options(
            selectinload(AccommodationReservation.customer),
            selectinload(AccommodationReservation.guest_details)
        )
        .order_by(AccommodationReservation.created_at.desc())
    )
    reservations = result.scalars().all()
    for res in reservations:
        if res.customer:
            res.guest_name = res.customer.full_name
            res.guest_email = res.customer.email
    return reservations


@router.delete("/reservations/{reservation_id}")
async def delete_reservation(
    reservation_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    """Delete/cancel a reservation and free up room status"""
    from app.models import AccommodationReservation, Room
    result = await db.execute(select(AccommodationReservation).where(AccommodationReservation.reservation_id == reservation_id))
    res = result.scalar_one_or_none()
    if not res:
        raise HTTPException(status_code=404, detail="Reservation not found")
        
    # Re-release the room to Available if status was CheckedIn or Reserved
    if res.reservation_status in ["Pending", "Confirmed", "CheckedIn"]:
        room_check = await db.execute(select(Room).where(Room.room_id == res.room_id))
        room = room_check.scalar_one_or_none()
        if room:
            room.room_status = "Available"
            db.add(room)
            
    # Trigger cancellation notification event
    try:
        from app.services.notifications import NotificationService
        notif_service = NotificationService(db)
        await notif_service.create_event(
            event_type="Reservation Cancelled",
            reference_type="AccommodationReservation",
            reference_id=str(res.reservation_id)
        )
    except Exception:
        pass

    await db.delete(res)
    await db.commit()
    return {"message": "Reservation deleted successfully"}


# =====================================================================
# ROOM AMENITIES, RATES, AND POLICIES ADMIN ENDPOINTS
# =====================================================================

from app.schemas import (
    AmenityCategoryCreate, AmenityCategoryUpdate, AmenityCategoryResponse,
    AmenityCreate, AmenityUpdate, AmenityResponse,
    RoomRatePlanCreate, RoomRatePlanUpdate, RoomRatePlanResponse,
    PolicyCreate, PolicyUpdate, PolicyResponse,
    RoomPolicyCreate, RoomPolicyUpdate, RoomPolicyResponse
)

@router.get("/amenity-categories", response_model=List[AmenityCategoryResponse])
async def get_amenity_categories(
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import AmenityCategory
    result = await db.execute(select(AmenityCategory).order_by(AmenityCategory.name))
    return result.scalars().all()

@router.post("/amenity-categories", response_model=AmenityCategoryResponse)
async def create_amenity_category(
    request: AmenityCategoryCreate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import AmenityCategory
    cat = AmenityCategory(**request.model_dump())
    db.add(cat)
    await db.commit()
    await db.refresh(cat)
    return cat

@router.put("/amenity-categories/{category_id}", response_model=AmenityCategoryResponse)
async def update_amenity_category(
    category_id: int,
    request: AmenityCategoryUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import AmenityCategory
    result = await db.execute(select(AmenityCategory).where(AmenityCategory.category_id == category_id))
    cat = result.scalar_one_or_none()
    if not cat:
        raise HTTPException(status_code=404, detail="Category not found")
    
    for key, value in request.dict(exclude_unset=True).items():
        setattr(cat, key, value)
        
    await db.commit()
    await db.refresh(cat)
    return cat

@router.delete("/amenity-categories/{category_id}")
async def delete_amenity_category(
    category_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import AmenityCategory
    result = await db.execute(select(AmenityCategory).where(AmenityCategory.category_id == category_id))
    cat = result.scalar_one_or_none()
    if not cat:
        raise HTTPException(status_code=404, detail="Category not found")
    await db.delete(cat)
    await db.commit()
    return {"message": "Deleted successfully"}

@router.get("/amenities", response_model=List[AmenityResponse])
async def get_amenities(
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import Amenity
    from sqlalchemy.orm import selectinload
    result = await db.execute(select(Amenity).options(selectinload(Amenity.category)).order_by(Amenity.name))
    return result.scalars().all()

@router.post("/amenities", response_model=AmenityResponse)
async def create_amenity(
    request: AmenityCreate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import Amenity
    from sqlalchemy.orm import selectinload
    amenity = Amenity(**request.model_dump())
    db.add(amenity)
    await db.commit()
    
    res = await db.execute(select(Amenity).options(selectinload(Amenity.category)).where(Amenity.amenity_id == amenity.amenity_id))
    return res.scalar_one()

@router.put("/amenities/{amenity_id}", response_model=AmenityResponse)
async def update_amenity(
    amenity_id: int,
    request: AmenityUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import Amenity
    from sqlalchemy.orm import selectinload
    result = await db.execute(select(Amenity).options(selectinload(Amenity.category)).where(Amenity.amenity_id == amenity_id))
    amenity = result.scalar_one_or_none()
    if not amenity:
        raise HTTPException(status_code=404, detail="Amenity not found")
    
    for key, value in request.dict(exclude_unset=True).items():
        setattr(amenity, key, value)
        
    await db.commit()
    
    res = await db.execute(select(Amenity).options(selectinload(Amenity.category)).where(Amenity.amenity_id == amenity_id))
    return res.scalar_one()

@router.delete("/amenities/{amenity_id}")
async def delete_amenity(
    amenity_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import Amenity
    result = await db.execute(select(Amenity).where(Amenity.amenity_id == amenity_id))
    amenity = result.scalar_one_or_none()
    if not amenity:
        raise HTTPException(status_code=404, detail="Amenity not found")
    await db.delete(amenity)
    await db.commit()
    return {"message": "Deleted successfully"}

@router.post("/categories/{category_id}/amenities")
async def assign_amenities_to_room(
    category_id: int,
    amenity_ids: List[int],
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import RoomCategory, Amenity, RoomAmenity
    from sqlalchemy.exc import IntegrityError
    
    room_res = await db.execute(select(RoomCategory).where(RoomCategory.room_category_id == category_id))
    if not room_res.scalar_one_or_none():
        raise HTTPException(status_code=404, detail="Category not found")
        
    # Clear existing
    await db.execute(RoomAmenity.__table__.delete().where(RoomAmenity.room_category_id == category_id))
    
    for a_id in amenity_ids:
        db.add(RoomAmenity(room_category_id=category_id, amenity_id=a_id))
        
    try:
        await db.commit()
    except IntegrityError:
        await db.rollback()
        raise HTTPException(status_code=400, detail="Invalid amenity ID provided")
        
    return {"message": "Amenities assigned successfully"}

@router.get("/categories/{category_id}/rates", response_model=List[RoomRatePlanResponse])
async def get_room_rates(
    category_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import RoomRatePlan
    result = await db.execute(select(RoomRatePlan).where(RoomRatePlan.room_category_id == category_id))
    return result.scalars().all()

@router.post("/categories/{category_id}/rates", response_model=RoomRatePlanResponse)
async def create_room_rate(
    category_id: int,
    request: RoomRatePlanCreate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import RoomRatePlan, RoomCategory
    room_res = await db.execute(select(RoomCategory).where(RoomCategory.room_category_id == category_id))
    if not room_res.scalar_one_or_none():
        raise HTTPException(status_code=404, detail="Category not found")
        
    rate = RoomRatePlan(room_category_id=category_id, **request.model_dump())
    db.add(rate)
    await db.commit()
    await db.refresh(rate)
    return rate

@router.put("/categories/{category_id}/rates/{rate_id}", response_model=RoomRatePlanResponse)
async def update_room_rate(
    category_id: int,
    rate_id: int,
    request: RoomRatePlanUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import RoomRatePlan
    result = await db.execute(select(RoomRatePlan).where(
        and_(RoomRatePlan.rate_id == rate_id, RoomRatePlan.room_category_id == category_id)
    ))
    rate = result.scalar_one_or_none()
    if not rate:
        raise HTTPException(status_code=404, detail="Rate plan not found")
        
    for key, value in request.dict(exclude_unset=True).items():
        setattr(rate, key, value)
        
    await db.commit()
    await db.refresh(rate)
    return rate

@router.delete("/categories/{category_id}/rates/{rate_id}")
async def delete_room_rate(
    category_id: int,
    rate_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import RoomRatePlan
    result = await db.execute(select(RoomRatePlan).where(
        and_(RoomRatePlan.rate_id == rate_id, RoomRatePlan.room_category_id == category_id)
    ))
    rate = result.scalar_one_or_none()
    if not rate:
        raise HTTPException(status_code=404, detail="Rate plan not found")
    await db.delete(rate)
    await db.commit()
    return {"message": "Deleted successfully"}

# --- Policy Management ---

@router.get("/policies", response_model=List[PolicyResponse], tags=["Policies"])
async def get_policies(
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import Policy
    result = await db.execute(select(Policy).order_by(Policy.title))
    return result.scalars().all()


@router.post("/policies", response_model=PolicyResponse, tags=["Policies"])
async def create_policy(
    request: PolicyCreate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import Policy
    policy = Policy(**request.model_dump())
    db.add(policy)
    await db.commit()
    await db.refresh(policy)
    return policy


@router.put("/policies/{policy_id}", response_model=PolicyResponse, tags=["Policies"])
async def update_policy(
    policy_id: int,
    request: PolicyUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import Policy
    result = await db.execute(select(Policy).where(Policy.policy_id == policy_id))
    policy = result.scalar_one_or_none()
    if not policy:
        raise HTTPException(status_code=404, detail="Policy not found")
        
    for key, value in request.model_dump(exclude_unset=True).items():
        setattr(policy, key, value)
        
    await db.commit()
    await db.refresh(policy)
    return policy


@router.delete("/policies/{policy_id}", tags=["Policies"])
async def delete_policy(
    policy_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import Policy
    result = await db.execute(select(Policy).where(Policy.policy_id == policy_id))
    policy = result.scalar_one_or_none()
    if not policy:
        raise HTTPException(status_code=404, detail="Policy not found")
    await db.delete(policy)
    await db.commit()
    return {"message": "Deleted successfully"}


# --- Room Category Policy Assignments ---

@router.get("/categories/{category_id}/policies", response_model=List[RoomPolicyResponse], summary="Get Room Category Policies")
async def get_room_category_policies(
    category_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import RoomPolicy, Policy
    from sqlalchemy.orm import selectinload
    result = await db.execute(
        select(RoomPolicy)
        .options(selectinload(RoomPolicy.policy))
        .where(RoomPolicy.room_category_id == category_id)
    )
    return result.scalars().all()

@router.post("/categories/{category_id}/policies", response_model=RoomPolicyResponse, summary="Assign Policy To Category")
async def assign_policy_to_category(
    category_id: int,
    request: RoomPolicyCreate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import RoomPolicy, RoomCategory, Policy
    from sqlalchemy.orm import selectinload
    room_res = await db.execute(select(RoomCategory).where(RoomCategory.room_category_id == category_id))
    if not room_res.scalar_one_or_none():
        raise HTTPException(status_code=404, detail="Category not found")
        
    policy_res = await db.execute(select(Policy).where(Policy.policy_id == request.policy_id))
    if not policy_res.scalar_one_or_none():
        raise HTTPException(status_code=404, detail="Policy not found")
        
    policy_assignment = RoomPolicy(room_category_id=category_id, **request.model_dump())
    db.add(policy_assignment)
    await db.commit()
    
    # Reload with policy relation
    result = await db.execute(
        select(RoomPolicy)
        .options(selectinload(RoomPolicy.policy))
        .where(RoomPolicy.id == policy_assignment.id)
    )
    return result.scalar_one()

@router.put("/categories/{category_id}/policies/{assignment_id}", response_model=RoomPolicyResponse)
async def update_room_policy(
    category_id: int,
    assignment_id: int,
    request: RoomPolicyUpdate,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import RoomPolicy, Policy
    from sqlalchemy.orm import selectinload
    result = await db.execute(
        select(RoomPolicy)
        .options(selectinload(RoomPolicy.policy))
        .where(
            and_(RoomPolicy.id == assignment_id, RoomPolicy.room_category_id == category_id)
        )
    )
    policy_assignment = result.scalar_one_or_none()
    if not policy_assignment:
        raise HTTPException(status_code=404, detail="Policy assignment not found")
        
    for key, value in request.model_dump(exclude_unset=True).items():
        setattr(policy_assignment, key, value)
        
    await db.commit()
    await db.refresh(policy_assignment)
    return policy_assignment

@router.delete("/categories/{category_id}/policies/{assignment_id}")
async def delete_room_policy(
    category_id: int,
    assignment_id: int,
    db: AsyncSession = Depends(get_db),
    current_user: dict = Depends(get_current_user)
):
    from app.models import RoomPolicy
    result = await db.execute(select(RoomPolicy).where(
        and_(RoomPolicy.id == assignment_id, RoomPolicy.room_category_id == category_id)
    ))
    policy_assignment = result.scalar_one_or_none()
    if not policy_assignment:
        raise HTTPException(status_code=404, detail="Policy assignment not found")
    await db.delete(policy_assignment)
    await db.commit()
    return {"message": "Deleted successfully"}
