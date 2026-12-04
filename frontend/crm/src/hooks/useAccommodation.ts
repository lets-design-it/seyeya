import { useState, useEffect } from 'react';
import { useNotification } from '../context/NotificationContext';
import { api } from '../services/api';

export interface RoomType {
  id: string;
  name: string;
  priceUGX: number;
  priceUSD: number;
  capacity: string;
  maxOccupancy?: number;
  amenities: string[];
  description: string;
  image: string;
  photos?: string[];
  rateOptions?: any[];
  selectedAmenityIds?: (string | number)[];
  selectedPolicyIds?: (string | number)[];
}

export interface RoomUnit {
  id: string;
  roomNumber: string;
  roomCategoryId: string;
  floor: string;
  roomStatus: 'Available' | 'Reserved' | 'Occupied' | 'Maintenance';
  maxOccupancy: number;
  description?: string;
  amenities?: string[];
}

export interface BookingRecord {
  id: string;
  roomId: string; // Points to Category ID for compatibility
  roomName: string; // Category Name
  roomUnitId?: string; // Specific assigned Room Unit ID
  roomUnitNumber?: string; // Specific assigned Room Unit Number
  guestName: string;
  email: string;
  checkIn: string;
  checkOut: string;
  checkInTime?: string;
  checkOutTime?: string;
  discountAmount?: number;
  discountedBy?: string;
  discountReason?: string;
  discountAuthorizerId?: number;
  discountAuthorizerName?: string;
  discountVerificationStatus?: 'Pending' | 'Verified' | 'Rejected';
  discountVerifiedByName?: string;
  status: 'Reserved' | 'Checked In' | 'Checked Out' | 'Cancelled' | 'Confirmed' | 'Pending';
  totalPaid: number; // in UGX
  customerId?: number;
  guests?: { customer_id: number; is_child: boolean }[];
  ratePlanId?: string;
  ratePlanName?: string;
  rateInclusions?: string[];
}

const RESERVATION_TIMES_STORAGE_KEY = 'seyeya_reservation_times';
const RESERVATION_DISCOUNTS_STORAGE_KEY = 'seyeya_reservation_discounts';

interface StoredReservationDiscount {
  discountAmount?: number;
  discountedBy?: string;
  discountReason?: string;
  discountAuthorizerId?: number;
  discountAuthorizerName?: string;
  discountVerificationStatus?: 'Pending' | 'Verified' | 'Rejected';
  discountVerifiedByName?: string;
}

