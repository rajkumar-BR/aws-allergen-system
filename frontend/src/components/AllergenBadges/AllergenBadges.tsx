import React from 'react';
import { AllergenType, ALLERGEN_CONFIG } from '../../types';

interface AllergenBadgesProps {
  allergens: AllergenType[];
  compact?: boolean;   // icon-only mode for cards
  showLabel?: boolean; // show "Contains:" prefix
}

const AllergenBadges: React.FC<AllergenBadgesProps> = ({
  allergens,
  compact = false,
  showLabel = true,
}) => {
  if (!allergens || allergens.length === 0) {
    return (
      <span style={{ fontSize: 12, color: '#6b7280', fontStyle: 'italic' }}>
        No allergens detected
      </span>
    );
  }

  return (
    <div style={{ display: 'flex', alignItems: 'center', flexWrap: 'wrap', gap: 4 }}>
      {showLabel && !compact && (
        <span style={{ fontSize: 12, color: '#374151', fontWeight: 600, marginRight: 2 }}>
          Contains
        </span>
      )}
      {allergens.map((allergen) => {
        const config = ALLERGEN_CONFIG[allergen];
        if (!config) return null;

        return compact ? (
          /* Icon-only badge for menu cards */
          <span
            key={allergen}
            title={allergen}
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              justifyContent: 'center',
              width: 26,
              height: 26,
              borderRadius: '50%',
              background: config.bg,
              border: `1px solid ${config.color}22`,
              fontSize: 14,
              cursor: 'default',
            }}
            aria-label={`Contains ${allergen}`}
          >
            {config.icon}
          </span>
        ) : (
          /* Full badge with text */
          <span
            key={allergen}
            style={{
              display: 'inline-flex',
              alignItems: 'center',
              gap: 3,
              padding: '2px 8px',
              borderRadius: 12,
              background: config.bg,
              color: config.color,
              fontSize: 11,
              fontWeight: 600,
              border: `1px solid ${config.color}33`,
              whiteSpace: 'nowrap',
            }}
          >
            <span>{config.icon}</span>
            <span>{allergen}</span>
          </span>
        );
      })}
    </div>
  );
};

export default AllergenBadges;
