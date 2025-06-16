(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PATIENT_NOT_FOUND (err u101))
(define-constant ERR_CONSENT_NOT_FOUND (err u102))
(define-constant ERR_CONSENT_EXPIRED (err u103))
(define-constant ERR_CONSENT_REVOKED (err u104))
(define-constant ERR_INVALID_EXPIRY (err u105))
(define-constant ERR_ALREADY_EXISTS (err u106))
(define-constant ERR_INVALID_PURPOSE (err u107))

(define-map patients
  { patient-id: principal }
  {
    name: (string-ascii 100),
    email: (string-ascii 100),
    phone: (string-ascii 20),
    created-at: uint,
    active: bool
  }
)

(define-map consents
  { consent-id: uint }
  {
    patient-id: principal,
    researcher-id: principal,
    purpose: (string-ascii 200),
    data-types: (list 10 (string-ascii 50)),
    granted-at: uint,
    expires-at: uint,
    revoked: bool,
    revoked-at: (optional uint),
    active: bool
  }
)

(define-map patient-consents
  { patient-id: principal, researcher-id: principal }
  { consent-ids: (list 50 uint) }
)

(define-map researcher-consents
  { researcher-id: principal }
  { consent-ids: (list 100 uint) }
)

(define-data-var consent-counter uint u0)

(define-public (register-patient (name (string-ascii 100)) (email (string-ascii 100)) (phone (string-ascii 20)))
  (let ((patient-id tx-sender))
    (asserts! (is-none (map-get? patients { patient-id: patient-id })) ERR_ALREADY_EXISTS)
    (map-set patients
      { patient-id: patient-id }
      {
        name: name,
        email: email,
        phone: phone,
        created-at: stacks-block-height,
        active: true
      }
    )
    (ok patient-id)
  )
)

(define-public (grant-consent 
  (researcher-id principal) 
  (purpose (string-ascii 200)) 
  (data-types (list 10 (string-ascii 50))) 
  (duration-blocks uint))
  (let (
    (patient-id tx-sender)
    (consent-id (+ (var-get consent-counter) u1))
    (expires-at (+ stacks-block-height duration-blocks))
  )
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (asserts! (> duration-blocks u0) ERR_INVALID_EXPIRY)
    (asserts! (> (len purpose) u0) ERR_INVALID_PURPOSE)
    
    (map-set consents
      { consent-id: consent-id }
      {
        patient-id: patient-id,
        researcher-id: researcher-id,
        purpose: purpose,
        data-types: data-types,
        granted-at: stacks-block-height,
        expires-at: expires-at,
        revoked: false,
        revoked-at: none,
        active: true
      }
    )
    
    (let ((existing-patient-consents (default-to { consent-ids: (list) } 
           (map-get? patient-consents { patient-id: patient-id, researcher-id: researcher-id }))))
      (map-set patient-consents
        { patient-id: patient-id, researcher-id: researcher-id }
        { consent-ids: (unwrap-panic (as-max-len? (append (get consent-ids existing-patient-consents) consent-id) u50)) }
      )
    )
    
    (let ((existing-researcher-consents (default-to { consent-ids: (list) } 
           (map-get? researcher-consents { researcher-id: researcher-id }))))
      (map-set researcher-consents
        { researcher-id: researcher-id }
        { consent-ids: (unwrap-panic (as-max-len? (append (get consent-ids existing-researcher-consents) consent-id) u100)) }
      )
    )
    
    (var-set consent-counter consent-id)
    (ok consent-id)
  )
)

(define-public (revoke-consent (consent-id uint))
  (let ((consent-data (unwrap! (map-get? consents { consent-id: consent-id }) ERR_CONSENT_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get patient-id consent-data)) ERR_UNAUTHORIZED)
    (asserts! (not (get revoked consent-data)) ERR_CONSENT_REVOKED)
    
    (map-set consents
      { consent-id: consent-id }
      (merge consent-data {
        revoked: true,
        revoked-at: (some stacks-block-height),
        active: false
      })
    )
    (ok true)
  )
)

(define-public (extend-consent (consent-id uint) (additional-blocks uint))
  (let ((consent-data (unwrap! (map-get? consents { consent-id: consent-id }) ERR_CONSENT_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get patient-id consent-data)) ERR_UNAUTHORIZED)
    (asserts! (not (get revoked consent-data)) ERR_CONSENT_REVOKED)
    (asserts! (> additional-blocks u0) ERR_INVALID_EXPIRY)
    
    (map-set consents
      { consent-id: consent-id }
      (merge consent-data {
        expires-at: (+ (get expires-at consent-data) additional-blocks)
      })
    )
    (ok true)
  )
)

(define-public (verify-consent (consent-id uint))
  (let ((consent-data (unwrap! (map-get? consents { consent-id: consent-id }) ERR_CONSENT_NOT_FOUND)))
    (asserts! (not (get revoked consent-data)) ERR_CONSENT_REVOKED)
    (asserts! (< stacks-block-height (get expires-at consent-data)) ERR_CONSENT_EXPIRED)
    (ok {
      patient-id: (get patient-id consent-data),
      researcher-id: (get researcher-id consent-data),
      purpose: (get purpose consent-data),
      data-types: (get data-types consent-data),
      expires-at: (get expires-at consent-data),
      valid: true
    })
  )
)

(define-read-only (get-patient (patient-id principal))
  (map-get? patients { patient-id: patient-id })
)

(define-read-only (get-consent (consent-id uint))
  (map-get? consents { consent-id: consent-id })
)

(define-read-only (get-patient-consents (patient-id principal) (researcher-id principal))
  (map-get? patient-consents { patient-id: patient-id, researcher-id: researcher-id })
)

(define-read-only (get-researcher-consents (researcher-id principal))
  (map-get? researcher-consents { researcher-id: researcher-id })
)

(define-read-only (is-consent-valid (consent-id uint))
  (match (map-get? consents { consent-id: consent-id })
    consent-data (and 
      (not (get revoked consent-data))
      (< stacks-block-height (get expires-at consent-data))
      (get active consent-data)
    )
    false
  )
)

(define-read-only (get-consent-status (consent-id uint))
  (match (map-get? consents { consent-id: consent-id })
    consent-data (if (get revoked consent-data)
      "revoked"
      (if (>= stacks-block-height (get expires-at consent-data))
        "expired"
        "active"
      )
    )
    "not-found"
  )
)

(define-read-only (get-total-consents)
  (var-get consent-counter)
)

(define-public (update-patient-info (name (string-ascii 100)) (email (string-ascii 100)) (phone (string-ascii 20)))
  (let ((patient-id tx-sender))
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (let ((existing-patient (unwrap-panic (map-get? patients { patient-id: patient-id }))))
      (map-set patients
        { patient-id: patient-id }
        (merge existing-patient {
          name: name,
          email: email,
          phone: phone
        })
      )
    )
    (ok true)
  )
)

(define-public (deactivate-patient)
  (let ((patient-id tx-sender))
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (let ((existing-patient (unwrap-panic (map-get? patients { patient-id: patient-id }))))
      (map-set patients
        { patient-id: patient-id }
        (merge existing-patient { active: false })
      )
    )
    (ok true)
  )
)
