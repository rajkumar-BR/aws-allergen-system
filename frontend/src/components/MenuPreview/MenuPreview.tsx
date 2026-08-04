import React, { useState, useMemo, useEffect } from 'react';
import { Search, SlidersHorizontal } from 'lucide-react';
import { MenuItem, DietFilter, SUPPORTED_LANGUAGES } from '../../types';
import MenuCard from './MenuCard';
import DietFilterPanel from '../DietFilter/DietFilter';
import LanguageSelector from '../LanguageSelector/LanguageSelector';
import { getMenuItems } from '../../services/api';
import { LanguageCode } from '../../types';

interface MenuPreviewProps {
  menuId?: string;
  cafeId: string;
}

// ── Sample data so students see the UI working without a backend ───────────────
const SAMPLE_ITEMS: MenuItem[] = [
  {
    menuId: 'demo', itemId: 'item-1', cafeId: 'demo',
    dishName: 'Aged Ribeye Steak with Herb Butter',
    description: 'Premium aged beef ribeye with herb butter, served with roasted seasonal vegetables and red wine jus.',
    allergens: ['Milk'],
    dietaryFlags: { isVegan: false, isVegetarian: false, isGlutenFree: true, isDairyFree: false, isKeto: true },
    price: '$42.00',
    pealCompliance: { compliant: true },
    processingStatus: 'COMPLETE',
    translations: {
      ja: { name: '熟成リブアイステーキとハーブバター', description: '熟成リブアイステーキ、ハーブバター添え、季節の野菜のロースト、赤ワインジュ。' },
      es: { name: 'Bife Ribeye Añejado con Mantequilla de Hierbas', description: 'Bife ribeye premium añejado con mantequilla de hierbas, vegetales de temporada asados y jugo de vino tinto.' },
      de: { name: 'Gereiftes Ribeye-Steak mit Kräuterbutter', description: 'Premium gereiftes Ribeye mit Kräuterbutter, geröstetem saisonalen Gemüse und Rotwein-Jus.' },
      zh: { name: '陈年肋眼牛排配香草黄油', description: '优质陈年肋眼牛排配香草黄油、时令烤蔬菜和红酒汁。' },
      fr: { name: 'Entrecôte Vieilli avec Beurre aux Herbes', description: '' },
      mi: { name: 'Tītī Ribeye Taikura me te Pata Otaota', description: '' },
      ko: { name: '숙성 립아이 스테이크와 허브 버터', description: '' },
    },
  },
  {
    menuId: 'demo', itemId: 'item-2', cafeId: 'demo',
    dishName: 'Creamy Seafood Chowder',
    description: 'Crafted seafood chowder with clam, salmon, cream and sautéed vegetables. Gluten-free bread on the side.',
    allergens: ['Milk', 'Fish', 'Shellfish'],
    dietaryFlags: { isVegan: false, isVegetarian: false, isGlutenFree: true, isDairyFree: false, isKeto: false },
    price: '$22.00',
    pealCompliance: { compliant: true },
    processingStatus: 'COMPLETE',
    translations: {
      ja: { name: 'シーフードグリーミーチャウダー', description: 'クラムとサーモン、クリームと炒め野菜のクラフトシーフードチャウダー。' },
      es: { name: 'Chowder de Mariscos Cremoso', description: 'Chowder de mariscos artesanal con almeja, salmón, crema y verduras salteadas.' },
      de: { name: 'Cremige Meeresfrüchte-Chowder', description: 'Handgemachter Meeresfrüchte-Chowder mit Muscheln, Lachs, Sahne und sautierten Gemüsen.' },
      zh: { name: '奶油海鲜浓汤', description: '精制海鲜浓汤，含蛤蜊、三文鱼、奶油和炒蔬菜。' },
      fr: { name: 'Chowder de Fruits de Mer Crémeux', description: '' },
      mi: { name: 'Hōpua Kaimoana Miraka', description: '' },
      ko: { name: '크리미 해산물 차우더', description: '' },
    },
  },
  {
    menuId: 'demo', itemId: 'item-3', cafeId: 'demo',
    dishName: 'Avocado & Poached Egg Toast',
    description: 'Sourdough toast with smashed avocado, two poached eggs, feta crumble and dukkah.',
    allergens: ['Gluten', 'Eggs', 'Milk', 'Sesame Seeds', 'Tree Nuts'],
    dietaryFlags: { isVegan: false, isVegetarian: true, isGlutenFree: false, isDairyFree: false, isKeto: false },
    price: '$18.50',
    pealCompliance: { compliant: true },
    processingStatus: 'COMPLETE',
    translations: {
      ja: { name: 'アボカドとポーチドエッグトースト', description: 'サワードウトースト、マッシュアボカド、ポーチドエッグ2個、フェタチーズとドゥカー添え。' },
      es: { name: 'Tostada de Aguacate y Huevo Pochado', description: 'Tostada de masa madre con aguacate triturado, dos huevos pochados, miga de feta y dukkah.' },
      de: { name: 'Avocado- & Pochiertes-Ei-Toast', description: 'Sauerteigtoast mit gestampfter Avocado, zwei pochierten Eiern, Feta-Krümeln und Dukkah.' },
      zh: { name: '牛油果水煮蛋吐司', description: '酸面包吐司配碾碎牛油果、两个水煮蛋、羊乳酪碎和杜卡。' },
      fr: { name: 'Toast Avocat & Œuf Poché', description: '' },
      mi: { name: 'Tōhi Avocado me te Hēki Tākai', description: '' },
      ko: { name: '아보카도 & 수란 토스트', description: '' },
    },
  },
];

