import { createClient } from "npm:@supabase/supabase-js@2";
import { withSupabase } from "npm:@supabase/server";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const RESEND_API_KEY = Deno.env.get("RESEND_API_KEY")!;
const FROM = "جوال سوريا <no-reply@auth.icotl.com>";
const SITE_URL = "https://www.icotl.com";

const supabase = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const escapeHtml = (value: unknown) =>
  String(value ?? "").replace(/[&<>"']/g, (char) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
  })[char]!);

function shell(title: string, body: string, cta = "الانتقال إلى جوال سوريا") {
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>${escapeHtml(title)}</title></head>
  <body style="margin:0;background:#f3f6f4;font-family:Tahoma,Arial,sans-serif;color:#18231d;direction:rtl">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="padding:28px 12px"><tr><td align="center">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:600px;background:#fff;border-radius:16px;overflow:hidden">
  <tr><td style="background:#147a45;padding:24px;text-align:center;color:#fff"><div style="font-size:25px;font-weight:bold">جوال سوريا</div><div style="font-size:13px;margin-top:6px">سوق الهواتف والإكسسوارات في سوريا</div></td></tr>
  <tr><td style="padding:30px 26px;line-height:1.9"><h2 style="font-size:21px;margin:0 0 16px;color:#176b40">${escapeHtml(title)}</h2>${body}
  <div style="text-align:center;margin:28px 0 8px"><a href="${SITE_URL}" style="display:inline-block;background:#147a45;color:#fff;text-decoration:none;padding:12px 25px;border-radius:9px;font-weight:bold">${escapeHtml(cta)}</a></div>
  <p style="font-size:12px;color:#718078;margin-top:28px">هذه رسالة آلية من جوال سوريا، يرجى عدم الرد عليها.</p></td></tr>
  </table><p style="font-size:11px;color:#7a8780;margin:14px 0">© جوال سوريا</p></td></tr></table></body></html>`;
}

function renderEmail(row: any) {
  const p = row.payload ?? {};
  if (p.test_mode === true) {
    const subject = "رسالة اختبار البريد الإلكتروني – جوال سوريا";
    const html = shell("نجح اختبار البريد الإلكتروني", `
      <p>مرحباً،</p>
      <p>هذه رسالة اختبار للتأكد من أن نظام البريد الإلكتروني في <strong>جوال سوريا</strong> يعمل بشكل صحيح.</p>
      <p style="background:#f4f8f5;padding:12px;border-radius:8px">إذا وصلتك هذه الرسالة، فهذا يعني أن الربط مع خدمة البريد يعمل.</p>
    `);
    const text = "هذه رسالة اختبار للتأكد من أن نظام البريد الإلكتروني في جوال سوريا يعمل بشكل صحيح.";
    return { subject, html, text };
  }
  if (row.event_type === "order_completed") {
    const items = Array.isArray(p.items) ? p.items : [];
    const itemsHtml = items.map((item: any) =>
      `<tr><td style="padding:9px;border-bottom:1px solid #edf0ed">${escapeHtml(item.name)}${item.variant ? ` — ${escapeHtml(item.variant)}` : ""}</td><td style="padding:9px;border-bottom:1px solid #edf0ed;text-align:center">${escapeHtml(item.quantity)}</td></tr>`
    ).join("");
    const subject = `اكتمل طلبك رقم ${p.order_code ?? ""} – جوال سوريا`;
    const html = shell("اكتمل طلبك بنجاح", `
      <p>مرحباً ${escapeHtml(p.customer_name || "بك")}،</p>
      <p>يسعدنا إبلاغك بأن طلبك لدى <strong>${escapeHtml(p.shop_name)}</strong> أصبح مكتملاً.</p>
      <div style="background:#f4f8f5;border-radius:10px;padding:14px;margin:18px 0">
      <p style="margin:4px 0"><strong>رقم الطلب:</strong> ${escapeHtml(p.order_code)}</p>
      <p style="margin:4px 0"><strong>المتجر:</strong> ${escapeHtml(p.shop_name)}</p>
      <p style="margin:4px 0"><strong>الإجمالي:</strong> ${escapeHtml(p.total_usd)} $</p></div>
      ${itemsHtml ? `<table role="presentation" width="100%" cellspacing="0" style="border-collapse:collapse"><tr><th style="text-align:right;padding:9px">المنتج</th><th>الكمية</th></tr>${itemsHtml}</table>` : ""}
      <p>شكراً لاستخدامك جوال سوريا.</p>`);
    const text = `مرحباً ${p.customer_name || ""}، اكتمل طلبك رقم ${p.order_code} لدى ${p.shop_name}. الإجمالي: ${p.total_usd} دولار. ${SITE_URL}`;
    return { subject, html, text };
  }


  if (row.event_type.startsWith("subscription_expiring_") || row.event_type === "subscription_expired") {
    const days = Number(p.days_left ?? 0);
    const plan = p.plan_code === "yearly" ? "سنوي" : p.plan_code === "trial" ? "تجريبي" : "شهري";
    const endDate = p.ends_at
      ? new Intl.DateTimeFormat("ar", { dateStyle: "long", timeZone: "Asia/Damascus" }).format(new Date(p.ends_at))
      : "—";
    const expired = row.event_type === "subscription_expired";
    const today = row.event_type === "subscription_expiring_today";
    const subject = expired
      ? "انتهى اشتراك متجرك – جوال سوريا"
      : today
        ? "ينتهي اشتراك متجرك اليوم – جوال سوريا"
        : `تذكير: يتبقى ${days} أيام على انتهاء اشتراك متجرك – جوال سوريا`;
    const heading = expired
      ? "انتهت مدة اشتراك متجرك"
      : today
        ? "اشتراك متجرك ينتهي اليوم"
        : "تذكير باقتراب انتهاء الاشتراك";
    const body = `
      <p>مرحباً بك،</p>
      <p>${expired
        ? "نود إعلامك بأن مدة اشتراك متجرك قد انتهت."
        : today
          ? "نذكّرك بأن اشتراك متجرك ينتهي اليوم."
          : `نذكّرك بأن اشتراك متجرك سينتهي خلال ${days} أيام.`}</p>
      <div style="background:#f4f8f5;border-radius:10px;padding:16px;margin:18px 0">
        <p style="margin:4px 0"><strong>المتجر:</strong> ${escapeHtml(p.shop_name)}</p>
        <p style="margin:4px 0"><strong>نوع الاشتراك:</strong> ${plan}</p>
        <p style="margin:4px 0"><strong>تاريخ الانتهاء:</strong> ${escapeHtml(endDate)}</p>
      </div>
      <p>لتجنب انقطاع ظهور متجرك وعروضه، يرجى الدخول إلى لوحة التاجر ثم قسم «اشتراكاتي» واتباع خطوات التجديد.</p>
    `;
    const html = shell(heading, body, "إدارة اشتراكي");
    const text = expired
      ? `انتهى اشتراك متجرك ${p.shop_name} بتاريخ ${endDate}. ادخل إلى لوحة التاجر في ${SITE_URL} لتجديد الاشتراك.`
      : `تذكير: ${today ? "ينتهي اشتراك متجرك اليوم" : `يتبقى ${days} أيام على انتهاء اشتراكك`}. المتجر: ${p.shop_name}. تاريخ الانتهاء: ${endDate}. ${SITE_URL}`;
    return { subject, html, text };
  }


  if (row.event_type.startsWith("subscription_expiring_") || row.event_type === "subscription_expired") {
    const days = Number(p.days_left ?? 0);
    const plan = p.plan_code === "yearly" ? "سنوي" : p.plan_code === "trial" ? "تجريبي" : "شهري";
    const endDate = p.ends_at
      ? new Intl.DateTimeFormat("ar", { dateStyle: "long", timeZone: "Asia/Damascus" }).format(new Date(p.ends_at))
      : "—";
    const expired = row.event_type === "subscription_expired";
    const today = row.event_type === "subscription_expiring_today";
    const subject = expired
      ? "انتهى اشتراك متجرك – جوال سوريا"
      : today
        ? "ينتهي اشتراك متجرك اليوم – جوال سوريا"
        : `تذكير: يتبقى ${days} أيام على انتهاء اشتراك متجرك – جوال سوريا`;
    const heading = expired
      ? "انتهت مدة اشتراك متجرك"
      : today
        ? "اشتراك متجرك ينتهي اليوم"
        : "تذكير باقتراب انتهاء الاشتراك";
    const body = `
      <p>مرحباً بك،</p>
      <p>${expired
        ? "نود إعلامك بأن مدة اشتراك متجرك قد انتهت."
        : today
          ? "نذكّرك بأن اشتراك متجرك ينتهي اليوم."
          : `نذكّرك بأن اشتراك متجرك سينتهي خلال ${days} أيام.`}</p>
      <div style="background:#f4f8f5;border-radius:10px;padding:16px;margin:18px 0">
        <p style="margin:4px 0"><strong>المتجر:</strong> ${escapeHtml(p.shop_name)}</p>
        <p style="margin:4px 0"><strong>نوع الاشتراك:</strong> ${plan}</p>
        <p style="margin:4px 0"><strong>تاريخ الانتهاء:</strong> ${escapeHtml(endDate)}</p>
      </div>
      <p>لتجنب انقطاع ظهور متجرك وعروضه، يرجى الدخول إلى لوحة التاجر ثم قسم «اشتراكاتي» واتباع خطوات التجديد.</p>
    `;
    const html = shell(heading, body, "إدارة اشتراكي");
    const text = expired
      ? `انتهى اشتراك متجرك ${p.shop_name} بتاريخ ${endDate}. ادخل إلى لوحة التاجر في ${SITE_URL} لتجديد الاشتراك.`
      : `تذكير: ${today ? "ينتهي اشتراك متجرك اليوم" : `يتبقى ${days} أيام على انتهاء اشتراكك`}. المتجر: ${p.shop_name}. تاريخ الانتهاء: ${endDate}. ${SITE_URL}`;
    return { subject, html, text };
  }

  const plan = p.plan_code === "yearly" ? "سنوي" : "شهري";
  const endDate = p.ends_at ? new Intl.DateTimeFormat("ar", { dateStyle: "long", timeZone: "Asia/Damascus" }).format(new Date(p.ends_at)) : "—";
  const subject = "تم تفعيل اشتراك متجرك – جوال سوريا";
  const html = shell("تم تفعيل حساب التاجر بنجاح", `
    <p>مرحباً بك في جوال سوريا،</p>
    <p>تمت مراجعة دفعتك وتفعيل اشتراك متجرك <strong>${escapeHtml(p.shop_name)}</strong> بنجاح.</p>
    <div style="background:#f4f8f5;border-radius:10px;padding:16px;margin:18px 0">
      <p style="margin:4px 0"><strong>المتجر:</strong> ${escapeHtml(p.shop_name)}</p>
      <p style="margin:4px 0"><strong>نوع الاشتراك:</strong> ${plan}</p>
      <p style="margin:4px 0"><strong>صالح حتى:</strong> ${escapeHtml(endDate)}</p>
    </div>
    <p>يمكنك الآن الدخول إلى لوحة التاجر وإدارة متجرك وإضافة المنتجات والعروض.</p>`);
  const text = `تم تفعيل حساب التاجر لمتجر ${p.shop_name}. الاشتراك: ${plan}. صالح حتى: ${endDate}. ادخل إلى ${SITE_URL}`;
  return { subject, html, text };
}

Deno.serve(withSupabase({ auth: "secret:jawal_email_dispatch" }, async (req, _ctx) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  if (!RESEND_API_KEY) return Response.json({ error: "RESEND_API_KEY is not configured" }, { status: 500 });

  let webhook: any;
  try { webhook = await req.json(); } catch { return Response.json({ error: "Invalid JSON" }, { status: 400 }); }
  if (webhook?.type !== "INSERT" || webhook?.schema !== "public" || webhook?.table !== "email_outbox" || !webhook?.record?.id) {
    return Response.json({ error: "Unsupported webhook payload" }, { status: 400 });
  }

  const { data: row, error: readError } = await supabase.from("email_outbox")
    .select("id,event_type,entity_id,recipient,payload,status,attempts")
    .eq("id", webhook.record.id).maybeSingle();
  if (readError || !row) return Response.json({ error: readError?.message ?? "Queue row not found" }, { status: 404 });
  if (row.status === "sent") return Response.json({ ok: true, duplicate: true });
  if (row.status === "sending") return Response.json({ ok: true, processing: true }, { status: 202 });
  if (row.attempts >= 5) return Response.json({ ok: false, exhausted: true }, { status: 409 });

  const { data: claimed, error: claimError } = await supabase.from("email_outbox")
    .update({ status: "sending", attempts: row.attempts + 1, last_attempt_at: new Date().toISOString(), last_error: null })
    .eq("id", row.id)
    .eq("status", row.status)
    .select("id")
    .maybeSingle();
  if (claimError) return Response.json({ error: claimError.message }, { status: 500 });
  if (!claimed) return Response.json({ ok: true, duplicate: true }, { status: 202 });

  try {
    const mail = renderEmail(row);
    const response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${RESEND_API_KEY}`,
        "Content-Type": "application/json",
        "Idempotency-Key": `jawal-${row.id}`,
      },
      body: JSON.stringify({ from: FROM, to: [row.recipient], subject: mail.subject, html: mail.html, text: mail.text }),
    });
    const result = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(result?.message || `Resend HTTP ${response.status}`);
    await supabase.from("email_outbox").update({ status: "sent", sent_at: new Date().toISOString(), resend_id: result.id ?? null, next_attempt_at: null, last_error: null }).eq("id", row.id);
    return Response.json({ ok: true, id: result.id });
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    await supabase.from("email_outbox").update({ status: "failed", next_attempt_at: new Date(Date.now() + Math.min(16, 2 ** (row.attempts + 1)) * 60_000).toISOString(), last_error: message.slice(0, 1000) }).eq("id", row.id);
    return Response.json({ error: message }, { status: 502 });
  }
}));
