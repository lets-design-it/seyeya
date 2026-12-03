# TricsoftPay Webhook Live Sandbox Checklist

Complete this checklist only after TricsoftPay provides a real `x-webhook-signature` sample.

- [ ] Confirm whether the header is hex or base64.
- [ ] Confirm whether it has a prefix and the exact prefix format.
- [ ] Set `WEBHOOK_SECRET` in the runtime environment; never commit or log it.
- [ ] Capture one real `success` and one real `failed` sandbox request with the raw body and header.
- [ ] Replay each raw body byte-for-byte and verify the HMAC helper accepts the sample.
- [ ] Verify a one-byte body change is rejected with HTTP 401.
- [ ] Remove or invalidate the signature header and confirm HTTP 401.
- [ ] Send the valid success event to staging and confirm HTTP 200 with `{"received":true}`.
- [ ] Repeat the same success event and confirm no booking, folio, or payment amount is duplicated.
- [ ] Send malformed JSON with a valid signature and confirm HTTP 400.
- [ ] Send a valid signature with missing `data.external_id` or unsupported `data.status` and confirm HTTP 400.
- [ ] Trigger an injected downstream failure and confirm HTTP 500, then retry and confirm eventual 200.
- [ ] Confirm delivery audit entries record headers, redacted raw payload, external ID/status, signature validity, HTTP code, and errors.
- [ ] Confirm the dashboard URL is public HTTPS and does not require user-session or API-key authentication.
- [ ] Record the provider retry count, interval, and timeout once supplied by TricsoftPay.
