# AcademicSeal — `verified-ledger`

> Tamper-proof educational credential issuance and verification powered by the `diploma-registry` smart contract.

---

## Overview

**AcademicSeal** is a decentralized credential verification system that allows approved academic institutions to issue, manage, and revoke educational credentials on-chain. Anyone — an employer, a graduate school, or a background-check service — can verify the authenticity of a credential at any time, without needing to contact the issuing institution directly.

---

## Contract: `diploma-registry`

The core contract handles three actor types:

| Actor | Capabilities |
|---|---|
| **Contract Owner** | Register & deactivate institutions |
| **Institution** | Issue & revoke credentials |
| **Public / Verifier** | Read-only credential verification |

---

## Key Features

- **Institution Registry** — Only the contract deployer can whitelist institutions. Each institution is tied to a specific wallet address.
- **Credential Issuance** — Active institutions issue credentials identified by a unique 32-byte hash (e.g. SHA-256 of a diploma document). Metadata includes degree type, field of study, and graduation year.
- **Revocation** — Only the original issuing institution can revoke one of its credentials, with a required reason string stored on-chain.
- **Public Verification** — `verify-credential` is a read-only function returning both the validity status and full credential metadata — no gas cost for verifiers.
- **Recipient Tracking** — The contract tracks how many credentials each principal (student wallet) has received.

---

## Public Functions

```clarity
(register-institution    name wallet)           ;; owner only
(deactivate-institution  institution-id)        ;; owner only
(issue-credential        credential-id recipient degree-type field-of-study graduation-year)
(revoke-credential       credential-id reason)
```

## Read-Only Functions

```clarity
(verify-credential           credential-id)   ;; returns validity + full metadata
(get-institution             institution-id)
(get-recipient-credential-count  recipient)
(get-stats)                                   ;; total institutions & credentials
```

---

## How Verification Works

1. A university hashes the diploma PDF (`SHA-256`) to produce a `credential-id`.
2. The university calls `issue-credential` with the hash and student metadata.
3. An employer receives the PDF from the applicant and hashes it independently.
4. The employer calls `verify-credential` with the hash — if `valid: true` is returned, the credential is authentic and has not been revoked.

---

## Error Codes

| Code | Meaning |
|---|---|
| `u100` | Not authorized |
| `u101` | Institution not found |
| `u102` | Credential already exists |
| `u103` | Credential not found |
| `u104` | Institution already registered |
| `u105` | Credential already revoked |
| `u106` | Invalid input |

---

## Getting Started

```bash
# Clone the repo
git clone https://github.com/your-handle/verified-ledger
cd verified-ledger

# Deploy locally with Clarinet
clarinet integrate

# Run tests
clarinet test
```