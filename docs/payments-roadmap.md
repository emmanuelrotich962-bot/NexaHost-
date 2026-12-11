# NexaHost payment integration roadmap

**Status: design only — no live payment collection is enabled.**

NexaHost must not accept money for domain registration, hosting activation, renewals, or any service until the service is actually deliverable, an approved merchant/provider account is in place, and the end-to-end flow has passed sandbox and production checks.

## Payment methods to support

| Method | Intended role | Integration route | Status |
|---|---|---|---|
| M-Pesa (Kenya) | Primary local checkout | Safaricom Daraja 3.0, starting with STK Push; consider C2B reconciliation where appropriate | Not connected |
| Cards (Visa/Mastercard) | Local and international customers | Approved payment service provider (PSP) hosted checkout | Not connected |
| Airtel Money | Alternative Kenyan/East African mobile money | Only through an approved PSP/provider that supports the customer's market | Not connected |
| Bank transfer | Customers who prefer bank payments | PSP-supported bank transfer or verified manual reconciliation workflow | Not connected |
| Other regional mobile money | International/African markets | Add per-country PSP adapters only after provider coverage and settlement are confirmed | Not connected |

### Candidate providers to evaluate

- **Safaricom Daraja 3.0:** direct M-Pesa API route. Requires the appropriate Safaricom developer/merchant onboarding and production approval. Sandbox first.
- **Pesapal:** candidate multi-method gateway for mobile money and cards; merchant onboarding and contract are required before going live.
- **Flutterwave:** candidate aggregator; its Kenya documentation currently lists M-Pesa and cards, with available methods depending on verified account settings and country/currency.
- Additional providers may be evaluated later, but only after checking current Central Bank of Kenya authorisation, supported countries, settlement currencies, fees, refunds, and merchant eligibility.

A provider being listed here does not mean NexaHost has an account, approval, contract, or active integration with it.

## Secure payment architecture

1. Customer signs in and chooses an existing domain or hosting order.
2. NexaHost API loads the order and its price from trusted server-side records. The browser must never set the payable amount or mark an order as paid.
3. API creates a unique payment-attempt record with an internal reference, currency, amount, provider, and status `pending`.
4. API starts the provider checkout/STK request using server-only credentials stored in Render environment variables or a managed secret store.
5. Customer completes the payment with the provider. NexaHost displays only a pending state until the provider confirms the result.
6. Provider callback/webhook is received by a dedicated HTTPS endpoint. Validate the provider's authentication/signature where supported, verify transaction details with the provider when appropriate, and match amount, currency, merchant reference, and internal order.
7. Process callbacks idempotently so duplicate callbacks cannot double-credit an order. Record a durable audit event and update payment/order state in one controlled server-side operation.
8. Reconcile pending/ambiguous transactions using provider status queries and settlement reports. Never treat a screenshot, browser redirect, or customer-entered M-Pesa code as sufficient proof.
9. Only after confirmed payment and successful provisioning should the order become paid/active. If provisioning fails after payment, create a review/refund workflow rather than falsely activating the service.

## Planned database model

Add a dedicated payments ledger only after the payment flow and provider contract are selected. Proposed fields:

- payment id, internal order id and customer id
- provider key and provider transaction/reference ids
- unique internal merchant reference / idempotency key
- amount in minor currency units and ISO currency code
- payment status: `pending`, `succeeded`, `failed`, `cancelled`, `expired`, `refunded`, `review_required`
- safe provider response metadata (allow-listed fields only; never credentials or full card details)
- created, updated, confirmed, and reconciled timestamps

RLS should allow customers to read only their own payment history. Payment creation, status changes, refunds, and webhook processing must be server-controlled; customers must not be able to insert or update payment status directly.

## Security and operational requirements

- Keep Daraja consumer secrets, passkeys, PSP secret keys, and webhook secrets out of HTML, browser JavaScript, GitHub, chat, and logs.
- Never request a customer's M-Pesa PIN, card number, CVV, password, or one-time code.
- Prefer hosted checkout for card payments; do not store card PAN or CVV.
- Use HTTPS, rate limits, strict request validation, replay/idempotency protection, least-privilege database access, and redacted structured logs.
- Verify callbacks and reconcile provider records; do not trust a success redirect from the browser.
- Keep a refund/dispute and customer-support process, transaction limits, alerts, backups, and audit trail.
- Start with sandbox test transactions. Do not use real customer money during development.

## Rollout sequence

