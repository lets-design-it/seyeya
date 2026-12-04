export interface QuotationLineItem {
  id: string;
  description: string;
  basis?: string;
  quantity: number;
  unitPriceUGX: number;
}

export type QuotationDocumentTitle =
  | 'Quotation / Proforma Invoice'
  | 'Quotation'
  | 'Proforma Invoice';

export type QuotationVatMode = 'inclusive' | 'exclusive' | 'none';

export interface ConferenceQuotation {
  id: string;
  quoteNumber: string;
  documentTitle: QuotationDocumentTitle;
  issueDate: string;
  validUntil: string;
  customerId?: number;
  recipientName: string;
  recipientEmail?: string;
  recipientPhone?: string;
  recipientCompany?: string;
  recipientAddress?: string;
  eventTitle?: string;
  hallId?: string;
  hallName?: string;
  eventDate?: string;
  startTime?: string;
  endTime?: string;
  guestsCount?: number;
  daysCount?: number;
  lineItems: QuotationLineItem[];
  discountUGX: number;
  vatMode: QuotationVatMode;
  vatRate: number;
  amountPaidUGX?: number;
  notes: string;
  createdAt: string;
  sourceReservationId?: string;
}

export interface HotelBrandInfo {
  hotel_name: string;
  phone_number?: string;
  alternative_phone_number?: string;
  email?: string;
  website?: string;
  physical_address?: string;
  city?: string;
  country?: string;
  logo_url?: string;
}

export const DEFAULT_HOTEL_BRAND: HotelBrandInfo = {
  hotel_name: 'Seyeya Hotel & Conference Centre',
  phone_number: '+256 700 000 000',
  email: 'conferences@seyeya.com',
  physical_address: 'Riverfront Avenue',
  city: 'Jinja',
  country: 'Uganda',
};

export function generateQuoteNumber(): string {
  const year = new Date().getFullYear();
  const suffix = String(Math.floor(1000 + Math.random() * 9000));
  return `QT-${year}-${suffix}`;
}

export interface QuotationTotals {
  itemsGrossUGX: number;
  discountUGX: number;
  discountedBaseUGX: number;
  netSubtotalUGX: number;
  vatAmountUGX: number;
  grandTotalUGX: number;
  amountPaidUGX: number;
  balanceDueUGX: number;
}

export function computeQuotationTotals(q: Pick<ConferenceQuotation, 'lineItems' | 'discountUGX' | 'vatMode' | 'vatRate' | 'amountPaidUGX'>): QuotationTotals {
  const itemsGrossUGX = q.lineItems.reduce((sum, item) => {
    const qty = Math.max(0, Number(item.quantity) || 0);
    const unit = Math.max(0, Number(item.unitPriceUGX) || 0);
    return sum + Math.round(qty * unit);
  }, 0);

  const discountUGX = Math.min(itemsGrossUGX, Math.max(0, Math.round(Number(q.discountUGX) || 0)));
  const discountedBaseUGX = Math.max(0, itemsGrossUGX - discountUGX);
  const vatPct = Math.max(0, Number(q.vatRate) || 0);

  let netSubtotalUGX = discountedBaseUGX;
  let vatAmountUGX = 0;
  let grandTotalUGX = discountedBaseUGX;

  if (q.vatMode === 'inclusive' && vatPct > 0) {
    vatAmountUGX = Math.round(discountedBaseUGX * (vatPct / (100 + vatPct)));
    netSubtotalUGX = discountedBaseUGX - vatAmountUGX;
    grandTotalUGX = discountedBaseUGX;
  } else if (q.vatMode === 'exclusive' && vatPct > 0) {
    netSubtotalUGX = discountedBaseUGX;
    vatAmountUGX = Math.round(discountedBaseUGX * (vatPct / 100));
    grandTotalUGX = discountedBaseUGX + vatAmountUGX;
  }

  const amountPaidUGX = Math.max(0, Math.round(Number(q.amountPaidUGX) || 0));
  const balanceDueUGX = Math.max(0, grandTotalUGX - amountPaidUGX);

  return {
    itemsGrossUGX,
    discountUGX,
    discountedBaseUGX,
    netSubtotalUGX,
    vatAmountUGX,
    grandTotalUGX,
    amountPaidUGX,
    balanceDueUGX,
  };
}

