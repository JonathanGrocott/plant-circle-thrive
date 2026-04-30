import { env } from "../lib/env.js";

type SendReportEmailInput = {
  to: string;
  customerName: string;
  staffName: string;
  notes: string;
  shareUrl: string;
  recommendations: string[];
};

type SendEmailResult = {
  sent: boolean;
  error?: string;
};

const EMAIL_SEND_TIMEOUT_MS = 10_000;

export async function sendReportEmail(input: SendReportEmailInput): Promise<SendEmailResult> {
  if (!env.RESEND_API_KEY) {
    return { sent: false, error: "Email provider is not configured." };
  }

  const from = `${env.REPORT_FROM_NAME} <${env.REPORT_FROM_EMAIL}>`;
  const subject = "Your Plant Circle recommendation report";
  const html = reportHTML(input);
  const text = reportText(input);

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), EMAIL_SEND_TIMEOUT_MS);
  let response: Response;
  try {
    response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      signal: controller.signal,
      headers: {
        Authorization: `Bearer ${env.RESEND_API_KEY}`,
        "Content-Type": "application/json"
      },
      body: JSON.stringify({
        from,
        to: [input.to],
        reply_to: env.REPORT_REPLY_TO_EMAIL ? [env.REPORT_REPLY_TO_EMAIL] : undefined,
        subject,
        html,
        text
      })
    });
  } catch (error) {
    return {
      sent: false,
      error: error instanceof Error ? error.message : "Email provider request failed."
    };
  } finally {
    clearTimeout(timeout);
  }

  if (!response.ok) {
    const message = await response.text();
    return { sent: false, error: message || `Email provider returned ${response.status}.` };
  }

  return { sent: true };
}

function reportHTML(input: SendReportEmailInput): string {
  const recommendations = input.recommendations.length
    ? input.recommendations.map((item) => `<li>${escapeHTML(item)}</li>`).join("")
    : "<li>No recommendations were included.</li>";

  return `
    <div style="font-family: Arial, sans-serif; color: #191415; line-height: 1.5;">
      <h1 style="color: #649084;">Your Plant Circle report is ready</h1>
      <p>Hi ${escapeHTML(input.customerName)},</p>
      <p>${escapeHTML(input.staffName)} created a recommendation report from your latest indoor plant scan.</p>
      <p><a href="${escapeAttribute(input.shareUrl)}" style="color: #649084; font-weight: 700;">Open your report</a></p>
      <h2 style="font-size: 18px;">Suggested plants</h2>
      <ul>${recommendations}</ul>
      ${input.notes.trim() ? `<h2 style="font-size: 18px;">Notes</h2><p>${escapeHTML(input.notes)}</p>` : ""}
      <p style="color: #4a4f4d; font-size: 13px;">Plant Circle recommendations are guidance for indoor placement and care, not a guarantee of plant performance.</p>
    </div>
  `;
}

function reportText(input: SendReportEmailInput): string {
  const recommendations = input.recommendations.length
    ? input.recommendations.map((item) => `- ${item}`).join("\n")
    : "- No recommendations were included.";

  return [
    `Hi ${input.customerName},`,
    "",
    `${input.staffName} created a Plant Circle recommendation report from your latest indoor plant scan.`,
    "",
    `Open your report: ${input.shareUrl}`,
    "",
    "Suggested plants:",
    recommendations,
    input.notes.trim() ? `\nNotes:\n${input.notes}` : "",
    "",
    "Plant Circle recommendations are guidance for indoor placement and care, not a guarantee of plant performance."
  ].join("\n");
}

function escapeHTML(value: string): string {
  return value
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#039;");
}

function escapeAttribute(value: string): string {
  return escapeHTML(value).replaceAll("`", "&#096;");
}
