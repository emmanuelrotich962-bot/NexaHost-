const express = require("express");
const cors = require("cors");
const helmet = require("helmet");
const { createClient } = require("@supabase/supabase-js");
const { rateLimit } = require("express-rate-limit");

const app = express();
const PORT = Number(process.env.PORT || 3000);
const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_ANON_KEY = process.env.SUPABASE_ANON_KEY;
const WEB_ORIGIN = process.env.WEB_ORIGIN || "https://nexahost-2.onrender.com";

if (!SUPABASE_URL || !SUPABASE_ANON_KEY) {
  console.error("Missing SUPABASE_URL or SUPABASE_ANON_KEY environment variable.");
  process.exit(1);
}

const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false }
});

app.disable("x-powered-by");
app.set("trust proxy", 1);
app.use(helmet());
app.use(cors({
  origin(origin, callback) {
    // Allow server-to-server and same-origin requests without an Origin header.
    if (!origin || origin === WEB_ORIGIN) return callback(null, true);
    return callback(new Error("Origin not allowed"));
  },
  methods: ["GET", "POST", "OPTIONS"],
  allowedHeaders: ["Content-Type", "Authorization"],
  credentials: false,
  maxAge: 600
}));
app.use(express.json({ limit: "32kb", strict: true }));

const apiLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 100,
  standardHeaders: "draft-8",
  legacyHeaders: false,
  message: { error: "Too many requests. Please try again later." }
});
app.use("/api", apiLimiter);

app.get("/health", (_req, res) => {
  res.set("Cache-Control", "no-store");
  res.status(200).json({ status: "ok", service: "NexaHost API", version: "1.0.0" });
});

app.get("/api/v1/status", (_req, res) => {
  res.set("Cache-Control", "no-store");
  res.json({ service: "NexaHost API", status: "operational", apiVersion: "v1" });
});

async function requireUser(req, res, next) {
  const header = req.get("authorization") || "";
  const match = header.match(/^Bearer\s+(.+)$/i);
  if (!match) return res.status(401).json({ error: "Sign in is required." });

  try {
    const { data, error } = await supabase.auth.getUser(match[1]);
    if (error || !data.user) return res.status(401).json({ error: "Your session is invalid or expired." });
    req.user = data.user;
    return next();
  } catch (_error) {
    return res.status(401).json({ error: "Unable to verify your session." });
  }
}


const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || "";
const adminSupabase = SUPABASE_SERVICE_ROLE_KEY
  ? createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
      auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false }
    })
  : null;

const publishableExtensions = new Set([
  ".html", ".htm", ".css", ".js", ".mjs", ".json", ".txt",
  ".svg", ".png", ".jpg", ".jpeg", ".gif", ".webp", ".ico",
  ".woff", ".woff2", ".ttf", ".otf"
]);

function safeRelativePath(value) {
  if (typeof value !== "string" || !value || value.length > 500) return false;
  if (value.startsWith("/") || value.includes("\\") || value.includes("\\0")) return false;
  const parts = value.split("/");
  return parts.every(part => part && part !== "." && part !== "..");
}

app.get("/api/v1/hosting/readiness", (_req, res) => {
  res.set("Cache-Control", "no-store");
  res.json({
    publishRequestsEnabled: Boolean(adminSupabase),
    publicPublishing: false,
    note: "Public publishing remains disabled until an isolated content-serving domain and DNS routing are configured."
  });
});

app.post("/api/v1/sites/:siteId/publish", requireUser, async (req, res, next) => {
  if (!adminSupabase) {
    return res.status(503).json({ error: "Publishing controls are not configured yet. The server administrator must add the private Supabase service-role key to the API environment." });
  }
  const siteId = req.params.siteId;
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(siteId)) {
    return res.status(400).json({ error: "Invalid website project ID." });
  }
  try {
    const { data: site, error: siteError } = await adminSupabase
      .from("customer_sites")
      .select("id,user_id,site_name,subdomain_slug,status")
      .eq("id", siteId)
      .eq("user_id", req.user.id)
      .maybeSingle();
    if (siteError) throw siteError;
    if (!site) return res.status(404).json({ error: "Website project not found." });
    if (site.status !== "draft" && site.status !== "preview_ready") {
      return res.status(409).json({ error: "This website is already in the publishing workflow." });
    }

    const { data: files, error: filesError } = await adminSupabase
      .from("customer_site_files")
      .select("relative_path,storage_path,content_type,size_bytes")
      .eq("site_id", siteId)
      .eq("user_id", req.user.id);
    if (filesError) throw filesError;
    if (!files || files.length === 0) return res.status(400).json({ error: "Upload website files before requesting publication." });
    if (files.length > 250) return res.status(400).json({ error: "This website exceeds the 250-file limit." });

    let totalBytes = 0;
    let hasIndex = false;
    for (const file of files) {
      if (!safeRelativePath(file.relative_path)) return res.status(400).json({ error: "A website file has an unsafe path." });
      const expectedPrefix = req.user.id + "/" + siteId + "/";
      if (typeof file.storage_path !== "string" || !file.storage_path.startsWith(expectedPrefix)) {
        return res.status(400).json({ error: "A website file is outside its private customer storage area." });
      }
      const extension = file.relative_path.slice(file.relative_path.lastIndexOf(".")).toLowerCase();
      if (!publishableExtensions.has(extension)) return res.status(400).json({ error: "Unsupported website file type: " + extension });
      if (!Number.isSafeInteger(Number(file.size_bytes)) || Number(file.size_bytes) < 0 || Number(file.size_bytes) > 50 * 1024 * 1024) {
        return res.status(400).json({ error: "A website file exceeds the 50 MB file limit." });
      }
      totalBytes += Number(file.size_bytes);
      const finalName = file.relative_path.toLowerCase().split("/").pop();
      if (finalName === "index.html" || finalName === "index.htm") hasIndex = true;
    }
    if (totalBytes > 100 * 1024 * 1024) return res.status(400).json({ error: "Website exceeds the 100 MB total upload limit." });
    if (!hasIndex) return res.status(400).json({ error: "A website must contain an index.html file." });

    const { data: updated, error: updateError } = await adminSupabase
      .from("customer_sites")
      .update({ status: "pending_publish", updated_at: new Date().toISOString() })
      .eq("id", siteId)
      .eq("user_id", req.user.id)
      .in("status", ["draft", "preview_ready"])
      .select("id,site_name,subdomain_slug,status,updated_at")
      .maybeSingle();
    if (updateError) throw updateError;
    if (!updated) return res.status(409).json({ error: "Website status changed. Refresh and try again." });

    res.set("Cache-Control", "no-store");
    return res.status(202).json({
      message: "Publishing request accepted for review. Your website is not public yet.",
      site: updated,
      publicUrl: null
    });
  } catch (error) {
    return next(error);
  }
});


