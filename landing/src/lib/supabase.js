import { createClient } from '@supabase/supabase-js';

const supabaseUrl =
  import.meta.env.VITE_SUPABASE_URL ||
  import.meta.env.NEXT_PUBLIC_SUPABASE_URL ||
  'https://hmkcbqfdyvcnwawpjzwx.supabase.co';

const supabaseAnonKey =
  import.meta.env.VITE_SUPABASE_ANON_KEY ||
  import.meta.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY ||
  'sb_publishable_xv29JM9FoZfVbYpQhIlJag_yEYBhMMO';

// Check if credentials exist and are non-placeholder
export const isSupabaseConfigured = Boolean(
  supabaseUrl &&
  supabaseAnonKey &&
  !supabaseUrl.includes('YOUR_SUPABASE') &&
  !supabaseAnonKey.includes('YOUR_SUPABASE')
);

// Instantiate Supabase Client
export const supabase = isSupabaseConfigured
  ? createClient(supabaseUrl, supabaseAnonKey)
  : null;

/**
 * Submits an email and optional name to the Supabase waitlist table.
 * Fallbacks gracefully if network is offline.
 */
export async function submitWaitlistEmail(email, name = '') {
  const campusDomain = email.includes('@') ? email.split('@')[1] : 'unknown';

  // 1. Try hitting /api/waitlist (Vercel Serverless / Vite Dev API Endpoint)
  try {
    const apiRes = await fetch('/api/waitlist', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, name })
    });
    if (apiRes.ok) {
      const result = await apiRes.json();
      localStorage.setItem('vynk_waitlist_email', email);
      if (name) localStorage.setItem('vynk_waitlist_name', name);
      return { success: true, alreadyRegistered: result.duplicate, emailSent: result.emailSent };
    }
  } catch (apiErr) {
    console.warn('API endpoint unavailable, falling back to direct Supabase client:', apiErr);
  }

  // 2. Direct Supabase Fallback
  if (isSupabaseConfigured && supabase) {
    try {
      const { data, error } = await supabase
        .from('waitlist')
        .insert([{ email, name, campus_domain: campusDomain }])
        .select();

      if (error) {
        if (error.code === '23505' || error.message?.includes('duplicate')) {
          localStorage.setItem('vynk_waitlist_email', email);
          if (name) localStorage.setItem('vynk_waitlist_name', name);
          return { success: true, alreadyRegistered: true, data };
        }
        console.warn('Supabase Insert Warning:', error.message);
      } else {
        localStorage.setItem('vynk_waitlist_email', email);
        if (name) localStorage.setItem('vynk_waitlist_name', name);
        return { success: true, data };
      }
    } catch (err) {
      console.warn('Falling back to local storage submit due to:', err);
    }
  }

  // Fallback Local Storage Persistence
  const existing = JSON.parse(localStorage.getItem('vynk_waitlist_all') || '[]');
  if (!existing.includes(email)) {
    existing.push(email);
    localStorage.setItem('vynk_waitlist_all', JSON.stringify(existing));
  }
  localStorage.setItem('vynk_waitlist_email', email);

  return { success: true, localOnly: true };
}

/**
 * Fetches the total number of registered waitlist signups.
 */
export async function getWaitlistCount() {
  if (isSupabaseConfigured && supabase) {
    try {
      const { count, error } = await supabase
        .from('waitlist')
        .select('*', { count: 'exact', head: true });

      if (!error && typeof count === 'number') {
        return count;
      }
    } catch (err) {
      console.warn('Failed to fetch live Supabase count:', err);
    }
  }

  const localList = JSON.parse(localStorage.getItem('vynk_waitlist_all') || '[]');
  return localList.length;
}
