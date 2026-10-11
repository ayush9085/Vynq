import { Resend } from 'resend';

const RESEND_API_KEY = import.meta.env?.VITE_RESEND_API_KEY || process.env?.RESEND_API_KEY;

export const resend = RESEND_API_KEY ? new Resend(RESEND_API_KEY) : null;

export async function sendWelcomeEmail(toEmail) {
  try {
    const data = await resend.emails.send({
      from: 'Vynk <welcome@vynk.space>',
      to: [toEmail || 'heyvynk@gmail.com'],
      subject: 'Welcome to Vynk Early Access! 😉',
      html: '<p>Congrats on joining the <strong>Vynk Waitlist</strong>!</p>'
    });
    return { success: true, data };
  } catch (error) {
    console.error('Error sending email via Resend:', error);
    return { success: false, error };
  }
}
