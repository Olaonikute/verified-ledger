;; ===== CONSTANTS =====

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSTITUTION-NOT-FOUND (err u101))
(define-constant ERR-CREDENTIAL-EXISTS (err u102))
(define-constant ERR-CREDENTIAL-NOT-FOUND (err u103))
(define-constant ERR-INSTITUTION-EXISTS (err u104))
(define-constant ERR-REVOKED (err u105))
(define-constant ERR-INVALID-INPUT (err u106))

;; ===== DATA MAPS =====

;; Approved institutions that can issue credentials
(define-map institutions
  { institution-id: uint }
  {
    name: (string-ascii 100),
    wallet: principal,
    active: bool,
    registered-at: uint
  }
)

;; Maps institution wallet -> institution-id for quick lookup
(define-map institution-by-wallet
  { wallet: principal }
  { institution-id: uint }
)

;; Credentials issued by institutions
(define-map credentials
  { credential-id: (buff 32) }
  {
    institution-id: uint,
    recipient: principal,
    degree-type: (string-ascii 50),
    field-of-study: (string-ascii 100),
    graduation-year: uint,
    issued-at: uint,
    revoked: bool,
    revocation-reason: (optional (string-ascii 200))
  }
)

;; Track credentials per recipient
(define-map recipient-credential-count
  { recipient: principal }
  { count: uint }
)

;; ===== DATA VARIABLES =====

(define-data-var institution-count uint u0)
(define-data-var total-credentials-issued uint u0)

;; ===== PRIVATE HELPERS =====

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-active-institution)
  (match (map-get? institution-by-wallet { wallet: tx-sender })
    entry (match (map-get? institutions { institution-id: (get institution-id entry) })
            inst (get active inst)
            false)
    false)
)

(define-private (get-institution-id-of-sender)
  (match (map-get? institution-by-wallet { wallet: tx-sender })
    entry (some (get institution-id entry))
    none)
)

;; ===== PUBLIC FUNCTIONS =====

;; Register a new institution (owner only)
(define-public (register-institution (name (string-ascii 100)) (wallet principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? institution-by-wallet { wallet: wallet })) ERR-INSTITUTION-EXISTS)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (let ((new-id (+ (var-get institution-count) u1)))
      (map-set institutions
        { institution-id: new-id }
        {
          name: name,
          wallet: wallet,
          active: true,
          registered-at: stacks-block-height
        }
      )
      (map-set institution-by-wallet { wallet: wallet } { institution-id: new-id })
      (var-set institution-count new-id)
      (ok new-id)
    )
  )
)

;; Deactivate an institution (owner only)
(define-public (deactivate-institution (institution-id uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (match (map-get? institutions { institution-id: institution-id })
      inst (begin
        (map-set institutions
          { institution-id: institution-id }
          (merge inst { active: false })
        )
        (ok true)
      )
      ERR-INSTITUTION-NOT-FOUND)
  )
)

;; Issue a new credential (active institution only)
(define-public (issue-credential
    (credential-id (buff 32))
    (recipient principal)
    (degree-type (string-ascii 50))
    (field-of-study (string-ascii 100))
    (graduation-year uint))
  (begin
    (asserts! (is-active-institution) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? credentials { credential-id: credential-id })) ERR-CREDENTIAL-EXISTS)
    (asserts! (> (len degree-type) u0) ERR-INVALID-INPUT)
    (asserts! (> graduation-year u1900) ERR-INVALID-INPUT)
    (let (
      (inst-id (unwrap! (get-institution-id-of-sender) ERR-NOT-AUTHORIZED))
      (current-count (default-to u0
        (get count (map-get? recipient-credential-count { recipient: recipient }))))
    )
      (map-set credentials
        { credential-id: credential-id }
        {
          institution-id: inst-id,
          recipient: recipient,
          degree-type: degree-type,
          field-of-study: field-of-study,
          graduation-year: graduation-year,
          issued-at: stacks-block-height,
          revoked: false,
          revocation-reason: none
        }
      )
      (map-set recipient-credential-count
        { recipient: recipient }
        { count: (+ current-count u1) }
      )
      (var-set total-credentials-issued (+ (var-get total-credentials-issued) u1))
      (ok true)
    )
  )
)

;; Revoke a credential (issuing institution only)
(define-public (revoke-credential (credential-id (buff 32)) (reason (string-ascii 200)))
  (begin
    (asserts! (is-active-institution) ERR-NOT-AUTHORIZED)
    (match (map-get? credentials { credential-id: credential-id })
      cred (begin
        (asserts! (not (get revoked cred)) ERR-REVOKED)
        (let ((inst-id (unwrap! (get-institution-id-of-sender) ERR-NOT-AUTHORIZED)))
          (asserts! (is-eq inst-id (get institution-id cred)) ERR-NOT-AUTHORIZED)
          (map-set credentials
            { credential-id: credential-id }
            (merge cred { revoked: true, revocation-reason: (some reason) })
          )
          (ok true)
        )
      )
      ERR-CREDENTIAL-NOT-FOUND)
  )
)

;; ===== READ-ONLY FUNCTIONS =====

;; Verify a credential. The main public-facing check
(define-read-only (verify-credential (credential-id (buff 32)))
  (match (map-get? credentials { credential-id: credential-id })
    cred (ok {
      valid: (not (get revoked cred)),
      credential: cred
    })
    ERR-CREDENTIAL-NOT-FOUND)
)

(define-read-only (get-institution (institution-id uint))
  (map-get? institutions { institution-id: institution-id })
)

(define-read-only (get-recipient-credential-count (recipient principal))
  (default-to u0 (get count (map-get? recipient-credential-count { recipient: recipient })))
)

(define-read-only (get-stats)
  (ok {
    total-institutions: (var-get institution-count),
    total-credentials: (var-get total-credentials-issued)
  })
)
