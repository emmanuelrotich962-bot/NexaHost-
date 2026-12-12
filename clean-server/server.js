const express = require("express");
const cors = require("cors");
const helmet = require("helmet");
const { rateLimit } = require("express-rate-limit");
const { createClient } = require("@supabase/supabase-js");

const app = express();
const PORT = Number(process.env.PORT || 10000);
const SUPABASE_URL = process.env.SUPABASE_URL || "";
const SUPABASE_ANON_KEY = process.env.SUPABASE_ANON_KEY || "";
const WEB_ORIGIN = process.env.WEB_ORIGIN || "";
const DOMAIN_PROVIDER = process.env.DOMAIN_PROVIDER || "disabled";

if (!SUPABASE_URL || !SUPABASE_ANON_KEY) {
  console.error("Missing SUPABASE_URL or SUPABASE_ANON_KEY.");
  process.exit(1);
}

const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: {
    persistSession: false,
    autoRefreshToken: false,
    detectSessionInUrl: false
  }
});

app.disable("x-powered-by");
app.set("trust proxy", 1);
app.use(helmet());
app.use(cors({
  origin(origin, callback) {
    if (!origin || (WEB_ORIGIN && origin === WEB_ORIGIN)) {
      return callback(null, true);
    }
    return callback(new Error("Origin not allowed"));
  },
  methods: ["GET", "POST", "OPTIONS"],
  allowedHeaders: ["Content-Type", "Authorization"],
  credentials: false,
  maxAge: 600
}));
app.use(express.json({ limit: "16kb", strict: true }));

const limiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 90,
  standardHeaders: "draft-8",
  legacyHeaders: false
});
app.use("/api", limiter);

app.get("/", (_req, res) => {
  res.set("Cache-Control", "public, max-age=300, stale-while-revalidate=600");
  res.json({
    name: "NexaHost API",
    version: "1.0.0",
    message: "NexaHost clean server foundation"
  });
});

app.get("/health", (_req, res) => {
  res.set("Cache-Control", "no-store");
  res.status(200).json({
    status: "ok",
    service: "NexaHost API",
    version: "1.0.0"
  });
});

app.get("/api/v1/status", (_req, res) => {
  res.set("Cache-Control", "public, max-age=300, stale-while-revalidate=600");
  res.json({
    service: "NexaHost",
    apiVersion: "v1",
    status: "operational",
    capabilities: {
      accountAuthentication: "configured",
      domainAvailability: "not_configured",
      domainRegistration: "not_configured",
      hostingProvisioning: "not_configured",
      dnsManagement: "not_configured",
      payments: "not_configured"
    }
  });
});

async function requireUser(req, res, next) {
  const authorization = req.get("authorization") || "";
  const match = authorization.match(/^Bearer\s+(.+)$/i);
  if (!match) {
    return res.status(401).json({ error: "Sign in is required." });
  }

  try {
    const { data, error } = await supabase.auth.getUser(match[1]);
    if (error || !data.user) {
      return res.status(401).json({ error: "Session is invalid or expired." });
    }
    req.user = data.user;
    return next();
  } catch (_error) {
    return res.status(401).json({ error: "Unable to verify the session." });
  }
}

app.get("/api/v1/me", requireUser, (req, res) => {
  res.set("Cache-Control", "no-store");
  res.json({
    authenticated: true,
    user: {
      id: req.user.id,
      email: req.user.email || null
    }
  });
});

app.post("/api/v1/domains/availability", requireUser, (req, res) => {
  const domain = typeof req.body?.domain === "string"
    ? req.body.domain.trim().toLowerCase()
    : "";

  if (!domain || domain.length > 253 ||
      !/^(?=.{1,253}$)([a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/.test(domain)) {
    return res.status(400).json({ error: "Enter a valid domain name." });
  }

  if (DOMAIN_PROVIDER === "disabled") {
    return res.status(503).json({
      status: "not_checked",
      available: null,
      code: "DOMAIN_PROVIDER_NOT_CONFIGURED",
      message: "Live availability checks are not enabled yet. NexaHost has not checked this domain."
    });
  }

  return res.status(501).json({
    status: "not_implemented",
    available: null,
    message: "The authorised provider adapter has not been implemented."
  });
});


app.get("/api/v1/domains/providers", (_req, res) => {
  res.set("Cache-Control", "public, max-age=300, stale-while-revalidate=600");
  res.json({
    markets: [
      { id: "kenyan", availabilityLookup: false, registration: false },
      { id: "international", availabilityLookup: false, registration: false }
    ],
    liveAvailability: false,
    registration: false,
    dnsManagement: false,
    payments: false
  });
});

app.post("/api/v1/sites/:siteId/publish", requireUser, (_req, res) => {
  res.set("Cache-Control", "no-store");
  return res.status(503).json({
    code: "PUBLISHING_NOT_CONFIGURED",
    status: "not_active",
    message: "Website publishing is not enabled yet. Your files remain private in your account."
  });
});

app.use((err, _req, res, _next) => {
  if (err?.message === "Origin not allowed") {
    return res.status(403).json({ error: "Origin not allowed." });
  }
  console.error("Unhandled request error:", err?.message || "unknown");
  return res.status(500).json({ error: "Internal server error." });
});

app.listen(PORT, "0.0.0.0", () => {
  console.log(`NexaHost clean API listening on port ${PORT}`);
});