function loadSavedReservationDiscounts(): Record<string, StoredReservationDiscount> {
  try {
    const raw = localStorage.getItem(RESERVATION_DISCOUNTS_STORAGE_KEY);
    if (!raw) return {};
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch {
    return {};
  }
}

function saveReservationDiscount(
  reservationId: string | number | undefined,
  discount: StoredReservationDiscount
) {
  if (!reservationId) return;
  try {
    const existing = loadSavedReservationDiscounts();
    if (!discount.discountAmount || discount.discountAmount <= 0) {
      delete existing[String(reservationId)];
    } else {
      existing[String(reservationId)] = discount;
    }
    localStorage.setItem(RESERVATION_DISCOUNTS_STORAGE_KEY, JSON.stringify(existing));
  } catch {
    // ignore storage errors
  }
}

function loadSavedReservationTimes(): Record<string, { checkInTime?: string; checkOutTime?: string }> {
  try {
    const raw = localStorage.getItem(RESERVATION_TIMES_STORAGE_KEY);
    if (!raw) return {};
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch {
    return {};
  }
}

function saveReservationTimes(
  reservationId: string | number | undefined,
  checkInTime?: string,
  checkOutTime?: string
) {
  if (!reservationId || (!checkInTime && !checkOutTime)) return;
  try {
    const existing = loadSavedReservationTimes();
    existing[String(reservationId)] = { checkInTime, checkOutTime };
    localStorage.setItem(RESERVATION_TIMES_STORAGE_KEY, JSON.stringify(existing));
  } catch {
    // ignore storage errors
  }
}

const getErrorMessage = (err: any, fallback = 'An error occurred'): string => {
  if (!err) return fallback;
  const detail = err.response?.data?.detail;
  if (typeof detail === 'string') return detail;
  if (Array.isArray(detail)) {
    return detail.map((d: any) => `${d.loc.slice(1).join('.') || 'error'}: ${d.msg}`).join(', ');
  }
  if (typeof detail === 'object' && detail !== null) {
    return JSON.stringify(detail);
  }
  return err.message || fallback;
};

export const useAccommodation = () => {
  const { addNotification } = useNotification();
  const [categories, setCategories] = useState<RoomType[]>([]);
  const [roomUnits, setRoomUnits] = useState<RoomUnit[]>([]);
  const [bookings, setBookings] = useState<BookingRecord[]>([]);
  const [isLoading, setIsLoading] = useState(false);

  const fetchAccommodationData = async () => {
    setIsLoading(true);
    try {
      // 1. Fetch categories with rates, amenities, and policies
      const catRes = await api.get('/accommodation/categories');
      const parsedCats = catRes.data.map((c: any) => {
        const dbPhotos = c.photos ? c.photos.map((p: any) => p.photo_url) : [];
        const defaultImg = dbPhotos.length > 0 ? dbPhotos[0] : 'https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=300';

        const mappedRates = (c.available_rates && c.available_rates.length > 0)
          ? c.available_rates.map((r: any) => ({
              id: String(r.rate_id),
              name: r.rate_name,
              priceUGX: Number(r.price || 0),
              priceUSD: Number(r.price || 0),
              description: r.description || '',
              inclusions: r.inclusions || [],
              isActive: r.is_active !== false
            }))
          : undefined;

        const mappedAmenityIds = (c.amenity_assignments && c.amenity_assignments.length > 0)
          ? c.amenity_assignments.map((a: any) => String(a.amenity_id))
          : undefined;

        const mappedPolicyIds = (c.policies && c.policies.length > 0)
          ? c.policies.map((p: any) => String(p.policy_id))
          : undefined;

        const extractedAmenityNames: string[] = [];
        if (c.amenities && Array.isArray(c.amenities) && c.amenities.length > 0) {
          c.amenities.forEach((grp: any) => {
            if (grp.amenities && Array.isArray(grp.amenities)) {
              grp.amenities.forEach((am: any) => {
                if (am && am.name) extractedAmenityNames.push(am.name);
              });
            } else if (typeof grp === 'string') {
              extractedAmenityNames.push(grp);
            }
          });
        }
        if (extractedAmenityNames.length === 0 && c.amenity_assignments && Array.isArray(c.amenity_assignments)) {
          c.amenity_assignments.forEach((assignment: any) => {
            if (assignment.amenity && assignment.amenity.name) {
              extractedAmenityNames.push(assignment.amenity.name);
            }
          });
        }

        return {
          id: String(c.room_category_id),
          name: c.category_name,
          priceUGX: Number(c.base_rate || 0),
          priceUSD: Number(c.base_rate || 0),
          capacity: "2 Adults, 1 Child",
          maxOccupancy: c.max_occupancy ? Number(c.max_occupancy) : undefined,
          amenities: extractedAmenityNames,
          description: c.description || "",
          image: defaultImg,
          photos: dbPhotos,
          rateOptions: mappedRates,
          selectedAmenityIds: mappedAmenityIds,
          selectedPolicyIds: mappedPolicyIds
        };
      });
      setCategories(parsedCats);

      // 2. Fetch rooms
      const roomRes = await api.get('/accommodation/rooms/all');
      const parsedRooms = roomRes.data.map((r: any) => ({
        id: String(r.room_id),
        roomNumber: r.room_number,
        roomCategoryId: String(r.room_category_id),
        floor: r.floor || "1st Floor",
        roomStatus: r.room_status as any,
        maxOccupancy: r.max_occupancy,
        description: r.description || "",
        amenities: r.amenities ? r.amenities.split(",").map((s: string) => s.trim()) : []
      }));
      setRoomUnits(parsedRooms);

      // 3. Fetch reservations
      const resRes = await api.get('/accommodation/reservations');
      const savedTimes = loadSavedReservationTimes();
      const savedDiscounts = loadSavedReservationDiscounts();
      const parsedBookings = resRes.data.map((b: any) => {
        const associatedRoom = b.room_id ? parsedRooms.find((r: any) => r.id === String(b.room_id)) : null;
        const categoryId = (b.category_id || b.room_category_id) ? String(b.category_id || b.room_category_id) : (associatedRoom ? associatedRoom.roomCategoryId : "");
        const associatedCat = parsedCats.find((c: any) => c.id === categoryId);
        const cachedTime = savedTimes[String(b.reservation_id)];
        const cachedDiscount = savedDiscounts[String(b.reservation_id)];
        
        let displayStatus: BookingRecord['status'] = 'Pending';
        if (b.reservation_status === 'Confirmed') displayStatus = 'Confirmed';
        else if (b.reservation_status === 'CheckedIn' || b.reservation_status === 'Checked In') displayStatus = 'Checked In';
        else if (b.reservation_status === 'CheckedOut' || b.reservation_status === 'Checked Out') displayStatus = 'Checked Out';
        else if (b.reservation_status === 'Cancelled') displayStatus = 'Cancelled';
        else if (b.reservation_status === 'Reserved') displayStatus = 'Reserved';

        const backendDiscount = b.discount_amount !== undefined && b.discount_amount !== null
          ? Number(b.discount_amount)
          : 0;
        const effectiveDiscount = backendDiscount > 0 ? backendDiscount : (cachedDiscount?.discountAmount || 0);
        const backendTotal = Number(b.total_amount);
        const effectiveTotal =
          backendDiscount === 0 && effectiveDiscount > 0
            ? Math.max(0, backendTotal - effectiveDiscount)
            : backendTotal;

        return {
          id: String(b.reservation_id),
          roomId: categoryId,
          roomName: associatedCat ? associatedCat.name : (associatedRoom ? "Cottage Room" : "Unassigned Room"),
          roomUnitId: b.room_id ? String(b.room_id) : "",
          roomUnitNumber: associatedRoom ? associatedRoom.roomNumber : "Unassigned",
          guestName: b.guest_name || `Customer #${b.customer_id}`,
          email: b.guest_email || "guest@seyeyalodge.com",
          checkIn: b.check_in_date,
          checkOut: b.check_out_date,
          checkInTime: b.check_in_time || cachedTime?.checkInTime || undefined,
          checkOutTime: b.check_out_time || cachedTime?.checkOutTime || undefined,
          discountAmount: effectiveDiscount > 0 ? effectiveDiscount : undefined,
          discountedBy: b.discounted_by || cachedDiscount?.discountedBy || undefined,
          discountReason: b.discount_reason || cachedDiscount?.discountReason || undefined,
          discountAuthorizerId: b.discount_authorizer_id || cachedDiscount?.discountAuthorizerId || undefined,
          discountAuthorizerName: b.discount_authorizer_name || cachedDiscount?.discountAuthorizerName || undefined,
          discountVerificationStatus:
            (b.discount_verification_status as BookingRecord['discountVerificationStatus']) ||
            cachedDiscount?.discountVerificationStatus ||
            undefined,
          discountVerifiedByName: cachedDiscount?.discountVerifiedByName || undefined,
          status: displayStatus,
          totalPaid: effectiveTotal,
          customerId: b.customer_id,
          guests: b.guest_details ? b.guest_details.map((gd: any) => ({
            customer_id: gd.customer_id,
            is_child: gd.is_child,
            name: gd.guest_name
          })) : []
        };
      });
      setBookings(parsedBookings);

    } catch (e) {
      console.error("Error fetching accommodation data from API:", e);
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    fetchAccommodationData();
  }, []);

  // Customer helper
  const getOrCreateCustomer = async (guestName: string, email: string) => {
    try {
      const customersRes = await api.get('/crm/customers');
      const existing = customersRes.data.find((c: any) => c.email && email && c.email.toLowerCase() === email.toLowerCase());
      if (existing) {
        return existing.customer_id;
      }
      
      const createRes = await api.post('/crm/customers', {
        full_name: guestName,
        email: email || undefined,
        is_active: true
      });
      return createRes.data.customer_id;
    } catch (err) {
      console.error("Error lookup/create customer:", err);
      return 1; // Fallback customer ID
    }
  };

  // Room Categories CRUD
  const addCategory = async (category: Omit<RoomType, 'id'>) => {
    try {
      const res = await api.post('/accommodation/categories', {
        category_name: category.name,
        description: category.description || '',
        base_rate: category.priceUGX || category.priceUSD || 0,
        is_active: true,
        photos: category.photos || []
      });

      const categoryId = res.data?.room_category_id || res.data?.id;

      if (categoryId) {
        // 1. Sync Assigned Amenities
        if (category.selectedAmenityIds && Array.isArray(category.selectedAmenityIds)) {
          const numericIds = category.selectedAmenityIds
            .map((id: any) => parseInt(String(id), 10))
            .filter((id: number) => !isNaN(id) && id > 0);
          if (numericIds.length > 0) {
            try {
              await api.post(`/accommodation/categories/${categoryId}/amenities`, numericIds);
            } catch (aErr) {
              console.warn("Category amenity assignment error:", aErr);
            }
          }
        }

        // 2. Sync Rate Options / Rate Plans
        if (category.rateOptions && Array.isArray(category.rateOptions)) {
          for (const rateOpt of category.rateOptions) {
            try {
              await api.post(`/accommodation/categories/${categoryId}/rates`, {
                rate_name: rateOpt.name,
                price: Number(rateOpt.priceUGX) || Number(rateOpt.priceUSD) || category.priceUGX || category.priceUSD,
                description: rateOpt.description || '',
                is_active: rateOpt.isActive !== false
              });
            } catch (rErr) {
              console.warn("Category rate plan error:", rErr);
            }
          }
        }

        // 3. Sync Category Policies
        if (category.selectedPolicyIds && Array.isArray(category.selectedPolicyIds)) {
          for (const polId of category.selectedPolicyIds) {
            const numericPolId = parseInt(String(polId), 10);
            if (!isNaN(numericPolId) && numericPolId > 0) {
              try {
                await api.post(`/accommodation/categories/${categoryId}/policies`, {
                  policy_id: numericPolId,
                  value: 'Standard Policy',
                  is_active: true
                });
              } catch (pErr) {
                console.warn("Category policy assignment error:", pErr);
              }
            }
          }
        }
      }

      await fetchAccommodationData();
      addNotification('Category Added', `Created new room category: ${category.name}`, 'booking');
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to add room category'), 'booking');
    }
  };

  const updateCategory = async (updatedCat: RoomType) => {
    try {
      const categoryId = updatedCat.id;
      await api.put(`/accommodation/categories/${categoryId}`, {
        category_name: updatedCat.name,
        description: updatedCat.description || '',
        base_rate: updatedCat.priceUGX || updatedCat.priceUSD || 0,
        is_active: true,
        photos: updatedCat.photos || []
      });

      // 1. Sync Assigned Amenities
      if (updatedCat.selectedAmenityIds && Array.isArray(updatedCat.selectedAmenityIds)) {
        const numericIds = updatedCat.selectedAmenityIds
          .map((id: any) => parseInt(String(id), 10))
          .filter((id: number) => !isNaN(id) && id > 0);
        if (numericIds.length > 0) {
          try {
            await api.post(`/accommodation/categories/${categoryId}/amenities`, numericIds);
          } catch (aErr) {
            console.warn("Category amenity assignment update error:", aErr);
          }
        }
      }

      // 2. Sync Rate Options / Rate Plans with Database Reconcile
      if (updatedCat.rateOptions && Array.isArray(updatedCat.rateOptions)) {
        try {
          const existingRatesRes = await api.get(`/accommodation/categories/${categoryId}/rates`);
          const dbRates: any[] = existingRatesRes.data || [];
          const keptRateIds = new Set(
            updatedCat.rateOptions
              .map(r => String(r.id))
              .filter(id => !id.startsWith('ro-') && !isNaN(Number(id)))
          );

          // A. Delete any rates in DB that were removed from rateOptions in the drawer
          for (const dbRate of dbRates) {
            if (!keptRateIds.has(String(dbRate.rate_id))) {
              try {
                await api.delete(`/accommodation/categories/${categoryId}/rates/${dbRate.rate_id}`);
              } catch (dErr) {
                console.warn(`Failed to delete removed rate plan ${dbRate.rate_id}:`, dErr);
              }
            }
          }

          // B. Update existing rates or create new rates
          for (const rateOpt of updatedCat.rateOptions) {
            const isExisting = !String(rateOpt.id).startsWith('ro-') && !isNaN(Number(rateOpt.id));
            const ratePayload = {
              rate_name: rateOpt.name,
              price: Number(rateOpt.priceUGX) || Number(rateOpt.priceUSD) || updatedCat.priceUGX || updatedCat.priceUSD,
              currency: 'USD',
              description: rateOpt.description || '',
              is_active: rateOpt.isActive !== false
            };

            if (isExisting) {
              try {
                await api.put(`/accommodation/categories/${categoryId}/rates/${rateOpt.id}`, ratePayload);
              } catch (uErr) {
                console.warn(`Failed to update rate plan ${rateOpt.id}:`, uErr);
              }
            } else {
              try {
                await api.post(`/accommodation/categories/${categoryId}/rates`, ratePayload);
              } catch (cErr) {
                console.warn(`Failed to create new rate plan:`, cErr);
              }
            }
          }
        } catch (ratesErr) {
          console.warn("Category rate plan reconcile error:", ratesErr);
        }
      }

      // 3. Sync Category Policies
      if (updatedCat.selectedPolicyIds && Array.isArray(updatedCat.selectedPolicyIds)) {
        for (const polId of updatedCat.selectedPolicyIds) {
          const numericPolId = parseInt(String(polId), 10);
          if (!isNaN(numericPolId) && numericPolId > 0) {
            try {
              await api.post(`/accommodation/categories/${categoryId}/policies`, {
                policy_id: numericPolId,
                value: 'Standard Policy',
                is_active: true
              });
            } catch (pErr) {
              console.warn("Category policy assignment update error:", pErr);
            }
          }
        }
      }

      await fetchAccommodationData();
      addNotification('Category Updated', `Updated room category: ${updatedCat.name}`, 'booking');
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to update category'), 'booking');
    }
  };

  const deleteCategory = async (id: string) => {
    try {
      await api.delete(`/accommodation/categories/${id}`);
      await fetchAccommodationData();
      addNotification('Category Removed', `Successfully deleted category`, 'booking');
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to delete category'), 'booking');
    }
  };

  // Room Units CRUD
  const addRoomUnit = async (room: Omit<RoomUnit, 'id'>) => {
    try {
      await api.post('/accommodation/rooms', {
        room_category_id: parseInt(room.roomCategoryId),
        room_number: room.roomNumber,
        floor: room.floor,
        room_status: room.roomStatus,
        max_occupancy: room.maxOccupancy,
        description: room.description || '',
        amenities: room.amenities ? room.amenities.join(',') : '',
        is_active: true
      });
      await fetchAccommodationData();
      addNotification('Room Unit Added', `Created room number: ${room.roomNumber}`, 'booking');
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to add room unit'), 'booking');
    }
  };

  const updateRoomUnit = async (updatedRoom: RoomUnit) => {
    try {
      await api.put(`/accommodation/rooms/${updatedRoom.id}`, {
        room_category_id: parseInt(updatedRoom.roomCategoryId),
        room_number: updatedRoom.roomNumber,
        floor: updatedRoom.floor,
        room_status: updatedRoom.roomStatus,
        max_occupancy: updatedRoom.maxOccupancy,
        description: updatedRoom.description || '',
        amenities: updatedRoom.amenities ? updatedRoom.amenities.join(',') : '',
        is_active: true
      });
      await fetchAccommodationData();
      addNotification('Room Unit Updated', `Updated room: ${updatedRoom.roomNumber}`, 'booking');
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to update room unit'), 'booking');
    }
  };

  const deleteRoomUnit = async (id: string) => {
    try {
      await api.delete(`/accommodation/rooms/${id}`);
      await fetchAccommodationData();
      addNotification('Room Unit Removed', `Deleted room successfully`, 'booking');
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to delete room unit'), 'booking');
    }
  };

  const updateRoomUnitStatus = async (id: string, newStatus: RoomUnit['roomStatus']) => {
    try {
      await api.put(`/accommodation/rooms/${id}`, {
        room_status: newStatus
      });
      await fetchAccommodationData();
    } catch (err) {
      console.error(err);
    }
  };

  // Bookings CRUD
  const isUnitBookedForDates = (unitId: string, checkIn: string, checkOut: string, excludeBookingId?: string) => {
    return bookings.some(b => {
      if (excludeBookingId && b.id === excludeBookingId) return false;
      if (b.roomUnitId !== unitId) return false;
      if (b.status === 'Cancelled' || b.status === 'Checked Out') return false;
      return b.checkIn < checkOut && b.checkOut > checkIn;
    });
  };

  const reserveRoom = async (
    room: RoomType,
    guestName: string,
    email: string,
    checkIn: string,
    checkOut: string,
    totalPrice: number,
    roomUnitId?: string,
    checkInTime?: string,
    checkOutTime?: string
  ) => {
    try {
      const customerId = await getOrCreateCustomer(guestName, email);
      
      const targetRoomId = roomUnitId && roomUnitId.trim() !== "" ? parseInt(roomUnitId) : null;
      const targetCategoryId = room && room.id ? parseInt(room.id) : null;

      const res = await api.post('/accommodation/reservations', {
        customer_id: customerId,
        room_id: targetRoomId,
        room_category_id: targetCategoryId,
        check_in_date: checkIn,
        check_out_date: checkOut,
        check_in_time: checkInTime || undefined,
        check_out_time: checkOutTime || undefined,
        num_adults: 2,
        num_children: 0,
        reservation_status: 'Pending'
      });
      saveReservationTimes(res.data?.reservation_id, checkInTime, checkOutTime);

      await fetchAccommodationData();
      addNotification('Room Booking Registered', `${guestName} reserved ${room.name}`, 'booking');
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to register reservation'), 'booking');
    }
  };

  const addBooking = async (booking: Omit<BookingRecord, 'id'>): Promise<BookingRecord | null> => {
    try {
      let customerId = booking.customerId;
      if (!customerId) {
        customerId = await getOrCreateCustomer(booking.guestName, booking.email);
      }
      
      const targetRoomId = booking.roomUnitId && booking.roomUnitId.trim() !== "" ? parseInt(booking.roomUnitId) : null;
      const targetCategoryId = booking.roomId && booking.roomId.trim() !== "" ? parseInt(booking.roomId) : null;

      const guestsList = booking.guests || [];
      const numAdults = guestsList.length > 0 ? guestsList.filter(g => !g.is_child).length : 1;
      const numChildren = guestsList.length > 0 ? guestsList.filter(g => g.is_child).length : 0;
      const discountAmt = booking.discountAmount && booking.discountAmount > 0 ? Number(booking.discountAmount) : 0;

      const res = await api.post('/accommodation/reservations', {
        customer_id: customerId,
        room_id: targetRoomId,
        room_category_id: targetCategoryId,
        category_id: targetCategoryId,
        check_in_date: booking.checkIn,
        check_out_date: booking.checkOut,
        check_in_time: booking.checkInTime || undefined,
        check_out_time: booking.checkOutTime || undefined,
        discount_amount: discountAmt,
        discounted_by: discountAmt > 0 ? booking.discountedBy : undefined,
        discount_reason: discountAmt > 0 ? booking.discountReason : undefined,
        discount_authorizer_id: discountAmt > 0 ? booking.discountAuthorizerId : undefined,
        discount_authorizer_name: discountAmt > 0 ? booking.discountAuthorizerName : undefined,
        num_adults: numAdults,
        num_children: numChildren,
        reservation_status: booking.status || 'Pending',
        guests: guestsList
      });
      const createdId = res.data?.reservation_id;
      saveReservationTimes(createdId, booking.checkInTime, booking.checkOutTime);
      if (discountAmt > 0) {
        saveReservationDiscount(createdId, {
          discountAmount: discountAmt,
          discountedBy: booking.discountedBy,
          discountReason: booking.discountReason,
          discountAuthorizerId: booking.discountAuthorizerId,
          discountAuthorizerName: booking.discountAuthorizerName,
          discountVerificationStatus: 'Pending',
        });
      }

      await fetchAccommodationData();
      addNotification('Booking Created', `Added booking successfully`, 'booking');
      return {
        ...booking,
        id: String(createdId || Date.now()),
        discountVerificationStatus: discountAmt > 0 ? 'Pending' : undefined,
      };
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to create booking'), 'booking');
      return null;
    }
  };

  const updateBooking = async (updatedBooking: BookingRecord): Promise<BookingRecord | null> => {
    try {
      let customerId = updatedBooking.customerId;
      if (!customerId) {
        customerId = await getOrCreateCustomer(updatedBooking.guestName, updatedBooking.email);
      }
      
      await api.delete(`/accommodation/reservations/${updatedBooking.id}`);
      saveReservationDiscount(updatedBooking.id, {});
      
      const targetRoomId = updatedBooking.roomUnitId && updatedBooking.roomUnitId.trim() !== "" ? parseInt(updatedBooking.roomUnitId) : null;
      const targetCategoryId = updatedBooking.roomId && updatedBooking.roomId.trim() !== "" ? parseInt(updatedBooking.roomId) : null;

      const guestsList = updatedBooking.guests || [];
      const numAdults = guestsList.length > 0 ? guestsList.filter(g => !g.is_child).length : 1;
      const numChildren = guestsList.length > 0 ? guestsList.filter(g => g.is_child).length : 0;
      const discountAmt = updatedBooking.discountAmount && updatedBooking.discountAmount > 0 ? Number(updatedBooking.discountAmount) : 0;

      const res = await api.post('/accommodation/reservations', {
        customer_id: customerId,
        room_id: targetRoomId,
        room_category_id: targetCategoryId,
        category_id: targetCategoryId,
        check_in_date: updatedBooking.checkIn,
        check_out_date: updatedBooking.checkOut,
        check_in_time: updatedBooking.checkInTime || undefined,
        check_out_time: updatedBooking.checkOutTime || undefined,
        discount_amount: discountAmt,
        discounted_by: discountAmt > 0 ? updatedBooking.discountedBy : undefined,
        discount_reason: discountAmt > 0 ? updatedBooking.discountReason : undefined,
        discount_authorizer_id: discountAmt > 0 ? updatedBooking.discountAuthorizerId : undefined,
        discount_authorizer_name: discountAmt > 0 ? updatedBooking.discountAuthorizerName : undefined,
        num_adults: numAdults,
        num_children: numChildren,
        reservation_status: updatedBooking.status || 'Pending',
        guests: guestsList
      });
      const newId = res.data?.reservation_id;
      saveReservationTimes(newId, updatedBooking.checkInTime, updatedBooking.checkOutTime);
      if (discountAmt > 0) {
        saveReservationDiscount(newId, {
          discountAmount: discountAmt,
          discountedBy: updatedBooking.discountedBy,
          discountReason: updatedBooking.discountReason,
          discountAuthorizerId: updatedBooking.discountAuthorizerId,
          discountAuthorizerName: updatedBooking.discountAuthorizerName,
          discountVerificationStatus: updatedBooking.discountVerificationStatus || 'Pending',
          discountVerifiedByName: updatedBooking.discountVerifiedByName,
        });
      }

      await fetchAccommodationData();
      addNotification('Booking Updated', `Modified booking details successfully`, 'booking');
      return {
        ...updatedBooking,
        id: String(newId || updatedBooking.id),
        discountVerificationStatus: discountAmt > 0 ? (updatedBooking.discountVerificationStatus || 'Pending') : undefined,
      };
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to update booking'), 'booking');
      return null;
    }
  };

  const verifyBookingDiscount = async (
    bookingId: string,
    approved: boolean,
    authorizerName?: string,
    note?: string
  ) => {
    try {
      await api.post(`/accommodation/reservations/${bookingId}/verify-discount`, {
        approved,
        note: note || undefined,
      });
    } catch {
      // Fallback to local state if remote endpoint is not yet deployed
    }

    const existing = loadSavedReservationDiscounts()[bookingId] || {};
    saveReservationDiscount(bookingId, {
      ...existing,
      discountVerificationStatus: approved ? 'Verified' : 'Rejected',
      discountVerifiedByName: authorizerName || existing.discountAuthorizerName,
    });

    setBookings((prev) =>
      prev.map((b) => {
        if (b.id !== bookingId) return b;
        const restoredTotal =
          !approved && b.discountAmount
            ? b.totalPaid + b.discountAmount
            : b.totalPaid;
        return {
          ...b,
          totalPaid: restoredTotal,
          discountVerificationStatus: approved ? 'Verified' : 'Rejected',
          discountVerifiedByName: authorizerName || b.discountAuthorizerName,
        };
      })
    );

    addNotification(
      approved ? 'Discount Verified' : 'Discount Rejected',
      approved
        ? `Discount on reservation #${bookingId} verified by ${authorizerName || 'Authorizer'}.`
        : `Discount on reservation #${bookingId} was rejected${note ? `: ${note}` : '.'}`,
      'booking'
    );
    await fetchAccommodationData();
  };

  const updateBookingStatus = async (bookingId: string, newStatus: BookingRecord['status']) => {
    try {
      if (newStatus === 'Checked In') {
        await api.post(`/accommodation/reservations/${bookingId}/checkin`);
        addNotification('Guest Check-in Alert', 'Checked in guest successfully', 'booking');
      } else if (newStatus === 'Checked Out') {
        await api.post(`/accommodation/reservations/${bookingId}/checkout`);
        addNotification('Guest Check-out Alert', 'Checked out guest successfully', 'booking');
      } else {
        await api.patch(`/accommodation/reservations/${bookingId}`, {
          reservation_status: newStatus
        });
        addNotification('Booking Status Updated', `Updated status to ${newStatus}`, 'booking');
      }
      await fetchAccommodationData();
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to update booking status'), 'booking');
    }
  };

  const deleteBooking = async (id: string) => {
    try {
      await api.delete(`/accommodation/reservations/${id}`);
      await fetchAccommodationData();
      addNotification('Booking Removed', `Deleted booking successfully`, 'booking');
    } catch (err: any) {
      console.error(err);
      addNotification('Error', getErrorMessage(err, 'Failed to delete booking'), 'booking');
    }
  };

  const deleteCategoryRate = async (categoryId: string, rateId: string) => {
    try {
      // 1. Optimistically update local categories state immediately
      setCategories(prevCats => prevCats.map(cat => {
        if (cat.id === categoryId) {
          const updatedRates = (cat.rateOptions || []).filter(r => String(r.id) !== String(rateId));
          return { ...cat, rateOptions: updatedRates };
        }
        return cat;
      }));

      // 2. Call backend DELETE endpoint if it's a persisted rate (numeric ID)
      if (!String(rateId).startsWith('ro-') && !isNaN(Number(rateId))) {
        await api.delete(`/accommodation/categories/${categoryId}/rates/${rateId}`);
      }
      return true;
    } catch (err: any) {
      console.error('Failed to delete category rate plan:', err);
      await fetchAccommodationData();
      throw err;
    }
  };

  return {
    rooms: categories, // client Accommodation compatibility
    categories,
    roomUnits,
    bookings,
    reserveRoom,
    addBooking,
    updateBooking,
    verifyBookingDiscount,
    deleteBooking,
    updateBookingStatus,
    addCategory,
    updateCategory,
    deleteCategory,
    deleteCategoryRate,
    addRoomUnit,
    updateRoomUnit,
    deleteRoomUnit,
    updateRoomUnitStatus,
    isLoading
  };
};