const MenuPreview: React.FC<MenuPreviewProps> = ({ menuId, cafeId }) => {
  const [items, setItems] = useState<MenuItem[]>(SAMPLE_ITEMS);
  const [search, setSearch] = useState('');
  const [language, setLanguage] = useState('en');
  const [filters, setFilters] = useState<DietFilter>({ vegan: false, glutenFree: false, dairyFree: false, keto: false });
  const [showFilters, setShowFilters] = useState(false);
  const [loading, setLoading] = useState(false);

  // Load real menu items when a menuId is provided
  useEffect(() => {
    if (menuId && menuId !== 'demo') {
      setLoading(true);
      getMenuItems(menuId)
        .then((data) => { if (data.length > 0) setItems(data); })
        .catch(console.error)
        .finally(() => setLoading(false));
    }
  }, [menuId]);

  const filtered = useMemo(() => {
    return items.filter((item) => {
      // Search filter
      const q = search.toLowerCase();
      const translatedName = language !== 'en'
      ? item.translations?.[language as LanguageCode]?.name || ''
      : item.dishName;
      const matchesSearch = !q
        || item.dishName.toLowerCase().includes(q)
        || translatedName.toLowerCase().includes(q)
        || item.description.toLowerCase().includes(q);

      if (!matchesSearch) return false;

      // Diet filters
      if (filters.vegan      && !item.dietaryFlags?.isVegan)      return false;
      if (filters.glutenFree && !item.dietaryFlags?.isGlutenFree) return false;
      if (filters.dairyFree  && !item.dietaryFlags?.isDairyFree)  return false;
      if (filters.keto       && !item.dietaryFlags?.isKeto)       return false;

      return true;
    });
  }, [items, search, language, filters]);

  const activeDietCount = Object.values(filters).filter(Boolean).length;

  return (
    <div style={{ height: '100%', display: 'flex', flexDirection: 'column', gap: 12 }}>

      {/* ── Toolbar ── */}
      <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>

        {/* Search */}
        <div style={{ flex: 1, position: 'relative' }}>
          <Search
            size={16}
            color="#9ca3af"
            style={{ position: 'absolute', left: 10, top: '50%', transform: 'translateY(-50%)' }}
          />
          <input
            type="search"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search dishes..."
            aria-label="Search menu items"
            style={{
              width: '100%',
              paddingLeft: 34,
              paddingRight: 12,
              paddingTop: 8,
              paddingBottom: 8,
              border: '1px solid #d1d5db',
              borderRadius: 8,
              fontSize: 13,
              outline: 'none',
              boxSizing: 'border-box',
            }}
          />
        </div>

        {/* Diet filter button */}
        <div style={{ position: 'relative' }}>
          <button
            onClick={() => setShowFilters(!showFilters)}
            aria-label="Filter by diet type"
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: 6,
              padding: '8px 12px',
              border: `1px solid ${activeDietCount > 0 ? '#0f5257' : '#d1d5db'}`,
              borderRadius: 8,
              background: activeDietCount > 0 ? '#f0fdfa' : '#fff',
              cursor: 'pointer',
              fontSize: 13,
              fontWeight: activeDietCount > 0 ? 600 : 400,
              color: activeDietCount > 0 ? '#0f5257' : '#374151',
            }}
          >
            <SlidersHorizontal size={15} />
            Filters
            {activeDietCount > 0 && (
              <span style={{
                background: '#0f5257', color: '#fff',
                borderRadius: '50%', width: 18, height: 18,
                display: 'flex', alignItems: 'center', justifyContent: 'center',
                fontSize: 11, fontWeight: 700,
              }}>
                {activeDietCount}
              </span>
            )}
          </button>
          {showFilters && (
            <DietFilterPanel
              filters={filters}
              onChange={setFilters}
              onClose={() => setShowFilters(false)}
            />
          )}
        </div>

        {/* Language selector */}
        <LanguageSelector selected={language} onChange={setLanguage} />
      </div>

      {/* ── Menu Highlights heading ── */}
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
        <div style={{ fontSize: 18, fontWeight: 700, color: '#111827' }}>Menu Highlights</div>
        <div style={{ fontSize: 12, color: '#6b7280' }}>
          {filtered.length} of {items.length} items
          {language !== 'en' && (
            <span style={{ marginLeft: 6, color: '#0f5257' }}>
              · {SUPPORTED_LANGUAGES.find(l => l.code === language)?.name}
            </span>
          )}
        </div>
      </div>

      {/* ── Menu Grid ── */}
      {loading ? (
        <div style={{ textAlign: 'center', padding: 40, color: '#6b7280' }}>
          Loading menu items...
        </div>
      ) : filtered.length === 0 ? (
        <div style={{ textAlign: 'center', padding: 40, color: '#6b7280', background: '#f9fafb', borderRadius: 12 }}>
          No dishes match your filters.
        </div>
      ) : (
        <div style={{
          display: 'grid',
          gridTemplateColumns: 'repeat(auto-fill, minmax(200px, 1fr))',
          gap: 12,
          overflowY: 'auto',
          flex: 1,
          paddingBottom: 4,
        }}>
          {filtered.map((item) => (
            <MenuCard key={item.itemId} item={item} language={language} />
          ))}
        </div>
      )}

      {/* ── Allergen Status Footer ── */}
      <div style={{
        background: '#f0fdfa',
        border: '1px solid #99f6e4',
        borderRadius: 10,
        padding: '12px 16px',
        display: 'flex',
        alignItems: 'center',
        gap: 12,
      }}>
        <span style={{ fontSize: 22 }}>🛡️</span>
        <div>
          <div style={{ fontWeight: 700, fontSize: 13, color: '#134e4a' }}>Allergen Status</div>
          <div style={{ fontSize: 12, color: '#0f766e', marginTop: 2 }}>
            Text and allergens are dynamically translated and identified using Bedrock's advanced models.
          </div>
        </div>
      </div>
    </div>
  );
};

export default MenuPreview;
