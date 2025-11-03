(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PATIENT_NOT_FOUND (err u101))
(define-constant ERR_CONSENT_NOT_FOUND (err u102))
(define-constant ERR_CONSENT_EXPIRED (err u103))
(define-constant ERR_CONSENT_REVOKED (err u104))
(define-constant ERR_INVALID_EXPIRY (err u105))
(define-constant ERR_ALREADY_EXISTS (err u106))
(define-constant ERR_INVALID_PURPOSE (err u107))
(define-constant ERR_TEMPLATE_NOT_FOUND (err u108))
(define-constant ERR_TEMPLATE_INACTIVE (err u109))
(define-constant ERR_INVALID_TEMPLATE (err u110))

(define-constant ERR_NOTIFICATION_EXISTS (err u111))
(define-constant ERR_NOTIFICATION_NOT_FOUND (err u112))
(define-constant ERR_INVALID_ADVANCE_BLOCKS (err u113))

(define-constant ERR_DELEGATION_EXISTS (err u114))
(define-constant ERR_DELEGATION_NOT_FOUND (err u115))
(define-constant ERR_DELEGATION_EXPIRED (err u116))
(define-constant ERR_DELEGATION_INACTIVE (err u117))
(define-constant ERR_INVALID_DELEGATEE (err u118))

(define-constant ERR_MULTISIG_NOT_FOUND (err u119))
(define-constant ERR_MULTISIG_EXISTS (err u120))
(define-constant ERR_ALREADY_APPROVED (err u121))
(define-constant ERR_NOT_APPROVER (err u122))
(define-constant ERR_THRESHOLD_NOT_MET (err u123))
(define-constant ERR_INVALID_THRESHOLD (err u124))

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


(define-map consent-templates
  { template-id: uint }
  {
    researcher-id: principal,
    template-name: (string-ascii 100),
    purpose: (string-ascii 200),
    data-types: (list 10 (string-ascii 50)),
    duration-blocks: uint,
    created-at: uint,
    active: bool,
    usage-count: uint
  }
)

(define-map researcher-templates
  { researcher-id: principal }
  { template-ids: (list 50 uint) }
)

(define-data-var template-counter uint u0)

(define-public (create-consent-template 
  (template-name (string-ascii 100))
  (purpose (string-ascii 200))
  (data-types (list 10 (string-ascii 50)))
  (duration-blocks uint))
  (let (
    (researcher-id tx-sender)
    (template-id (+ (var-get template-counter) u1))
  )
    (asserts! (> (len template-name) u0) ERR_INVALID_TEMPLATE)
    (asserts! (> (len purpose) u0) ERR_INVALID_PURPOSE)
    (asserts! (> duration-blocks u0) ERR_INVALID_EXPIRY)
    
    (map-set consent-templates
      { template-id: template-id }
      {
        researcher-id: researcher-id,
        template-name: template-name,
        purpose: purpose,
        data-types: data-types,
        duration-blocks: duration-blocks,
        created-at: stacks-block-height,
        active: true,
        usage-count: u0
      }
    )
    
    (let ((existing-templates (default-to { template-ids: (list) }
           (map-get? researcher-templates { researcher-id: researcher-id }))))
      (map-set researcher-templates
        { researcher-id: researcher-id }
        { template-ids: (unwrap-panic (as-max-len? (append (get template-ids existing-templates) template-id) u50)) }
      )
    )
    
    (var-set template-counter template-id)
    (ok template-id)
  )
)

(define-public (grant-consent-from-template (template-id uint))
  (let (
    (patient-id tx-sender)
    (template-data (unwrap! (map-get? consent-templates { template-id: template-id }) ERR_TEMPLATE_NOT_FOUND))
    (consent-id (+ (var-get consent-counter) u1))
    (expires-at (+ stacks-block-height (get duration-blocks template-data)))
  )
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (asserts! (get active template-data) ERR_TEMPLATE_INACTIVE)
    
    (map-set consents
      { consent-id: consent-id }
      {
        patient-id: patient-id,
        researcher-id: (get researcher-id template-data),
        purpose: (get purpose template-data),
        data-types: (get data-types template-data),
        granted-at: stacks-block-height,
        expires-at: expires-at,
        revoked: false,
        revoked-at: none,
        active: true
      }
    )
    
    (map-set consent-templates
      { template-id: template-id }
      (merge template-data { usage-count: (+ (get usage-count template-data) u1) })
    )
    
    (var-set consent-counter consent-id)
    (ok consent-id)
  )
)

