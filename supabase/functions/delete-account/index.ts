// Supabase Edge Function: delete-account
// Menghapus akun pengguna terautentikasi secara permanen (Storage + auth.users cascade).
// Deploy: supabase functions deploy delete-account
// Catatan: SUPABASE_URL, SUPABASE_ANON_KEY, dan SUPABASE_SERVICE_ROLE_KEY otomatis
// tersedia di environment Supabase Edge Functions (tidak pernah dikirim ke client Flutter).

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, DELETE, OPTIONS',
};

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      'Content-Type': 'application/json',
    },
  });
}

async function clearUserBucketFolder(
  adminClient: ReturnType<typeof createClient>,
  bucketName: string,
  userId: string,
): Promise<void> {
  try {
    const { data: files, error } = await adminClient.storage
      .from(bucketName)
      .list(userId, { limit: 1000 });
    if (error || !files || files.length === 0) return;

    const paths = files
      .filter((item) => item.name && item.name !== '.emptyFolderPlaceholder')
      .map((item) => `${userId}/${item.name}`);

    if (paths.length > 0) {
      await adminClient.storage.from(bucketName).remove(paths);
    }
  } catch (_) {
    // Jangan gagalkan penghapusan akun hanya karena bucket belum memiliki file.
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  if (req.method !== 'POST' && req.method !== 'DELETE') {
    return jsonResponse(
      {
        success: false,
        deletedOnServer: false,
        message: 'Method tidak didukung.',
      },
      405,
    );
  }

  const authHeader = req.headers.get('Authorization');
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return jsonResponse(
      {
        success: false,
        deletedOnServer: false,
        message: 'Token autentikasi tidak ditemukan.',
      },
      401,
    );
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const supabaseServiceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

  if (!supabaseUrl || !supabaseAnonKey || !supabaseServiceRoleKey) {
    return jsonResponse(
      {
        success: false,
        deletedOnServer: false,
        message: 'Konfigurasi server Supabase belum lengkap.',
      },
      500,
    );
  }

  // 1. Verifikasi JWT pengguna pemanggil menggunakan anon client + header Authorization
  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: {
      headers: { Authorization: authHeader },
    },
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  });

  const {
    data: { user },
    error: userError,
  } = await userClient.auth.getUser();

  if (userError || !user) {
    return jsonResponse(
      {
        success: false,
        deletedOnServer: false,
        message: 'Sesi pengguna tidak valid atau sudah kedaluwarsa.',
      },
      401,
    );
  }

  // 2. Gunakan service_role client hanya di server untuk membersihkan Storage & menghapus auth.users
  const adminClient = createClient(supabaseUrl, supabaseServiceRoleKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  });

  await clearUserBucketFolder(adminClient, 'analysis-images', user.id);
  await clearUserBucketFolder(adminClient, 'profile-photos', user.id);

  // Penghapusan auth.users otomatis melakukan ON DELETE CASCADE ke profiles,
  // analysis_history, analysis_recommendations, dan premium_subscriptions.
  const { error: deleteError } = await adminClient.auth.admin.deleteUser(
    user.id,
  );

  if (deleteError) {
    return jsonResponse(
      {
        success: false,
        deletedOnServer: false,
        message: 'Gagal menghapus akun di server. Silakan coba lagi.',
      },
      500,
    );
  }

  return jsonResponse(
    {
      success: true,
      deletedOnServer: true,
      message: 'Akun kamu telah dihapus secara permanen.',
    },
    200,
  );
});
