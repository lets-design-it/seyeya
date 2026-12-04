import React, { useState, useEffect, useMemo } from 'react';
import {
  Dialog,
  DialogContent,
  DialogTitle,
  DialogDescription,
} from '@/components/ui/dialog';
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu';
import { Button as ShadcnButton } from '@/components/ui/button';
import { DatePicker } from '@/components/ui/date-picker';
import { EventHall, ConferenceFacilityItem } from '@/hooks/useConference';
import { useCurrency } from '@/context/CurrencyContext';
import { useVatRate } from '@/context/VatContext';
import { api, BACKEND_URL } from '@/services/api';
import { toast } from 'sonner';
import {
  ConferenceQuotation,
  QuotationLineItem,
  QuotationDocumentTitle,
  QuotationVatMode,
  HotelBrandInfo,
  DEFAULT_HOTEL_BRAND,
  computeQuotationTotals,
  downloadQuotationPdf,
  downloadQuotationHtml,
  printQuotationDocument,
  buildQuotationShareText,
  generateQuotationPdfBytes,
  generateQuoteNumber,
} from '@/utils/quotationDocument';
import {
  X,
  FileText,
  Printer,
  Download,
  Share2,
  Plus,
  Trash2,
  Eye,
  Edit3,
  Check,
  Copy,
  Mail,
  MessageCircle,
  FileCode,
  User,
  Building2,
  Sparkles,
  Save,
} from 'lucide-react';

export interface ConferenceQuotationModalProps {
  isOpen: boolean;
  onClose: () => void;
  initialQuotation?: ConferenceQuotation | null;
  initialTab?: 'edit' | 'preview';
  halls: EventHall[];
  facilities: ConferenceFacilityItem[];
  customers: Array<{
    customer_id: number;
    full_name: string;
    email?: string | null;
    phone_number?: string | null;
    address?: string | null;
  }>;
  onSaveQuotation?: (quotation: ConferenceQuotation) => void;
}

function addDaysIso(baseIso: string, days: number): string {
  const parsed = new Date(baseIso);
  if (isNaN(parsed.getTime())) {
    const fallback = new Date();
    fallback.setDate(fallback.getDate() + days);
    return fallback.toISOString().split('T')[0];
  }
  parsed.setDate(parsed.getDate() + days);
  return parsed.toISOString().split('T')[0];
}

