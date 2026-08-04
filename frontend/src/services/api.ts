/**
 * API Service
 * Wraps all calls to API Gateway + Cognito auth token injection
 */
import axios, { AxiosInstance } from 'axios';
import { fetchAuthSession } from 'aws-amplify/auth';
import { MenuItem, ProcessingJob, Menu } from '../types';

const API_ENDPOINT = process.env.REACT_APP_API_ENDPOINT || '';

// ── Authenticated axios instance ──────────────────────────────────────────────
const createAuthClient = async (): Promise<AxiosInstance> => {
  const session = await fetchAuthSession();
  const token = session.tokens?.idToken?.toString() || '';

  return axios.create({
    baseURL: API_ENDPOINT,
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    timeout: 30000,
  });
};

// ── Upload ────────────────────────────────────────────────────────────────────

/**
 * Get a presigned S3 URL for direct browser upload.
 * Returns { uploadUrl, s3Key, menuId, jobId }
 */
export const getPresignedUploadUrl = async (
  fileName: string,
  fileType: string,
  cafeId: string
): Promise<{ uploadUrl: string; s3Key: string; menuId: string; jobId: string }> => {
  const client = await createAuthClient();
  const { data } = await client.post('/upload', { fileName, fileType, cafeId });
  return data;
};

/**
 * Upload file directly to S3 using the presigned URL.
 * onProgress: 0–100
 */
export const uploadFileToS3 = async (
  presignedUrl: string,
  file: File,
  onProgress?: (pct: number) => void
): Promise<void> => {
  await axios.put(presignedUrl, file, {
    headers: { 'Content-Type': file.type },
    onUploadProgress: (evt) => {
      if (evt.total && onProgress) {
        onProgress(Math.round((evt.loaded / evt.total) * 100));
      }
    },
  });
};

// ── Job polling ───────────────────────────────────────────────────────────────

export const getJobStatus = async (jobId: string): Promise<ProcessingJob> => {
  const client = await createAuthClient();
  const { data } = await client.get(`/jobs/${jobId}`);
  return data;
};

/**
 * Poll job status until COMPLETE or FAILED (max 5 min).
 * Calls onUpdate on each poll so UI can show live step progress.
 */
export const pollJobUntilComplete = (
  jobId: string,
  onUpdate: (job: ProcessingJob) => void,
  intervalMs = 3000,
  maxMs = 300000
): Promise<ProcessingJob> => {
  return new Promise((resolve, reject) => {
    const start = Date.now();

    const poll = async () => {
      try {
        const job = await getJobStatus(jobId);
        onUpdate(job);

        if (job.status === 'COMPLETE') return resolve(job);
        if (job.status.endsWith('FAILED')) return reject(new Error(job.status));
        if (Date.now() - start > maxMs) return reject(new Error('Polling timeout'));

        setTimeout(poll, intervalMs);
      } catch (err) {
        reject(err);
      }
    };

    poll();
  });
};

// ── Menus ─────────────────────────────────────────────────────────────────────

export const getMenus = async (cafeId?: string): Promise<Menu[]> => {
  const client = await createAuthClient();
  const params = cafeId ? { cafeId } : {};
  const { data } = await client.get('/menus', { params });
  return data.menus || [];
};

export const getMenuItems = async (menuId: string): Promise<MenuItem[]> => {
  const client = await createAuthClient();
  const { data } = await client.get(`/menus/${menuId}/items`);
  return data.items || [];
};

// ── Translation ───────────────────────────────────────────────────────────────

export const translateDish = async (
  dishName: string,
  description: string,
  targetLanguages: string[]
): Promise<Record<string, { name: string; description: string }>> => {
  const client = await createAuthClient();
  const { data } = await client.post('/translate', {
    dishName,
    description,
    targetLanguages,
  });
  return data.translations || {};
};