function escapeHtml(raw: string | undefined | null): string {
  if (!raw) return '';
  return raw
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export function buildQuotationHtml(
  quotation: ConferenceQuotation,
  hotel: HotelBrandInfo,
  formatMoney: (amountUGX: number) => string
): string {
  const totals = computeQuotationTotals(quotation);
  const hotelAddress = [hotel.physical_address, hotel.city, hotel.country].filter(Boolean).join(', ');
  const hotelContacts = [hotel.phone_number, hotel.email, hotel.website].filter(Boolean).join(' • ');

  const rowsHtml = quotation.lineItems.length > 0
    ? quotation.lineItems
        .map((item, idx) => {
          const lineTotal = Math.round((Number(item.quantity) || 0) * (Number(item.unitPriceUGX) || 0));
          return `
            <tr>
              <td class="col-num">${idx + 1}</td>
              <td class="col-desc">
                <div class="item-title">${escapeHtml(item.description)}</div>
                ${item.basis ? `<div class="item-basis">${escapeHtml(item.basis)}</div>` : ''}
              </td>
              <td class="col-qty">${Number(item.quantity) || 0}</td>
              <td class="col-money">${escapeHtml(formatMoney(Number(item.unitPriceUGX) || 0))}</td>
              <td class="col-money col-total">${escapeHtml(formatMoney(lineTotal))}</td>
            </tr>
          `;
        })
        .join('')
    : `
      <tr>
        <td colspan="5" style="text-align:center; padding: 24px; color: #64748b;">No line items added.</td>
      </tr>
    `;

  const hasEventBlock = Boolean(
    quotation.eventTitle || quotation.hallName || quotation.eventDate || quotation.guestsCount
  );

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>${escapeHtml(quotation.documentTitle)} - ${escapeHtml(quotation.quoteNumber)}</title>
  <style>
    @page { size: A4; margin: 14mm; }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      padding: 24px;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
      color: #0f172a;
      background: #f8fafc;
      font-size: 12px;
      line-height: 1.5;
    }
    .sheet {
      max-width: 800px;
      margin: 0 auto;
      background: #ffffff;
      border: 1px solid #e2e8f0;
      border-radius: 12px;
      overflow: hidden;
      box-shadow: 0 8px 30px rgba(15, 23, 42, 0.06);
    }
    .header-band {
      background: #0a192f;
      color: #ffffff;
      padding: 28px 32px;
      display: flex;
      justify-content: space-between;
      align-items: flex-start;
      gap: 24px;
      border-bottom: 4px solid #c5a880;
    }
    .brand {
      display: flex;
      align-items: center;
      gap: 14px;
    }
    .brand-logo {
      height: 52px;
      width: 52px;
      border-radius: 10px;
      object-fit: contain;
      background: #ffffff;
      padding: 4px;
    }
    .brand-name {
      font-size: 19px;
      font-weight: 800;
      letter-spacing: -0.02em;
      margin: 0 0 4px;
      color: #ffffff;
    }
    .brand-meta {
      font-size: 11px;
      color: #cbd5e1;
      margin: 0;
    }
    .doc-meta {
      text-align: right;
      flex-shrink: 0;
    }
    .doc-badge {
      display: inline-block;
      background: #c5a880;
      color: #0a192f;
      font-size: 10px;
      font-weight: 800;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      padding: 4px 10px;
      border-radius: 6px;
      margin-bottom: 8px;
    }
    .doc-number {
      font-size: 16px;
      font-weight: 800;
      color: #ffffff;
      margin: 0 0 4px;
    }
    .doc-dates {
      font-size: 11px;
      color: #cbd5e1;
      margin: 0;
    }
    .content {
      padding: 28px 32px;
    }
    .info-grid {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 18px;
      margin-bottom: 24px;
    }
    .info-card {
      background: #f8fafc;
      border: 1px solid #e2e8f0;
      border-radius: 10px;
      padding: 14px 16px;
    }
    .info-label {
      font-size: 10px;
      font-weight: 800;
      text-transform: uppercase;
      letter-spacing: 0.08em;
      color: #64748b;
      margin: 0 0 6px;
    }
    .info-primary {
      font-size: 14px;
      font-weight: 700;
      color: #0f172a;
      margin: 0 0 4px;
    }
    .info-line {
      font-size: 11px;
      color: #475569;
      margin: 2px 0;
    }
    table {
      width: 100%;
      border-collapse: collapse;
      margin-bottom: 20px;
    }
    thead th {
      background: #f1f5f9;
      color: #334155;
      font-size: 10px;
      font-weight: 800;
      text-transform: uppercase;
      letter-spacing: 0.06em;
      padding: 10px 12px;
      text-align: left;
      border-top: 1px solid #e2e8f0;
      border-bottom: 1px solid #cbd5e1;
    }
    tbody td {
      padding: 11px 12px;
      border-bottom: 1px solid #e2e8f0;
      vertical-align: top;
    }
    tbody tr:nth-child(even) {
      background: #fafafa;
    }
    .col-num { width: 38px; color: #64748b; font-weight: 700; }
    .col-qty, thead th.col-qty { width: 70px; text-align: right; }
    .col-money, thead th.col-money { width: 135px; text-align: right; white-space: nowrap; }
    .col-total { font-weight: 700; color: #0f172a; }
    .item-title { font-weight: 600; color: #0f172a; }
    .item-basis { font-size: 10px; color: #64748b; margin-top: 2px; }
    .bottom-grid {
      display: grid;
      grid-template-columns: 1.2fr 1fr;
      gap: 24px;
      align-items: start;
      margin-top: 8px;
    }
    .notes-box {
      background: #f8fafc;
      border: 1px solid #e2e8f0;
      border-radius: 10px;
      padding: 14px 16px;
    }
    .notes-text {
      font-size: 11px;
      color: #475569;
      white-space: pre-wrap;
      margin: 0;
    }
    .totals-box {
      border: 1px solid #e2e8f0;
      border-radius: 10px;
      padding: 14px 16px;
      background: #ffffff;
    }
    .total-row {
      display: flex;
      justify-content: space-between;
      align-items: center;
      padding: 5px 0;
      font-size: 12px;
      color: #475569;
    }
    .total-row.grand {
      margin-top: 8px;
      padding-top: 10px;
      border-top: 2px solid #0a192f;
      font-size: 15px;
      font-weight: 800;
      color: #0a192f;
    }
    .total-row.paid {
      color: #059669;
      font-weight: 600;
    }
    .total-row.balance {
      font-weight: 800;
      color: #b91c1c;
    }
    .footer {
      margin-top: 28px;
      padding-top: 16px;
      border-top: 1px dashed #cbd5e1;
      display: flex;
      justify-content: space-between;
      align-items: center;
      font-size: 10px;
      color: #64748b;
    }
    @media print {
      body { background: #ffffff; padding: 0; }
      .sheet { border: none; box-shadow: none; border-radius: 0; max-width: 100%; }
    }
  </style>
</head>
<body>
  <div class="sheet">
    <div class="header-band">
      <div class="brand">
        ${hotel.logo_url ? `<img src="${escapeHtml(hotel.logo_url)}" alt="${escapeHtml(hotel.hotel_name)}" class="brand-logo" />` : ''}
        <div>
          <h1 class="brand-name">${escapeHtml(hotel.hotel_name)}</h1>
          ${hotelAddress ? `<p class="brand-meta">${escapeHtml(hotelAddress)}</p>` : ''}
          ${hotelContacts ? `<p class="brand-meta">${escapeHtml(hotelContacts)}</p>` : ''}
        </div>
      </div>
      <div class="doc-meta">
        <div class="doc-badge">${escapeHtml(quotation.documentTitle)}</div>
        <p class="doc-number">${escapeHtml(quotation.quoteNumber)}</p>
        <p class="doc-dates">Issued: ${escapeHtml(quotation.issueDate)}</p>
        <p class="doc-dates">Valid Until: ${escapeHtml(quotation.validUntil)}</p>
      </div>
    </div>

    <div class="content">
      <div class="info-grid">
        <div class="info-card">
          <p class="info-label">Prepared For</p>
          <p class="info-primary">${escapeHtml(quotation.recipientName)}</p>
          ${quotation.recipientCompany ? `<p class="info-line"><strong>Organisation:</strong> ${escapeHtml(quotation.recipientCompany)}</p>` : ''}
          ${quotation.recipientEmail ? `<p class="info-line"><strong>Email:</strong> ${escapeHtml(quotation.recipientEmail)}</p>` : ''}
          ${quotation.recipientPhone ? `<p class="info-line"><strong>Phone:</strong> ${escapeHtml(quotation.recipientPhone)}</p>` : ''}
          ${quotation.recipientAddress ? `<p class="info-line"><strong>Address:</strong> ${escapeHtml(quotation.recipientAddress)}</p>` : ''}
        </div>

        <div class="info-card">
          <p class="info-label">Event &amp; Venue Summary</p>
          ${hasEventBlock ? `
            <p class="info-primary">${escapeHtml(quotation.eventTitle || quotation.hallName || 'Conference Event')}</p>
            ${quotation.hallName ? `<p class="info-line"><strong>Venue Hall:</strong> ${escapeHtml(quotation.hallName)}</p>` : ''}
            ${quotation.eventDate ? `<p class="info-line"><strong>Event Date:</strong> ${escapeHtml(quotation.eventDate)}${quotation.daysCount && quotation.daysCount > 1 ? ` (${quotation.daysCount} Days)` : ''}</p>` : ''}
            ${(quotation.startTime || quotation.endTime) ? `<p class="info-line"><strong>Schedule:</strong> ${escapeHtml(quotation.startTime || '08:00')} - ${escapeHtml(quotation.endTime || '17:00')}</p>` : ''}
            ${quotation.guestsCount ? `<p class="info-line"><strong>Expected Guests:</strong> ${quotation.guestsCount} Participants</p>` : ''}
          ` : `
            <p class="info-primary">Custom Conference Quotation</p>
            <p class="info-line">Prepared as an itemized quotation / proforma invoice.</p>
          `}
        </div>
      </div>

      <table>
        <thead>
          <tr>
            <th class="col-num">#</th>
            <th>Description</th>
            <th class="col-qty">Qty</th>
            <th class="col-money">Unit Price</th>
            <th class="col-money">Total</th>
          </tr>
        </thead>
        <tbody>
          ${rowsHtml}
        </tbody>
      </table>

      <div class="bottom-grid">
        <div class="notes-box">
          <p class="info-label">Terms &amp; Notes</p>
          <p class="notes-text">${escapeHtml(quotation.notes || 'This quotation is valid until the date stated above. Confirmation is subject to venue availability and deposit.')}</p>
        </div>

        <div class="totals-box">
          <div class="total-row">
            <span>Subtotal${quotation.vatMode === 'inclusive' ? ' (Excl. VAT)' : ''}</span>
            <span>${escapeHtml(formatMoney(quotation.vatMode === 'inclusive' ? totals.netSubtotalUGX + totals.discountUGX : totals.itemsGrossUGX))}</span>
          </div>
          ${totals.discountUGX > 0 ? `
            <div class="total-row">
              <span>Discount</span>
              <span>- ${escapeHtml(formatMoney(totals.discountUGX))}</span>
            </div>
          ` : ''}
          ${quotation.vatMode !== 'none' && quotation.vatRate > 0 ? `
            <div class="total-row">
              <span>VAT (${quotation.vatRate}% ${quotation.vatMode === 'inclusive' ? 'Included' : 'Added'})</span>
              <span>${escapeHtml(formatMoney(totals.vatAmountUGX))}</span>
            </div>
          ` : ''}
          <div class="total-row grand">
            <span>Total Quoted</span>
            <span>${escapeHtml(formatMoney(totals.grandTotalUGX))}</span>
          </div>
          ${totals.amountPaidUGX > 0 ? `
            <div class="total-row paid">
              <span>Amount Paid</span>
              <span>- ${escapeHtml(formatMoney(totals.amountPaidUGX))}</span>
            </div>
            <div class="total-row balance">
              <span>Balance Due</span>
              <span>${escapeHtml(formatMoney(totals.balanceDueUGX))}</span>
            </div>
          ` : ''}
        </div>
      </div>

      <div class="footer">
        <span>This document is a quotation / proforma invoice and is valid until ${escapeHtml(quotation.validUntil)}.</span>
        <span>Generated by ${escapeHtml(hotel.hotel_name)}</span>
      </div>
    </div>
  </div>
</body>
</html>`;
}

export function printQuotationDocument(
  quotation: ConferenceQuotation,
  hotel: HotelBrandInfo,
  formatMoney: (amountUGX: number) => string
): void {
  const html = buildQuotationHtml(quotation, hotel, formatMoney);
  const iframe = document.createElement('iframe');
  iframe.style.position = 'fixed';
  iframe.style.right = '0';
  iframe.style.bottom = '0';
  iframe.style.width = '0';
  iframe.style.height = '0';
  iframe.style.border = '0';
  iframe.setAttribute('aria-hidden', 'true');
  document.body.appendChild(iframe);

  const doc = iframe.contentDocument || iframe.contentWindow?.document;
  if (!doc || !iframe.contentWindow) {
    document.body.removeChild(iframe);
    return;
  }

  doc.open();
  doc.write(html);
  doc.close();

  const cleanup = () => {
    setTimeout(() => {
      if (iframe.parentNode) {
        iframe.parentNode.removeChild(iframe);
      }
    }, 500);
  };

  iframe.contentWindow.onafterprint = cleanup;

  setTimeout(() => {
    try {
      iframe.contentWindow?.focus();
      iframe.contentWindow?.print();
    } finally {
      setTimeout(cleanup, 2000);
    }
  }, 250);
}

export function downloadQuotationHtml(
  quotation: ConferenceQuotation,
  hotel: HotelBrandInfo,
  formatMoney: (amountUGX: number) => string
): void {
  const html = buildQuotationHtml(quotation, hotel, formatMoney);
  const blob = new Blob([html], { type: 'text/html;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const safeRef = (quotation.quoteNumber || 'Quotation').replace(/[^a-zA-Z0-9_-]+/g, '_');
  const link = document.createElement('a');
  link.href = url;
  link.download = `Quotation_${safeRef}.html`;
  document.body.appendChild(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

// ============================================================================
// Pure-TypeScript Vector PDF 1.4 Generator (Zero External Dependencies)
// ============================================================================

const PDF_PAGE_WIDTH = 595.28; // A4 pt
const PDF_PAGE_HEIGHT = 841.89; // A4 pt
const PDF_MARGIN_X = 42;
const PDF_MARGIN_BOTTOM = 48;

function toPdfAscii(input: string | undefined | null): string {
  if (!input) return '';
  return input
    .replace(/[\u2018\u2019]/g, "'")
    .replace(/[\u201C\u201D]/g, '"')
    .replace(/[\u2013\u2014]/g, '-')
    .replace(/\u2022/g, '-')
    .replace(/\u00D7/g, 'x')
    .replace(/\u20AC/g, 'EUR ')
    .replace(/\u00A3/g, 'GBP ')
    .replace(/[^\x20-\x7E\n]/g, ' ');
}

function pdfEscape(text: string): string {
  return toPdfAscii(text)
    .replace(/\\/g, '\\\\')
    .replace(/\(/g, '\\(')
    .replace(/\)/g, '\\)');
}

function estimateTextWidth(text: string, fontSize: number, bold = false): number {
  const factor = bold ? 0.56 : 0.52;
  let width = 0;
  for (const ch of text) {
    if ('ilIj.,:;|! '.includes(ch)) {
      width += fontSize * 0.28;
    } else if ('mwMW@#%&'.includes(ch)) {
      width += fontSize * 0.78;
    } else {
      width += fontSize * factor;
    }
  }
  return width;
}

function wrapPdfText(text: string, maxWidth: number, fontSize: number, bold = false): string[] {
  const clean = toPdfAscii(text);
  const paragraphs = clean.split(/\r?\n/);
  const lines: string[] = [];

  for (const para of paragraphs) {
    const words = para.trim().split(/\s+/).filter(Boolean);
    if (words.length === 0) {
      lines.push('');
      continue;
    }

    let current = '';
    for (const word of words) {
      const candidate = current ? `${current} ${word}` : word;
      if (estimateTextWidth(candidate, fontSize, bold) <= maxWidth) {
        current = candidate;
      } else {
        if (current) {
          lines.push(current);
        }
        // Hard-break very long single tokens
        if (estimateTextWidth(word, fontSize, bold) > maxWidth) {
          let chunk = '';
          for (const ch of word) {
            if (estimateTextWidth(chunk + ch, fontSize, bold) > maxWidth && chunk) {
              lines.push(chunk);
              chunk = ch;
            } else {
              chunk += ch;
            }
          }
          current = chunk;
        } else {
          current = word;
        }
      }
    }
    if (current) lines.push(current);
  }

  return lines.length > 0 ? lines : [''];
}

export function generateQuotationPdfBytes(
  quotation: ConferenceQuotation,
  hotel: HotelBrandInfo,
  formatMoney: (amountUGX: number) => string
): Uint8Array {
  const totals = computeQuotationTotals(quotation);
  const pages: string[][] = [[]];
  let pageIndex = 0;
  let topY = 0;

  const pushCmd = (cmd: string) => {
    pages[pageIndex].push(cmd);
  };

  const toY = (t: number) => (PDF_PAGE_HEIGHT - t).toFixed(2);

  const drawRect = (x: number, t: number, w: number, h: number, rgb: [number, number, number]) => {
    const bottomY = PDF_PAGE_HEIGHT - (t + h);
    pushCmd(
      `q ${rgb[0].toFixed(3)} ${rgb[1].toFixed(3)} ${rgb[2].toFixed(3)} rg ${x.toFixed(2)} ${bottomY.toFixed(2)} ${w.toFixed(2)} ${h.toFixed(2)} re f Q`
    );
  };

  const drawStrokeRect = (x: number, t: number, w: number, h: number, rgb: [number, number, number], lineWidth = 0.75) => {
    const bottomY = PDF_PAGE_HEIGHT - (t + h);
    pushCmd(
      `q ${lineWidth} w ${rgb[0].toFixed(3)} ${rgb[1].toFixed(3)} ${rgb[2].toFixed(3)} RG ${x.toFixed(2)} ${bottomY.toFixed(2)} ${w.toFixed(2)} ${h.toFixed(2)} re S Q`
    );
  };

  const drawLine = (x1: number, t1: number, x2: number, t2: number, rgb: [number, number, number], width = 0.75) => {
    pushCmd(
      `q ${width} w ${rgb[0].toFixed(3)} ${rgb[1].toFixed(3)} ${rgb[2].toFixed(3)} RG ${x1.toFixed(2)} ${toY(t1)} m ${x2.toFixed(2)} ${toY(t2)} l S Q`
    );
  };

  const drawText = (
    text: string,
    x: number,
    t: number,
    fontSize: number,
    options?: { bold?: boolean; rgb?: [number, number, number]; align?: 'left' | 'right' }
  ) => {
    const bold = options?.bold ?? false;
    const rgb = options?.rgb ?? [0.059, 0.090, 0.165];
    const clean = toPdfAscii(text);
    const drawX = options?.align === 'right' ? x - estimateTextWidth(clean, fontSize, bold) : x;
    pushCmd(
      `BT ${bold ? '/F2' : '/F1'} ${fontSize} Tf ${rgb[0].toFixed(3)} ${rgb[1].toFixed(3)} ${rgb[2].toFixed(3)} rg 1 0 0 1 ${drawX.toFixed(2)} ${toY(t)} Tm (${pdfEscape(clean)}) Tj ET`
    );
  };

  const ensureSpace = (neededHeight: number) => {
    if (topY + neededHeight > PDF_PAGE_HEIGHT - PDF_MARGIN_BOTTOM) {
      pages.push([]);
      pageIndex += 1;
      topY = 44;
      drawText(`${hotel.hotel_name} - ${quotation.documentTitle} (${quotation.quoteNumber})`, PDF_MARGIN_X, topY, 9, {
        bold: true,
        rgb: [0.39, 0.45, 0.55],
      });
      topY += 12;
      drawLine(PDF_MARGIN_X, topY, PDF_PAGE_WIDTH - PDF_MARGIN_X, topY, [0.89, 0.91, 0.94], 0.75);
      topY += 18;
    }
  };

  // Header Band
  const headerH = 98;
  drawRect(0, 0, PDF_PAGE_WIDTH, headerH, [0.039, 0.098, 0.184]);
  drawRect(0, headerH, PDF_PAGE_WIDTH, 4, [0.773, 0.659, 0.502]);

  drawText(hotel.hotel_name, PDF_MARGIN_X, 34, 16, { bold: true, rgb: [1, 1, 1] });
  const hotelAddress = [hotel.physical_address, hotel.city, hotel.country].filter(Boolean).join(', ');
  const hotelContacts = [hotel.phone_number, hotel.email, hotel.website].filter(Boolean).join(' | ');
  if (hotelAddress) {
    drawText(hotelAddress, PDF_MARGIN_X, 52, 9, { rgb: [0.8, 0.84, 0.9] });
  }
  if (hotelContacts) {
    drawText(hotelContacts, PDF_MARGIN_X, 66, 8.5, { rgb: [0.8, 0.84, 0.9] });
  }

  const rightX = PDF_PAGE_WIDTH - PDF_MARGIN_X;
  drawText(quotation.documentTitle.toUpperCase(), rightX, 32, 11, {
    bold: true,
    rgb: [0.773, 0.659, 0.502],
    align: 'right',
  });
  drawText(quotation.quoteNumber, rightX, 50, 14, { bold: true, rgb: [1, 1, 1], align: 'right' });
  drawText(`Issued: ${quotation.issueDate}`, rightX, 66, 8.5, { rgb: [0.8, 0.84, 0.9], align: 'right' });
  drawText(`Valid Until: ${quotation.validUntil}`, rightX, 79, 8.5, { rgb: [0.8, 0.84, 0.9], align: 'right' });

  topY = headerH + 26;

  // Prepared For & Event Summary Cards
  const contentW = PDF_PAGE_WIDTH - PDF_MARGIN_X * 2;
  const colGap = 14;
  const cardW = (contentW - colGap) / 2;

  const recipientLines: { text: string; bold?: boolean }[] = [
    { text: quotation.recipientName, bold: true },
  ];
  if (quotation.recipientCompany) recipientLines.push({ text: `Org: ${quotation.recipientCompany}` });
  if (quotation.recipientEmail) recipientLines.push({ text: `Email: ${quotation.recipientEmail}` });
  if (quotation.recipientPhone) recipientLines.push({ text: `Phone: ${quotation.recipientPhone}` });
  if (quotation.recipientAddress) {
    for (const ln of wrapPdfText(`Address: ${quotation.recipientAddress}`, cardW - 24, 9)) {
      recipientLines.push({ text: ln });
    }
  }

  const eventLines: { text: string; bold?: boolean }[] = [];
  if (quotation.eventTitle || quotation.hallName) {
    eventLines.push({ text: quotation.eventTitle || quotation.hallName || 'Conference Event', bold: true });
    if (quotation.hallName) eventLines.push({ text: `Venue: ${quotation.hallName}` });
    if (quotation.eventDate) {
      eventLines.push({
        text: `Date: ${quotation.eventDate}${quotation.daysCount && quotation.daysCount > 1 ? ` (${quotation.daysCount} Days)` : ''}`,
      });
    }
    if (quotation.startTime || quotation.endTime) {
      eventLines.push({ text: `Time: ${quotation.startTime || '08:00'} - ${quotation.endTime || '17:00'}` });
    }
    if (quotation.guestsCount) {
      eventLines.push({ text: `Guests: ${quotation.guestsCount} Participants` });
    }
  } else {
    eventLines.push({ text: 'Custom Conference Quotation', bold: true });
    eventLines.push({ text: 'Itemized quotation / proforma invoice.' });
  }

  const maxCardLines = Math.max(recipientLines.length, eventLines.length);
  const cardH = 34 + maxCardLines * 14;

  drawRect(PDF_MARGIN_X, topY, cardW, cardH, [0.973, 0.980, 0.988]);
  drawStrokeRect(PDF_MARGIN_X, topY, cardW, cardH, [0.886, 0.910, 0.941]);
  drawRect(PDF_MARGIN_X + cardW + colGap, topY, cardW, cardH, [0.973, 0.980, 0.988]);
  drawStrokeRect(PDF_MARGIN_X + cardW + colGap, topY, cardW, cardH, [0.886, 0.910, 0.941]);

  drawText('PREPARED FOR', PDF_MARGIN_X + 12, topY + 18, 8, { bold: true, rgb: [0.39, 0.45, 0.55] });
  recipientLines.forEach((ln, i) => {
    drawText(ln.text, PDF_MARGIN_X + 12, topY + 34 + i * 14, ln.bold ? 10.5 : 9, {
      bold: ln.bold,
      rgb: ln.bold ? [0.059, 0.090, 0.165] : [0.278, 0.333, 0.412],
    });
  });

  const rightCardX = PDF_MARGIN_X + cardW + colGap;
  drawText('EVENT & VENUE SUMMARY', rightCardX + 12, topY + 18, 8, { bold: true, rgb: [0.39, 0.45, 0.55] });
  eventLines.forEach((ln, i) => {
    drawText(ln.text, rightCardX + 12, topY + 34 + i * 14, ln.bold ? 10.5 : 9, {
      bold: ln.bold,
      rgb: ln.bold ? [0.059, 0.090, 0.165] : [0.278, 0.333, 0.412],
    });
  });

  topY += cardH + 22;

  // Table Header
  const colNumX = PDF_MARGIN_X + 10;
  const colDescX = PDF_MARGIN_X + 34;
  const colQtyRightX = PDF_MARGIN_X + 305;
  const colUnitRightX = PDF_MARGIN_X + 410;
  const colTotalRightX = PDF_MARGIN_X + contentW - 10;
  const descMaxW = 228;

  const drawTableHeader = () => {
    drawRect(PDF_MARGIN_X, topY, contentW, 24, [0.945, 0.961, 0.976]);
    drawLine(PDF_MARGIN_X, topY, PDF_MARGIN_X + contentW, topY, [0.886, 0.910, 0.941]);
    drawLine(PDF_MARGIN_X, topY + 24, PDF_MARGIN_X + contentW, topY + 24, [0.796, 0.835, 0.882]);
    drawText('#', colNumX, topY + 15, 8.5, { bold: true, rgb: [0.2, 0.25, 0.33] });
    drawText('DESCRIPTION', colDescX, topY + 15, 8.5, { bold: true, rgb: [0.2, 0.25, 0.33] });
    drawText('QTY', colQtyRightX, topY + 15, 8.5, { bold: true, rgb: [0.2, 0.25, 0.33], align: 'right' });
    drawText('UNIT PRICE', colUnitRightX, topY + 15, 8.5, { bold: true, rgb: [0.2, 0.25, 0.33], align: 'right' });
    drawText('TOTAL', colTotalRightX, topY + 15, 8.5, { bold: true, rgb: [0.2, 0.25, 0.33], align: 'right' });
    topY += 24;
  };

  drawTableHeader();

  quotation.lineItems.forEach((item, idx) => {
    const descLines = wrapPdfText(item.description, descMaxW, 9.5, true);
    const basisLines = item.basis ? wrapPdfText(item.basis, descMaxW, 8, false) : [];
    const rowH = Math.max(26, 12 + descLines.length * 12 + basisLines.length * 10 + 6);

    if (topY + rowH > PDF_PAGE_HEIGHT - PDF_MARGIN_BOTTOM) {
      ensureSpace(rowH + 30);
      drawTableHeader();
    }

    if (idx % 2 === 1) {
      drawRect(PDF_MARGIN_X, topY, contentW, rowH, [0.985, 0.988, 0.992]);
    }

    drawText(String(idx + 1), colNumX, topY + 15, 9, { bold: true, rgb: [0.39, 0.45, 0.55] });
    descLines.forEach((ln, li) => {
      drawText(ln, colDescX, topY + 15 + li * 12, 9.5, { bold: true, rgb: [0.059, 0.090, 0.165] });
    });
    basisLines.forEach((ln, bi) => {
      drawText(ln, colDescX, topY + 15 + descLines.length * 12 + bi * 10, 8, { rgb: [0.39, 0.45, 0.55] });
    });

    const qty = Number(item.quantity) || 0;
    const unit = Number(item.unitPriceUGX) || 0;
    const lineTotal = Math.round(qty * unit);

    drawText(String(qty), colQtyRightX, topY + 15, 9, { align: 'right' });
    drawText(formatMoney(unit), colUnitRightX, topY + 15, 9, { align: 'right' });
    drawText(formatMoney(lineTotal), colTotalRightX, topY + 15, 9.5, { bold: true, align: 'right' });

    drawLine(PDF_MARGIN_X, topY + rowH, PDF_MARGIN_X + contentW, topY + rowH, [0.886, 0.910, 0.941], 0.5);
    topY += rowH;
  });

  topY += 18;

  // Totals & Notes Section
  const totalsRows: Array<{ label: string; value: string; bold?: boolean; rgb?: [number, number, number]; topRule?: boolean }> = [
    {
      label: `Subtotal${quotation.vatMode === 'inclusive' ? ' (Excl. VAT)' : ''}`,
      value: formatMoney(quotation.vatMode === 'inclusive' ? totals.netSubtotalUGX + totals.discountUGX : totals.itemsGrossUGX),
    },
  ];
  if (totals.discountUGX > 0) {
    totalsRows.push({ label: 'Discount', value: `- ${formatMoney(totals.discountUGX)}` });
  }
  if (quotation.vatMode !== 'none' && quotation.vatRate > 0) {
    totalsRows.push({
      label: `VAT (${quotation.vatRate}% ${quotation.vatMode === 'inclusive' ? 'Included' : 'Added'})`,
      value: formatMoney(totals.vatAmountUGX),
    });
  }
  totalsRows.push({
    label: 'TOTAL QUOTED',
    value: formatMoney(totals.grandTotalUGX),
    bold: true,
    rgb: [0.039, 0.098, 0.184],
    topRule: true,
  });
  if (totals.amountPaidUGX > 0) {
    totalsRows.push({
      label: 'Amount Paid',
      value: `- ${formatMoney(totals.amountPaidUGX)}`,
      rgb: [0.02, 0.59, 0.41],
    });
    totalsRows.push({
      label: 'Balance Due',
      value: formatMoney(totals.balanceDueUGX),
      bold: true,
      rgb: [0.72, 0.11, 0.11],
    });
  }

  const notesText = quotation.notes || 'This quotation is valid until the date stated above. Confirmation is subject to venue availability and deposit.';
  const notesW = 265;
  const wrappedNotes = wrapPdfText(notesText, notesW - 24, 8.5, false);
  const notesBoxH = 34 + wrappedNotes.length * 12;
  const totalsBoxH = 22 + totalsRows.length * 18;
  const bottomH = Math.max(notesBoxH, totalsBoxH);

  ensureSpace(bottomH + 40);

  // Notes Box
  drawRect(PDF_MARGIN_X, topY, notesW, bottomH, [0.973, 0.980, 0.988]);
  drawStrokeRect(PDF_MARGIN_X, topY, notesW, bottomH, [0.886, 0.910, 0.941]);
  drawText('TERMS & NOTES', PDF_MARGIN_X + 12, topY + 18, 8, { bold: true, rgb: [0.39, 0.45, 0.55] });
  wrappedNotes.forEach((ln, i) => {
    drawText(ln, PDF_MARGIN_X + 12, topY + 33 + i * 12, 8.5, { rgb: [0.278, 0.333, 0.412] });
  });

  // Totals Box
  const totalsX = PDF_MARGIN_X + notesW + 16;
  const totalsW = contentW - notesW - 16;
  drawStrokeRect(totalsX, topY, totalsW, bottomH, [0.886, 0.910, 0.941]);
  let rowY = topY + 20;
  for (const row of totalsRows) {
    if (row.topRule) {
      drawLine(totalsX + 12, rowY - 12, totalsX + totalsW - 12, rowY - 12, [0.039, 0.098, 0.184], 1.2);
      rowY += 4;
    }
    drawText(row.label, totalsX + 12, rowY, row.bold ? 10 : 9, {
      bold: row.bold,
      rgb: row.rgb ?? [0.278, 0.333, 0.412],
    });
    drawText(row.value, totalsX + totalsW - 12, rowY, row.bold ? 10.5 : 9, {
      bold: row.bold,
      rgb: row.rgb ?? [0.059, 0.090, 0.165],
      align: 'right',
    });
    rowY += 18;
  }

  topY += bottomH + 26;
  ensureSpace(20);
  drawLine(PDF_MARGIN_X, topY, PDF_MARGIN_X + contentW, topY, [0.8, 0.84, 0.88], 0.5);
  drawText(
    `Quotation / Proforma Invoice valid until ${quotation.validUntil}`,
    PDF_MARGIN_X,
    topY + 14,
    8,
    { rgb: [0.39, 0.45, 0.55] }
  );
  drawText(`Generated by ${hotel.hotel_name}`, rightX, topY + 14, 8, {
    rgb: [0.39, 0.45, 0.55],
    align: 'right',
  });

  // Assemble PDF 1.4 objects
  const objects: string[] = [];
  const fontRegularObj = 3;
  const fontBoldObj = 4;
  const firstPageObj = 5;

  const pageRefs: number[] = [];
  pages.forEach((_, idx) => {
    pageRefs.push(firstPageObj + idx * 2);
  });

  objects.push(`1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n`);
  objects.push(
    `2 0 obj\n<< /Type /Pages /Kids [${pageRefs.map((id) => `${id} 0 R`).join(' ')}] /Count ${pageRefs.length} >>\nendobj\n`
  );
  objects.push(
    `3 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>\nendobj\n`
  );
  objects.push(
    `4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>\nendobj\n`
  );

  pages.forEach((cmds, idx) => {
    const pObjId = firstPageObj + idx * 2;
    const cObjId = pObjId + 1;
    const stream = cmds.join('\n');
    objects.push(
      `${pObjId} 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${PDF_PAGE_WIDTH} ${PDF_PAGE_HEIGHT}] /Resources << /Font << /F1 ${fontRegularObj} 0 R /F2 ${fontBoldObj} 0 R >> >> /Contents ${cObjId} 0 R >>\nendobj\n`
    );
    objects.push(
      `${cObjId} 0 obj\n<< /Length ${stream.length} >>\nstream\n${stream}\nendstream\nendobj\n`
    );
  });

  const encoder = new TextEncoder();
  const header = '%PDF-1.4\n';
  const chunks: Uint8Array[] = [encoder.encode(header)];
  let offset = chunks[0].length;
  const offsets: number[] = [0];

  for (const obj of objects) {
    offsets.push(offset);
    const bytes = encoder.encode(obj);
    chunks.push(bytes);
    offset += bytes.length;
  }

  const xrefStart = offset;
  let xref = `xref\n0 ${offsets.length}\n0000000000 65535 f \n`;
  for (let i = 1; i < offsets.length; i++) {
    xref += `${String(offsets[i]).padStart(10, '0')} 00000 n \n`;
  }
  const trailer = `trailer\n<< /Size ${offsets.length} /Root 1 0 R >>\nstartxref\n${xrefStart}\n%%EOF\n`;
  chunks.push(encoder.encode(xref + trailer));

  const totalLen = chunks.reduce((sum, c) => sum + c.length, 0);
  const result = new Uint8Array(totalLen);
  let pos = 0;
  for (const chunk of chunks) {
    result.set(chunk, pos);
    pos += chunk.length;
  }
  return result;
}

export function downloadQuotationPdf(
  quotation: ConferenceQuotation,
  hotel: HotelBrandInfo,
  formatMoney: (amountUGX: number) => string
): void {
  const pdfBytes = generateQuotationPdfBytes(quotation, hotel, formatMoney);
  const buffer = pdfBytes.buffer.slice(pdfBytes.byteOffset, pdfBytes.byteOffset + pdfBytes.byteLength) as ArrayBuffer;
  const blob = new Blob([buffer], { type: 'application/pdf' });
  const url = URL.createObjectURL(blob);
  const safeRef = (quotation.quoteNumber || 'Quotation').replace(/[^a-zA-Z0-9_-]+/g, '_');
  const link = document.createElement('a');
  link.href = url;
  link.download = `Quotation_${safeRef}.pdf`;
  document.body.appendChild(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export function buildQuotationShareText(
  quotation: ConferenceQuotation,
  hotel: HotelBrandInfo,
  formatMoney: (amountUGX: number) => string
): string {
  const totals = computeQuotationTotals(quotation);
  const lines: string[] = [
    `*${hotel.hotel_name}*`,
    `${quotation.documentTitle}: ${quotation.quoteNumber}`,
    `Prepared For: ${quotation.recipientName}${quotation.recipientCompany ? ` (${quotation.recipientCompany})` : ''}`,
  ];
  if (quotation.eventTitle) lines.push(`Event: ${quotation.eventTitle}`);
  if (quotation.hallName) lines.push(`Venue: ${quotation.hallName}`);
  if (quotation.eventDate) lines.push(`Date: ${quotation.eventDate}`);
  if (quotation.guestsCount) lines.push(`Participants: ${quotation.guestsCount}`);
  lines.push(`Valid Until: ${quotation.validUntil}`);
  lines.push('');
  lines.push('Items:');
  quotation.lineItems.forEach((item, idx) => {
    const lineTotal = Math.round((Number(item.quantity) || 0) * (Number(item.unitPriceUGX) || 0));
    lines.push(`${idx + 1}. ${item.description} (x${item.quantity}) - ${formatMoney(lineTotal)}`);
  });
  lines.push('');
  if (totals.discountUGX > 0) {
    lines.push(`Discount: -${formatMoney(totals.discountUGX)}`);
  }
  if (quotation.vatMode !== 'none' && quotation.vatRate > 0) {
    lines.push(`VAT (${quotation.vatRate}%): ${formatMoney(totals.vatAmountUGX)}`);
  }
  lines.push(`Total Quoted: ${formatMoney(totals.grandTotalUGX)}`);
  if (totals.amountPaidUGX > 0) {
    lines.push(`Paid: ${formatMoney(totals.amountPaidUGX)}`);
    lines.push(`Balance Due: ${formatMoney(totals.balanceDueUGX)}`);
  }
  if (quotation.notes) {
    lines.push('');
    lines.push(`Notes: ${quotation.notes}`);
  }
  return lines.join('\n');
}