(define-public (toggle-template-status (template-id uint))
  (let ((template-data (unwrap! (map-get? consent-templates { template-id: template-id }) ERR_TEMPLATE_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get researcher-id template-data)) ERR_UNAUTHORIZED)
    
    (map-set consent-templates
      { template-id: template-id }
      (merge template-data { active: (not (get active template-data)) })
    )
    (ok true)
  )
)

(define-read-only (get-consent-template (template-id uint))
  (map-get? consent-templates { template-id: template-id })
)

(define-read-only (get-researcher-templates (researcher-id principal))
  (map-get? researcher-templates { researcher-id: researcher-id })
)

(define-read-only (get-active-templates)
  (var-get template-counter)
)


(define-map consent-notifications
  { consent-id: uint, subscriber: principal }
  {
    advance-blocks: uint,
    created-at: uint,
    active: bool
  }
)

(define-map subscriber-notifications
  { subscriber: principal }
  { consent-ids: (list 200 uint) }
)

(define-map notification-log
  { consent-id: uint, triggered-at: uint }
  {
    subscriber: principal,
    blocks-remaining: uint,
    notification-sent: bool
  }
)

(define-data-var notification-counter uint u0)

(define-public (subscribe-to-expiration-notification (consent-id uint) (advance-blocks uint))
  (let (
    (subscriber tx-sender)
    (consent-data (unwrap! (map-get? consents { consent-id: consent-id }) ERR_CONSENT_NOT_FOUND))
  )
    (asserts! (> advance-blocks u0) ERR_INVALID_ADVANCE_BLOCKS)
    (asserts! (is-eq subscriber (get researcher-id consent-data)) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? consent-notifications { consent-id: consent-id, subscriber: subscriber })) ERR_NOTIFICATION_EXISTS)
    
    (map-set consent-notifications
      { consent-id: consent-id, subscriber: subscriber }
      {
        advance-blocks: advance-blocks,
        created-at: stacks-block-height,
        active: true
      }
    )
    
    (let ((existing-subscriptions (default-to { consent-ids: (list) }
           (map-get? subscriber-notifications { subscriber: subscriber }))))
      (map-set subscriber-notifications
        { subscriber: subscriber }
        { consent-ids: (unwrap-panic (as-max-len? (append (get consent-ids existing-subscriptions) consent-id) u200)) }
      )
    )
    (ok true)
  )
)

(define-public (unsubscribe-from-notification (consent-id uint))
  (let ((subscriber tx-sender))
    (asserts! (is-some (map-get? consent-notifications { consent-id: consent-id, subscriber: subscriber })) ERR_NOTIFICATION_NOT_FOUND)
    
    (map-delete consent-notifications { consent-id: consent-id, subscriber: subscriber })
    (ok true)
  )
)

(define-public (trigger-expiration-notification (consent-id uint) (subscriber principal))
  (let (
    (consent-data (unwrap! (map-get? consents { consent-id: consent-id }) ERR_CONSENT_NOT_FOUND))
    (notification-data (unwrap! (map-get? consent-notifications { consent-id: consent-id, subscriber: subscriber }) ERR_NOTIFICATION_NOT_FOUND))
    (blocks-until-expiry (- (get expires-at consent-data) stacks-block-height))
  )
    (asserts! (get active notification-data) ERR_NOTIFICATION_NOT_FOUND)
    (asserts! (<= blocks-until-expiry (get advance-blocks notification-data)) ERR_INVALID_ADVANCE_BLOCKS)
    
    (map-set notification-log
      { consent-id: consent-id, triggered-at: stacks-block-height }
      {
        subscriber: subscriber,
        blocks-remaining: blocks-until-expiry,
        notification-sent: true
      }
    )
    (ok blocks-until-expiry)
  )
)

