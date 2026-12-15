import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authorization = req.headers.get("Authorization") || "";
  const token = authorization.replace(/^Bearer\s+/i, "").trim();
  if (!token) return json({ error: "يجب تسجيل الدخول أولاً." }, 401);
  if (!SUPABASE_URL || !SUPABASE_ANON_KEY || !SUPABASE_SERVICE_ROLE_KEY) {
    return json({ error: "إعدادات الخدمة غير مكتملة." }, 500);
  }

  const callerClient = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: callerResult, error: callerError } = await callerClient.auth.getUser(token);
  if (callerError || !callerResult.user) return json({ error: "جلسة الدخول غير صالحة." }, 401);

  const { data: allowed, error: permissionError } = await callerClient.rpc("is_current_user_admin");
  if (permissionError || allowed !== true) return json({ error: "ليس لديك صلاحية إدارة المستخدمين." }, 403);

  const service = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let payload: { action?: string; userId?: string };
  try {
    payload = await req.json();
  } catch {
    return json({ error: "بيانات الطلب غير صالحة." }, 400);
  }

  if (payload.action === "list") {
    const authUsers: any[] = [];
    for (let page = 1; page <= 50; page++) {
      const { data, error } = await service.auth.admin.listUsers({ page, perPage: 100 });
      if (error) return json({ error: "تعذر تحميل حسابات المستخدمين." }, 500);
      const batch = data.users || [];
      authUsers.push(...batch);
      if (batch.length < 100) break;
    }
    if (authUsers.length >= 5000) return json({ error: "عدد الحسابات يتجاوز الحد الآمن للعرض؛ استخدم بحثاً مخصصاً." }, 413);

    const ids = authUsers.map((user) => user.id);
    if (!ids.length) return json({ users: [] });

    const [profilesResult, shopsResult, adminsResult] = await Promise.all([
      service.from("profiles")
        .select("id,display_name,phone,account_type,created_at,preferred_location_label,preferred_currency")
        .in("id", ids),
      service.from("shops")
        .select("id,owner_id,name,city,area,address,status,is_verified,is_demo,created_at")
        .in("owner_id", ids)
        .order("created_at", { ascending: false }),
      service.from("admins").select("user_id,role").in("user_id", ids),
    ]);
    if (profilesResult.error || shopsResult.error || adminsResult.error) {
      return json({ error: "تعذر تحميل معلومات الملفات الشخصية والمتاجر." }, 500);
    }

    const profileMap = new Map((profilesResult.data || []).map((row: any) => [row.id, row]));
    const shopsMap = new Map<string, any[]>();
    for (const shop of shopsResult.data || []) {
      const list = shopsMap.get(shop.owner_id) || [];
      list.push(shop);
      shopsMap.set(shop.owner_id, list);
    }
    const adminMap = new Map((adminsResult.data || []).map((row: any) => [row.user_id, row.role]));

    const users = authUsers.map((user) => {
      const profile: any = profileMap.get(user.id) || {};
      const bannedUntil = user.banned_until || null;
      return {
        id: user.id,
        email: user.email || null,
        phone: profile.phone || user.phone || null,
        display_name: profile.display_name || user.user_metadata?.display_name || user.user_metadata?.full_name || null,
        account_type: profile.account_type || "customer",
        created_at: profile.created_at || user.created_at,
        last_sign_in_at: user.last_sign_in_at || null,
        email_confirmed: !!user.email_confirmed_at,
        phone_confirmed: !!user.phone_confirmed_at,
        preferred_location_label: profile.preferred_location_label || null,
        preferred_currency: profile.preferred_currency || "USD",
        banned_until: bannedUntil,
        is_disabled: !!bannedUntil && new Date(bannedUntil).getTime() > Date.now(),
        admin_role: adminMap.get(user.id) || null,
        shops: shopsMap.get(user.id) || [],
      };
    });
    users.sort((a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime());
    return json({ users });
  }

  if (payload.action !== "disable" && payload.action !== "enable") {
    return json({ error: "الإجراء المطلوب غير معروف." }, 400);
  }
  const userId = String(payload.userId || "");
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(userId)) {
    return json({ error: "معرّف الحساب غير صالح." }, 400);
  }
  if (userId === callerResult.user.id) return json({ error: "لا يمكنك تعطيل حسابك الحالي." }, 400);

  const { data: adminRow, error: adminLookupError } = await service
    .from("admins").select("user_id").eq("user_id", userId).maybeSingle();
  if (adminLookupError) return json({ error: "تعذر التحقق من صلاحية الحساب المستهدف." }, 500);
  if (adminRow) return json({ error: "لا يمكن تعطيل حساب مدير من تبويب إدارة المستخدمين." }, 403);

  const { data: targetResult, error: targetError } = await service.auth.admin.getUserById(userId);
  if (targetError || !targetResult.user) return json({ error: "الحساب المطلوب غير موجود." }, 404);

  const { data: updated, error: updateError } = await service.auth.admin.updateUserById(
    userId,
    { ban_duration: payload.action === "disable" ? "876000h" : "none" },
  );
  if (updateError) return json({ error: "تعذر تغيير حالة الحساب: " + updateError.message }, 400);

  const wasDisabled = !!targetResult.user.banned_until &&
    new Date(targetResult.user.banned_until).getTime() > Date.now();
  const isDisabled = payload.action === "disable";
  const { error: auditError } = await service.from("admin_audit_logs").insert({
    actor_id: callerResult.user.id,
    action: "UPDATE",
    entity_table: "auth.users",
    entity_id: userId,
    old_data: { is_disabled: wasDisabled },
    new_data: { is_disabled: isDisabled },
  });
  if (auditError) console.error("[admin-user-management] audit log insert failed:", auditError.message);

  return json({
    ok: true,
    userId,
    is_disabled: payload.action === "disable",
    banned_until: updated.user?.banned_until || null,
  });
});
