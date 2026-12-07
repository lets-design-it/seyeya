import { useState, useEffect } from 'react';
import { useNotification } from '../context/NotificationContext';
import { useVatRate } from '../context/VatContext';
import { api } from '../services/api';

export interface MenuExtra {
  extra_id?: number;
  extra_name: string;
  price: number;
  is_available: boolean;
  image_url?: string | null;
}

export interface MenuChoice {
  choice_id?: number;
  choice_name: string;
  price?: number | null;
  is_available: boolean;
}

export interface MenuAccompaniment {
  accompaniment_id?: number;
  accompaniment_name: string;
  price?: number | null;
  is_available: boolean;
}

export interface MenuItem {
  id: string;
  name: string;
  category: string;
  priceUGX: number;
  priceUSD: number;
  description: string;
  image: string;
  photos?: string[];
  quantity?: number;
  allergen_info?: string;
  preparation_time?: number;
  is_available?: boolean;
  is_active?: boolean;
  category_id?: number;
  extras?: MenuExtra[];
  choices?: MenuChoice[];
  accompaniments?: MenuAccompaniment[];
}

export interface RestaurantOrder {
  id: string;
  orderId?: number;
  customerId?: number | string | null;
  orderNumber: string;
  table: string;
  seatingLocation?: string;
  items: string;
  status: 'Pending' | 'Preparing' | 'Ready' | 'Completed' | 'Cancelled' | string;
  timestamp: string;
  value: number; // Value in UGX
  paymentStatus: string;
  amountPaid: number;
  balanceDue: number;
  specialInstr?: string;
  deliveryOption: string;
  deliveryAddress?: string;
  deliveryLocation?: string;
  deliveryDistanceKm?: string;
  pricePerKmUsed?: string;
  rawItems: any[];
  subTotal?: number;
  deliveryCharge?: number;
  taxAmount?: number;
  totalAmount?: number;
  createdAt?: string | null;
  updatedAt?: string | null;
  cancelledAt?: string | null;
  cancelReason?: string | null;
  orderMadeBy?: string | null;
  isDone?: boolean;
  rawOrder?: any;
}

const ORDER_META_STORAGE_KEY = 'seyeya_order_metadata';

interface StoredOrderMeta {
  orderMadeBy?: string | null;
  isDone?: boolean;
}

