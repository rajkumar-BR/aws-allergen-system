import React from 'react';
import { MenuItem, LanguageCode, SUPPORTED_LANGUAGES } from '../../types';
import AllergenBadges from '../AllergenBadges/AllergenBadges';

interface MenuCardProps {
  item: MenuItem;
  language: string;
  compact?: boolean;
}

const DIET_BADGE: Record<string, { label: string; color: string; bg: string }> = {
  isVegan:      { label: 'Vegan',       color: '#15803d', bg: '#dcfce7' },
  isGlutenFree: { label: 'Gluten-Free', color: '#b45309', bg: '#fef3c7' },
  isDairyFree:  { label: 'Dairy-Free',  color: '#1d4ed8', bg: '#dbeafe' },
  isKeto:       { label: 'Keto',        color: '#7c3aed', bg: '#ede9fe' },
};

const MenuCard: React.FC<MenuCardProps> = ({ item, language, compact = false }) => {
  // Get translated content if available
  const translation = item.translations?.[language as LanguageCode];
  const displayName = translation?.name || item.dishName;
  const displayDesc = translation?.description || item.description;
  const langMeta = SUPPORTED_LANGUAGES.find((l) => l.code === language);
  const isTranslated = language !== 'en' && !!translation;

  const activeDietFlags = Object.entries(item.dietaryFlags || {})
    .filter(([, val]) => val)
    .map(([key]) => key);

  return (
    <div
      style={{
        background: '#fff',
        borderRadius: 12,
        border: '1px solid #e5e7eb',
        overflow: 'hidden',
        display: 'flex',
        flexDirection: compact ? 'row' : 'column',
        transition: 'box-shadow 0.2s',
        boxShadow: '0 1px 4px rgba(0,0,0,0.05)',
      }}
      onMouseEnter={(e) => {
        (e.currentTarget as HTMLDivElement).style.boxShadow = '0 4px 16px rgba(0,0,0,0.1)';
      }}
      onMouseLeave={(e) => {
        (e.currentTarget as HTMLDivElement).style.boxShadow = '0 1px 4px rgba(0,0,0,0.05)';
      }}
    >
      {/* ── Food image placeholder ── */}
      <div
        style={{
          width: compact ? 80 : '100%',
          height: compact ? 80 : 160,
          background: 'linear-gradient(135deg, #e5e7eb 0%, #d1d5db 100%)',
          flexShrink: 0,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          fontSize: compact ? 28 : 40,
        }}
        aria-hidden="true"
      >
        🍽️
      </div>

      {/* ── Content ── */}
      <div style={{ padding: compact ? '8px 10px' : '12px', flex: 1, minWidth: 0 }}>

        {/* Dish name */}
        <div style={{
          fontWeight: 700,
          fontSize: compact ? 13 : 15,
          color: '#111827',
          lineHeight: 1.3,
          marginBottom: 2,
          overflow: 'hidden',
          textOverflow: 'ellipsis',
          whiteSpace: compact ? 'nowrap' : 'normal',
        }}>
          {displayName}
        </div>

        {/* Translation credit */}
        {isTranslated && (
          <div style={{ fontSize: 10, color: '#6b7280', marginBottom: 4 }}>
            {langMeta?.flag} {langMeta?.name} — powered by Bedrock
          </div>
        )}

        {/* Description */}
        <div style={{
          fontSize: 12,
          color: '#6b7280',
          lineHeight: 1.4,
          marginBottom: 8,
          overflow: 'hidden',
          display: '-webkit-box',
          WebkitLineClamp: compact ? 2 : 3,
          WebkitBoxOrient: 'vertical',
        }}>
          {displayDesc}
        </div>

        {/* Price */}
        {item.price && (
          <div style={{ fontSize: 13, fontWeight: 700, color: '#0f5257', marginBottom: 6 }}>
            {item.price}
          </div>
        )}

        {/* Allergen badges */}
        <AllergenBadges
          allergens={item.allergens}
          compact={compact}
          showLabel={!compact}
        />

        {/* Diet flags */}
        {!compact && activeDietFlags.length > 0 && (
          <div style={{ display: 'flex', flexWrap: 'wrap', gap: 4, marginTop: 6 }}>
            {activeDietFlags.map((flag) => {
              const cfg = DIET_BADGE[flag];
              return cfg ? (
                <span
                  key={flag}
                  style={{
                    fontSize: 11,
                    fontWeight: 700,
                    padding: '2px 8px',
                    borderRadius: 99,
                    color: cfg.color,
                    background: cfg.bg,
                  }}
                >
                  {cfg.label}
                </span>
              ) : null;
            })}
          </div>
        )}

        {/* PEAL compliance indicator */}
        {!compact && item.pealCompliance && (
          <div style={{
            marginTop: 8,
            fontSize: 10,
            color: item.pealCompliance.compliant ? '#15803d' : '#dc2626',
            display: 'flex',
            alignItems: 'center',
            gap: 4,
          }}>
            <span>{item.pealCompliance.compliant ? '✅' : '⚠️'}</span>
            <span>{item.pealCompliance.compliant ? 'PEAL Compliant' : 'Review Required'}</span>
          </div>
        )}
      </div>
    </div>
  );
};

export default MenuCard;
