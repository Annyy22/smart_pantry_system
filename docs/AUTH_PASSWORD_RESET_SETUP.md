# Smart Pantry password reset setup

This project sends password recovery requests with the native callback URI:

`com.anny.smartpantry://login-callback/`

The URI is already registered in `AuthRepository` and in the Android activity intent filter. Keep the two values identical.

## 1. Configure the Supabase redirect allowlist

In the Supabase Dashboard for project `jgcfonrkmseuvoojbkvi`:

1. Open **Authentication → URL Configuration**.
2. Under **Redirect URLs**, add exactly:
   `com.anny.smartpantry://login-callback/`
3. Save the configuration.

Do not use `localhost` as the Android callback. The Site URL is a fallback; the app callback must be explicitly allowlisted.

## 2. Configure the Reset Password email template

1. Open **Authentication → Email Templates → Reset Password**.
2. Set the subject to **Reset your Smart Pantry password**.
3. Replace the message body with the complete HTML in `supabase/templates/reset_password.html`.
4. Save the template.

The template uses Supabase's `{{ .ConfirmationURL }}` variable. Do not replace it with a hard-coded URL or the Site URL.

## 3. Verify SMTP delivery

If the email still arrives with an empty body after saving the template, check **Authentication → Emails → SMTP Settings** and the SMTP provider's delivery logs. The template controls the message body; SMTP controls delivery. Disable click tracking/link rewriting for Supabase authentication links if the SMTP provider offers it.

## 4. Test on Android

1. Install a build containing the current branch.
2. Request a reset for an existing account.
3. Confirm the email has a visible **Reset my password** button and a fallback link.
4. Tap the button on the Android device. It should open Smart Pantry on the password recovery form.
5. Enter a new password (minimum 8 characters) and enter it again in Confirm new password.
6. A mismatch must block submission. A matching pair updates the Supabase Auth password.
7. The app signs out after a successful update and returns to Login; sign in with the new password.

A recovery email can only be verified end-to-end after the Dashboard allowlist and template are saved and a real email is received on a device.
