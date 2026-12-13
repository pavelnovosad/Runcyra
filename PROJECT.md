# Project: Runcyra Security Hardening & Penetration Defense

## Architecture
- **Environment**: Flutter 3.x / Dart 3.x for mobile (`athletics_app`), Node.js (>=18.0.0) with Express and PostgreSQL (`pg`) for backend, Shell scripts for release audit automation.
- **Mobile Defense Layer**:
  - `lib/services/security/app_security_service.dart`: Multi-vector anti-tamper (rooted Android, jailbroken iOS, emulators, debuggers in release mode), fail-closed biometric enforcement, window privacy shield (`FLAG_SECURE`).
  - `lib/services/security/spki_pinning_service.dart`: Custom ASN.1 DER parser extracting SubjectPublicKeyInfo (SPKI) SHA-256 hash from server X.509 certificates.
  - `lib/services/api/api_client.dart` & `lib/services/sync/aws_sync_service.dart`: Unified network traffic routing enforcing strict SPKI pinning on all production endpoints (`ApiConfig.baseUrl` and `AwsConfig.awsEndpoint`) with handshake termination on mismatch.
  - `lib/services/aws/aws_auth_service.dart`: Encrypted session and credential persistence via `SecureStorageService`.
- **Backend Database Layer**:
  - 100% static parameterized SQL statements across all controllers, models, and repositories with zero dynamic string interpolation or raw concatenation.
  - `backend/test/astQueryAudit.test.js`: Automated AST query auditor validating that every SQL interaction uses parameterized queries.
- **Backend Edge & Middleware Layer**:
  - `backend/src/middleware/securityHeaders.js`: Content-Security-Policy (CSP) with `default-src 'none'`, `frame-ancestors 'none'`, `base-uri 'none'`, `form-action 'none'`, `sandbox`, COEP (`require-corp`), COOP (`same-origin`), CORP (`same-site`), HSTS, strict `Permissions-Policy`, and legacy browser headers.
  - `backend/src/middleware/validator.js`: Bounded recursion depth parsing to eliminate stack overflow `RangeError`.
  - `backend/src/middleware/aiGuard.js`: Pre-sanitization Unicode normalization and control/null/zero-width character stripping.
  - `backend/src/app.js` & `backend/src/controllers/webhookController.js`: Fail-safe client error translation returning HTTP 4xx on malformed bodies, invalid URIs, and payload limits.
- **Automated Security Fuzzing & Release Pipeline**:
  - `backend/test/fuzzSecurity.test.js`: Adversarial test harness executing 25+ attack vectors against authentication, activity, AI coach, and webhook endpoints with 100% rejection and 0 unhandled 500 crashes.
  - `scripts/build_release.sh`: 5-step automated pre-flight audit pipeline verifying dev control guard, Strava OAuth/CSRF, Phase 2 security, unit tests, and security fuzzing/AST checks with exit code 0.

