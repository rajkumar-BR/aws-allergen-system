import React, { useState, useCallback } from 'react';
import { useDropzone } from 'react-dropzone';
import { Upload, FileText, Image, CheckCircle, AlertCircle, Loader } from 'lucide-react';
import { ProcessingJob } from '../../types';
import { getPresignedUploadUrl, uploadFileToS3, pollJobUntilComplete } from '../../services/api';

interface UploadPanelProps {
  cafeId: string;
  onMenuProcessed: (jobId: string) => void;
}

interface StepState {
  ocr: 'idle' | 'active' | 'done' | 'error';
  allergen: 'idle' | 'active' | 'done' | 'error';
  translate: 'idle' | 'active' | 'done' | 'error';
}

const STEP_LABELS = [
  { key: 'ocr',      label: 'OCR & Text Extraction',      icon: '📄' },
  { key: 'allergen', label: 'Allergen Tagging (AI)',       icon: '🔬' },
  { key: 'translate', label: 'Translation (4 Languages)', icon: '🌐' },
] as const;

const UploadPanel: React.FC<UploadPanelProps> = ({ cafeId, onMenuProcessed }) => {
  const [uploadPct, setUploadPct] = useState(0);
  const [phase, setPhase] = useState<'idle' | 'uploading' | 'processing' | 'done' | 'error'>('idle');
  const [steps, setSteps] = useState<StepState>({ ocr: 'idle', allergen: 'idle', translate: 'idle' });
  const [errorMsg, setErrorMsg] = useState('');
  const [currentFile, setCurrentFile] = useState<File | null>(null);

  const resetState = () => {
    setUploadPct(0);
    setPhase('idle');
    setSteps({ ocr: 'idle', allergen: 'idle', translate: 'idle' });
    setErrorMsg('');
    setCurrentFile(null);
  };

  const processFile = useCallback(async (file: File) => {
    setCurrentFile(file);
    setErrorMsg('');

    try {
      // ── 1. Get presigned URL ─────────────────────────────────────────────
      setPhase('uploading');
      const { uploadUrl, jobId } = await getPresignedUploadUrl(file.name, file.type, cafeId);

      // ── 2. Upload to S3 directly ─────────────────────────────────────────
      await uploadFileToS3(uploadUrl, file, (pct) => setUploadPct(pct));
      setPhase('processing');
      setSteps((s) => ({ ...s, ocr: 'active' }));

      // ── 3. Poll job until pipeline completes ────────────────────────────
      await pollJobUntilComplete(
        jobId,
        (job: ProcessingJob) => {
          setSteps({
            ocr:      job.steps.ocr === 'COMPLETE' ? 'done'
                    : job.steps.ocr === 'IN_PROGRESS' ? 'active'
                    : job.steps.ocr === 'FAILED' ? 'error' : 'idle',
            allergen: job.steps.allergen === 'COMPLETE' ? 'done'
                    : job.steps.allergen === 'IN_PROGRESS' ? 'active'
                    : job.steps.allergen === 'FAILED' ? 'error' : 'idle',
            translate: job.steps.translate === 'COMPLETE' ? 'done'
                     : job.steps.translate === 'IN_PROGRESS' ? 'active'
                     : job.steps.translate === 'FAILED' ? 'error' : 'idle',
          });
        }
      );

      setPhase('done');
      setSteps({ ocr: 'done', allergen: 'done', translate: 'done' });
      onMenuProcessed(jobId);

    } catch (err: any) {
      setPhase('error');
      setErrorMsg(err.message || 'Upload failed');
    }
  }, [cafeId, onMenuProcessed]);

  const onDrop = useCallback((accepted: File[]) => {
    if (accepted.length > 0) processFile(accepted[0]);
  }, [processFile]);

  const { getRootProps, getInputProps, isDragActive } = useDropzone({
    onDrop,
    accept: {
      'application/pdf': ['.pdf'],
      'image/jpeg': ['.jpg', '.jpeg'],
      'image/png': ['.png'],
    },
    maxFiles: 1,
    disabled: phase === 'uploading' || phase === 'processing',
  });

  return (
    <div style={{ height: '100%', display: 'flex', flexDirection: 'column', gap: 16 }}>

      {/* ── Header ── */}
      <div style={{
        background: 'linear-gradient(135deg, #0f5257 0%, #1a7a82 100%)',
        borderRadius: 12,
        padding: 16,
        color: '#fff',
        display: 'flex',
        alignItems: 'center',
        gap: 12,
      }}>
        <div style={{ background: 'rgba(255,255,255,0.2)', borderRadius: 8, padding: 8 }}>
          <Upload size={20} />
        </div>
        <div>
          <div style={{ fontWeight: 700, fontSize: 15 }}>Weekly Specials — AI-Enhanced</div>
          <div style={{ fontSize: 12, opacity: 0.85, marginTop: 2 }}>Upload menu for allergen analysis</div>
        </div>
      </div>

      {/* ── Drop Zone ── */}
      <div
        {...getRootProps()}
        style={{
          border: `2px dashed ${isDragActive ? '#0f5257' : '#d1d5db'}`,
          borderRadius: 12,
          padding: 28,
          textAlign: 'center',
          cursor: phase === 'uploading' || phase === 'processing' ? 'not-allowed' : 'pointer',
          background: isDragActive ? '#f0fdfa' : '#fafafa',
          transition: 'all 0.2s',
        }}
        role="button"
        aria-label="Upload menu file"
      >
        <input {...getInputProps()} />
        <div style={{ marginBottom: 10 }}>
          {phase === 'idle' && (
            <>
              <div style={{ display: 'flex', justifyContent: 'center', gap: 8, marginBottom: 10 }}>
                <FileText size={24} color="#6b7280" />
                <Image size={24} color="#6b7280" />
              </div>
              <div style={{ fontWeight: 600, color: '#374151', marginBottom: 4 }}>
                {isDragActive ? 'Drop menu file here' : 'Drag & drop your menu'}
              </div>
              <div style={{ fontSize: 12, color: '#9ca3af' }}>PDF, JPG, PNG supported</div>
            </>
          )}

          {phase === 'uploading' && (
            <>
              <Loader size={28} color="#0f5257" style={{ animation: 'spin 1s linear infinite' }} />
              <div style={{ fontWeight: 600, color: '#374151', marginTop: 8 }}>
                Uploading {currentFile?.name}...
              </div>
              <div style={{ marginTop: 10 }}>
                <div style={{ background: '#e5e7eb', borderRadius: 99, height: 8, overflow: 'hidden' }}>
                  <div style={{
                    width: `${uploadPct}%`,
                    height: '100%',
                    background: '#0f5257',
                    borderRadius: 99,
                    transition: 'width 0.3s',
                  }} />
                </div>
                <div style={{ fontSize: 12, color: '#6b7280', marginTop: 4 }}>{uploadPct}%</div>
              </div>
            </>
          )}

          {(phase === 'processing' || phase === 'done') && (
            <div style={{ fontSize: 13, color: '#374151', fontWeight: 600 }}>
              {currentFile?.name}
            </div>
          )}

          {phase === 'error' && (
            <>
              <AlertCircle size={28} color="#dc2626" />
              <div style={{ color: '#dc2626', fontWeight: 600, marginTop: 8 }}>{errorMsg}</div>
              <button onClick={resetState} style={{
                marginTop: 10, padding: '6px 14px', background: '#fee2e2',
                border: '1px solid #fca5a5', borderRadius: 6, cursor: 'pointer', fontSize: 13,
              }}>
                Try again
              </button>
            </>
          )}

          {phase === 'done' && (
            <>
              <CheckCircle size={28} color="#16a34a" />
              <div style={{ color: '#16a34a', fontWeight: 600, marginTop: 8 }}>Processing complete!</div>
              <button onClick={resetState} style={{
                marginTop: 10, padding: '6px 14px', background: '#dcfce7',
                border: '1px solid #86efac', borderRadius: 6, cursor: 'pointer', fontSize: 13,
              }}>
                Upload another menu
              </button>
            </>
          )}
        </div>
      </div>

      {/* ── Processing Pipeline Steps ── */}
      {(phase === 'processing' || phase === 'done') && (
        <div style={{ background: '#f9fafb', borderRadius: 12, padding: 16 }}>
          <div style={{ fontSize: 13, fontWeight: 700, color: '#374151', marginBottom: 12 }}>
            AI Processing Pipeline
          </div>
          {STEP_LABELS.map(({ key, label, icon }) => {
            const state = steps[key];
            return (
              <div
                key={key}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: 10,
                  padding: '8px 0',
                  borderBottom: '1px solid #e5e7eb',
                }}
              >
                <span style={{ fontSize: 18 }}>{icon}</span>
                <span style={{
                  flex: 1,
                  fontSize: 13,
                  color: state === 'idle' ? '#9ca3af' : '#374151',
                  fontWeight: state === 'active' ? 600 : 400,
                }}>
                  {label}
                </span>
                {state === 'idle'   && <div style={{ width: 16, height: 16, borderRadius: '50%', background: '#e5e7eb' }} />}
                {state === 'active' && <Loader size={16} color="#0f5257" style={{ animation: 'spin 1s linear infinite' }} />}
                {state === 'done'   && <CheckCircle size={16} color="#16a34a" />}
                {state === 'error'  && <AlertCircle size={16} color="#dc2626" />}
              </div>
            );
          })}
        </div>
      )}

      {/* ── Compliance Info Banner ── */}
      <div style={{
        background: '#f0fdfa',
        border: '1px solid #99f6e4',
        borderRadius: 10,
        padding: 14,
        display: 'flex',
        gap: 10,
        marginTop: 'auto',
      }}>
        <span style={{ fontSize: 20 }}>🛡️</span>
        <div>
          <div style={{ fontWeight: 700, fontSize: 13, color: '#134e4a' }}>
            Dietary Alerts — AI Verified
          </div>
          <div style={{ fontSize: 12, color: '#0f766e', marginTop: 3, lineHeight: 1.5 }}>
            Allergens detected using Amazon Bedrock Claude 3.5 and validated against
            FSANZ Standard 1.2.3 (NZ PEAL) via RAG knowledge base.
          </div>
        </div>
      </div>

      <style>{`
        @keyframes spin { from { transform: rotate(0deg); } to { transform: rotate(360deg); } }
      `}</style>
    </div>
  );
};

export default UploadPanel;
