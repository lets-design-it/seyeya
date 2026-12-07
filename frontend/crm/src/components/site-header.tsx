import { Separator } from "@/components/ui/separator"
import { SidebarTrigger } from "@/components/ui/sidebar"
import { useTheme } from "@/context/ThemeContext"
import { useCurrency } from "@/context/CurrencyContext"
import { useAuth } from "@/context/AuthContext"
import {
  Sun,
  Moon,
  Coins,
  ChevronDown,
  BarChart3,
  ShieldCheck,
  UserPlus,
  Settings as SettingsIcon,
  Users,
  Plus
} from "lucide-react"
import { useEffect, useState } from "react"
import { EATClock } from "./EATClock"
import { NotificationBell } from "./NotificationBell"

interface SiteHeaderProps {
  activeTab: string;
  setActiveTab?: (tab: string) => void;
}

export function SiteHeader({ activeTab, setActiveTab }: SiteHeaderProps) {
  const { theme, setTheme } = useTheme();
  const { currency, setCurrency, usdRate } = useCurrency();
  const { canAccessPage } = useAuth();
  const [isMounted, setIsMounted] = useState(false);
  const [openMenu, setOpenMenu] = useState<'currency' | 'reports' | 'staff' | 'settings' | null>(null);

  useEffect(() => {
    setIsMounted(true);
  }, []);

  const navigateTo = (tab: string) => {
    setOpenMenu(null);
    if (setActiveTab) {
      setActiveTab(tab);
    } else {
      window.dispatchEvent(new CustomEvent('seyeya_navigate_tab', { detail: tab }));
    }
  };

  const handleOpenAddStaff = () => {
    setOpenMenu(null);
    sessionStorage.setItem('seyeya_open_add_staff', '1');
    navigateTo('users');
    setTimeout(() => {
      window.dispatchEvent(new CustomEvent('seyeya_open_add_staff'));
    }, 0);
  };

  const getTabLabel = (tab: string) => {
    if (tab.startsWith('orders-')) return 'Orders'
    if (tab.startsWith('rooms-')) return 'Rooms'
    if (tab.startsWith('conferences-')) return 'Conferences'
    if (tab === 'reports' || tab.startsWith('reports-')) return 'Reports'
    if (tab === 'settings-permissions') return 'Permissions'
    if (tab.startsWith('settings-')) return 'Settings'
    switch (tab) {
      case 'overview': return 'Dashboard'
      case 'orders': return 'Orders'
      case 'rooms': return 'Rooms'
      case 'conferences': return 'Conferences'
      case 'clients': return 'Guests'
      case 'menu-editor': return 'Menu'
      case 'reports': return 'Reports'
      case 'users': return 'Staff'
      case 'settings': return 'Settings'
      default: return 'Seyeya CRM'
    }
  }

  const toggleTheme = () => {
    if (theme === 'system') {
      const isDarkSystem = window.matchMedia('(prefers-color-scheme: dark)').matches;
      setTheme(isDarkSystem ? 'light' : 'dark');
    } else {
      setTheme(theme === 'dark' ? 'light' : 'dark');
    }
  };

  const isDark = isMounted && (
    theme === 'dark' ||
    (theme === 'system' && window.matchMedia('(prefers-color-scheme: dark)').matches)
  );

  const reportItems = [
    { id: 'reports-executive', label: 'Executive Overview' },
    { id: 'reports-staff', label: 'Staff Performance' },
    { id: 'reports-guests', label: 'Guest 360 & Origins' },
    { id: 'reports-channels', label: 'Sales Channels' },
    { id: 'reports-vat', label: 'Financial & VAT' },
  ].filter(item => canAccessPage(item.id));

  const settingsItems = [
    { id: 'settings-profile', label: 'Profile' },
    { id: 'settings-hotel', label: 'Hotel Details' },
    { id: 'settings-permissions', label: 'Role Permissions' },
    { id: 'settings-theme', label: 'Theme' },
    { id: 'settings-notifications', label: 'Notifications' },
  ].filter(item => canAccessPage(item.id));

  const isReportsActive = activeTab === 'reports' || activeTab.startsWith('reports-');
  const isPermissionsActive = activeTab === 'settings-permissions';
  const isStaffActive = activeTab === 'users';
  const isSettingsActive = activeTab === 'settings' || (activeTab.startsWith('settings-') && activeTab !== 'settings-permissions');

  return (
    <header className="flex h-16 shrink-0 items-center border-b transition-[width,height] ease-linear bg-card text-card-foreground">
      {openMenu && (
        <div
          className="fixed inset-0 z-40"
          onClick={() => setOpenMenu(null)}
        />
      )}

      <div className="flex w-full items-center justify-between gap-2 px-4 lg:px-6">
        {/* Left Section */}
        <div className="flex items-center gap-1 lg:gap-2 min-w-0">
          <SidebarTrigger className="-ml-1 cursor-pointer text-muted-foreground hover:text-foreground shrink-0" />
          <Separator
            orientation="vertical"
            className="mx-2 data-[orientation=vertical]:h-4 shrink-0"
          />
          <div className="flex items-center gap-2.5 min-w-0">
            <h1 className="text-xs font-bold tracking-wider uppercase text-foreground truncate">
              {getTabLabel(activeTab)}
            </h1>
            <div className="hidden xl:block h-4 w-px bg-border" />
            <div className="hidden xl:flex items-center gap-1.5 text-xs text-zinc-500 dark:text-zinc-400">
              <span className="h-1.5 w-1.5 rounded-full bg-emerald-500 animate-pulse" />
              <span>Live Console Node</span>
            </div>
          </div>
        </div>

        {/* Right Section - Header Admin Links, Clock, Currency Switcher, Notification Bell & Theme Switcher */}
        <div className="flex items-center gap-1.5 sm:gap-2 shrink-0">
          {/* Quick Header Navigation: Reports, Permissions, Staff Addition, Settings */}
          <nav className="flex items-center gap-1 sm:gap-1.5 mr-1">
            {canAccessPage('reports') && (
              <div className="relative">
                <button
                  type="button"
                  onClick={() => setOpenMenu(openMenu === 'reports' ? null : 'reports')}
                  title="Reports & Analytics"
                  className={`flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg border text-xs font-semibold transition-all cursor-pointer shadow-xs ${
                    isReportsActive
                      ? 'bg-[#0A2540] text-[#D4AF37] border-[#D4AF37]/50 dark:bg-[#D4AF37] dark:text-[#0A192F]'
                      : 'border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 text-zinc-700 dark:text-zinc-300 hover:bg-zinc-50 dark:hover:bg-zinc-850'
                  }`}
                >
                  <BarChart3 className="h-3.5 w-3.5 shrink-0" />
                  <span className="hidden md:inline">Reports</span>
                  <ChevronDown className="h-3 w-3 opacity-65 hidden sm:inline" />
                </button>

                {openMenu === 'reports' && (
                  <div className="absolute right-0 mt-2 w-52 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 shadow-xl z-50 p-1 text-xs">
                    <div className="px-2.5 py-1.5 text-[10px] font-bold uppercase tracking-wider text-zinc-400 border-b border-zinc-100 dark:border-zinc-800">
                      Reports & Analytics
                    </div>
                    {reportItems.map(item => (
                      <button
                        key={item.id}
                        type="button"
                        onClick={() => navigateTo(item.id)}
                        className={`w-full flex items-center justify-between px-2.5 py-2 rounded-lg transition-colors text-left cursor-pointer ${
                          activeTab === item.id || (activeTab === 'reports' && item.id === 'reports-executive')
                            ? 'bg-[#0A2540]/10 dark:bg-[#D4AF37]/15 text-[#0A2540] dark:text-[#D4AF37] font-bold'
                            : 'text-zinc-700 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-zinc-800'
                        }`}
                      >
                        <span>{item.label}</span>
                      </button>
                    ))}
                  </div>
                )}
              </div>
            )}

            {canAccessPage('settings-permissions') && (
              <button
                type="button"
                onClick={() => navigateTo('settings-permissions')}
                title="Role Permissions"
                className={`flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg border text-xs font-semibold transition-all cursor-pointer shadow-xs ${
                  isPermissionsActive
                    ? 'bg-[#0A2540] text-[#D4AF37] border-[#D4AF37]/50 dark:bg-[#D4AF37] dark:text-[#0A192F]'
                    : 'border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 text-zinc-700 dark:text-zinc-300 hover:bg-zinc-50 dark:hover:bg-zinc-850'
                }`}
              >
                <ShieldCheck className="h-3.5 w-3.5 shrink-0" />
                <span className="hidden md:inline">Permissions</span>
              </button>
            )}

            {canAccessPage('users') && (
              <div className="relative">
                <button
                  type="button"
                  onClick={() => setOpenMenu(openMenu === 'staff' ? null : 'staff')}
                  title="Staff Management & Add Staff"
                  className={`flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg border text-xs font-semibold transition-all cursor-pointer shadow-xs ${
                    isStaffActive
                      ? 'bg-[#0A2540] text-[#D4AF37] border-[#D4AF37]/50 dark:bg-[#D4AF37] dark:text-[#0A192F]'
                      : 'border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 text-zinc-700 dark:text-zinc-300 hover:bg-zinc-50 dark:hover:bg-zinc-850'
                  }`}
                >
                  <UserPlus className="h-3.5 w-3.5 shrink-0" />
                  <span className="hidden md:inline">Staff</span>
                  <ChevronDown className="h-3 w-3 opacity-65 hidden sm:inline" />
                </button>

                {openMenu === 'staff' && (
                  <div className="absolute right-0 mt-2 w-48 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 shadow-xl z-50 p-1 text-xs">
                    <div className="px-2.5 py-1.5 text-[10px] font-bold uppercase tracking-wider text-zinc-400 border-b border-zinc-100 dark:border-zinc-800">
                      Staff Management
                    </div>
                    <button
                      type="button"
                      onClick={() => navigateTo('users')}
                      className={`w-full flex items-center gap-2 px-2.5 py-2 rounded-lg transition-colors text-left cursor-pointer ${
                        isStaffActive
                          ? 'bg-[#0A2540]/10 dark:bg-[#D4AF37]/15 text-[#0A2540] dark:text-[#D4AF37] font-bold'
                          : 'text-zinc-700 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-zinc-800'
                      }`}
                    >
                      <Users className="h-3.5 w-3.5" />
                      <span>Staff Directory</span>
                    </button>
                    <button
                      type="button"
                      onClick={handleOpenAddStaff}
                      className="w-full flex items-center gap-2 px-2.5 py-2 rounded-lg transition-colors text-left cursor-pointer text-emerald-700 dark:text-emerald-400 hover:bg-emerald-50 dark:hover:bg-emerald-950/40 font-semibold"
                    >
                      <Plus className="h-3.5 w-3.5" />
                      <span>Add Staff Member</span>
                    </button>
                  </div>
                )}
              </div>
            )}

            {canAccessPage('settings') && (
              <div className="relative">
                <button
                  type="button"
                  onClick={() => setOpenMenu(openMenu === 'settings' ? null : 'settings')}
                  title="Settings"
                  className={`flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg border text-xs font-semibold transition-all cursor-pointer shadow-xs ${
                    isSettingsActive
                      ? 'bg-[#0A2540] text-[#D4AF37] border-[#D4AF37]/50 dark:bg-[#D4AF37] dark:text-[#0A192F]'
                      : 'border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 text-zinc-700 dark:text-zinc-300 hover:bg-zinc-50 dark:hover:bg-zinc-850'
                  }`}
                >
                  <SettingsIcon className="h-3.5 w-3.5 shrink-0" />
                  <span className="hidden md:inline">Settings</span>
                  <ChevronDown className="h-3 w-3 opacity-65 hidden sm:inline" />
                </button>

                {openMenu === 'settings' && (
                  <div className="absolute right-0 mt-2 w-48 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 shadow-xl z-50 p-1 text-xs">
                    <div className="px-2.5 py-1.5 text-[10px] font-bold uppercase tracking-wider text-zinc-400 border-b border-zinc-100 dark:border-zinc-800">
                      Settings
                    </div>
                    {settingsItems.map(item => (
                      <button
                        key={item.id}
                        type="button"
                        onClick={() => navigateTo(item.id)}
                        className={`w-full flex items-center justify-between px-2.5 py-2 rounded-lg transition-colors text-left cursor-pointer ${
                          activeTab === item.id || (activeTab === 'settings' && item.id === 'settings-profile')
                            ? 'bg-[#0A2540]/10 dark:bg-[#D4AF37]/15 text-[#0A2540] dark:text-[#D4AF37] font-bold'
                            : 'text-zinc-700 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-zinc-800'
                        }`}
                      >
                        <span>{item.label}</span>
                      </button>
                    ))}
                  </div>
                )}
              </div>
            )}
          </nav>

          <div className="hidden sm:block h-5 w-px bg-border" />

          <EATClock />

          {/* Top Bar Currency Selector */}
          <div className="relative">
            <button
              onClick={() => setOpenMenu(openMenu === 'currency' ? null : 'currency')}
              title={`Display Currency (${currency}). Exchange Rate: 1 USD = ${usdRate.toLocaleString()} UGX`}
              className="flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg border border-emerald-500/30 bg-emerald-500/5 hover:bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 font-semibold text-xs transition-all duration-200 cursor-pointer shadow-xs"
            >
              <Coins className="h-3.5 w-3.5" />
              <span>{currency === 'UGX' ? '🇺🇬 UGX' : '🇺🇸 USD'}</span>
              <ChevronDown className="h-3 w-3 opacity-60" />
            </button>

            {openMenu === 'currency' && (
              <div className="absolute right-0 mt-2 w-48 rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 shadow-xl z-50 p-1 text-xs">
                <div className="px-2.5 py-1.5 text-[10px] font-bold uppercase tracking-wider text-zinc-400 border-b border-zinc-100 dark:border-zinc-800">
                  Display Currency
                </div>
                <button
                  onClick={() => { setCurrency('UGX'); setOpenMenu(null); }}
                  className={`w-full flex items-center justify-between px-2.5 py-2 rounded-lg transition-colors text-left ${
                    currency === 'UGX' ? 'bg-emerald-50 dark:bg-emerald-950/40 text-emerald-600 dark:text-emerald-400 font-bold' : 'text-zinc-700 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-zinc-800'
                  }`}
                >
                  <span className="flex items-center gap-2">
                    <span className="text-base">🇺🇬</span>
                    <span>UGX (Shillings)</span>
                  </span>
                  <span className="text-[10px] opacity-70">Base</span>
                </button>
                <button
                  onClick={() => { setCurrency('USD'); setOpenMenu(null); }}
                  className={`w-full flex items-center justify-between px-2.5 py-2 rounded-lg transition-colors text-left ${
                    currency === 'USD' ? 'bg-emerald-50 dark:bg-emerald-950/40 text-emerald-600 dark:text-emerald-400 font-bold' : 'text-zinc-700 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-zinc-800'
                  }`}
                >
                  <span className="flex items-center gap-2">
                    <span className="text-base">🇺🇸</span>
                    <span>USD (Dollars)</span>
                  </span>
                  <span className="text-[10px] opacity-70">Converted</span>
                </button>
                <div className="mt-1 pt-1.5 px-2.5 pb-1 border-t border-zinc-100 dark:border-zinc-800 text-[10px] text-zinc-400">
                  Rate: 1 USD = {usdRate.toLocaleString()} UGX
                </div>
              </div>
            )}
          </div>

          {/* Header Notification Bell connected to backend */}
          <NotificationBell />

          <button
            onClick={toggleTheme}
            className="p-2 rounded-lg border border-zinc-200 dark:border-zinc-800 text-zinc-500 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100 bg-white dark:bg-zinc-900 hover:bg-zinc-50 dark:hover:bg-zinc-850 transition-all duration-200 cursor-pointer shadow-xs"
            aria-label="Toggle Theme"
          >
            {isDark ? (
              <Sun className="h-4 w-4 transition-transform duration-300 rotate-0 scale-100" />
            ) : (
              <Moon className="h-4 w-4 transition-transform duration-300 rotate-0 scale-100" />
            )}
          </button>
        </div>
      </div>
    </header>
  )
}

