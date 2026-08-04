import React, { useState, useRef, useEffect } from 'react';
import { SUPPORTED_LANGUAGES, Language } from '../../types';

interface LanguageSelectorProps {
  selected: string;
  onChange: (code: string) => void;
}

const LanguageSelector: React.FC<LanguageSelectorProps> = ({ selected, onChange }) => {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);

  const current = SUPPORTED_LANGUAGES.find((l) => l.code === selected) || SUPPORTED_LANGUAGES[0];

  // Close on outside click
  useEffect(() => {
    const handler = (e: MouseEvent) => {
      if (ref.current && !ref.current.contains(e.target as Node)) setOpen(false);
    };
    document.addEventListener('mousedown', handler);
    return () => document.removeEventListener('mousedown', handler);
  }, []);

  // Split into two columns like the PDF screenshot
  const col1 = SUPPORTED_LANGUAGES.slice(0, 4);
  const col2 = SUPPORTED_LANGUAGES.slice(4);

  return (
    <div ref={ref} style={{ position: 'relative' }}>
      <button
        onClick={() => setOpen(!open)}
        aria-haspopup="listbox"
        aria-expanded={open}
        style={{
          display: 'flex',
          alignItems: 'center',
          gap: 6,
          padding: '6px 12px',
          border: '1px solid #d1d5db',
          borderRadius: 8,
          background: '#fff',
          cursor: 'pointer',
          fontSize: 13,
          fontWeight: 600,
          color: '#374151',
        }}
      >
        <span style={{ fontSize: 16 }}>{current.flag}</span>
        <span>{current.code.toUpperCase()}</span>
        <span style={{ fontSize: 10, color: '#9ca3af' }}>▼</span>
      </button>

      {open && (
        <div
          role="listbox"
          style={{
            position: 'absolute',
            top: '110%',
            right: 0,
            background: '#fff',
            borderRadius: 10,
            boxShadow: '0 8px 30px rgba(0,0,0,0.15)',
            border: '1px solid #e5e7eb',
            padding: 12,
            display: 'grid',
            gridTemplateColumns: '1fr 1fr',
            gap: '2px 16px',
            minWidth: 300,
            zIndex: 200,
          }}
        >
          {[...col1, ...col2].map((lang: Language) => (
            <button
              key={lang.code}
              role="option"
              aria-selected={selected === lang.code}
              onClick={() => { onChange(lang.code); setOpen(false); }}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: 8,
                padding: '7px 8px',
                border: 'none',
                borderRadius: 6,
                cursor: 'pointer',
                fontSize: 13,
                textAlign: 'left',
                background: selected === lang.code ? '#f0f9ff' : 'transparent',
                color: selected === lang.code ? '#0369a1' : '#374151',
                fontWeight: selected === lang.code ? 600 : 400,
              }}
            >
              <span style={{ fontSize: 18 }}>{lang.flag}</span>
              <span>{lang.name}</span>
            </button>
          ))}
        </div>
      )}
    </div>
  );
};

export default LanguageSelector;
