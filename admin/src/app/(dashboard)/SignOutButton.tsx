'use client';

import { useRouter } from 'next/navigation';
import { getBrowserClient } from '@/lib/supabaseBrowser';

export function SignOutButton() {
  const router = useRouter();
  return (
    <button
      type="button"
      onClick={async () => {
        const supabase = getBrowserClient();
        await supabase.auth.signOut();
        router.push('/login');
        router.refresh();
      }}
      className="w-full rounded-md px-3 py-2 text-left text-sm text-slate-400 transition hover:bg-surfaceAlt hover:text-white"
    >
      Sign out
    </button>
  );
}
