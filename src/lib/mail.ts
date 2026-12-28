// Sends mail through the business's own mailbox (Hostinger) over SMTP with TLS.
// Inactive until SMTP_USER and SMTP_PASS exist.
import { connect } from "node:tls";

export function mailReady() {
  return !!(process.env.SMTP_USER && process.env.SMTP_PASS);
}

const b64 = (s: string) => Buffer.from(s).toString("base64");

// `to` and `subject` must not contain line breaks: they go into mail headers.
export function sendMail(to: string, subject: string, body: string): Promise<void> {
  const user = process.env.SMTP_USER!, pass = process.env.SMTP_PASS!;
  const host = process.env.SMTP_HOST || "smtp.hostinger.com", port = Number(process.env.SMTP_PORT || 465);
  if (/[\r\n<>]/.test(to) || /[\r\n]/.test(subject)) return Promise.reject(new Error("Unsafe mail header"));
  const message = [
    `From: Grow Your Proof <${user}>`, `To: <${to}>`, `Subject: ${subject}`,
    `Date: ${new Date().toUTCString()}`, `Message-ID: <${Date.now()}.${Math.random().toString(36).slice(2)}@growyourproof.com>`,
    "MIME-Version: 1.0", "Content-Type: text/plain; charset=utf-8", "Content-Transfer-Encoding: base64", "",
    b64(body).replace(/.{76}/g, "$&\r\n"),
  ].join("\r\n");
  // Each step: what to send, and the reply code expected for it.
  const steps: [string, number][] = [
    ["", 220], ["EHLO growyourproof.com", 250], ["AUTH LOGIN", 334], [b64(user), 334], [b64(pass), 235],
    [`MAIL FROM:<${user}>`, 250], [`RCPT TO:<${to}>`, 250], ["DATA", 354], [`${message}\r\n.`, 250],
  ];
  return new Promise((resolve, reject) => {
    const socket = connect({ host, port, servername: host });
    let step = 0, buffer = "";
    const stop = (error?: Error) => {
      socket.destroy();
      if (error) reject(error); else resolve();
    };
    socket.setTimeout(10_000, () => stop(new Error("Mail server timed out")));
    socket.on("error", stop);
    socket.on("close", () => reject(new Error("Mail server closed the connection")));
    socket.on("data", (chunk) => {
      buffer += chunk;
      // A reply is complete when its last line has a space after the code.
      const lines = buffer.split("\r\n").slice(0, -1);
      const last = lines[lines.length - 1];
      if (!last || !/^\d{3} /.test(last) || !buffer.endsWith("\r\n")) return;
      buffer = "";
      const code = Number(last.slice(0, 3));
      if (code !== steps[step][1]) return stop(new Error(`Mail server answered ${code} at step ${step}`));
      if (++step === steps.length) {
        socket.write("QUIT\r\n");
        return stop();
      }
      socket.write(steps[step][0] + "\r\n");
    });
  });
}