function loadOrderMetadataMap(): Record<string, StoredOrderMeta> {
  try {
    const raw = localStorage.getItem(ORDER_META_STORAGE_KEY);
    if (!raw) return {};
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch {
    return {};
  }
}

function saveOrderMetadata(orderId: string | number | undefined, meta: StoredOrderMeta) {
  if (!orderId) return;
  try {
    const existing = loadOrderMetadataMap();
    existing[String(orderId)] = {
      ...(existing[String(orderId)] || {}),
      ...meta,
    };
    localStorage.setItem(ORDER_META_STORAGE_KEY, JSON.stringify(existing));
  } catch {
    // ignore storage errors
  }
}

export const useRestaurant = () => {
  const { addNotification } = useNotification();
  const { vatRate } = useVatRate();
  const [orders, setOrders] = useState<RestaurantOrder[]>([]);
  const [menu, setMenu] = useState<MenuItem[]>([]);
  const [categories, setCategories] = useState<any[]>([]);
  const [isLoading, setIsLoading] = useState(false);

  const fetchMenuAndOrders = async () => {
    setIsLoading(true);
    try {
      // 1. Fetch categories
      const catRes = await api.get('/restaurant/menu/categories');
      const dbCats = catRes.data;
      setCategories(dbCats);

      // Create mapping of category_id -> category_name
      const catMap: Record<number, string> = {};
      dbCats.forEach((c: any) => {
        catMap[c.category_id] = c.category_name;
      });

      // 2. Fetch menu items
      const menuRes = await api.get('/restaurant/menu/items');
      const mappedMenu = menuRes.data.map((item: any) => ({
        id: String(item.menu_item_id),
        name: item.item_name,
        category: catMap[item.category_id] || 'Local Food',
        priceUGX: Number(item.price),
        priceUSD: Math.round((Number(item.price) / 3500) * 10) / 10,
        description: item.description || '',
        image: item.image_url || 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=200',
        quantity: item.quantity || 0,
        allergen_info: item.allergen_info || '',
        preparation_time: item.preparation_time || 0,
        is_available: item.is_available,
        is_active: item.is_active,
        category_id: item.category_id,
        extras: (item.extras || []).map((e: any) => ({
          extra_id: e.extra_id,
          extra_name: e.extra_name,
          price: Number(e.price),
          is_available: e.is_available,
          image_url: e.image_url
        })),
        choices: (item.choices || []).map((c: any) => ({
          choice_id: c.choice_id,
          choice_name: c.choice_name,
          price: c.price ? Number(c.price) : null,
          is_available: c.is_available
        })),
        accompaniments: (item.accompaniments || []).map((a: any) => ({
          accompaniment_id: a.accompaniment_id,
          accompaniment_name: a.accompaniment_name,
          price: a.price ? Number(a.price) : null,
          is_available: a.is_available
        }))
      }));
      setMenu(mappedMenu);

      // 3. Fetch orders
      const ordersRes = await api.get('/restaurant/orders');
      const storedMetaMap = loadOrderMetadataMap();
      const mappedOrders = ordersRes.data.map((o: any) => {
        const itemsStr = o.items
          ? o.items
              .map((it: any) => {
                const itemName = it.menu_item?.name || `Item #${it.menu_item_id}`;
                return `${it.quantity}x ${itemName}`;
              })
              .join(', ')
          : '';
        
        let timeStr = '00:00';
        if (o.created_at) {
          const rawStr = String(o.created_at).trim();
          const isoStr = (rawStr.endsWith('Z') || rawStr.includes('+'))
            ? rawStr
            : `${rawStr.replace(' ', 'T')}Z`;
          const d = new Date(isoStr);
          if (!isNaN(d.getTime())) {
            timeStr = d.toLocaleTimeString('en-US', {
              timeZone: 'Africa/Nairobi',
              hour: '2-digit',
              minute: '2-digit',
              hour12: true
            });
          }
        }

        const rawSubTotal = Number(o.sub_total || 0);
        const rawTax = Number(o.tax_amount || 0);
        const deliveryCharge = Number(o.delivery_charge || 0);
        const totalAmount = Number(o.total_amount || 0);
        const itemsSum = (o.items && Array.isArray(o.items))
          ? o.items.reduce((acc: number, it: any) => acc + Number(it.total_price || 0), 0)
          : 0;

        const subTotal = rawSubTotal > 0 ? rawSubTotal : itemsSum;
        const taxAmount = rawTax > 0 ? rawTax : Math.round(subTotal * (vatRate / 100));
        
        // Dynamic order value incorporating total_amount or calculated subtotal + delivery + tax
        const orderValue = totalAmount > 0
          ? totalAmount
          : Math.round(subTotal + deliveryCharge + taxAmount);

        const amountPaid = Number(o.amount_paid || 0);
        const balanceDue = (o.balance_due !== undefined && o.balance_due !== null)
          ? Number(o.balance_due)
          : Math.max(0, orderValue - amountPaid);

        const deliveryLoc = o.delivery_location || o.delivery_address || '';
        const cachedMeta = storedMetaMap[String(o.order_id)];
        let parsedMadeBy: string | null = null;
        if (o.special_instr && typeof o.special_instr === 'string') {
          const match = o.special_instr.match(/(?:Order Made By|Made By|Server):\s*([^|]+)/i);
          if (match && match[1]) parsedMadeBy = match[1].trim();
        }
        const resolvedOrderMadeBy = o.order_made_by || cachedMeta?.orderMadeBy || parsedMadeBy || null;
        const resolvedIsDone = Boolean(
          o.is_done ?? cachedMeta?.isDone ?? (String(o.payment_status || '').toLowerCase() === 'paid')
        );

        return {
          id: String(o.order_id),
          orderId: o.order_id,
          customerId: o.customer_id ?? null,
          orderNumber: o.order_number || String(o.order_id),
          table: o.seating_location || 'Table',
          seatingLocation: o.seating_location || '',
          items: itemsStr,
          status: o.order_status || 'Pending',
          timestamp: timeStr,
          value: orderValue,
          paymentStatus: o.payment_status || 'Pending',
          amountPaid: amountPaid,
          balanceDue: balanceDue,
          specialInstr: o.special_instr || '',
          deliveryOption: o.delivery_option || 'Premises',
          deliveryAddress: deliveryLoc,
          deliveryLocation: deliveryLoc,
          deliveryDistanceKm: o.delivery_distance_km != null ? String(o.delivery_distance_km) : '0.00',
          pricePerKmUsed: o.price_per_km_used != null ? String(o.price_per_km_used) : '0.00',
          rawItems: o.items || [],
          subTotal: subTotal,
          deliveryCharge: deliveryCharge,
          taxAmount: taxAmount,
          totalAmount: orderValue,
          createdAt: o.created_at || null,
          updatedAt: o.updated_at || null,
          cancelledAt: o.cancelled_at || null,
          cancelReason: o.cancel_reason || null,
          orderMadeBy: resolvedOrderMadeBy,
          isDone: resolvedIsDone,
          rawOrder: o
        };
      });
      setOrders(mappedOrders);
    } catch (e) {
      console.error("Error fetching restaurant data from API:", e);
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    fetchMenuAndOrders();

    const handleVatChange = () => {
      fetchMenuAndOrders();
    };

    window.addEventListener('seyeya_vat_updated', handleVatChange);
    return () => {
      window.removeEventListener('seyeya_vat_updated', handleVatChange);
    };
  }, [vatRate]);

  const placeOrder = async (cart: Record<string, number>, tableLabel: string) => {
    try {
      const items = Object.entries(cart).map(([itemId, qty]) => ({
        menu_item_id: parseInt(itemId),
        quantity: qty
      }));

      const payload = {
        seating_location: tableLabel,
        delivery_option: "Premises",
        items
      };

      await api.post('/restaurant/orders', payload);
      await fetchMenuAndOrders();
      addNotification('New Restaurant Order', `${tableLabel} placed a new order.`, 'order');
    } catch (e) {
      console.error("Error placing order:", e);
      addNotification('Error', 'Failed to place order', 'order');
      throw e;
    }
  };

  const updateOrderStatus = async (orderId: string, newStatus: RestaurantOrder['status']) => {
    try {
      await api.patch(`/restaurant/orders/${orderId}`, {
        order_status: newStatus
      });
      await fetchMenuAndOrders();
      addNotification('Order Status Updated', `Order #${orderId} is now ${newStatus}`, 'order');
    } catch (e) {
      console.error("Error updating order status:", e);
      addNotification('Error', 'Failed to update order status', 'order');
      throw e;
    }
  };

  const addMenuItem = async (item: Omit<MenuItem, 'id'>) => {
    try {
      const catObj = categories.find(c => c.category_name.toLowerCase() === item.category.toLowerCase());
      const category_id = catObj ? catObj.category_id : 1;

      const payload = {
        category_id,
        item_name: item.name,
        price: item.priceUGX,
        description: item.description,
        image_url: item.image,
        quantity: item.quantity || 0,
        allergen_info: item.allergen_info || '',
        preparation_time: item.preparation_time || 0,
        is_available: item.is_available ?? true,
        is_active: item.is_active ?? true,
        is_vat_inclusive: (item as any).is_vat_inclusive ?? true
      };

      const res = await api.post('/restaurant/menu/items', payload);
      const createdItem = res.data;
      const itemId = createdItem.menu_item_id;

      // Create Extras
      if (item.extras && item.extras.length > 0) {
        for (const ext of item.extras) {
          await api.post(`/restaurant/menu/items/${itemId}/extras`, {
            extra_name: ext.extra_name,
            price: ext.price,
            is_available: ext.is_available,
            image_url: ext.image_url || null
          });
        }
      }

      // Create Choices
      if (item.choices && item.choices.length > 0) {
        for (const choice of item.choices) {
          await api.post(`/restaurant/menu/items/${itemId}/choices`, {
            choice_name: choice.choice_name,
            price: choice.price ? Number(choice.price) : null,
            is_available: choice.is_available
          });
        }
      }

      // Create Accompaniments
      if (item.accompaniments && item.accompaniments.length > 0) {
        for (const acc of item.accompaniments) {
          await api.post(`/restaurant/menu/items/${itemId}/accompaniments`, {
            accompaniment_name: acc.accompaniment_name,
            price: acc.price || null,
            is_available: acc.is_available
          });
        }
      }

      await fetchMenuAndOrders();
      addNotification('Restaurant Menu Updated', `Added new menu item: ${item.name}`, 'order');
    } catch (e) {
      console.error("Error adding menu item:", e);
      addNotification('Error', `Failed to add menu item: ${item.name}`, 'order');
      throw e;
    }
  };

  const updateMenuItem = async (item: MenuItem) => {
    try {
      const catObj = categories.find(c => c.category_name.toLowerCase() === item.category.toLowerCase());
      const category_id = catObj ? catObj.category_id : 1;

      const payload = {
        category_id,
        item_name: item.name,
        price: item.priceUGX,
        description: item.description,
        image_url: item.image,
        quantity: item.quantity || 0,
        allergen_info: item.allergen_info || '',
        preparation_time: item.preparation_time || 0,
        is_available: item.is_available ?? true,
        is_active: item.is_active ?? true,
        is_vat_inclusive: (item as any).is_vat_inclusive ?? true
      };

      await api.put(`/restaurant/menu/items/${item.id}`, payload);

      // Find original item in the menu list to compare collections
      const originalItem = menu.find(m => m.id === item.id);
      const originalExtras = originalItem?.extras || [];
      const originalChoices = originalItem?.choices || [];
      const originalAccompaniments = originalItem?.accompaniments || [];

      // Reconcile Extras
      const newExtras = item.extras || [];
      // 1. Delete extras that are not in the updated list
      for (const orig of originalExtras) {
        if (!newExtras.some(ne => ne.extra_id === orig.extra_id)) {
          await api.delete(`/restaurant/menu/extras/${orig.extra_id}`);
        }
      }
      // 2. Add or update extras
      for (const ne of newExtras) {
        if (!ne.extra_id) {
          // Add new
          await api.post(`/restaurant/menu/items/${item.id}/extras`, {
            extra_name: ne.extra_name,
            price: ne.price,
            is_available: ne.is_available,
            image_url: ne.image_url || null
          });
        } else {
          // Check if modified
          const orig = originalExtras.find(oe => oe.extra_id === ne.extra_id);
          if (orig && (orig.extra_name !== ne.extra_name || orig.price !== ne.price || orig.is_available !== ne.is_available || orig.image_url !== ne.image_url)) {
            await api.patch(`/restaurant/menu/extras/${ne.extra_id}`, {
              extra_name: ne.extra_name,
              price: ne.price,
              is_available: ne.is_available,
              image_url: ne.image_url || null
            });
          }
        }
      }

      // Reconcile Choices
      const newChoices = item.choices || [];
      // 1. Delete choices that are not in the updated list
      for (const orig of originalChoices) {
        if (!newChoices.some(nc => nc.choice_id === orig.choice_id)) {
          await api.delete(`/restaurant/menu/choices/${orig.choice_id}`);
        }
      }
      // 2. Add or update choices
      for (const nc of newChoices) {
        if (!nc.choice_id) {
          // Add new
          await api.post(`/restaurant/menu/items/${item.id}/choices`, {
            choice_name: nc.choice_name,
            price: nc.price ? Number(nc.price) : null,
            is_available: nc.is_available
          });
        } else {
          // Check if modified
          const orig = originalChoices.find(oc => oc.choice_id === nc.choice_id);
          if (orig && (
            orig.choice_name !== nc.choice_name || 
            orig.is_available !== nc.is_available ||
            orig.price !== nc.price
          )) {
            await api.patch(`/restaurant/menu/choices/${nc.choice_id}`, {
              choice_name: nc.choice_name,
              price: nc.price ? Number(nc.price) : null,
              is_available: nc.is_available
            });
          }
        }
      }

      // Reconcile Accompaniments
      const newAccomps = item.accompaniments || [];
      // 1. Delete accompaniments that are not in the updated list
      for (const orig of originalAccompaniments) {
        if (!newAccomps.some(na => na.accompaniment_id === orig.accompaniment_id)) {
          await api.delete(`/restaurant/menu/accompaniments/${orig.accompaniment_id}`);
        }
      }
      // 2. Add or update accompaniments
      for (const na of newAccomps) {
        if (!na.accompaniment_id) {
          // Add new
          await api.post(`/restaurant/menu/items/${item.id}/accompaniments`, {
            accompaniment_name: na.accompaniment_name,
            price: na.price || null,
            is_available: na.is_available
          });
        } else {
          // Check if modified
          const orig = originalAccompaniments.find(oa => oa.accompaniment_id === na.accompaniment_id);
          if (orig && (orig.accompaniment_name !== na.accompaniment_name || orig.price !== na.price || orig.is_available !== na.is_available)) {
            await api.patch(`/restaurant/menu/accompaniments/${na.accompaniment_id}`, {
              accompaniment_name: na.accompaniment_name,
              price: na.price || null,
              is_available: na.is_available
            });
          }
        }
      }

      await fetchMenuAndOrders();
      addNotification('Restaurant Menu Updated', `Updated menu item: ${item.name}`, 'order');
    } catch (e) {
      console.error("Error updating menu item:", e);
      addNotification('Error', `Failed to update menu item: ${item.name}`, 'order');
      throw e;
    }
  };

  const deleteMenuItem = async (id: string) => {
    try {
      const target = menu.find(m => m.id === id);
      await api.delete(`/restaurant/menu/items/${id}`);
      await fetchMenuAndOrders();
      if (target) {
        addNotification('Restaurant Menu Updated', `Removed menu item: ${target.name}`, 'order');
      }
    } catch (e) {
      console.error("Error deleting menu item:", e);
      addNotification('Error', 'Failed to delete menu item', 'order');
      throw e;
    }
  };

  const addCategory = async (name: string, description?: string) => {
    try {
      const payload = { category_name: name, description: description || '' };
      await api.post('/restaurant/menu/categories', payload);
      await fetchMenuAndOrders();
      addNotification('Menu Category Added', `Created new category: ${name}`, 'order');
    } catch (e) {
      console.error("Error adding category:", e);
      addNotification('Error', `Failed to create category: ${name}`, 'order');
      throw e;
    }
  };

  const updateCategory = async (id: number, name: string, description?: string) => {
    try {
      const payload = { category_name: name, description: description || '' };
      await api.put(`/restaurant/menu/categories/${id}`, payload);
      await fetchMenuAndOrders();
      addNotification('Menu Category Updated', `Updated category: ${name}`, 'order');
    } catch (e) {
      console.error("Error updating category:", e);
      addNotification('Error', `Failed to update category: ${name}`, 'order');
      throw e;
    }
  };

  const deleteCategory = async (id: number) => {
    try {
      const target = categories.find(c => c.category_id === id);
      const name = target ? target.category_name : `ID #${id}`;
      
      const hasItems = menu.some(item => Number(item.category_id) === id || item.category === name);
      if (hasItems) {
        throw new Error("Cannot delete category with active menu items. Please delete the items first.");
      }

      await api.delete(`/restaurant/menu/categories/${id}`);
      await fetchMenuAndOrders();
      addNotification('Menu Category Deleted', `Removed category: ${name}`, 'order');
    } catch (e: any) {
      console.error("Error deleting category:", e);
      const errorMsg = e.response?.data?.detail || e.message || 'Failed to delete category';
      addNotification('Error', errorMsg, 'order');
      throw new Error(errorMsg);
    }
  };

  const createRestaurantOrder = async (orderData: {
    customer_id?: number | null;
    seating_location?: string | null;
    delivery_option: string;
    delivery_address?: string | null;
    delivery_charge?: number | null;
    preferred_time?: string | null;
    special_instr?: string | null;
    allergy_info?: string | null;
    assigned_waiter?: number | null;
    order_made_by?: string | null;
    is_done?: boolean;
    payment_status?: string | null;
    amount_paid?: number | null;
    items: {
      menu_item_id: number;
      quantity: number;
      special_notes?: string | null;
      choice_id?: number | null;
      accompaniment_id?: number | null;
      extras?: { extra_id: number; quantity: number }[] | null;
    }[];
  }) => {
    try {
      const res = await api.post('/restaurant/orders', orderData);
      const createdId = res.data?.order_id;
      if (createdId) {
        saveOrderMetadata(createdId, {
          orderMadeBy: orderData.order_made_by || null,
          isDone: Boolean(orderData.is_done),
        });
      }
      await fetchMenuAndOrders();
      addNotification('Order Created', `Order for ${orderData.seating_location || 'Delivery'} created successfully`, 'order');
    } catch (e: any) {
      console.error("Error creating order:", e);
      const errorMsg = e.response?.data?.detail || 'Failed to create order';
      addNotification('Error', errorMsg, 'order');
      throw new Error(errorMsg);
    }
  };

  const updateRestaurantOrder = async (
    orderId: string | number,
    updateData: {
      order_status?: string | null;
      payment_status?: string | null;
      amount_paid?: number | null;
      seating_location?: string | null;
      delivery_option?: string | null;
      delivery_address?: string | null;
      delivery_charge?: number | null;
      preferred_time?: string | null;
      special_instr?: string | null;
      allergy_info?: string | null;
      assigned_waiter?: number | null;
      order_made_by?: string | null;
      is_done?: boolean;
      items?: {
        menu_item_id: number;
        quantity: number;
        special_notes?: string | null;
        choice_id?: number | null;
        accompaniment_id?: number | null;
        extras?: { extra_id: number; quantity: number }[] | null;
      }[];
    }
  ) => {
    try {
      const res = await api.patch(`/restaurant/orders/${orderId}`, updateData);
      let finalOrderId = orderId;

      // Fallback if remote backend ignores `items` on PATCH
      if (updateData.items && Array.isArray(updateData.items) && res.data && Array.isArray(res.data.items)) {
        const signature = (arr: any[]) =>
          arr
            .map((it) => `${it.menu_item_id}:${it.quantity}:${it.choice_id || ''}:${it.accompaniment_id || ''}`)
            .sort()
            .join('|');
        const expectedSig = signature(updateData.items);
        const returnedSig = signature(res.data.items);
        if (expectedSig !== returnedSig) {
          const replacementPayload = {
            customer_id: res.data.customer_id ?? null,
            seating_location: updateData.seating_location ?? res.data.seating_location ?? null,
            delivery_option: updateData.delivery_option ?? res.data.delivery_option ?? 'Premises',
            delivery_address: updateData.delivery_address ?? res.data.delivery_address ?? null,
            delivery_charge: updateData.delivery_charge ?? res.data.delivery_charge ?? null,
            preferred_time: updateData.preferred_time ?? res.data.preferred_time ?? null,
            special_instr: updateData.special_instr ?? res.data.special_instr ?? null,
            allergy_info: updateData.allergy_info ?? res.data.allergy_info ?? null,
            assigned_waiter: updateData.assigned_waiter ?? res.data.assigned_waiter ?? null,
            order_made_by: updateData.order_made_by ?? res.data.order_made_by ?? null,
            is_done: updateData.is_done ?? false,
            payment_status: updateData.payment_status ?? res.data.payment_status ?? 'Pending',
            amount_paid: updateData.amount_paid ?? res.data.amount_paid ?? 0,
            items: updateData.items,
          };
          const createdRes = await api.post('/restaurant/orders', replacementPayload);
          if (createdRes.data?.order_id) {
            finalOrderId = createdRes.data.order_id;
            await api.delete(`/restaurant/orders/${orderId}/hard`).catch(() => {});
          }
        }
      }

      saveOrderMetadata(finalOrderId, {
        ...(updateData.order_made_by !== undefined ? { orderMadeBy: updateData.order_made_by } : {}),
        ...(updateData.is_done !== undefined ? { isDone: updateData.is_done } : {}),
      });

      await fetchMenuAndOrders();
      addNotification('Order Updated', `Order #${finalOrderId} was updated successfully`, 'order');
    } catch (e: any) {
      console.error("Error updating order:", e);
      const errorMsg = e.response?.data?.detail || 'Failed to update order';
      addNotification('Error', errorMsg, 'order');
      throw new Error(errorMsg);
    }
  };

  const cancelRestaurantOrder = async (orderId: string | number, reason?: string) => {
    try {
      const url = reason ? `/restaurant/orders/${orderId}?reason=${encodeURIComponent(reason)}` : `/restaurant/orders/${orderId}`;
      await api.delete(url);
      await fetchMenuAndOrders();
      addNotification('Order Cancelled', `Order #${orderId} was cancelled`, 'order');
    } catch (e: any) {
      console.error("Error cancelling order:", e);
      const errorMsg = e.response?.data?.detail || 'Failed to cancel order';
      addNotification('Error', errorMsg, 'order');
      throw new Error(errorMsg);
    }
  };

  return {
    menu,
    orders,
    categories,
    isLoading,
    placeOrder,
    updateOrderStatus,
    addMenuItem,
    updateMenuItem,
    deleteMenuItem,
    addCategory,
    updateCategory,
    deleteCategory,
    createRestaurantOrder,
    updateRestaurantOrder,
    cancelRestaurantOrder,
  };
};
