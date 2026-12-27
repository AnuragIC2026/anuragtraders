// Staff accounts for the Anurag Traders app. Only an active admin can add staff, reset passwords
// or switch people off. The very first admin can be created once, while no staff exist.
// Passwords: 15 to 64 characters (NIST SP 800-63B-4 minimum for a password used alone), spaces
// allowed, common passwords and ones containing the user ID refused. Before Supabase stores it, each
// password is mixed with a secret "pepper" that lives only in the database, so guessing directly
// against Supabase sign-in is useless. Sign-in goes through this service, which locks a user ID after
// repeated wrong passwords. Staff set their own password at first sign-in; admin never knows it.
import { createClient } from "npm:@supabase/supabase-js@2";

const ORIGINS = ["https://app.anuragtraders.com", "https://anuragic2026.github.io", "http://localhost:8080", "http://127.0.0.1:8080"];
const DOMAIN = "staff.anuragtraders.com"; // sign-in names only; no email is ever sent
const ROLES = ["admin", "viewer", "manager", "salesman"];
// "viewer" is a view-only admin: stored as role admin with ro = true. Sees everything, changes nothing.
const roOf = (role) => role === "viewer";
const dbRole = (role) => (role === "viewer" ? "admin" : role);
const enc = new TextEncoder();
let pepperKey = null;