// Domain-provider adapter registry.
// No registrar credentials or live provider adapters are configured yet.
// Keep provider secrets in Render environment variables only when an authorised
// provider relationship and its technical documentation are in place.
const domainProviderAdapters = Object.freeze({
  kenyan: Object.freeze({ market: "kenyan", enabled: false, adapter: null }),
  international: Object.freeze({ market: "international", enabled: false, adapter: null })
});

function normaliseDomainName(value) {
  if (typeof value !== "string") return null;
  const domain = value.trim().toLowerCase().replace(/\\.$/, "");
  if (domain.length > 253) return null;
  const labels = domain.split(".");
  if (labels.length < 2 || labels.some(label =>
    label.length < 1 || label.length > 63 ||
    !/^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?$/.test(label)
  )) return null;
  if (!/^[a-z]{2,63}$/.test(labels[labels.length - 1])) return null;
  return domain;
}

function providerForDomain(domain) {
  return domain.endsWith(".ke")
    ? domainProviderAdapters.kenyan
    : domainProviderAdapters.international;
}

app.get("/api/v1/domains/providers", (_req, res) => {
  res.set("Cache-Control", "no-store");
  res.json({
    markets: [
      { id: "kenyan", label: "Kenyan domains", availabilityLookup: "not_configured" },
      { id: "international", label: "International domains", availabilityLookup: "not_configured" }
    ],
    liveAvailability: false,
    registration: false,
    message: "Provider adapters are not connected. Catalogue entries do not represent live availability or registration support."
  });
});

app.post("/api/v1/domains/availability", requireUser, async (req, res) => {
  const domain = normaliseDomainName(req.body && req.body.domain);
  if (!domain) {
    return res.status(400).json({ error: "Enter a valid domain name, such as example.co.ke or example.com." });
  }

  const provider = providerForDomain(domain);
  if (!provider.enabled || !provider.adapter || typeof provider.adapter.checkAvailability !== "function") {
    res.set("Cache-Control", "no-store");
    return res.status(503).json({
      code: "DOMAIN_PROVIDER_NOT_CONFIGURED",
      domain,
      market: provider.market,
      availability: "not_checked",
      registered: false,
      message: "Live availability checking is not connected for this market yet. No registry lookup was performed."
    });
  }

  // A provider adapter must be implemented and security-reviewed before this
  // branch can be enabled. Never infer availability from a failed provider call.
  return res.status(503).json({
    code: "DOMAIN_PROVIDER_NOT_CONFIGURED",
    domain,
    market: provider.market,
    availability: "not_checked",
    registered: false
  });
});

app.get("/api/v1/me", requireUser, (req, res) => {
  res.set("Cache-Control", "no-store");
  // Return only non-secret identity fields; never return access or refresh tokens.
  res.json({
    id: req.user.id,
    email: req.user.email || null,
    emailVerified: Boolean(req.user.email_confirmed_at)
  });
});

app.use((err, _req, res, _next) => {
  if (err && err.message === "Origin not allowed") {
    return res.status(403).json({ error: "This website origin is not allowed." });
  }
  if (err instanceof SyntaxError && "body" in err) {
    return res.status(400).json({ error: "Invalid JSON request." });
  }
  console.error("Request error:", err && err.message ? err.message : "Unknown error");
  return res.status(500).json({ error: "An unexpected server error occurred." });
});

app.listen(PORT, "0.0.0.0", () => {
  console.log(`NexaHost API listening on port ${PORT}`);
});