1. Confirm the legal merchant/account holder and adult-authorised business arrangements.
2. Compare current provider onboarding, approval, fees, settlement, refunds, and Kenya/international coverage.
3. Select one initial route: Daraja direct for M-Pesa, or one PSP to launch M-Pesa plus cards through one integration.
4. Design and migrate the payments ledger with RLS and server-only writes.
5. Implement the provider adapter, checkout initiation, callback/webhook verification, idempotency, and reconciliation.
6. Test success, failure, cancellation, timeout, duplicate callback, wrong amount/currency, and refund cases in sandbox.
7. Complete provider review and production approval before enabling live checkout.
8. Add more providers/countries only after the first integration is stable.

## Official references checked

- Safaricom Daraja 3.0 developer portal: https://developer.safaricom.co.ke/
- Safaricom Daraja API page: https://developer.safaricom.co.ke/apis/NewAPI
- Pesapal API and plugins: https://www.pesapal.com/business/online/api-plugins
- Pesapal business account requirements: https://www.pesapal.com/business/faqs
- Flutterwave payment methods: https://developer.flutterwave.com/docs/collections-inflow/payment-methods
- Flutterwave Kenya onboarding: https://www.flutterwave.com/ke/support/onboarding/onboarding-requirements-for-using-flutterwave-in-kenya
- Central Bank of Kenya directory of authorised payment service providers (verify the latest edition before selecting a provider): https://www.centralbank.go.ke/

**Important:** Fees, supported methods, country coverage, onboarding rules, and regulatory status can change. Re-check directly with the provider and the relevant regulator before implementation or launch. Because the project owner is under 18, any merchant account, contract, KYC, settlement account, or production payment activation must be handled by an eligible adult/legal business representative with the provider's approval.

## Worldwide checkout coverage (country-aware)

NexaHost should use a **payment orchestration layer**: one checkout experience that selects only methods enabled for the customer's country, currency, order type, and the merchant account's approved capabilities. Do not promise every method in every country.

### Global method catalogue to plan for

| Region / market | Methods to evaluate |
|---|---|
| Worldwide / cross-border | Visa, Mastercard, American Express where enabled; hosted card checkout; PayPal where merchant and buyer are eligible |
| Kenya | M-Pesa Daraja, bank cards, bank transfer; Airtel Money only through a provider that confirms support |
| East Africa | Country-specific mobile money (for example Uganda, Tanzania, Rwanda), cards, and bank transfer through a provider with local coverage |
| West Africa | Country-specific mobile money, bank transfer, USSD and cards; evaluate Flutterwave / Paystack coverage by country |
| South Africa | Cards, bank-account payments and locally supported instant bank/payment methods |
| United States / Canada | Cards, Apple Pay / Google Pay where enabled, ACH or local bank debit/transfer where supported |
| United Kingdom / Europe | Cards, Apple Pay / Google Pay, bank transfer / SEPA, and country-specific methods such as iDEAL or Bancontact where supported |
| India | UPI, cards and local bank methods through a provider legally able to onboard the merchant |
| China / selected Asian markets | Alipay, WeChat Pay, cards and local bank methods through an approved cross-border provider |
| Southeast Asia | Country-specific wallets and bank methods such as GrabPay or local real-time bank rails, only where supported |
| Latin America | Country-specific methods such as Pix (Brazil), local bank transfers and wallets, plus cards through a supported provider |
| Middle East | Country-specific debit schemes and wallets, bank transfer and cards where supported |

This is a future-facing discovery catalogue, not a claim that NexaHost or any named gateway can currently accept all these methods. Each method needs country-by-country provider confirmation, merchant underwriting, currency/settlement checks, legal review and successful sandbox tests before it appears at checkout.

### Receiving payments versus sending money

The first release is for **collecting customer payments**. Paying out refunds, commissions, affiliate balances, or supplier funds is a separate regulated/contractual capability. Do not build a customer wallet, stored-value balance, money transfer service, or cross-border remittance feature as if it were ordinary checkout. Any future payouts must use an appropriately authorised provider, verified recipients, eligibility checks, audit trails, sanctions/fraud controls and applicable legal approvals.

### Checkout experience

- Detect the billing country from the customer's explicit selection (do not rely only on IP geolocation).
- Let the customer choose a supported currency and show the exact amount, currency, conversion/fees and refund terms before checkout.
- Display only payment methods confirmed as enabled for that merchant account and country.
- Keep a clear fallback route when a local method is unavailable.
- Record both the customer-presented amount/currency and the provider settlement amount/currency for reconciliation.
- Never imply that "worldwide" means every country is supported; publish a maintained country-and-method coverage matrix.

