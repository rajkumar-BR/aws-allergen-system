import React from 'react';
import { DietFilter as DietFilterType } from '../../types';

interface DietFilterProps {
  filters: DietFilterType;
  onChange: (filters: DietFilterType) => void;
  onClose: () => void;
}

const DIET_OPTIONS: { key: keyof DietFilterType; label: string; color: string }[] = [
  { key: 'vegan',      label: 'Vegan',       color: '#16a34a' },
  { key: 'glutenFree', label: 'Gluten-Free', color: '#d97706' },
  { key: 'dairyFree',  label: 'Dairy-Free',  color: '#2563eb' },
  { key: 'keto',       label: 'Keto',        color: '#7c3aed' },
];

const DietFilter: React.FC<DietFilterProps> = ({ filters, onChange, onClose }) => {
  const toggle = (key: keyof DietFilterType) => {
    onChange({ ...filters, [key]: !filters[key] });
  };

  return (
    <div
      style={{
        position: 'absolute',
        top: '110%',
        right: 0,
        background: '#fff',
        borderRadius: 10,
        boxShadow: '0 8px 30px rgba(0,0,0,0.12)',
        border: '1px solid #e5e7eb',
        padding: 16,
        minWidth: 200,
        zIndex: 100,
      }}
    >
      <div style={{ fontSize: 13, fontWeight: 700, color: '#374151', marginBottom: 10 }}>
        Diet Type
      </div>
      {DIET_OPTIONS.map(({ key, label, color }) => (
        <label
          key={key}
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: 8,
            padding: '6px 0',
            cursor: 'pointer',
            fontSize: 14,
            color: '#374151',
          }}
        >
          <input
            type="checkbox"
            checked={filters[key]}
            onChange={() => toggle(key)}
            style={{ accentColor: color, width: 16, height: 16, cursor: 'pointer' }}
            aria-label={label}
          />
          {label}
          {filters[key] && (
            <span
              style={{
                marginLeft: 'auto',
                fontSize: 11,
                fontWeight: 600,
                color,
                background: `${color}15`,
                padding: '2px 6px',
                borderRadius: 8,
              }}
            >
              ON
            </span>
          )}
        </label>
      ))}

      <button
        onClick={onClose}
        style={{
          marginTop: 10,
          width: '100%',
          padding: '6px 0',
          border: '1px solid #e5e7eb',
          borderRadius: 6,
          background: '#f9fafb',
          fontSize: 13,
          cursor: 'pointer',
          color: '#374151',
        }}
      >
        Close
      </button>
    </div>
  );
};

export default DietFilter;
