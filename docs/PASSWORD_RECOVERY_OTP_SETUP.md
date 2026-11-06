# Smart Pantry password recovery: email OTP setup

Smart Pantry uses an in-app six-digit recovery code. The Flutter client calls
`resetPasswordForEmail()`, verifies the submitted code with
`verifyOTP(type: OtpType.recovery)`, and then updates the password.

## Required hosted Supabase setting

This is a Dashboard email-template setting; committing Flutter code cannot
change the hosted project's email template.

1. Open the Supabase project `jgcfonrkmseuvoojbkvi`.
2. Go to **Authentication → Email Templates → Reset Password**.
3. Set the subject to:

   `Your Smart Pantry password reset code`

4. Replace the template body with the following HTML:

```html
<div style="font-family: Arial, sans-serif; max-width: 520px; margin: 0 auto; color: #252525;">
  <h2>Reset your Smart Pantry password</h2>
  <p>We received a request to reset the password for your Smart Pantry account.</p>
  <p>Enter this six-digit verification code in the Smart Pantry app:</p>
  <p style="font-size: 32px; font-weight: 700; letter-spacing: 8px; padding: 12px 0;">{{ .Token }}</p>
  <p>If you did not request a password reset, you can ignore this email.</p>
  <p style="font-size: 12px; color: #777;">For your security, do not share this code with anyone.</p>
</div>
```

5. Save the template.

**Important:** The Reset Password template must contain `{{ .Token }}` and
must not contain `{{ .ConfirmationURL }}`. The latter generates a clickable
recovery link rather than the code-entry email required by this app. Do not
change the Signup Confirmation template; it is a separate flow.

## Expected app flow

1. User selects **Forgot Password?** and enters the registered email address.
2. Supabase sends the six-digit code using the Reset Password template.
3. User enters the code in Smart Pantry.
4. The app verifies it with `OtpType.recovery`.
5. The app accepts a new password and confirmation, updates the password,
   signs out, and returns the user to Login.

## Verification checklist

- Request a reset for an existing account.
- Confirm the email contains a six-digit code and no reset-password link.
- Enter the code before it expires; an incorrect or expired code must show an
  error and must not unlock the new-password form.
- Resend a code only after the app's resend cooldown allows it.
- Set a new password, then sign in with the new password.
- Confirm that an old password no longer works.

The hosted Dashboard template change is required before the end-to-end test can
pass. Source changes alone cannot force Supabase to send a code while the hosted
template still renders `{{ .ConfirmationURL }}`.


## Brevo SMTP and Smart Pantry sender identity

Configure this in the hosted Supabase Dashboard under **Project Settings → Authentication → SMTP Settings** (the exact menu label may vary):

| Field | Value |
|---|---|
| Enable Custom SMTP | On |
| Sender name | `Smart Pantry` |
| Sender email | A sender address verified in Brevo |
| Host | `smtp-relay.brevo.com` |
| Port | `587` |
| Username | `c1ba75001@smtp-brevo.com` |
| Password | The Brevo SMTP key (not the Brevo account password or API key) |

The sender name is controlled by Supabase SMTP configuration and applies to both signup confirmation and password recovery emails. The Flutter signup `display_name` is account metadata; it does not control the email's From name.

For the **Confirm Signup** email template, use the branded template stored at
`supabase/templates/confirmation.html`. Copy its HTML into **Authentication → Email Templates → Confirm Signup** in the hosted Dashboard. It uses `{{ .ConfirmationURL }}` for the signup confirmation link and `{{ .Data.display_name }}` for the user's display name.

For the **Reset Password** template, use
`supabase/templates/reset_password.html` and copy its HTML into the hosted
**Reset Password** template. It must use `{{ .Token }}` and must not use
`{{ .ConfirmationURL }}`.

**Hosted-dashboard limitation:** files committed to GitHub do not automatically
update Supabase's hosted SMTP settings or email templates. After saving the
Dashboard settings, send one test signup and one test password reset. Check
that the inbox shows **Smart Pantry** as the sender and that password recovery
contains a code rather than a clickable reset link. Never commit the SMTP key.