## Feature Inventory
| # | Feature | Description | Milestone | Source |
|---|---------|-------------|-----------|--------|
| 1 | Multi-Indicator Root & Jailbreak Detection | Detect modern root/jailbreak mechanisms (Magisk, KernelSU, APatch, rootless /var/jb) and fail-closed runtime response | M1 | ORIGINAL_REQUEST §R1 |
| 2 | Emulator & Debugger Attestation | Detect QEMU, Android emulators, iOS simulators, and attached debuggers in release builds | M1 | ORIGINAL_REQUEST §R1 |
| 3 | Fail-Closed Biometric Session & Storage | Remove biometric bypass on unavailable; migrate plaintext credentials from SharedPreferences to SecureStorageService | M1 | ORIGINAL_REQUEST §R1 |
| 4 | SPKI SHA-256 Public Key Pinning Engine | ASN.1 DER parser and HttpOverrides/HttpClient certificate verifier comparing pinned SPKI SHA-256 hashes | M1 | ORIGINAL_REQUEST §R2 |
| 5 | Network Layer Unified TLS Pinning | Enforce SPKI pinning across ApiClient, AwsSyncService, and cloud synchronization endpoints with handshake termination | M1 | ORIGINAL_REQUEST §R2 |
| 6 | Mobile Security Unit Test Harness | Dart test harness (test/security/spki_pinning_test.dart) verifying pin matches, mismatches, and handshake rejection | M1 | ORIGINAL_REQUEST §R2 |
| 7 | ActivitiesRepository SQL Parameterization | Refactor dynamic UPDATE clause in ActivitiesRepository.js:123 to 100% static SQL using PostgreSQL COALESCE | M2 | ORIGINAL_REQUEST §R3 |
| 8 | ActivitySplit Batch Insert Parameterization | Refactor dynamic VALUES clause in ActivitySplit.js:55 to 100% static SQL using PostgreSQL UNNEST arrays | M2 | ORIGINAL_REQUEST §R3 |
| 9 | Automated AST Query Audit Test Suite | Zero-dependency AST query test (backend/test/astQueryAudit.test.js) validating 100% parameterization across all 51 backend files | M2 | ORIGINAL_REQUEST §R3 |
| 10 | Strict Content Security Policy (CSP) | Lockdown CSP with default-src 'none', frame-ancestors 'none', base-uri 'none', form-action 'none', and sandbox | M3 | ORIGINAL_REQUEST §R5 |
| 11 | Cross-Origin Policies & Security Headers | Set COEP (require-corp), COOP (same-origin), CORP (same-site), HSTS, and comprehensive Permissions-Policy | M3 | ORIGINAL_REQUEST §R5 |
| 12 | Legacy & Isolated Browser Protections | Add X-Download-Options: noopen, X-Permitted-Cross-Domain-Policies: none, and Origin-Agent-Cluster: ?1 | M3 | ORIGINAL_REQUEST §R5 |
| 13 | Recursive JSON Stack Overflow Defense | Add depth limit (max 10) in validator.js:sanitizePayload to prevent RangeError call stack exhaustion | M4 | ORIGINAL_REQUEST §R4 |
| 14 | Prompt Injection Evasion Immunity | Pre-clean Unicode normalization, zero-width characters (\u200B), and null bytes (\x00) before aiGuard pattern evaluation | M4 | ORIGINAL_REQUEST §R4 |
| 15 | Fail-Safe Webhook & Error Translation | Harden webhookController.js and app.js global error handler to map parse errors, syntax errors, and malformed inputs to 4xx | M4 | ORIGINAL_REQUEST §R4 |
| 16 | Automated Security Fuzzing Test Suite | Develop backend/test/fuzzSecurity.test.js with 25+ adversarial attack vectors verifying 100% rejection and 0 unhandled 500s | M4 | ORIGINAL_REQUEST §R4 |
| 17 | Pre-Flight Release Pipeline Integration | Update scripts/build_release.sh and backend/package.json to include AST audit and fuzzing suite with exit code 0 | M5 | ORIGINAL_REQUEST §Acceptance |
| 18 | End-to-End Regression & Release Audit | Execute full regression verification across all existing test suites and complete forensic integrity validation | M5 | ORIGINAL_REQUEST §Acceptance |

## Milestones
| # | Name | Scope | Dependencies | Status |
|---|------|-------|-------------|--------|
| M1 | Mobile Anti-Tamper & SPKI Public Key Pinning | Implement root/jailbreak, emulator, and debugger detection; fail-closed biometrics and secure credential storage; implement SPKI SHA-256 public key pinning with handshake termination; write Dart security test suite | none | PLANNED |
| M2 | AST Query Audit & SQL Injection Immunity | Remediate ActivitiesRepository.js and ActivitySplit.js to 100% static SQL; implement backend/test/astQueryAudit.test.js | none | PLANNED |
| M3 | CSP & Security Header Lockdown | Harden backend/src/middleware/securityHeaders.js with COEP, strict CSP directives, Permissions-Policy, and legacy headers | none | PLANNED |
| M4 | Automated Security Fuzzing & Negative Test Suite | Remediate recursion in validator.js, unicode/null bypass in aiGuard.js, webhook error handling in webhookController.js, and global error mapping in app.js; develop backend/test/fuzzSecurity.test.js | M3 | PLANNED |
| M5 | Pre-Flight Release Pipeline & Final Acceptance | Integrate new test suites into scripts/build_release.sh (Step 5/5) and package.json; verify 100% pass across all suites with exit code 0; execute forensic integrity audit | M1, M2, M4 | PLANNED |