(define-read-only (get-notification-subscription (consent-id uint) (subscriber principal))
  (map-get? consent-notifications { consent-id: consent-id, subscriber: subscriber })
)

(define-read-only (get-subscriber-notifications (subscriber principal))
  (map-get? subscriber-notifications { subscriber: subscriber })
)

(define-read-only (should-notify-expiration (consent-id uint) (subscriber principal))
  (match (map-get? consent-notifications { consent-id: consent-id, subscriber: subscriber })
    notification-data (match (map-get? consents { consent-id: consent-id })
      consent-data (let ((blocks-until-expiry (- (get expires-at consent-data) stacks-block-height)))
        (and 
          (get active notification-data)
          (<= blocks-until-expiry (get advance-blocks notification-data))
          (> blocks-until-expiry u0)
          (not (get revoked consent-data))
        )
      )
      false
    )
    false
  )
)

(define-map audit-events
  { event-id: uint }
  {
    consent-id: uint,
    actor: principal,
    action: (string-ascii 20),
    timestamp: uint,
    details: (optional (string-ascii 100)),
    block-height: uint
  }
)

(define-map consent-audit-trail
  { consent-id: uint }
  { event-ids: (list 100 uint) }
)

(define-data-var audit-counter uint u0)

(define-private (log-audit-event 
  (consent-id uint) 
  (action (string-ascii 20)) 
  (details (optional (string-ascii 100))))
  (let (
    (event-id (+ (var-get audit-counter) u1))
    (actor tx-sender)
  )
    (map-set audit-events
      { event-id: event-id }
      {
        consent-id: consent-id,
        actor: actor,
        action: action,
        timestamp: stacks-block-height,
        details: details,
        block-height: stacks-block-height
      }
    )
    
    (let ((existing-trail (default-to { event-ids: (list) }
           (map-get? consent-audit-trail { consent-id: consent-id }))))
      (map-set consent-audit-trail
        { consent-id: consent-id }
        { event-ids: (unwrap-panic (as-max-len? 
          (append (get event-ids existing-trail) event-id) u100)) }
      )
    )
    
    (var-set audit-counter event-id)
    event-id
  )
)

