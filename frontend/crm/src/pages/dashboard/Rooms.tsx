import React, { useState, useMemo, useEffect, useRef, useCallback } from 'react';
import { api } from '../../services/api';
import { toast } from 'sonner';
import { RegisterGuestModal } from '../../components/RegisterGuestModal';
import { DatePicker } from '@/components/ui/date-picker';
import { useAccommodation, RoomType, RoomUnit, BookingRecord } from '../../hooks/useAccommodation';
import { useCurrency } from '../../context/CurrencyContext';
import { useAuth } from '../../hooks/useAuth';
import { useNotification } from '../../context/NotificationContext';
import { useRoomAssets, autoDetectAmenityIcon, autoDetectPolicyIcon, renderAssetIcon } from '@/hooks/useRoomAssets.tsx';
import { AmenitiesView } from './AmenitiesView';
import { PoliciesView } from './PoliciesView';
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import {
  Drawer,
  DrawerContent,
  DrawerHeader,
  DrawerTitle,
  DrawerDescription,
} from "@/components/ui/drawer";
import { Button } from '../../components/Button';
import { Button as ShadcnButton } from "@/components/ui/button";
import {
  useReactTable,
  getCoreRowModel,
  getFilteredRowModel,
  getPaginationRowModel,
  getSortedRowModel,
  flexRender,
  ColumnDef,
  VisibilityState,
  SortingState
} from '@tanstack/react-table';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import {
  DropdownMenu,
  DropdownMenuCheckboxItem,
  DropdownMenuContent,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { Input as ShadcnInput } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import {
  Plus,
  Edit2,
  Trash2,
  X,
  Search,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  SlidersHorizontal,
  RotateCcw,
  Bed,
  Calendar,
  Hash,
  MapPin,
  ClipboardList,
  Grid,
  CheckCircle,
  User,
  UserPlus,
  AlertCircle,
  UserCheck,
  ShieldAlert,
  Upload,
  RotateCw,
  Crop,
  Check,
  Sparkles,
  FileText,
  Tag,
  ShieldCheck,
  Percent
} from 'lucide-react';

export interface CategoryRateOption {
  id: string;
  name: string;
  priceUGX: number | string;
  priceUSD: number | string;
  description?: string;
  inclusions?: string[];
  isActive: boolean;
}

const getImageUrl = (url: string) => {
  if (!url) return '';
  if (url.startsWith('http://') || url.startsWith('https://') || url.startsWith('data:')) {
    return url;
  }
  const backendBase = 'http://139.59.134.181';
  return `${backendBase}${url.startsWith('/') ? '' : '/'}${url}`;
};

interface RoomsProps {
  activeTab?: 'reservations' | 'rooms' | 'categories' | 'amenities' | 'policies';
  setActiveTab?: (tab: 'reservations' | 'rooms' | 'categories' | 'amenities' | 'policies') => void;
}

export const Rooms: React.FC<RoomsProps> = ({
  activeTab: propActiveTab,
  setActiveTab: propSetActiveTab
}) => {
  const { formatPrice, convert, currency } = useCurrency();
  const { user } = useAuth();
  const { addNotification } = useNotification();
  const { amenities: managedAmenities, policies: managedPolicies } = useRoomAssets();
  const {
    categories,
    roomUnits,
    bookings,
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
    isLoading
  } = useAccommodation();

  // Active Tab state
  const [localActiveTab, localSetActiveTab] = useState<'reservations' | 'rooms' | 'categories' | 'amenities' | 'policies'>('reservations');
  const activeTab = propActiveTab || localActiveTab;
  const setActiveTab = propSetActiveTab || localSetActiveTab;

  // Filter States
  const [searchTerm, setSearchTerm] = useState('');
  const [filterCategory, setFilterCategory] = useState<string>('ALL');
  const [filterStatus, setFilterStatus] = useState<string>('ALL');

  // Drawer / Details states
  const [isCategoryDrawerOpen, setIsCategoryDrawerOpen] = useState(false);
  const [isRoomDrawerOpen, setIsRoomDrawerOpen] = useState(false);
  const [isBookingDrawerOpen, setIsBookingDrawerOpen] = useState(false);
  const [isDetailsOpen, setIsDetailsOpen] = useState(false);

  // Selected items for editing
  const [editCategoryItem, setEditCategoryItem] = useState<RoomType | null>(null);
  const [editRoomItem, setEditRoomItem] = useState<RoomUnit | null>(null);
  const [editBookingItem, setEditBookingItem] = useState<BookingRecord | null>(null);
  const [selectedBooking, setSelectedBooking] = useState<BookingRecord | null>(null);

  // Deletion confirms
  const [deleteConfirmType, setDeleteConfirmType] = useState<'category' | 'room' | 'booking' | null>(null);
  const [deleteConfirmId, setDeleteConfirmId] = useState<string | null>(null);

  // Sorting States
  const [sorting, setSorting] = useState<SortingState>([]);
  const [columnVisibility, setColumnVisibility] = useState<VisibilityState>({});

  // Reset all filters
  const resetFilters = () => {
    setSearchTerm('');
    setFilterCategory('ALL');
    setFilterStatus('ALL');
  };

  // Analytics Metrics
  const vacantCount = useMemo(() => roomUnits.filter(r => r.roomStatus === 'Available').length, [roomUnits]);
  const reservedCount = useMemo(() => roomUnits.filter(r => r.roomStatus === 'Reserved').length, [roomUnits]);
  const occupiedCount = useMemo(() => roomUnits.filter(r => r.roomStatus === 'Occupied').length, [roomUnits]);
  const maintenanceCount = useMemo(() => roomUnits.filter(r => r.roomStatus === 'Maintenance').length, [roomUnits]);
  const totalUnits = roomUnits.length;
  const occupancyRate = totalUnits > 0 ? Math.round(((totalUnits - vacantCount) / totalUnits) * 100) : 0;

  // -------------------------------------------------------------
  // Category Form & Upload/Crop State
  // -------------------------------------------------------------
  const [catName, setCatName] = useState('');
  const [catPriceUGX, setCatPriceUGX] = useState<number | string>('');
  const [catPriceUSD, setCatPriceUSD] = useState<number | string>('');
  const [catIncludesVat, setCatIncludesVat] = useState<boolean>(true);
  const [catAdults, setCatAdults] = useState<number | string>('');
  const [catChildren, setCatChildren] = useState<number | string>('');
  const [catAmenities, setCatAmenities] = useState('');
  const [catDescription, setCatDescription] = useState('');
  const [catImage, setCatImage] = useState('');
  const [catSelectedPolicies, setCatSelectedPolicies] = useState<string[]>([]);

  // Category Photos Upload State
  const [catPhotos, setCatPhotos] = useState<string[]>([]);

  // Rate Options / Pricing Options State
  const [catRateOptions, setCatRateOptions] = useState<CategoryRateOption[]>([]);

  const handleCatPriceUGXChange = (valStr: string) => {
    const cleaned = valStr.length > 1 && valStr.startsWith('0') ? valStr.replace(/^0+/, '') : valStr;
    setCatPriceUGX(cleaned);
    const num = Number(cleaned);
    if (cleaned !== '' && !isNaN(num) && num >= 0) {
      const usdVal = Math.round(convert(num, 'UGX', 'USD'));
      setCatPriceUSD(usdVal);
    } else if (cleaned === '') {
      setCatPriceUSD('');
    }
  };

  const handleCatPriceUSDChange = (valStr: string) => {
    const cleaned = valStr.length > 1 && valStr.startsWith('0') ? valStr.replace(/^0+/, '') : valStr;
    setCatPriceUSD(cleaned);
    const num = Number(cleaned);
    if (cleaned !== '' && !isNaN(num) && num >= 0) {
      const ugxVal = Math.round(convert(num, 'USD', 'UGX'));
      setCatPriceUGX(ugxVal);
    } else if (cleaned === '') {
      setCatPriceUGX('');
    }
  };

  const handleRateOptionUGXChange = (id: string, valStr: string) => {
    const cleaned = valStr.length > 1 && valStr.startsWith('0') ? valStr.replace(/^0+/, '') : valStr;
    const num = Number(cleaned);
    const usdVal = (cleaned !== '' && !isNaN(num) && num >= 0) ? Math.round(convert(num, 'UGX', 'USD')) : '';
    updateRateOption(id, { priceUGX: cleaned, priceUSD: usdVal });
  };

  const handleRateOptionUSDChange = (id: string, valStr: string) => {
    const cleaned = valStr.length > 1 && valStr.startsWith('0') ? valStr.replace(/^0+/, '') : valStr;
    const num = Number(cleaned);
    const ugxVal = (cleaned !== '' && !isNaN(num) && num >= 0) ? Math.round(convert(num, 'USD', 'UGX')) : '';
    updateRateOption(id, { priceUGX: ugxVal, priceUSD: cleaned });
  };

  const handleAddPresetRate = (name: string, priceUGXOffset: number, _priceUSDOffset: number, inclusions: string[]) => {
    const baseUGX = Number(catPriceUGX) || 300000;
    const newUGX = Math.max(0, baseUGX + priceUGXOffset);
    const newUSD = Math.round(convert(newUGX, 'UGX', 'USD'));
    const newRate: CategoryRateOption = {
      id: `ro-${Date.now()}-${Math.random().toString(36).substring(2, 5)}`,
      name,
      priceUGX: newUGX,
      priceUSD: newUSD,
      inclusions,
      isActive: true
    };
    setCatRateOptions(prev => [...prev, newRate]);
  };

  const addNewRateOption = () => {
    const baseUGX = Number(catPriceUGX) || 300000;
    const baseUSD = Math.round(convert(baseUGX, 'UGX', 'USD'));
    const newRate: CategoryRateOption = {
      id: `ro-${Date.now()}-${Math.random().toString(36).substring(2, 5)}`,
      name: `Option ${catRateOptions.length + 1}`,
      priceUGX: baseUGX,
      priceUSD: baseUSD,
      isActive: true
    };
    setCatRateOptions(prev => [...prev, newRate]);
  };

  const updateRateOption = (id: string, data: Partial<CategoryRateOption>) => {
    setCatRateOptions(prev => prev.map(r => r.id === id ? { ...r, ...data } : r));
  };

  const removeRateOption = async (id: string) => {
    // 1. Instantly remove from local drawer state for real-time UI response
    setCatRateOptions(prev => prev.filter(r => r.id !== id));

    // 2. If editing an existing category, delete from database in real time
    if (editCategoryItem?.id) {
      try {
        await deleteCategoryRate(editCategoryItem.id, id);
        toast.success("Rate option deleted in real time.");
      } catch (err: any) {
        console.error("Failed to delete rate option:", err);
        toast.error("Failed to delete rate option from database.");
      }
    } else {
      toast.success("Rate option removed.");
    }
  };

  const [isUploadingPhoto, setIsUploadingPhoto] = useState(false);

  const handleFileSelect = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;

    setIsUploadingPhoto(true);
    try {
      const form = new FormData();
      form.append('file', file);
      const res = await api.post('/accommodation/categories/upload', form, {
        headers: { 'Content-Type': 'multipart/form-data' }
      });
      const uploadedUrl = res.data.photo_url;

      setCatPhotos(prev => [...prev, uploadedUrl]);
      // Default primary catImage if it is empty or default
      setCatImage(prev => {
        if (!prev || prev.includes('unsplash.com/photo-1618773928121-c32242e63f39')) {
          return uploadedUrl;
        }
        return prev;
      });
    } catch (err) {
      console.error("Upload failed", err);
      alert("Image upload failed. Please try again.");
    } finally {
      setIsUploadingPhoto(false);
    }
    e.target.value = ''; // allow reselecting same file
  };

  const openAddCategory = () => {
    setEditCategoryItem(null);
    setCatName('');
    setCatPriceUGX('');
    setCatPriceUSD('');
    setCatAdults('');
    setCatChildren('');
    setCatAmenities('');
    setCatDescription('');
    setCatImage('');
    setCatPhotos([]);
    setCatSelectedPolicies([]);
    setCatRateOptions([]);
    setIsCategoryDrawerOpen(true);
  };

  const openEditCategory = (item: RoomType) => {
    const vatIncl = (item as any).is_vat_inclusive ?? true;
    setEditCategoryItem(item);
    setCatName(item.name);
    const basePrice = vatIncl ? Math.round(item.priceUGX / 1.18) : item.priceUGX;
    setCatPriceUGX(basePrice);
    setCatPriceUSD(item.priceUSD);
    setCatIncludesVat(vatIncl);

    // Parse existing capacity string
    const capStr = (item.capacity || "").toLowerCase();
    let adults = 2;
    let children = 1;
    const adultMatch = capStr.match(/(\d+)\s*adult/);
    if (adultMatch) {
      adults = parseInt(adultMatch[1]);
    } else if (capStr.includes("adult")) {
      adults = 1;
    }
    const childMatch = capStr.match(/(\d+)\s*child/);
    if (childMatch) {
      children = parseInt(childMatch[1]);
    } else if (capStr.includes("child")) {
      children = 1;
    } else if (capStr.includes("no child")) {
      children = 0;
    }
    setCatAdults(adults);
    setCatChildren(children);

    setCatAmenities(item.amenities.join(', '));
    setCatDescription(item.description);
    setCatImage(item.image);
    setCatPhotos(item.photos || []);
    setCatSelectedPolicies((item.selectedPolicyIds || []).map(id => String(id)));

    if ((item as any).rateOptions && Array.isArray((item as any).rateOptions) && (item as any).rateOptions.length > 0) {
      setCatRateOptions((item as any).rateOptions);
    } else {
      setCatRateOptions([
        {
          id: 'ro-1',
          name: 'Room Only (Standard Rate)',
          priceUGX: item.priceUGX,
          priceUSD: item.priceUSD,
          description: 'Standard room rate.',
          inclusions: ['Free Wi-Fi', 'Free Cancellation'],
          isActive: true
        },
        {
          id: 'ro-2',
          name: 'Bed & Breakfast (BB)',
          priceUGX: item.priceUGX + 50000,
          priceUSD: item.priceUSD + 15,
          description: 'Includes full daily breakfast buffet.',
          inclusions: ['Breakfast Included', 'Free Wi-Fi'],
          isActive: true
        }
      ]);
    }

    setIsCategoryDrawerOpen(true);
  };

  const handleCategorySubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!catName.trim()) return;

    const adultsText = catAdults === 1 ? "1 Adult" : `${catAdults} Adults`;
    const childrenText = catChildren === 0
      ? ""
      : (catChildren === 1 ? "1 Child" : `${catChildren} Children`);
    const capacityString = childrenText ? `${adultsText}, ${childrenText}` : adultsText;

    // Map amenity IDs from managedAmenities
    const selectedAmenityList = catAmenities.split(',').map(s => s.trim().toLowerCase()).filter(Boolean);
    const amenityIds = managedAmenities
      .filter(am => selectedAmenityList.some(s => s === am.name.toLowerCase()))
      .map(am => am.id);

    const finalCatPriceUGX = catIncludesVat ? Math.round(Number(catPriceUGX) * 1.18) : Number(catPriceUGX);

    const data = {
      name: catName.trim(),
      priceUGX: finalCatPriceUGX,
      priceUSD: Number(catPriceUSD),
      is_vat_inclusive: catIncludesVat,
      capacity: capacityString,
      amenities: catAmenities.split(',').map(s => s.trim()).filter(Boolean),
      description: catDescription.trim(),
      image: catImage.trim() || (catPhotos.length > 0 ? catPhotos[0] : 'https://images.unsplash.com/photo-1618773928121-c32242e63f39?w=300'),
      photos: catPhotos,
      rateOptions: catRateOptions,
      selectedAmenityIds: amenityIds,
      selectedPolicyIds: catSelectedPolicies
    };

    if (editCategoryItem) {
      updateCategory({ ...data, id: editCategoryItem.id });
    } else {
      addCategory(data);
    }
    setIsCategoryDrawerOpen(false);
  };

  // -------------------------------------------------------------
  // Room Form State
  // -------------------------------------------------------------
  const [roomNumber, setRoomNumber] = useState('');
  const [roomCatId, setRoomCatId] = useState('');
  const [roomFloor, setRoomFloor] = useState('1st Floor');
  const [roomMaxOcc, setRoomMaxOcc] = useState<number>(2);
  const [roomDesc, setRoomDesc] = useState('');
  const [roomAmens, setRoomAmens] = useState('');
  const [roomUnitStatus, setRoomUnitStatus] = useState<RoomUnit['roomStatus']>('Available');

  const openAddRoom = () => {
    setEditRoomItem(null);
    setRoomNumber('');
    setRoomCatId(categories[0]?.id || '');
    setRoomFloor('1st Floor');
    setRoomMaxOcc(2);
    setRoomDesc('');
    setRoomAmens('AC, King Bed');
    setRoomUnitStatus('Available');
    setIsRoomDrawerOpen(true);
  };

  const openEditRoom = (item: RoomUnit) => {
    setEditRoomItem(item);
    setRoomNumber(item.roomNumber);
    setRoomCatId(item.roomCategoryId);
    setRoomFloor(item.floor);
    setRoomMaxOcc(item.maxOccupancy);
    setRoomDesc(item.description || '');
    setRoomAmens(item.amenities ? item.amenities.join(', ') : '');
    setRoomUnitStatus(item.roomStatus);
    setIsRoomDrawerOpen(true);
  };

  const handleRoomSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!roomNumber.trim() || !roomCatId) return;

    const data = {
      roomNumber: roomNumber.trim(),
      roomCategoryId: roomCatId,
      floor: roomFloor,
      maxOccupancy: Number(roomMaxOcc),
      roomStatus: roomUnitStatus,
      description: roomDesc.trim(),
      amenities: roomAmens.split(',').map(s => s.trim()).filter(Boolean)
    };

    if (editRoomItem) {
      updateRoomUnit({ ...data, id: editRoomItem.id });
    } else {
      addRoomUnit(data);
    }
    setIsRoomDrawerOpen(false);
  };

  // -------------------------------------------------------------
  // Booking Form State
  // -------------------------------------------------------------
  const [bookGuestName, setBookGuestName] = useState('');
  const [bookGuestEmail, setBookGuestEmail] = useState('');
  const [bookCatId, setBookCatId] = useState('');
  const [bookRoomUnitId, setBookRoomUnitId] = useState('');
  const [bookCheckIn, setBookCheckIn] = useState('');
  const [bookCheckOut, setBookCheckOut] = useState('');
  const [defaultCheckInTime, setDefaultCheckInTime] = useState('14:00');
  const [defaultCheckOutTime, setDefaultCheckOutTime] = useState('10:00');
  const [bookCheckInTime, setBookCheckInTime] = useState('14:00');
  const [bookCheckOutTime, setBookCheckOutTime] = useState('10:00');
  const [bookTotalPaid, setBookTotalPaid] = useState<number>(0);
  const [bookGrossTotal, setBookGrossTotal] = useState<number>(0);
  const [bookDiscountAmount, setBookDiscountAmount] = useState<number>(0);
  const [bookDiscountedBy, setBookDiscountedBy] = useState<string>('');
  const [bookDiscountReason, setBookDiscountReason] = useState<string>('');
  const [bookAuthorizerId, setBookAuthorizerId] = useState<string>('');
  const [bookAuthorizerName, setBookAuthorizerName] = useState<string>('');
  const [authorizersList, setAuthorizersList] = useState<
    Array<{ user_id: number; full_name: string; email?: string; roles?: string[] }>
  >([]);
  const [promptVerifyBooking, setPromptVerifyBooking] = useState<BookingRecord | null>(null);
  const [verificationNote, setVerificationNote] = useState<string>('');
  const [isVerifyingDiscount, setIsVerifyingDiscount] = useState(false);
  const [bookStatus, setBookStatus] = useState<BookingRecord['status']>('Reserved');
  const [bookSelectedRateId, setBookSelectedRateId] = useState<string>('');

  const [allClients, setAllClients] = useState<any[]>([]);
  const [selectedGuests, setSelectedGuests] = useState<{ id: number; name: string; isChild: boolean }[]>([]);
  const [guestSearchTerm, setGuestSearchTerm] = useState('');
  const [isDropdownOpen, setIsDropdownOpen] = useState(false);
  const [isRegisterGuestModalOpen, setIsRegisterGuestModalOpen] = useState(false);

  const fetchClients = useCallback(async () => {
    try {
      const res = await api.get('/crm/customers?limit=500');
      const data = res.data || [];
      const sorted = [...data].sort((a, b) => (b.customer_id || 0) - (a.customer_id || 0));
      setAllClients(sorted);
      return sorted;
    } catch (err) {
      console.error('Failed to fetch clients for reservation dropdown:', err);
      return [];
    }
  }, []);

  useEffect(() => {
    if (isBookingDrawerOpen || isDetailsOpen) {
      fetchClients();
    }
  }, [isBookingDrawerOpen, isDetailsOpen, fetchClients]);

  useEffect(() => {
    let mounted = true;
    const loadAuthorizers = async () => {
      try {
        const res = await api.get('/accommodation/authorizers');
        if (mounted && Array.isArray(res.data) && res.data.length > 0) {
          setAuthorizersList(res.data);
          return;
        }
      } catch {
        // Fallback to /auth/users
      }
      try {
        const res = await api.get('/auth/users');
        if (mounted && Array.isArray(res.data) && res.data.length > 0) {
          setAuthorizersList(res.data.filter((u: any) => u.is_active !== false));
          return;
        }
      } catch {
        // Fallback to current user
      }
      if (mounted && user) {
        setAuthorizersList([
          {
            user_id: Number(user.id) || 1,
            full_name: user.name,
            email: user.email,
            roles: user.roles || [user.role],
          },
        ]);
      }
    };
    loadAuthorizers();
    return () => {
      mounted = false;
    };
  }, [user]);

  useEffect(() => {
    const normalizeTimeInput = (raw: string | undefined | null, fallback: string): string => {
      if (!raw || typeof raw !== 'string') return fallback;
      const trimmed = raw.trim();
      const match24 = trimmed.match(/^(\d{1,2}):(\d{2})/);
      if (match24) {
        let hrs = parseInt(match24[1], 10);
        const mins = match24[2];
        const lower = trimmed.toLowerCase();
        if (lower.includes('pm') && hrs < 12) hrs += 12;
        if (lower.includes('am') && hrs === 12) hrs = 0;
        return `${String(hrs).padStart(2, '0')}:${mins}`;
      }
      return fallback;
    };

    api.get('/hotel-details')
      .then((res) => {
        const d = res.data?.data || res.data;
        if (!d) return;
        if (d.check_in_time) setDefaultCheckInTime(normalizeTimeInput(d.check_in_time, '14:00'));
        if (d.check_out_time) setDefaultCheckOutTime(normalizeTimeInput(d.check_out_time, '10:00'));
      })
      .catch(() => {});
  }, []);

  const handleGuestCreated = async (newGuest: any) => {
    // 1. Immediately close the register new guest modal
    setIsRegisterGuestModalOpen(false);

    // 2. Clear search term & close dropdown so the drawer is clean and ready
    setGuestSearchTerm('');
    setIsDropdownOpen(false);

    // 3. Immediately update allClients locally with the new guest at the top
    setAllClients(prev => {
      const filtered = prev.filter(c => String(c.customer_id) !== String(newGuest.customer_id));
      return [newGuest, ...filtered];
    });

    // 4. Auto-attach the newly registered guest to the reservation
    const isChild = !!newGuest.is_child;
    setSelectedGuests(prev => {
      const exists = prev.some(
        sg => String(sg.id) === String(newGuest.customer_id) ||
              sg.name.toLowerCase() === (newGuest.full_name || '').toLowerCase()
      );
      if (exists) return prev;
      return [...prev, { id: newGuest.customer_id, name: newGuest.full_name, isChild }];
    });

    setBookGuestName(newGuest.full_name);
    setBookGuestEmail(newGuest.email || '');

    toast.success(`Guest "${newGuest.full_name}" registered & attached to reservation.`);

    // 5. In background, refresh clients list from database and ensure new guest stays at top
    try {
      const updatedClients = await fetchClients();
      const guestRecord = updatedClients.find((c: any) => String(c.customer_id) === String(newGuest.customer_id)) || newGuest;
      setAllClients(prev => {
        const filtered = prev.filter(c => String(c.customer_id) !== String(guestRecord.customer_id));
        return [guestRecord, ...filtered];
      });
    } catch (err) {
      console.error('Error refreshing clients in background:', err);
    }
  };

  const activeBookCat = useMemo(() => {
    return categories.find(c => c.id === bookCatId);
  }, [categories, bookCatId]);

  const activeCatRateOptions = useMemo<CategoryRateOption[]>(() => {
    if (!activeBookCat) return [];
    if (activeBookCat.rateOptions && Array.isArray(activeBookCat.rateOptions) && activeBookCat.rateOptions.length > 0) {
      return activeBookCat.rateOptions;
    }
    return [
      {
        id: 'ro-standard',
        name: 'Standard Room Rate (Room Only)',
        priceUGX: activeBookCat.priceUGX,
        priceUSD: activeBookCat.priceUSD,
        description: 'Standard room rate.',
        inclusions: ['Free Wi-Fi', 'Room Only'],
        isActive: true
      },
      {
        id: 'ro-bb',
        name: 'Bed & Breakfast (BB)',
        priceUGX: activeBookCat.priceUGX + 50000,
        priceUSD: activeBookCat.priceUSD + 15,
        description: 'Includes full daily breakfast for occupants.',
        inclusions: ['Breakfast Included', 'Free Wi-Fi', 'Free Cancellation'],
        isActive: true
      },
      {
        id: 'ro-fb',
        name: 'Full Board (FB)',
        priceUGX: activeBookCat.priceUGX + 150000,
        priceUSD: activeBookCat.priceUSD + 40,
        description: 'Includes breakfast, lunch, and dinner.',
        inclusions: ['Breakfast Included', 'Lunch Included', 'Dinner Included', 'Free Wi-Fi'],
        isActive: true
      }
    ];
  }, [activeBookCat]);

  const categoryAmenitiesList = useMemo(() => {
    if (!activeBookCat) return [];
    const names = activeBookCat.amenities || [];
    const mappedFromIds = (activeBookCat.selectedAmenityIds || [])
      .map(id => managedAmenities.find(ma => String(ma.id) === String(id))?.name)
      .filter(Boolean) as string[];

    const combined = Array.from(new Set([...names, ...mappedFromIds]));
    if (combined.length > 0) return combined;
    return ['Free High-Speed Wi-Fi', 'Air Conditioning', 'En-suite Bathroom', 'Nile View'];
  }, [activeBookCat, managedAmenities]);

  const categoryPoliciesList = useMemo(() => {
    if (!activeBookCat) return [];
    const selectedIds = (activeBookCat.selectedPolicyIds || []).map(id => String(id));
    const matchedManaged = managedPolicies.filter(p => selectedIds.includes(String(p.id)));
    if (matchedManaged.length > 0) return matchedManaged;
    return [
      { id: 'pol-1', title: 'Check-in: 2:00 PM | Check-out: 10:00 AM', description: 'Standard check-in and check-out times.', iconName: 'clock', category: 'Check-in/out' },
      { id: 'pol-2', title: 'Non-Smoking Cottage', description: 'Smoking is strictly prohibited inside the rooms.', iconName: 'cigarette-off', category: 'Smoking' },
      { id: 'pol-3', title: 'Free Cancellation up to 24h before', description: 'Cancel without penalty 24 hours prior to check-in.', iconName: 'check-circle-2', category: 'Cancellation' }
    ];
  }, [activeBookCat, managedPolicies]);

  const getCategoryCapacity = (catId: string) => {
    const cat = categories.find(c => c.id === catId);
    if (!cat) return { maxAdults: 2, maxChildren: 1 };

    let maxAdults = cat.maxOccupancy && cat.maxOccupancy > 0 ? cat.maxOccupancy : 2;
    let maxChildren = 1;

    const capStr = (cat.capacity || "").toLowerCase();
    const adultMatch = capStr.match(/(\d+)\s*adult/);
    if (adultMatch && !cat.maxOccupancy) {
      maxAdults = parseInt(adultMatch[1]);
    }

    const childMatch = capStr.match(/(\d+)\s*child/);
    if (childMatch) {
      maxChildren = parseInt(childMatch[1]);
    } else if (capStr.includes("no child")) {
      maxChildren = 0;
    }

    return { maxAdults, maxChildren };
  };

  const sortedAuthorizers = useMemo(() => {
    const score = (roles?: string[]) => {
      const joined = (roles || []).join(' ').toLowerCase();
      if (joined.includes('super admin') || joined.includes('admin')) return 0;
      if (joined.includes('manager')) return 1;
      return 2;
    };
    return [...authorizersList].sort((a, b) => score(a.roles) - score(b.roles));
  }, [authorizersList]);

  const calculateBookingPrice = (
    catId: string,
    rateId: string,
    checkInVal: string,
    checkOutVal: string,
    discountOverride?: number
  ) => {
    const cat = categories.find(c => c.id === catId);
    if (!cat) return;
    const start = new Date(checkInVal);
    const end = new Date(checkOutVal);
    if (isNaN(start.getTime()) || isNaN(end.getTime())) return;
    const diff = end.getTime() - start.getTime();
    if (diff <= 0) return;
    const nights = Math.ceil(diff / (1000 * 60 * 60 * 24));

    const rates = (cat.rateOptions && cat.rateOptions.length > 0) ? cat.rateOptions : [
      { id: 'ro-standard', priceUGX: cat.priceUGX },
      { id: 'ro-bb', priceUGX: cat.priceUGX + 50000 },
      { id: 'ro-fb', priceUGX: cat.priceUGX + 150000 }
    ];
    const selectedRate = rates.find((r: any) => String(r.id) === String(rateId)) || rates[0];
    const unitPrice = Number(selectedRate?.priceUGX || cat.priceUGX);
    const grossTotal = unitPrice * nights;
    const activeDiscount = discountOverride !== undefined ? discountOverride : bookDiscountAmount;
    setBookGrossTotal(grossTotal);
    setBookTotalPaid(Math.max(0, grossTotal - Math.max(0, Number(activeDiscount) || 0)));
  };

  const handleBookingDateOrCatChange = (catId: string, checkInVal: string, checkOutVal: string, rateId?: string) => {
    const activeRate = rateId || bookSelectedRateId;
    calculateBookingPrice(catId, activeRate, checkInVal, checkOutVal);
  };

  const openAddBooking = () => {
    setEditBookingItem(null);
    setBookGuestName('');
    setBookGuestEmail('');
    setSelectedGuests([]);
    setGuestSearchTerm('');
    const defaultCat = categories[0]?.id || '';
    setBookCatId(defaultCat);
    setBookRoomUnitId('');
    
    const checkInDate = new Date().toISOString().split('T')[0];
    setBookCheckIn(checkInDate);

    const nextThreeDays = new Date();
    nextThreeDays.setDate(nextThreeDays.getDate() + 3);
    const checkOutDate = nextThreeDays.toISOString().split('T')[0];
    setBookCheckOut(checkOutDate);
    setBookCheckInTime(defaultCheckInTime);
    setBookCheckOutTime(defaultCheckOutTime);

    const catObj = categories.find(c => c.id === defaultCat);
    const rates = (catObj?.rateOptions && catObj.rateOptions.length > 0) ? catObj.rateOptions : [{ id: 'ro-standard', priceUGX: catObj?.priceUGX || 300000 }];
    const defaultRateId = rates[0]?.id || 'ro-standard';
    setBookSelectedRateId(defaultRateId);

    const unitPrice = Number(rates[0]?.priceUGX || catObj?.priceUGX || 300000);
    const initialGross = unitPrice * 3;
    setBookGrossTotal(initialGross);
    setBookTotalPaid(initialGross);
    setBookDiscountAmount(0);
    setBookDiscountedBy(user?.name || '');
    setBookDiscountReason('');
    const defaultAuth = sortedAuthorizers[0];
    setBookAuthorizerId(defaultAuth ? String(defaultAuth.user_id) : 'custom');
    setBookAuthorizerName(defaultAuth ? defaultAuth.full_name : '');
    setBookStatus('Pending');
    setBookRoomUnitId('');
    setIsBookingDrawerOpen(true);
  };

  const openEditBooking = (item: BookingRecord) => {
    setEditBookingItem(item);
    setBookGuestName(item.guestName);
    setBookGuestEmail(item.email);
    setBookCatId(item.roomId);
    setBookRoomUnitId(item.roomUnitId || '');
    setBookCheckIn(item.checkIn);
    setBookCheckOut(item.checkOut);
    setBookCheckInTime(item.checkInTime || defaultCheckInTime);
    setBookCheckOutTime(item.checkOutTime || defaultCheckOutTime);
    const existingDiscount = Number(item.discountAmount || 0);
    setBookDiscountAmount(existingDiscount);
    setBookGrossTotal(Number(item.totalPaid || 0) + existingDiscount);
    setBookTotalPaid(item.totalPaid);
    setBookDiscountedBy(item.discountedBy || user?.name || '');
    setBookDiscountReason(item.discountReason || '');
    if (item.discountAuthorizerId) {
      setBookAuthorizerId(String(item.discountAuthorizerId));
      setBookAuthorizerName(item.discountAuthorizerName || '');
    } else if (item.discountAuthorizerName) {
      setBookAuthorizerId('custom');
      setBookAuthorizerName(item.discountAuthorizerName);
    } else {
      const defaultAuth = sortedAuthorizers[0];
      setBookAuthorizerId(defaultAuth ? String(defaultAuth.user_id) : 'custom');
      setBookAuthorizerName(defaultAuth ? defaultAuth.full_name : '');
    }
    setBookStatus(item.status);
    setBookSelectedRateId(item.ratePlanId || 'ro-standard');

    const primaryClient = allClients.find(c => c.full_name.toLowerCase() === item.guestName.toLowerCase());
    const primaryId = primaryClient ? primaryClient.customer_id : (item.customerId || 1);

    if (item.guests && item.guests.length > 0) {
      const parsedGuests = item.guests.map((g: any) => ({
        id: g.customer_id,
        name: g.name || `Guest #${g.customer_id}`,
        isChild: g.is_child
      }));
      const primaryIdx = parsedGuests.findIndex(g => String(g.id) === String(primaryId));
      if (primaryIdx > 0) {
        const [primary] = parsedGuests.splice(primaryIdx, 1);
        parsedGuests.unshift(primary);
      } else if (primaryIdx === -1) {
        parsedGuests.unshift({
          id: primaryId,
          name: item.guestName,
          isChild: false
        });
      }
      setSelectedGuests(parsedGuests);
    } else {
      setSelectedGuests([{
        id: primaryId,
        name: item.guestName,
        isChild: false
      }]);
    }
    setGuestSearchTerm('');
    setIsBookingDrawerOpen(true);
  };

  const handleBookingSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!bookCatId) return;

    if (!bookCheckIn || !bookCheckOut) {
      toast.error("Please select both Check-In and Check-Out dates.");
      return;
    }

    if (bookCheckOut <= bookCheckIn) {
      toast.error("Check-Out date must be after Check-In date.");
      return;
    }

    if (selectedGuests.length === 0) {
      alert("Please select at least one guest for the reservation.");
      return;
    }

    const discountAmt = Math.max(0, Number(bookDiscountAmount) || 0);
    let resolvedAuthorizerId: number | undefined;
    let resolvedAuthorizerName: string | undefined;

    if (discountAmt > 0) {
      if (!bookDiscountedBy.trim()) {
        toast.error("Please enter who applied the discount (Discounted By).");
        return;
      }
      if (bookAuthorizerId && bookAuthorizerId !== 'custom') {
        const authObj = sortedAuthorizers.find(a => String(a.user_id) === bookAuthorizerId);
        resolvedAuthorizerId = authObj?.user_id;
        resolvedAuthorizerName = authObj?.full_name || bookAuthorizerName.trim();
      } else {
        resolvedAuthorizerName = bookAuthorizerName.trim();
      }
      if (!resolvedAuthorizerName) {
        toast.error("Please select or enter an Authorizer to verify the discount.");
        return;
      }
    }

    const catObj = categories.find(c => c.id === bookCatId);
    const roomUnitObj = roomUnits.find(ru => ru.id === bookRoomUnitId);

    const { maxAdults, maxChildren } = getCategoryCapacity(bookCatId);
    const maxOccupancy = roomUnitObj?.maxOccupancy || maxAdults;

    const adultsCount = selectedGuests.filter(g => !g.isChild).length;
    const childrenCount = selectedGuests.filter(g => g.isChild).length;

    if (adultsCount > maxOccupancy) {
      alert(`The selected room unit has a maximum capacity of ${maxOccupancy} adults. You have selected ${adultsCount} adults. Please remove some adults or mark them as children.`);
      return;
    }

    if (adultsCount > maxAdults) {
      alert(`This category has a maximum capacity of ${maxAdults} adults. You have selected ${adultsCount} adults.`);
      return;
    }

    if (childrenCount > maxChildren) {
      alert(`This category has a maximum capacity of ${maxChildren} children. You have selected ${childrenCount} children.`);
      return;
    }

    const primaryGuest = selectedGuests[0];
    const primaryClient = allClients.find(c => c.customer_id === primaryGuest.id);
    const guestEmail = primaryClient?.email || 'guest@seyeyalodge.com';

    const selectedRatePlan = activeCatRateOptions.find(r => String(r.id) === String(bookSelectedRateId)) || activeCatRateOptions[0];

    const data = {
      roomId: bookCatId,
      roomName: catObj ? catObj.name : 'Unknown Category',
      guestName: primaryGuest.name,
      email: guestEmail,
      checkIn: bookCheckIn,
      checkOut: bookCheckOut,
      checkInTime: bookCheckInTime,
      checkOutTime: bookCheckOutTime,
      discountAmount: discountAmt > 0 ? discountAmt : undefined,
      discountedBy: discountAmt > 0 ? bookDiscountedBy.trim() : undefined,
      discountReason: discountAmt > 0 && bookDiscountReason.trim() ? bookDiscountReason.trim() : undefined,
      discountAuthorizerId: discountAmt > 0 ? resolvedAuthorizerId : undefined,
      discountAuthorizerName: discountAmt > 0 ? resolvedAuthorizerName : undefined,
      status: bookStatus,
      totalPaid: Number(bookTotalPaid),
      roomUnitId: bookRoomUnitId || undefined,
      roomUnitNumber: roomUnitObj ? roomUnitObj.roomNumber : undefined,
      customerId: primaryGuest.id,
      guests: selectedGuests.map(g => ({ customer_id: g.id, is_child: g.isChild })),
      ratePlanId: selectedRatePlan?.id,
      ratePlanName: selectedRatePlan?.name,
      rateInclusions: selectedRatePlan?.inclusions || []
    };

    const savedBooking = editBookingItem
      ? await updateBooking({ ...data, id: editBookingItem.id } as any)
      : await addBooking(data as any);

    setIsBookingDrawerOpen(false);

    if (discountAmt > 0 && savedBooking) {
      toast.info(
        `Verification prompt sent to ${resolvedAuthorizerName} for the UGX ${discountAmt.toLocaleString()} discount.`
      );
      addNotification(
        'Discount Verification Prompt',
        `${bookDiscountedBy.trim()} requested ${resolvedAuthorizerName} to verify a discount of UGX ${discountAmt.toLocaleString()} for ${primaryGuest.name}.`,
        'booking'
      );
      setVerificationNote('');
      setPromptVerifyBooking(savedBooking);
    }
  };

  // Available room units filterable by category and date availability for assignment in drawer
  const availableRoomUnitsForCategory = useMemo(() => {
    const activeCatId = bookCatId;
    if (!activeCatId) return [];

    return roomUnits.filter(ru => {
      // Allow assigning to the currently assigned unit if editing
      if (editBookingItem && editBookingItem.roomUnitId === ru.id) return true;

      // Must belong to active category and have roomStatus Available
      if (ru.roomCategoryId !== activeCatId || ru.roomStatus !== 'Available') return false;

      // Date collision check
      if (bookCheckIn && bookCheckOut) {
        const hasCollision = bookings.some(b => {
          if (editBookingItem && b.id === editBookingItem.id) return false;
          if (b.roomUnitId !== ru.id) return false;
          if (b.status === 'Cancelled' || b.status === 'Checked Out') return false;

          // Check overlap: b.checkIn < bookCheckOut && b.checkOut > bookCheckIn
          return b.checkIn < bookCheckOut && b.checkOut > bookCheckIn;
        });

        if (hasCollision) return false;
      }

      return true;
    });
  }, [roomUnits, bookCatId, bookCheckIn, bookCheckOut, bookings, editBookingItem]);

  // -------------------------------------------------------------
  // Data Filtering
  // -------------------------------------------------------------
  const filteredBookings = useMemo(() => {
    return bookings.filter(b => {
      const matchSearch = b.guestName.toLowerCase().includes(searchTerm.toLowerCase()) ||
        b.email.toLowerCase().includes(searchTerm.toLowerCase()) ||
        b.id.toLowerCase().includes(searchTerm.toLowerCase());
      const matchCategory = filterCategory === 'ALL' || b.roomId === filterCategory;
      const matchStatus = filterStatus === 'ALL' || b.status === filterStatus;
      return matchSearch && matchCategory && matchStatus;
    });
  }, [bookings, searchTerm, filterCategory, filterStatus]);

  const filteredRoomUnits = useMemo(() => {
    return roomUnits.filter(ru => {
      const matchSearch = ru.roomNumber.includes(searchTerm) ||
        (ru.floor && ru.floor.toLowerCase().includes(searchTerm.toLowerCase())) ||
        (ru.description && ru.description.toLowerCase().includes(searchTerm.toLowerCase()));
      const matchCategory = filterCategory === 'ALL' || ru.roomCategoryId === filterCategory;
      const matchStatus = filterStatus === 'ALL' || ru.roomStatus === filterStatus;
      return matchSearch && matchCategory && matchStatus;
    });
  }, [roomUnits, searchTerm, filterCategory, filterStatus]);

  const filteredCategories = useMemo(() => {
    return categories.filter(c => {
      const matchSearch = c.name.toLowerCase().includes(searchTerm.toLowerCase()) ||
        c.description.toLowerCase().includes(searchTerm.toLowerCase());
      return matchSearch;
    });
  }, [categories, searchTerm]);

  // -------------------------------------------------------------
  // Table Columns Definitions
  // -------------------------------------------------------------

  // 1. Reservations Table Columns
  const bookingColumns = useMemo<ColumnDef<BookingRecord>[]>(() => [
    {
      accessorKey: 'id',
      header: 'Code',
      cell: ({ row }) => (
        <span className="font-mono text-[10px] text-zinc-500 dark:text-zinc-400 font-bold uppercase">
          {row.original.id.substring(0, 12)}
        </span>
      )
    },
    {
      accessorKey: 'guestName',
      header: 'Guest Details',
      cell: ({ row }) => (
        <div>
          <div className="font-semibold text-zinc-900 dark:text-zinc-100 leading-tight">{row.original.guestName}</div>
          <div className="text-[10px] text-zinc-500 dark:text-zinc-450 mt-0.5">{row.original.email}</div>
        </div>
      )
    },
    {
      accessorKey: 'roomName',
      header: 'Cottage / Category',
      cell: ({ row }) => (
        <Badge variant="outline" className="text-[10px] font-bold uppercase py-0.5 px-2 bg-zinc-50 dark:bg-zinc-800 border-zinc-200 dark:border-zinc-700 text-zinc-650 dark:text-zinc-300">
          {row.original.roomName.replace('Seyeya ', '')}
        </Badge>
      )
    },
    {
      accessorKey: 'roomUnitNumber',
      header: 'Assigned Unit',
      cell: ({ row }) => (
        row.original.roomUnitNumber && row.original.roomUnitNumber !== 'Unassigned' ? (
          <span className="font-bold text-zinc-700 dark:text-zinc-300 bg-zinc-100 dark:bg-zinc-800 border border-zinc-200 dark:border-zinc-700 px-2 py-0.5 rounded-md text-[10px]">
            Room {row.original.roomUnitNumber}
          </span>
        ) : (
          <Badge className="bg-amber-500/10 text-amber-600 dark:text-amber-400 border border-amber-500/20 text-[10px] font-bold px-2 py-0.5 rounded-md">
            Unassigned
          </Badge>
        )
      )
    },
    {
      accessorKey: 'checkIn',
      header: 'Stay Dates',
      cell: ({ row }) => (
        <div className="text-zinc-655 dark:text-zinc-300 text-[11px] font-medium leading-tight">
          <div>
            {row.original.checkIn}
            {row.original.checkInTime ? <span className="text-zinc-400 ml-1">({row.original.checkInTime})</span> : null}
          </div>
          <div className="text-[10px] text-zinc-450 dark:text-zinc-400">
            to {row.original.checkOut}
            {row.original.checkOutTime ? <span className="ml-1">({row.original.checkOutTime})</span> : null}
          </div>
        </div>
      )
    },
    {
      accessorKey: 'totalPaid',
      header: 'Paid Value',
      cell: ({ row }) => {
        const b = row.original;
        return (
          <div className="space-y-0.5">
            <span className="font-bold text-zinc-900 dark:text-zinc-100 text-xs block">
              {Number(b.totalPaid || 0).toLocaleString()}
            </span>
            {b.discountAmount && b.discountAmount > 0 ? (
              <div className="flex flex-wrap items-center gap-1">
                <span className="text-[10px] font-semibold text-amber-600 dark:text-amber-400">
                  -UGX {Number(b.discountAmount).toLocaleString()}
                </span>
                <span
                  className={`text-[9px] font-bold px-1.5 py-0.2 rounded-md border ${
                    b.discountVerificationStatus === 'Verified'
                      ? 'bg-emerald-50 dark:bg-emerald-950/30 text-emerald-700 dark:text-emerald-300 border-emerald-200 dark:border-emerald-800'
                      : b.discountVerificationStatus === 'Rejected'
                        ? 'bg-red-50 dark:bg-red-950/30 text-red-700 dark:text-red-300 border-red-200 dark:border-red-800'
                        : 'bg-amber-50 dark:bg-amber-950/30 text-amber-700 dark:text-amber-300 border-amber-200 dark:border-amber-800'
                  }`}
                >
                  {b.discountVerificationStatus || 'Pending'}
                </span>
              </div>
            ) : null}
          </div>
        );
      }
    },
    {
      accessorKey: 'status',
      header: 'Status',
      cell: ({ row }) => {
        const s = row.original.status;
        const colorClass = s === 'Checked In'
          ? 'bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border-emerald-500/30'
          : s === 'Confirmed'
            ? 'bg-blue-500/10 text-blue-600 dark:text-blue-400 border-blue-500/30'
            : s === 'Pending'
              ? 'bg-amber-500/10 text-amber-600 dark:text-amber-400 border-amber-500/30'
              : s === 'Reserved'
                ? 'bg-violet-500/10 text-violet-600 dark:text-violet-400 border-violet-500/30'
                : s === 'Checked Out'
                  ? 'bg-zinc-100 dark:bg-zinc-800/40 text-zinc-650 dark:text-zinc-350 border-zinc-200 dark:border-zinc-700'
                  : 'bg-red-50 dark:bg-red-955/20 text-red-700 dark:text-red-350 border-red-200 dark:border-red-900/50';
        return (
          <Badge className={`text-[10px] font-bold px-2 py-0.5 rounded-full border ${colorClass}`}>
            {s}
          </Badge>
        );
      }
    },
    {
      id: 'actions',
      header: 'Actions',
      cell: ({ row }) => (
        <div className="flex items-center gap-1" onClick={(e) => e.stopPropagation()}>
          <ShadcnButton
            variant="ghost"
            size="icon"
            onClick={() => openEditBooking(row.original)}
            className="h-7 w-7 text-zinc-550 dark:text-zinc-400 hover:text-zinc-900 dark:hover:text-zinc-100 hover:bg-zinc-100 dark:hover:bg-zinc-800 rounded-lg cursor-pointer"
          >
            <Edit2 className="h-3.5 w-3.5" />
          </ShadcnButton>
          <ShadcnButton
            variant="ghost"
            size="icon"
            onClick={() => {
              setDeleteConfirmType('booking');
              setDeleteConfirmId(row.original.id);
            }}
            className="h-7 w-7 text-red-500 hover:text-red-700 hover:bg-red-50 dark:hover:bg-red-955/30 rounded-lg cursor-pointer"
          >
            <Trash2 className="h-3.5 w-3.5" />
          </ShadcnButton>
        </div>
      )
    }
  ], [categories]);

  // 2. Rooms Table Columns
  const roomColumns = useMemo<ColumnDef<RoomUnit>[]>(() => [
    {
      accessorKey: 'roomNumber',
      header: 'Room Number',
      cell: ({ row }) => (
        <div className="font-semibold text-zinc-900 dark:text-zinc-100 text-xs leading-none">
          Room {row.original.roomNumber}
        </div>
      )
    },
    {
      accessorKey: 'roomCategoryId',
      header: 'Category',
      cell: ({ row }) => {
        const cat = categories.find(c => c.id === row.original.roomCategoryId);
        return (
          <Badge variant="outline" className="text-[10px] font-bold uppercase py-0.5 px-2 bg-zinc-50 dark:bg-zinc-800 border-zinc-200 dark:border-zinc-700 text-zinc-650 dark:text-zinc-300">
            {cat ? cat.name.replace('Seyeya ', '') : 'Unknown'}
          </Badge>
        );
      }
    },
    {
      accessorKey: 'floor',
      header: 'Floor / Level',
      cell: ({ row }) => (
        <span className="text-zinc-500 dark:text-zinc-400 font-medium text-xs">{row.original.floor}</span>
      )
    },
    {
      accessorKey: 'maxOccupancy',
      header: 'Capacity',
      cell: ({ row }) => (
        <span className="text-zinc-700 dark:text-zinc-300 font-semibold text-xs">{row.original.maxOccupancy} Guests</span>
      )
    },
    {
      accessorKey: 'amenities',
      header: 'Amenities',
      cell: ({ row }) => (
        <div className="flex flex-wrap gap-1 max-w-[200px]">
          {row.original.amenities?.slice(0, 3).map(a => (
            <Badge key={a} variant="outline" className="text-[9px] bg-zinc-50 dark:bg-zinc-800 border-zinc-200 dark:border-zinc-700 text-zinc-500 dark:text-zinc-300 px-1 py-0 shadow-none">
              {a}
            </Badge>
          ))}
          {(row.original.amenities?.length || 0) > 3 && (
            <span className="text-[9px] text-zinc-400 dark:text-zinc-500 font-bold ml-1">
              +{(row.original.amenities?.length || 0) - 3}
            </span>
          )}
        </div>
      )
    },
    {
      accessorKey: 'roomStatus',
      header: 'Status',
      cell: ({ row }) => {
        const s = row.original.roomStatus;
        const colorClass = s === 'Available'
          ? 'bg-emerald-50 dark:bg-emerald-955/20 text-emerald-700 dark:text-emerald-300 border border-emerald-200 dark:border-emerald-900/50'
          : s === 'Reserved'
            ? 'bg-amber-50 dark:bg-amber-955/20 text-amber-700 dark:text-amber-300 border border-amber-200 dark:border-amber-900/50'
            : s === 'Occupied'
              ? 'bg-violet-50 dark:bg-violet-955/20 text-violet-750 dark:text-violet-300 border border-violet-200 dark:border-violet-900/50'
              : 'bg-zinc-100 dark:bg-zinc-800/40 text-zinc-655 dark:text-zinc-350 border border-zinc-200 dark:border-zinc-700';
        return (
          <Badge className={`text-[10px] font-bold px-2 py-0.5 rounded-full border ${colorClass}`}>
            {s}
          </Badge>
        );
      }
    },
    {
      id: 'actions',
      header: 'Actions',
      cell: ({ row }) => (
        <div className="flex items-center gap-1" onClick={(e) => e.stopPropagation()}>
          <ShadcnButton
            variant="ghost"
            size="icon"
            onClick={() => openEditRoom(row.original)}
            className="h-7 w-7 text-zinc-555 dark:text-zinc-400 hover:text-zinc-900 dark:hover:text-zinc-100 hover:bg-zinc-100 dark:hover:bg-zinc-800 rounded-lg cursor-pointer"
          >
            <Edit2 className="h-3.5 w-3.5" />
          </ShadcnButton>
          <ShadcnButton
            variant="ghost"
            size="icon"
            onClick={() => {
              setDeleteConfirmType('room');
              setDeleteConfirmId(row.original.id);
            }}
            className="h-7 w-7 text-red-500 hover:text-red-700 hover:bg-red-50 dark:hover:bg-red-955/30 rounded-lg cursor-pointer"
          >
            <Trash2 className="h-3.5 w-3.5" />
          </ShadcnButton>
        </div>
      )
    }
  ], [categories]);

  // 3. Categories Table Columns
  const categoryColumns = useMemo<ColumnDef<RoomType>[]>(() => [
    {
      accessorKey: 'image',
      header: 'Image',
      cell: ({ row }) => (
        <img
          src={getImageUrl(row.original.image)}
          alt={row.original.name}
          className="h-10 w-10 rounded-lg object-cover bg-zinc-100 dark:bg-zinc-800 border border-zinc-100 dark:border-zinc-800"
        />
      )
    },
    {
      accessorKey: 'name',
      header: 'Category Name',
      cell: ({ row }) => (
        <div className="font-semibold text-zinc-900 dark:text-zinc-100 leading-tight">
          {row.original.name}
        </div>
      )
    },
    {
      accessorKey: 'priceUGX',
      header: 'Base Rate',
      cell: ({ row }) => (
        <span className="font-bold text-zinc-900 dark:text-zinc-100 text-xs">
          {Number(row.original.priceUGX || 0).toLocaleString()}
        </span>
      )
    },
    {
      accessorKey: 'capacity',
      header: 'Capacity',
      cell: ({ row }) => (
        <span className="text-zinc-700 dark:text-zinc-300 font-semibold text-xs">{row.original.capacity}</span>
      )
    },
    {
      accessorKey: 'amenities',
      header: 'Standard Amenities',
      cell: ({ row }) => (
        <div className="flex flex-wrap gap-1 max-w-[200px]">
          {row.original.amenities.slice(0, 3).map(a => (
            <Badge key={a} variant="outline" className="text-[9px] bg-zinc-50 dark:bg-zinc-800 border-zinc-200 dark:border-zinc-700 text-zinc-600 dark:text-zinc-300 px-1.5 py-0.5 shadow-none inline-flex items-center gap-1 font-semibold">
              {renderAssetIcon(autoDetectAmenityIcon(a), "h-2.5 w-2.5 text-amber-500")}
              <span>{a}</span>
            </Badge>
          ))}
          {row.original.amenities.length > 3 && (
            <span className="text-[9px] text-zinc-400 dark:text-zinc-500 font-bold ml-1">
              +{row.original.amenities.length - 3}
            </span>
          )}
        </div>
      )
    },
    {
      id: 'actions',
      header: 'Actions',
      cell: ({ row }) => (
        <div className="flex items-center gap-1" onClick={(e) => e.stopPropagation()}>
          <ShadcnButton
            variant="ghost"
            size="icon"
            onClick={() => openEditCategory(row.original)}
            className="h-7 w-7 text-zinc-555 dark:text-zinc-400 hover:text-zinc-900 dark:hover:text-zinc-100 hover:bg-zinc-100 dark:hover:bg-zinc-800 rounded-lg cursor-pointer"
          >
            <Edit2 className="h-3.5 w-3.5" />
          </ShadcnButton>
          <ShadcnButton
            variant="ghost"
            size="icon"
            onClick={() => {
              setDeleteConfirmType('category');
              setDeleteConfirmId(row.original.id);
            }}
            className="h-7 w-7 text-red-500 hover:text-red-700 hover:bg-red-50 dark:hover:bg-red-955/30 rounded-lg cursor-pointer"
          >
            <Trash2 className="h-3.5 w-3.5" />
          </ShadcnButton>
        </div>
      )
    }
  ], []);

  // -------------------------------------------------------------
  // Table Hooks
  // -------------------------------------------------------------
  const activeTableData = useMemo(() => {
    if (activeTab === 'reservations') return filteredBookings;
    if (activeTab === 'rooms') return filteredRoomUnits;
    return filteredCategories;
  }, [activeTab, filteredBookings, filteredRoomUnits, filteredCategories]);

  const activeColumns = useMemo(() => {
    if (activeTab === 'reservations') return bookingColumns;
    if (activeTab === 'rooms') return roomColumns;
    return categoryColumns;
  }, [activeTab, bookingColumns, roomColumns, categoryColumns]);

  const table = useReactTable({
    data: activeTableData as any,
    columns: activeColumns as any,
    state: {
      columnVisibility,
      sorting,
    },
    onColumnVisibilityChange: setColumnVisibility,
    onSortingChange: setSorting,
    getCoreRowModel: getCoreRowModel(),
    getSortedRowModel: getSortedRowModel(),
    getFilteredRowModel: getFilteredRowModel(),
    getPaginationRowModel: getPaginationRowModel(),
    initialState: {
      pagination: {
        pageSize: 10,
      }
    }
  });

  const handleRowClick = (item: any) => {
    if (activeTab === 'reservations') {
      setSelectedBooking(item);
      setIsDetailsOpen(true);
    }
  };

  const handleCancelBooking = (bookingId: string) => {
    updateBookingStatus(bookingId, 'Cancelled');
    setIsDetailsOpen(false);
    setSelectedBooking(null);
  };

  const handleDeleteConfirm = () => {
    if (!deleteConfirmId || !deleteConfirmType) return;
    try {
      if (deleteConfirmType === 'booking') {
        deleteBooking(deleteConfirmId);
      } else if (deleteConfirmType === 'room') {
        deleteRoomUnit(deleteConfirmId);
      } else if (deleteConfirmType === 'category') {
        deleteCategory(deleteConfirmId);
      }
    } catch (e) { }
    setDeleteConfirmId(null);
    setDeleteConfirmType(null);
  };

  if (activeTab === 'amenities') {
    return <AmenitiesView />;
  }

  if (activeTab === 'policies') {
    return <PoliciesView />;
  }

  return (
    <div className="space-y-6 animate-fade-in relative h-full">

      {/* Header section */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h3 className="text-xl font-bold text-zinc-900 dark:text-zinc-50 tracking-tight">
            {activeTab === 'reservations'
              ? 'Room Reservations'
              : activeTab === 'rooms'
                ? 'Rooms List'
                : activeTab === 'categories'
                  ? 'Room Categories'
                  : 'Rooms'}
          </h3>
          <p className="text-xs text-zinc-500 dark:text-zinc-400">
            {activeTab === 'reservations'
              ? 'Coordinate room reservations, vacancies, check-ins, and guest stay details.'
              : activeTab === 'rooms'
                ? 'Manage individual room units, room numbers, status, and floor assignments.'
                : 'Configure room types, capacities, base pricing, and category details.'}
          </p>
        </div>

        {/* Dynamic Add Buttons */}
        <div className="flex items-center gap-2">
          {activeTab === 'reservations' && (
            <ShadcnButton
              onClick={openAddBooking}
              className="flex items-center gap-2 bg-[#0A2540]! text-[#D4AF37]! hover:bg-[#07192C]! border border-[#D4AF37]/30 dark:bg-[#D4AF37]! dark:text-[#0A192F]! dark:hover:bg-[#B89320]! rounded-xl px-4 py-2 text-xs font-bold cursor-pointer h-10 shadow-sm"
            >
              <Plus className="h-4 w-4" />
              New Reservation
            </ShadcnButton>
          )}
          {activeTab === 'rooms' && (
            <ShadcnButton
              onClick={openAddRoom}
              className="flex items-center gap-2 bg-[#0A2540]! text-[#D4AF37]! hover:bg-[#07192C]! border border-[#D4AF37]/30 dark:bg-[#D4AF37]! dark:text-[#0A192F]! dark:hover:bg-[#B89320]! rounded-xl px-4 py-2 text-xs font-bold cursor-pointer h-10 shadow-sm"
            >
              <Plus className="h-4 w-4" />
              Add Room Unit
            </ShadcnButton>
          )}
          {activeTab === 'categories' && (
            <ShadcnButton
              onClick={openAddCategory}
              className="flex items-center gap-2 bg-[#0A2540]! text-[#D4AF37]! hover:bg-[#07192C]! border border-[#D4AF37]/30 dark:bg-[#D4AF37]! dark:text-[#0A192F]! dark:hover:bg-[#B89320]! rounded-xl px-4 py-2 text-xs font-bold cursor-pointer h-10 shadow-sm"
            >
              <Plus className="h-4 w-4" />
              Add Category
            </ShadcnButton>
          )}
        </div>
      </div>


      <>
        {/* Analytics widgets */}
        <div className="grid grid-cols-2 lg:grid-cols-5 gap-3.5">
          <Card className="p-4 bg-white dark:bg-zinc-900 border border-zinc-150 dark:border-zinc-800 rounded-2xl shadow-xs">
            <CardDescription className="text-[10px] uppercase font-bold text-zinc-450 dark:text-zinc-400 tracking-wider">Total Rooms</CardDescription>
            <CardTitle className="text-xl font-bold text-zinc-800 dark:text-zinc-100 mt-1">{totalUnits} Units</CardTitle>
          </Card>
          <Card className="p-4 bg-white dark:bg-zinc-900 border border-zinc-150 dark:border-zinc-800 rounded-2xl shadow-xs">
            <CardDescription className="text-[10px] uppercase font-bold text-zinc-450 dark:text-zinc-400 tracking-wider font-sans">Checked In</CardDescription>
            <CardTitle className="text-xl font-bold text-violet-600 dark:text-violet-400 mt-1">{occupiedCount} Rooms</CardTitle>
          </Card>
          <Card className="p-4 bg-white dark:bg-zinc-900 border border-zinc-150 dark:border-zinc-800 rounded-2xl shadow-xs">
            <CardDescription className="text-[10px] uppercase font-bold text-zinc-450 dark:text-zinc-400 tracking-wider font-sans">Reserved</CardDescription>
            <CardTitle className="text-xl font-bold text-amber-500 dark:text-amber-400 mt-1">{reservedCount} Rooms</CardTitle>
          </Card>
          <Card className="p-4 bg-white dark:bg-zinc-900 border border-zinc-150 dark:border-zinc-800 rounded-2xl shadow-xs">
            <CardDescription className="text-[10px] uppercase font-bold text-zinc-450 dark:text-zinc-400 tracking-wider font-sans">Vacant & Prepared</CardDescription>
            <CardTitle className="text-xl font-bold text-emerald-500 dark:text-emerald-400 mt-1">{vacantCount} Rooms</CardTitle>
          </Card>
          <Card className="p-4 bg-white dark:bg-zinc-900 border border-zinc-150 dark:border-zinc-800 rounded-2xl shadow-xs col-span-2 lg:col-span-1">
            <CardDescription className="text-[10px] uppercase font-bold text-zinc-455 dark:text-zinc-400 tracking-wider font-sans">Occupancy Rate</CardDescription>
            <CardTitle className="text-xl font-bold text-zinc-900 dark:text-zinc-100 mt-1">{occupancyRate}%</CardTitle>
          </Card>
        </div>

        {/* Pending Discount Verifications Banner */}
        {activeTab === 'reservations' && (() => {
          const pendingDiscounts = bookings.filter(
            b => b.discountAmount && b.discountAmount > 0 && b.discountVerificationStatus === 'Pending'
          );
          if (pendingDiscounts.length === 0) return null;
          return (
            <div className="p-4 rounded-2xl bg-amber-50/90 dark:bg-amber-950/25 border border-amber-300/80 dark:border-amber-800/60 space-y-2.5">
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2 text-amber-800 dark:text-amber-300">
                  <ShieldCheck className="h-4 w-4 shrink-0" />
                  <span className="text-xs font-extrabold uppercase tracking-wider">
                    Authorizer Verification Required ({pendingDiscounts.length})
                  </span>
                </div>
                <span className="text-[11px] font-medium text-amber-700 dark:text-amber-400">
                  Discounts awaiting authorizer verification
                </span>
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-2.5">
                {pendingDiscounts.map(b => (
                  <div
                    key={b.id}
                    className="flex items-center justify-between gap-3 p-3 rounded-xl bg-white dark:bg-zinc-900 border border-amber-200/80 dark:border-amber-900/50 text-xs"
                  >
                    <div className="min-w-0">
                      <p className="font-bold text-zinc-900 dark:text-zinc-100 truncate">
                        {b.guestName} • {b.roomName}
                      </p>
                      <p className="text-[11px] text-zinc-600 dark:text-zinc-400">
                        Discount: <span className="font-bold text-amber-700 dark:text-amber-300">UGX {Number(b.discountAmount || 0).toLocaleString()}</span>
                        {b.discountedBy ? ` • By ${b.discountedBy}` : ''}
                        {b.discountAuthorizerName ? ` • Authorizer: ${b.discountAuthorizerName}` : ''}
                      </p>
                    </div>
                    <ShadcnButton
                      type="button"
                      size="sm"
                      onClick={() => {
                        setVerificationNote('');
                        setPromptVerifyBooking(b);
                      }}
                      className="h-8 rounded-xl px-3 text-[11px] font-bold bg-amber-600 hover:bg-amber-700 text-white shrink-0 cursor-pointer"
                    >
                      Verify Prompt
                    </ShadcnButton>
                  </div>
                ))}
              </div>
            </div>
          );
        })()}

        {/* Advanced Filter Section */}
        <Card className="p-4 bg-white dark:bg-zinc-900 border border-zinc-150 dark:border-zinc-800 rounded-2xl shadow-xs">
          <div className="flex flex-col md:flex-row items-stretch md:items-center justify-between gap-4">
            <div className="flex flex-col sm:flex-row items-stretch sm:items-center gap-3 flex-1">

              {/* Search filter */}
              <div className="relative flex-1 max-w-md">
                <span className="absolute inset-y-0 left-0 flex items-center pl-3.5 text-zinc-400">
                  <Search className="h-4 w-4" />
                </span>
                <ShadcnInput
                  type="text"
                  placeholder={
                    activeTab === 'reservations'
                      ? "Search reservations by guest name or email..."
                      : activeTab === 'rooms'
                        ? "Search rooms by room number or floor..."
                        : "Search categories by name..."
                  }
                  value={searchTerm}
                  onChange={(e) => setSearchTerm(e.target.value)}
                  className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 h-10 pl-10 pr-4 text-xs text-foreground placeholder-zinc-500 focus-visible:ring-1 focus-visible:ring-zinc-300 dark:focus-visible:ring-zinc-700 focus-visible:border-zinc-955 outline-hidden transition-all"
                />
              </div>

              {/* Category Select Filter (Not applicable to categories tab itself) */}
              {activeTab !== 'categories' && (
                <Select value={filterCategory} onValueChange={setFilterCategory}>
                  <SelectTrigger className="w-full sm:w-44 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 hover:bg-zinc-50 dark:hover:bg-zinc-800/50 h-10 px-3.5 text-xs text-zinc-700 dark:text-zinc-300 font-semibold cursor-pointer transition-all">
                    <SelectValue placeholder="All Categories" />
                  </SelectTrigger>
                  <SelectContent className="bg-white dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800 rounded-xl p-1 z-50 shadow-md">
                    <SelectItem value="ALL" className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">
                      All Categories
                    </SelectItem>
                    {categories.map(cat => (
                      <SelectItem key={cat.id} value={cat.id} className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">
                        {cat.name.replace('Seyeya ', '')}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              )}

              {/* Status Select Filter (Not applicable to categories tab itself) */}
              {activeTab !== 'categories' && (
                <Select value={filterStatus} onValueChange={setFilterStatus}>
                  <SelectTrigger className="w-full sm:w-44 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 hover:bg-zinc-50 dark:hover:bg-zinc-800/50 h-10 px-3.5 text-xs text-zinc-700 dark:text-zinc-300 font-semibold cursor-pointer transition-all">
                    <SelectValue placeholder="All Status" />
                  </SelectTrigger>
                  <SelectContent className="bg-white dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800 rounded-xl p-1 z-50 shadow-md">
                    <SelectItem value="ALL" className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">
                      All Status
                    </SelectItem>
                    {activeTab === 'reservations' ? (
                      <>
                        <SelectItem value="Reserved" className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">Reserved</SelectItem>
                        <SelectItem value="Checked In" className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">Checked In</SelectItem>
                        <SelectItem value="Checked Out" className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">Checked Out</SelectItem>
                        <SelectItem value="Cancelled" className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">Cancelled</SelectItem>
                      </>
                    ) : (
                      <>
                        <SelectItem value="Available" className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">Available</SelectItem>
                        <SelectItem value="Reserved" className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">Reserved</SelectItem>
                        <SelectItem value="Occupied" className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">Occupied</SelectItem>
                        <SelectItem value="Maintenance" className="text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden">Maintenance</SelectItem>
                      </>
                    )}
                  </SelectContent>
                </Select>
              )}

              {/* Reset Button */}
              {(searchTerm || filterCategory !== 'ALL' || filterStatus !== 'ALL') && (
                <ShadcnButton
                  onClick={resetFilters}
                  variant="ghost"
                  className="flex items-center gap-1 text-xs text-zinc-500 dark:text-zinc-400 hover:bg-zinc-100 dark:hover:bg-zinc-800 hover:text-zinc-900 dark:hover:text-zinc-100 rounded-xl h-10 px-3 cursor-pointer"
                >
                  <RotateCcw className="h-3.5 w-3.5" />
                  Reset Filters
                </ShadcnButton>
              )}
            </div>

            <div className="flex items-center gap-2 justify-end">
              {/* Columns selector dropdown */}
              <DropdownMenu>
                <DropdownMenuTrigger asChild>
                  <ShadcnButton variant="outline" className="flex items-center gap-1.5 h-10 px-4 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 cursor-pointer text-xs font-bold shadow-xs transition-all">
                    <SlidersHorizontal className="h-3.5 w-3.5" />
                    Columns
                    <ChevronDown className="h-4 w-4 text-zinc-500" />
                  </ShadcnButton>
                </DropdownMenuTrigger>
                <DropdownMenuContent align="end" className="w-[170px] bg-white dark:bg-zinc-900 border border-zinc-150 dark:border-zinc-800 rounded-xl shadow-md p-1.5 mt-1 z-50">
                  {table
                    .getAllColumns()
                    .filter((column) => column.getCanHide())
                    .map((column) => {
                      return (
                        <DropdownMenuCheckboxItem
                          key={column.id}
                          className="capitalize text-xs rounded-lg px-2.5 py-1.5 cursor-pointer hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300 outline-hidden flex items-center gap-2"
                          checked={column.getIsVisible()}
                          onCheckedChange={(value) => column.toggleVisibility(!!value)}
                        >
                          {column.id === 'roomUnitNumber'
                            ? 'Assigned Room'
                            : column.id === 'roomName'
                              ? 'Category Type'
                              : column.id === 'totalPaid'
                                ? 'Total Value'
                                : column.id === 'roomStatus'
                                  ? 'Room Status'
                                  : column.id}
                        </DropdownMenuCheckboxItem>
                      )
                    })}
                </DropdownMenuContent>
              </DropdownMenu>
            </div>
          </div>
        </Card>

        {/* DataTable Container */}
        <div className="bg-white dark:bg-zinc-900 border border-zinc-150 dark:border-zinc-800 rounded-[20px] shadow-xs overflow-hidden">
          {isLoading ? (
            <div className="flex flex-col items-center justify-center py-20 gap-3">
              <div className="h-8 w-8 animate-spin rounded-full border-2 border-zinc-955 dark:border-zinc-300 border-t-transparent" />
              <p className="text-xs text-zinc-500 dark:text-zinc-450 font-semibold tracking-wider uppercase">Loading Console...</p>
            </div>
          ) : activeTableData.length === 0 ? (
            <div className="text-center py-20">
              <ClipboardList className="h-9 w-9 mx-auto text-zinc-400 mb-3 animate-pulse" />
              <h5 className="text-sm font-bold text-zinc-700 dark:text-zinc-350 uppercase tracking-wider">No matching items found</h5>
              <p className="text-xs text-zinc-555 dark:text-zinc-400 mt-1 max-w-xs mx-auto">
                We couldn't find any entries matching the active search or filter parameters.
              </p>
            </div>
          ) : (
            <div>
              <Table>
                <TableHeader className="bg-zinc-50/70 dark:bg-zinc-950/40 border-b border-zinc-150 dark:border-zinc-800">
                  {table.getHeaderGroups().map((headerGroup) => (
                    <TableRow key={headerGroup.id} className="hover:bg-transparent border-zinc-100 dark:border-zinc-800">
                      {headerGroup.headers.map((header) => (
                        <TableHead key={header.id} className="text-zinc-500 dark:text-zinc-400 text-[10px] font-bold uppercase tracking-wider py-3.5 px-4 text-left">
                          {header.isPlaceholder
                            ? null
                            : flexRender(
                              header.column.columnDef.header,
                              header.getContext()
                            )}
                        </TableHead>
                      ))}
                    </TableRow>
                  ))}
                </TableHeader>
                <TableBody>
                  {table.getRowModel().rows.map((row) => (
                    <TableRow
                      key={row.id}
                      onClick={() => handleRowClick(row.original)}
                      className={`border-zinc-100 dark:border-zinc-800 transition-colors ${activeTab === 'reservations'
                        ? 'cursor-pointer hover:bg-zinc-50/40 dark:hover:bg-zinc-850/40'
                        : 'hover:bg-transparent'
                        }`}
                    >
                      {row.getVisibleCells().map((cell) => (
                        <TableCell key={cell.id} className="py-3 px-4 text-xs font-medium text-zinc-750 dark:text-zinc-300">
                          {flexRender(
                            cell.column.columnDef.cell,
                            cell.getContext()
                          )}
                        </TableCell>
                      ))}
                    </TableRow>
                  ))}
                </TableBody>
              </Table>

              {/* Pagination Controls */}
              <div className="flex items-center justify-between px-6 py-4 border-t border-zinc-100 dark:border-zinc-800 bg-zinc-50/20 dark:bg-zinc-950/20 text-xs text-zinc-500 dark:text-zinc-400">
                <div className="flex-1 text-zinc-450 dark:text-zinc-400 font-bold">
                  Showing {table.getRowModel().rows.length} of {activeTableData.length} entries
                </div>
                <div className="flex items-center gap-6">
                  <div className="flex items-center gap-1">
                    <span className="font-semibold">Page</span>
                    <strong className="text-zinc-900 dark:text-zinc-200 font-extrabold">
                      {table.getState().pagination.pageIndex + 1} of{' '}
                      {table.getPageCount()}
                    </strong>
                  </div>
                  <div className="flex items-center gap-1.5">
                    <ShadcnButton
                      variant="outline"
                      onClick={() => table.previousPage()}
                      disabled={!table.getCanPreviousPage()}
                      className="h-8 w-8 p-0 rounded-lg flex items-center justify-center border border-zinc-200 dark:border-zinc-800 disabled:opacity-40 cursor-pointer bg-white dark:bg-zinc-900 hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300"
                    >
                      <ChevronLeft className="h-4 w-4" />
                    </ShadcnButton>
                    <ShadcnButton
                      variant="outline"
                      onClick={() => table.nextPage()}
                      disabled={!table.getCanNextPage()}
                      className="h-8 w-8 p-0 rounded-lg flex items-center justify-center border border-zinc-200 dark:border-zinc-800 disabled:opacity-40 cursor-pointer bg-white dark:bg-zinc-900 hover:bg-zinc-50 dark:hover:bg-zinc-800 text-zinc-700 dark:text-zinc-300"
                    >
                      <ChevronRight className="h-4 w-4" />
                    </ShadcnButton>
                  </div>
                </div>
              </div>
            </div>
          )}
        </div>
      </>

      {/* -------------------------------------------------------------
          DRAWER: Add / Edit Room Category
          ------------------------------------------------------------- */}
      <Drawer open={isCategoryDrawerOpen} onOpenChange={setIsCategoryDrawerOpen} direction="right" modal={false}>
        <DrawerContent className="h-full overflow-y-auto w-full sm:max-w-xl md:max-w-2xl bg-card text-card-foreground dark:bg-zinc-900 border-zinc-150 dark:border-zinc-800">
          <DrawerHeader className="border-b border-zinc-150 dark:border-zinc-800 pb-4 bg-zinc-50/50 dark:bg-zinc-950/40">
            <DrawerTitle className="text-base font-bold text-zinc-900 dark:text-zinc-50">
              {editCategoryItem ? 'Edit Room Category' : 'New Room Category'}
            </DrawerTitle>
            <DrawerDescription className="text-xs text-zinc-500 dark:text-zinc-400">
              Configure room type titles, rates, capacity levels, and amenities.
            </DrawerDescription>
          </DrawerHeader>
          <form onSubmit={handleCategorySubmit} className="space-y-4 p-5 bg-white dark:bg-zinc-900">
            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Category Name *</label>
              <input
                type="text"
                required
                placeholder="e.g. Deluxe Riverside Cottage"
                value={catName}
                onChange={(e) => setCatName(e.target.value)}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
              />
            </div>

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Base Rate *</label>
              <input
                type="number"
                required
                min={0}
                placeholder="e.g. 300000"
                value={catPriceUGX}
                onChange={(e) => handleCatPriceUGXChange(e.target.value)}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
              />
              <label className="flex items-center gap-2 mt-2 cursor-pointer text-xs font-semibold text-zinc-700 dark:text-zinc-300">
                <input
                  type="checkbox"
                  checked={catIncludesVat}
                  onChange={(e) => setCatIncludesVat(e.target.checked)}
                  className="rounded border-zinc-300 dark:border-zinc-700 accent-[#D4AF37] h-4 w-4 cursor-pointer"
                />
                <span>Add VAT (18%)</span>
              </label>
              {Number(catPriceUGX) > 0 && (
                <div className="mt-1.5 text-xs font-semibold">
                  {catIncludesVat ? (
                    <div className="p-2.5 rounded-xl bg-amber-500/10 border border-amber-500/20 text-amber-600 dark:text-amber-400 flex flex-col gap-1">
                      <div className="flex items-center justify-between gap-2 text-xs font-bold">
                        <span>New Total Rate (incl. 18% VAT):</span>
                        <span className="font-extrabold text-foreground dark:text-zinc-50 bg-white dark:bg-zinc-900 px-2.5 py-1 rounded-lg border border-amber-500/30 shadow-xs">
                          UGX {Math.round(Number(catPriceUGX) * 1.18).toLocaleString()}
                        </span>
                      </div>
                      <div className="text-[11px] text-zinc-500 dark:text-zinc-400 font-medium flex items-center gap-2 pt-0.5 border-t border-amber-500/10 mt-0.5">
                        <span>Base Rate: UGX {Number(catPriceUGX).toLocaleString()}</span>
                        <span>•</span>
                        <span>VAT (18%): UGX {Math.round(Number(catPriceUGX) * 0.18).toLocaleString()}</span>
                      </div>
                    </div>
                  ) : (
                    <p className="text-zinc-500 dark:text-zinc-400 pl-1">
                      New Total Rate: <span className="font-bold text-foreground dark:text-zinc-200">UGX {Number(catPriceUGX).toLocaleString()}</span> <span className="text-[11px] font-normal">(No VAT added)</span>
                    </p>
                  )}
                </div>
              )}
            </div>

            <div className="grid grid-cols-2 gap-4">
              <div>
                <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Max Adults *</label>
                <input
                  type="number"
                  required
                  min={1}
                  placeholder="e.g. 2"
                  value={catAdults}
                  onChange={(e) => setCatAdults(e.target.value === '' ? '' : Number(e.target.value))}
                  className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                />
              </div>
              <div>
                <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Max Children</label>
                <input
                  type="number"
                  min={0}
                  placeholder="e.g. 1"
                  value={catChildren}
                  onChange={(e) => setCatChildren(e.target.value === '' ? '' : Number(e.target.value))}
                  className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                />
              </div>
            </div>

            {/* -------------------------------------------------------------
                Rate Options / Pricing Options Section
                ------------------------------------------------------------- */}
            <div className="space-y-3 pt-3 pb-3 border-t border-b border-zinc-150 dark:border-zinc-800">
              <div className="flex items-center justify-between">
                <div>
                  <label className="block text-xs font-bold uppercase tracking-wider text-zinc-800 dark:text-zinc-200 font-sans flex items-center gap-1.5">
                    <Tag className="h-3.5 w-3.5 text-emerald-500" />
                    <span>Rate Options / Pricing Options</span>
                  </label>
                  <p className="text-[10px] text-zinc-500 dark:text-zinc-400">
                    Define multiple meal plans, board options, or flexible pricing tiers for this category.
                  </p>
                </div>

                <Badge variant="outline" className="text-[10px] font-bold bg-emerald-50 dark:bg-emerald-950/40 text-emerald-700 dark:text-emerald-300 border-emerald-200 dark:border-emerald-900/50">
                  {catRateOptions.filter(r => r.isActive).length} Active Options
                </Badge>
              </div>

              {/* Quick Presets */}
              <div className="flex flex-wrap items-center gap-1.5">
                <span className="text-[10px] font-bold uppercase text-zinc-400">Presets:</span>
                <button
                  type="button"
                  onClick={() => handleAddPresetRate('Bed & Breakfast (BB)', 50000, 15, ['Breakfast Included'])}
                  className="px-2 py-1 rounded-lg bg-zinc-100 dark:bg-zinc-800 hover:bg-zinc-200 dark:hover:bg-zinc-700 text-[10px] font-semibold text-zinc-700 dark:text-zinc-300 transition-all cursor-pointer"
                >
                  + Bed & Breakfast
                </button>
                <button
                  type="button"
                  onClick={() => handleAddPresetRate('Half Board (HB)', 110000, 30, ['Breakfast & Dinner'])}
                  className="px-2 py-1 rounded-lg bg-zinc-100 dark:bg-zinc-800 hover:bg-zinc-200 dark:hover:bg-zinc-700 text-[10px] font-semibold text-zinc-700 dark:text-zinc-300 transition-all cursor-pointer"
                >
                  + Half Board
                </button>
                <button
                  type="button"
                  onClick={() => handleAddPresetRate('Full Board (FB)', 180000, 50, ['All Meals Included'])}
                  className="px-2 py-1 rounded-lg bg-zinc-100 dark:bg-zinc-800 hover:bg-zinc-200 dark:hover:bg-zinc-700 text-[10px] font-semibold text-zinc-700 dark:text-zinc-300 transition-all cursor-pointer"
                >
                  + Full Board
                </button>
                <button
                  type="button"
                  onClick={() => handleAddPresetRate('Non-Refundable Saver', -30000, -10, ['Non-Refundable'])}
                  className="px-2 py-1 rounded-lg bg-amber-50 dark:bg-amber-950/30 text-amber-700 dark:text-amber-300 hover:bg-amber-100 dark:hover:bg-amber-900/40 text-[10px] font-semibold transition-all cursor-pointer"
                >
                  + Non-Refundable
                </button>
              </div>

              {/* Rate Options Dynamic Items List */}
              <div className="space-y-2.5 max-h-64 overflow-y-auto pr-1">
                {catRateOptions.length === 0 ? (
                  <div className="p-4 text-center border border-dashed border-zinc-200 dark:border-zinc-800 rounded-xl">
                    <p className="text-xs text-zinc-400">No rate options added yet. Click "+ Add Rate Option" below.</p>
                  </div>
                ) : (
                  catRateOptions.map((rate) => (
                    <div
                      key={rate.id}
                      className={`p-3 rounded-xl border transition-all ${rate.isActive
                          ? 'bg-zinc-50/70 dark:bg-zinc-950/50 border-zinc-200 dark:border-zinc-800'
                          : 'bg-zinc-100/40 dark:bg-zinc-900/30 border-zinc-200/50 dark:border-zinc-800/40 opacity-60'
                        }`}
                    >
                      <div className="flex items-center justify-between gap-2 mb-2">
                        <input
                          type="text"
                          placeholder="Rate Option Name (e.g. Bed & Breakfast)"
                          value={rate.name}
                          onChange={(e) => updateRateOption(rate.id, { name: e.target.value })}
                          className="flex-1 rounded-lg border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-2.5 py-1.5 text-xs font-bold text-zinc-900 dark:text-zinc-50 outline-hidden"
                        />

                        <div className="flex items-center gap-2">
                          <label className="flex items-center gap-1 text-[10px] font-semibold text-zinc-500 cursor-pointer">
                            <input
                              type="checkbox"
                              checked={rate.isActive}
                              onChange={(e) => updateRateOption(rate.id, { isActive: e.target.checked })}
                              className="rounded border-zinc-300 accent-emerald-500 cursor-pointer"
                            />
                            <span>Active</span>
                          </label>

                          <button
                            type="button"
                            onClick={() => removeRateOption(rate.id)}
                            className="p-1.5 rounded-lg hover:bg-red-50 text-red-500 hover:text-red-700 dark:hover:bg-red-950/30 transition-colors cursor-pointer"
                            title="Remove Rate Option"
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </button>
                        </div>
                      </div>

                      <div>
                        <label className="block text-[9px] font-bold uppercase text-zinc-500 dark:text-zinc-400 mb-0.5 font-sans">
                          Rate Amount
                        </label>
                        <input
                          type="number"
                          min={0}
                          value={rate.priceUGX}
                          onChange={(e) => {
                            const val = Number(e.target.value);
                            updateRateOption(rate.id, { priceUGX: val, priceUSD: val });
                          }}
                          className="w-full rounded-lg border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-2.5 py-1.5 text-xs font-semibold text-zinc-900 dark:text-zinc-50 outline-hidden font-mono"
                        />
                      </div>

                      {/* Display live formatted calculation badge */}
                      <div className="mt-2 flex items-center justify-between text-[10px] text-zinc-500 pt-1.5 border-t border-zinc-150 dark:border-zinc-800/60">
                        <span>Display Preview:</span>
                        <span className="font-bold text-emerald-600 dark:text-emerald-400">
                          {Number(rate.priceUGX || 0).toLocaleString()}
                        </span>
                      </div>
                    </div>
                  ))
                )}
              </div>

              <ShadcnButton
                type="button"
                variant="outline"
                onClick={addNewRateOption}
                className="w-full h-9 text-xs font-bold rounded-xl border-dashed border-zinc-300 dark:border-zinc-700 hover:bg-zinc-50 dark:hover:bg-zinc-800 cursor-pointer flex items-center justify-center gap-1.5 text-zinc-700 dark:text-zinc-300"
              >
                <Plus className="h-3.5 w-3.5" />
                Add Custom Rate Option
              </ShadcnButton>
            </div>

            {/* Managed Amenities Multi-Select Tag Picker */}
            <div className="space-y-1.5">
              <div className="flex items-center justify-between">
                <label className="block text-xs font-bold uppercase tracking-wider text-zinc-700 dark:text-zinc-300 font-sans">
                  Category Amenities
                </label>
                <span className="text-[10px] text-amber-600 dark:text-amber-400 font-bold uppercase tracking-wider flex items-center gap-1">
                  <Sparkles className="h-3 w-3" /> Auto-Icon Match
                </span>
              </div>

              {/* Quick Select Badges */}
              <div className="flex flex-wrap gap-1.5 p-3 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-zinc-50/50 dark:bg-zinc-950/50 max-h-36 overflow-y-auto">
                {managedAmenities.map(am => {
                  const selectedList = catAmenities.split(',').map(s => s.trim()).filter(Boolean);
                  const isSelected = selectedList.some(s => s.toLowerCase() === am.name.toLowerCase());

                  const toggleAmenity = () => {
                    if (isSelected) {
                      const newList = selectedList.filter(s => s.toLowerCase() !== am.name.toLowerCase());
                      setCatAmenities(newList.join(', '));
                    } else {
                      const newList = [...selectedList, am.name];
                      setCatAmenities(newList.join(', '));
                    }
                  };

                  return (
                    <button
                      key={am.id}
                      type="button"
                      onClick={toggleAmenity}
                      className={`px-2.5 py-1 rounded-lg text-xs font-semibold flex items-center gap-1.5 transition-all cursor-pointer border ${isSelected
                          ? 'bg-amber-500/15 text-amber-800 dark:text-amber-200 border-amber-500/40 shadow-xs font-bold'
                          : 'bg-white dark:bg-zinc-900 text-zinc-600 dark:text-zinc-400 border-zinc-200 dark:border-zinc-800 hover:border-zinc-300 dark:hover:border-zinc-700'
                        }`}
                    >
                      {renderAssetIcon(am.iconName, "h-3.5 w-3.5 text-amber-500")}
                      <span>{am.name}</span>
                    </button>
                  );
                })}
              </div>

              <input
                type="text"
                placeholder="Selected amenities (comma separated)..."
                value={catAmenities}
                onChange={(e) => setCatAmenities(e.target.value)}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs text-foreground dark:text-zinc-50 outline-hidden font-semibold"
              />
            </div>

            {/* Category Stay Policies Multi-Select Tag Picker */}
            <div className="space-y-1.5 pt-2 border-t border-zinc-150 dark:border-zinc-800">
              <div className="flex items-center justify-between">
                <label className="block text-xs font-bold uppercase tracking-wider text-zinc-700 dark:text-zinc-300 font-sans flex items-center gap-1.5">
                  <ShieldCheck className="h-3.5 w-3.5 text-indigo-500" />
                  <span>Category Stay Policies</span>
                </label>
                <span className="text-[10px] text-indigo-600 dark:text-indigo-400 font-bold uppercase tracking-wider flex items-center gap-1">
                  <Sparkles className="h-3 w-3" /> Auto-Icon Match
                </span>
              </div>

              {/* Quick Select Badges */}
              <div className="flex flex-wrap gap-1.5 p-3 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-zinc-50/50 dark:bg-zinc-950/50 max-h-36 overflow-y-auto">
                {managedPolicies.map(pol => {
                  const isSelected = catSelectedPolicies.includes(pol.id) || catSelectedPolicies.includes(pol.title);

                  const togglePolicy = () => {
                    if (isSelected) {
                      setCatSelectedPolicies(prev => prev.filter(p => p !== pol.id && p !== pol.title));
                    } else {
                      setCatSelectedPolicies(prev => [...prev, pol.id]);
                    }
                  };

                  return (
                    <button
                      key={pol.id}
                      type="button"
                      onClick={togglePolicy}
                      className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-semibold transition-all cursor-pointer border ${isSelected
                          ? 'bg-indigo-50 dark:bg-indigo-950/60 text-indigo-700 dark:text-indigo-300 border-indigo-200 dark:border-indigo-800 shadow-2xs'
                          : 'bg-white dark:bg-zinc-900 text-zinc-600 dark:text-zinc-400 border-zinc-200 dark:border-zinc-800 hover:border-zinc-300 dark:hover:border-zinc-700'
                        }`}
                    >
                      {renderAssetIcon(pol.iconName || autoDetectPolicyIcon(pol.title), 'h-3.5 w-3.5 text-indigo-500')}
                      <span>{pol.title}</span>
                      {isSelected && <Check className="h-3 w-3 text-indigo-600 dark:text-indigo-400 ml-0.5" />}
                    </button>
                  );
                })}
              </div>
            </div>

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Category Photos (Unlimited)</label>

              {/* Thumbnail grid */}
              {catPhotos.length > 0 && (
                <div className="grid grid-cols-3 gap-2 mb-3">
                  {catPhotos.map((photoUrl, idx) => {
                    const isPrimary = photoUrl === catImage;
                    return (
                      <div key={idx} className={`relative group aspect-square rounded-xl overflow-hidden border-2 transition-all ${isPrimary ? 'border-indigo-500 shadow-md' : 'border-zinc-200 dark:border-zinc-800'}`}>
                        <img src={getImageUrl(photoUrl)} alt={`Thumbnail ${idx}`} className="h-full w-full object-cover" />

                        {/* Overlay with options */}
                        <div className="absolute inset-0 bg-black/60 opacity-0 group-hover:opacity-100 transition-opacity flex flex-col items-center justify-center gap-1.5 p-1 text-center">
                          <button
                            type="button"
                            onClick={() => setCatImage(photoUrl)}
                            className="bg-indigo-600 text-white rounded-lg px-1.5 py-1 text-[9px] font-bold cursor-pointer hover:bg-indigo-700 transition-colors w-full"
                          >
                            Set Primary
                          </button>
                          <button
                            type="button"
                            onClick={() => {
                              setCatPhotos(prev => {
                                const next = prev.filter(url => url !== photoUrl);
                                // If primary image was deleted, assign the next available one
                                if (isPrimary && next.length > 0) {
                                  setCatImage(next[0]);
                                } else if (isPrimary) {
                                  setCatImage('');
                                }
                                return next;
                              });
                            }}
                            className="bg-red-600 text-white rounded-lg px-1.5 py-1 text-[9px] font-bold cursor-pointer hover:bg-red-700 transition-colors w-full"
                          >
                            Delete
                          </button>
                        </div>

                        {/* Primary Badge */}
                        {isPrimary && (
                          <div className="absolute top-1 left-1 bg-indigo-600 text-white text-[8px] font-bold uppercase px-1.5 py-0.5 rounded-md flex items-center gap-0.5">
                            <Check className="h-2 w-2" />
                            Primary
                          </div>
                        )}
                      </div>
                    );
                  })}
                </div>
              )}

              {/* Upload trigger zone */}
              <div className="relative">
                <input
                  type="file"
                  accept="image/*"
                  onChange={handleFileSelect}
                  className="hidden"
                  id="category-photo-file-input"
                />
                <label
                  htmlFor="category-photo-file-input"
                  className="flex flex-col items-center justify-center border-2 border-dashed border-zinc-200 dark:border-zinc-800 hover:border-indigo-500/50 dark:hover:border-indigo-500/50 rounded-2xl p-4 bg-zinc-50/50 dark:bg-zinc-950/20 hover:bg-indigo-50/5 dark:hover:bg-indigo-500/5 cursor-pointer transition-all text-center h-28"
                >
                  {isUploadingPhoto ? (
                    <div className="flex flex-col items-center justify-center gap-2">
                      <div className="h-6 w-6 animate-spin rounded-full border-2 border-indigo-500 border-t-transparent" />
                      <span className="text-[10px] text-zinc-500 dark:text-zinc-400 font-bold uppercase tracking-wider animate-pulse">Uploading Image...</span>
                    </div>
                  ) : (
                    <>
                      <Upload className="h-5 w-5 text-zinc-450 dark:text-zinc-500 mb-1.5" />
                      <span className="text-[11px] font-bold text-zinc-700 dark:text-zinc-300">Upload Photo</span>
                      <span className="text-[9px] text-zinc-400 dark:text-zinc-500 mt-0.5">Select image files</span>
                    </>
                  )}
                </label>
              </div>
            </div>

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Description</label>
              <textarea
                placeholder="Brief description about the room styling, views, and unique highlights..."
                value={catDescription}
                onChange={(e) => setCatDescription(e.target.value)}
                rows={3}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-100 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 leading-normal font-medium resize-none"
              />
            </div>

            <div className="pt-4 flex items-center justify-end gap-2 border-t border-zinc-150 dark:border-zinc-800 mt-6 bg-white dark:bg-zinc-900">
              <ShadcnButton
                type="button"
                variant="outline"
                onClick={() => setIsCategoryDrawerOpen(false)}
                className="rounded-xl px-4 text-xs font-bold border border-zinc-200 dark:border-zinc-800 text-zinc-500 dark:text-zinc-350 hover:bg-zinc-50 dark:hover:bg-zinc-800 dark:bg-zinc-900 cursor-pointer h-10"
              >
                Cancel
              </ShadcnButton>
              <ShadcnButton
                type="submit"
                className="bg-[#0A2540]! text-[#D4AF37]! hover:bg-[#07192C]! border border-[#D4AF37]/30 dark:bg-[#D4AF37]! dark:text-[#0A192F]! dark:hover:bg-[#B89320]! rounded-xl px-5 text-xs font-bold cursor-pointer h-10 shadow-sm"
              >
                Save Category
              </ShadcnButton>
            </div>
          </form>
        </DrawerContent>
      </Drawer>

      {/* -------------------------------------------------------------
          DRAWER: Add / Edit Room Unit
          ------------------------------------------------------------- */}
      <Drawer open={isRoomDrawerOpen} onOpenChange={setIsRoomDrawerOpen} direction="right" modal={false}>
        <DrawerContent className="h-full overflow-y-auto w-full sm:max-w-xl md:max-w-2xl bg-card text-card-foreground dark:bg-zinc-900 border-zinc-150 dark:border-zinc-800">
          <DrawerHeader className="border-b border-zinc-150 dark:border-zinc-800 pb-4 bg-zinc-50/50 dark:bg-zinc-950/40">
            <DrawerTitle className="text-base font-bold text-zinc-900 dark:text-zinc-50">
              {editRoomItem ? 'Edit Room Unit' : 'New Room Unit'}
            </DrawerTitle>
            <DrawerDescription className="text-xs text-zinc-500 dark:text-zinc-400">
              Create individual rooms or cottages and assign them to a category.
            </DrawerDescription>
          </DrawerHeader>
          <form onSubmit={handleRoomSubmit} className="space-y-4 p-5 bg-white dark:bg-zinc-900">
            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Room / Cottage Number *</label>
              <input
                type="text"
                required
                placeholder="e.g. 104"
                value={roomNumber}
                onChange={(e) => setRoomNumber(e.target.value)}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
              />
            </div>

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Room Category *</label>
              <select
                value={roomCatId}
                onChange={(e) => setRoomCatId(e.target.value)}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-zinc-50 dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 cursor-pointer font-semibold"
              >
                <option value="" disabled className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Select a room type...</option>
                {categories.map(cat => (
                  <option key={cat.id} value={cat.id} className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">{cat.name}</option>
                ))}
              </select>
            </div>

            <div className="grid grid-cols-2 gap-4">
              <div>
                <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Floor / level</label>
                <input
                  type="text"
                  placeholder="e.g. 1st Floor"
                  value={roomFloor}
                  onChange={(e) => setRoomFloor(e.target.value)}
                  className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                />
              </div>
              <div>
                <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Max Occupancy (Guests)</label>
                <input
                  type="number"
                  min={1}
                  value={roomMaxOcc}
                  onChange={(e) => setRoomMaxOcc(Number(e.target.value))}
                  className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                />
              </div>
            </div>

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Status *</label>
              <select
                value={roomUnitStatus}
                onChange={(e) => setRoomUnitStatus(e.target.value as any)}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-zinc-50 dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 cursor-pointer font-semibold"
              >
                <option value="Available" className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Available</option>
                <option value="Reserved" className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Reserved</option>
                <option value="Occupied" className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Occupied</option>
                <option value="Maintenance" className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Maintenance</option>
              </select>
            </div>

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Room Amenities (comma-separated)</label>
              <input
                type="text"
                placeholder="AC, Nile View, King Bed"
                value={roomAmens}
                onChange={(e) => setRoomAmens(e.target.value)}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
              />
            </div>

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Unit Description</label>
              <textarea
                placeholder="Details specific to this unit unit's quietness, garden vistas, or specific configurations..."
                value={roomDesc}
                onChange={(e) => setRoomDesc(e.target.value)}
                rows={3}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-100 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 leading-normal font-medium resize-none"
              />
            </div>

            <div className="pt-4 flex items-center justify-end gap-2 border-t border-zinc-150 dark:border-zinc-800 mt-6 bg-white dark:bg-zinc-900">
              <ShadcnButton
                type="button"
                variant="outline"
                onClick={() => setIsRoomDrawerOpen(false)}
                className="rounded-xl px-4 text-xs font-bold border border-zinc-200 dark:border-zinc-800 text-zinc-500 dark:text-zinc-350 hover:bg-zinc-50 dark:hover:bg-zinc-800 dark:bg-zinc-900 cursor-pointer h-10"
              >
                Cancel
              </ShadcnButton>
              <ShadcnButton
                type="submit"
                className="bg-[#0A2540]! text-[#D4AF37]! hover:bg-[#07192C]! border border-[#D4AF37]/30 dark:bg-[#D4AF37]! dark:text-[#0A192F]! dark:hover:bg-[#B89320]! rounded-xl px-5 text-xs font-bold cursor-pointer h-10 shadow-sm"
              >
                Save Room
              </ShadcnButton>
            </div>
          </form>
        </DrawerContent>
      </Drawer>

      {/* -------------------------------------------------------------
          DRAWER: Add / Edit Reservation
          ------------------------------------------------------------- */}
      <Drawer open={isBookingDrawerOpen} onOpenChange={setIsBookingDrawerOpen} direction="right" modal={false}>
        <DrawerContent className="h-full overflow-y-auto w-full sm:max-w-xl md:max-w-2xl bg-card text-card-foreground dark:bg-zinc-900 border-zinc-200/50 dark:border-zinc-800">
          <DrawerHeader className="border-b border-zinc-200/50 dark:border-zinc-800 pb-4 bg-zinc-50/50 dark:bg-zinc-950/40">
            <DrawerTitle className="text-base font-bold text-zinc-900 dark:text-zinc-50">
              {editBookingItem ? 'Edit Room Reservation' : 'New Room Reservation'}
            </DrawerTitle>
            <DrawerDescription className="text-xs text-zinc-500 dark:text-zinc-400">
              Manually book a cottage or executive room for checking-in guests.
            </DrawerDescription>
          </DrawerHeader>
          <form onSubmit={handleBookingSubmit} className="space-y-4 p-5 bg-white dark:bg-zinc-900">
            {/* 1. GUEST SELECTION DROPDOWN FIRST AT THE TOP */}
            <div className="relative">
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">
                Search and Select Guests *
              </label>
              <div className="relative z-50">
                <input
                  type="text"
                  placeholder="Type guest name to search..."
                  value={guestSearchTerm}
                  onChange={(e) => {
                    setGuestSearchTerm(e.target.value);
                    setIsDropdownOpen(true);
                  }}
                  onFocus={() => setIsDropdownOpen(true)}
                  className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                />
                {guestSearchTerm && (
                  <button
                    type="button"
                    onClick={() => setGuestSearchTerm('')}
                    className="absolute right-3 top-3 text-zinc-400 hover:text-zinc-650 dark:hover:text-zinc-250 cursor-pointer"
                  >
                    <X className="h-4 w-4" />
                  </button>
                )}
              </div>

              {isDropdownOpen && (
                <>
                  <div
                    className="fixed inset-0 z-40 bg-transparent"
                    onClick={() => setIsDropdownOpen(false)}
                  />
                  <div className="absolute z-50 w-full mt-1 bg-white dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800 rounded-xl shadow-lg max-h-56 overflow-y-auto">
                    {(() => {
                      const { maxAdults, maxChildren } = getCategoryCapacity(bookCatId);
                      const currentAdults = selectedGuests.filter(g => !g.isChild).length;
                      const currentChildren = selectedGuests.filter(g => g.isChild).length;

                      const term = (guestSearchTerm || '').trim().toLowerCase();
                      const eligible = allClients.filter(c => {
                        if (!term) return true;
                        const matchName = (c.full_name || '').toLowerCase().includes(term);
                        const matchPhone = (c.phone_number || '').includes(term);
                        const matchEmail = (c.email || '').toLowerCase().includes(term);
                        return matchName || matchPhone || matchEmail;
                      });

                      if (eligible.length === 0) {
                        return (
                          <div className="p-3 text-xs text-zinc-450 dark:text-zinc-400 text-center font-medium">
                            {guestSearchTerm
                              ? `No guests found matching "${guestSearchTerm}"`
                              : "No registered guests found in CRM database"}
                          </div>
                        );
                      }

                      return eligible.map(c => {
                        const isAlreadySelected = selectedGuests.some(sg =>
                          String(sg.id) === String(c.customer_id) ||
                          sg.name.toLowerCase() === (c.full_name || '').toLowerCase()
                        );

                        return (
                          <div
                            key={c.customer_id}
                            onClick={() => {
                              if (isAlreadySelected) {
                                setSelectedGuests(selectedGuests.filter(sg =>
                                  String(sg.id) !== String(c.customer_id) &&
                                  sg.name.toLowerCase() !== (c.full_name || '').toLowerCase()
                                ));
                                return;
                              }

                              const roomUnitObj = roomUnits.find(ru => ru.id === bookRoomUnitId);
                              const maxOccupancy = roomUnitObj?.maxOccupancy || maxAdults;
                              const adultsCount = selectedGuests.filter(g => !g.isChild).length;
                              const isGuestChild = !!c.is_child;

                              if (!isGuestChild && adultsCount >= maxOccupancy) {
                                const confirmChild = window.confirm(`This room's maximum capacity is ${maxOccupancy} adults, and this guest is registered as an Adult. Do you want to add them as a Child for this reservation?`);
                                if (confirmChild) {
                                  setSelectedGuests([...selectedGuests, { id: c.customer_id, name: c.full_name, isChild: true }]);
                                } else {
                                  alert(`Cannot add another adult. The room capacity is capped at ${maxOccupancy} adults.`);
                                }
                              } else {
                                setSelectedGuests([...selectedGuests, { id: c.customer_id, name: c.full_name, isChild: isGuestChild }]);
                              }
                              setGuestSearchTerm('');
                              setIsDropdownOpen(false);
                            }}
                            className={`px-3 py-2.5 text-xs hover:bg-zinc-50 dark:hover:bg-zinc-800 cursor-pointer font-medium flex items-center justify-between border-b border-zinc-100 dark:border-zinc-800 last:border-b-0 transition-colors ${
                              isAlreadySelected ? 'bg-violet-50/60 dark:bg-violet-950/20' : ''
                            }`}
                          >
                            <div className="flex items-center gap-2">
                              <span className="font-bold text-zinc-900 dark:text-zinc-100">{c.full_name}</span>
                              {c.is_child && (
                                <span className="text-[9px] bg-amber-50 dark:bg-amber-950/20 text-amber-700 dark:text-amber-300 border border-amber-200 dark:border-amber-900/50 px-1.5 rounded-sm font-bold">
                                  Child
                                </span>
                              )}
                              {isAlreadySelected && (
                                <span className="text-[9px] bg-emerald-50 dark:bg-emerald-950/40 text-emerald-700 dark:text-emerald-300 border border-emerald-200 dark:border-emerald-800 px-1.5 py-0.5 rounded-md font-bold flex items-center gap-1">
                                  <Check className="h-2.5 w-2.5" /> Selected
                                </span>
                              )}
                            </div>
                            <span className="text-[10px] text-zinc-400 dark:text-zinc-500 font-normal">
                              {c.phone_number || c.email || ""}
                            </span>
                          </div>
                        );
                      });
                    })()}
                  </div>
                </>
              )}

              {/* Register Option BELOW the Drop Down */}
              <div className="mt-2.5 flex items-center justify-between p-2.5 rounded-xl bg-zinc-50 dark:bg-zinc-950/40 border border-zinc-200/70 dark:border-zinc-800">
                <div className="flex items-center gap-2">
                  <UserPlus className="h-4 w-4 text-violet-600 dark:text-violet-400 shrink-0" />
                  <span className="text-xs text-zinc-600 dark:text-zinc-400 font-medium">
                    Guest not found in database?
                  </span>
                </div>
                <button
                  type="button"
                  onClick={() => setIsRegisterGuestModalOpen(true)}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-bold bg-violet-600 hover:bg-violet-700 text-white cursor-pointer transition-colors shadow-2xs"
                >
                  <Plus className="h-3.5 w-3.5" />
                  <span>Register New Guest</span>
                </button>
              </div>
            </div>

            {selectedGuests.length > 0 && (
              <div className="space-y-2.5 bg-zinc-50/70 dark:bg-zinc-950/20 p-3 rounded-2xl border border-zinc-200/50 dark:border-zinc-800 shadow-2xs">
                <span className="text-[10px] font-bold uppercase tracking-wider text-zinc-400 dark:text-zinc-500 block mb-1">Selected Occupying Guests</span>
                <div className="space-y-2">
                  {selectedGuests.map((guest, idx) => (
                    <div key={`${guest.id}-${idx}`} className="flex items-center justify-between p-2 rounded-xl bg-white dark:bg-zinc-900 border border-zinc-200/40 dark:border-zinc-800 shadow-3xs">
                      <div className="flex flex-col">
                        <span className="text-xs font-bold text-foreground dark:text-zinc-150">
                          {guest.name}
                        </span>
                      </div>

                      <div className="flex items-center gap-2">
                        <button
                          type="button"
                          onClick={() => {
                            const { maxAdults, maxChildren } = getCategoryCapacity(bookCatId);
                            const roomUnitObj = roomUnits.find(ru => ru.id === bookRoomUnitId);
                            const maxOccupancy = roomUnitObj?.maxOccupancy || maxAdults;

                            if (guest.isChild) {
                              const newAdultsCount = selectedGuests.filter(g => !g.isChild).length + 1;
                              if (newAdultsCount > maxOccupancy) {
                                alert(`Cannot change to Adult. The maximum capacity of this room is ${maxOccupancy} adults.`);
                                return;
                              }
                              if (newAdultsCount > maxAdults) {
                                alert(`Cannot change to Adult. This category only allows a maximum of ${maxAdults} adults.`);
                                return;
                              }
                            } else {
                              const newChildrenCount = selectedGuests.filter(g => g.isChild).length + 1;
                              if (newChildrenCount > maxChildren) {
                                alert(`Cannot change to Child. This category only allows a maximum of ${maxChildren} children.`);
                                return;
                              }
                            }

                            setSelectedGuests(selectedGuests.map(g =>
                              g.id === guest.id ? { ...g, isChild: !g.isChild } : g
                            ));
                          }}
                          className={`text-[9px] font-extrabold px-2 py-1 rounded-lg border uppercase tracking-wider cursor-pointer ${guest.isChild
                            ? 'bg-amber-50 dark:bg-amber-950/20 text-amber-700 dark:text-amber-300 border-amber-200 dark:border-amber-900/50'
                            : 'bg-indigo-50 dark:bg-indigo-950/20 text-indigo-700 dark:text-indigo-300 border-indigo-200 dark:border-indigo-900/50'
                            }`}
                        >
                          {guest.isChild ? 'Child' : 'Adult'}
                        </button>

                        <button
                          type="button"
                          onClick={() => setSelectedGuests(selectedGuests.filter(g => g.id !== guest.id))}
                          className="text-zinc-400 dark:text-zinc-500 hover:text-red-500 dark:hover:text-red-400 hover:bg-red-50/50 dark:hover:bg-red-950/20 p-1 rounded-lg transition-colors cursor-pointer"
                        >
                          <X className="h-4 w-4" />
                        </button>
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            )}

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Cottage Category *</label>
              <select
                value={bookCatId}
                onChange={(e) => {
                  setBookCatId(e.target.value);
                  setBookRoomUnitId(''); // reset unit assignment
                  handleBookingDateOrCatChange(e.target.value, bookCheckIn, bookCheckOut);
                }}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-zinc-50 dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 cursor-pointer font-semibold"
              >
                {categories.map(cat => (
                  <option key={cat.id} value={cat.id} className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">{cat.name}</option>
                ))}
              </select>
            </div>

            {activeBookCat && (
              <div className="flex items-center justify-between p-2.5 bg-zinc-50 dark:bg-zinc-950/40 rounded-xl border border-zinc-200/60 dark:border-zinc-800 text-xs">
                <div className="flex items-center gap-2">
                  <Badge variant="outline" className="bg-indigo-50 dark:bg-indigo-950/30 text-indigo-700 dark:text-indigo-300 border-indigo-200 dark:border-indigo-800/50 text-[10px] font-bold py-0.5">
                    Max Occupancy: {getCategoryCapacity(bookCatId).maxAdults} Adults{getCategoryCapacity(bookCatId).maxChildren > 0 ? `, ${getCategoryCapacity(bookCatId).maxChildren} Child` : ''}
                  </Badge>
                </div>
                <span className="text-[11px] font-bold text-zinc-600 dark:text-zinc-400">
                  Base Rate: UGX {activeBookCat.priceUGX.toLocaleString()} / night
                </span>
              </div>
            )}

            <div>
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1.5 font-sans">Assign Room Unit (Optional)</label>
              <select
                value={bookRoomUnitId}
                onChange={(e) => setBookRoomUnitId(e.target.value)}
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-zinc-50 dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 cursor-pointer font-semibold"
              >
                <option value="" className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Keep Unassigned (Submit without room number)</option>
                {availableRoomUnitsForCategory.map(ru => (
                  <option key={ru.id} value={ru.id} className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Room {ru.roomNumber} ({ru.floor})</option>
                ))}
              </select>
            </div>

            {/* Captured Rates Section */}
            <div className="space-y-2">
              <label className="block text-xs font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 font-sans">
                Rate Plan / Included Rates *
              </label>
              <div className="grid grid-cols-1 gap-2">
                {activeCatRateOptions.map(rate => {
                  const isSelected = String(rate.id) === String(bookSelectedRateId);
                  return (
                    <div
                      key={rate.id}
                      onClick={() => {
                        setBookSelectedRateId(rate.id);
                        handleBookingDateOrCatChange(bookCatId, bookCheckIn, bookCheckOut, rate.id);
                      }}
                      className={`p-3 rounded-xl border transition-all cursor-pointer flex flex-col gap-1.5 ${
                        isSelected
                          ? 'bg-violet-50/50 dark:bg-violet-950/20 border-violet-500/80 dark:border-violet-600/80 ring-1 ring-violet-500/30'
                          : 'bg-white dark:bg-zinc-900 border-zinc-200/70 dark:border-zinc-800 hover:border-zinc-300 dark:hover:border-zinc-700'
                      }`}
                    >
                      <div className="flex items-center justify-between">
                        <div className="flex items-center gap-2 font-bold text-xs text-zinc-900 dark:text-zinc-100">
                          <div className={`h-4 w-4 rounded-full border flex items-center justify-center ${isSelected ? 'border-violet-600 bg-violet-600' : 'border-zinc-300 dark:border-zinc-700'}`}>
                            {isSelected && <div className="h-1.5 w-1.5 rounded-full bg-white" />}
                          </div>
                          <span>{rate.name}</span>
                        </div>
                        <span className="text-xs font-extrabold text-zinc-900 dark:text-zinc-100">
                          UGX {Number(rate.priceUGX).toLocaleString()} <span className="text-[10px] text-zinc-400 font-medium">/ night</span>
                        </span>
                      </div>
                      
                      {rate.description && (
                        <p className="text-[11px] text-zinc-500 dark:text-zinc-400 pl-6">{rate.description}</p>
                      )}

                      {rate.inclusions && rate.inclusions.length > 0 && (
                        <div className="flex flex-wrap gap-1 pl-6 pt-0.5">
                          {rate.inclusions.map((inc, i) => (
                            <span key={i} className="inline-flex items-center gap-1 text-[9px] font-bold px-2 py-0.5 rounded-md bg-emerald-50 dark:bg-emerald-950/30 text-emerald-700 dark:text-emerald-300 border border-emerald-200 dark:border-emerald-900/40">
                              <Check className="h-2.5 w-2.5" />
                              {inc}
                            </span>
                          ))}
                        </div>
                      )}
                    </div>
                  );
                })}
              </div>
            </div>

            {/* Room Amenities & Policies Attached Section */}
            <div className="space-y-3 p-3.5 bg-zinc-50/70 dark:bg-zinc-950/30 rounded-2xl border border-zinc-200/60 dark:border-zinc-800">
              <div>
                <span className="text-[10px] font-bold uppercase tracking-wider text-zinc-450 dark:text-zinc-500 block mb-1.5">
                  Amenities Included in {activeBookCat?.name || 'Room'}
                </span>
                <div className="flex flex-wrap gap-1.5">
                  {categoryAmenitiesList.map((amenityName, idx) => (
                    <span
                      key={idx}
                      className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg bg-white dark:bg-zinc-900 border border-zinc-200/60 dark:border-zinc-800 text-[10px] font-semibold text-zinc-700 dark:text-zinc-300 shadow-2xs"
                    >
                      {renderAssetIcon(autoDetectAmenityIcon(amenityName), "h-3 w-3 text-violet-500 dark:text-violet-400")}
                      {amenityName}
                    </span>
                  ))}
                </div>
              </div>

              <div className="pt-2 border-t border-zinc-200/40 dark:border-zinc-800/60">
                <span className="text-[10px] font-bold uppercase tracking-wider text-zinc-450 dark:text-zinc-500 block mb-1.5">
                  Cottage Policies & Guidelines
                </span>
                <div className="grid grid-cols-1 gap-1.5">
                  {categoryPoliciesList.map((pol: any) => (
                    <div
                      key={pol.id}
                      className="flex items-center gap-2 p-1.5 px-2.5 rounded-lg bg-white dark:bg-zinc-900 border border-zinc-200/60 dark:border-zinc-800 text-[10px] text-zinc-700 dark:text-zinc-300"
                    >
                      {renderAssetIcon(autoDetectPolicyIcon(pol.title || pol.name || ''), "h-3.5 w-3.5 text-amber-500 shrink-0")}
                      <span className="font-semibold">{pol.title || pol.name}</span>
                    </div>
                  ))}
                </div>
              </div>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div className="grid grid-cols-5 gap-2.5">
                <div className="col-span-3">
                  <label className="block text-xs font-bold uppercase tracking-wider text-zinc-555 dark:text-zinc-400 mb-1.5 font-sans">Check-In Date *</label>
                  <DatePicker
                    value={bookCheckIn}
                    onChange={(val) => {
                      setBookCheckIn(val);
                      handleBookingDateOrCatChange(bookCatId, val, bookCheckOut);
                    }}
                    placeholder="Select check-in date..."
                    required
                  />
                </div>
                <div className="col-span-2">
                  <label className="block text-xs font-bold uppercase tracking-wider text-zinc-555 dark:text-zinc-400 mb-1.5 font-sans">Check-In Time *</label>
                  <input
                    type="time"
                    required
                    value={bookCheckInTime}
                    onChange={(e) => setBookCheckInTime(e.target.value)}
                    className="w-full h-10 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-2.5 py-2 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                  />
                </div>
              </div>

              <div className="grid grid-cols-5 gap-2.5">
                <div className="col-span-3">
                  <label className="block text-xs font-bold uppercase tracking-wider text-zinc-555 dark:text-zinc-400 mb-1.5 font-sans">Check-Out Date *</label>
                  <DatePicker
                    value={bookCheckOut}
                    onChange={(val) => {
                      setBookCheckOut(val);
                      handleBookingDateOrCatChange(bookCatId, bookCheckIn, val);
                    }}
                    placeholder="Select check-out date..."
                    min={bookCheckIn}
                    required
                  />
                </div>
                <div className="col-span-2">
                  <label className="block text-xs font-bold uppercase tracking-wider text-zinc-555 dark:text-zinc-400 mb-1.5 font-sans">Check-Out Time *</label>
                  <input
                    type="time"
                    required
                    value={bookCheckOutTime}
                    onChange={(e) => setBookCheckOutTime(e.target.value)}
                    className="w-full h-10 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-2.5 py-2 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                  />
                </div>
              </div>
            </div>

            {/* Discount & Authorizer Verification Section */}
            <div className="p-3.5 rounded-2xl bg-zinc-50/70 dark:bg-zinc-950/30 border border-zinc-200/80 dark:border-zinc-800 space-y-3">
              <div className="flex items-center justify-between gap-2">
                <span className="text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 flex items-center gap-1.5">
                  <Percent className="h-3.5 w-3.5 text-amber-500" />
                  Discount &amp; Authorizer Verification
                </span>
                {bookGrossTotal > 0 && (
                  <span className="text-[10px] font-bold text-zinc-500 dark:text-zinc-400">
                    Standard Total: UGX {bookGrossTotal.toLocaleString()}
                  </span>
                )}
              </div>

              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-bold uppercase tracking-wider text-zinc-555 dark:text-zinc-400 mb-1.5 font-sans">
                    Discounted Amount (UGX)
                  </label>
                  <div className="relative">
                    <input
                      type="number"
                      min={0}
                      max={bookGrossTotal > 0 ? bookGrossTotal : undefined}
                      placeholder="0"
                      value={bookDiscountAmount}
                      onChange={(e) => {
                        const rawVal = Math.max(0, Number(e.target.value) || 0);
                        const baseGross = bookGrossTotal > 0 ? bookGrossTotal : (bookTotalPaid + bookDiscountAmount);
                        const clamped = baseGross > 0 ? Math.min(rawVal, baseGross) : rawVal;
                        setBookDiscountAmount(clamped);
                        if (baseGross > 0) {
                          setBookGrossTotal(baseGross);
                          setBookTotalPaid(Math.max(0, baseGross - clamped));
                        }
                      }}
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                    />
                    {bookDiscountAmount > 0 && bookGrossTotal > 0 && (
                      <span className="absolute right-2.5 top-1/2 -translate-y-1/2 text-[10px] font-bold px-1.5 py-0.5 rounded-md bg-amber-500/15 text-amber-700 dark:text-amber-300">
                        -{Math.round((bookDiscountAmount / bookGrossTotal) * 100)}%
                      </span>
                    )}
                  </div>
                </div>

                <div>
                  <label className="block text-xs font-bold uppercase tracking-wider text-zinc-555 dark:text-zinc-400 mb-1.5 font-sans">
                    Discounted By {bookDiscountAmount > 0 && '*'}
                  </label>
                  <input
                    type="text"
                    required={bookDiscountAmount > 0}
                    placeholder="Staff member name..."
                    value={bookDiscountedBy}
                    onChange={(e) => setBookDiscountedBy(e.target.value)}
                    className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                  />
                </div>
              </div>

              {bookDiscountAmount > 0 && (
                <div className="space-y-3 pt-1 animate-fade-in">
                  <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    <div>
                      <label className="block text-xs font-bold uppercase tracking-wider text-zinc-555 dark:text-zinc-400 mb-1.5 font-sans">
                        Authorizer to Verify *
                      </label>
                      <select
                        value={bookAuthorizerId}
                        onChange={(e) => {
                          const val = e.target.value;
                          setBookAuthorizerId(val);
                          if (val !== 'custom') {
                            const found = sortedAuthorizers.find(a => String(a.user_id) === val);
                            setBookAuthorizerName(found?.full_name || '');
                          } else {
                            setBookAuthorizerName('');
                          }
                        }}
                        className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold cursor-pointer"
                      >
                        {sortedAuthorizers.map((auth) => (
                          <option key={auth.user_id} value={String(auth.user_id)}>
                            {auth.full_name}{auth.roles && auth.roles.length > 0 ? ` (${auth.roles[0]})` : ''}
                          </option>
                        ))}
                        <option value="custom">+ Enter Authorizer Name Manually</option>
                      </select>
                      {bookAuthorizerId === 'custom' && (
                        <input
                          type="text"
                          required
                          placeholder="Enter authorizer full name..."
                          value={bookAuthorizerName}
                          onChange={(e) => setBookAuthorizerName(e.target.value)}
                          className="mt-2 w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                        />
                      )}
                    </div>

                    <div>
                      <label className="block text-xs font-bold uppercase tracking-wider text-zinc-555 dark:text-zinc-400 mb-1.5 font-sans">
                        Discount Reason / Note
                      </label>
                      <input
                        type="text"
                        placeholder="e.g. Corporate partner rate, VIP guest..."
                        value={bookDiscountReason}
                        onChange={(e) => setBookDiscountReason(e.target.value)}
                        className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                      />
                    </div>
                  </div>

                  <div className="flex items-start gap-2 p-2.5 rounded-xl bg-amber-500/10 border border-amber-500/30 text-amber-800 dark:text-amber-300 text-[11px] font-semibold">
                    <ShieldCheck className="h-4 w-4 shrink-0 mt-0.5" />
                    <span>
                      Saving this reservation will send a verification prompt to{' '}
                      <strong>{bookAuthorizerName || 'the selected authorizer'}</strong> to verify the{' '}
                      <strong>UGX {bookDiscountAmount.toLocaleString()}</strong> discount.
                    </span>
                  </div>
                </div>
              )}
            </div>

            <div className="grid grid-cols-2 gap-4">
              <div>
                <label className="block text-xs font-bold uppercase tracking-wider text-zinc-555 dark:text-zinc-400 mb-1.5 font-sans">Reservation Value (UGX) *</label>
                <input
                  type="number"
                  required
                  min={0}
                  value={bookTotalPaid}
                  onChange={(e) => setBookTotalPaid(Number(e.target.value))}
                  className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 font-semibold"
                />
              </div>
              <div>
                <label className="block text-xs font-bold uppercase tracking-wider text-zinc-555 dark:text-zinc-400 mb-1.5 font-sans">Booking Status *</label>
                <select
                  value={bookStatus}
                  onChange={(e) => setBookStatus(e.target.value as any)}
                  className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-zinc-50 dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-955 dark:focus:border-zinc-700 cursor-pointer font-semibold"
                >
                  <option value="Pending" className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Pending</option>
                  <option value="Confirmed" className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Confirmed (Is_True)</option>
                  <option value="Checked In" className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Check in (is_Occupied)</option>
                  <option value="Checked Out" className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Available (is_Unoccupied / Checked Out)</option>
                  <option value="Cancelled" className="bg-white dark:bg-zinc-900 text-foreground dark:text-zinc-50">Cancelled</option>
                </select>
              </div>
            </div>

            <div className="pt-4 flex items-center justify-end gap-2 border-t border-zinc-150 dark:border-zinc-800 mt-6 bg-white dark:bg-zinc-900">
              <ShadcnButton
                type="button"
                variant="outline"
                onClick={() => setIsBookingDrawerOpen(false)}
                className="rounded-xl px-4 text-xs font-bold border border-zinc-200 dark:border-zinc-800 text-zinc-500 dark:text-zinc-350 hover:bg-zinc-50 dark:hover:bg-zinc-800 dark:bg-zinc-900 cursor-pointer h-10"
              >
                Cancel
              </ShadcnButton>
              <ShadcnButton
                type="submit"
                className="bg-[#0A2540]! text-[#D4AF37]! hover:bg-[#07192C]! border border-[#D4AF37]/30 dark:bg-[#D4AF37]! dark:text-[#0A192F]! dark:hover:bg-[#B89320]! rounded-xl px-5 text-xs font-bold cursor-pointer h-10 shadow-sm"
              >
                Save Reservation
              </ShadcnButton>
            </div>
          </form>

          {/* Modal: Register New Guest Profile (nested in DrawerContent for Radix layer hierarchy) */}
          <RegisterGuestModal
            isOpen={isRegisterGuestModalOpen}
            onClose={() => setIsRegisterGuestModalOpen(false)}
            onGuestCreated={handleGuestCreated}
            initialName={guestSearchTerm}
            existingGuests={allClients}
          />
        </DrawerContent>
      </Drawer>

      {/* -------------------------------------------------------------
          DETAILS SLIDE-OVER DRAWER: Booking Details Summary
          ------------------------------------------------------------- */}
      <Drawer open={isDetailsOpen} onOpenChange={setIsDetailsOpen} direction="right" modal={false}>
        <DrawerContent className="h-full overflow-y-auto w-full sm:max-w-xl md:max-w-2xl bg-card text-card-foreground dark:bg-zinc-900 border-zinc-150 dark:border-zinc-800">
          {selectedBooking && (
            <div className="flex flex-col h-full font-sans bg-white dark:bg-zinc-900">
              <DrawerHeader className="border-b border-zinc-150 dark:border-zinc-800 pb-4 flex justify-between items-center shrink-0 bg-zinc-50/50 dark:bg-zinc-950/40">
                <div>
                  <DrawerTitle className="text-base font-bold text-zinc-900 dark:text-zinc-50">Cottage Occupancy Details</DrawerTitle>
                  <DrawerDescription className="text-xs text-zinc-500 dark:text-zinc-400">
                    Front-desk koordinations for checking in/out.
                  </DrawerDescription>
                </div>
                <button
                  onClick={() => setIsDetailsOpen(false)}
                  className="text-zinc-500 hover:text-foreground dark:hover:text-zinc-200 rounded-lg p-1.5 transition-colors focus:outline-none cursor-pointer"
                >
                  <X className="h-4.5 w-4.5" />
                </button>
              </DrawerHeader>

              <div className="flex-1 overflow-y-auto p-6 space-y-6">
                <div className="flex flex-col items-center text-center space-y-3">
                  <div className="h-16 w-16 rounded-full bg-zinc-100 dark:bg-zinc-850 flex items-center justify-center text-zinc-655 dark:text-zinc-350 shadow-inner">
                    <Bed className="h-8 w-8 text-violet-500 dark:text-violet-400" />
                  </div>
                  <div>
                    <h4 className="text-base font-bold text-zinc-900 dark:text-zinc-100">
                      {selectedBooking.roomUnitNumber ? `Room ${selectedBooking.roomUnitNumber}` : 'Unassigned Room'}
                    </h4>
                    <span className="inline-block px-2.5 py-1 mt-1 rounded-full bg-zinc-100 dark:bg-zinc-800 text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400">
                      {selectedBooking.roomName}
                    </span>
                  </div>
                </div>

                <div className="space-y-5 border-t border-zinc-100/60 dark:border-zinc-800 pt-5">
                  <div className="space-y-2.5">
                    <span className="text-[10px] font-bold uppercase tracking-wider text-zinc-450 dark:text-zinc-450 block">Registered Occupants ({selectedBooking.guests?.length || 1})</span>
                    <div className="space-y-2 max-h-56 overflow-y-auto pr-1">
                      {selectedBooking.guests && selectedBooking.guests.length > 0 ? (
                        selectedBooking.guests.map((g: any, index: number) => {
                          const client = allClients.find(c => String(c.customer_id) === String(g.customer_id)) ||
                            allClients.find(c => c.full_name === g.name);
                          const name = client?.full_name || g.name || `Guest #${g.customer_id}`;
                          const phone = client?.phone_number || g.phone_number || '';
                          const email = client?.email || g.email || '';
                          const nationality = client?.nationality || g.nationality || '';
                          const idDoc = client ? (client.nin || client.passport_number) : (g.nin || g.passport_number);
                          const isChild = g.is_child;

                          return (
                            <div key={index} className="p-3 bg-zinc-50 dark:bg-zinc-950/30 border border-zinc-200/50 dark:border-zinc-800 rounded-2xl space-y-1 text-xs text-left">
                              <div className="flex items-center justify-between font-bold text-zinc-800 dark:text-zinc-150">
                                <span>{name}</span>
                                <span className={`text-[9px] font-extrabold px-1.5 py-0.5 rounded-lg border uppercase tracking-wider shrink-0 ${isChild
                                  ? 'bg-amber-50 dark:bg-amber-950/20 text-amber-700 dark:text-amber-300 border-amber-200 dark:border-amber-900/50'
                                  : 'bg-indigo-50 dark:bg-indigo-950/20 text-indigo-700 dark:text-indigo-300 border-indigo-200 dark:border-indigo-900/50'
                                  }`}>
                                  {isChild ? 'Child' : 'Adult'}
                                </span>
                              </div>
                              {email && <p className="text-[10px] text-zinc-500 dark:text-zinc-400 font-medium">Email: {email}</p>}
                              {phone && <p className="text-[10px] text-zinc-500 dark:text-zinc-400 font-medium">Phone: {phone}</p>}
                              {nationality && <p className="text-[10px] text-zinc-500 dark:text-zinc-400 font-medium">Nationality: {nationality}</p>}
                              {idDoc && <p className="text-[10px] text-zinc-500 dark:text-zinc-450 font-semibold">ID/Passport: {idDoc}</p>}
                            </div>
                          );
                        })
                      ) : (
                        <div className="p-3 bg-zinc-50 dark:bg-zinc-950/30 border border-zinc-200/50 dark:border-zinc-800 rounded-2xl space-y-1 text-xs text-left">
                          <div className="flex items-center justify-between font-bold text-zinc-800 dark:text-zinc-150">
                            <span>{selectedBooking.guestName}</span>
                            <span className="text-[9px] font-extrabold px-1.5 py-0.5 rounded-lg border uppercase tracking-wider bg-indigo-50 dark:bg-indigo-950/20 text-indigo-700 dark:text-indigo-300 border-indigo-200 dark:border-indigo-900/50">
                              Adult
                            </span>
                          </div>
                          {selectedBooking.email && <p className="text-[10px] text-zinc-500 dark:text-zinc-400 font-medium">Email: {selectedBooking.email}</p>}
                        </div>
                      )}
                    </div>
                  </div>

                  <div className="grid grid-cols-2 gap-4 bg-zinc-50/50 dark:bg-zinc-950/30 p-4 border border-zinc-200/50 dark:border-zinc-800 rounded-[18px] text-xs">
                    <div>
                      <span className="text-[10px] font-bold uppercase tracking-wider text-zinc-400 dark:text-zinc-500 block mb-1">Check In</span>
                      <span className="font-semibold text-zinc-900 dark:text-zinc-200 block">
                        {selectedBooking.checkIn}
                        {selectedBooking.checkInTime ? ` at ${selectedBooking.checkInTime}` : ''}
                      </span>
                    </div>
                    <div>
                      <span className="text-[10px] font-bold uppercase tracking-wider text-zinc-400 dark:text-zinc-500 block mb-1">Check Out</span>
                      <span className="font-semibold text-zinc-900 dark:text-zinc-200 block">
                        {selectedBooking.checkOut}
                        {selectedBooking.checkOutTime ? ` at ${selectedBooking.checkOutTime}` : ''}
                      </span>
                    </div>
                  </div>

                  <div className="bg-zinc-50/50 dark:bg-zinc-950/30 p-4 border border-zinc-200/50 dark:border-zinc-800 rounded-[18px] text-xs flex justify-between items-center">
                    <span className="text-[10px] font-bold uppercase tracking-wider text-zinc-400 dark:text-zinc-500 block">Total Rental Value</span>
                    <span className="font-bold text-zinc-900 dark:text-zinc-100 text-xs">
                      UGX {selectedBooking.totalPaid.toLocaleString()}
                    </span>
                  </div>

                  {selectedBooking.discountAmount && selectedBooking.discountAmount > 0 && (
                    <div className="bg-amber-50/60 dark:bg-amber-950/20 p-4 border border-amber-200/80 dark:border-amber-900/50 rounded-[18px] text-xs space-y-2">
                      <div className="flex items-center justify-between">
                        <span className="text-[10px] font-bold uppercase tracking-wider text-amber-700 dark:text-amber-300">
                          Discount &amp; Verification
                        </span>
                        <Badge
                          className={`text-[9px] font-bold px-2 py-0.5 rounded-full border ${
                            selectedBooking.discountVerificationStatus === 'Verified'
                              ? 'bg-emerald-50 dark:bg-emerald-950/30 text-emerald-700 dark:text-emerald-300 border-emerald-200 dark:border-emerald-800'
                              : selectedBooking.discountVerificationStatus === 'Rejected'
                                ? 'bg-red-50 dark:bg-red-950/30 text-red-700 dark:text-red-300 border-red-200 dark:border-red-800'
                                : 'bg-amber-100 dark:bg-amber-950/40 text-amber-800 dark:text-amber-300 border-amber-300 dark:border-amber-800'
                          }`}
                        >
                          {selectedBooking.discountVerificationStatus || 'Pending'}
                        </Badge>
                      </div>
                      <div className="grid grid-cols-2 gap-2">
                        <div>
                          <span className="text-[10px] text-zinc-500 dark:text-zinc-400 block">Discounted Amount</span>
                          <span className="font-bold text-zinc-900 dark:text-zinc-100">
                            UGX {Number(selectedBooking.discountAmount).toLocaleString()}
                          </span>
                        </div>
                        <div>
                          <span className="text-[10px] text-zinc-500 dark:text-zinc-400 block">Discounted By</span>
                          <span className="font-bold text-zinc-900 dark:text-zinc-100">
                            {selectedBooking.discountedBy || 'Staff'}
                          </span>
                        </div>
                        {selectedBooking.discountAuthorizerName && (
                          <div className="col-span-2">
                            <span className="text-[10px] text-zinc-500 dark:text-zinc-400 block">Authorizer</span>
                            <span className="font-bold text-zinc-900 dark:text-zinc-100">
                              {selectedBooking.discountAuthorizerName}
                            </span>
                          </div>
                        )}
                        {selectedBooking.discountReason && (
                          <div className="col-span-2">
                            <span className="text-[10px] text-zinc-500 dark:text-zinc-400 block">Reason</span>
                            <span className="text-zinc-700 dark:text-zinc-300">{selectedBooking.discountReason}</span>
                          </div>
                        )}
                      </div>
                      {selectedBooking.discountVerificationStatus === 'Pending' && (
                        <ShadcnButton
                          type="button"
                          onClick={() => {
                            setVerificationNote('');
                            setPromptVerifyBooking(selectedBooking);
                          }}
                          className="w-full mt-1 h-9 rounded-xl text-xs font-bold bg-amber-600 hover:bg-amber-700 text-white cursor-pointer"
                        >
                          Open Authorizer Verification Prompt
                        </ShadcnButton>
                      )}
                    </div>
                  )}

                  {selectedBooking.ratePlanName && (
                    <div className="bg-zinc-50/50 dark:bg-zinc-950/30 p-4 border border-zinc-200/50 dark:border-zinc-800 rounded-[18px] text-xs space-y-1.5">
                      <div className="flex items-center justify-between">
                        <span className="text-[10px] font-bold uppercase tracking-wider text-zinc-400 dark:text-zinc-500">Captured Rate Plan</span>
                        <span className="font-bold text-violet-600 dark:text-violet-400 text-xs">{selectedBooking.ratePlanName}</span>
                      </div>
                      {selectedBooking.rateInclusions && selectedBooking.rateInclusions.length > 0 && (
                        <div className="flex flex-wrap gap-1 pt-1">
                          {selectedBooking.rateInclusions.map((inc, i) => (
                            <span key={i} className="text-[9px] font-bold px-2 py-0.5 rounded-md bg-emerald-50 dark:bg-emerald-950/30 text-emerald-700 dark:text-emerald-300 border border-emerald-200 dark:border-emerald-900/40">
                              ✓ {inc}
                            </span>
                          ))}
                        </div>
                      )}
                    </div>
                  )}

                  <div className="space-y-1">
                    <span className="text-[10px] font-bold uppercase tracking-wider text-zinc-400 dark:text-zinc-500 block">Current Status</span>
                    <Badge className={`text-[10px] font-bold px-2 py-0.5 rounded-full border ${selectedBooking.status === 'Checked In'
                      ? 'bg-violet-50 dark:bg-violet-950/20 text-violet-700 dark:text-violet-300 border-violet-200 dark:border-violet-900/50'
                      : selectedBooking.status === 'Reserved'
                        ? 'bg-amber-50 dark:bg-amber-950/20 text-amber-700 dark:text-amber-300 border-amber-200 dark:border-amber-900/50'
                        : selectedBooking.status === 'Checked Out'
                          ? 'bg-zinc-100 dark:bg-zinc-800/40 text-zinc-600 dark:text-zinc-350 border-zinc-200 dark:border-zinc-700'
                          : 'bg-red-50 dark:bg-red-950/20 text-red-700 dark:text-red-350 border-red-200 dark:border-red-900/50'
                      }`}>
                      {selectedBooking.status}
                    </Badge>
                  </div>
                </div>
              </div>

              {/* Drawer Footer Actions */}
              <div className="p-6 bg-zinc-50/50 dark:bg-zinc-950/40 border-t border-zinc-100/60 dark:border-zinc-800 flex flex-col gap-2 shrink-0">
                {selectedBooking.status === 'Reserved' && (
                  <>
                    <button
                      onClick={() => {
                        // Quick auto assignment if unassigned
                        let assignedUnitId = selectedBooking.roomUnitId;
                        if (!assignedUnitId) {
                          const openUnit = roomUnits.find(ru => ru.roomCategoryId === selectedBooking.roomId && ru.roomStatus === 'Available');
                          if (openUnit) {
                            assignedUnitId = openUnit.id;
                            updateBooking({
                              ...selectedBooking,
                              roomUnitId: openUnit.id,
                              roomUnitNumber: openUnit.roomNumber,
                              status: 'Checked In'
                            });
                          } else {
                            alert("No available rooms in this category to assign. Please assign a room manually.");
                            return;
                          }
                        } else {
                          updateBookingStatus(selectedBooking.id, 'Checked In');
                        }
                        setIsDetailsOpen(false);
                      }}
                      className="w-full flex items-center justify-center gap-1.5 rounded-full bg-[#0A2540] hover:bg-[#07192C] text-[#D4AF37] border border-[#D4AF37]/30 dark:bg-[#D4AF37] dark:text-[#0A192F] dark:hover:bg-[#B89320] py-3 text-xs font-bold transition-colors cursor-pointer shadow-sm"
                    >
                      <UserCheck className="h-4 w-4" />
                      Check In Guest
                    </button>
                    <button
                      onClick={() => handleCancelBooking(selectedBooking.id)}
                      className="w-full flex items-center justify-center gap-1.5 rounded-full bg-red-50 dark:bg-red-955/20 hover:bg-red-100 dark:hover:bg-red-950/40 border border-red-200 dark:border-red-900/50 text-red-650 dark:text-red-400 py-3 text-xs font-bold transition-colors cursor-pointer shadow-sm"
                    >
                      Cancel Reservation
                    </button>
                  </>
                )}
                {selectedBooking.status === 'Checked In' && (
                  <button
                    onClick={() => {
                      updateBookingStatus(selectedBooking.id, 'Checked Out');
                      setIsDetailsOpen(false);
                    }}
                    className="w-full flex items-center justify-center gap-1.5 rounded-full bg-red-600 hover:bg-red-700 text-white py-3 text-xs font-bold transition-colors cursor-pointer shadow-sm"
                  >
                    <ShieldAlert className="h-4 w-4" />
                    Check Out / Clear Room
                  </button>
                )}
              </div>
            </div>
          )}
        </DrawerContent>
      </Drawer>

      {/* -------------------------------------------------------------
          MODAL: Authorizer Discount Verification Prompt
          ------------------------------------------------------------- */}
      {promptVerifyBooking && (() => {
        const isAuthorizerUser =
          user?.role === 'admin' ||
          user?.role === 'manager' ||
          (promptVerifyBooking.discountAuthorizerId !== undefined &&
            String(promptVerifyBooking.discountAuthorizerId) === String(user?.id)) ||
          !promptVerifyBooking.discountAuthorizerId;

        const discountVal = Number(promptVerifyBooking.discountAmount || 0);
        const standardVal = Number(promptVerifyBooking.totalPaid || 0) + discountVal;

        return (
          <div className="fixed inset-0 z-[120] flex items-center justify-center bg-black/50 p-4 backdrop-blur-xs">
            <Card className="w-full max-w-md bg-white dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800 rounded-3xl p-6 shadow-2xl space-y-4">
              <div className="flex items-start justify-between gap-3">
                <div className="flex items-center gap-3">
                  <div className="h-10 w-10 rounded-xl bg-amber-500/15 text-amber-600 dark:text-amber-400 flex items-center justify-center shrink-0">
                    <ShieldCheck className="h-5 w-5" />
                  </div>
                  <div>
                    <h5 className="font-bold text-sm text-zinc-900 dark:text-zinc-50 uppercase tracking-wider">
                      Discount Verification Prompt
                    </h5>
                    <p className="text-[11px] text-zinc-500 dark:text-zinc-400">
                      Prompt sent to{' '}
                      <strong className="text-zinc-800 dark:text-zinc-200">
                        {promptVerifyBooking.discountAuthorizerName || 'Authorizer'}
                      </strong>{' '}
                      to verify this discount.
                    </p>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => setPromptVerifyBooking(null)}
                  className="text-zinc-400 hover:text-zinc-700 dark:hover:text-zinc-200 p-1.5 rounded-lg cursor-pointer"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>

              <div className="p-4 rounded-2xl bg-zinc-50 dark:bg-zinc-950/40 border border-zinc-200/70 dark:border-zinc-800 space-y-2 text-xs">
                <div className="flex justify-between">
                  <span className="text-zinc-500">Guest &amp; Room</span>
                  <span className="font-bold text-zinc-900 dark:text-zinc-100 text-right">
                    {promptVerifyBooking.guestName} ({promptVerifyBooking.roomName})
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-zinc-500">Stay Dates</span>
                  <span className="font-semibold text-zinc-800 dark:text-zinc-200">
                    {promptVerifyBooking.checkIn} to {promptVerifyBooking.checkOut}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-zinc-500">Standard Rate Total</span>
                  <span className="font-semibold text-zinc-800 dark:text-zinc-200">
                    UGX {standardVal.toLocaleString()}
                  </span>
                </div>
                <div className="flex justify-between">
                  <span className="text-zinc-500">Discounted Amount</span>
                  <span className="font-extrabold text-amber-700 dark:text-amber-300">
                    - UGX {discountVal.toLocaleString()}
                  </span>
                </div>
                <div className="flex justify-between pt-2 border-t border-zinc-200 dark:border-zinc-800">
                  <span className="font-bold text-zinc-700 dark:text-zinc-300">Net Payable Total</span>
                  <span className="font-extrabold text-zinc-900 dark:text-zinc-50">
                    UGX {Number(promptVerifyBooking.totalPaid || 0).toLocaleString()}
                  </span>
                </div>
                <div className="flex justify-between pt-1">
                  <span className="text-zinc-500">Discounted By</span>
                  <span className="font-bold text-zinc-900 dark:text-zinc-100">
                    {promptVerifyBooking.discountedBy || 'Staff'}
                  </span>
                </div>
                {promptVerifyBooking.discountReason && (
                  <div className="pt-1">
                    <span className="text-zinc-500 block">Reason</span>
                    <span className="text-zinc-700 dark:text-zinc-300 font-medium">
                      {promptVerifyBooking.discountReason}
                    </span>
                  </div>
                )}
              </div>

              {isAuthorizerUser ? (
                <>
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Authorizer Verification Note (Optional)
                    </label>
                    <input
                      type="text"
                      placeholder="Optional approval or rejection comment..."
                      value={verificationNote}
                      onChange={(e) => setVerificationNote(e.target.value)}
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                    />
                  </div>

                  <div className="flex flex-wrap items-center justify-end gap-2 pt-2">
                    <ShadcnButton
                      type="button"
                      variant="outline"
                      disabled={isVerifyingDiscount}
                      onClick={() => setPromptVerifyBooking(null)}
                      className="rounded-xl px-3.5 text-xs font-bold h-10 cursor-pointer"
                    >
                      Keep Pending
                    </ShadcnButton>
                    <ShadcnButton
                      type="button"
                      variant="outline"
                      disabled={isVerifyingDiscount}
                      onClick={async () => {
                        setIsVerifyingDiscount(true);
                        try {
                          await verifyBookingDiscount(
                            promptVerifyBooking.id,
                            false,
                            user?.name || promptVerifyBooking.discountAuthorizerName,
                            verificationNote.trim() || undefined
                          );
                          toast.error('Discount rejected and standard rate restored.');
                          setPromptVerifyBooking(null);
                          setIsDetailsOpen(false);
                        } finally {
                          setIsVerifyingDiscount(false);
                        }
                      }}
                      className="rounded-xl px-3.5 text-xs font-bold h-10 border-red-200 dark:border-red-900/50 text-red-600 dark:text-red-400 hover:bg-red-50 dark:hover:bg-red-950/30 cursor-pointer"
                    >
                      Reject
                    </ShadcnButton>
                    <ShadcnButton
                      type="button"
                      disabled={isVerifyingDiscount}
                      onClick={async () => {
                        setIsVerifyingDiscount(true);
                        try {
                          await verifyBookingDiscount(
                            promptVerifyBooking.id,
                            true,
                            user?.name || promptVerifyBooking.discountAuthorizerName,
                            verificationNote.trim() || undefined
                          );
                          toast.success('Discount verified and authorized.');
                          setPromptVerifyBooking(null);
                          setIsDetailsOpen(false);
                        } finally {
                          setIsVerifyingDiscount(false);
                        }
                      }}
                      className="rounded-xl px-4 text-xs font-bold h-10 bg-emerald-600 hover:bg-emerald-700 text-white cursor-pointer"
                    >
                      Verify &amp; Approve
                    </ShadcnButton>
                  </div>
                </>
              ) : (
                <div className="flex justify-end pt-2">
                  <ShadcnButton
                    type="button"
                    onClick={() => setPromptVerifyBooking(null)}
                    className="rounded-xl px-5 text-xs font-bold h-10 bg-primary text-primary-foreground cursor-pointer"
                  >
                    Done (Pending Authorizer)
                  </ShadcnButton>
                </div>
              )}
            </Card>
          </div>
        );
      })()}

      {/* -------------------------------------------------------------
          MODAL: Deletion Confirms
          ------------------------------------------------------------- */}
      {deleteConfirmId && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 p-4 backdrop-blur-xs">
          <Card className="w-full max-w-sm bg-white dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800 rounded-3xl p-6 shadow-2xl animate-scale-up">
            <div className="flex items-center gap-3 text-red-600 mb-4">
              <AlertCircle className="h-6 w-6" />
              <h5 className="font-bold text-sm text-zinc-900 dark:text-zinc-100 uppercase tracking-wider">Confirm Deletion</h5>
            </div>
            <p className="text-xs text-zinc-655 dark:text-zinc-300 mb-6 leading-relaxed">
              Are you sure you want to permanently delete this {deleteConfirmType}? This action is irreversible and will release any associated bookings or rooms.
            </p>
            <div className="flex justify-end gap-2">
              <ShadcnButton
                onClick={() => {
                  setDeleteConfirmId(null);
                  setDeleteConfirmType(null);
                }}
                variant="outline"
                className="rounded-xl px-4 text-xs font-bold border border-zinc-200 dark:border-zinc-800 text-zinc-500 dark:text-zinc-355 hover:bg-zinc-50 dark:hover:bg-zinc-800 dark:bg-zinc-900 cursor-pointer h-10"
              >
                Cancel
              </ShadcnButton>
              <ShadcnButton
                onClick={handleDeleteConfirm}
                className="bg-red-600 hover:bg-red-700 dark:bg-red-700 dark:hover:bg-red-800 text-white rounded-xl px-4 text-xs font-bold cursor-pointer h-10 border-none"
              >
                Delete Permanently
              </ShadcnButton>
            </div>
          </Card>
        </div>
      )}

    </div>
  );
};

export default Rooms;
