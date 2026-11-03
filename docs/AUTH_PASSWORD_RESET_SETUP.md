# Smart Pantry password reset OTP setup

Smart Pantry uses Supabase's password-recovery OTP flow. Users do not need their current password and do not need to open a reset link.

## 1. Configure the Supabase Reset Password email template

In the Supabase Dashboard for project `jgcfonrkmseuvoojbkvi`:

1. Open **Authentication → Email Templates → Reset Password**.
2. Set the subject to **Your Smart Pantry password reset code**.
3. Replace the message body with the complete HTML in `supabase/templates/reset_password.html`.
4. Save the template.

The template must contain `{{ .Token }}` so Supabase sends the numeric recovery code. Do not use `{{ .ConfirmationURL }}` for this in-app OTP flow.

## 2. Verify SMTP delivery

Send a recovery request for an existing account and confirm that the email contains the one-time code. If the email is delayed or empty, check **Authentication → Emails → SMTP Settings** and the SMTP provider's delivery logs. Supabase email rate limits may restrict repeated test requests.

## 3. Test on Android

1. Open Login → **Forgot Password?**.
2. Enter the registered email address and tap **Send verification code**.
3. Confirm the email contains a numeric code.
4. Enter the code in Smart Pantry and tap **Verify code**.
5. After successful verification, the app displays **New password** and **Confirm new password**.
6. A password shorter than 8 characters or a mismatch must be rejected.
7. Tap **Update password**. The app signs out after a successful update; sign in with the new password.

The app only updates a password after Supabase accepts an `OtpType.recovery` OTP and establishes a recovery session. Configure the email template in the Supabase Dashboard manually; a repository commit does not change the live Dashboard template.