(define-public (audit-revoke-consent (consent-id uint))
  (let ((consent-data (unwrap! (map-get? consents { consent-id: consent-id }) ERR_CONSENT_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get patient-id consent-data)) ERR_UNAUTHORIZED)
    (asserts! (not (get revoked consent-data)) ERR_CONSENT_REVOKED)
    
    (log-audit-event consent-id "revoked" (some "Patient revoked consent"))
    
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

(define-read-only (get-consent-audit-trail (consent-id uint))
  (map-get? consent-audit-trail { consent-id: consent-id })
)

(define-read-only (get-audit-event (event-id uint))
  (map-get? audit-events { event-id: event-id })
)

(define-read-only (get-total-audit-events)
  (var-get audit-counter)
)


(define-map patient-delegations
  { patient-id: principal, delegatee: principal }
  {
    granted-at: uint,
    expires-at: uint,
    can-grant: bool,
    can-revoke: bool,
    can-extend: bool,
    active: bool,
    usage-count: uint
  }
)

(define-map delegatee-patients
  { delegatee: principal }
  { patient-ids: (list 20 principal) }
)

(define-public (delegate-authority (delegatee principal) (duration-blocks uint) (can-grant bool) (can-revoke bool) (can-extend bool))
  (let ((patient-id tx-sender))
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (asserts! (not (is-eq patient-id delegatee)) ERR_INVALID_DELEGATEE)
    (asserts! (is-none (map-get? patient-delegations { patient-id: patient-id, delegatee: delegatee })) ERR_DELEGATION_EXISTS)
    (asserts! (> duration-blocks u0) ERR_INVALID_EXPIRY)
    
    (map-set patient-delegations
      { patient-id: patient-id, delegatee: delegatee }
      { granted-at: stacks-block-height, expires-at: (+ stacks-block-height duration-blocks), can-grant: can-grant, can-revoke: can-revoke, can-extend: can-extend, active: true, usage-count: u0 }
    )
    
    (let ((existing-delegatees (default-to { patient-ids: (list) } (map-get? delegatee-patients { delegatee: delegatee }))))
      (map-set delegatee-patients { delegatee: delegatee } { patient-ids: (unwrap-panic (as-max-len? (append (get patient-ids existing-delegatees) patient-id) u20)) })
    )
    (ok true)
  )
)

(define-public (revoke-delegation (delegatee principal))
  (let ((patient-id tx-sender) (delegation-data (unwrap! (map-get? patient-delegations { patient-id: patient-id, delegatee: delegatee }) ERR_DELEGATION_NOT_FOUND)))
    (map-set patient-delegations { patient-id: patient-id, delegatee: delegatee } (merge delegation-data { active: false }))
    (ok true)
  )
)

(define-private (check-delegation (patient-id principal) (delegatee principal) (permission (string-ascii 10)))
  (match (map-get? patient-delegations { patient-id: patient-id, delegatee: delegatee })
    delegation-data (and (get active delegation-data) (< stacks-block-height (get expires-at delegation-data)) (if (is-eq permission "grant") (get can-grant delegation-data) (if (is-eq permission "revoke") (get can-revoke delegation-data) (get can-extend delegation-data))))
    false
  )
)

(define-public (delegated-grant-consent (patient-id principal) (researcher-id principal) (purpose (string-ascii 200)) (data-types (list 10 (string-ascii 50))) (duration-blocks uint))
  (begin
    (asserts! (check-delegation patient-id tx-sender "grant") ERR_UNAUTHORIZED)
    (let ((consent-id (+ (var-get consent-counter) u1)) (expires-at (+ stacks-block-height duration-blocks)))
      (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
      (map-set consents { consent-id: consent-id } { patient-id: patient-id, researcher-id: researcher-id, purpose: purpose, data-types: data-types, granted-at: stacks-block-height, expires-at: expires-at, revoked: false, revoked-at: none, active: true })
      (var-set consent-counter consent-id)
      (ok consent-id)
    )
  )
)

(define-public (delegated-revoke-consent (patient-id principal) (consent-id uint))
  (let ((consent-data (unwrap! (map-get? consents { consent-id: consent-id }) ERR_CONSENT_NOT_FOUND)))
    (asserts! (is-eq patient-id (get patient-id consent-data)) ERR_UNAUTHORIZED)
    (asserts! (check-delegation patient-id tx-sender "revoke") ERR_UNAUTHORIZED)
    (map-set consents { consent-id: consent-id } (merge consent-data { revoked: true, revoked-at: (some stacks-block-height), active: false }))
    (ok true)
  )
)

(define-public (delegated-extend-consent (patient-id principal) (consent-id uint) (additional-blocks uint))
  (let ((consent-data (unwrap! (map-get? consents { consent-id: consent-id }) ERR_CONSENT_NOT_FOUND)))
    (asserts! (is-eq patient-id (get patient-id consent-data)) ERR_UNAUTHORIZED)
    (asserts! (check-delegation patient-id tx-sender "extend") ERR_UNAUTHORIZED)
    (map-set consents { consent-id: consent-id } (merge consent-data { expires-at: (+ (get expires-at consent-data) additional-blocks) }))
    (ok true)
  )
)

(define-read-only (get-delegation (patient-id principal) (delegatee principal))
  (map-get? patient-delegations { patient-id: patient-id, delegatee: delegatee })
)

(define-read-only (get-delegatee-patients (delegatee principal))
  (map-get? delegatee-patients { delegatee: delegatee })
)

(define-read-only (is-delegation-active (patient-id principal) (delegatee principal))
  (match (map-get? patient-delegations { patient-id: patient-id, delegatee: delegatee }) delegation-data (and (get active delegation-data) (< stacks-block-height (get expires-at delegation-data))) false)
)

(define-map multisig-consents
  { multisig-id: uint }
  {
    patient-id: principal,
    researcher-id: principal,
    purpose: (string-ascii 200),
    data-types: (list 10 (string-ascii 50)),
    duration-blocks: uint,
    approvers: (list 5 principal),
    threshold: uint,
    created-at: uint,
    expires-proposal-at: uint,
    finalized: bool
  }
)

(define-map multisig-approvals
  { multisig-id: uint, approver: principal }
  { approved-at: uint, signature-valid: bool }
)

(define-map multisig-approval-count
  { multisig-id: uint }
  { count: uint }
)

(define-data-var multisig-counter uint u0)

(define-public (create-multisig-consent
  (researcher-id principal)
  (purpose (string-ascii 200))
  (data-types (list 10 (string-ascii 50)))
  (duration-blocks uint)
  (approvers (list 5 principal))
  (threshold uint)
  (proposal-duration uint))
  (let ((patient-id tx-sender) (multisig-id (+ (var-get multisig-counter) u1)))
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (asserts! (and (> threshold u0) (<= threshold (len approvers))) ERR_INVALID_THRESHOLD)
    (map-set multisig-consents { multisig-id: multisig-id }
      { patient-id: patient-id, researcher-id: researcher-id, purpose: purpose, data-types: data-types,
        duration-blocks: duration-blocks, approvers: approvers, threshold: threshold,
        created-at: stacks-block-height, expires-proposal-at: (+ stacks-block-height proposal-duration), finalized: false })
    (map-set multisig-approval-count { multisig-id: multisig-id } { count: u0 })
    (var-set multisig-counter multisig-id)
    (ok multisig-id)
  )
)

(define-public (approve-multisig-consent (multisig-id uint))
  (let ((multisig-data (unwrap! (map-get? multisig-consents { multisig-id: multisig-id }) ERR_MULTISIG_NOT_FOUND))
        (approver tx-sender))
    (asserts! (is-some (index-of (get approvers multisig-data) approver)) ERR_NOT_APPROVER)
    (asserts! (< stacks-block-height (get expires-proposal-at multisig-data)) ERR_CONSENT_EXPIRED)
    (asserts! (not (get finalized multisig-data)) ERR_MULTISIG_EXISTS)
    (asserts! (is-none (map-get? multisig-approvals { multisig-id: multisig-id, approver: approver })) ERR_ALREADY_APPROVED)
    (map-set multisig-approvals { multisig-id: multisig-id, approver: approver }
      { approved-at: stacks-block-height, signature-valid: true })
    (let ((current-count (get count (unwrap-panic (map-get? multisig-approval-count { multisig-id: multisig-id })))))
      (map-set multisig-approval-count { multisig-id: multisig-id } { count: (+ current-count u1) }))
    (ok true)
  )
)

(define-public (finalize-multisig-consent (multisig-id uint))
  (let ((multisig-data (unwrap! (map-get? multisig-consents { multisig-id: multisig-id }) ERR_MULTISIG_NOT_FOUND))
        (approval-count (get count (unwrap! (map-get? multisig-approval-count { multisig-id: multisig-id }) ERR_MULTISIG_NOT_FOUND))))
    (asserts! (>= approval-count (get threshold multisig-data)) ERR_THRESHOLD_NOT_MET)
    (asserts! (not (get finalized multisig-data)) ERR_MULTISIG_EXISTS)
    (map-set multisig-consents { multisig-id: multisig-id } (merge multisig-data { finalized: true }))
    (let ((consent-id (+ (var-get consent-counter) u1))
          (expires-at (+ stacks-block-height (get duration-blocks multisig-data))))
      (map-set consents { consent-id: consent-id }
        { patient-id: (get patient-id multisig-data), researcher-id: (get researcher-id multisig-data),
          purpose: (get purpose multisig-data), data-types: (get data-types multisig-data),
          granted-at: stacks-block-height, expires-at: expires-at, revoked: false, revoked-at: none, active: true })
      (var-set consent-counter consent-id)
      (ok consent-id)
    )
  )
)

(define-read-only (get-multisig-consent (multisig-id uint))
  (map-get? multisig-consents { multisig-id: multisig-id })
)

(define-read-only (get-multisig-approval-status (multisig-id uint))
  (map-get? multisig-approval-count { multisig-id: multisig-id })
)

(define-read-only (has-approved (multisig-id uint) (approver principal))
  (is-some (map-get? multisig-approvals { multisig-id: multisig-id, approver: approver }))
)