async function derive(sb, login, pin) {
  if (!pepperKey) {
    const { data, error } = await sb.rpc("staff_pepper");
    if (error || !data) throw new Error("pepper");
    pepperKey = await crypto.subtle.importKey("raw", enc.encode(data), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  }
  const sig = new Uint8Array(await crypto.subtle.sign("HMAC", pepperKey, enc.encode(login + ":" + pin)));
  let b = ""; for (const x of sig) b += String.fromCharCode(x);
  return "at2." + btoa(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export async function handle(req, sb, signer) {
  const origin = req.headers.get("origin") || "";
  const cors = {
    "Access-Control-Allow-Origin": ORIGINS.includes(origin) ? origin : ORIGINS[0],
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
  const out = (body, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return out({ error: "Use POST." }, 405);

  let b = {};
  try { b = await req.json(); } catch (_) { return out({ error: "Bad request." }, 400); }
  const act = String(b.action || "");

  const clean = {
    name: (v) => String(v || "").replace(/\s+/g, " ").trim().slice(0, 60),
    login: (v) => String(v || "").trim().toLowerCase(),
    sal: (v) => String(v || "").replace(/\s+/g, " ").trim().toUpperCase().slice(0, 40),
  };
  const okLogin = (v) => /^[a-z0-9][a-z0-9._-]{2,29}$/.test(v);
  const COMMON = ["password", "passw0rd", "qwerty", "123456", "111111", "000000", "abc123", "iloveyou", "welcome", "admin",
    "letmein", "anurag", "anuragtraders", "traders", "crompton", "guwahati", "india", "changeme", "login", "secret"];
  const pwOf = (b) => String(b.password ?? b.pin ?? "");
  const pwProblem = (pw, login) => {
    const n = [...pw].length;
    if (n < 15) return "Password must be at least 15 characters. A short sentence of 3 or 4 words works well.";
    if (n > 64) return "Password can be at most 64 characters.";
    const flat = pw.toLowerCase().replace(/[^a-z0-9]/g, "");
    if (new Set(flat).size < 5) return "That password is too easy to guess. Use a few different words.";
    const lid = (login || "").replace(/[^a-z0-9]/g, "");
    if (lid.length >= 4 && flat.includes(lid)) return "The password cannot contain the user ID.";
    let left = flat; for (const w of COMMON) left = left.split(w).join("");
    left = left.replace(/0123456789|1234567890|9876543210|abcdefghij|qwertyuiop/g, "");
    if (left.length < 8) return "That password is too easy to guess. Use a few different words.";
    return "";
  };

  // activity log: who, what, from which address and device
  const ipAddr = (req.headers.get("x-forwarded-for") || "").split(",")[0].trim() || "unknown";
  const ua = req.headers.get("user-agent") || "";
  const device = String(b.device || "").slice(0, 40) || (/Android/i.test(ua) ? "Android phone" : /iPhone|iPad/i.test(ua) ? "iPhone" : ua ? "Computer" : "");
  const log = async (user, kind, detail) => { try { await sb.rpc("activity_add", { p_user: user || null, p_kind: kind, p_detail: detail || "", p_ip: ipAddr, p_device: device }); } catch (_) { /* logging never blocks */ } };
  const idOfLogin = async (login) => {
    const { data: us } = await sb.auth.admin.listUsers({ page: 1, perPage: 500 });
    return (us?.users || []).find((x) => x.email === `${login}@${DOMAIN}`)?.id || null;
  };
  const nameOf = async (id) => (await sb.from("profiles").select("name").eq("id", id).maybeSingle()).data?.name || "someone";

  const { count, error: ce } = await sb.from("profiles").select("id", { count: "exact", head: true });
  if (ce) return out({ error: "Could not reach the staff list." }, 500);
  const empty = (count || 0) === 0;

  if (act === "status") return out({ setup: empty });

  if (act === "login") {
    const login = clean.login(b.login), pin = pwOf(b);
    const kU = "u:" + login, kI = "ip:" + ipAddr;
    const wait = async (k) => (await sb.rpc("login_gate", { p_key: k })).data || 0;
    const lockMsg = (s) => `Too many wrong passwords. Try again in ${Math.max(1, Math.ceil(s / 60))} minute${s > 60 ? "s" : ""}, or ask the admin to set a new password.`;
    const wU = await wait(kU), wI = await wait(kI);
    if (wU || wI) {
      await log(okLogin(login) ? await idOfLogin(login) : null, "signin_blocked", `user ID "${login.slice(0, 30)}": ${wU ? "this user ID" : "this internet address"} is locked after wrong passwords`);
      return out({ error: lockMsg(Math.max(wU, wI)) }, 429);
    }
    const bad = async () => {
      const [a, c] = await Promise.all([sb.rpc("login_failed", { p_key: kU }), sb.rpc("login_failed", { p_key: kI })]);
      await sleep(400);
      const s = Math.max(a.data || 0, c.data || 0);
      const who = okLogin(login) ? await idOfLogin(login) : null;
      await log(who, "signin_failed", `user ID "${login.slice(0, 30)}"${who ? ": wrong password" : ": no such user ID"}${s ? `; now locked for ${Math.ceil(s / 60)} minutes` : ""}`);
      return out({ error: s ? lockMsg(s) : "Wrong user ID or password." }, s ? 429 : 401);
    };
    if (!okLogin(login) || !pin || [...pin].length > 64) return bad();
    const email = `${login}@${DOMAIN}`;
    const r = await signer.signInWithPassword({ email, password: await derive(sb, login, pin) });
    if (r.error?.code === "user_banned") { await log(await idOfLogin(login), "signin_refused", "login is switched off"); return out({ error: "This login is switched off. Ask the admin." }, 403); }
    if (r.error || !r.data?.session) return bad();
    const { data: pr } = await sb.from("profiles").select("active").eq("id", r.data.user.id).maybeSingle();
    if (!pr || !pr.active) { await log(r.data.user.id, "signin_refused", "login is switched off"); return out({ error: "This login is switched off. Ask the admin." }, 403); }
    await sb.rpc("login_ok", { p_key: kU });
    const s = r.data.session;
    const { data: fu } = await sb.auth.admin.getUserById(r.data.user.id);
    const am = fu?.user?.app_metadata || {};
    // logins from the PIN days, and passwords set by admin, must be replaced by the person's own password
    const mustChange = am.pw_v !== 3 || !!am.must_change;
    await log(r.data.user.id, "signin", mustChange ? "with a temporary password; must choose own" : "");
    return out({ session: { access_token: s.access_token, refresh_token: s.refresh_token }, mustChange });
  }

  async function create(name, login, pin, role, salesman, mustChange) {
    const { data, error } = await sb.auth.admin.createUser({
      email: `${login}@${DOMAIN}`, password: await derive(sb, login, pin), email_confirm: true,
      user_metadata: { name }, app_metadata: { pw_v: 3, must_change: !!mustChange },
    });
    if (error) {
      const m = String(error.message || "");
      return { error: /already|registered|exists/i.test(m) ? "That user ID is already taken." : "Could not create the login." };
    }
    const id = data.user.id;
    const { error: pe } = await sb.from("profiles").insert({ id, name, role: dbRole(role), ro: roOf(role), salesman: dbRole(role) === "admin" ? null : (salesman || null), active: true });
    if (pe) { await sb.auth.admin.deleteUser(id); return { error: "Could not save the staff profile." }; }
    return { id };
  }

  function check(name, login, pw) {
    if (!name) return "Enter a name.";
    if (!okLogin(login)) return "User ID: 3 to 30 letters or numbers, no spaces.";
    return pwProblem(pw, login);
  }

  if (act === "setup") {
    if (!empty) return out({ error: "Setup is already done. Ask the admin to add you." }, 403);
    const name = clean.name(b.name), login = clean.login(b.login), pin = pwOf(b);
    const bad = check(name, login, pin);
    if (bad) return out({ error: bad }, 400);
    const r = await create(name, login, pin, "admin", null, false);
    if (!r.error) await log(r.id, "setup", `first admin login created: ${name}, user ID ${login}`);
    return r.error ? out(r, 400) : out({ ok: true });
  }

  // everything else: signed-in, active admin only
  const token = (req.headers.get("authorization") || "").replace(/^Bearer\s+/i, "");
  const { data: who } = token ? await sb.auth.getUser(token) : { data: null };
  const uid = who?.user?.id;
  if (!uid) return out({ error: "Please sign in again." }, 401);
  const { data: me } = await sb.from("profiles").select("role,active,salesman,ro").eq("id", uid).maybeSingle();
  if (!me || !me.active) return out({ error: "This login is switched off. Ask the admin." }, 403);

  // anyone signed in: change own password
  if (act === "mypw") {
    const { data: fu } = await sb.auth.admin.getUserById(uid);
    const u = fu?.user, login = String(u?.email || "").split("@")[0], am = u?.app_metadata || {};
    const pw = String(b.password || ""), cur = String(b.current || "");
    const forced = am.pw_v !== 3 || !!am.must_change;
    if (!forced) {
      const kU = "u:" + login;
      const lockS = (await sb.rpc("login_gate", { p_key: kU })).data || 0;
      if (lockS) return out({ error: "Too many wrong passwords. Try again later." }, 429);
      const ok = await signer.signInWithPassword({ email: u.email, password: await derive(sb, login, cur) });
      if (ok.error) { await sb.rpc("login_failed", { p_key: kU }); await log(uid, "password_change_failed", "current password was wrong"); return out({ error: "Your current password is wrong." }, 401); }
    }
    const bad = pwProblem(pw, login);
    if (bad) return out({ error: bad }, 400);
    if (pw === cur) return out({ error: "Choose a password different from the current one." }, 400);
    const { error } = await sb.auth.admin.updateUserById(uid, { password: await derive(sb, login, pw), app_metadata: { pw_v: 3, must_change: false } });
    if (!error) await log(uid, "password_changed", forced ? "chose own password (replacing a temporary one)" : "changed own password");
    return error ? out({ error: "Could not change the password." }, 500) : out({ ok: true });
  }

  // a salesman working with another salesman today: names of all salesmen, or one salesman's parties (name, area, dues).
  // The full list is not readable by salesmen directly; each pick is written to the activity log.
  if (act === "dir") {
    const { data: row } = await sb.from("docs").select("data").eq("coll", "pdir").eq("id", "all").maybeSingle();
    const by = row?.data?.by || {};
    const want = String(b.s || "").toUpperCase().replace(/[^A-Z0-9 ._-]/g, "").slice(0, 40);
    if (!want) return out({ names: Object.keys(by).sort() });
    if (!by[want]) return out({ error: "No parties found for that salesman." }, 404);
    await log(uid, "cover", `opened ${want}'s party list (working with him today)`);
    return out({ s: want, rows: by[want] });
  }

  // a salesman the admin has ticked to visit every salesman's parties: all parties at once (name, area, dues only)
  if (act === "dirall") {
    const { data: rv } = await sb.from("docs").select("data").eq("coll", "cfg").eq("id", "rovers").maybeSingle();
    const codes: string[] = (rv?.data?.codes || []).map((x: string) => String(x).toUpperCase());
    const mine = String(me.salesman || "").toUpperCase();
    if (me.role !== "salesman" || !mine || !codes.includes(mine)) return out({ error: "Only someone the admin allows can see every party." }, 403);
    const { data: row } = await sb.from("docs").select("data").eq("coll", "pdir").eq("id", "all").maybeSingle();
    await log(uid, "cover", "opened the list of every salesman's parties (visits all parties)");
    return out({ by: row?.data?.by || {} });
  }

  if (me.role !== "admin") return out({ error: "Only the admin can manage staff." }, 403);

  if (act === "list") {
    const { data: ps, error } = await sb.from("profiles").select("id,name,role,salesman,active,created_at,ro").order("created_at");
    if (error) return out({ error: "Could not load staff." }, 500);
    const { data: us } = await sb.auth.admin.listUsers({ page: 1, perPage: 500 });
    const by = new Map((us?.users || []).map((u) => [u.id, u]));
    return out({
      me: uid,
      ro: !!me.ro,
      staff: ps.map((p) => {
        const u = by.get(p.id);
        return { ...p, login: (u?.email || "").split("@")[0], last: u?.last_sign_in_at || null };
      }),
    });
  }

  // a view-only admin can see the staff list but cannot add, change or switch off anyone
  if (me.ro) return out({ error: "View only: your login cannot change anything." }, 403);

  if (act === "add") {
    const name = clean.name(b.name), login = clean.login(b.login), pin = pwOf(b), role = String(b.role || "");
    const salesman = clean.sal(b.salesman);
    const bad = check(name, login, pin);
    if (bad) return out({ error: bad }, 400);
    if (!ROLES.includes(role)) return out({ error: "Pick a role." }, 400);
    if (role === "salesman" && !salesman) return out({ error: "Pick the salesman name used in Tally." }, 400);
    const r = await create(name, login, pin, role, salesman, true);
    if (!r.error) await log(uid, "staff_added", `${name}, ${role === "viewer" ? "view only admin" : role}${dbRole(role) !== "admin" && salesman ? " (" + salesman + ")" : ""}, user ID ${login}`);
    return r.error ? out(r, 400) : out({ ok: true, id: r.id });
  }

  const id = String(b.id || "");
  const { data: t } = id ? await sb.from("profiles").select("id,role,active").eq("id", id).maybeSingle() : { data: null };
  if (!t) return out({ error: "Staff member not found." }, 404);

  if (act === "pw" || act === "pin") {
    const pin = pwOf(b);
    const { data: tu } = await sb.auth.admin.getUserById(id);
    const login = String(tu?.user?.email || "").split("@")[0];
    if (!login) return out({ error: "Staff member not found." }, 404);
    const bad = pwProblem(pin, login);
    if (bad) return out({ error: bad }, 400);
    // a password set by admin is temporary: the person must choose their own at next sign-in
    const { error } = await sb.auth.admin.updateUserById(id, { password: await derive(sb, login, pin), app_metadata: { pw_v: 3, must_change: id !== uid } });
    if (error) return out({ error: "Could not change the password." }, 500);
    await sb.rpc("login_ok", { p_key: "u:" + login });
    await log(uid, "password_reset", `temporary password set for ${await nameOf(id)} (user ID ${login})`);
    return out({ ok: true });
  }

  if (act === "active") {
    const on = !!b.active;
    if (id === uid && !on) return out({ error: "You cannot switch off your own login." }, 400);
    const { error } = await sb.from("profiles").update({ active: on }).eq("id", id);
    if (error) return out({ error: "Could not update." }, 500);
    await sb.auth.admin.updateUserById(id, { ban_duration: on ? "none" : "876000h" });
    await log(uid, on ? "staff_switched_on" : "staff_switched_off", await nameOf(id));
    return out({ ok: true });
  }

  if (act === "edit") {
    const name = clean.name(b.name), role = String(b.role || ""), salesman = clean.sal(b.salesman);
    if (!name) return out({ error: "Enter a name." }, 400);
    if (!ROLES.includes(role)) return out({ error: "Pick a role." }, 400);
    if (role === "salesman" && !salesman) return out({ error: "Pick the salesman name used in Tally." }, 400);
    if (id === uid && role !== "admin") return out({ error: "You cannot remove your own admin role." }, 400);
    const before = await nameOf(id);
    const { error } = await sb.from("profiles").update({ name, role: dbRole(role), ro: roOf(role), salesman: dbRole(role) === "admin" ? null : (salesman || null) }).eq("id", id);
    if (!error) await log(uid, "staff_edited", `${before} is now: ${name}, ${role === "viewer" ? "view only admin" : role}${dbRole(role) !== "admin" && salesman ? " (" + salesman + ")" : ""}`);
    return error ? out({ error: "Could not update." }, 500) : out({ ok: true });
  }

  return out({ error: "Unknown action." }, 400);
}

if (typeof Deno !== "undefined") {
  const sb = createClient(Deno.env.get("SUPABASE_URL"), Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  // a separate client for signing staff in, so the service client keeps its own rights
  const signer = createClient(Deno.env.get("SUPABASE_URL"), Deno.env.get("SUPABASE_ANON_KEY"), {
    auth: { persistSession: false, autoRefreshToken: false },
  }).auth;
  Deno.serve((req) => handle(req, sb, signer));
}
