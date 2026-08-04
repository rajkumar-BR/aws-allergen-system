import React, { useState, useEffect } from 'react';
import { Amplify } from 'aws-amplify';
import { withAuthenticator, WithAuthenticatorProps } from '@aws-amplify/ui-react';
import '@aws-amplify/ui-react/styles.css';
import UploadPanel from './components/UploadPanel/UploadPanel';
import MenuPreview from './components/MenuPreview/MenuPreview';

// ── Amplify config from environment variables ──────────────────────────────────
Amplify.configure({
  Auth: {
    Cognito: {
      userPoolId:       process.env.REACT_APP_USER_POOL_ID || '',
      userPoolClientId: process.env.REACT_APP_USER_POOL_CLIENT_ID || '',
      identityPoolId:   process.env.REACT_APP_IDENTITY_POOL_ID || '',
    },
  },
  Storage: {
    S3: {
      bucket: process.env.REACT_APP_S3_BUCKET || '',
      region: process.env.REACT_APP_AWS_REGION || 'us-east-1',
    },
  },
});

// ── Cafe ID — in production, read from Cognito user attributes ─────────────────
const CAFE_ID = 'kiwi-cafe-queenstown';
const CAFE_NAME = 'The Kiwi Cafe';
const CAFE_LOCATION = 'Queenstown Waterfront';

interface AppProps extends WithAuthenticatorProps {}

const App: React.FC<AppProps> = ({ user, signOut }) => {
  const [activeMenuId, setActiveMenuId] = useState<string | undefined>(undefined);
  const [sidebarOpen, setSidebarOpen] = useState(false); // mobile sidebar

  // Use window width for responsive layout
  const [isMobile, setIsMobile] = useState(window.innerWidth < 768);
  useEffect(() => {
    const handler = () => setIsMobile(window.innerWidth < 768);
    window.addEventListener('resize', handler);
    return () => window.removeEventListener('resize', handler);
  }, []);

  return (
    <div style={{
      minHeight: '100vh',
      background: '#f1f5f9',
      fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif',
    }}>

      {/* ── Top Navigation Bar ── */}
      <header style={{
        background: '#fff',
        borderBottom: '1px solid #e5e7eb',
        padding: '0 24px',
        height: 60,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'space-between',
        position: 'sticky',
        top: 0,
        zIndex: 50,
        boxShadow: '0 1px 4px rgba(0,0,0,0.06)',
      }}>
        {/* Logo + cafe info */}
        <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
          <div style={{
            width: 36, height: 36, borderRadius: 8,
            background: '#0f5257',
            display: 'flex', alignItems: 'center', justifyContent: 'center',
            fontSize: 18, color: '#fff',
          }}>
            🥝
          </div>
          <div>
            <div style={{ fontWeight: 800, fontSize: 15, color: '#111827', lineHeight: 1.2 }}>
              {CAFE_NAME}
            </div>
            <div style={{ fontSize: 11, color: '#6b7280' }}>{CAFE_LOCATION}</div>
          </div>
        </div>

        {/* Centre: AI badge */}
        <div style={{
          background: 'linear-gradient(135deg, #f0fdfa 0%, #e0f2fe 100%)',
          border: '1px solid #99f6e4',
          borderRadius: 99,
          padding: '4px 14px',
          fontSize: 12,
          fontWeight: 600,
          color: '#0f766e',
          display: isMobile ? 'none' : 'flex',
          alignItems: 'center',
          gap: 6,
        }}>
          <span>✨</span>
          AI-Powered Allergen Compliance
        </div>

        {/* Right: user + signout */}
        <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
          <span style={{ fontSize: 12, color: '#6b7280', display: isMobile ? 'none' : 'block' }}>
            {user?.signInDetails?.loginId || 'Cafe Manager'}
          </span>
          <button
            onClick={signOut}
            style={{
              padding: '6px 12px',
              border: '1px solid #e5e7eb',
              borderRadius: 6,
              background: '#fff',
              cursor: 'pointer',
              fontSize: 12,
              color: '#374151',
              fontWeight: 500,
            }}
          >
            Sign out
          </button>
        </div>
      </header>

      {/* ── Main dual-panel layout ── */}
      <main style={{
        display: 'grid',
        gridTemplateColumns: isMobile ? '1fr' : '340px 1fr',
        gap: 16,
        padding: 16,
        maxWidth: 1400,
        margin: '0 auto',
        minHeight: 'calc(100vh - 60px)',
        boxSizing: 'border-box',
      }}>

        {/* ── LEFT PANEL: Upload & Management ── */}
        <aside style={{
          background: '#fff',
          borderRadius: 14,
          padding: 20,
          boxShadow: '0 1px 6px rgba(0,0,0,0.06)',
          display: isMobile && !sidebarOpen ? 'none' : 'flex',
          flexDirection: 'column',
          height: 'fit-content',
          position: isMobile ? 'fixed' : 'sticky',
          top: isMobile ? 0 : 76,
          left: isMobile ? 0 : 'auto',
          right: isMobile ? 0 : 'auto',
          bottom: isMobile ? 0 : 'auto',
          zIndex: isMobile ? 100 : 'auto',
          width: isMobile ? '90vw' : 'auto',
          maxWidth: isMobile ? 380 : 'none',
        }}>
          <UploadPanel
            cafeId={CAFE_ID}
            onMenuProcessed={(jobId) => {
              setActiveMenuId(jobId);
              if (isMobile) setSidebarOpen(false);
            }}
          />
        </aside>

        {/* Mobile overlay backdrop */}
        {isMobile && sidebarOpen && (
          <div
            onClick={() => setSidebarOpen(false)}
            style={{
              position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.4)',
              zIndex: 99,
            }}
            aria-hidden="true"
          />
        )}

        {/* ── RIGHT PANEL: Live Menu Preview ── */}
        <section style={{
          background: '#fff',
          borderRadius: 14,
          padding: 20,
          boxShadow: '0 1px 6px rgba(0,0,0,0.06)',
          display: 'flex',
          flexDirection: 'column',
          minHeight: 600,
        }}>
          <MenuPreview menuId={activeMenuId} cafeId={CAFE_ID} />
        </section>
      </main>

      {/* ── Mobile upload button ── */}
      {isMobile && (
        <button
          onClick={() => setSidebarOpen(true)}
          style={{
            position: 'fixed',
            bottom: 20,
            right: 20,
            background: '#0f5257',
            color: '#fff',
            border: 'none',
            borderRadius: 99,
            padding: '12px 20px',
            fontSize: 14,
            fontWeight: 700,
            cursor: 'pointer',
            boxShadow: '0 4px 12px rgba(15,82,87,0.4)',
            zIndex: 50,
          }}
          aria-label="Open upload panel"
        >
          📤 Upload Menu
        </button>
      )}

      {/* ── Footer ── */}
      <footer style={{
        textAlign: 'center',
        padding: '12px 24px',
        fontSize: 11,
        color: '#9ca3af',
        borderTop: '1px solid #e5e7eb',
        background: '#fff',
        marginTop: 8,
      }}>
        The Kiwi Cafe — AI Allergen Compliance System ·{' '}
        <span>Powered by Amazon Bedrock + AWS Textract</span> ·{' '}
        <span>FSANZ Standard 1.2.3 (NZ PEAL) Compliant</span> ·{' '}
        <span>35 locations across NZ</span>
      </footer>
    </div>
  );
};

export default withAuthenticator(App);
