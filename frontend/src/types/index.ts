// ── Core domain types ──────────────────────────────────────────────────────────

export interface DietaryFlags {
  isVegan: boolean;
  isVegetarian: boolean;
  isGlutenFree: boolean;
  isDairyFree: boolean;
  isKeto: boolean;
}

export interface TranslationResult {
  name: string;
  description: string;
  error?: string;
}

export type LanguageCode = 'es' | 'de' | 'ja' | 'zh' | 'fr' | 'ko' | 'mi';

export interface MenuItem {
  menuId: string;
  itemId: string;
  cafeId: string;
  dishName: string;
  description: string;
  allergens: AllergenType[];
  dietaryFlags: DietaryFlags;
  price?: string;
  pealCompliance?: {
    compliant: boolean;
    guidance?: string;
  };
  translations?: Record<LanguageCode, TranslationResult>;
  processingStatus: ProcessingStatus;
  imageUrl?: string;
}

export type AllergenType =
  | 'Gluten'
  | 'Milk'
  | 'Eggs'
  | 'Fish'
  | 'Shellfish'
  | 'Tree Nuts'
  | 'Peanuts'
  | 'Soybeans'
  | 'Sesame Seeds'
  | 'Lupin'
  | 'Sulphites';

export type ProcessingStatus =
  | 'PENDING_UPLOAD'
  | 'OCR_IN_PROGRESS'
  | 'OCR_COMPLETE'
  | 'ALLERGEN_IN_PROGRESS'
  | 'ALLERGEN_COMPLETE'
  | 'TRANSLATION_IN_PROGRESS'
  | 'COMPLETE'
  | 'FAILED';

export interface ProcessingJob {
  jobId: string;
  menuId: string;
  cafeId: string;
  status: ProcessingStatus;
  steps: {
    ocr: 'PENDING' | 'IN_PROGRESS' | 'COMPLETE' | 'FAILED';
    allergen: 'PENDING' | 'IN_PROGRESS' | 'COMPLETE' | 'FAILED';
    translate: 'PENDING' | 'IN_PROGRESS' | 'COMPLETE' | 'FAILED';
  };
  createdAt: string;
  completedAt?: string;
}

export interface Menu {
  menuId: string;
  cafeId: string;
  uploadDate: string;
  processingStatus: ProcessingStatus;
  items?: MenuItem[];
}

export interface DietFilter {
  vegan: boolean;
  glutenFree: boolean;
  dairyFree: boolean;
  keto: boolean;
}

export interface Language {
  code: string;
  name: string;
  flag: string;
  nativeName: string;
}

// ── Language config (matching PDF screenshot) ─────────────────────────────────
export const SUPPORTED_LANGUAGES: Language[] = [
  { code: 'en',  name: 'English (NZ)',          flag: '🇳🇿', nativeName: 'English' },
  { code: 'es',  name: 'Spanish',               flag: '🇪🇸', nativeName: 'Español' },
  { code: 'de',  name: 'German',                flag: '🇩🇪', nativeName: 'Deutsch' },
  { code: 'ja',  name: 'Japanese',              flag: '🇯🇵', nativeName: '日本語' },
  { code: 'zh',  name: 'Mandarin Chinese',      flag: '🇨🇳', nativeName: '中文' },
  { code: 'fr',  name: 'French',                flag: '🇫🇷', nativeName: 'Français' },
  { code: 'mi',  name: 'Māori',                 flag: '🇳🇿', nativeName: 'Māori' },
  { code: 'ko',  name: 'Korean',                flag: '🇰🇷', nativeName: '한국어' },
];

// ── Allergen display config ────────────────────────────────────────────────────
export const ALLERGEN_CONFIG: Record<AllergenType, { icon: string; color: string; bg: string }> = {
  'Gluten':       { icon: '🌾', color: '#92400e', bg: '#fef3c7' },
  'Milk':         { icon: '🥛', color: '#1e40af', bg: '#dbeafe' },
  'Eggs':         { icon: '🥚', color: '#854d0e', bg: '#fef9c3' },
  'Fish':         { icon: '🐟', color: '#164e63', bg: '#cffafe' },
  'Shellfish':    { icon: '🦐', color: '#9f1239', bg: '#ffe4e6' },
  'Tree Nuts':    { icon: '🌰', color: '#7c2d12', bg: '#ffedd5' },
  'Peanuts':      { icon: '🥜', color: '#713f12', bg: '#fef9c3' },
  'Soybeans':     { icon: '🫘', color: '#365314', bg: '#f0fdf4' },
  'Sesame Seeds': { icon: '🌱', color: '#166534', bg: '#dcfce7' },
  'Lupin':        { icon: '🌼', color: '#7e22ce', bg: '#f3e8ff' },
  'Sulphites':    { icon: '⚗️', color: '#374151', bg: '#f3f4f6' },
};