function createEmptyQuotation(vatRate: number): ConferenceQuotation {
  const today = new Date().toISOString().split('T')[0];
  return {
    id: `quote-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
    quoteNumber: generateQuoteNumber(),
    documentTitle: 'Quotation / Proforma Invoice',
    issueDate: today,
    validUntil: addDaysIso(today, 14),
    recipientName: '',
    recipientEmail: '',
    recipientPhone: '',
    recipientCompany: '',
    recipientAddress: '',
    eventTitle: '',
    hallId: '',
    hallName: '',
    eventDate: today,
    startTime: '08:00',
    endTime: '17:00',
    guestsCount: 50,
    daysCount: 1,
    lineItems: [],
    discountUGX: 0,
    vatMode: 'inclusive',
    vatRate: vatRate || 18,
    amountPaidUGX: 0,
    notes:
      '1. This quotation is valid until the expiry date indicated above.\n2. Booking confirmation requires an advance deposit subject to hall availability.\n3. Please reference the quotation number on all payments and correspondence.',
    createdAt: new Date().toISOString(),
  };
}

interface ModalBodyProps extends Omit<ConferenceQuotationModalProps, 'isOpen'> {
  hotel: HotelBrandInfo;
}

const ConferenceQuotationModalBody: React.FC<ModalBodyProps> = ({
  onClose,
  initialQuotation,
  initialTab = 'edit',
  halls,
  facilities,
  customers,
  onSaveQuotation,
  hotel,
}) => {
  const { formatPrice } = useCurrency();
  const { vatRate } = useVatRate();

  const [activeView, setActiveView] = useState<'edit' | 'preview'>(initialTab);
  const [draft, setDraft] = useState<ConferenceQuotation>(() => {
    if (initialQuotation) {
      return {
        ...initialQuotation,
        lineItems: initialQuotation.lineItems.map((item) => ({ ...item })),
      };
    }
    return createEmptyQuotation(vatRate);
  });
  const [rateTier, setRateTier] = useState<'full_day' | 'half_day' | 'hourly'>('full_day');
  const [selectedCustomerId, setSelectedCustomerId] = useState<string>(() =>
    initialQuotation?.customerId ? String(initialQuotation.customerId) : 'manual'
  );
  const [validationError, setValidationError] = useState<string>('');
  const [copiedSummary, setCopiedSummary] = useState(false);

  const totals = useMemo(() => computeQuotationTotals(draft), [draft]);

  const formatMoney = (amountUGX: number) => formatPrice(amountUGX);

  const updateDraft = <K extends keyof ConferenceQuotation>(
    key: K,
    value: ConferenceQuotation[K]
  ) => {
    setDraft((prev) => ({ ...prev, [key]: value }));
    if (validationError) setValidationError('');
  };

  const handleSelectCustomer = (customerIdVal: string) => {
    setSelectedCustomerId(customerIdVal);
    if (customerIdVal === 'manual') {
      setDraft((prev) => ({
        ...prev,
        customerId: undefined,
      }));
      return;
    }
    const found = customers.find((c) => String(c.customer_id) === customerIdVal);
    if (found) {
      setDraft((prev) => ({
        ...prev,
        customerId: found.customer_id,
        recipientName: found.full_name || prev.recipientName,
        recipientEmail: found.email || '',
        recipientPhone: found.phone_number || '',
        recipientAddress: found.address || '',
      }));
      setValidationError('');
    }
  };

  const getHallRateForTier = (hall: EventHall, tier: 'full_day' | 'half_day' | 'hourly'): number => {
    if (tier === 'hourly') return Number(hall.hourly_rate || hall.basePriceUGX || 0);
    if (tier === 'half_day') return Number(hall.half_day_rate || hall.basePriceUGX || 0);
    return Number(hall.full_day_rate || hall.basePriceUGX || hall.standard_price || 0);
  };

  const getTierLabel = (tier: 'full_day' | 'half_day' | 'hourly'): string => {
    if (tier === 'hourly') return 'Hourly Rate';
    if (tier === 'half_day') return 'Half-Day Rate';
    return 'Full-Day Rate';
  };

  const syncHallLineItem = (
    hallIdVal: string,
    tier: 'full_day' | 'half_day' | 'hourly',
    daysVal: number
  ) => {
    if (!hallIdVal) {
      setDraft((prev) => ({
        ...prev,
        hallId: '',
        hallName: '',
        lineItems: prev.lineItems.filter((item) => item.id !== 'hall-rental'),
      }));
      return;
    }

    const hall = halls.find((h) => String(h.id) === hallIdVal || String(h.hall_id) === hallIdVal);
    if (!hall) return;

    const unitRate = getHallRateForTier(hall, tier);
    const qty = Math.max(1, Number(daysVal) || 1);

    setDraft((prev) => {
      const existingIdx = prev.lineItems.findIndex((item) => item.id === 'hall-rental');
      const hallItem: QuotationLineItem = {
        id: 'hall-rental',
        description: `Venue Hall Rental - ${hall.name}`,
        basis: `${getTierLabel(tier)} (Max ${hall.capacity} guests)`,
        quantity: qty,
        unitPriceUGX: unitRate,
      };
      const nextItems =
        existingIdx >= 0
          ? prev.lineItems.map((item, idx) => (idx === existingIdx ? hallItem : item))
          : [hallItem, ...prev.lineItems];

      return {
        ...prev,
        hallId: String(hall.id),
        hallName: hall.name,
        lineItems: nextItems,
      };
    });
  };

  const handleToggleFacility = (fac: ConferenceFacilityItem) => {
    const itemId = `facility-${fac.id}`;
    const isPerHead =
      fac.pricing_type === 'PER_HEAD' ||
      fac.pricing_type === 'PER_PERSON' ||
      fac.pricing_type === 'HEADCOUNT';

    setDraft((prev) => {
      const exists = prev.lineItems.some((item) => item.id === itemId);
      if (exists) {
        return {
          ...prev,
          lineItems: prev.lineItems.filter((item) => item.id !== itemId),
        };
      }
      const headcount = Math.max(1, Number(prev.guestsCount) || 1);
      const newItem: QuotationLineItem = {
        id: itemId,
        description: fac.name,
        basis: isPerHead ? `Per participant (${fac.category})` : `Fixed fee (${fac.category})`,
        quantity: isPerHead ? headcount : 1,
        unitPriceUGX: Number(fac.price || 0),
      };
      return {
        ...prev,
        lineItems: [...prev.lineItems, newItem],
      };
    });
  };

  const handleGuestsChange = (nextGuests: number) => {
    const safeGuests = Math.max(1, Number(nextGuests) || 1);
    setDraft((prev) => {
      const updatedItems = prev.lineItems.map((item) => {
        if (!item.id.startsWith('facility-')) return item;
        const facId = item.id.replace('facility-', '');
        const fac = facilities.find((f) => String(f.id) === facId);
        const isPerHead =
          fac &&
          (fac.pricing_type === 'PER_HEAD' ||
            fac.pricing_type === 'PER_PERSON' ||
            fac.pricing_type === 'HEADCOUNT');
        return isPerHead ? { ...item, quantity: safeGuests } : item;
      });
      return {
        ...prev,
        guestsCount: safeGuests,
        lineItems: updatedItems,
      };
    });
  };

  const handleAddCustomLineItem = () => {
    const newItem: QuotationLineItem = {
      id: `custom-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
      description: '',
      basis: 'Custom item',
      quantity: 1,
      unitPriceUGX: 0,
    };
    setDraft((prev) => ({
      ...prev,
      lineItems: [...prev.lineItems, newItem],
    }));
  };

  const handleUpdateLineItem = (
    itemId: string,
    patch: Partial<QuotationLineItem>
  ) => {
    setDraft((prev) => ({
      ...prev,
      lineItems: prev.lineItems.map((item) =>
        item.id === itemId ? { ...item, ...patch } : item
      ),
    }));
  };

  const handleRemoveLineItem = (itemId: string) => {
    setDraft((prev) => ({
      ...prev,
      lineItems: prev.lineItems.filter((item) => item.id !== itemId),
    }));
  };

  const validateDraft = (): ConferenceQuotation | null => {
    if (!draft.recipientName.trim()) {
      setValidationError('Please enter the recipient person’s full name.');
      setActiveView('edit');
      return null;
    }

    const cleanItems = draft.lineItems
      .map((item) => ({
        ...item,
        description: item.description.trim(),
        quantity: Math.max(0, Number(item.quantity) || 0),
        unitPriceUGX: Math.max(0, Number(item.unitPriceUGX) || 0),
      }))
      .filter((item) => item.description.length > 0);

    if (cleanItems.length === 0) {
      setValidationError('Please add at least one line item (hall rental, facility, or custom item).');
      setActiveView('edit');
      return null;
    }

    return {
      ...draft,
      recipientName: draft.recipientName.trim(),
      recipientEmail: draft.recipientEmail?.trim() || '',
      recipientPhone: draft.recipientPhone?.trim() || '',
      recipientCompany: draft.recipientCompany?.trim() || '',
      recipientAddress: draft.recipientAddress?.trim() || '',
      eventTitle: draft.eventTitle?.trim() || '',
      lineItems: cleanItems,
    };
  };

  const handleSave = (openPreviewAfter = false): ConferenceQuotation | null => {
    const validated = validateDraft();
    if (!validated) return null;
    onSaveQuotation?.(validated);
    setDraft(validated);
    toast.success(`Quotation ${validated.quoteNumber} saved for ${validated.recipientName}.`);
    if (openPreviewAfter) {
      setActiveView('preview');
    }
    return validated;
  };

  const handlePrint = () => {
    const validated = validateDraft();
    if (!validated) return;
    onSaveQuotation?.(validated);
    printQuotationDocument(validated, hotel, formatMoney);
  };

  const handleDownloadPdf = () => {
    const validated = validateDraft();
    if (!validated) return;
    onSaveQuotation?.(validated);
    downloadQuotationPdf(validated, hotel, formatMoney);
    toast.success(`Downloaded Quotation_${validated.quoteNumber}.pdf`);
  };

  const handleDownloadHtml = () => {
    const validated = validateDraft();
    if (!validated) return;
    onSaveQuotation?.(validated);
    downloadQuotationHtml(validated, hotel, formatMoney);
    toast.success(`Downloaded Quotation_${validated.quoteNumber}.html`);
  };

  const handleCopySummary = async () => {
    const validated = validateDraft();
    if (!validated) return;
    const summary = buildQuotationShareText(validated, hotel, formatMoney);
    try {
      await navigator.clipboard.writeText(summary);
      setCopiedSummary(true);
      toast.success('Quotation summary copied to clipboard.');
      setTimeout(() => setCopiedSummary(false), 2000);
    } catch {
      toast.error('Unable to copy to clipboard.');
    }
  };

  const handleNativeShare = async () => {
    const validated = validateDraft();
    if (!validated) return;
    onSaveQuotation?.(validated);
    const summary = buildQuotationShareText(validated, hotel, formatMoney);

    try {
      const pdfBytes = generateQuotationPdfBytes(validated, hotel, formatMoney);
      const buffer = pdfBytes.buffer.slice(
        pdfBytes.byteOffset,
        pdfBytes.byteOffset + pdfBytes.byteLength
      ) as ArrayBuffer;
      const safeRef = (validated.quoteNumber || 'Quotation').replace(/[^a-zA-Z0-9_-]+/g, '_');
      const file = new File([buffer], `Quotation_${safeRef}.pdf`, { type: 'application/pdf' });

      if (navigator.share && navigator.canShare && navigator.canShare({ files: [file] })) {
        await navigator.share({
          title: `${validated.documentTitle} - ${validated.quoteNumber}`,
          text: summary,
          files: [file],
        });
        return;
      }

      if (navigator.share) {
        await navigator.share({
          title: `${validated.documentTitle} - ${validated.quoteNumber}`,
          text: summary,
        });
        return;
      }
    } catch (err: unknown) {
      if ((err as { name?: string })?.name === 'AbortError') return;
    }

    await handleCopySummary();
  };

  const handleEmailShare = () => {
    const validated = validateDraft();
    if (!validated) return;
    onSaveQuotation?.(validated);
    const subject = encodeURIComponent(
      `${validated.documentTitle} (${validated.quoteNumber}) - ${hotel.hotel_name}`
    );
    const body = encodeURIComponent(buildQuotationShareText(validated, hotel, formatMoney));
    const mailto = `mailto:${encodeURIComponent(validated.recipientEmail || '')}?subject=${subject}&body=${body}`;
    window.open(mailto, '_blank');
  };

  const handleWhatsAppShare = () => {
    const validated = validateDraft();
    if (!validated) return;
    onSaveQuotation?.(validated);
    const text = encodeURIComponent(buildQuotationShareText(validated, hotel, formatMoney));
    const cleanPhone = (validated.recipientPhone || '').replace(/[^\d]/g, '');
    const waUrl = cleanPhone
      ? `https://wa.me/${cleanPhone}?text=${text}`
      : `https://wa.me/?text=${text}`;
    window.open(waUrl, '_blank', 'noopener,noreferrer');
  };

  const hotelAddress = [hotel.physical_address, hotel.city, hotel.country].filter(Boolean).join(', ');
  const hotelContacts = [hotel.phone_number, hotel.email, hotel.website].filter(Boolean).join(' • ');

  return (
    <DialogContent
      showCloseButton={false}
      className="w-full max-w-5xl max-h-[92vh] flex flex-col p-0 overflow-hidden bg-card text-card-foreground dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800 rounded-3xl shadow-2xl gap-0 pointer-events-auto z-[100]"
    >
      {/* Header */}
      <div className="border-b border-zinc-200/70 dark:border-zinc-800 px-6 py-4 bg-zinc-50/80 dark:bg-zinc-950/50 flex flex-wrap items-center justify-between gap-3 shrink-0">
        <div className="flex items-center gap-3">
          <div className="h-10 w-10 rounded-xl bg-amber-500/15 text-[#C5A880] dark:text-amber-400 flex items-center justify-center shrink-0">
            <FileText className="h-5 w-5" />
          </div>
          <div>
            <DialogTitle className="text-sm font-bold uppercase tracking-wider text-zinc-900 dark:text-zinc-50">
              Conference Quotation &amp; Invoice
            </DialogTitle>
            <DialogDescription className="text-xs text-zinc-500 dark:text-zinc-400">
              Create an itemized quotation / proforma invoice for a person to download, print, or share.
            </DialogDescription>
          </div>
        </div>

        <div className="flex items-center gap-2">
          <div className="flex items-center p-1 rounded-xl bg-zinc-200/70 dark:bg-zinc-800 border border-zinc-200 dark:border-zinc-700">
            <button
              type="button"
              onClick={() => setActiveView('edit')}
              className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-bold cursor-pointer transition-all ${
                activeView === 'edit'
                  ? 'bg-white dark:bg-zinc-900 text-zinc-900 dark:text-zinc-50 shadow-xs'
                  : 'text-zinc-600 dark:text-zinc-400 hover:text-zinc-900 dark:hover:text-zinc-200'
              }`}
            >
              <Edit3 className="h-3.5 w-3.5" />
              Edit Details
            </button>
            <button
              type="button"
              onClick={() => {
                if (validateDraft()) setActiveView('preview');
              }}
              className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-bold cursor-pointer transition-all ${
                activeView === 'preview'
                  ? 'bg-white dark:bg-zinc-900 text-zinc-900 dark:text-zinc-50 shadow-xs'
                  : 'text-zinc-600 dark:text-zinc-400 hover:text-zinc-900 dark:hover:text-zinc-200'
              }`}
            >
              <Eye className="h-3.5 w-3.5" />
              Preview &amp; Share
            </button>
          </div>

          <button
            type="button"
            onClick={onClose}
            className="text-zinc-400 hover:text-zinc-700 dark:hover:text-zinc-200 rounded-xl p-2 cursor-pointer hover:bg-zinc-100 dark:hover:bg-zinc-800 transition-colors"
            aria-label="Close modal"
          >
            <X className="h-5 w-5" />
          </button>
        </div>
      </div>

      {/* Body */}
      <div className="flex-1 overflow-y-auto p-6 space-y-5 bg-white dark:bg-zinc-900 text-xs">
        {validationError && (
          <div className="p-3 rounded-xl bg-red-50 dark:bg-red-950/30 border border-red-200 dark:border-red-900/50 text-red-700 dark:text-red-300 font-semibold flex items-center justify-between gap-2">
            <span>{validationError}</span>
            <button
              type="button"
              onClick={() => setValidationError('')}
              className="text-red-500 hover:text-red-700 cursor-pointer"
            >
              <X className="h-4 w-4" />
            </button>
          </div>
        )}

        {activeView === 'edit' ? (
          <div className="space-y-5">
            {/* Top Grid: Person Details & Document Metadata */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
              {/* Recipient (Person) Card */}
              <div className="p-4 rounded-2xl bg-zinc-50/70 dark:bg-zinc-950/30 border border-zinc-200/80 dark:border-zinc-800 space-y-3">
                <div className="flex items-center gap-2">
                  <User className="h-4 w-4 text-[#C5A880]" />
                  <h4 className="text-[11px] font-bold uppercase tracking-wider text-zinc-600 dark:text-zinc-300">
                    Recipient Person / Client
                  </h4>
                </div>

                <div>
                  <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                    Select Existing Guest or Enter Manually
                  </label>
                  <select
                    value={selectedCustomerId}
                    onChange={(e) => handleSelectCustomer(e.target.value)}
                    className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600 cursor-pointer"
                  >
                    <option value="manual">+ Enter Person Details Manually</option>
                    {customers.map((c) => (
                      <option key={c.customer_id} value={String(c.customer_id)}>
                        {c.full_name} ({c.phone_number || c.email || 'No contact'})
                      </option>
                    ))}
                  </select>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Person Full Name *
                    </label>
                    <input
                      type="text"
                      placeholder="e.g. Grace Nakato"
                      value={draft.recipientName}
                      onChange={(e) => updateDraft('recipientName', e.target.value)}
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                    />
                  </div>
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Organisation / Company
                    </label>
                    <input
                      type="text"
                      placeholder="Optional"
                      value={draft.recipientCompany || ''}
                      onChange={(e) => updateDraft('recipientCompany', e.target.value)}
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                    />
                  </div>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Email Address
                    </label>
                    <input
                      type="email"
                      placeholder="person@example.com"
                      value={draft.recipientEmail || ''}
                      onChange={(e) => updateDraft('recipientEmail', e.target.value)}
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                    />
                  </div>
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Phone Number
                    </label>
                    <input
                      type="tel"
                      placeholder="+256 700 000 000"
                      value={draft.recipientPhone || ''}
                      onChange={(e) => updateDraft('recipientPhone', e.target.value)}
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                    />
                  </div>
                </div>

                <div>
                  <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                    Address / Location
                  </label>
                  <input
                    type="text"
                    placeholder="e.g. Kampala, Uganda"
                    value={draft.recipientAddress || ''}
                    onChange={(e) => updateDraft('recipientAddress', e.target.value)}
                    className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                  />
                </div>
              </div>

              {/* Document Info & Venue Schedule Card */}
              <div className="p-4 rounded-2xl bg-zinc-50/70 dark:bg-zinc-950/30 border border-zinc-200/80 dark:border-zinc-800 space-y-3">
                <div className="flex items-center gap-2">
                  <Building2 className="h-4 w-4 text-[#C5A880]" />
                  <h4 className="text-[11px] font-bold uppercase tracking-wider text-zinc-600 dark:text-zinc-300">
                    Quotation Details &amp; Event Schedule
                  </h4>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Document Label
                    </label>
                    <select
                      value={draft.documentTitle}
                      onChange={(e) =>
                        updateDraft('documentTitle', e.target.value as QuotationDocumentTitle)
                      }
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600 cursor-pointer"
                    >
                      <option value="Quotation / Proforma Invoice">Quotation / Proforma Invoice</option>
                      <option value="Quotation">Quotation</option>
                      <option value="Proforma Invoice">Proforma Invoice</option>
                    </select>
                  </div>
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Reference Number
                    </label>
                    <input
                      type="text"
                      value={draft.quoteNumber}
                      onChange={(e) => updateDraft('quoteNumber', e.target.value)}
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-bold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                    />
                  </div>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Issue Date
                    </label>
                    <DatePicker
                      value={draft.issueDate}
                      onChange={(val) => updateDraft('issueDate', val)}
                      placeholder="Issue date"
                    />
                  </div>
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Valid Until
                    </label>
                    <DatePicker
                      value={draft.validUntil}
                      onChange={(val) => updateDraft('validUntil', val)}
                      placeholder="Valid until"
                      min={draft.issueDate}
                    />
                  </div>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Event Title / Purpose
                    </label>
                    <input
                      type="text"
                      placeholder="e.g. Executive Strategy Workshop"
                      value={draft.eventTitle || ''}
                      onChange={(e) => updateDraft('eventTitle', e.target.value)}
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                    />
                  </div>
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Event Date
                    </label>
                    <DatePicker
                      value={draft.eventDate || ''}
                      onChange={(val) => updateDraft('eventDate', val)}
                      placeholder="Select event date..."
                    />
                  </div>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                  <div className="sm:col-span-1">
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Venue Hall
                    </label>
                    <select
                      value={draft.hallId || ''}
                      onChange={(e) => syncHallLineItem(e.target.value, rateTier, draft.daysCount || 1)}
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-2.5 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600 cursor-pointer"
                    >
                      <option value="">Custom / No Hall</option>
                      {halls.map((h) => (
                        <option key={h.id} value={String(h.id)}>
                          {h.name}
                        </option>
                      ))}
                    </select>
                  </div>

                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Rate Tier
                    </label>
                    <select
                      value={rateTier}
                      disabled={!draft.hallId}
                      onChange={(e) => {
                        const nextTier = e.target.value as 'full_day' | 'half_day' | 'hourly';
                        setRateTier(nextTier);
                        if (draft.hallId) {
                          syncHallLineItem(draft.hallId, nextTier, draft.daysCount || 1);
                        }
                      }}
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-2.5 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600 cursor-pointer disabled:opacity-50"
                    >
                      <option value="full_day">Full Day</option>
                      <option value="half_day">Half Day</option>
                      <option value="hourly">Hourly</option>
                    </select>
                  </div>

                  <div className="grid grid-cols-2 gap-2">
                    <div>
                      <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                        Days/Hrs
                      </label>
                      <input
                        type="number"
                        min={1}
                        value={draft.daysCount || 1}
                        onChange={(e) => {
                          const nextDays = Math.max(1, Number(e.target.value) || 1);
                          updateDraft('daysCount', nextDays);
                          if (draft.hallId) {
                            syncHallLineItem(draft.hallId, rateTier, nextDays);
                          }
                        }}
                        className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-2.5 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                      />
                    </div>
                    <div>
                      <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                        Guests
                      </label>
                      <input
                        type="number"
                        min={1}
                        value={draft.guestsCount || 1}
                        onChange={(e) => handleGuestsChange(Number(e.target.value))}
                        className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-2.5 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                      />
                    </div>
                  </div>
                </div>
              </div>
            </div>

            {/* Quick-Add Facilities */}
            {facilities.length > 0 && (
              <div className="p-4 rounded-2xl bg-zinc-50/70 dark:bg-zinc-950/30 border border-zinc-200/80 dark:border-zinc-800 space-y-2.5">
                <div className="flex items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <Sparkles className="h-4 w-4 text-[#C5A880]" />
                    <h4 className="text-[11px] font-bold uppercase tracking-wider text-zinc-600 dark:text-zinc-300">
                      Quick-Add Facilities &amp; Catering Packages
                    </h4>
                  </div>
                  <span className="text-[10px] text-zinc-500 dark:text-zinc-400">
                    Click to include or remove items (per-head items scale with {draft.guestsCount || 1} guests)
                  </span>
                </div>
                <div className="flex flex-wrap gap-2">
                  {facilities
                    .filter((f) => f.is_active !== false)
                    .map((fac) => {
                      const isAdded = draft.lineItems.some(
                        (item) => item.id === `facility-${fac.id}`
                      );
                      const isPerHead =
                        fac.pricing_type === 'PER_HEAD' ||
                        fac.pricing_type === 'PER_PERSON' ||
                        fac.pricing_type === 'HEADCOUNT';
                      return (
                        <button
                          key={fac.id}
                          type="button"
                          onClick={() => handleToggleFacility(fac)}
                          className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl text-[11px] font-bold border transition-all cursor-pointer ${
                            isAdded
                              ? 'bg-[#C5A880]/20 border-[#C5A880] text-zinc-900 dark:text-amber-200'
                              : 'bg-white dark:bg-zinc-900 border-zinc-200 dark:border-zinc-800 text-zinc-600 dark:text-zinc-300 hover:border-zinc-400 dark:hover:border-zinc-600'
                          }`}
                        >
                          {isAdded ? (
                            <Check className="h-3 w-3 text-emerald-600 dark:text-emerald-400" />
                          ) : (
                            <Plus className="h-3 w-3 text-zinc-400" />
                          )}
                          <span>{fac.name}</span>
                          <span className="text-[10px] opacity-75">
                            ({formatPrice(fac.price || 0)}
                            {isPerHead ? '/head' : ''})
                          </span>
                        </button>
                      );
                    })}
                </div>
              </div>
            )}

            {/* Itemized Line Items Table */}
            <div className="p-4 rounded-2xl bg-zinc-50/70 dark:bg-zinc-950/30 border border-zinc-200/80 dark:border-zinc-800 space-y-3">
              <div className="flex items-center justify-between gap-2">
                <h4 className="text-[11px] font-bold uppercase tracking-wider text-zinc-600 dark:text-zinc-300">
                  Quotation Line Items (UGX Base Pricing)
                </h4>
                <ShadcnButton
                  type="button"
                  variant="outline"
                  size="sm"
                  onClick={handleAddCustomLineItem}
                  className="h-8 rounded-xl text-xs font-bold gap-1.5 border-zinc-200 dark:border-zinc-700 cursor-pointer"
                >
                  <Plus className="h-3.5 w-3.5" />
                  Add Custom Item
                </ShadcnButton>
              </div>

              {draft.lineItems.length === 0 ? (
                <div className="p-6 text-center rounded-xl border border-dashed border-zinc-300 dark:border-zinc-700 text-zinc-500 dark:text-zinc-400">
                  No line items yet. Select a venue hall, toggle facilities above, or click &ldquo;Add Custom Item&rdquo;.
                </div>
              ) : (
                <div className="space-y-2">
                  {draft.lineItems.map((item, idx) => {
                    const lineTotal = Math.round(
                      (Number(item.quantity) || 0) * (Number(item.unitPriceUGX) || 0)
                    );
                    return (
                      <div
                        key={item.id}
                        className="grid grid-cols-1 md:grid-cols-12 gap-2 items-center p-2.5 rounded-xl bg-white dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800"
                      >
                        <div className="md:col-span-5">
                          <label className="md:hidden block text-[9px] font-bold uppercase text-zinc-400 mb-0.5">
                            Description #{idx + 1}
                          </label>
                          <input
                            type="text"
                            placeholder="Item description..."
                            value={item.description}
                            onChange={(e) =>
                              handleUpdateLineItem(item.id, { description: e.target.value })
                            }
                            className="w-full rounded-lg border border-zinc-200 dark:border-zinc-800 bg-zinc-50/50 dark:bg-zinc-950 px-2.5 py-1.5 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                          />
                        </div>
                        <div className="md:col-span-2">
                          <label className="md:hidden block text-[9px] font-bold uppercase text-zinc-400 mb-0.5">
                            Note / Basis
                          </label>
                          <input
                            type="text"
                            placeholder="Basis (e.g. Fixed)"
                            value={item.basis || ''}
                            onChange={(e) =>
                              handleUpdateLineItem(item.id, { basis: e.target.value })
                            }
                            className="w-full rounded-lg border border-zinc-200 dark:border-zinc-800 bg-zinc-50/50 dark:bg-zinc-950 px-2.5 py-1.5 text-[11px] font-medium text-zinc-600 dark:text-zinc-300 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                          />
                        </div>
                        <div className="md:col-span-1">
                          <label className="md:hidden block text-[9px] font-bold uppercase text-zinc-400 mb-0.5">
                            Qty
                          </label>
                          <input
                            type="number"
                            min={1}
                            value={item.quantity}
                            onChange={(e) =>
                              handleUpdateLineItem(item.id, {
                                quantity: Math.max(1, Number(e.target.value) || 1),
                              })
                            }
                            className="w-full rounded-lg border border-zinc-200 dark:border-zinc-800 bg-zinc-50/50 dark:bg-zinc-950 px-2 py-1.5 text-xs font-bold text-right text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                          />
                        </div>
                        <div className="md:col-span-2">
                          <label className="md:hidden block text-[9px] font-bold uppercase text-zinc-400 mb-0.5">
                            Unit Price (UGX)
                          </label>
                          <input
                            type="number"
                            min={0}
                            value={item.unitPriceUGX}
                            onChange={(e) =>
                              handleUpdateLineItem(item.id, {
                                unitPriceUGX: Math.max(0, Number(e.target.value) || 0),
                              })
                            }
                            className="w-full rounded-lg border border-zinc-200 dark:border-zinc-800 bg-zinc-50/50 dark:bg-zinc-950 px-2.5 py-1.5 text-xs font-bold text-right text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                          />
                        </div>
                        <div className="md:col-span-2 flex items-center justify-between md:justify-end gap-2">
                          <span className="text-xs font-extrabold text-zinc-900 dark:text-zinc-100 whitespace-nowrap">
                            {formatPrice(lineTotal)}
                          </span>
                          <button
                            type="button"
                            onClick={() => handleRemoveLineItem(item.id)}
                            className="p-1.5 rounded-lg text-zinc-400 hover:text-red-500 hover:bg-red-50 dark:hover:bg-red-950/30 cursor-pointer transition-colors"
                            title="Remove item"
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </button>
                        </div>
                      </div>
                    );
                  })}
                </div>
              )}
            </div>

            {/* Tax, Discount, Notes & Live Summary */}
            <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
              <div className="p-4 rounded-2xl bg-zinc-50/70 dark:bg-zinc-950/30 border border-zinc-200/80 dark:border-zinc-800 space-y-3">
                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      Discount (UGX)
                    </label>
                    <input
                      type="number"
                      min={0}
                      value={draft.discountUGX}
                      onChange={(e) =>
                        updateDraft('discountUGX', Math.max(0, Number(e.target.value) || 0))
                      }
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600"
                    />
                  </div>
                  <div>
                    <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                      VAT Calculation
                    </label>
                    <select
                      value={draft.vatMode}
                      onChange={(e) =>
                        updateDraft('vatMode', e.target.value as QuotationVatMode)
                      }
                      className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-semibold text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600 cursor-pointer"
                    >
                      <option value="inclusive">VAT Included ({draft.vatRate}%)</option>
                      <option value="exclusive">Add VAT (+{draft.vatRate}%)</option>
                      <option value="none">No VAT / Exempt</option>
                    </select>
                  </div>
                </div>

                <div>
                  <label className="block text-[10px] font-bold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 mb-1">
                    Terms &amp; Payment Notes
                  </label>
                  <textarea
                    rows={3}
                    value={draft.notes}
                    onChange={(e) => updateDraft('notes', e.target.value)}
                    placeholder="Validity terms, bank details, deposit instructions..."
                    className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2 text-xs font-medium text-foreground dark:text-zinc-50 outline-hidden focus:border-zinc-900 dark:focus:border-zinc-600 resize-none"
                  />
                </div>
              </div>

              <div className="p-4 rounded-2xl bg-amber-500/10 border border-amber-500/25 dark:bg-amber-950/20 flex flex-col justify-between space-y-3">
                <div className="space-y-2">
                  <h4 className="text-[11px] font-bold uppercase tracking-wider text-zinc-700 dark:text-zinc-300">
                    Quotation Summary
                  </h4>
                  <div className="flex justify-between text-xs text-zinc-600 dark:text-zinc-300">
                    <span>
                      Subtotal{draft.vatMode === 'inclusive' ? ' (Excl. VAT)' : ''}
                    </span>
                    <span className="font-bold">
                      {formatPrice(
                        draft.vatMode === 'inclusive'
                          ? totals.netSubtotalUGX + totals.discountUGX
                          : totals.itemsGrossUGX
                      )}
                    </span>
                  </div>
                  {totals.discountUGX > 0 && (
                    <div className="flex justify-between text-xs text-emerald-700 dark:text-emerald-400">
                      <span>Discount</span>
                      <span className="font-bold">- {formatPrice(totals.discountUGX)}</span>
                    </div>
                  )}
                  {draft.vatMode !== 'none' && draft.vatRate > 0 && (
                    <div className="flex justify-between text-xs text-zinc-600 dark:text-zinc-300">
                      <span>
                        VAT ({draft.vatRate}% {draft.vatMode === 'inclusive' ? 'Included' : 'Added'})
                      </span>
                      <span className="font-bold">{formatPrice(totals.vatAmountUGX)}</span>
                    </div>
                  )}
                </div>

                <div className="pt-3 border-t border-amber-500/25 flex items-baseline justify-between">
                  <span className="text-xs font-bold uppercase tracking-wider text-zinc-700 dark:text-zinc-300">
                    Total Quoted
                  </span>
                  <span className="text-xl font-extrabold text-[#B59264] dark:text-amber-400">
                    {formatPrice(totals.grandTotalUGX)}
                  </span>
                </div>
              </div>
            </div>
          </div>
        ) : (
          /* A4 Printable Quotation Preview */
          <div className="max-w-3xl mx-auto bg-white text-slate-900 border border-slate-200 rounded-2xl shadow-md overflow-hidden">
            {/* Header Band */}
            <div className="bg-[#0A192F] text-white px-7 py-6 border-b-4 border-[#C5A880] flex flex-col sm:flex-row sm:items-start justify-between gap-4">
              <div className="flex items-center gap-3.5">
                {hotel.logo_url && (
                  <img
                    src={hotel.logo_url}
                    alt={hotel.hotel_name}
                    className="h-12 w-12 rounded-xl object-contain bg-white p-1 shrink-0"
                  />
                )}
                <div>
                  <h2 className="text-lg font-extrabold tracking-tight text-white">
                    {hotel.hotel_name}
                  </h2>
                  {hotelAddress && (
                    <p className="text-[11px] text-slate-300 mt-0.5">{hotelAddress}</p>
                  )}
                  {hotelContacts && (
                    <p className="text-[11px] text-slate-300">{hotelContacts}</p>
                  )}
                </div>
              </div>

              <div className="sm:text-right shrink-0">
                <span className="inline-block bg-[#C5A880] text-[#0A192F] text-[10px] font-extrabold uppercase tracking-wider px-2.5 py-1 rounded-md mb-1.5">
                  {draft.documentTitle}
                </span>
                <p className="text-base font-extrabold text-white">{draft.quoteNumber}</p>
                <p className="text-[11px] text-slate-300">Issued: {draft.issueDate}</p>
                <p className="text-[11px] text-slate-300">Valid Until: {draft.validUntil}</p>
              </div>
            </div>

            <div className="p-7 space-y-6">
              {/* Recipient & Event Info Cards */}
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div className="p-4 rounded-xl bg-slate-50 border border-slate-200 space-y-1">
                  <p className="text-[10px] font-extrabold uppercase tracking-wider text-slate-500">
                    Prepared For
                  </p>
                  <p className="text-sm font-bold text-slate-900">{draft.recipientName}</p>
                  {draft.recipientCompany && (
                    <p className="text-[11px] text-slate-600">
                      <span className="font-semibold">Organisation:</span> {draft.recipientCompany}
                    </p>
                  )}
                  {draft.recipientEmail && (
                    <p className="text-[11px] text-slate-600">
                      <span className="font-semibold">Email:</span> {draft.recipientEmail}
                    </p>
                  )}
                  {draft.recipientPhone && (
                    <p className="text-[11px] text-slate-600">
                      <span className="font-semibold">Phone:</span> {draft.recipientPhone}
                    </p>
                  )}
                  {draft.recipientAddress && (
                    <p className="text-[11px] text-slate-600">
                      <span className="font-semibold">Address:</span> {draft.recipientAddress}
                    </p>
                  )}
                </div>

                <div className="p-4 rounded-xl bg-slate-50 border border-slate-200 space-y-1">
                  <p className="text-[10px] font-extrabold uppercase tracking-wider text-slate-500">
                    Event &amp; Venue Summary
                  </p>
                  <p className="text-sm font-bold text-slate-900">
                    {draft.eventTitle || draft.hallName || 'Custom Conference Quotation'}
                  </p>
                  {draft.hallName && (
                    <p className="text-[11px] text-slate-600">
                      <span className="font-semibold">Venue Hall:</span> {draft.hallName}
                    </p>
                  )}
                  {draft.eventDate && (
                    <p className="text-[11px] text-slate-600">
                      <span className="font-semibold">Event Date:</span> {draft.eventDate}
                      {draft.daysCount && draft.daysCount > 1 ? ` (${draft.daysCount} Days)` : ''}
                    </p>
                  )}
                  {(draft.startTime || draft.endTime) && (
                    <p className="text-[11px] text-slate-600">
                      <span className="font-semibold">Schedule:</span> {draft.startTime || '08:00'} -{' '}
                      {draft.endTime || '17:00'}
                    </p>
                  )}
                  {draft.guestsCount && (
                    <p className="text-[11px] text-slate-600">
                      <span className="font-semibold">Expected Guests:</span> {draft.guestsCount}{' '}
                      Participants
                    </p>
                  )}
                </div>
              </div>

              {/* Line Items Table */}
              <div className="overflow-x-auto">
                <table className="w-full border-collapse text-xs">
                  <thead>
                    <tr className="bg-slate-100 border-y border-slate-200 text-slate-700 text-[10px] font-extrabold uppercase tracking-wider">
                      <th className="py-2.5 px-3 text-left w-10">#</th>
                      <th className="py-2.5 px-3 text-left">Description</th>
                      <th className="py-2.5 px-3 text-right w-16">Qty</th>
                      <th className="py-2.5 px-3 text-right w-32">Unit Price</th>
                      <th className="py-2.5 px-3 text-right w-32">Total</th>
                    </tr>
                  </thead>
                  <tbody>
                    {draft.lineItems.map((item, idx) => {
                      const lineTotal = Math.round(
                        (Number(item.quantity) || 0) * (Number(item.unitPriceUGX) || 0)
                      );
                      return (
                        <tr
                          key={item.id}
                          className={`border-b border-slate-200 ${idx % 2 === 1 ? 'bg-slate-50/60' : 'bg-white'}`}
                        >
                          <td className="py-2.5 px-3 font-bold text-slate-500 align-top">
                            {idx + 1}
                          </td>
                          <td className="py-2.5 px-3 align-top">
                            <div className="font-semibold text-slate-900">{item.description}</div>
                            {item.basis && (
                              <div className="text-[10px] text-slate-500 mt-0.5">{item.basis}</div>
                            )}
                          </td>
                          <td className="py-2.5 px-3 text-right align-top font-medium">
                            {item.quantity}
                          </td>
                          <td className="py-2.5 px-3 text-right align-top whitespace-nowrap">
                            {formatPrice(item.unitPriceUGX)}
                          </td>
                          <td className="py-2.5 px-3 text-right align-top font-bold text-slate-900 whitespace-nowrap">
                            {formatPrice(lineTotal)}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>

              {/* Terms & Totals */}
              <div className="grid grid-cols-1 sm:grid-cols-12 gap-5 items-start">
                <div className="sm:col-span-7 p-4 rounded-xl bg-slate-50 border border-slate-200 space-y-1.5">
                  <p className="text-[10px] font-extrabold uppercase tracking-wider text-slate-500">
                    Terms &amp; Notes
                  </p>
                  <p className="text-[11px] text-slate-600 whitespace-pre-wrap leading-relaxed">
                    {draft.notes}
                  </p>
                </div>

                <div className="sm:col-span-5 p-4 rounded-xl border border-slate-200 space-y-2 bg-white">
                  <div className="flex justify-between text-xs text-slate-600">
                    <span>Subtotal{draft.vatMode === 'inclusive' ? ' (Excl. VAT)' : ''}</span>
                    <span className="font-semibold">
                      {formatPrice(
                        draft.vatMode === 'inclusive'
                          ? totals.netSubtotalUGX + totals.discountUGX
                          : totals.itemsGrossUGX
                      )}
                    </span>
                  </div>
                  {totals.discountUGX > 0 && (
                    <div className="flex justify-between text-xs text-emerald-700">
                      <span>Discount</span>
                      <span className="font-semibold">- {formatPrice(totals.discountUGX)}</span>
                    </div>
                  )}
                  {draft.vatMode !== 'none' && draft.vatRate > 0 && (
                    <div className="flex justify-between text-xs text-slate-600">
                      <span>
                        VAT ({draft.vatRate}% {draft.vatMode === 'inclusive' ? 'Included' : 'Added'})
                      </span>
                      <span className="font-semibold">{formatPrice(totals.vatAmountUGX)}</span>
                    </div>
                  )}
                  <div className="pt-2 border-t-2 border-[#0A192F] flex justify-between items-baseline text-sm font-extrabold text-[#0A192F]">
                    <span>Total Quoted</span>
                    <span>{formatPrice(totals.grandTotalUGX)}</span>
                  </div>
                  {totals.amountPaidUGX > 0 && (
                    <>
                      <div className="flex justify-between text-xs font-semibold text-emerald-600">
                        <span>Amount Paid</span>
                        <span>- {formatPrice(totals.amountPaidUGX)}</span>
                      </div>
                      <div className="flex justify-between text-xs font-extrabold text-red-600">
                        <span>Balance Due</span>
                        <span>{formatPrice(totals.balanceDueUGX)}</span>
                      </div>
                    </>
                  )}
                </div>
              </div>

              <div className="pt-4 border-t border-dashed border-slate-300 flex flex-wrap items-center justify-between gap-2 text-[10px] text-slate-500">
                <span>
                  Quotation / Proforma Invoice valid until {draft.validUntil}.
                </span>
                <span>Generated by {hotel.hotel_name}</span>
              </div>
            </div>
          </div>
        )}
      </div>

      {/* Footer Actions */}
      <div className="border-t border-zinc-200/70 dark:border-zinc-800 px-6 py-4 bg-zinc-50/80 dark:bg-zinc-950/50 flex flex-wrap items-center justify-between gap-3 shrink-0">
        <div className="flex items-center gap-2">
          <ShadcnButton
            type="button"
            variant="outline"
            onClick={onClose}
            className="rounded-xl px-4 text-xs font-bold border-zinc-200 dark:border-zinc-800 text-zinc-600 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-zinc-800 cursor-pointer h-10"
          >
            Close
          </ShadcnButton>
          {activeView === 'edit' && (
            <ShadcnButton
              type="button"
              variant="outline"
              onClick={() => handleSave(true)}
              className="rounded-xl px-4 text-xs font-bold border-amber-500/40 text-[#9b7a4f] dark:text-amber-300 hover:bg-amber-500/10 cursor-pointer h-10 flex items-center gap-1.5"
            >
              <Eye className="h-4 w-4" />
              Save &amp; Preview
            </ShadcnButton>
          )}
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <ShadcnButton
            type="button"
            variant="outline"
            onClick={() => handleSave(false)}
            className="rounded-xl px-4 text-xs font-bold border-zinc-200 dark:border-zinc-700 cursor-pointer h-10 flex items-center gap-1.5"
          >
            <Save className="h-4 w-4" />
            Save Quote
          </ShadcnButton>

          <ShadcnButton
            type="button"
            variant="outline"
            onClick={handlePrint}
            className="rounded-xl px-4 text-xs font-bold border-zinc-200 dark:border-zinc-700 cursor-pointer h-10 flex items-center gap-1.5"
          >
            <Printer className="h-4 w-4" />
            Print
          </ShadcnButton>

          <ShadcnButton
            type="button"
            onClick={handleDownloadPdf}
            className="rounded-xl px-4 text-xs font-bold bg-[#0A192F] hover:bg-[#13294b] text-white cursor-pointer h-10 flex items-center gap-1.5 shadow-sm"
          >
            <Download className="h-4 w-4" />
            Download PDF
          </ShadcnButton>

          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <ShadcnButton
                type="button"
                className="rounded-xl px-4 text-xs font-extrabold bg-[#C5A880] hover:bg-[#b3976f] text-[#0A192F] cursor-pointer h-10 flex items-center gap-1.5 shadow-sm"
              >
                <Share2 className="h-4 w-4" />
                Share
              </ShadcnButton>
            </DropdownMenuTrigger>
            <DropdownMenuContent
              align="end"
              className="w-52 bg-white dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800 rounded-xl p-1.5 z-[160] shadow-xl"
            >
              <DropdownMenuItem
                onClick={handleNativeShare}
                className="text-xs font-semibold rounded-lg px-2.5 py-2 cursor-pointer flex items-center gap-2"
              >
                <Share2 className="h-3.5 w-3.5 text-violet-600 dark:text-violet-400" />
                Share PDF / Device Sheet
              </DropdownMenuItem>
              <DropdownMenuItem
                onClick={handleCopySummary}
                className="text-xs font-semibold rounded-lg px-2.5 py-2 cursor-pointer flex items-center gap-2"
              >
                {copiedSummary ? (
                  <Check className="h-3.5 w-3.5 text-emerald-600" />
                ) : (
                  <Copy className="h-3.5 w-3.5 text-zinc-500" />
                )}
                Copy Quotation Summary
              </DropdownMenuItem>
              <DropdownMenuItem
                onClick={handleEmailShare}
                className="text-xs font-semibold rounded-lg px-2.5 py-2 cursor-pointer flex items-center gap-2"
              >
                <Mail className="h-3.5 w-3.5 text-blue-600 dark:text-blue-400" />
                Send via Email
              </DropdownMenuItem>
              <DropdownMenuItem
                onClick={handleWhatsAppShare}
                className="text-xs font-semibold rounded-lg px-2.5 py-2 cursor-pointer flex items-center gap-2"
              >
                <MessageCircle className="h-3.5 w-3.5 text-emerald-600 dark:text-emerald-400" />
                Share via WhatsApp
              </DropdownMenuItem>
              <DropdownMenuItem
                onClick={handleDownloadHtml}
                className="text-xs font-semibold rounded-lg px-2.5 py-2 cursor-pointer flex items-center gap-2"
              >
                <FileCode className="h-3.5 w-3.5 text-amber-600 dark:text-amber-400" />
                Download HTML Copy
              </DropdownMenuItem>
            </DropdownMenuContent>
          </DropdownMenu>
        </div>
      </div>
    </DialogContent>
  );
};

export const ConferenceQuotationModal: React.FC<ConferenceQuotationModalProps> = ({
  isOpen,
  onClose,
  initialQuotation,
  initialTab = 'edit',
  halls,
  facilities,
  customers,
  onSaveQuotation,
}) => {
  const [hotel, setHotel] = useState<HotelBrandInfo>(DEFAULT_HOTEL_BRAND);

  useEffect(() => {
    let mounted = true;
    api
      .get('/hotel-details')
      .then((res) => {
        const d = res.data?.data || res.data;
        if (!mounted || !d || !d.hotel_name) return;
        const rawLogo = d.logo_url || '';
        const resolvedLogo =
          rawLogo && rawLogo.startsWith('/') ? `${BACKEND_URL}${rawLogo}` : rawLogo;
        setHotel({
          hotel_name: d.hotel_name || DEFAULT_HOTEL_BRAND.hotel_name,
          phone_number: d.phone_number || DEFAULT_HOTEL_BRAND.phone_number,
          alternative_phone_number: d.alternative_phone_number,
          email: d.email || DEFAULT_HOTEL_BRAND.email,
          website: d.website,
          physical_address: d.physical_address || DEFAULT_HOTEL_BRAND.physical_address,
          city: d.city || DEFAULT_HOTEL_BRAND.city,
          country: d.country || DEFAULT_HOTEL_BRAND.country,
          logo_url: resolvedLogo || undefined,
        });
      })
      .catch(() => {
        // Fallback to default brand info
      });
    return () => {
      mounted = false;
    };
  }, []);

  if (!isOpen) return null;

  return (
    <Dialog open={isOpen} onOpenChange={(open) => !open && onClose()}>
      <ConferenceQuotationModalBody
        key={`${initialQuotation?.id || 'new'}-${initialTab}`}
        onClose={onClose}
        initialQuotation={initialQuotation}
        initialTab={initialTab}
        halls={halls}
        facilities={facilities}
        customers={customers}
        onSaveQuotation={onSaveQuotation}
        hotel={hotel}
      />
    </Dialog>
  );
};

export default ConferenceQuotationModal;