## Interface Contracts
### Mobile Network Layer $\leftrightarrow$ Cloud Endpoints
- Base API URL: `ApiConfig.baseUrl`
- AWS Cloud Sync URL: `AwsConfig.awsEndpoint`
- Pinned Public Key Hash: SPKI SHA-256 hexadecimal or base64 pin configured in `lib/services/security/spki_pinning_service.dart`.
- Handshake Contract: Any mismatched or untrusted server certificate MUST trigger a `HandshakeException` and terminate socket connection before sending HTTP request payloads.
- Localhost Exemption: In `kDebugMode == true`, loopback interfaces (`127.0.0.1`, `localhost`, `10.0.2.2`) are permitted for testing without production pinning.

### Database Query Contract
- Method Signatures: `db.query(operationName, sqlText, params)` or `dbClient.query(operationName, sqlText, params)`.
- SQL Text: MUST be a 100% static string literal (or static template literal without `${...}` expressions) using `$1, $2, ... $n` positional placeholders.
- Parameter Array: All variable values MUST be passed as an array in the `params` argument.
- Zero Concatenation: No `+` operator, no template string interpolation `${...}`, and no `String.concat` within SQL strings.

### Security Fuzzing Contract (`backend/test/fuzzSecurity.test.js`)
- Adversarial Input: Any malformed JSON, prototype pollution payload, zero-width string, null byte, buffer overflow payload, or non-finite physiological number sent to API endpoints.
- Response Contract: MUST respond with HTTP status in the `4xx` range (`400 Bad Request`, `401 Unauthorized`, `403 Forbidden`, `413 Payload Too Large`, `422 Unprocessable Entity`).
- Strict Zero-500: Zero unhandled exceptions; no response with status `500 Internal Server Error`.

## Code Layout
```
/Users/pavelnovosad/Desktop/Test/
├── lib/                                          # Flutter mobile application
│   ├── main.dart                                 # Application entrypoint & security bootstrap
│   ├── services/
│   │   ├── api/api_client.dart                   # Authenticated HTTP API client
│   │   ├── aws/aws_auth_service.dart             # AWS authentication & session handling
│   │   ├── security/
│   │   │   ├── app_security_service.dart         # Anti-tamper, jailbreak, emulator, debugger detection
│   │   │   ├── spki_pinning_service.dart         # SPKI SHA-256 public key pinning implementation
│   │   │   └── secure_storage_service.dart       # Encrypted key & token storage
│   │   └── sync/aws_sync_service.dart            # Cloud synchronization service
├── test/
│   └── security/spki_pinning_test.dart           # Mobile security and public key pinning tests
├── backend/
│   ├── src/
│   │   ├── app.js                                # Express application setup & error handlers
│   │   ├── middleware/
│   │   │   ├── securityHeaders.js                # CSP, COEP, COOP, CORP & HTTP security headers
│   │   │   ├── validator.js                      # Input validation & payload sanitization
│   │   │   └── aiGuard.js                        # AI prompt injection defense & input normalization
│   │   ├── controllers/
│   │   │   └── webhookController.js              # Webhook endpoint handling
│   │   ├── features/activities/
│   │   │   └── ActivitiesRepository.js           # Activity repository (parameterized queries)
│   │   └── models/
│   │       └── ActivitySplit.js                  # Activity split model (UNNEST batch insert)
│   ├── test/
│   │   ├── astQueryAudit.test.js                 # AST query parameterization test suite
│   │   ├── fuzzSecurity.test.js                  # Automated security fuzzing test suite
│   │   ├── devControlGuard.test.js               # Existing DevControl security suite
│   │   ├── stravaState.test.js                   # Existing Strava OAuth/CSRF suite
│   │   ├── phase2Security.test.js                # Existing Phase 2 security suite
│   │   └── test.js                               # Existing unit/integration test runner
│   └── package.json                              # Backend scripts & dependencies
├── scripts/
│   └── build_release.sh                          # Pre-flight release audit verification script
├── PROJECT.md                                    # Master project architecture & milestones
├── TEST_INFRA.md                                 # Master E2E testing infrastructure specification
└── .agents/                                      # Agent coordination, progress, and audits
```
