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
