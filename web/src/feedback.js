// Sends feedback to the app owner's inbox through Web3Forms.
// The key in config.json only says which inbox to deliver to, so it is safe to publish.
import config from "./config.json";

const key = String(config.feedbackKey ?? "").trim();
/** Without a key there is nowhere to deliver to, so the app hides its feedback buttons. */
export const canSendFeedback = /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(key);

/** Resolves to true once the service has accepted the message. */
export async function sendFeedback({ kind, message, email, details, language, trap }) {
  const abort = new AbortController();
  const timer = setTimeout(() => abort.abort(), 20000);
  try {
    const response = await fetch("https://api.web3forms.com/submit", {
      method: "POST", signal: abort.signal, credentials: "omit",
      headers: { "Content-Type": "application/json", Accept: "application/json" },
      body: JSON.stringify({
        access_key: key, subject: `Halal Hai? feedback: ${kind}`, from_name: "Halal Hai?", type: kind, message,
        ...(email && { email }), ...(details && { product_details: details }),
        app_language: language, browser: navigator.userAgent, botcheck: trap,
      }),
    });
    return response.ok && (await response.json()).success === true;
  } catch {
    return false;
  } finally {
    clearTimeout(timer);
  }
}
