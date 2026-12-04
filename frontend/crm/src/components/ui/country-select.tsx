import React, { useState, useMemo, useRef, useEffect } from 'react';
import { ChevronDown, Check, Globe, Plus, Search, X } from 'lucide-react';
import { cn } from '@/lib/utils';
import { COUNTRIES } from '@/constants/countries';

const CUSTOM_COUNTRIES_STORAGE_KEY = 'seyeya_custom_countries';

export interface CountrySelectProps {
  value: string;
  onChange: (value: string) => void;
  placeholder?: string;
  disabled?: boolean;
  required?: boolean;
  maxLength?: number;
  className?: string;
  id?: string;
  name?: string;
}

function loadSavedCustomCountries(): string[] {
  try {
    const raw = localStorage.getItem(CUSTOM_COUNTRIES_STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed)
      ? parsed.filter((item): item is string => typeof item === 'string' && item.trim().length > 0)
      : [];
  } catch {
    return [];
  }
}

export const CountrySelect: React.FC<CountrySelectProps> = ({
  value,
  onChange,
  placeholder = 'Select or type country...',
  disabled = false,
  required = false,
  maxLength = 100,
  className,
  id,
  name,
}) => {
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState('');
  const [highlightedIndex, setHighlightedIndex] = useState(0);
  const [customCountries, setCustomCountries] = useState<string[]>(loadSavedCustomCountries);

  const containerRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);
  const listRef = useRef<HTMLDivElement>(null);

  const allCountries = useMemo(() => {
    const seen = new Set<string>();
    const combined: string[] = [];

    for (const country of [...COUNTRIES, ...customCountries]) {
      const normalized = country.trim();
      const key = normalized.toLowerCase();
      if (normalized && !seen.has(key)) {
        seen.add(key);
        combined.push(normalized);
      }
    }

    return combined.sort((a, b) => a.localeCompare(b));
  }, [customCountries]);

  const trimmedQuery = query.trim();

  const filteredCountries = useMemo(() => {
    if (!trimmedQuery) return allCountries;
    const q = trimmedQuery.toLowerCase();
    const startsWithMatches: string[] = [];
    const containsMatches: string[] = [];

    for (const country of allCountries) {
      const lower = country.toLowerCase();
      if (lower.startsWith(q)) {
        startsWithMatches.push(country);
      } else if (lower.includes(q)) {
        containsMatches.push(country);
      }
    }

    return [...startsWithMatches, ...containsMatches];
  }, [allCountries, trimmedQuery]);

  const hasExactMatch = useMemo(() => {
    if (!trimmedQuery) return true;
    const q = trimmedQuery.toLowerCase();
    return allCountries.some((c) => c.toLowerCase() === q);
  }, [allCountries, trimmedQuery]);

  const canAddCustom = trimmedQuery.length > 0 && !hasExactMatch;
  const totalOptions = filteredCountries.length + (canAddCustom ? 1 : 0);
  const activeIndex = totalOptions > 0 ? Math.min(highlightedIndex, totalOptions - 1) : 0;

  // Close when clicking outside
  useEffect(() => {
    if (!open) return;

    const handleClickOutside = (event: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(event.target as Node)) {
        setOpen(false);
      }
    };

    document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, [open]);

  // Focus search input when opening
  useEffect(() => {
    if (open) {
      const timer = setTimeout(() => {
        inputRef.current?.focus();
      }, 0);
      return () => clearTimeout(timer);
    }
  }, [open]);

  // Scroll highlighted option into view during keyboard navigation
  useEffect(() => {
    if (!open || !listRef.current) return;
    const item = listRef.current.querySelector<HTMLElement>(
      `[data-option-index="${activeIndex}"]`
    );
    item?.scrollIntoView({ block: 'nearest' });
  }, [open, activeIndex]);

  const handleToggleOpen = () => {
    if (disabled) return;
    if (!open) {
      setQuery('');
      setHighlightedIndex(0);
    }
    setOpen((prev) => !prev);
  };

  const handleSelectCountry = (country: string) => {
    onChange(country);
    setQuery('');
    setOpen(false);
  };

  const handleAddCustomCountry = (rawName: string) => {
    const cleaned = rawName.trim().slice(0, maxLength);
    if (!cleaned) return;

    const existing = allCountries.find((c) => c.toLowerCase() === cleaned.toLowerCase());
    if (existing) {
      handleSelectCountry(existing);
      return;
    }

    const updated = [...customCountries, cleaned];
    setCustomCountries(updated);
    try {
      localStorage.setItem(CUSTOM_COUNTRIES_STORAGE_KEY, JSON.stringify(updated));
    } catch {
      // Ignore storage quota / privacy mode errors
    }
    handleSelectCountry(cleaned);
  };

  const handleClear = (e: React.MouseEvent) => {
    e.stopPropagation();
    onChange('');
  };

  const handleKeyDown = (e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.key === 'Escape') {
      e.preventDefault();
      e.stopPropagation();
      e.nativeEvent.stopImmediatePropagation();
      setOpen(false);
      return;
    }

    if (e.key === 'ArrowDown') {
      e.preventDefault();
      if (totalOptions > 0) {
        setHighlightedIndex((activeIndex + 1) % totalOptions);
      }
      return;
    }

    if (e.key === 'ArrowUp') {
      e.preventDefault();
      if (totalOptions > 0) {
        setHighlightedIndex((activeIndex - 1 + totalOptions) % totalOptions);
      }
      return;
    }

    if (e.key === 'Enter') {
      e.preventDefault();
      if (activeIndex < filteredCountries.length) {
        handleSelectCountry(filteredCountries[activeIndex]);
      } else if (canAddCustom) {
        handleAddCustomCountry(trimmedQuery);
      }
    }
  };

  return (
    <div ref={containerRef} className={cn('relative w-full', className)}>
      <button
        id={id}
        type="button"
        disabled={disabled}
        aria-haspopup="listbox"
        aria-expanded={open}
        onClick={handleToggleOpen}
        className={cn(
          'w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 px-3 py-2.5 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-violet-600 dark:focus:border-violet-500 font-semibold font-sans flex items-center justify-between gap-2 transition-colors text-left',
          disabled ? 'opacity-50 cursor-not-allowed' : 'cursor-pointer',
          open && 'border-violet-600 dark:border-violet-500'
        )}
      >
        <span className="flex items-center gap-2 min-w-0 flex-1">
          <Globe className="h-3.5 w-3.5 text-violet-600 dark:text-violet-400 shrink-0" />
          <span
            className={cn(
              'truncate',
              !value && 'text-zinc-400 dark:text-zinc-500 font-medium'
            )}
          >
            {value || placeholder}
          </span>
        </span>

        <span className="flex items-center gap-1 shrink-0">
          {value && !required && !disabled && (
            <span
              role="button"
              tabIndex={0}
              onClick={handleClear}
              onKeyDown={(e) => {
                if (e.key === 'Enter' || e.key === ' ') {
                  e.preventDefault();
                  e.stopPropagation();
                  onChange('');
                }
              }}
              className="p-0.5 rounded-full hover:bg-zinc-100 dark:hover:bg-zinc-800 text-zinc-400 hover:text-zinc-600 dark:hover:text-zinc-300 transition-colors"
              title="Clear country"
            >
              <X className="h-3.5 w-3.5" />
            </span>
          )}
          <ChevronDown
            className={cn(
              'h-3.5 w-3.5 text-zinc-400 transition-transform duration-150',
              open && 'rotate-180 text-violet-600 dark:text-violet-400'
            )}
          />
        </span>
      </button>

      {name && <input type="hidden" name={name} value={value} />}

      {open && (
        <div
          className="absolute left-0 right-0 top-full mt-1.5 z-50 rounded-2xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 shadow-2xl overflow-hidden"
          role="listbox"
        >
          {/* Search / Custom Country Input */}
          <div className="p-2 border-b border-zinc-100 dark:border-zinc-800/80 bg-zinc-50/70 dark:bg-zinc-950/40">
            <div className="relative flex items-center">
              <Search className="h-3.5 w-3.5 text-zinc-400 absolute left-2.5 pointer-events-none" />
              <input
                ref={inputRef}
                type="text"
                value={query}
                maxLength={maxLength}
                onChange={(e) => {
                  setQuery(e.target.value);
                  setHighlightedIndex(0);
                }}
                onKeyDown={handleKeyDown}
                placeholder="Search or type a country..."
                className="w-full rounded-xl border border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900 pl-8 pr-7 py-2 text-xs text-foreground dark:text-zinc-50 outline-hidden focus:border-violet-600 dark:focus:border-violet-500 font-medium font-sans"
              />
              {query && (
                <button
                  type="button"
                  onClick={() => {
                    setQuery('');
                    inputRef.current?.focus();
                  }}
                  className="absolute right-2 p-0.5 rounded-full text-zinc-400 hover:text-zinc-600 dark:hover:text-zinc-300 cursor-pointer"
                  aria-label="Clear search"
                >
                  <X className="h-3 w-3" />
                </button>
              )}
            </div>
          </div>

          {/* Country Options List */}
          <div ref={listRef} className="max-h-52 overflow-y-auto p-1.5 space-y-0.5">
            {filteredCountries.map((country, idx) => {
              const isSelected = value.toLowerCase() === country.toLowerCase();
              const isHighlighted = activeIndex === idx;

              return (
                <button
                  key={country}
                  type="button"
                  role="option"
                  data-option-index={idx}
                  aria-selected={isSelected}
                  onMouseEnter={() => setHighlightedIndex(idx)}
                  onClick={() => handleSelectCountry(country)}
                  className={cn(
                    'w-full flex items-center justify-between gap-2 px-2.5 py-2 rounded-xl text-xs font-semibold text-left transition-colors cursor-pointer font-sans',
                    isSelected
                      ? 'bg-violet-600/10 dark:bg-violet-500/20 text-violet-700 dark:text-violet-300'
                      : isHighlighted
                        ? 'bg-zinc-100 dark:bg-zinc-800 text-zinc-900 dark:text-zinc-50'
                        : 'text-zinc-700 dark:text-zinc-200 hover:bg-zinc-100 dark:hover:bg-zinc-800'
                  )}
                >
                  <span className="truncate">{country}</span>
                  {isSelected && (
                    <Check className="h-3.5 w-3.5 text-violet-600 dark:text-violet-400 shrink-0" />
                  )}
                </button>
              );
            })}

            {filteredCountries.length === 0 && !canAddCustom && (
              <div className="px-3 py-4 text-center text-xs text-zinc-400 dark:text-zinc-500">
                No countries found.
              </div>
            )}
          </div>

          {/* Add Custom Country Footer */}
          {canAddCustom ? (
            <div className="p-1.5 border-t border-zinc-100 dark:border-zinc-800/80 bg-zinc-50/70 dark:bg-zinc-950/40">
              <button
                type="button"
                onMouseEnter={() => setHighlightedIndex(filteredCountries.length)}
                onClick={() => handleAddCustomCountry(trimmedQuery)}
                className={cn(
                  'w-full flex items-center gap-2 px-2.5 py-2 rounded-xl text-xs font-bold text-left transition-colors cursor-pointer font-sans',
                  activeIndex === filteredCountries.length
                    ? 'bg-violet-600 text-white'
                    : 'bg-violet-600/10 dark:bg-violet-500/20 text-violet-700 dark:text-violet-300 hover:bg-violet-600 hover:text-white'
                )}
              >
                <Plus className="h-3.5 w-3.5 shrink-0" />
                <span className="truncate">
                  Add &ldquo;{trimmedQuery}&rdquo;
                </span>
              </button>
            </div>
          ) : (
            <div className="px-3 py-1.5 border-t border-zinc-100 dark:border-zinc-800/80 bg-zinc-50/50 dark:bg-zinc-950/30 text-[10px] text-zinc-400 dark:text-zinc-500 font-medium">
              Not listed? Type a country name above to add it.
            </div>
          )}
        </div>
      )}
    </div>
  );
};
export default CountrySelect;
