const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-expiryguard-secret",
};

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary)
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");
}

function textBase64Url(text: string): string {
  return base64Url(new TextEncoder().encode(text));
}

function pemToDer(pem: string): ArrayBuffer {
  const normalized = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "");
  const binary = atob(normalized);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes.buffer;
}

function parseServiceAccount(value: string): {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri: string;
} {
  let normalized = value.trim().replace(/^\uFEFF/, "");
  if (
    normalized.length >= 2 &&
    normalized.startsWith("'") &&
    normalized.endsWith("'")
  ) {
    normalized = normalized.slice(1, -1);
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(normalized);
    if (typeof parsed === "string") parsed = JSON.parse(parsed);
  } catch (error) {
    throw new Error(
      `Invalid FIREBASE_SERVICE_ACCOUNT_JSON: ${
        error instanceof Error ? error.message : String(error)
      }`,
    );
  }

  if (
    typeof parsed !== "object" ||
    parsed === null ||
    !("project_id" in parsed) ||
    !("client_email" in parsed) ||
    !("private_key" in parsed) ||
    !("token_uri" in parsed) ||
    typeof parsed.project_id !== "string" ||
    typeof parsed.client_email !== "string" ||
    typeof parsed.private_key !== "string" ||
    typeof parsed.token_uri !== "string"
  ) {
    throw new Error(
      "FIREBASE_SERVICE_ACCOUNT_JSON is missing required service account fields",
    );
  }

  return parsed;
}

async function getAccessToken(serviceAccount: {
  client_email: string;
  private_key: string;
  token_uri: string;
}): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = textBase64Url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const payload = textBase64Url(
    JSON.stringify({
      iss: serviceAccount.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: serviceAccount.token_uri,
      iat: now,
      exp: now + 3600,
    }),
  );
  const unsigned = `${header}.${payload}`;

  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(serviceAccount.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  );
  const jwt = `${unsigned}.${base64Url(new Uint8Array(signature))}`;

  const response = await fetch(serviceAccount.token_uri, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=${encodeURIComponent(jwt)}`,
  });
  if (!response.ok) {
    throw new Error(`Google OAuth failed: ${await response.text()}`);
  }
  const data = await response.json();
  return data.access_token;
}

async function sendFcm(
  accessToken: string,
  projectId: string,
  token: string,
  title: string,
  body: string,
  data: Record<string, string>,
) {
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token,
          notification: { title, body },
          data,
          android: { priority: "high" },
          apns: {
            headers: { "apns-priority": "10" },
            payload: { aps: { sound: "default" } },
          },
        },
      }),
    },
  );
  if (!response.ok) {
    throw new Error(`FCM send failed: ${await response.text()}`);
  }
  return response.json();
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const dispatchSecret = Deno.env.get("PUSH_DISPATCH_SECRET");
  if (
    !dispatchSecret ||
    request.headers.get("x-expiryguard-secret") !== dispatchSecret
  ) {
    return new Response("Forbidden", { status: 403, headers: corsHeaders });
  }

  const serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
  if (!serviceAccountJson) {
    return new Response("Missing Firebase service account", {
      status: 500,
      headers: corsHeaders,
    });
  }

  try {
    const rawBody = await request.text();
    let payload: Record<string, unknown>;
    try {
      payload = JSON.parse(rawBody);
    } catch (_) {
      const decoded = rawBody.trim();
      if (decoded.startsWith('"') && decoded.endsWith('"')) {
        payload = JSON.parse(JSON.parse(decoded));
      } else {
        throw new Error(`Invalid JSON body: ${rawBody}`);
      }
    }
    const userId = payload.user_id as string;
    const title = payload.title as string;
    const body = payload.body as string;
    if (!userId || !title || !body) {
      return new Response("Missing notification payload", {
        status: 400,
        headers: corsHeaders,
      });
    }

    const serviceAccount = parseServiceAccount(serviceAccountJson);
    if (payload.dry_run === true) {
      await getAccessToken(serviceAccount);
      return new Response(JSON.stringify({ authenticated: true, sent: 0 }), {
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !supabaseKey) {
      return new Response("Missing Supabase server credentials", {
        status: 500,
        headers: corsHeaders,
      });
    }

    const tokensResponse = await fetch(
      `${supabaseUrl}/rest/v1/notification_delivery_tokens?user_id=eq.${encodeURIComponent(userId)}&select=token`,
      {
        headers: {
          apikey: supabaseKey,
          Authorization: `Bearer ${supabaseKey}`,
        },
      },
    );
    if (!tokensResponse.ok) {
      throw new Error(await tokensResponse.text());
    }
    const tokens = await tokensResponse.json() as Array<{ token: string }>;
    if (tokens.length === 0) {
      return new Response(JSON.stringify({ sent: 0 }), {
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const accessToken = await getAccessToken(serviceAccount);
    const sent = [];
    for (const item of tokens) {
      sent.push(
        await sendFcm(
          accessToken,
          serviceAccount.project_id,
          item.token,
          title,
          body,
          {
            type: payload.type ?? "notification",
            entity_type: payload.entity_type ?? "",
            entity_id: payload.entity_id ?? "",
          },
        ),
      );
    }
    return new Response(JSON.stringify({ sent: sent.length }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error) {
    return new Response(String(error?.message ?? error), {
      status: 500,
      headers: corsHeaders,
    });
  }
});
